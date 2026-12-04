# [Alien pure view (python) | 813 fns, 0 structs | 140 effectful]
# effects: sys-exec=4, xa-jit-call=1, spawn=3, pmap=1, io=9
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
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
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

# List of strings (escaped chunks, formatted lines, exports, CLI argv, suite names).
type XaeStrList = list[str]

# List of symbols (builtin names, parameter lists, symbol key lists).
type XaeSymList = list[str]

# Set of string keys (type params, alias DFS sets, module export/def sets, lexical shadow sets).
type XaeStrSet = dict[str, bool]

# String-to-string lookup table (module privacy maps).
type XaeStrMap = dict[str, str]

# String-to-integer lookup table (module type-arity maps, macro gensym ownership maps).
type XaeStrIntMap = dict[str, int]

# Symbol-keyed table holding arbitrary evaluator values (global bindings, struct/type registry).
type XaeSymMap = dict[str, Any]

# Pair of strings (module prefix and local name).
type XaeStrPair = tuple[str, str]

# Lexical environment association list mapping bound symbols to runtime values.
type XaeLenv = list[tuple[str, Any]]

# Token stream or iterative formatter work stack of tagged items (tag-code . payload).
type XaeTaggedList = list[tuple[int, Any]]

# Interpreted callable (closure, builtin, or future) represented as a 0-arg descriptor thunk.
type XaeCallable = Callable[[], list[Any]]

# Result pair from high-level try helpers: (ok-bool . value-or-error-msg).
type XaeTryRes = tuple[bool, Any]

# Polymorphic predicate function type used by higher-order list helpers.
type XaePred[A] = Callable[[A], bool]

# Unforgeable marker tagging normal return values inside catch-return envelopes.
def xae_ok_sentinel():
    return None

# Unforgeable marker tagging (return-val ...) unwind envelopes inside catch-return.
def xae_ret_sentinel():
    return None

# Unforgeable marker tagging raised runtime errors across catch-return boundaries.
def xae_err_sentinel():
    return None

# Unforgeable cons-head marker distinguishing packed multi-values from ordinary lists.
def xae_mv_sentinel():
    return None

# Unforgeable vector-slot-0 marker identifying interpreted future thunks.
def xae_future_sentinel():
    return None

# Unwinds evaluation to the enclosing evaluator boundary with an error envelope.
def xae_raise(msg: str) -> Any:
    raise ReturnVal(cons(xae_err_sentinel, msg))

# Errors the compiled runtime reports WITHOUT a trailing newline (user (error ...) and parse-lisp errors): xa-try must return
# exactly the same string as compiled code, so these are carried as #(nonl msg) and unwrapped at the boundaries.
def xae_raise_nonl(msg: str) -> Any:
    raise ReturnVal(cons(xae_err_sentinel, [sym("nonl"), msg]))

# Unwraps the raw error string from either a plain message or a #(nonl msg) wrapper.
def xae_err_text(m):
    if vecp(m):
        return al_at(m, 1)
    else:
        return m

# Recognizes packed multi-value envelopes produced by (values ...) with 2+ results.
def xae_mvp(v) -> bool:
    return (pairp(v) and al_eq(head(v), xae_mv_sentinel))

# Truncates a multi-value envelope to its primary (first) value for single-value contexts.
def xae_single(v):
    if (pairp(v) and al_eq(head(v), xae_mv_sentinel)):
        return al_list_head_or(tail(v), None)
    else:
        return v

# Checks whether an integer fits in Alien's signed 61-bit tagged fixnum range.
def xae_fix61p(n):
    return (al_bool((n >= -1152921504606846976)) and al_bool((n <= 1152921504606846975)))

# Wraps an arbitrary-precision integer modulo 2^61 into signed 61-bit fixnum range.
def xae_to_fix61(n):
    if al_truthy(xae_fix61p(n)):
        return n
    else:
        m = (n % 2305843009213693952)
        if (m >= 1152921504606846976):
            return (m - 2305843009213693952)
        else:
            return m

# Interpreted closures and builtins are represented as native 0-arg pure closures
# returning a descriptor vector, so native functionp/vecp/pairp/mapp/pidp/eq/equal
# all behave with 100% exact parity without tag collisions or escaping effects.
# Precomputes closure dispatch bitmask: bit0=has-contracts, bit1=has-ptypes, bit2=has-ret-type.
def xae_clo_flags(reqs, ens, decs, ptypes, rt) -> int:
    f0 = (1 if ((not (reqs is None)) or (not (ens is None)) or (not (decs is None))) else 0)
    f1 = ((f0 | 2) if (not (ptypes is None)) else f0)
    has_rt = (
        al_bool((not (rt is None))) and
        (
            al_equal(rt, "any") or
            (al_equal(rt, "bool") or al_bool((not al_truthy(xae_pt_trivial_p(rt)))))
        )
    )
    if al_truthy(has_rt):
        return (f1 | 4)
    else:
        return f1

# Builds an interpreted closure carrying contracts plus parameter/return runtime type guards in a uniform 12-slot vector.
def xae_make_clo_t(params, body, lenv: XaeLenv, genv: list[Any], name, reqs, ens, decs, ptypes, rt) -> XaeCallable:
    desc = [
        sym("xae-clo"),
        params,
        body,
        lenv,
        genv,
        name,
        reqs,
        ens,
        decs,
        ptypes,
        rt,
        xae_clo_flags(reqs, ens, decs, ptypes, rt)
    ]
    return (lambda : desc)

# Builds an interpreted closure with requires, ensures, and decreases contracts (no runtime type guards).
def xae_make_clo_cd(params, body, lenv: XaeLenv, genv: list[Any], name, reqs, ens, decs) -> XaeCallable:
    return xae_make_clo_t(params, body, lenv, genv, name, reqs, ens, decs, None, None)

# Builds an interpreted closure with requires/ensures contracts and no decreases or type guards.
def xae_make_clo_c(params, body, lenv: XaeLenv, genv: list[Any], name, reqs, ens) -> XaeCallable:
    return xae_make_clo_cd(params, body, lenv, genv, name, reqs, ens, None)

# Builds a plain interpreted closure with no contracts or runtime type annotations.
def xae_make_clo(params, body, lenv: XaeLenv, genv: list[Any], name) -> XaeCallable:
    return xae_make_clo_c(params, body, lenv, genv, name, None, None)

# Wraps a builtin name in a zero-arg descriptor closure for uniform functionp/eq parity.
def xae_make_builtin(bname: str) -> XaeCallable:
    desc = [sym("xae-builtin"), bname]
    return (lambda : desc)

# Wraps a thunk closure and memoization id in a future descriptor closure.
def xae_make_future_id(fid: int, val) -> XaeCallable:
    desc = [xae_future_sentinel, val, fid]
    return (lambda : desc)

# Wraps a restored or uncached thunk in a future descriptor closure with id -1.
def xae_make_future(val) -> XaeCallable:
    return xae_make_future_id(-1, val)

# Recognizes interpreted future objects without misclassifying ordinary closures.
def xae_futurep(v) -> bool:
    return (
        (
            lambda desc:
                (vecp(desc) and (al_bool((al_len(desc) >= 2)) and al_eq(al_at(desc, 0), xae_future_sentinel)))
        )(v())
        if al_truthy(functionp(v))
        else None
    )

# genv = (vec bindings node peers crashed is-child structs stash env-id depth ctr chk fcache barrier try-depth nest-try)
# Reads the global symbol-to-value binding map from evaluator state.
def xae_genv_bindings(genv: list[Any]) -> XaeSymMap:
    return al_at(genv, 0)

# Reads the local distributed-actor node descriptor from evaluator state.
def xae_genv_node(genv: list[Any]):
    return al_at(genv, 1)

# Reads the map of connected remote actor peer nodes from evaluator state.
def xae_genv_peers(genv: list[Any]) -> dict[Any, Any]:
    return al_at(genv, 2)

# Reads the set of child actor pids that reported internal crash tags.
def xae_genv_crashed(genv: list[Any]) -> dict[Any, Any]:
    return al_at(genv, 3)

# Returns whether this evaluator instance runs inside a spawned child actor thread.
def xae_genv_is_child(genv: list[Any]) -> bool:
    return al_at(genv, 4)

# Reads the struct/ADT descriptor and type-declaration registry from evaluator state.
def xae_genv_structs(genv: list[Any]) -> XaeSymMap:
    return al_at(genv, 5)

# Reads the selective-receive mailbox stash of unmatched actor messages.
def xae_genv_stash(genv: list[Any]) -> list[Any]:
    return al_at(genv, 6)

# Reads the unique environment identity used to detect cross-environment closure calls.
def xae_genv_id(genv: list[Any]):
    return al_at(genv, 7)

# Returns t iff genv is a sandboxed pure macro-expansion environment where effectful builtins are forbidden.
def xae_genv_pure_p(genv: list[Any]) -> bool:
    gid = xae_genv_id(genv)
    return (pairp(gid) and al_eq(head(gid), sym("pure-env")))

# Reads the current non-tail evaluation nesting depth for recursion-limit enforcement.
def xae_genv_depth(genv: list[Any]) -> int:
    return al_at(genv, 8)

# Reads whether --check-contracts runtime contract checking is enabled.
def xae_genv_ctr(genv: list[Any]) -> bool:
    return al_at(genv, 9)

# Reads the (depth . pending-return-types) frame used for O(1)-stack typed tail calls.
def xae_genv_chk(genv: list[Any]):
    return al_at(genv, 10)

# Reads the (next-id . results-map) future memoization cache from evaluator state.
def xae_genv_fcache(genv: list[Any]):
    return al_at(genv, 11)

# 12: task barrier flag (t while evaluating a pmap/pmap-vec/pfold/force/par-let task body outside any catch-return of that body)
def xae_genv_barrier(genv: list[Any]) -> bool:
    return al_at(genv, 12)

# Reads the current xa-try nesting depth from evaluator state (0 outside xa-try).
def xae_genv_try_depth(genv: list[Any]) -> int:
    return al_at(genv, 13)

# Reads the cached native xa-try nestability probe result (0 unchecked, 1 nestable, -1 not nestable).
def xae_genv_nest_try(genv: list[Any]) -> int:
    return al_at(genv, 14)

# Reads the active with-arena nesting depth (capped at 64 for compiled-runtime parity).
def xae_genv_arena_depth(genv: list[Any]) -> int:
    return al_at(genv, 15)

# Returns non-zero once any hot pure builtin has been globally redefined, disabling direct fast paths.
def xae_genv_hot_redef(genv: list[Any]) -> int:
    return al_at(genv, 16)

# Returns updated evaluator state with a replaced global binding map.
def xae_genv_with_bindings(genv: list[Any], nb: XaeSymMap) -> list[Any]:
    return map_put(genv, 0, nb)

# Returns updated evaluator state with a replaced local distributed node descriptor.
def xae_genv_with_node(genv: list[Any], nn) -> list[Any]:
    return map_put(genv, 1, nn)

# Returns updated evaluator state with a replaced remote actor peer table.
def xae_genv_with_peers(genv: list[Any], np: dict[Any, Any]) -> list[Any]:
    return map_put(genv, 2, np)

# Returns updated evaluator state with a replaced crashed-child pid set.
def xae_genv_with_crashed(genv: list[Any], nc: dict[Any, Any]) -> list[Any]:
    return map_put(genv, 3, nc)

# Returns updated evaluator state with a replaced struct/ADT metadata registry.
def xae_genv_with_structs(genv: list[Any], ns: XaeSymMap) -> list[Any]:
    return map_put(genv, 5, ns)

# Returns updated evaluator state with a replaced selective-receive message stash.
def xae_genv_with_stash(genv: list[Any], nst: list[Any]) -> list[Any]:
    return map_put(genv, 6, nst)

# Returns updated evaluator state with a replaced non-tail recursion depth counter.
def xae_genv_with_depth(genv: list[Any], nd: int) -> list[Any]:
    return map_put(genv, 8, nd)

# Returns updated evaluator state with contract-checking mode toggled.
def xae_genv_with_ctr(genv: list[Any], nc: bool) -> list[Any]:
    return map_put(genv, 9, nc)

# Returns updated evaluator state with a replaced pending typed-return check frame.
def xae_genv_with_chk(genv: list[Any], nck) -> list[Any]:
    return map_put(genv, 10, nck)

# Returns updated evaluator state with a replaced future memoization cache.
def xae_genv_with_fcache(genv: list[Any], nfc) -> list[Any]:
    return map_put(genv, 11, nfc)

# Returns updated evaluator state with the parallel-task catch-return barrier flag updated.
def xae_genv_with_barrier(genv: list[Any], nb: bool) -> list[Any]:
    return map_put(genv, 12, nb)

# Returns updated evaluator state with a replaced xa-try nesting depth.
def xae_genv_with_try_depth(genv: list[Any], td: int) -> list[Any]:
    return map_put(genv, 13, td)

# Returns updated evaluator state with a replaced native xa-try nestability cache flag.
def xae_genv_with_nest_try(genv: list[Any], nt: int) -> list[Any]:
    return map_put(genv, 14, nt)

# Returns updated evaluator state with the active with-arena nesting depth updated.
def xae_genv_with_arena_depth(genv: list[Any], nad: int) -> list[Any]:
    return map_put(genv, 15, nad)

# Searches lexical bindings by symbol identity. Two entries per turn reduce loop overhead on misses.
def xae_lenv_find[K, V](sym_2: K, lenv: list[tuple[K, V]]) -> Any:
    if (lenv is None):
        return None
    else:
        ent = head(lenv)
        rest = tail(lenv)
        if al_eq(head(ent), sym_2):
            return ent
        elif (rest is None):
            return None
        else:
            next = head(rest)
            if al_eq(head(next), sym_2):
                return next
            else:
                return xae_lenv_find(sym_2, tail(rest))

# Private missing-binding marker keeps bound nil distinct from an absent global.
def xae_unbound_sentinel():
    return None

# Resolves lexical and global bindings before falling back to the unbound t/nil constants.
def xae_env_lookup(sym_2: str, lenv: XaeLenv, genv: list[Any]):
    ent = xae_lenv_find(sym_2, lenv)
    if al_truthy(ent):
        return tail(ent)
    else:
        v = al_map_get_or(xae_genv_bindings(genv), sym_2, xae_unbound_sentinel)
        if (not al_eq(v, xae_unbound_sentinel)):
            return v
        elif al_eq(sym_2, True):
            return True
        elif al_eq(sym_2, sym("nil")):
            return None
        else:
            return xae_raise(("Unbound symbol: " + str(sym_2)))

# Returns t iff sym is one of the hot pure builtins eligible for unshadowed direct dispatch in xae-eval-special-d.
def xae_hot_bi_p(sym_2: str) -> bool:
    __xar_case_k = sym_2
    if al_equal(__xar_case_k, sym("=")) or al_equal(__xar_case_k, sym("-")) or al_equal(__xar_case_k, sym("+")) or al_equal(__xar_case_k, sym("*")) or al_equal(__xar_case_k, sym("<")) or al_equal(__xar_case_k, sym(">")) or al_equal(__xar_case_k, sym("<=")) or al_equal(__xar_case_k, sym(">=")) or al_equal(__xar_case_k, sym("cons")) or al_equal(__xar_case_k, sym("car")) or al_equal(__xar_case_k, sym("cdr")) or al_equal(__xar_case_k, sym("list")) or al_equal(__xar_case_k, sym("apply")) or al_equal(__xar_case_k, sym("funcall")) or al_equal(__xar_case_k, sym("null")) or al_equal(__xar_case_k, sym("not")) or al_equal(__xar_case_k, sym("eq")) or al_equal(__xar_case_k, sym("fx+")) or al_equal(__xar_case_k, sym("fx-")) or al_equal(__xar_case_k, sym("fx=")) or al_equal(__xar_case_k, sym("fx<")) or al_equal(__xar_case_k, sym("fx>")) or al_equal(__xar_case_k, sym("fx<=")) or al_equal(__xar_case_k, sym("fx>=")) or al_equal(__xar_case_k, sym("f64+")) or al_equal(__xar_case_k, sym("f64-")):
        return True
    else:
        return None

# Inserts or overwrites a top-level symbol binding in the threaded global environment, invalidating hot-builtin fast paths if needed.
def xae_env_define_global(sym_2: str, val, genv: list[Any]) -> list[Any]:
    g1 = xae_genv_with_bindings(genv, map_put(xae_genv_bindings(genv), sym_2, val))
    if (al_num_eq(xae_genv_hot_redef(g1), 0) and al_truthy(xae_hot_bi_p(sym_2))):
        return map_put(g1, 16, 1)
    else:
        return g1

# Tests whether every element of a proper list satisfies a predicate (tail-recursive).
def xae_list_all_p[A](pred: XaePred[A], xs: list[A]) -> bool:
    if (xs is None):
        return True
    elif al_truthy(pred(head(xs))):
        return xae_list_all_p(pred, tail(xs))
    else:
        return None

# Tests whether any element of a proper list satisfies a predicate (tail-recursive).
def xae_list_any_p[A](pred: XaePred[A], xs: list[A]) -> bool:
    if (xs is None):
        return None
    elif al_truthy(pred(head(xs))):
        return True
    else:
        return xae_list_any_p(pred, tail(xs))

# Maps a function over a proper list using an accumulator (tail-recursive).
def xae_list_map_acc[A, B](f: Callable[[A], B], xs: list[A], acc: list[B]) -> list[B]:
    if (xs is None):
        return reverse(acc)
    else:
        return xae_list_map_acc(f, tail(xs), cons(f(head(xs)), acc))

# Counts elements of a proper list tail-recursively, returning -1 on improper/dotted tails.
def xae_proper_list_len_loop(xs, acc: int) -> int:
    if (xs is None):
        return acc
    elif pairp(xs):
        return xae_proper_list_len_loop(tail(xs), al_wrap((acc + 1)))
    else:
        return -1

# Verifies a value is a proper list and returns its length, raising a formatted error otherwise.
def xae_check_proper_list(xs, who: str) -> int:
    n = xae_proper_list_len_loop(xs, 0)
    if (n < 0):
        return xae_raise((who + ": expected proper list, got " + xae_format_sexp(xs)))
    else:
        return n

# Maps a runtime value to the compiler-parity type name used in error diagnostics.
def xae_type_name(v) -> str:
    if (v is None):
        return "nil"
    elif numberp(v):
        return "integer"
    elif pairp(v):
        return "pair"
    elif stringp(v):
        return "string"
    elif symbolp(v):
        return "symbol"
    elif al_truthy(xae_futurep(v)):
        return "object"
    elif al_truthy(functionp(v)):
        return "function"
    elif f64p(v):
        return "f64"
    elif vecp(v):
        return "vec"
    elif mapp(v):
        return "map"
    elif al_truthy(slicep(v)):
        return "slice"
    elif al_truthy(pidp(v)):
        return "pid"
    elif isinstance(v, list):
        return "i64-vec"
    elif isinstance(v, list):
        return "f64-vec"
    elif isinstance(v, list):
        return "f32-vec"
    elif isinstance(v, list):
        return "i32-vec"
    elif isinstance(v, list):
        return "u8-vec"
    else:
        return "object"

# Normalizes anonymous lambda/future/empty names to "function" for arity mismatch messages.
def xae_arity_display_name(fn_name) -> str:
    if ((fn_name is None) or
        al_equal(fn_name, "") or
        al_equal(fn_name, "<lambda>") or
        al_equal(fn_name, "<future>")):
        return "function"
    else:
        return fn_name

# Raises an exact-arity mismatch error matching the compiled runtime's diagnostic format.
def xae_raise_arity(fn_name, expected: int, got: int) -> Any:
    return xae_raise(("Arity mismatch: " + xae_arity_display_name(fn_name) + " expects " + str(expected) + (" argument, got " if al_num_eq(expected, 1) else " arguments, got ") + str(got)))

# Raises a minimum-arity mismatch error for variadic callables like funcall and apply.
def xae_raise_arity_min(fn_name, min_n: int, got: int) -> Any:
    return xae_raise(("Arity mismatch: " + xae_arity_display_name(fn_name) + " expects at least " + str(min_n) + (" argument, got " if al_num_eq(min_n, 1) else " arguments, got ") + str(got)))

# Tests whether a list has strictly more than a threshold number of pairs without scanning the full tail.
def xae_len_gt_p(xs, lim: int) -> bool:
    if (lim <= 0):
        return pairp(xs)
    elif pairp(xs):
        return xae_len_gt_p(tail(xs), al_wrap((lim - 1)))
    else:
        return None

# Enforces zero-argument arity for nullary builtins.
def xae_arity0(args, name):
    if (args is None):
        return None
    else:
        return xae_raise_arity("function", 0, xae_proper_list_len_loop(args, 0))

# Enforces unary arity and extracts the single argument for 1-arg builtins.
def xae_arity1(args, name):
    if (pairp(args) and (tail(args) is None)):
        return head(args)
    else:
        return xae_raise_arity("function", 1, xae_proper_list_len_loop(args, 0))

# Enforces binary arity for 2-arg builtins.
def xae_arity2(args, name):
    if (pairp(args) and pairp(tail(args)) and (tail(tail(args)) is None)):
        return args
    else:
        return xae_raise_arity("function", 2, xae_proper_list_len_loop(args, 0))

# Enforces ternary arity for 3-arg builtins.
def xae_arity3(args, name):
    if (pairp(args) and
        pairp(tail(args)) and
        pairp(tail(tail(args))) and
        (tail(tail(tail(args))) is None)):
        return args
    else:
        return xae_raise_arity("function", 3, xae_proper_list_len_loop(args, 0))

# Enforces 4-argument arity for 4-arg builtins.
def xae_arity4(args, name):
    if (pairp(args) and
        pairp(tail(args)) and
        pairp(tail(tail(args))) and
        pairp(tail(tail(tail(args)))) and
        (tail(tail(tail(tail(args)))) is None)):
        return args
    else:
        return xae_raise_arity("function", 4, xae_proper_list_len_loop(args, 0))

# Validates that a builtin argument is an integer (fixnum or BigInt).
def xae_expect_int(v, name):
    if numberp(v):
        return v
    else:
        return xae_raise("Expected integer")

# Validates that an index argument is a 61-bit fixnum, rejecting BigInt indices for AOT parity.
def xae_expect_idx(v, name):
    if (numberp(v) and al_truthy(xae_fix61p(v))):
        return v
    else:
        return xae_raise("Expected integer")

# Validates that a value is an integer within signed 64-bit raw i64 range, raising overflow or type error.
def xae_expect_i64(v, name):
    if al_truthy(xae_fix64p(v)):
        return v
    elif numberp(v):
        return xae_raise("i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)")
    else:
        return xae_raise(("Type error: expected i64, got " + xae_type_name(v)))

# Validates that a builtin argument is a string.
def xae_expect_str(v, name):
    if stringp(v):
        return v
    else:
        return xae_raise("Expected string")

# Validates that an argument is a vector, matching compiled runtime error messages per caller builtin.
def xae_expect_vec(v, name):
    if vecp(v):
        return v
    elif (al_equal(name, "vec-ref") or al_equal(name, "vec-set")):
        return xae_raise((name + " expects vec, got " + xae_type_name(v)))
    elif al_equal(name, "vec-len"):
        return xae_raise("Index out of bounds")
    elif al_equal(name, "pmap-vec"):
        return xae_raise("Runtime type error")
    else:
        return xae_raise("Expected vector")

# Validates that a builtin argument is a map.
def xae_expect_map(v, name):
    if mapp(v):
        return v
    else:
        return xae_raise("Expected map")

# Validates that a builtin argument is an actor pid.
def xae_expect_pid(v, name):
    if al_truthy(pidp(v)):
        return v
    else:
        return xae_raise("Expected pid")

# Validates that a builtin argument is a byte slice.
def xae_expect_slice(v, name):
    if al_truthy(slicep(v)):
        return v
    else:
        return xae_raise("Expected slice")

# Validates that an argument is numeric (f64 or integer) with caller-specific type error parity.
def xae_expect_f64num(v, name):
    if (f64p(v) or numberp(v)):
        return v
    elif (al_equal(name, "f64-vec-from-list") or al_equal(name, "f64-vec-set")):
        return xae_raise(("expected an f64 value, got " + xae_type_name(v)))
    else:
        return xae_raise("Expected integer")

# Validates that a proper list contains only strings.
def xae_check_str_list(xs, who):
    if (xs is None):
        return True
    elif pairp(xs):
        xae_expect_str(head(xs), who)
        return xae_check_str_list(tail(xs), who)
    else:
        return xae_raise((who + " expects proper list of strings"))

# Validates string elements for >1030-arg string-append calls with compiler-parity diagnostics.
def xae_check_str_list_long(xs):
    if (xs is None):
        return True
    elif pairp(xs):
        if stringp(head(xs)):
            return xae_check_str_list_long(tail(xs))
        else:
            return xae_raise(("string-append expects strings, got " + xae_type_name(head(xs))))
    else:
        return xae_raise("Expected string")

# Validates that a proper list contains only symbols (used by export and macro forms).
def xae_check_sym_list(xs, who):
    if (xs is None):
        return True
    elif pairp(xs):
        if symbolp(head(xs)):
            return xae_check_sym_list(tail(xs), who)
        else:
            return xae_raise((who + " expects symbol, got " + xae_format_sexp(head(xs))))
    else:
        return xae_raise((who + " expects proper list of symbols"))

# Maps escapable ASCII control/quote/backslash byte codes to their Lisp string-literal escapes.
def xae_esc_char(cc: int, ch: str) -> str:
    __xar_case_k = cc
    if al_equal(__xar_case_k, 92):
        return "\\\\"
    elif al_equal(__xar_case_k, 34):
        return "\\\""
    elif al_equal(__xar_case_k, 10):
        return "\\n"
    elif al_equal(__xar_case_k, 9):
        return "\\t"
    elif al_equal(__xar_case_k, 13):
        return "\\r"
    else:
        return ch

# Tail-recursively scans string bytes and wraps the escaped text in double quotes.
def xae_esc_loop(s: str, idx: int, lim: int, acc: XaeStrList) -> str:
    if (idx >= lim):
        return bytes_concat(reverse(cons("\"", acc)))
    else:
        cc = al_at(s, idx)
        rep = (
            xae_esc_char(cc, "")
            if (al_num_eq(cc, 92) or
                al_num_eq(cc, 34) or
                al_num_eq(cc, 10) or
                al_num_eq(cc, 9) or
                al_num_eq(cc, 13))
            else string_ref(s, idx)
        )
        return xae_esc_loop(s, al_wrap((idx + 1)), lim, cons(rep, acc))

# Formats a string as a double-quoted Lisp literal with standard backslash escapes.
def xae_escape_str(s: str) -> str:
    return xae_esc_loop(s, 0, al_len(s), ["\""])

# Recognizes 2-element (quote x) lists so the formatter prints them using shorthand 'x syntax.
def xae_is_quote_form(v) -> bool:
    return (
        pairp(v) and
        (al_eq(head(v), sym("quote")) and (pairp(tail(v)) and al_bool((tail(tail(v)) is None))))
    )

# Splits a pair chain into reversed proper elements and its final tail (nil or dotted cdr).
def xae_collect_list(cur, acc: list[Any]) -> tuple[list[Any], Any]:
    if pairp(cur):
        return xae_collect_list(tail(cur), cons(head(cur), acc))
    else:
        return cons(acc, cur)

# Pushes reversed list elements separated by spaces onto the iterative formatter work stack.
def xae_push_rev_elems(relems: list[Any], stk: XaeTaggedList) -> XaeTaggedList:
    if (relems is None):
        return stk
    else:
        s1 = cons(cons(1, head(relems)), stk)
        nxt = tail(relems)
        if (nxt is None):
            return s1
        else:
            return xae_push_rev_elems(nxt, cons(cons(0, " "), s1))

# Pushes vector elements in index order separated by spaces onto the iterative formatter stack.
def xae_push_vec_elems(v: list[Any], idx: int, stk: XaeTaggedList) -> XaeTaggedList:
    if (idx < 0):
        return stk
    else:
        s1 = cons(cons(1, al_at(v, idx)), stk)
        if al_num_eq(idx, 0):
            return s1
        else:
            return xae_push_vec_elems(v, al_wrap((idx - 1)), cons(cons(0, " "), s1))

# Stack-driven iterative S-expression serializer matching native format-sexp plus #<fn>/#<future>.
def xae_fmt_loop(stk: XaeTaggedList, out: XaeStrList) -> str:
    if (stk is None):
        return bytes_concat(reverse(out))
    else:
        top = head(stk)
        rem = tail(stk)
        tag = head(top)
        item = tail(top)
        if al_num_eq(tag, 0):
            return xae_fmt_loop(rem, cons(item, out))
        elif (item is None):
            return xae_fmt_loop(rem, cons("nil", out))
        elif symbolp(item):
            return xae_fmt_loop(rem, cons(xa_std_sym_repr(str(item)), out))
        elif numberp(item):
            return xae_fmt_loop(rem, cons(str(item), out))
        elif stringp(item):
            return xae_fmt_loop(rem, cons(xae_escape_str(item), out))
        elif vecp(item):
            n = al_len(item)
            s1 = cons(cons(0, ")"), rem)
            s2 = xae_push_vec_elems(item, al_wrap((n - 1)), s1)
            return xae_fmt_loop(s2, cons("#(", out))
        elif mapp(item):
            return xae_fmt_loop(rem, cons(("#<map:" + str(al_len(item)) + ">"), out))
        elif al_truthy(pidp(item)):
            return xae_fmt_loop(rem, cons(format_sexp(item), out))
        elif f64p(item):
            return xae_fmt_loop(rem, cons(str(item), out))
        elif (isinstance(item, list) or
            isinstance(item, list) or
            isinstance(item, list) or
            isinstance(item, list) or
            isinstance(item, list)):
            return xae_fmt_loop(rem, cons(format_sexp(item), out))
        elif al_truthy(slicep(item)):
            return xae_fmt_loop(rem, cons(xae_escape_str(str(item)), out))
        elif al_truthy(functionp(item)):
            return xae_fmt_loop(rem, cons(("#<future>" if al_truthy(xae_futurep(item)) else "#<fn>"), out))
        elif pairp(item):
            if al_truthy(xae_is_quote_form(item)):
                return xae_fmt_loop(cons(cons(1, head(tail(item))), rem), cons("'", out))
            else:
                col = xae_collect_list(item, None)
                relems = head(col)
                tail_2 = tail(col)
                s1 = cons(cons(0, ")"), rem)
                s2 = (s1 if (tail_2 is None) else cons(cons(0, " . "), cons(cons(1, tail_2), s1)))
                s3 = xae_push_rev_elems(relems, s2)
                return xae_fmt_loop(s3, cons("(", out))
        else:
            return xae_fmt_loop(rem, cons("#<obj>", out))

# Formats any Alien runtime value into its canonical S-expression string representation.
def xae_format_sexp(val) -> str:
    return xae_fmt_loop([cons(1, val)], None)

# Tail-recursively builds an indentation string using 8-space chunks to minimize consing.
def xae_spaces_loop(n: int, acc: XaeStrList) -> str:
    if (n <= 0):
        return bytes_concat(acc)
    elif (n >= 8):
        return xae_spaces_loop(al_wrap((n - 8)), cons("        ", acc))
    else:
        return xae_spaces_loop(al_wrap((n - 1)), cons(" ", acc))

# Returns a string of n ASCII spaces for pretty-printer indentation.
def xae_spaces(n: int) -> str:
    return xae_spaces_loop(n, None)

# Formats a list of values with xae-format-sexp joined by a fixed separator string.
def xae_fmt_list_sep(xs: list[Any], sep: str, acc: XaeStrList) -> str:
    if (xs is None):
        return bytes_concat(reverse(acc))
    else:
        s = xae_format_sexp(head(xs))
        nxt = tail(xs)
        if (nxt is None):
            return bytes_concat(reverse(cons(s, acc)))
        else:
            return xae_fmt_list_sep(nxt, sep, cons(sep, cons(s, acc)))

# Formats each sub-form with xae-format-pretty prefixed by a newline-plus-indent pad.
def xae_fmt_pretty_items(xs: list[Any], ind: int, pad: str, acc: XaeStrList) -> str:
    if (xs is None):
        return bytes_concat(reverse(acc))
    else:
        s = (pad + xae_format_pretty(head(xs), ind))
        return xae_fmt_pretty_items(tail(xs), ind, pad, cons(s, acc))

# 88-column pretty printer for def/let/par-let/if/progn forms matching native format-program.
def xae_format_pretty(val, ind: int) -> str:
    if (pairp(val) and
        (al_eq(head(val), sym("defun")) or
            al_eq(head(val), sym("defun-local")) or
            al_eq(head(val), sym("def")) or
            al_eq(head(val), sym("def-")))):
        n = xae_proper_list_len_loop(val, 0)
        if (n >= 4):
            kw = str(head(val))
            nm = xae_format_sexp(nth(1, val))
            ps = nth(2, val)
            pstr = xae_format_sexp(ps)
            body = tail(tail(tail(val)))
            hdr = ("(" + kw + " " + nm + " " + pstr)
            flat = (hdr + " " + xae_fmt_list_sep(body, " ", None) + ")")
            if (al_wrap((al_len(flat) + ind)) <= 88):
                return flat
            else:
                nind = al_wrap((ind + 2))
                pad = ("\n" + xae_spaces(nind))
                return (hdr + xae_fmt_pretty_items(body, nind, pad, None) + ")")
        else:
            return xae_format_sexp(val)
    else:
        flat = xae_format_sexp(val)
        if ((al_wrap((al_len(flat) + ind)) <= 88) or (not pairp(val))):
            return flat
        else:
            n = xae_proper_list_len_loop(val, 0)
            if (n < 0):
                return flat
            else:
                hd = head(val)
                nind = al_wrap((ind + 2))
                pad = ("\n" + xae_spaces(nind))
                if ((al_eq(hd, sym("let")) or al_eq(hd, sym("par-let"))) and (n >= 3) and pairp(nth(1, val))):
                    kw = str(hd)
                    bnds = nth(1, val)
                    bindind = al_wrap((ind + (6 if al_eq(hd, sym("let")) else 10)))
                    bpad = ("\n" + xae_spaces(bindind))
                    first_b = xae_format_pretty(head(bnds), bindind)
                    rest_b = xae_fmt_pretty_items(tail(bnds), bindind, bpad, None)
                    body = tail(tail(val))
                    return ("(" + kw + " (" + first_b + rest_b + ")" + xae_fmt_pretty_items(body, nind, pad, None) + ")")
                elif (al_eq(hd, sym("if")) and (al_num_eq(n, 3) or al_num_eq(n, 4))):
                    tst = xae_format_pretty(nth(1, val), al_wrap((ind + 4)))
                    thn = xae_format_pretty(nth(2, val), nind)
                    if al_num_eq(n, 4):
                        return ("(if " + tst + pad + thn + pad + xae_format_pretty(nth(3, val), nind) + ")")
                    else:
                        return ("(if " + tst + pad + thn + ")")
                elif (al_eq(hd, sym("progn")) and (n >= 2)):
                    return ("(progn" + xae_fmt_pretty_items(tail(val), nind, pad, None) + ")")
                else:
                    return flat

# Formats top-level forms separated by blank lines with a single trailing newline.
def xae_format_program_loop(forms: list[Any], acc: XaeStrList) -> str:
    if (forms is None):
        return bytes_concat(reverse(cons("\n", acc)))
    else:
        s = xae_format_pretty(head(forms), 0)
        nxt = tail(forms)
        if (nxt is None):
            return xae_format_program_loop(nxt, cons(s, acc))
        else:
            return xae_format_program_loop(nxt, cons("\n\n", cons(s, acc)))

# Validates a proper list of forms and pretty-prints them as a complete Alien source file.
def xae_format_program(forms) -> str:
    xae_check_proper_list(forms, "format-program")
    if (forms is None):
        return ""
    else:
        return xae_format_program_loop(forms, None)

# Tests whether an ASCII byte code is S-expression whitespace (space, tab, LF, CR).
def xae_is_ws(cc: int) -> bool:
    return (
        al_bool(al_num_eq(cc, 32)) or
        (al_bool(al_num_eq(cc, 9)) or (al_bool(al_num_eq(cc, 10)) or al_bool(al_num_eq(cc, 13))))
    )

# Tests whether an ASCII byte code terminates an unquoted atom token.
def xae_is_delim(cc: int) -> bool:
    return al_or(
        xae_is_ws(cc),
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

# Advances the scanner index past a semicolon line comment up to the terminating newline or EOF.
def xae_skip_comment(s: str, idx: int, n: int) -> int:
    if (idx >= n):
        return idx
    elif al_num_eq(al_at(s, idx), 10):
        return idx
    else:
        return xae_skip_comment(s, al_wrap((idx + 1)), n)

# Advances the scanner index across an unquoted symbol or numeric atom until the next delimiter.
def xae_scan_atom(s: str, idx: int, n: int) -> int:
    if (idx >= n):
        return idx
    elif al_truthy(xae_is_delim(al_at(s, idx))):
        return idx
    else:
        return xae_scan_atom(s, al_wrap((idx + 1)), n)

# Translates backslash escape characters inside string and |symbol| literals.
def xae_unesc_char(cc: int, ch: str) -> str:
    __xar_case_k = cc
    if al_equal(__xar_case_k, 110):
        return "\n"
    elif al_equal(__xar_case_k, 116):
        return "\t"
    elif al_equal(__xar_case_k, 114):
        return "\r"
    elif al_equal(__xar_case_k, 34):
        return "\""
    elif al_equal(__xar_case_k, 92):
        return "\\"
    else:
        return ch

# Scans a quoted string or |...| escaped symbol until its matching terminator, raising on EOF.
def xae_scan_str(s: str, idx: int, n: int, seg_start: int, acc: XaeStrList, term: int) -> tuple[int, str]:
    if (idx >= n):
        return xae_raise(("Unterminated string literal" if al_num_eq(term, 34) else "Unterminated |symbol|"))
    else:
        cc = al_at(s, idx)
        if al_num_eq(cc, term):
            acc2 = (cons(al_sub(s, seg_start, idx), acc) if (idx > seg_start) else acc)
            return cons(al_wrap((idx + 1)), bytes_concat(reverse(acc2)))
        elif (al_num_eq(cc, 92) and (al_wrap((idx + 1)) < n)):
            acc2 = (cons(al_sub(s, seg_start, idx), acc) if (idx > seg_start) else acc)
            ncc = al_at(s, al_wrap((idx + 1)))
            rep = (
                xae_unesc_char(ncc, "")
                if (al_num_eq(ncc, 110) or
                    al_num_eq(ncc, 116) or
                    al_num_eq(ncc, 114) or
                    al_num_eq(ncc, 34) or
                    al_num_eq(ncc, 92))
                else string_ref(s, al_wrap((idx + 1)))
            )
            return xae_scan_str(s, al_wrap((idx + 2)), n, al_wrap((idx + 2)), cons(rep, acc2), term)
        else:
            return xae_scan_str(s, al_wrap((idx + 1)), n, seg_start, acc, term)

# Token kinds: 1=LPAREN, 2=RPAREN, 3=QUOTE, 4=STR, 5=ATOM, 6=HASH_LPAREN, 7=QUASIQUOTE, 8=UNQUOTE, 9=UNQUOTE_SPLICING, 10=|SYMBOL|
# Lexes Alien source text into tagged tokens covering parens, #(...), quotes, strings, |syms|, and atoms.
def xae_tok_loop(s: str, idx: int, n: int, acc: XaeTaggedList) -> XaeTaggedList:
    if (idx >= n):
        return reverse(acc)
    else:
        cc = al_at(s, idx)
        if al_truthy(xae_is_ws(cc)):
            return xae_tok_loop(s, al_wrap((idx + 1)), n, acc)
        elif al_num_eq(cc, 59):
            return xae_tok_loop(s, xae_skip_comment(s, al_wrap((idx + 1)), n), n, acc)
        elif (al_num_eq(cc, 35) and (al_wrap((idx + 1)) < n) and al_num_eq(al_at(s, al_wrap((idx + 1))), 40)):
            return xae_tok_loop(s, al_wrap((idx + 2)), n, cons(cons(6, None), acc))
        elif al_num_eq(cc, 40):
            return xae_tok_loop(s, al_wrap((idx + 1)), n, cons(cons(1, None), acc))
        elif al_num_eq(cc, 41):
            return xae_tok_loop(s, al_wrap((idx + 1)), n, cons(cons(2, None), acc))
        elif al_num_eq(cc, 39):
            return xae_tok_loop(s, al_wrap((idx + 1)), n, cons(cons(3, None), acc))
        elif al_num_eq(cc, 96):
            return xae_tok_loop(s, al_wrap((idx + 1)), n, cons(cons(7, None), acc))
        elif al_num_eq(cc, 44):
            if ((al_wrap((idx + 1)) < n) and al_num_eq(al_at(s, al_wrap((idx + 1))), 64)):
                return xae_tok_loop(s, al_wrap((idx + 2)), n, cons(cons(9, None), acc))
            else:
                return xae_tok_loop(s, al_wrap((idx + 1)), n, cons(cons(8, None), acc))
        elif al_num_eq(cc, 34):
            res = xae_scan_str(s, al_wrap((idx + 1)), n, al_wrap((idx + 1)), None, 34)
            return xae_tok_loop(s, head(res), n, cons(cons(4, tail(res)), acc))
        elif al_num_eq(cc, 124):
            res = xae_scan_str(s, al_wrap((idx + 1)), n, al_wrap((idx + 1)), None, 124)
            return xae_tok_loop(s, head(res), n, cons(cons(10, tail(res)), acc))
        else:
            end = xae_scan_atom(s, idx, n)
            return xae_tok_loop(s, end, n, cons(cons(5, al_sub(s, idx, end)), acc))

# Checks whether every byte in a string slice is an ASCII decimal digit.
def xae_all_digits(s: str, idx: int, n: int) -> bool:
    if (idx >= n):
        return True
    else:
        cc = al_at(s, idx)
        if ((cc < 48) or (cc > 57)):
            return None
        else:
            return xae_all_digits(s, al_wrap((idx + 1)), n)

# Recognizes optional-minus decimal integer literals for exact Fixnum/BigInt parsing.
def xae_is_int_str(s: str) -> bool:
    n = al_len(s)
    if al_num_eq(n, 0):
        return None
    else:
        c0 = al_at(s, 0)
        if (al_num_eq(c0, 45) and (n > 1)):
            return xae_all_digits(s, 1, n)
        else:
            return xae_all_digits(s, 0, n)

# f64 literal token: [+-]? D+ ( "." D+ )? ( [eE] [+-]? D+ )? with a fraction or an exponent (1.5 -0.5 1e5 1.0e+22);
# "1." ".5" "1e" "e5" "1.2.3" "0x1f" "a.b" stay symbols. Same grammar as the runtime reader / xa-std-fl-lit-p.
# Advances past a run of ASCII decimal digits while matching the f64 literal grammar.
def xae_fl_digits(s: str, i: int, n: int) -> int:
    if (i >= n):
        return i
    else:
        c = al_at(s, i)
        if ((c >= 48) and (c <= 57)):
            return xae_fl_digits(s, (i + 1), n)
        else:
            return i

# Parses an optional [eE][+-]?D+ float exponent suffix, returning -1 if the exponent has no digits.
def xae_fl_exp_end(s: str, i: int, n: int) -> int:
    if ((i < n) and (al_equal(al_at(s, i), 101) or al_equal(al_at(s, i), 69))):
        j = (
            (i + 2)
            if (((i + 1) < n) and (al_equal(al_at(s, (i + 1)), 45) or al_equal(al_at(s, (i + 1)), 43)))
            else (i + 1)
        )
        k = xae_fl_digits(s, j, n)
        if al_equal(k, j):
            return -1
        else:
            return k
    else:
        return i

# Validates the runtime f64 literal grammar so invalid forms like 1. or .5 remain symbols.
def xae_fl_lit_p(s: str) -> bool:
    n = al_len(s)
    c0 = (al_at(s, 0) if (n > 0) else 0)
    i1 = (1 if (al_equal(c0, 45) or al_equal(c0, 43)) else 0)
    e1 = xae_fl_digits(s, i1, n)
    if al_equal(e1, i1):
        return None
    else:
        dot = (al_bool((e1 < n)) and al_equal(al_at(s, e1), 46))
        e2 = (xae_fl_digits(s, (e1 + 1), n) if al_truthy(dot) else e1)
        if (al_truthy(dot) and al_equal(e2, (e1 + 1))):
            return None
        else:
            e3 = xae_fl_exp_end(s, e2, n)
            return ((dot if al_truthy(dot) else al_bool((e3 > e2))) if al_equal(e3, n) else None)

# Converts a bare atom token into nil, t, Fixnum/BigInt, f64, dotted-pair sentinel, or symbol.
def xae_parse_atom(s: str):
    low = string_downcase(s)
    if al_equal(low, "nil"):
        return None
    elif al_equal(low, "t"):
        return True
    elif al_truthy(xae_is_int_str(s)):
        return al_int(s)
    elif al_truthy(xae_fl_lit_p(s)):
        return f64(s)
    elif al_equal(s, "."):
        return xae_dot_marker()
    else:
        return string_to_symbol(s)

# Applies stacked prefix reader macros (', `, ,, ,@) around a parsed datum from innermost outward.
def xae_wrap_quotes(val, qs: list[int]):
    if (qs is None):
        return val
    else:
        q = head(qs)
        if al_num_eq(q, 7):
            return xae_wrap_quotes([sym("quasiquote"), val], tail(qs))
        elif al_num_eq(q, 8):
            return xae_wrap_quotes([sym("unquote"), val], tail(qs))
        elif al_num_eq(q, 9):
            return xae_wrap_quotes([sym("unquote-splicing"), val], tail(qs))
        else:
            return xae_wrap_quotes([sym("quote"), val], tail(qs))

# A bare unescaped "." token is the dotted-pair marker (an f64 NaN: no token can produce one); the quoted tokens |.| and
# (quote .) are ordinary symbols. A marker that is not the penultimate item of a list turns back into the symbol '.
def xae_dot_marker() -> float:
    return al_div(float(f64(0)), float(f64(0)))

# Detects the NaN dotted-pair sentinel produced exclusively by an unescaped bare "." token.
def xae_dot_p(x) -> bool:
    return (f64p(x) and al_bool((not al_num_eq(x, x))))

# Converts a non-structural dotted-pair sentinel back into the ordinary symbol '.
def xae_undot(x):
    if al_truthy(xae_dot_p(x)):
        return sym(".")
    else:
        return x

# Reverses accumulated frame elements while restoring any non-structural dot sentinels to symbols.
def xae_fix_dots(ritems: list[Any], acc: list[Any]) -> list[Any]:
    if (ritems is None):
        return acc
    else:
        return xae_fix_dots(tail(ritems), cons(xae_undot(head(ritems)), acc))

# Reverses elements before a penultimate dot onto the dotted tail cdr.
def xae_build_dotted_rev(ritems: list[Any], acc):
    if (ritems is None):
        return acc
    else:
        return xae_build_dotted_rev(tail(ritems), cons(xae_undot(head(ritems)), acc))

# Checks whether a reversed frame ends with the valid dotted-pair pattern (a ... . b).
def xae_has_dot_penult(ritems: list[Any]) -> bool:
    return (
        (
            (xae_dot_p(head(tail(ritems))) if pairp(tail(tail(ritems))) else None)
            if pairp(tail(ritems))
            else None
        )
        if pairp(ritems)
        else None
    )

# Finalizes a closed list or #(...) vector frame, rejecting dotted pairs inside vector literals.
def xae_close_frame(fkind: int, ritems: list[Any]):
    if al_num_eq(fkind, 2):
        if al_truthy(xae_has_dot_penult(ritems)):
            return xae_raise("Dotted pair syntax not allowed inside vector literal")
        else:
            return vec(*(xae_fix_dots(ritems, None)))
    elif al_truthy(xae_has_dot_penult(ritems)):
        return xae_build_dotted_rev(tail(tail(ritems)), xae_undot(head(ritems)))
    else:
        return xae_fix_dots(ritems, None)

# Wraps a completed datum in any pending prefix quotes and appends it to the active parser frame.
def xae_parse_attach(val, stk: list[list[Any]], kstk: list[int], qstk: list[list[int]], toks: XaeTaggedList) -> list[Any]:
    qs = head(qstk)
    w = xae_wrap_quotes((xae_undot(val) if (not (qs is None)) else val), qs)
    nstk = cons(cons(w, head(stk)), tail(stk))
    nqstk = cons(None, tail(qstk))
    return xae_parse_loop(toks, nstk, kstk, nqstk)

# kstk kinds: 0=TOP, 1=LIST, 2=VEC
# Iterative shift-reduce S-expression parser enforcing balanced frames, quotes, and dotted-pair rules.
def xae_parse_loop(toks: XaeTaggedList, stk: list[list[Any]], kstk: list[int], qstk: list[list[int]]) -> list[Any]:
    if (toks is None):
        if (pairp(tail(stk)) or (not (head(qstk) is None))):
            return xae_raise("Unclosed '(' or '#(' or dangling quote")
        else:
            return xae_fix_dots(head(stk), None)
    else:
        tok = head(toks)
        rem = tail(toks)
        kind = head(tok)
        val = tail(tok)
        __xar_case_k = kind
        if al_equal(__xar_case_k, 3):
            return xae_parse_loop(rem, stk, kstk, cons(cons(3, head(qstk)), tail(qstk)))
        elif al_equal(__xar_case_k, 7):
            return xae_parse_loop(rem, stk, kstk, cons(cons(7, head(qstk)), tail(qstk)))
        elif al_equal(__xar_case_k, 8):
            return xae_parse_loop(rem, stk, kstk, cons(cons(8, head(qstk)), tail(qstk)))
        elif al_equal(__xar_case_k, 9):
            return xae_parse_loop(rem, stk, kstk, cons(cons(9, head(qstk)), tail(qstk)))
        elif al_equal(__xar_case_k, 1):
            return xae_parse_loop(rem, cons(None, stk), cons(1, kstk), cons(None, qstk))
        elif al_equal(__xar_case_k, 6):
            return xae_parse_loop(rem, cons(None, stk), cons(2, kstk), cons(None, qstk))
        elif al_equal(__xar_case_k, 2):
            if (tail(stk) is None):
                return xae_raise("Unexpected ')'")
            elif (not (head(qstk) is None)):
                return xae_raise("Dangling quote before ')'")
            else:
                closed = xae_close_frame(head(kstk), head(stk))
                return xae_parse_attach(closed, tail(stk), tail(kstk), tail(qstk), rem)
        elif al_equal(__xar_case_k, 4):
            return xae_parse_attach(val, stk, kstk, qstk, rem)
        elif al_equal(__xar_case_k, 10):
            return xae_parse_attach(string_to_symbol(val), stk, kstk, qstk, rem)
        else:
            return xae_parse_attach(xae_parse_atom(val), stk, kstk, qstk, rem)

# The compiler merges identical string / BigInt literals into one constant, so
# (eq "ab" "ab") is t in compiled code: intern literals per source text.
def xae_intern_toks(toks: XaeTaggedList, m: dict[Any, Any], acc: XaeTaggedList) -> XaeTaggedList:
    if (toks is None):
        return reverse(acc)
    else:
        tok = head(toks)
        kind = head(tok)
        val = tail(tok)
        if al_num_eq(kind, 4):
            hit = m.get(val)
            if (hit is None):
                return xae_intern_toks(tail(toks), map_put(m, val, [val]), cons(tok, acc))
            else:
                return xae_intern_toks(tail(toks), m, cons(cons(4, head(hit)), acc))
        elif (al_num_eq(kind, 5) and (al_len(val) >= 19) and al_truthy(xae_is_int_str(val))):
            n = al_int(val)
            key = [sym("big"), val]
            hit = m.get(key)
            if (hit is None):
                return xae_intern_toks(tail(toks), map_put(m, key, [n]), cons(cons(4, n), acc))
            else:
                return xae_intern_toks(tail(toks), m, cons(cons(4, head(hit)), acc))
        else:
            return xae_intern_toks(tail(toks), m, cons(tok, acc))

# Return the byte offset immediately after an optional Unix `#!` shebang line at offset 0 (0 if absent).
def xae_skip_shebang(s: str, n: int) -> int:
    if ((n >= 2) and al_num_eq(al_at(s, 0), 35) and al_num_eq(al_at(s, 1), 33)):
        nl = xae_skip_comment(s, 2, n)
        if (nl < n):
            return al_wrap((nl + 1))
        else:
            return n
    else:
        return 0

# Tokenizes, interns string/BigInt literals for eq parity, and parses Alien source into a form list.
def xae_parse_lisp(src: str) -> list[Any]:
    n = al_len(src)
    start = xae_skip_shebang(src, n)
    toks = xae_intern_toks(xae_tok_loop(src, start, n, None), {}, None)
    return xae_parse_loop(toks, [None], [0], [None])

# Pushes vector elements onto an iterative work stack.
def xae_push_vec_work[A](v: list[A], idx: int, stk: list[A]) -> list[A]:
    if (idx < 0):
        return stk
    else:
        return xae_push_vec_work(v, al_wrap((idx - 1)), cons(al_at(v, idx), stk))

# Pushes map keys and values onto an iterative work stack.
def xae_push_map_work[K, V](m: dict[K, V], ks: list[K], stk: list[Any]) -> list[Any]:
    if (ks is None):
        return stk
    else:
        k0 = head(ks)
        return xae_push_map_work(m, tail(ks), cons(k0, cons(m.get(k0), stk)))

# Iteratively verifies that a value graph contains only pure immutable data (no closures or futures).
def xae_pure_loop(stk: list[Any]) -> bool:
    if (stk is None):
        return True
    else:
        item = head(stk)
        rem = tail(stk)
        if ((item is None) or
            numberp(item) or
            stringp(item) or
            symbolp(item) or
            al_truthy(pidp(item)) or
            f64p(item) or
            al_truthy(slicep(item)) or
            isinstance(item, list) or
            isinstance(item, list) or
            isinstance(item, list) or
            isinstance(item, list) or
            isinstance(item, list)):
            return xae_pure_loop(rem)
        elif pairp(item):
            return xae_pure_loop(cons(head(item), cons(tail(item), rem)))
        elif vecp(item):
            return xae_pure_loop(xae_push_vec_work(item, al_wrap((al_len(item) - 1)), rem))
        elif mapp(item):
            return xae_pure_loop(xae_push_map_work(item, map_keys(item), rem))
        elif al_truthy(xae_futurep(item)):
            return None
        else:
            return None

# Returns true iff a value and all nested containers are pure immutable values safe to send across actors.
def xae_is_pure_p(val) -> bool:
    return xae_pure_loop([val])

# Enforces pure immutability for actor message sends and spawn args, raising a descriptive error on failure.
def xae_check_pure(val, who: str):
    if al_truthy(xae_is_pure_p(val)):
        return val
    else:
        return xae_raise((who + ": value is not pure immutable: " + xae_format_sexp(val)))

# Extracts the numeric node id from a formatted #<pid node.local> value.
def xae_pid_node_id(pid: Pid) -> int:
    s = format_sexp(pid)
    dot = string_find(s, ".", 6)
    return al_int(al_sub(s, 6, dot))

# Extracts the numeric local actor id from a formatted #<pid node.local> value.
def xae_pid_local_id(pid: Pid) -> int:
    s = format_sexp(pid)
    dot = string_find(s, ".", 6)
    n = al_len(s)
    return al_int(al_sub(s, al_wrap((dot + 1)), al_wrap((n - 1))))

# Serializes an interpreted closure descriptor and its captured lexical snapshot into a pure vector for spawn.
def xae_snap_clo(desc: list[Any], sub: XaeLenv) -> list[Any]:
    return [
        sym("sc"),
        al_at(desc, 1),
        al_at(desc, 2),
        sub,
        al_at(desc, 5),
        al_at(desc, 6),
        al_at(desc, 7),
        al_vec_get_or(desc, 9, None),
        al_vec_get_or(desc, 10, None)
    ]

# Snapshots pure values, builtins, futures, and closures (up to bounded depth) from a lexical env for child actors.
def xae_snap_lenv(lenv: XaeLenv, depth: int, acc: XaeLenv) -> XaeLenv:
    if (lenv is None):
        return reverse(acc)
    else:
        ent = head(lenv)
        sym_2 = head(ent)
        v = tail(ent)
        if al_truthy(xae_futurep(v)):
            if (depth > 0):
                tdesc = (al_at(v(), 1))()
                sub = xae_snap_lenv(al_at(tdesc, 3), al_wrap((depth - 1)), None)
                return xae_snap_lenv(tail(lenv), depth, cons(cons(sym_2, [sym("sfut"), xae_snap_clo(tdesc, sub)]), acc))
            else:
                return xae_snap_lenv(tail(lenv), depth, acc)
        elif al_truthy(xae_is_pure_p(v)):
            return xae_snap_lenv(tail(lenv), depth, cons(cons(sym_2, [sym("sv"), v]), acc))
        elif al_truthy(functionp(v)):
            desc = v()
            if al_eq(al_at(desc, 0), sym("xae-builtin")):
                return xae_snap_lenv(tail(lenv), depth, cons(cons(sym_2, [sym("sb"), al_at(desc, 1)]), acc))
            elif (al_eq(al_at(desc, 0), sym("xae-clo")) and (depth > 0)):
                sub = xae_snap_lenv(al_at(desc, 3), al_wrap((depth - 1)), None)
                return xae_snap_lenv(tail(lenv), depth, cons(cons(sym_2, xae_snap_clo(desc, sub)), acc))
            else:
                return xae_snap_lenv(tail(lenv), depth, acc)
        else:
            return xae_snap_lenv(tail(lenv), depth, acc)

# Serializes a top-level builtin or closure value into a sendable snapshot vector for actor spawn.
def xae_snap_fn(fn: XaeCallable) -> list[Any]:
    desc = fn()
    if al_eq(al_at(desc, 0), sym("xae-builtin")):
        return [sym("sb"), al_at(desc, 1)]
    else:
        return xae_snap_clo(desc, xae_snap_lenv(al_at(desc, 3), 4, None))

# Serializes non-default global bindings into pure snapshot entries transferable across OS-thread actors.
def xae_snap_genv_loop(m: XaeSymMap, ks: XaeSymList, acc: XaeSymMap) -> XaeSymMap:
    if (ks is None):
        return acc
    else:
        sym_2 = head(ks)
        v = m.get(sym_2)
        if al_truthy(functionp(v)):
            desc = v()
            if al_eq(al_at(desc, 0), xae_future_sentinel):
                return xae_snap_genv_loop(m, tail(ks), map_put(acc, sym_2, [sym("sfut"), xae_snap_fn(al_at(desc, 1))]))
            elif al_eq(al_at(desc, 0), sym("xae-builtin")):
                if al_eq(al_at(desc, 1), sym_2):
                    return xae_snap_genv_loop(m, tail(ks), acc)
                else:
                    return xae_snap_genv_loop(m, tail(ks), map_put(acc, sym_2, [sym("sb"), al_at(desc, 1)]))
            else:
                sub = xae_snap_lenv(al_at(desc, 3), 4, None)
                return xae_snap_genv_loop(m, tail(ks), map_put(acc, sym_2, xae_snap_clo(desc, sub)))
        elif al_truthy(xae_is_pure_p(v)):
            return xae_snap_genv_loop(m, tail(ks), map_put(acc, sym_2, [sym("sv"), v]))
        else:
            return xae_snap_genv_loop(m, tail(ks), acc)

# Bundles global bindings, node/peer state, struct metadata, and contract mode for spawning a child actor.
def xae_snap_genv(genv: list[Any]) -> list[Any]:
    m = xae_genv_bindings(genv)
    return [
        xae_snap_genv_loop(m, map_keys(m), {}),
        xae_genv_node(genv),
        xae_genv_peers(genv),
        xae_genv_structs(genv),
        xae_genv_ctr(genv)
    ]

# Reconstructs a live lexical environment from a spawned actor's serialized closure snapshot.
def xae_restore_lenv(entries: XaeLenv, genv: list[Any], acc: XaeLenv) -> XaeLenv:
    if (entries is None):
        return reverse(acc)
    else:
        ent = head(entries)
        sym_2 = head(ent)
        val = xae_restore_val(tail(ent), genv)
        return xae_restore_lenv(tail(entries), genv, cons(cons(sym_2, val), acc))

# Materializes a serialized pure value, builtin, future, or closure snapshot inside a child actor's genv.
def xae_restore_val(sval: list[Any], genv: list[Any]):
    tag = al_at(sval, 0)
    if al_eq(tag, sym("sv")):
        return al_at(sval, 1)
    elif al_eq(tag, sym("sfut")):
        return xae_make_future(xae_restore_val(al_at(sval, 1), genv))
    elif al_eq(tag, sym("sb")):
        return xae_genv_bindings(genv).get(al_at(sval, 1))
    else:
        rlenv = xae_restore_lenv(al_at(sval, 3), genv, None)
        reqs = al_vec_get_or(sval, 5, None)
        ens = al_vec_get_or(sval, 6, None)
        return xae_make_clo_t(al_at(sval, 1), al_at(sval, 2), rlenv, genv, al_at(sval, 4), reqs, ens, None, al_vec_get_or(sval, 7, None), al_vec_get_or(sval, 8, None))

# Populates a newly spawned child actor's global environment from the parent's binding snapshot.
def xae_restore_genv_loop(snap_map: XaeSymMap, ks: XaeSymList, genv: list[Any]) -> list[Any]:
    if (ks is None):
        return genv
    else:
        sym_2 = head(ks)
        val = xae_restore_val(snap_map.get(sym_2), genv)
        ng = xae_env_define_global(sym_2, val, genv)
        return xae_restore_genv_loop(snap_map, tail(ks), ng)

# Top-level zero-capture entry point invoked by native OS-thread (spawn ...)
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_actor_entry(fn_snap, args, genv_snap, spawner_pid):
    cg0 = xae_make_env_ex(True)
    cg1 = xae_genv_with_node(cg0, al_at(genv_snap, 1))
    cg2 = xae_genv_with_peers(cg1, al_at(genv_snap, 2))
    cg3 = xae_genv_with_structs(cg2, al_at(genv_snap, 3))
    cg4 = xae_genv_with_ctr(cg3, al_at(genv_snap, 4))
    smap = al_at(genv_snap, 0)
    cgenv = xae_restore_genv_loop(smap, map_keys(smap), cg4)
    fn = xae_restore_val(fn_snap, cgenv)
    res = catch_return(lambda: (lambda v, _ng: cons(xae_ok_sentinel, v))(*(xae_apply_tail(fn, args, cgenv))))
    if (pairp(res) and al_eq(head(res), xae_ok_sentinel)):
        None
    else:
        raise RuntimeError("actor-crash")
    return None

# Blocking mailbox receive pulling directly from the host actor TLS[65480] stash and MPSC mailbox.
# !caps: !actors
def xae_recv_raw_blocking(genv):
    return (recv(), genv)

# Timed mailbox receive pulling directly from the host actor TLS[65480] stash and MPSC mailbox.
# !caps: !actors
def xae_recv_raw_timeout(ms, genv):
    return (recv_timeout(ms), genv)

# Polls the actor mailbox until a monotonic nanosecond deadline (or indefinitely if negative) for recv-match.
# !caps: (!io !actors)
def xae_recv_mbox_until(deadline, genv):
    if (deadline < 0):
        return (cons(sym("ok"), recv()), genv)
    elif al_num_eq(deadline, 0):
        return (recv_timeout(0), genv)
    else:
        rem = (deadline - sys_time_ns())
        if (rem <= 0):
            return (None, genv)
        else:
            wms0 = al_div(rem, 1000000)
            wms = (1 if (wms0 <= 0) else wms0)
            hit = recv_timeout(wms)
            if (hit is None):
                return xae_recv_mbox_until(deadline, genv)
            else:
                return (hit, genv)

# Serves (recv) directly via the host actor mailbox and TLS[65480] stash so unwinds preserve FIFO order.
# !caps: !actors
def xae_recv_loop(genv):
    return xae_recv_raw_blocking(genv)

# Serves (recv-timeout) directly via the host actor mailbox and TLS[65480] stash so unwinds preserve FIFO order.
# !caps: !actors
def xae_recv_timeout_loop(ms, genv):
    return xae_recv_raw_timeout(ms, genv)

# Skip the actor-state lookup below both non-tail stack limits.
def xae_depth_limit_p(d: int, genv: list[Any]) -> bool:
    return ((True if (d >= 12000) else al_at(genv, 4)) if (d >= 2500) else None)

# Syncs unboxed depth `d` into genv slot 8 only when crossing from the fast `-d` evaluator into a cold helper.
def xae_sync_depth(genv: list[Any], d: int) -> list[Any]:
    if al_num_eq(d, xae_genv_depth(genv)):
        return genv
    else:
        return xae_genv_with_depth(genv, d)

# Restores original genv slot 8 after a cold helper returns `(values v ng)` from a depth-synced call.
def xae_unsync_depth(genv: list[Any], g_sync: list[Any], ng: list[Any]) -> list[Any]:
    if al_eq(ng, g_sync):
        return genv
    else:
        d0 = xae_genv_depth(genv)
        if al_num_eq(d0, xae_genv_depth(ng)):
            return ng
        else:
            return xae_genv_with_depth(ng, d0)

# Fast non-tail evaluation threading unboxed depth `d` without allocating a genv copy per subexpression.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_eval_nt_raw_d(expr, lenv, genv, d: int):
    if pairp(expr):
        if al_truthy(xae_depth_limit_p(d, genv)):
            return xae_raise("Maximum recursion depth exceeded")
        else:
            return xae_eval_raw_d(expr, lenv, genv, al_wrap((d + 1)))
    else:
        return xae_eval_raw_d(expr, lenv, genv, d)

# Non-tail evaluation: bounds native recursion depth (clean LispError instead of
# SIGSEGV) and isolates pending typed-return checks of the enclosing tail chain.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_eval_nt_raw(expr, lenv, genv):
    return xae_eval_nt_raw_d(expr, lenv, genv, xae_genv_depth(genv))

# Fast single-value non-tail evaluation threading unboxed depth `d` (bound variables never hold multi-value envelopes).
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_eval_nt_d(expr, lenv, genv, d: int):
    if symbolp(expr):
        return (xae_env_lookup(expr, lenv, genv), genv)
    elif pairp(expr):
        if al_truthy(xae_depth_limit_p(d, genv)):
            return xae_raise("Maximum recursion depth exceeded")
        else:
            v, ng = xae_eval_raw_d(expr, lenv, genv, al_wrap((d + 1)))
            return (xae_single(v), ng)
    else:
        return (expr, genv)

# Evaluates atoms directly and truncates any multi-value expression result to its first value.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_eval_nt(expr, lenv, genv):
    return xae_eval_nt_d(expr, lenv, genv, xae_genv_depth(genv))

# Non-tail closure application from a builtin (pmap, xa-try, ...).
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_apply_nt(fn, args, genv):
    d = xae_genv_depth(genv)
    if al_truthy(xae_depth_limit_p(d, genv)):
        return xae_raise("Maximum recursion depth exceeded")
    else:
        v, ng = xae_apply_tail_d(fn, args, genv, al_wrap((d + 1)))
        return (xae_single(v), ng)

# Task boundary (pmap, pmap-vec, pfold, force, par-let): like the compiled runtime's task barrier a (return-val ...) inside a task body
# cannot unwind into the caller's catch-return; it raises "return-val outside catch-return" (a plain error) instead. This is a flag in
# the evaluator state (not a native catch-return record, so deep pmap recursion does not use up the catch-return table): set while a
# task body runs, cleared inside a catch-return of that body, checked by return-val.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_apply_task(fn, args, genv):
    b0 = xae_genv_barrier(genv)
    v, ng = xae_apply_tail(fn, args, xae_genv_with_barrier(genv, True))
    return (v, xae_genv_with_barrier(ng, b0))

# Applies a parallel-task body in non-tail position under both the recursion-depth cap and task barrier.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_apply_task_nt(fn, args, genv):
    d = xae_genv_depth(genv)
    if al_truthy(xae_depth_limit_p(d, genv)):
        return xae_raise("Maximum recursion depth exceeded")
    else:
        v, ng = xae_apply_task(fn, args, xae_genv_with_depth(genv, al_wrap((d + 1))))
        return (xae_single(v), xae_genv_with_depth(ng, d))

# Evaluates an implicit progn body sequentially with explicit unboxed depth `d`, preserving tail position on the last form.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_eval_seq_d(forms, lenv, genv, d: int):
    if (forms is None):
        return (None, genv)
    elif (tail(forms) is None):
        return xae_eval_raw_d(head(forms), lenv, genv, d)
    else:
        _v, ng = xae_eval_nt_raw_d(head(forms), lenv, genv, d)
        return xae_eval_seq_d(tail(forms), lenv, ng, d)

# Evaluates an implicit progn body sequentially, preserving tail position and multi-values for the last form.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_eval_seq(forms, lenv, genv):
    return xae_eval_seq_d(forms, lenv, genv, xae_genv_depth(genv))

# Evaluates call arguments left-to-right in single-value non-tail context with unboxed depth `d`.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_eval_args_loop_d(exprs, lenv, genv, d: int, acc):
    if (exprs is None):
        return (reverse(acc), genv)
    elif pairp(exprs):
        v, ng = xae_eval_nt_d(head(exprs), lenv, genv, d)
        return xae_eval_args_loop_d(tail(exprs), lenv, ng, d, cons(v, acc))
    else:
        return xae_raise("Malformed argument list")

# Builds short (0..3) call argument lists directly with unboxed depth `d`, preserving left-to-right effects and errors.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_eval_args_d(exprs, lenv, genv, d: int):
    if (exprs is None):
        return (None, genv)
    elif pairp(exprs):
        a, ng1 = xae_eval_nt_d(head(exprs), lenv, genv, d)
        r1 = tail(exprs)
        if (r1 is None):
            return ([a], ng1)
        elif pairp(r1):
            b, ng2 = xae_eval_nt_d(head(r1), lenv, ng1, d)
            r2 = tail(r1)
            if (r2 is None):
                return ([a, b], ng2)
            elif pairp(r2):
                c, ng3 = xae_eval_nt_d(head(r2), lenv, ng2, d)
                r3 = tail(r2)
                if (r3 is None):
                    return ([a, b, c], ng3)
                else:
                    return xae_eval_args_loop_d(r3, lenv, ng3, d, [c, b, a])
            else:
                return xae_raise("Malformed argument list")
        else:
            return xae_raise("Malformed argument list")
    else:
        return xae_raise("Malformed argument list")

# Builds short call argument lists directly while preserving left-to-right effects and errors.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_eval_args(exprs, lenv, genv):
    return xae_eval_args_d(exprs, lenv, genv, xae_genv_depth(genv))

# Parses a let/let* binding LHS (bare symbol or typed pair), validating any ! uniqueness annotation.
def xae_extract_bind_lhs(lhs):
    if symbolp(lhs):
        return lhs
    elif (pairp(lhs) and symbolp(head(lhs)) and pairp(tail(lhs)) and (tail(tail(lhs)) is None)):
        _chk = xae_validate_type_expr_bangs(head(tail(lhs)))
        return head(lhs)
    else:
        return None

# Bind parallel let initializers against the original lexical scope, while building
# the body scope directly in reverse binding order. Duplicate names are case-insensitive.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_eval_let_bnds_d(bnds, lenv, genv, d: int, body_env: XaeLenv, seen, who):
    if (bnds is None):
        return (body_env, genv)
    elif pairp(bnds):
        b = head(bnds)
        vsym = (
            xae_extract_bind_lhs(head(b))
            if (pairp(b) and pairp(tail(b)) and (tail(tail(b)) is None))
            else None
        )
        if (not (vsym is None)):
            key = string_downcase(str(vsym))
            if (al_truthy(seen) and (key in seen)):
                return xae_raise(("Duplicate binding " + str(vsym) + " in " + who))
            else:
                v, ng = xae_eval_nt_d(head(tail(b)), lenv, genv, d)
                rest = tail(bnds)
                next_env = cons(cons(vsym, v), body_env)
                if (rest is None):
                    return (next_env, ng)
                else:
                    return xae_eval_let_bnds_d(rest, lenv, ng, d, next_env, map_put((seen if al_truthy(seen) else {}), key, True), who)
        else:
            return xae_raise(("Invalid " + who + " binding: " + xae_format_sexp(b)))
    else:
        return xae_raise(("Malformed " + who + " bindings list"))

# Evaluates sequential let* bindings left-to-right, extending the lexical environment after each initializer.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_eval_letstar_bnds_d(bnds, lenv, genv, d: int):
    if (bnds is None):
        return (lenv, genv)
    elif pairp(bnds):
        b = head(bnds)
        vsym = (
            xae_extract_bind_lhs(head(b))
            if (pairp(b) and pairp(tail(b)) and (tail(tail(b)) is None))
            else None
        )
        if (not (vsym is None)):
            v, ng = xae_eval_nt_d(head(tail(b)), lenv, genv, d)
            return xae_eval_letstar_bnds_d(tail(bnds), cons(cons(vsym, v), lenv), ng, d)
        else:
            return xae_raise(("Invalid let* binding: " + xae_format_sexp(b)))
    else:
        return xae_raise("Malformed let* bindings list")

# Binds mv-let/bind target variables to positional multi-values, padding missing values with nil.
def xae_bind_mv_vars(vars: XaeSymList, mvals: list[Any], lenv: XaeLenv) -> XaeLenv:
    if (vars is None):
        return lenv
    else:
        v = al_list_head_or(mvals, None)
        rm = (tail(mvals) if pairp(mvals) else None)
        return xae_bind_mv_vars(tail(vars), rm, cons(cons(head(vars), v), lenv))

# Checks whether a case key equals any datum in a clause's datum list.
def xae_case_match_list(key, datums):
    if (datums is None):
        return None
    elif pairp(datums):
        if al_equal(key, head(datums)):
            return True
        else:
            return xae_case_match_list(key, tail(datums))
    else:
        return xae_raise("Malformed case datum list")

# Validates that a case clause datum list is a proper list before matching.
def xae_case_check_datums(ds):
    if al_truthy(xae_case_proper_p(ds)):
        return ds
    else:
        return xae_raise("Malformed case datum list")

# Proper-list predicate specialized for validating case clause datum lists.
def xae_case_proper_p(ds):
    if (ds is None):
        return True
    elif pairp(ds):
        return xae_case_proper_p(tail(ds))
    else:
        return None

# Detects disallowed f64 literals in a case clause head or datum list for AOT compiler parity.
def xae_case_float_key_p(chd):
    if f64p(chd):
        return True
    elif pairp(chd):
        if f64p(head(chd)):
            return True
        else:
            return xae_case_float_key_p(tail(chd))
    else:
        return None

# Recognizes unshadowed t, else, or otherwise cond tests so shadowed variables still evaluate normally.
def xae_cond_default_p(tst, lenv, genv):
    if al_eq(tst, True):
        return al_bool((xae_lenv_find(True, lenv) is None))
    elif (al_eq(tst, sym("else")) or al_eq(tst, sym("otherwise"))):
        return (
            al_bool((xae_lenv_find(tst, lenv) is None)) and
            al_bool((not (tst in xae_genv_bindings(genv))))
        )
    else:
        return None

# Preserve the task barrier for par-let and use the same parallel lexical binding rules as let.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_eval_par_let_bnds_d(bnds, lenv, genv, d: int):
    b0 = xae_genv_barrier(genv)
    body_env, ng = xae_eval_let_bnds_d(bnds, lenv, xae_genv_with_barrier(genv, True), d, lenv, None, "par-let")
    return (body_env, xae_genv_with_barrier(ng, b0))

# Evaluates a catch-return block, clearing the task barrier inside and restoring depth/type-check/barrier/arena state on exit.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_eval_catch(body, lenv, genv):
    d0 = xae_genv_depth(genv)
    c0 = xae_genv_chk(genv)
    b0 = xae_genv_barrier(genv)
    a0 = xae_genv_arena_depth(genv)
    caught = catch_return(lambda: (
        lambda v, ng:
            [xae_ok_sentinel, v, ng]
    )(*(xae_eval_nt_raw(cons(sym("progn"), body), lenv, xae_genv_with_barrier(genv, None)))))
    if (vecp(caught) and
        al_num_eq(al_len(caught), 3) and
        (al_eq(al_at(caught, 0), xae_ok_sentinel) or al_eq(al_at(caught, 0), xae_ret_sentinel))):
        return (al_at(caught, 1), xae_genv_with_arena_depth(xae_genv_with_barrier(xae_genv_with_chk(xae_genv_with_depth(al_at(caught, 2), d0), c0), b0), a0))
    else:
        raise ReturnVal(caught)

# Evaluates a with-arena body non-tail with explicit depth `d`, enforcing the 64-level nesting limit and restoring depth on exit.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_eval_with_arena_d(args, lenv, genv, d: int):
    ad = xae_genv_arena_depth(genv)
    if (ad >= 64):
        return xae_raise_nonl("with-arena nesting depth exceeded")
    else:
        deeper = xae_genv_with_arena_depth(genv, al_wrap((ad + 1)))
        v, ng = xae_eval_seq_d(args, lenv, deeper, d)
        return (v, (genv if al_eq(ng, deeper) else xae_genv_with_arena_depth(ng, ad)))

# Evaluates a with-arena body non-tail while enforcing the 64-level nesting limit and restoring depth on exit.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_eval_with_arena(args, lenv, genv):
    return xae_eval_with_arena_d(args, lenv, genv, xae_genv_depth(genv))

# Binds positional call arguments to parameter names while enforcing exact arity.
def xae_bind_params_loop(params: XaeSymList, args: list[Any], lenv: XaeLenv, fn_name, n_done: int) -> XaeLenv:
    if (params is None):
        if (args is None):
            return lenv
        else:
            return xae_raise_arity(fn_name, n_done, al_wrap((n_done + xae_proper_list_len_loop(args, 0))))
    elif (args is None):
        return xae_raise_arity(fn_name, al_wrap((n_done + xae_proper_list_len_loop(params, 0))), n_done)
    else:
        return xae_bind_params_loop(tail(params), tail(args), cons(cons(head(params), head(args)), lenv), fn_name, al_wrap((n_done + 1)))

# Entry helper binding a closure's formal parameters to its evaluated call arguments.
def xae_bind_params(params: XaeSymList, args: list[Any], lenv: XaeLenv, fn_name) -> XaeLenv:
    return xae_bind_params_loop(params, args, lenv, fn_name, 0)

# Identifies variadic builtins (+, *, list, vec, append, string-append, cat) exempt from the 1030-arg apply cap.
def xae_large_apply_builtin_p(fn) -> bool:
    if ((not al_truthy(functionp(fn))) or al_truthy(xae_futurep(fn))):
        return None
    else:
        desc = fn()
        if al_eq(al_at(desc, 0), sym("xae-builtin")):
            bn = al_at(desc, 1)
            return (
                al_eq(bn, sym("+")) or
                (
                    al_eq(bn, sym("*")) or
                    (
                        al_eq(bn, sym("list")) or
                        (
                            al_eq(bn, sym("vec")) or
                            (al_eq(bn, sym("append")) or (al_eq(bn, sym("string-append")) or al_eq(bn, sym("cat"))))
                        )
                    )
                )
            )
        else:
            return None

# Extracts the display name of an apply target for argument-limit mismatch diagnostics.
def xae_callee_apply_name(fn: XaeCallable) -> str:
    desc = fn()
    if al_eq(al_at(desc, 0), sym("xae-clo")):
        return xae_arity_display_name(al_at(desc, 5))
    else:
        return "function"

# Raises the compiled-runtime-parity error when apply exceeds 1030 arguments on a non-exempt callable.
def xae_raise_apply_limit(fn):
    if ((not al_truthy(functionp(fn))) or al_truthy(xae_futurep(fn))):
        return xae_raise("Not callable")
    else:
        return xae_raise(("Arity mismatch: apply of " + xae_callee_apply_name(fn) + " with more than 1030 arguments exceeds the apply argument limit of 1030 (only +, *, list, vec, append and string-append accept longer lists)"))

# Validates the final apply list argument is proper, checking the 1030-arg cap lazily only if length reaches 1031.
def xae_walk_apply_tail(cur, cnt: int, fn):
    if (cur is None):
        return cnt
    elif pairp(cur):
        ncnt = al_wrap((cnt + 1))
        if al_num_eq(ncnt, 1031):
            if al_truthy(xae_large_apply_builtin_p(fn)):
                return xae_walk_apply_tail_unbounded(tail(cur), ncnt)
            else:
                return xae_raise_apply_limit(fn)
        else:
            return xae_walk_apply_tail(tail(cur), ncnt, fn)
    else:
        return xae_raise(("apply expects a proper list as its last argument, got " + xae_type_name(cur)))

# Validates properness of an apply tail list beyond 1030 args for exempt variadic builtins.
def xae_walk_apply_tail_unbounded(cur, cnt: int):
    if (cur is None):
        return cnt
    elif pairp(cur):
        return xae_walk_apply_tail_unbounded(tail(cur), al_wrap((cnt + 1)))
    else:
        return xae_raise(("apply expects a proper list as its last argument, got " + xae_type_name(cur)))

# Flattens apply's prefix arguments with its validated final list, fast-pathing 0 and 1 prefix args.
def xae_flatten_apply_args(fn, xs, acc, npfx: int):
    if (tail(xs) is None):
        last_l = head(xs)
        _chk0 = (
            xae_raise_apply_limit(fn)
            if ((npfx > 1030) and (not al_truthy(xae_large_apply_builtin_p(fn))))
            else None
        )
        _tot = (
            xae_walk_apply_tail_unbounded(last_l, npfx)
            if (npfx > 1030)
            else xae_walk_apply_tail(last_l, npfx, fn)
        )
        if (acc is None):
            return last_l
        elif (tail(acc) is None):
            return cons(head(acc), last_l)
        else:
            return xae_rev_append(acc, last_l)
    else:
        return xae_flatten_apply_args(fn, tail(xs), cons(head(xs), acc), al_wrap((npfx + 1)))

# Evaluates requires or ensures contract predicates under --check-contracts, raising on any falsy clause.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_check_contract_list(exprs, lenv, genv, kind, cname):
    if (exprs is None):
        return (True, genv)
    else:
        e = head(exprs)
        v, ng = xae_eval_nt(e, lenv, genv)
        if al_truthy(v):
            return xae_check_contract_list(tail(exprs), lenv, ng, kind, cname)
        else:
            return xae_raise(("Contract violation (" + kind + ") in " + cname + ": " + xae_format_sexp(e)))

# Evaluates decreases termination measures under --check-contracts, requiring non-negative integer values.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_check_decreases_list(exprs, lenv, genv, cname):
    if (exprs is None):
        return (True, genv)
    else:
        e = head(exprs)
        v, ng = xae_eval_nt(e, lenv, genv)
        if (numberp(v) and (v >= 0)):
            return xae_check_decreases_list(tail(exprs), lenv, ng, cname)
        else:
            return xae_raise(("Contract violation (decreases) in " + cname + ": " + xae_format_sexp(e)))

# Fast-path parameter binder for 0, 1, 2, and 3 positional args before falling back to xae-bind-params-loop.
def xae_bind_params_fast(params: XaeSymList, args: list[Any], lenv: XaeLenv, fn_name) -> XaeLenv:
    if (params is None):
        if (args is None):
            return lenv
        else:
            return xae_bind_params_loop(params, args, lenv, fn_name, 0)
    elif (args is None):
        return xae_bind_params_loop(params, args, lenv, fn_name, 0)
    elif (tail(params) is None):
        if (tail(args) is None):
            return cons(cons(head(params), head(args)), lenv)
        else:
            return xae_bind_params_loop(params, args, lenv, fn_name, 0)
    elif (tail(args) is None):
        return xae_bind_params_loop(params, args, lenv, fn_name, 0)
    elif (tail(tail(params)) is None):
        if (tail(tail(args)) is None):
            return cons(cons(head(tail(params)), head(tail(args))), cons(cons(head(params), head(args)), lenv))
        else:
            return xae_bind_params_loop(params, args, lenv, fn_name, 0)
    elif (tail(tail(args)) is None):
        return xae_bind_params_loop(params, args, lenv, fn_name, 0)
    elif (tail(tail(tail(params))) is None):
        if (tail(tail(tail(args))) is None):
            return cons(
                cons(head(tail(tail(params))), head(tail(tail(args)))),
                cons(cons(head(tail(params)), head(tail(args))), cons(cons(head(params), head(args)), lenv))
            )
        else:
            return xae_bind_params_loop(params, args, lenv, fn_name, 0)
    else:
        return xae_bind_params_loop(params, args, lenv, fn_name, 0)

# Dispatches the hottest pure builtins directly without syncing depth into genv, falling back to xae-dispatch-builtin.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_dispatch_builtin_d(bname: str, arg_vals, genv, d: int):
    __xar_case_k = bname
    if al_equal(__xar_case_k, sym("=")):
        return (xae_b_num_eq(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("-")):
        return (xae_b_sub(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("+")):
        return (xae_b_add(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("*")):
        return (xae_b_mul(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("cons")):
        return (xae_b_cons(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("car")):
        return (xae_b_car(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("cdr")):
        return (xae_b_cdr(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("list")):
        return (xae_b_list(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("null")):
        return (xae_b_null(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("not")):
        return (xae_b_not(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("eq")):
        return (xae_b_eq(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("<")):
        return (xae_b_lt(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym(">")):
        return (xae_b_gt(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("<=")):
        return (xae_b_le(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym(">=")):
        return (xae_b_ge(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("fx+")):
        return (xae_b_fx_add(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("fx-")):
        return (xae_b_fx_sub(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("fx*")):
        return (xae_b_fx_mul(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("fx=")):
        return (xae_b_fx_eq(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("fx<")):
        return (xae_b_fx_lt(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("fx>")):
        return (xae_b_fx_gt(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("fx<=")):
        return (xae_b_fx_le(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("fx>=")):
        return (xae_b_fx_ge(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("pairp")):
        return (xae_b_pairp(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("equal")):
        return (xae_b_equal(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("cadr")):
        return (xae_b_cadr(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("cddr")):
        return (xae_b_cddr(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("mod")):
        return (xae_b_mod(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("get")) or al_equal(__xar_case_k, sym("map-get")):
        return (xae_b_map_get(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("put")):
        return (xae_b_put(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("map-put")):
        return (xae_b_map_put(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("numberp")):
        return (xae_b_numberp(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("symbolp")):
        return (xae_b_symbolp(arg_vals, genv), genv)
    else:
        g_sync = xae_sync_depth(genv, d)
        v, ng = xae_dispatch_builtin(bname, arg_vals, g_sync)
        return (v, xae_unsync_depth(genv, g_sync, ng))

# Tail-applies builtins or interpreted closures with explicit unboxed depth `d` and single descriptor lookup.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_apply_tail_d(fn, arg_vals, genv, d: int):
    if (not al_truthy(functionp(fn))):
        return xae_raise("Not callable")
    else:
        desc = fn()
        kind = al_at(desc, 0)
        if al_eq(kind, sym("xae-clo")):
            params = al_at(desc, 1)
            body = al_at(desc, 2)
            clenv = al_at(desc, 3)
            cgenv = al_at(desc, 4)
            cname = al_at(desc, 5)
            flags = al_at(desc, 11)
            same_env = al_eq(xae_genv_id(cgenv), xae_genv_id(genv))
            if (al_num_eq(flags, 0) and al_truthy(same_env)):
                return xae_eval_seq_d(body, xae_bind_params_fast(params, arg_vals, clenv, cname), genv, d)
            else:
                reqs = al_at(desc, 6)
                ens = al_at(desc, 7)
                decs = al_at(desc, 8)
                ptypes = al_at(desc, 9)
                rt = al_at(desc, 10)
                use_genv = (
                    genv
                    if al_truthy(same_env)
                    else xae_genv_with_arena_depth(xae_genv_with_nest_try(xae_genv_with_try_depth(xae_genv_with_barrier(xae_genv_with_depth(cgenv, d), xae_genv_barrier(genv)), xae_genv_try_depth(genv)), xae_genv_nest_try(genv)), xae_genv_arena_depth(genv))
                )
                chk_ctr = xae_genv_ctr(use_genv)
                has_rt = al_bool((not al_num_eq((flags & 4), 0)))
                call_lenv = xae_bind_params_fast(params, arg_vals, clenv, cname)
                if (not al_num_eq((flags & 2), 0)):
                    xae_check_ptypes(ptypes, arg_vals, xae_genv_structs(use_genv), cname)
                if (((chk_ctr is None) or al_num_eq((flags & 1), 0)) and al_truthy(same_env)):
                    if al_truthy(has_rt):
                        return xae_eval_seq_rt_d(body, call_lenv, use_genv, rt, cname, d)
                    else:
                        return xae_eval_seq_d(body, call_lenv, use_genv, d)
                else:
                    g_sync = xae_sync_depth(use_genv, d)
                    _rq, ng1 = (
    (True, g_sync)
    if ((reqs is None) or (chk_ctr is None))
    else xae_check_contract_list(reqs, call_lenv, g_sync, "requires", cname)
)
                    _dc, ng2 = (
    (True, ng1)
    if ((decs is None) or (chk_ctr is None))
    else xae_check_decreases_list(decs, call_lenv, ng1, cname)
)
                    if ((ens is None) or (chk_ctr is None)):
                        if al_truthy(same_env):
                            ng2u = xae_unsync_depth(genv, g_sync, ng2)
                            if al_truthy(has_rt):
                                return xae_eval_seq_rt_d(body, call_lenv, ng2u, rt, cname, d)
                            else:
                                return xae_eval_seq_d(body, call_lenv, ng2u, d)
                        else:
                            res, _ng3 = (
    xae_eval_seq_rt_d(body, call_lenv, ng2, rt, cname, d)
    if al_truthy(has_rt)
    else xae_eval_seq_d(body, call_lenv, ng2, d)
)
                            return (res, genv)
                    else:
                        res, ng3 = (
    xae_eval_seq_rt_d(body, call_lenv, ng2, rt, cname, d)
    if al_truthy(has_rt)
    else xae_eval_seq_d(body, call_lenv, ng2, d)
)
                        sres = xae_single(res)
                        ens_lenv = cons(cons(sym("result"), sres), call_lenv)
                        _en, ng4 = xae_check_contract_list(ens, ens_lenv, ng3, "ensures", cname)
                        return (res, (xae_unsync_depth(genv, g_sync, ng4) if al_truthy(same_env) else genv))
        elif al_eq(kind, sym("xae-builtin")):
            bname = al_at(desc, 1)
            if al_eq(bname, sym("funcall")):
                if (arg_vals is None):
                    return xae_raise_arity_min("funcall", 1, 0)
                else:
                    return xae_apply_tail_d(head(arg_vals), tail(arg_vals), genv, d)
            elif al_eq(bname, sym("apply")):
                if ((arg_vals is None) or (tail(arg_vals) is None)):
                    return xae_raise_arity_min("apply", 2, xae_proper_list_len_loop(arg_vals, 0))
                else:
                    return xae_apply_tail_d(head(arg_vals), xae_flatten_apply_args(head(arg_vals), tail(arg_vals), None, 0), genv, d)
            else:
                return xae_dispatch_builtin_d(bname, arg_vals, genv, d)
        else:
            return xae_raise("Not callable")

# Tail-applies builtins or interpreted closures, enforcing arity, runtime type guards, contracts, and typed TCO.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_apply_tail(fn, arg_vals, genv):
    return xae_apply_tail_d(fn, arg_vals, genv, xae_genv_depth(genv))

# Matches a fixed-length (list ...) pattern element-by-element against a runtime list value.
def xae_match_list_elems(pats, val, lenv, genv):
    if (pats is None):
        if (val is None):
            return cons(True, lenv)
        else:
            return None
    elif (not pairp(val)):
        return None
    else:
        r1 = xae_match_pat(head(pats), head(val), lenv, genv)
        if (r1 is None):
            return None
        else:
            return xae_match_list_elems(tail(pats), tail(val), tail(r1), genv)

# Matches positional sub-patterns against vector or struct/ADT payload slots starting at a given index.
def xae_match_vec_elems(pats, val, idx, n, lenv, genv):
    if (idx >= n):
        return cons(True, lenv)
    else:
        r1 = xae_match_pat(head(pats), al_at(val, idx), lenv, genv)
        if (r1 is None):
            return None
        else:
            return xae_match_vec_elems(tail(pats), val, al_wrap((idx + 1)), n, tail(r1), genv)

# Evaluates an (or ...) pattern left-to-right, returning bindings from the first matching alternative.
def xae_match_or_pats(pats, val, lenv, genv):
    if (pats is None):
        return None
    else:
        r1 = xae_match_pat(head(pats), val, lenv, genv)
        if al_truthy(r1):
            return r1
        else:
            return xae_match_or_pats(tail(pats), val, lenv, genv)

# Looks up a struct or ADT variant descriptor in the registry with case-insensitive symbol fallback.
def xae_struct_lookup(s, smap: XaeSymMap):
    return al_or(
        smap.get(s),
        lambda: (smap.get(string_to_symbol(string_downcase(str(s)))) if symbolp(s) else None)
    )

# Tests whether a symbol names a registered ADT variant (identified by an integer variant tag).
def xae_is_adt_variant_sym_p(s, smap: XaeSymMap) -> bool:
    if (not symbolp(s)):
        return None
    else:
        st = xae_struct_lookup(s, smap)
        return (al_bool((not (st is None))) and numberp(head(st)))

# Determines whether a match form targets an ADT so exhaustiveness, wildcard, and t/else rules match AOT.
def xae_is_adt_match_p(cls, smap: XaeSymMap) -> bool:
    if ((cls is None) or (not pairp(cls))):
        return None
    else:
        cl = head(cls)
        if (not pairp(cl)):
            return xae_is_adt_match_p(tail(cls), smap)
        else:
            pat = head(cl)
            if (pairp(pat) and symbolp(head(pat))):
                if al_truthy(xae_is_adt_variant_sym_p(head(pat), smap)):
                    return True
                else:
                    return xae_is_adt_match_p(tail(cls), smap)
            elif symbolp(pat):
                sn = string_downcase(str(pat))
                if (al_equal(sn, "_") or al_equal(sn, "else") or al_equal(sn, "t") or al_equal(sn, "nil")):
                    return xae_is_adt_match_p(tail(cls), smap)
                elif al_truthy(xae_is_adt_variant_sym_p(pat, smap)):
                    return True
                else:
                    return xae_is_adt_match_p(tail(cls), smap)
            else:
                return xae_is_adt_match_p(tail(cls), smap)

# Normalizes a bare top-level else clause head to the non-binding wildcard _ in every match and recv-match
# (top-level t only in ADT matches), like the compiler; an else nested in a pattern is an ordinary variable.
def xae_norm_top_pat(pat, is_adt):
    if (symbolp(pat) and (not (pat is None)) and al_equal(string_downcase(str(pat)), "else")):
        return sym("_")
    elif (al_truthy(is_adt) and al_eq(pat, True)):
        return sym("_")
    else:
        return pat

# Matches a single pattern (literal, variable, wildcard, list, cons, vec, or, struct, ADT variant) against a value.
def xae_match_pat(pat, val, lenv, genv):
    if (pat is None):
        if (val is None):
            return cons(True, lenv)
        else:
            return None
    elif al_eq(pat, True):
        if al_eq(val, True):
            return cons(True, lenv)
        else:
            return None
    elif (numberp(pat) or stringp(pat)):
        if al_equal(val, pat):
            return cons(True, lenv)
        else:
            return None
    elif symbolp(pat):
        if al_eq(pat, sym("_")):
            return cons(True, lenv)
        elif al_eq(pat, None):
            if (val is None):
                return cons(True, lenv)
            else:
                return None
        elif al_eq(pat, True):
            if al_eq(val, True):
                return cons(True, lenv)
            else:
                return None
        else:
            st = xae_struct_lookup(pat, xae_genv_structs(genv))
            if ((not (st is None)) and numberp(head(st))):
                vtag = head(st)
                nf = tail(st)
                if (not al_num_eq(nf, 0)):
                    return xae_raise(("match: wrong arity for variant " + str(pat)))
                elif (vecp(val) and
                    al_num_eq(al_len(val), 1) and
                    numberp(al_at(val, 0)) and
                    al_num_eq(al_at(val, 0), vtag)):
                    return cons(True, lenv)
                else:
                    return None
            else:
                return cons(True, cons(cons(pat, val), lenv))
    elif (not pairp(pat)):
        if al_equal(val, pat):
            return cons(True, lenv)
        else:
            return None
    else:
        hd = head(pat)
        pargs = tail(pat)
        if (not symbolp(hd)):
            return xae_raise("match: invalid pattern")
        elif al_eq(hd, sym("quote")):
            if (pairp(pargs) and al_equal(val, head(pargs))):
                return cons(True, lenv)
            else:
                return None
        elif al_eq(hd, sym("__xa_vec_lit")):
            if al_equal(val, vec(*pargs)):
                return cons(True, lenv)
            else:
                return None
        elif al_eq(hd, sym("list")):
            return xae_match_list_elems(pargs, val, lenv, genv)
        elif al_eq(hd, sym("cons")):
            if (not (pairp(pargs) and pairp(tail(pargs)) and (tail(tail(pargs)) is None))):
                return xae_raise("match: cons pattern expects 2 args")
            elif (not pairp(val)):
                return None
            else:
                r1 = xae_match_pat(head(pargs), head(val), lenv, genv)
                if (r1 is None):
                    return None
                else:
                    return xae_match_pat(head(tail(pargs)), tail(val), tail(r1), genv)
        elif al_eq(hd, sym("vec")):
            k = xae_proper_list_len_loop(pargs, 0)
            if (vecp(val) and al_num_eq(al_len(val), k)):
                return xae_match_vec_elems(pargs, val, 0, k, lenv, genv)
            else:
                return None
        elif al_eq(hd, sym("or")):
            return xae_match_or_pats(pargs, val, lenv, genv)
        else:
            st = xae_struct_lookup(hd, xae_genv_structs(genv))
            if (st is None):
                return xae_raise(("match: unknown pattern head: " + str(hd)))
            else:
                tag = head(st)
                nf = tail(st)
                np = xae_proper_list_len_loop(pargs, 0)
                if (not al_num_eq(np, nf)):
                    return xae_raise(("match: wrong arity for struct " + str(hd)))
                elif (vecp(val) and al_num_eq(al_len(val), al_wrap((nf + 1))) and al_equal(al_at(val, 0), tag)):
                    return xae_match_vec_elems(pargs, val, 1, al_wrap((nf + 1)), lenv, genv)
                else:
                    return None

# Checks a sequence of sub-patterns for duplicate bound variable names.
def xae_pat_check_dups_list(pats, genv, seen):
    if (pats is None):
        return seen
    elif (not pairp(pats)):
        return xae_raise("match: invalid pattern list")
    else:
        return xae_pat_check_dups_list(tail(pats), genv, xae_pat_check_dups(head(pats), genv, seen))

# Checks duplicate variables within each (or ...) alternative against the shared outer seen set.
def xae_pat_check_dups_or(pats, genv, base_seen, merged_seen):
    if (pats is None):
        return merged_seen
    elif (not pairp(pats)):
        return xae_raise("match: invalid or pattern")
    else:
        bseen = xae_pat_check_dups(head(pats), genv, base_seen)
        return xae_pat_check_dups_or(tail(pats), genv, base_seen, map_merge(merged_seen, bseen))

# Rejects duplicate pattern variable bindings within a match arm for compiler parity.
def xae_pat_check_dups(pat, genv, seen):
    if ((pat is None) or al_eq(pat, True) or numberp(pat) or stringp(pat)):
        return seen
    elif symbolp(pat):
        if (al_eq(pat, sym("_")) or al_eq(pat, None) or al_eq(pat, True)):
            return seen
        else:
            st = xae_struct_lookup(pat, xae_genv_structs(genv))
            if ((not (st is None)) and numberp(head(st))):
                return seen
            elif (pat in seen):
                return xae_raise(("Match error: duplicate pattern variable " + str(pat)))
            else:
                return map_put(seen, pat, True)
    elif (not pairp(pat)):
        return seen
    else:
        hd = head(pat)
        pargs = tail(pat)
        if (not symbolp(hd)):
            return xae_raise("match: invalid pattern")
        elif (al_eq(hd, sym("quote")) or al_eq(hd, sym("__xa_vec_lit"))):
            if al_truthy(xae_proper_list_p(pargs)):
                return seen
            else:
                return xae_raise("match: invalid pattern list")
        elif al_eq(hd, sym("or")):
            return xae_pat_check_dups_or(pargs, genv, seen, seen)
        else:
            return xae_pat_check_dups_list(pargs, genv, seen)

# Collects the variables one or-pattern alternative binds (a nested or-pattern contributes its first
# alternative), mirroring the compiler's binder-consistency rule.
def xae_pat_or_vars(pat, genv, acc):
    if ((pat is None) or al_eq(pat, True) or numberp(pat) or stringp(pat)):
        return acc
    elif symbolp(pat):
        if (al_eq(pat, sym("_")) or al_eq(pat, None) or al_eq(pat, True)):
            return acc
        else:
            st = xae_struct_lookup(pat, xae_genv_structs(genv))
            if ((not (st is None)) and numberp(head(st))):
                return acc
            else:
                return map_put(acc, pat, True)
    elif ((not pairp(pat)) or (not symbolp(head(pat)))):
        return acc
    elif (al_eq(head(pat), sym("quote")) or al_eq(head(pat), sym("__xa_vec_lit"))):
        return acc
    elif al_eq(head(pat), sym("or")):
        if pairp(tail(pat)):
            return xae_pat_or_vars(head(tail(pat)), genv, acc)
        else:
            return acc
    else:
        return xae_pat_or_vars_list(tail(pat), genv, acc)

# Folds xae-pat-or-vars over the sub-patterns of a compound pattern.
def xae_pat_or_vars_list(pats, genv, acc):
    if pairp(pats):
        return xae_pat_or_vars_list(tail(pats), genv, xae_pat_or_vars(head(pats), genv, acc))
    else:
        return acc

# Tests whether every key of a variable list is present in a variable map.
def xae_var_keys_in_p(ks, m):
    if (ks is None):
        return True
    elif (head(ks) in m):
        return xae_var_keys_in_p(tail(ks), m)
    else:
        return None

# Rejects an or-pattern alternative whose bound variables differ from the first alternative's.
def xae_pat_check_or_alts(alts, genv, ref):
    if (alts is None):
        return True
    else:
        vs = xae_pat_or_vars(head(alts), genv, {})
        if (al_num_eq(al_len(vs), al_len(ref)) and al_truthy(xae_var_keys_in_p(map_keys(vs), ref))):
            return xae_pat_check_or_alts(tail(alts), genv, ref)
        else:
            return xae_raise("Match error: or-pattern alternatives must bind identical variables")

# Validates every or-pattern nested anywhere in a match pattern (non-empty proper list, identical binders),
# raising the compiler's diagnostics.
def xae_pat_check_ors(pat, genv):
    if ((not pairp(pat)) or (not symbolp(head(pat)))):
        return True
    elif (al_eq(head(pat), sym("quote")) or al_eq(head(pat), sym("__xa_vec_lit"))):
        return True
    else:
        if al_eq(head(pat), sym("or")):
            if ((tail(pat) is None) or (xae_proper_list_len_loop(tail(pat), 0) < 0)):
                xae_raise("Match error: invalid or-pattern")
            else:
                xae_pat_check_or_alts(tail(tail(pat)), genv, xae_pat_or_vars(head(tail(pat)), genv, {}))
        else:
            True
        return xae_pat_check_ors_list(tail(pat), genv)

# Applies xae-pat-check-ors to each sub-pattern of a compound pattern.
def xae_pat_check_ors_list(pats, genv):
    if pairp(pats):
        xae_pat_check_ors(head(pats), genv)
        return xae_pat_check_ors_list(tail(pats), genv)
    else:
        return True

# Parses a match clause into #(pat has-guard guard-expr body-forms), validating optional :when guards.
def xae_split_match_clause(cl):
    if ((not pairp(cl)) or (xae_proper_list_len_loop(cl, 0) < 0)):
        return xae_raise("Match error: invalid match clause")
    else:
        pat = head(cl)
        crest = tail(cl)
        if (pairp(crest) and symbolp(head(crest)) and al_equal(string_downcase(str(head(crest))), ":when")):
            if (not pairp(tail(crest))):
                return xae_raise("Match error: :when expects guard expression")
            elif (not pairp(tail(tail(crest)))):
                return xae_raise("Match error: missing body after :when guard")
            else:
                return [pat, True, head(tail(crest)), tail(tail(crest))]
        else:
            return [pat, None, True, crest]

# Validates all match arms up front for syntax, duplicate binders, and unreachable arms after ADT wildcards.
def xae_validate_match_clauses(cls, genv, is_adt):
    if (cls is None):
        return True
    elif (not pairp(cls)):
        return xae_raise("Malformed match clauses")
    else:
        sc = xae_split_match_clause(head(cls))
        pat = al_at(sc, 0)
        npat = xae_norm_top_pat(pat, is_adt)
        xae_pat_check_dups(npat, genv, {})
        xae_pat_check_ors(npat, genv)
        if (al_truthy(is_adt) and
            (not al_truthy(al_at(sc, 1))) and
            al_eq(npat, sym("_")) and
            pairp(tail(cls))):
            return xae_raise("Match error: unreachable arm after wildcard")
        else:
            return xae_validate_match_clauses(tail(cls), genv, is_adt)

# Evaluates match arms in order with explicit unboxed depth `d`, preserving tail-call optimization for arm bodies.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_eval_match_clauses_d(scrut, cls, lenv, genv, is_adt, d: int):
    if (cls is None):
        if al_truthy(is_adt):
            return xae_raise("Match failure")
        else:
            return (None, genv)
    elif (not pairp(cls)):
        return xae_raise("Malformed match clauses")
    else:
        sc = xae_split_match_clause(head(cls))
        pat = al_at(sc, 0)
        hasg = al_at(sc, 1)
        guard = al_at(sc, 2)
        body = al_at(sc, 3)
        res = xae_match_pat(xae_norm_top_pat(pat, is_adt), scrut, lenv, genv)
        if (res is None):
            return xae_eval_match_clauses_d(scrut, tail(cls), lenv, genv, is_adt, d)
        elif (not al_truthy(hasg)):
            if (body is None):
                return (None, genv)
            else:
                return xae_eval_seq_d(body, tail(res), genv, d)
        else:
            gv, ng = xae_eval_nt_d(guard, tail(res), genv, d)
            if al_truthy(gv):
                if (body is None):
                    return (None, ng)
                else:
                    return xae_eval_seq_d(body, tail(res), ng, d)
            else:
                return xae_eval_match_clauses_d(scrut, tail(cls), lenv, ng, is_adt, d)

# Evaluates match arms in order with optional :when guards, raising Match failure on unmatched ADT scrutinees.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_eval_match_clauses(scrut, cls, lenv, genv, is_adt):
    return xae_eval_match_clauses_d(scrut, cls, lenv, genv, is_adt, xae_genv_depth(genv))

# Recognizes built-in Alien type names and reserved keywords that cannot be used as generic type parameters.
def xae_known_type_sym_p(sym_2):
    if (not symbolp(sym_2)):
        return None
    else:
        s = string_downcase(str(sym_2))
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
                                                                                                        al_equal(s, "t") or
                                                                                                        (
                                                                                                            al_equal(s, "nil") or
                                                                                                            (
                                                                                                                al_equal(s, "_") or
                                                                                                                (
                                                                                                                    al_equal(s, "list") or
                                                                                                                    (
                                                                                                                        al_equal(s, "pair") or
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

# Recognizes built-in atomic type names valid bare in type positions (excluding declaration keywords).
def xae_atomic_type_sym_p(sym_2):
    if (not symbolp(sym_2)):
        return None
    else:
        s = string_downcase(str(sym_2))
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
                                                                                                        al_equal(s, "t") or
                                                                                                        (
                                                                                                            al_equal(s, "nil") or
                                                                                                            (
                                                                                                                al_equal(s, "_") or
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
            )
        )

# Lists the container base types eligible for ! uniqueness/FBIP annotations.
def xae_type_fbip_base_p(s):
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

# Tests whether a symbol starts with '!' (used for capability and uniqueness type annotations).
def xae_sym_bang_p(x):
    return (
        (lambda s: (al_bool((al_len(s) > 0)) and al_bool(al_num_eq(al_at(s, 0), 33))))(str(x))
        if symbolp(x)
        else None
    )

# Validates a !-prefixed uniqueness type annotation and returns its lowercase base container name.
def xae_check_bang_type(typ):
    s = (typ if stringp(typ) else str(typ))
    base = (string_downcase(al_sub(s, 1, al_len(s))) if (al_len(s) > 1) else "")
    if al_truthy(xae_type_fbip_base_p(base)):
        return base
    else:
        return xae_raise("Uniqueness annotation ! only supported on vec/map/i64-vec/f64-vec/f32-vec/i32-vec/u8-vec")

# Validates every type expression element in a proper type argument list with the given allow-bang policy.
def xae_validate_type_expr_list(xs, allow_bang):
    if (xs is None):
        return True
    elif pairp(xs):
        xae_validate_type_expr_bangs_in(head(xs), allow_bang)
        return xae_validate_type_expr_list(tail(xs), allow_bang)
    else:
        return xae_raise("Type error: malformed type argument list")

# Validates !-uniqueness annotations (disallowing nested !), container arities, and non-type/reserved/wildcard args inside type expressions.
def xae_validate_type_expr_bangs_in(texpr, allow_bang):
    if (texpr is None):
        if al_truthy(allow_bang):
            return True
        else:
            return xae_raise("Type error: invalid type argument nil")
    elif symbolp(texpr):
        if al_truthy(xae_sym_bang_p(texpr)):
            if al_truthy(allow_bang):
                xae_check_bang_type(texpr)
                return True
            else:
                return xae_raise("Type error: uniqueness annotation ! is only allowed at top level")
        elif (not al_truthy(allow_bang)):
            s = string_downcase(str(texpr))
            if (al_equal(s, "values") or
                al_equal(s, "struct") or
                al_equal(s, "data") or
                al_equal(s, "type") or
                al_equal(s, "module") or
                al_equal(s, "import") or
                al_equal(s, "_") or
                al_equal(s, "nil") or
                al_equal(s, "t")):
                return xae_raise(("Type error: invalid type argument " + s))
            else:
                return True
        else:
            return True
    elif pairp(texpr):
        if (symbolp(head(texpr)) and
            (not (head(texpr) is None)) and
            (xae_proper_list_len_loop(texpr, 0) >= 0)):
            hd = head(texpr)
            args = tail(texpr)
            isb = xae_sym_bang_p(hd)
            s = (xae_check_bang_type(hd) if al_truthy(isb) else string_downcase(str(hd)))
            n = xae_proper_list_len_loop(args, 0)
            if (al_truthy(isb) and (not al_truthy(allow_bang))):
                return xae_raise("Type error: uniqueness annotation ! is only allowed at top level")
            elif (al_truthy(isb) and al_equal(s, "vec")):
                if (not al_num_eq(n, 1)):
                    return xae_raise("Type error: !vec expects 1 type argument")
                else:
                    return xae_validate_type_expr_list(args, None)
            elif (al_truthy(isb) and al_equal(s, "map")):
                if (not al_num_eq(n, 2)):
                    return xae_raise("Type error: !map expects 2 type arguments")
                else:
                    return xae_validate_type_expr_list(args, None)
            elif al_truthy(isb):
                return xae_raise(("Type error: uniqueness annotation !" + s + " cannot be parameterized"))
            elif (al_equal(s, "vec") or al_equal(s, "list") or al_equal(s, "pvec")):
                if (not al_num_eq(n, 1)):
                    return xae_raise(("Type error: " + s + " expects 1 type argument"))
                else:
                    return xae_validate_type_expr_list(args, None)
            elif (al_equal(s, "map") or al_equal(s, "pair")):
                if (not al_num_eq(n, 2)):
                    return xae_raise(("Type error: " + s + " expects 2 type arguments"))
                else:
                    return xae_validate_type_expr_list(args, None)
            elif al_equal(s, "values"):
                if (n < 1):
                    return xae_raise("Type error: values expects at least 1 type argument")
                else:
                    return xae_validate_type_expr_list(args, None)
            elif al_equal(s, "struct"):
                if ((not al_num_eq(n, 1)) or (not symbolp(head(args))) or (head(args) is None)):
                    return xae_raise("Type error: invalid struct type specifier")
                else:
                    return True
            elif (al_equal(s, "fn") or al_equal(s, "function")):
                if ((not al_num_eq(n, 2)) or (xae_proper_list_len_loop(head(args), 0) < 0)):
                    return xae_raise(("Type error: invalid " + s + " type specifier"))
                else:
                    xae_validate_type_expr_list(head(args), None)
                    return xae_validate_type_expr_bangs_in(head(tail(args)), None)
            else:
                return xae_validate_type_expr_list(args, None)
        else:
            return xae_raise(("Type error: invalid type expression " + xae_format_sexp(texpr)))
    else:
        if al_truthy(allow_bang):
            return xae_raise(("Type error: invalid type expression " + xae_format_sexp(texpr)))
        else:
            return xae_raise(("Type error: invalid type argument " + xae_format_sexp(texpr)))

# Top-level entry validating !-uniqueness annotations and container type arguments inside a type expression.
def xae_validate_type_expr_bangs(texpr):
    return xae_validate_type_expr_bangs_in(texpr, True)

# Recognizes built-in parameterized type constructors (vec, list, map, pair, values, fn, struct).
def xae_builtin_type_ctor_p(s):
    return (
        al_equal(s, "vec") or
        (
            al_equal(s, "pvec") or
            (
                al_equal(s, "list") or
                (
                    al_equal(s, "map") or
                    (al_equal(s, "pair") or (al_equal(s, "values") or (al_equal(s, "fn") or al_equal(s, "struct"))))
                )
            )
        )
    )

# Validates and lowercases generic type parameters, rejecting reserved names, slashes, !-prefixes, and duplicates.
def xae_parse_tparams_loop(ps, nstr, seen, acc):
    if (ps is None):
        return reverse(acc)
    else:
        p = head(ps)
        if (not symbolp(p)):
            return xae_raise(("Type error: invalid type parameter " + str(p) + " in " + nstr))
        else:
            raw = str(p)
            low = string_downcase(raw)
            if (al_num_eq(al_len(raw), 0) or
                al_num_eq(al_at(raw, 0), 33) or
                (string_find(raw, "/", 0) >= 0) or
                al_truthy(xae_known_type_sym_p(p))):
                return xae_raise(("Type error: invalid type parameter " + raw + " in " + nstr))
            elif (low in seen):
                return xae_raise(("Type error: duplicate type parameter " + low + " in " + nstr))
            else:
                return xae_parse_tparams_loop(tail(ps), nstr, map_put(seen, low, True), cons(low, acc))

# Parses a struct or data type header (bare name or generic (Name T ...)) into #(name arity tparams).
def xae_parse_type_hdr(hdr, errpfx):
    if (symbolp(hdr) and (not (hdr is None))):
        return [string_downcase(str(hdr)), 0, None]
    elif (pairp(hdr) and
        (xae_proper_list_len_loop(hdr, 0) >= 0) and
        symbolp(head(hdr)) and
        (not (head(hdr) is None))):
        nstr = string_downcase(str(head(hdr)))
        if (not pairp(tail(hdr))):
            return xae_raise(("Type error: generic " + nstr + " expects at least 1 type parameter"))
        else:
            tps = xae_parse_tparams_loop(tail(hdr), nstr, {}, None)
            return [nstr, xae_proper_list_len_loop(tps, 0), tps]
    else:
        return xae_raise((errpfx + ": expected type name"))

# Extracts the function or type name symbol from a plain symbol or generic (Name T ...) header, or nil if invalid.
def xae_def_hdr_name(hdr):
    if (symbolp(hdr) and (not (hdr is None))):
        return hdr
    elif (pairp(hdr) and symbolp(head(hdr)) and (not (head(hdr) is None))):
        return head(hdr)
    else:
        return None

# Parses a def/def-/defun/defun-local header (name or (name tp1 ...)) into #(name-sym tparams tpset), rejecting invalid headers.
def xae_parse_fn_hdr(hdr):
    if (symbolp(hdr) and (not (hdr is None))):
        return [hdr, None, {}]
    elif pairp(hdr):
        if (xae_proper_list_len_loop(hdr, 0) < 0):
            return xae_raise("Type error: malformed generic function header")
        elif ((not symbolp(head(hdr))) or (head(hdr) is None)):
            return xae_raise("Type error: invalid generic function header")
        elif (not pairp(tail(hdr))):
            return xae_raise(("Type error: generic " + string_downcase(str(head(hdr))) + " expects at least 1 type parameter"))
        else:
            nstr = string_downcase(str(head(hdr)))
            tps = xae_parse_tparams_loop(tail(hdr), nstr, {}, None)
            return [head(hdr), tps, xae_tparam_set(tps, {})]
    else:
        return xae_raise("defun requires name, params, and body")

# Parses a (type Alias ...) or (type (Alias tp1 ...) ...) header into #(name arity tparams), rejecting reserved or invalid names.
def xae_parse_type_alias_hdr(hdr):
    if (symbolp(hdr) and (not (hdr is None))):
        raw = str(hdr)
        low = string_downcase(raw)
        if (al_num_eq(al_len(raw), 0) or
            al_truthy(xae_sym_bang_p(hdr)) or
            al_truthy(xae_known_type_sym_p(hdr))):
            return xae_raise(("Type error: invalid type alias name " + raw))
        else:
            return [low, 0, None]
    elif pairp(hdr):
        if (xae_proper_list_len_loop(hdr, 0) < 0):
            return xae_raise("Type error: malformed type alias header")
        elif ((not symbolp(head(hdr))) or (head(hdr) is None)):
            return xae_raise("Type error: invalid type alias header")
        else:
            raw = str(head(hdr))
            low = string_downcase(raw)
            if (al_num_eq(al_len(raw), 0) or
                al_truthy(xae_sym_bang_p(head(hdr))) or
                al_truthy(xae_known_type_sym_p(head(hdr)))):
                return xae_raise(("Type error: invalid type alias name " + raw))
            elif (not pairp(tail(hdr))):
                return xae_raise(("Type error: generic " + low + " expects at least 1 type parameter"))
            else:
                tps = xae_parse_tparams_loop(tail(hdr), low, {}, None)
                return [low, xae_proper_list_len_loop(tps, 0), tps]
    else:
        return xae_raise("Type error: invalid type alias header")

# Scans for the rightmost '/' in a qualified name to separate module prefix from local type name.
def xae_split_mod_prefix_loop(s: str, i: int, last: int) -> XaeStrPair:
    if (i >= al_len(s)):
        if (last < 0):
            return cons("", s)
        else:
            return cons(al_sub(s, 0, al_wrap((last + 1))), al_sub(s, al_wrap((last + 1)), al_len(s)))
    else:
        return xae_split_mod_prefix_loop(s, al_wrap((i + 1)), (i if al_num_eq(al_at(s, i), 47) else last))

# Splits a possibly module-qualified type name into (prefix-with-slash . base-name).
def xae_split_mod_prefix(s: str) -> XaeStrPair:
    return xae_split_mod_prefix_loop(s, 0, -1)

# Queries the registered generic type-parameter arity for a declared struct, data type, or type alias.
def xae_lookup_tdecl_arity(nm: str, smap: XaeSymMap):
    hit = smap.get(string_to_symbol(("__typ_decl:" + nm)))
    if (not (hit is None)):
        return hit
    else:
        return None

# Looks up a registered type alias record #(tparams rhs) by lowercase name, returning nil when absent.
def xae_lookup_alias(nm: str, smap: XaeSymMap):
    return smap.get(string_to_symbol(("__typ_alias:" + nm)))

# Collects all alias names referenced across a list of type expressions for cycle detection.
def xae_alias_refs_list(xs, tpset: XaeStrSet, smap: XaeSymMap, acc: XaeStrList) -> XaeStrList:
    if (not pairp(xs)):
        return acc
    else:
        return xae_alias_refs_list(tail(xs), tpset, smap, xae_alias_refs_loop(head(xs), tpset, smap, acc))

# Walks a type expression collecting every referenced type alias name while ignoring bound type parameters.
def xae_alias_refs_loop(texpr, tpset: XaeStrSet, smap: XaeSymMap, acc: XaeStrList) -> XaeStrList:
    if (texpr is None):
        return acc
    elif symbolp(texpr):
        if al_truthy(xae_sym_bang_p(texpr)):
            return acc
        else:
            s = string_downcase(str(texpr))
            if ((s in tpset) or (xae_lookup_alias(s, smap) is None)):
                return acc
            else:
                return cons(s, acc)
    elif (pairp(texpr) and
        (xae_proper_list_len_loop(texpr, 0) >= 0) and
        symbolp(head(texpr)) and
        (not (head(texpr) is None))):
        hd = head(texpr)
        hs = string_downcase(str(hd))
        args = tail(texpr)
        acc1 = (
            acc
            if (al_truthy(xae_sym_bang_p(hd)) or (xae_lookup_alias(hs, smap) is None))
            else cons(hs, acc)
        )
        if ((al_equal(hs, "fn") or al_equal(hs, "function")) and
            pairp(args) and
            pairp(tail(args)) and
            (tail(tail(args)) is None)):
            return xae_alias_refs_loop(head(tail(args)), tpset, smap, xae_alias_refs_list(head(args), tpset, smap, acc1))
        else:
            return xae_alias_refs_list(args, tpset, smap, acc1)
    elif pairp(texpr):
        return xae_alias_refs_loop(tail(texpr), tpset, smap, xae_alias_refs_loop(head(texpr), tpset, smap, acc))
    else:
        return acc

# Runs DFS cycle detection over a list of alias dependency names, threading the completed-node set.
def xae_alias_check_dfs_list(refs: XaeStrList, visiting: XaeStrSet, done: XaeStrSet, smap: XaeSymMap) -> XaeStrSet:
    if (refs is None):
        return done
    else:
        return xae_alias_check_dfs_list(tail(refs), visiting, xae_alias_check_dfs(head(refs), visiting, done, smap), smap)

# Detects direct or mutual cycles in type alias definitions via DFS and raises a Type error on cycles.
def xae_alias_check_dfs(nm: str, visiting: XaeStrSet, done: XaeStrSet, smap: XaeSymMap) -> XaeStrSet:
    if (nm in visiting):
        return xae_raise(("Type error: cyclic type alias " + nm))
    elif (nm in done):
        return done
    else:
        arec = xae_lookup_alias(nm, smap)
        if (arec is None):
            return map_put(done, nm, True)
        else:
            tpset = xae_tparam_set(al_at(arec, 0), {})
            rhs = al_at(arec, 1)
            refs = xae_alias_refs_loop(rhs, tpset, smap, None)
            done1 = xae_alias_check_dfs_list(refs, map_put(visiting, nm, True), done, smap)
            return map_put(done1, nm, True)

# Checks all registered type alias names in a batch for direct or mutual dependency cycles.
def xae_alias_check_all(names: XaeStrList, done: XaeStrSet, smap: XaeSymMap) -> XaeStrSet:
    if (names is None):
        return done
    else:
        return xae_alias_check_all(tail(names), xae_alias_check_dfs(head(names), {}, done, smap), smap)

# Validates every element of a type argument list against declared types, arities, and in-scope type parameters.
def xae_validate_type_list(xs, smap, tpset, intarg):
    if (xs is None):
        return True
    elif pairp(xs):
        xae_validate_type_expr(head(xs), smap, tpset, intarg)
        return xae_validate_type_list(tail(xs), smap, tpset, intarg)
    else:
        return xae_raise("Type error: malformed type argument list")

# Strictly validates a surface type expression: !-uniqueness, builtin/user/alias arities, fn types, and scoped type params.
def xae_validate_type_expr(texpr, smap, tpset, intarg):
    if (texpr is None):
        if al_truthy(intarg):
            return xae_raise("Type error: invalid type argument nil")
        else:
            return True
    elif symbolp(texpr):
        s = string_downcase(str(texpr))
        if al_truthy(xae_sym_bang_p(texpr)):
            if al_truthy(intarg):
                return xae_raise("Type error: uniqueness annotation ! is only allowed at top level")
            else:
                xae_check_bang_type(texpr)
                return True
        elif al_truthy(xae_atomic_type_sym_p(texpr)):
            if (al_truthy(intarg) and (al_equal(s, "t") or al_equal(s, "nil") or al_equal(s, "_"))):
                return xae_raise(("Type error: invalid type argument " + s))
            else:
                return True
        elif al_truthy(xae_known_type_sym_p(texpr)):
            return xae_raise(("Type error: invalid type expression " + s))
        elif (s in tpset):
            return True
        else:
            ar = xae_lookup_tdecl_arity(s, smap)
            if (ar is None):
                return xae_raise(("Type error: unknown type " + s))
            elif al_num_eq(ar, 0):
                return True
            else:
                return xae_raise(("Type error: type " + s + " expects " + str(ar) + (" type argument, got 0" if al_num_eq(ar, 1) else " type arguments, got 0")))
    elif pairp(texpr):
        if (not ((xae_proper_list_len_loop(texpr, 0) >= 0) and
            symbolp(head(texpr)) and
            (not (head(texpr) is None)))):
            return xae_raise(("Type error: invalid type expression " + xae_format_sexp(texpr)))
        else:
            hd = head(texpr)
            args = tail(texpr)
            isb = xae_sym_bang_p(hd)
            s = (xae_check_bang_type(hd) if al_truthy(isb) else string_downcase(str(hd)))
            n = xae_proper_list_len_loop(args, 0)
            if (al_truthy(isb) and al_truthy(intarg)):
                return xae_raise("Type error: uniqueness annotation ! is only allowed at top level")
            elif (al_truthy(isb) and al_equal(s, "vec")):
                if (not al_num_eq(n, 1)):
                    return xae_raise("Type error: !vec expects 1 type argument")
                else:
                    return xae_validate_type_expr(head(args), smap, tpset, True)
            elif (al_truthy(isb) and al_equal(s, "map")):
                if (not al_num_eq(n, 2)):
                    return xae_raise("Type error: !map expects 2 type arguments")
                else:
                    return xae_validate_type_list(args, smap, tpset, True)
            elif al_truthy(isb):
                return xae_raise(("Type error: uniqueness annotation !" + s + " cannot be parameterized"))
            elif (al_equal(s, "vec") or al_equal(s, "list") or al_equal(s, "pvec")):
                if (not al_num_eq(n, 1)):
                    return xae_raise(("Type error: " + s + " expects 1 type argument"))
                else:
                    return xae_validate_type_expr(head(args), smap, tpset, True)
            elif (al_equal(s, "map") or al_equal(s, "pair")):
                if (not al_num_eq(n, 2)):
                    return xae_raise(("Type error: " + s + " expects 2 type arguments"))
                else:
                    return xae_validate_type_list(args, smap, tpset, True)
            elif al_equal(s, "values"):
                if (n < 1):
                    return xae_raise("Type error: values expects at least 1 type argument")
                else:
                    return xae_validate_type_list(args, smap, tpset, True)
            elif al_equal(s, "struct"):
                if ((not al_num_eq(n, 1)) or (not symbolp(head(args))) or (head(args) is None)):
                    return xae_raise("Type error: invalid struct type specifier")
                else:
                    return True
            elif (al_equal(s, "fn") or al_equal(s, "function")):
                if ((not al_num_eq(n, 2)) or (xae_proper_list_len_loop(head(args), 0) < 0)):
                    return xae_raise(("Type error: invalid " + s + " type specifier"))
                else:
                    xae_validate_type_list(head(args), smap, tpset, True)
                    return xae_validate_type_expr(head(tail(args)), smap, tpset, True)
            else:
                ar = xae_lookup_tdecl_arity(s, smap)
                if (not (ar is None)):
                    if (not al_num_eq(n, ar)):
                        return xae_raise(("Type error: type " + s + " expects " + str(ar) + (" type argument, got " if al_num_eq(ar, 1) else " type arguments, got ") + str(n)))
                    else:
                        return xae_validate_type_list(args, smap, tpset, True)
                elif al_truthy(xae_known_type_sym_p(hd)):
                    return xae_raise(("Type error: type " + s + " expects 0 type arguments, got " + str(n)))
                else:
                    return xae_raise(("Type error: unknown parameterized type " + s))
    else:
        return xae_raise(("Type error: invalid type expression " + xae_format_sexp(texpr)))

# Builds a simultaneous type-parameter substitution map pairing each formal tparam string with (expanded-type . node-size).
def xae_bind_tparam_sub(tps, args, szs, acc):
    if ((tps is None) or (args is None)):
        return acc
    else:
        return xae_bind_tparam_sub(tail(tps), tail(args), tail(szs), map_put(acc, head(tps), cons(head(args), head(szs))))

# Expands all type aliases across a list of type expressions while threading expanded node sizes and the shared budget.
def xae_expand_type_list_in(xs, smap, tpset, submap, visiting, budget, eacc, szacc, tot_sz):
    if (xs is None):
        return (reverse(eacc), reverse(szacc), tot_sz, budget)
    else:
        et, sz, b1 = xae_expand_type_in(head(xs), smap, tpset, submap, visiting, budget)
        return xae_expand_type_list_in(tail(xs), smap, tpset, submap, visiting, b1, cons(et, eacc), cons(sz, szacc), al_wrap((tot_sz + sz)))

# Hygienically expands type aliases with simultaneous substitution, cycle detection, and a shared 4096-node budget.
def xae_expand_type_in(texpr, smap, tpset, submap, visiting, budget):
    if (budget <= 0):
        return xae_raise("Type error: type alias expansion limit exceeded")
    else:
        b0 = al_wrap((budget - 1))
        if (texpr is None):
            return (None, 1, b0)
        elif symbolp(texpr):
            if al_truthy(xae_sym_bang_p(texpr)):
                return (texpr, 1, b0)
            else:
                s = string_downcase(str(texpr))
                if (s in submap):
                    ent = submap.get(s)
                    sz = tail(ent)
                    if (budget < sz):
                        return xae_raise("Type error: type alias expansion limit exceeded")
                    else:
                        return (head(ent), sz, al_wrap((budget - sz)))
                elif (s in tpset):
                    return (texpr, 1, b0)
                else:
                    arec = xae_lookup_alias(s, smap)
                    if (arec is None):
                        return (texpr, 1, b0)
                    else:
                        tps = al_at(arec, 0)
                        rhs = al_at(arec, 1)
                        if (not (tps is None)):
                            want = xae_proper_list_len_loop(tps, 0)
                            return xae_raise(("Type error: type " + s + " expects " + str(want) + (" type argument, got 0" if al_num_eq(want, 1) else " type arguments, got 0")))
                        elif (s in visiting):
                            return xae_raise(("Type error: cyclic type alias " + s))
                        else:
                            return xae_expand_type_in(rhs, smap, {}, {}, map_put(visiting, s, True), b0)
        elif (pairp(texpr) and symbolp(head(texpr)) and (not (head(texpr) is None))):
            hd = head(texpr)
            args = tail(texpr)
            hs = string_downcase(str(hd))
            if (al_equal(hs, "fn") or al_equal(hs, "function")):
                if (pairp(args) and pairp(tail(args)) and (tail(tail(args)) is None)):
                    eparams, _pszs, psz, b1 = xae_expand_type_list_in(head(args), smap, tpset, submap, visiting, b0, None, None, 0)
                    eret, rsz, b2 = xae_expand_type_in(head(tail(args)), smap, tpset, submap, visiting, b1)
                    return ([hd, eparams, eret], al_wrap((1 + al_wrap((psz + rsz)))), b2)
                else:
                    return (texpr, 1, b0)
            elif al_equal(hs, "struct"):
                if (pairp(args) and (tail(args) is None) and symbolp(head(args))):
                    et, esz, b1 = xae_expand_type_in(head(args), smap, tpset, submap, visiting, b0)
                    return (([hd, et] if symbolp(et) else et), al_wrap((1 + esz)), b1)
                else:
                    return (texpr, 1, b0)
            else:
                arec = (None if al_truthy(xae_sym_bang_p(hd)) else xae_lookup_alias(hs, smap))
                if (arec is None):
                    eargs, _szs, asz, b1 = xae_expand_type_list_in(args, smap, tpset, submap, visiting, b0, None, None, 0)
                    return (cons(hd, eargs), al_wrap((1 + asz)), b1)
                else:
                    tps = al_at(arec, 0)
                    rhs = al_at(arec, 1)
                    want = xae_proper_list_len_loop(tps, 0)
                    got = xae_proper_list_len_loop(args, 0)
                    if (not al_num_eq(want, got)):
                        return xae_raise(("Type error: type " + hs + " expects " + str(want) + (" type argument, got " if al_num_eq(want, 1) else " type arguments, got ") + str(got)))
                    else:
                        eargs, eszs, _asz, b1 = xae_expand_type_list_in(args, smap, tpset, submap, visiting, b0, None, None, 0)
                        if (hs in visiting):
                            return xae_raise(("Type error: cyclic type alias " + hs))
                        else:
                            return xae_expand_type_in(rhs, smap, {}, xae_bind_tparam_sub(tps, eargs, eszs, {}), map_put(visiting, hs, True), b1)
        else:
            return (texpr, 1, b0)

# Entry point expanding all type aliases in a type expression under a bounded 4096-node expansion budget.
def xae_expand_type(texpr, smap, tpset, submap, visiting):
    et, _sz, _rem = xae_expand_type_in(texpr, smap, tpset, submap, visiting, 4096)
    return et

# Validates a surface type expression, expands all type aliases, and re-validates the expanded target type.
def xae_validate_and_expand_type(texpr, smap, tpset):
    xae_validate_type_expr(texpr, smap, tpset, None)
    et = xae_expand_type(texpr, smap, tpset, {}, {})
    xae_validate_type_expr(et, smap, tpset, None)
    return et

# Walks elements of a quasiquoted vector literal to validate typed let annotations inside depth-0 unquote holes.
def xae_validate_qq_vec_types(v, i, n, depth, smap, tpset):
    if (i >= n):
        return True
    else:
        xae_validate_qq_types(al_at(v, i), depth, smap, tpset)
        return xae_validate_qq_vec_types(v, al_wrap((i + 1)), n, depth, smap, tpset)

# Walks quasiquote templates (lists and vectors) to validate typed let annotations inside depth-0 unquote holes.
def xae_validate_qq_types(form, depth, smap, tpset):
    if vecp(form):
        return xae_validate_qq_vec_types(form, 0, al_len(form), depth, smap, tpset)
    elif (not pairp(form)):
        return True
    else:
        hd = head(form)
        tl = tail(form)
        if (symbolp(hd) and
            al_truthy((
                lambda hn:
                    (al_equal(hn, "unquote") or al_equal(hn, "unquote-splicing"))
            )(string_downcase(str(hd)))) and
            pairp(tl) and
            (tail(tl) is None)):
            if al_num_eq(depth, 0):
                return xae_validate_expr_types(head(tl), smap, tpset)
            else:
                return xae_validate_qq_types(head(tl), al_wrap((depth - 1)), smap, tpset)
        elif (symbolp(hd) and
            al_equal(string_downcase(str(hd)), "quasiquote") and
            pairp(tl) and
            (tail(tl) is None)):
            return xae_validate_qq_types(head(tl), al_wrap((depth + 1)), smap, tpset)
        else:
            xae_validate_qq_types(hd, depth, smap, tpset)
            return xae_validate_qq_types(tl, depth, smap, tpset)

# Validates typed let annotations across both test and body expressions of every cond clause.
def xae_validate_cond_types(cls, smap, tpset):
    if (not pairp(cls)):
        return True
    else:
        cl = head(cls)
        if pairp(cl):
            xae_validate_exprs_types(cl, smap, tpset)
        else:
            xae_validate_expr_types(cl, smap, tpset)
        return xae_validate_cond_types(tail(cls), smap, tpset)

# Validates type annotations and initializer expressions across a let/let*/par-let binding list.
def xae_validate_let_bnds_types(bnds, smap, tpset):
    if (not pairp(bnds)):
        return True
    else:
        b = head(bnds)
        if (pairp(b) and pairp(tail(b)) and (tail(tail(b)) is None)):
            lhs = head(b)
            if (pairp(lhs) and symbolp(head(lhs)) and pairp(tail(lhs)) and (tail(tail(lhs)) is None)):
                xae_validate_and_expand_type(head(tail(lhs)), smap, tpset)
            else:
                True
            xae_validate_expr_types(head(tail(b)), smap, tpset)
        else:
            True
        return xae_validate_let_bnds_types(tail(bnds), smap, tpset)

# Validates typed let annotations inside case clause bodies while skipping literal datum keys.
def xae_validate_case_types(cls, smap, tpset):
    if (not pairp(cls)):
        return True
    else:
        cl = head(cls)
        if pairp(cl):
            xae_validate_exprs_types(tail(cl), smap, tpset)
        else:
            True
        return xae_validate_case_types(tail(cls), smap, tpset)

# Validates typed let annotations inside match/recv-match guards, bodies, and :after timeouts while skipping patterns.
def xae_validate_match_types(cls, isrecv, smap, tpset):
    if (not pairp(cls)):
        return True
    else:
        cl = head(cls)
        if pairp(cl):
            pat = head(cl)
            rem = tail(cl)
            if (al_truthy(isrecv) and
                pairp(pat) and
                symbolp(head(pat)) and
                al_equal(string_downcase(str(head(pat))), ":after") and
                pairp(tail(pat))):
                xae_validate_expr_types(head(tail(pat)), smap, tpset)
                xae_validate_exprs_types(rem, smap, tpset)
            elif (pairp(rem) and
                symbolp(head(rem)) and
                al_equal(string_downcase(str(head(rem))), ":when") and
                pairp(tail(rem))):
                xae_validate_exprs_types(tail(rem), smap, tpset)
            else:
                xae_validate_exprs_types(rem, smap, tpset)
        else:
            True
        return xae_validate_match_types(tail(cls), isrecv, smap, tpset)

# Recursively validates typed let annotations across a list of expressions under the active function tpset.
def xae_validate_exprs_types(exprs, smap, tpset):
    if (not pairp(exprs)):
        return True
    else:
        xae_validate_expr_types(head(exprs), smap, tpset)
        return xae_validate_exprs_types(tail(exprs), smap, tpset)

# Walks an expression tree to enforce scoped type-parameter and alias validation on all nested typed let forms.
def xae_validate_expr_types(expr, smap, tpset):
    if (not pairp(expr)):
        return True
    else:
        hd = head(expr)
        args = tail(expr)
        if (not symbolp(hd)):
            return xae_validate_exprs_types(expr, smap, tpset)
        else:
            hn = string_downcase(str(hd))
            if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                return True
            elif al_equal(hn, "quasiquote"):
                if (pairp(args) and (tail(args) is None)):
                    return xae_validate_qq_types(head(args), 0, smap, tpset)
                else:
                    return True
            elif (al_equal(hn, "let") or al_equal(hn, "let*") or al_equal(hn, "par-let")):
                if pairp(args):
                    xae_validate_let_bnds_types(head(args), smap, tpset)
                    return xae_validate_exprs_types(tail(args), smap, tpset)
                else:
                    return True
            elif (al_equal(hn, "lambda") or al_equal(hn, "mv-let") or al_equal(hn, "bind")):
                if pairp(args):
                    return xae_validate_exprs_types(tail(args), smap, tpset)
                else:
                    return True
            elif al_equal(hn, "case"):
                if pairp(args):
                    xae_validate_expr_types(head(args), smap, tpset)
                    return xae_validate_case_types(tail(args), smap, tpset)
                else:
                    return True
            elif al_equal(hn, "cond"):
                return xae_validate_cond_types(args, smap, tpset)
            elif al_equal(hn, "match"):
                if pairp(args):
                    xae_validate_expr_types(head(args), smap, tpset)
                    return xae_validate_match_types(tail(args), None, smap, tpset)
                else:
                    return True
            elif al_equal(hn, "recv-match"):
                return xae_validate_match_types(args, True, smap, tpset)
            elif (al_equal(hn, "def") or
                al_equal(hn, "def-") or
                al_equal(hn, "defun") or
                al_equal(hn, "defun-local") or
                al_equal(hn, "struct") or
                al_equal(hn, "defstruct") or
                al_equal(hn, "data") or
                al_equal(hn, "export")):
                return True
            else:
                return xae_validate_exprs_types(args, smap, tpset)

# Validates typed let annotations in top-level expressions (descending into top-level progn) using an empty tpset.
def xae_validate_top_types(forms, smap):
    if (forms is None):
        return True
    else:
        f = head(forms)
        if (pairp(f) and
            symbolp(head(f)) and
            (not (head(f) is None)) and
            al_equal(string_downcase(str(head(f))), "progn") and
            al_truthy(xae_proper_list_p(f))):
            xae_validate_top_types(tail(f), smap)
        elif (pairp(f) and
            symbolp(head(f)) and
            (not (head(f) is None)) and
            al_equal(string_downcase(str(head(f))), "type")):
            True
        else:
            xae_validate_expr_types(f, smap, {})
        return xae_validate_top_types(tail(forms), smap)

# Lowercases a type symbol and strips any leading '!' uniqueness sigil.
def xae_unbang_type_str(sym_2):
    s = string_downcase(str(sym_2))
    if ((al_len(s) > 1) and al_num_eq(al_at(s, 0), 33)):
        return al_sub(s, 1, al_len(s))
    else:
        return s

# Checks that every element of a list is a well-formed type expression.
def xae_type_expr_list_p(xs, smap, tpset):
    if (xs is None):
        return True
    elif (pairp(xs) and al_truthy(xae_type_expr_p(head(xs), smap, tpset))):
        return xae_type_expr_list_p(tail(xs), smap, tpset)
    else:
        return None

# Recognizes valid type expressions so return-type refinements (T pred) are not confused with parameterized types.
def xae_type_expr_p(expr, smap, tpset):
    if symbolp(expr):
        s = xae_unbang_type_str(expr)
        return al_or(
            xae_known_type_sym_p(expr),
            lambda: al_or(
                (xae_type_fbip_base_p(s) if al_truthy(xae_sym_bang_p(expr)) else None),
                lambda: (
                    True
                    if (string_downcase(str(expr)) in tpset)
                    else (
                        lambda ar:
                            (al_bool((not (ar is None))) and al_bool(al_num_eq(ar, 0)))
                    )(xae_lookup_tdecl_arity(s, smap))
                )
            )
        )
    elif (pairp(expr) and
        (xae_proper_list_len_loop(expr, 0) >= 0) and
        symbolp(head(expr)) and
        (not (head(expr) is None)) and
        (not al_eq(head(expr), True))):
        hd = head(expr)
        args = tail(expr)
        raw_s = string_downcase(str(hd))
        is_bang = xae_sym_bang_p(hd)
        s = xae_unbang_type_str(hd)
        n = xae_proper_list_len_loop(args, 0)
        if (al_truthy(is_bang) and al_equal(s, "vec")):
            return (xae_type_expr_p(head(args), smap, tpset) if al_num_eq(n, 1) else None)
        elif (al_truthy(is_bang) and al_equal(s, "map")):
            return (xae_type_expr_list_p(args, smap, tpset) if al_num_eq(n, 2) else None)
        elif al_truthy(is_bang):
            return None
        elif (al_equal(s, "list") or al_equal(s, "vec") or al_equal(s, "pvec")):
            return (xae_type_expr_p(head(args), smap, tpset) if al_num_eq(n, 1) else None)
        elif (al_equal(s, "map") or al_equal(s, "pair")):
            return (xae_type_expr_list_p(args, smap, tpset) if al_num_eq(n, 2) else None)
        elif al_equal(s, "values"):
            return xae_type_expr_list_p(args, smap, tpset)
        elif al_equal(s, "struct"):
            return (xae_type_expr_p(head(args), smap, tpset) if al_num_eq(n, 1) else None)
        elif (al_equal(s, "fn") or al_equal(s, "function")):
            return (
                (
                    (
                        xae_type_expr_p(head(tail(args)), smap, tpset)
                        if al_truthy(xae_type_expr_list_p(head(args), smap, tpset))
                        else None
                    )
                    if (xae_proper_list_len_loop(head(args), 0) >= 0)
                    else None
                )
                if al_num_eq(n, 2)
                else None
            )
        else:
            ar = xae_lookup_tdecl_arity(raw_s, smap)
            return (
                ((xae_type_expr_list_p(args, smap, tpset) if al_num_eq(n, ar) else None) if (ar > 0) else None)
                if (not (ar is None))
                else None
            )
    else:
        return None

# Explicit-stack walk checking whether a return-annotation subform contains an unquoted reference to result.
def xae_ret_mentions_result_loop(stk):
    if (stk is None):
        return None
    else:
        expr = head(stk)
        rem = tail(stk)
        if (symbolp(expr) and (not (expr is None))):
            if al_equal(string_downcase(str(expr)), "result"):
                return True
            else:
                return xae_ret_mentions_result_loop(rem)
        elif pairp(expr):
            hd = head(expr)
            if (symbolp(hd) and
                (not (hd is None)) and
                al_truthy((lambda hn: (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")))(string_downcase(str(hd))))):
                return xae_ret_mentions_result_loop(rem)
            else:
                return xae_ret_mentions_result_loop(cons(hd, cons(tail(expr), rem)))
        else:
            return xae_ret_mentions_result_loop(rem)

# Detects whether a return-annotation subform mentions result, distinguishing refinement predicates from type args.
def xae_ret_mentions_result_p(expr):
    return xae_ret_mentions_result_loop([expr])

# Recognizes known refinement predicate head operators to distinguish (list (= x 999)) from invalid (vec (Bogus)).
def xae_ret_pred_head_p(p0):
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
                if (not (head(p0) is None))
                else None
            )
            if symbolp(head(p0))
            else None
        )
        if pairp(p0)
        else None
    )

# Separates a declared return type from an optional refinement predicate (T pred) attached to -> annotations.
def xae_split_ret_refinement(rawret, smap, tpset):
    if (pairp(rawret) and al_num_eq(xae_proper_list_len_loop(rawret, 0), 2)):
        t0 = head(rawret)
        p0 = head(tail(rawret))
        res_tp = al_bool(("result" in tpset))
        has_res = (xae_ret_mentions_result_p(p0) if (not al_truthy(res_tp)) else None)
        if ((not al_truthy(res_tp)) and al_eq(p0, sym("result"))):
            return cons(t0, p0)
        elif (not pairp(p0)):
            return cons(rawret, None)
        elif (symbolp(t0) and (not (t0 is None))):
            ts = string_downcase(str(t0))
            if (al_equal(ts, "values") or
                al_equal(ts, "fn") or
                al_equal(ts, "function") or
                al_equal(ts, "struct")):
                return cons(rawret, None)
            elif (al_equal(ts, "list") or
                al_equal(ts, "vec") or
                al_equal(ts, "pvec") or
                al_equal(ts, "!vec") or
                al_equal(ts, "map") or
                al_equal(ts, "!map") or
                al_equal(ts, "pair")):
                if (al_truthy(has_res) or al_truthy(xae_ret_pred_head_p(p0))):
                    return cons(t0, p0)
                else:
                    return cons(rawret, None)
            else:
                ar = xae_lookup_tdecl_arity(ts, smap)
                if ((not (ar is None)) and (ar > 0)):
                    if (al_num_eq(ar, 1) and (not al_truthy(has_res)) and al_truthy(xae_type_expr_p(p0, smap, tpset))):
                        return cons(rawret, None)
                    elif al_truthy(has_res):
                        return cons(t0, p0)
                    else:
                        return cons(rawret, None)
                elif al_truthy(xae_type_expr_p(rawret, smap, tpset)):
                    return cons(rawret, None)
                else:
                    return cons(t0, p0)
        else:
            return cons(t0, p0)
    else:
        return cons(rawret, None)

# Validates lowercase capability names against Alien's supported capability set.
def xae_cap_name_valid_p(low):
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

# Validates a single !cap annotation, explicitly rejecting the removed !pure annotation.
def xae_check_one_cap(sym_2):
    if (not symbolp(sym_2)):
        return xae_raise(("Unknown capability annotation: " + xae_format_sexp(sym_2)))
    else:
        raw = str(sym_2)
        if ((al_len(raw) < 2) or (not al_num_eq(al_at(raw, 0), 33))):
            return xae_raise(("Unknown capability annotation: " + raw))
        else:
            low = string_downcase(al_sub(raw, 1, al_len(raw)))
            if al_equal(low, "pure"):
                return xae_raise("Capability error: functions are pure by default; !pure is removed")
            elif al_truthy(xae_cap_name_valid_p(low)):
                return low
            else:
                return xae_raise(("Unknown capability annotation: " + raw))

# Validates every capability symbol inside a parenthesized (!cap1 !cap2 ...) capability list.
def xae_check_cap_list_loop(xs):
    if (xs is None):
        return True
    elif (not pairp(xs)):
        return xae_raise("Unknown capability annotation: invalid capability list")
    else:
        xae_check_one_cap(head(xs))
        return xae_check_cap_list_loop(tail(xs))

# Validates either a single capability symbol or a list of capability symbols on a function definition.
def xae_check_cap_spec(c0):
    if symbolp(c0):
        xae_check_one_cap(c0)
        return True
    elif pairp(c0):
        return xae_check_cap_list_loop(c0)
    else:
        return xae_raise("Unknown capability annotation: invalid capability spec")

# Consumes and validates an optional capability specification immediately before a function's contracts/body.
def xae_split_defun_cap(rest):
    if (pairp(rest) and pairp(tail(rest))):
        c0 = head(rest)
        if (al_truthy(xae_sym_bang_p(c0)) or (pairp(c0) and al_truthy(xae_sym_bang_p(head(c0))))):
            xae_check_cap_spec(c0)
            return tail(rest)
        else:
            return rest
    else:
        return rest

# Tail-recursively prepends reversed list elements onto a target list.
def xae_rev_append[A](rxs: list[A], tail_2: list[A]) -> list[A]:
    if (rxs is None):
        return tail_2
    else:
        return xae_rev_append(tail(rxs), cons(head(rxs), tail_2))

# Peels leading (requires ...), (ensures ...), and (decreases ...) clauses off a function body.
def xae_split_contracts_loop(forms, reqs_rev, ens_rev, decs_rev):
    if (pairp(forms) and pairp(tail(forms)) and pairp(head(forms)) and symbolp(head(head(forms)))):
        hd = string_downcase(str(head(head(forms))))
        if al_equal(hd, "requires"):
            return xae_split_contracts_loop(tail(forms), xae_rev_append(tail(head(forms)), reqs_rev), ens_rev, decs_rev)
        elif al_equal(hd, "ensures"):
            return xae_split_contracts_loop(tail(forms), reqs_rev, xae_rev_append(tail(head(forms)), ens_rev), decs_rev)
        elif al_equal(hd, "decreases"):
            return xae_split_contracts_loop(tail(forms), reqs_rev, ens_rev, xae_rev_append(tail(head(forms)), decs_rev))
        else:
            return [reverse(reqs_rev), reverse(ens_rev), reverse(decs_rev), forms]
    else:
        return [reverse(reqs_rev), reverse(ens_rev), reverse(decs_rev), forms]

# Strips type annotations from parameter or field declarations while validating and expanding types in scope.
def xae_strip_param_types_loop(xs, who: str, smap: XaeSymMap, tpset: XaeStrSet, acc: XaeSymList) -> XaeSymList:
    if (xs is None):
        return reverse(acc)
    elif pairp(xs):
        p = head(xs)
        if symbolp(p):
            return xae_strip_param_types_loop(tail(xs), who, smap, tpset, cons(p, acc))
        elif (pairp(p) and symbolp(head(p)) and pairp(tail(p)) and (tail(tail(p)) is None)):
            xae_validate_and_expand_type(head(tail(p)), smap, tpset)
            return xae_strip_param_types_loop(tail(xs), who, smap, tpset, cons(head(p), acc))
        else:
            return xae_raise((who + " expects symbol or (name type), got " + xae_format_sexp(p)))
    else:
        return xae_raise((who + " expects proper list"))

# Extracts bare parameter/field symbol names from an optionally typed declaration list.
def xae_strip_param_types(xs, who: str, smap: XaeSymMap, tpset: XaeStrSet) -> XaeSymList:
    return xae_strip_param_types_loop(xs, who, smap, tpset, None)

# Parses def/lambda parameters of shape x, (x T), or refined (x T pred), validating types and collecting inline requires.
def xae_parse_params_with_reqs_loop(xs, who, smap, tpset, pacc, racc):
    if (xs is None):
        return cons(reverse(pacc), reverse(racc))
    elif pairp(xs):
        p = head(xs)
        if symbolp(p):
            return xae_parse_params_with_reqs_loop(tail(xs), who, smap, tpset, cons(p, pacc), racc)
        elif (pairp(p) and symbolp(head(p)) and pairp(tail(p)) and (tail(tail(p)) is None)):
            xae_validate_and_expand_type(head(tail(p)), smap, tpset)
            return xae_parse_params_with_reqs_loop(tail(xs), who, smap, tpset, cons(head(p), pacc), racc)
        elif (pairp(p) and
            symbolp(head(p)) and
            pairp(tail(p)) and
            pairp(tail(tail(p))) and
            (tail(tail(tail(p))) is None)):
            xae_validate_and_expand_type(head(tail(p)), smap, tpset)
            return xae_parse_params_with_reqs_loop(tail(xs), who, smap, tpset, cons(head(p), pacc), cons(nth(2, p), racc))
        else:
            return xae_raise((who + " expects symbol, (name type), or (name type pred), got " + xae_format_sexp(p)))
    else:
        return xae_raise((who + " expects proper list"))

# Rejects typed parameter forms in lambda/mv-let/bind for parity with the AOT compiler.
def xae_reject_typed_binders(ps):
    if pairp(ps):
        if pairp(head(ps)):
            return xae_raise("Malformed lambda form: typed parameters are not supported in lambda/bind")
        else:
            return xae_reject_typed_binders(tail(ps))
    else:
        return True

# Extracts parameter names and any inline refinement predicates from a function parameter list.
def xae_parse_params_with_reqs(xs, who, smap, tpset):
    return xae_parse_params_with_reqs_loop(xs, who, smap, tpset, None, None)

# Runtime type descriptors (mirror of the compiler's normalised types):
#   0 any / 1 i64 (fixnum) / "i64raw" (raw all-i64 struct field: any int64)
#   "f64" "bool" "str" "sym" "slice" "f64-vec" "i64-vec" "f32-vec" "i32-vec"
#   "u8-vec" "vec" "map" "pid" "pair" "list" "fn"
#   (name-sym . dtype-key-sym)  struct / data type reference
# Constructs the (name-sym . __dtype:name) runtime type descriptor pair for struct/ADT checks.
def xae_struct_pt(s: str) -> tuple[str, str]:
    return cons(string_to_symbol(s), string_to_symbol(("__dtype:" + s)))

# Normalizes a lowercase atomic type name into the evaluator's compact runtime type descriptor.
def xae_norm_sym_type(s):
    if (al_equal(s, "any") or al_equal(s, "t") or al_equal(s, "nil") or al_equal(s, "_")):
        return 0
    elif (al_equal(s, "i64") or al_equal(s, "int") or al_equal(s, "fixnum")):
        return 1
    elif (al_equal(s, "f64") or al_equal(s, "float")):
        return "f64"
    elif (al_equal(s, "bool") or al_equal(s, "boolean")):
        return "bool"
    elif (al_equal(s, "str") or al_equal(s, "string")):
        return "str"
    elif (al_equal(s, "sym") or al_equal(s, "symbol")):
        return "sym"
    elif (al_equal(s, "slice") or
        al_equal(s, "f64-vec") or
        al_equal(s, "i64-vec") or
        al_equal(s, "f32-vec") or
        al_equal(s, "i32-vec") or
        al_equal(s, "u8-vec")):
        return s
    elif (al_equal(s, "vec") or al_equal(s, "vector")):
        return "vec"
    elif (al_equal(s, "pvec") or
        al_equal(s, "map") or
        al_equal(s, "pid") or
        al_equal(s, "pair") or
        al_equal(s, "list")):
        return s
    elif (al_equal(s, "fn") or al_equal(s, "function")):
        return "fn"
    else:
        return xae_struct_pt(s)

# Normalizes a surface type expression (expanding aliases, stripping !, and erasing generic type params) into a runtime descriptor.
def xae_norm_type(typ0, tpset, smap):
    typ = xae_expand_type(typ0, smap, tpset, {}, {})
    if (typ is None):
        return 0
    elif symbolp(typ):
        s = string_downcase(str(typ))
        if ((al_len(s) > 1) and al_num_eq(al_at(s, 0), 33)):
            return xae_norm_sym_type(al_sub(s, 1, al_len(s)))
        elif (s in tpset):
            return 0
        else:
            return xae_norm_sym_type(s)
    elif (pairp(typ) and symbolp(head(typ))):
        hs = xae_unbang_type_str(head(typ))
        if (al_equal(hs, "vec") or
            al_equal(hs, "pvec") or
            al_equal(hs, "list") or
            al_equal(hs, "map") or
            al_equal(hs, "pair")):
            return hs
        elif (al_equal(hs, "fn") or al_equal(hs, "function")):
            return "fn"
        elif al_equal(hs, "values"):
            return 0
        elif (al_equal(hs, "struct") and pairp(tail(typ)) and symbolp(head(tail(typ)))):
            return xae_struct_pt(string_downcase(str(head(tail(typ)))))
        else:
            return xae_struct_pt(hs)
    else:
        return 0

# Return-type marker of a declared `-> T`: the normalised type, or "any" for a declared type that needs no check
# (any/t/nil/bool-like) so the function still truncates its result to ONE value like the compiled modes do;
# `-> (values ...)` declares multiple results and keeps them (marker nil).
# Recognizes a (values ...) return-type annotation so multiple return values are not truncated.
def xae_values_type_p(typ):
    return (pairp(typ) and (symbolp(head(typ)) and al_equal(string_downcase(str(head(typ))), "values")))

# Produces the return-type check marker for a -> annotation, expanding aliases and preserving multi-values for -> (values ...).
def xae_ret_marker(typ0, tpset, smap):
    typ = xae_expand_type(typ0, smap, tpset, {}, {})
    if al_truthy(xae_values_type_p(typ)):
        return None
    else:
        nt = xae_norm_type(typ, tpset, smap)
        if al_equal(nt, 0):
            return "any"
        else:
            return nt

# Checks whether an integer fits in signed 64-bit two's-complement raw i64 range.
def xae_fix64p(v):
    return (numberp(v) and (al_bool((v >= -9223372036854775808)) and al_bool((v <= 9223372036854775807))))

# Evaluates a normalized runtime type guard against a value, matching AOT struct, ADT, and fixnum/raw-i64 checks.
def xae_type_ok_p(pt, v, smap):
    if al_equal(pt, 0):
        return True
    elif al_equal(pt, "any"):
        return True
    elif al_equal(pt, 1):
        return (xae_fix61p(v) if numberp(v) else None)
    elif pairp(pt):
        st = smap.get(head(pt))
        if ((not (st is None)) and symbolp(head(st))):
            return (
                vecp(v) and
                (al_bool(al_num_eq(al_len(v), al_wrap((tail(st) + 1)))) and al_eq(al_at(v, 0), head(st)))
            )
        else:
            dt = smap.get(tail(pt))
            if (dt is None):
                return True
            else:
                return (
                    (
                        (
                            lambda tg:
                                (
                                    (
                                        (al_bool((tg >= head(dt))) and al_bool((tg < al_wrap((head(dt) + tail(dt))))))
                                        if al_truthy(xae_fix61p(tg))
                                        else None
                                    )
                                    if numberp(tg)
                                    else None
                                )
                        )(al_at(v, 0))
                        if (al_len(v) >= 1)
                        else None
                    )
                    if vecp(v)
                    else None
                )
    elif al_equal(pt, "f64"):
        return f64p(v)
    elif al_equal(pt, "str"):
        return stringp(v)
    elif al_equal(pt, "sym"):
        return symbolp(v)
    elif al_equal(pt, "bool"):
        return True
    elif al_equal(pt, "list"):
        return (al_bool((v is None)) or pairp(v))
    elif al_equal(pt, "pair"):
        return pairp(v)
    elif al_equal(pt, "fn"):
        return (al_bool((not al_truthy(xae_futurep(v)))) if al_truthy(functionp(v)) else None)
    elif al_equal(pt, "vec"):
        return vecp(v)
    elif al_equal(pt, "pvec"):
        return pvecp(v)
    elif al_equal(pt, "map"):
        return mapp(v)
    elif al_equal(pt, "slice"):
        return slicep(v)
    elif al_equal(pt, "pid"):
        return pidp(v)
    elif al_equal(pt, "i64-vec"):
        return al_bool(isinstance(v, list))
    elif al_equal(pt, "f32-vec"):
        return al_bool(isinstance(v, list))
    elif al_equal(pt, "i32-vec"):
        return al_bool(isinstance(v, list))
    elif al_equal(pt, "u8-vec"):
        return al_bool(isinstance(v, list))
    elif al_equal(pt, "f64-vec"):
        return al_bool(isinstance(v, list))
    elif al_equal(pt, "i64raw"):
        return xae_fix64p(v)
    else:
        return True

# Checks all typed call arguments against parameter descriptors, raising compiler-parity overflow or type errors.
def xae_check_ptypes(pts, vals, smap, cname):
    if ((pts is None) or (vals is None)):
        return True
    elif al_truthy(xae_type_ok_p(head(pts), head(vals), smap)):
        return xae_check_ptypes(tail(pts), tail(vals), smap, cname)
    elif al_equal(head(pts), 1):
        if numberp(head(vals)):
            return xae_raise("i64 overflow: value is outside the 61-bit i64 range (-1152921504606846976 to 1152921504606846975)")
        else:
            return xae_raise(("Type error: expected i64, got " + xae_type_name(head(vals))))
    elif al_equal(head(pts), "i64raw"):
        if numberp(head(vals)):
            return xae_raise("i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)")
        else:
            return xae_raise(("Type error: expected i64, got " + xae_type_name(head(vals))))
    else:
        return xae_raise("Runtime type error")

# Checks a function's return value against all accumulated tail-chain return-type descriptors.
def xae_check_rets(pend, v, smap, cname):
    if (pend is None):
        return True
    elif al_truthy(xae_type_ok_p(head(pend), v, smap)):
        return xae_check_rets(tail(pend), v, smap, cname)
    elif al_equal(head(pend), 1):
        if numberp(v):
            return xae_raise("i64 overflow: value is outside the 61-bit i64 range (-1152921504606846976 to 1152921504606846975)")
        else:
            return xae_raise(("Type error: expected i64, got " + xae_type_name(v)))
    elif al_equal(head(pend), "i64raw"):
        if numberp(v):
            return xae_raise("i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)")
        else:
            return xae_raise(("Type error: expected i64, got " + xae_type_name(v)))
    else:
        return xae_raise("Runtime type error")

# Identifies type descriptors (nil, any/0, bool) that impose no runtime representation check.
def xae_pt_trivial_p(pt) -> bool:
    return (al_bool((pt is None)) or (al_equal(pt, 0) or al_equal(pt, "bool")))

# Removes existing occurrences of `pt` from a tail frame's pending return-type list for move-to-front dedup.
def xae_pt_remove(pt, xs: list[Any], acc: list[Any]) -> list[Any]:
    if (xs is None):
        return reverse(acc)
    elif al_equal(pt, head(xs)):
        return xae_pt_remove(pt, tail(xs), acc)
    else:
        return xae_pt_remove(pt, tail(xs), cons(head(xs), acc))

# Typed return with tail-call preservation using explicit unboxed depth `d` so self-tail loops avoid genv copies,
# moving each tail return type to the front (deduplicated) to preserve exact inner-to-outer error ordering.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_eval_seq_rt_d(body, lenv, cgenv, rt, cname, d: int):
    cur = xae_genv_chk(cgenv)
    if ((not (cur is None)) and al_num_eq(head(cur), d)):
        ps = tail(cur)
        g1 = (
            cgenv
            if (pairp(ps) and al_equal(rt, head(ps)))
            else xae_genv_with_chk(cgenv, cons(d, cons(rt, xae_pt_remove(rt, ps, None))))
        )
        return xae_eval_seq_d(body, lenv, g1, d)
    elif al_truthy(xae_depth_limit_p(d, cgenv)):
        return xae_raise("Maximum recursion depth exceeded")
    else:
        nd = al_wrap((d + 1))
        g1 = xae_genv_with_chk(cgenv, cons(nd, [rt]))
        res, ng = xae_eval_seq_d(body, lenv, g1, nd)
        pend_pair = xae_genv_chk(ng)
        pend = (tail(pend_pair) if (pairp(pend_pair) and al_num_eq(head(pend_pair), nd)) else [rt])
        ng1 = (cgenv if al_eq(ng, g1) else xae_genv_with_chk(ng, cur))
        xae_check_rets(pend, xae_single(res), xae_genv_structs(ng1), cname)
        return (xae_single(res), ng1)

# Typed return wrapper delegating to xae-eval-seq-rt-d at genv's stored depth.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_eval_seq_rt(body, lenv, cgenv, rt, cname):
    return xae_eval_seq_rt_d(body, lenv, cgenv, rt, cname, xae_genv_depth(cgenv))

# Extracts normalized runtime type descriptors for each parameter in a function signature.
def xae_params_ptypes(xs, tpset, smap):
    if pairp(xs):
        return cons(
            (
                xae_norm_type(head(tail(head(xs))), tpset, smap)
                if (pairp(head(xs)) and pairp(tail(head(xs))))
                else 0
            ),
            xae_params_ptypes(tail(xs), tpset, smap)
        )
    else:
        return None

# Checks whether every parameter type descriptor is untyped (0) so call-time type checks can be skipped.
def xae_all_trivial_p(pts: list[Any]) -> bool:
    return xae_list_all_p((lambda pt: al_equal(pt, 0)), pts)

# Heuristic distinguishing a single typed struct field (f T) from a list of untyped field names.
def xae_field_texpr_p(texpr, tpset, smap):
    if al_truthy(xae_known_type_sym_p(texpr)):
        return True
    elif al_truthy(xae_sym_bang_p(texpr)):
        xae_check_bang_type(texpr)
        return True
    elif symbolp(texpr):
        low = string_downcase(str(texpr))
        return (
            al_bool((string_find(low, "/", 0) >= 0)) or
            (
                al_bool((low in tpset)) or
                (
                    al_bool((not (smap.get(texpr) is None))) or
                    (
                        al_bool((not (smap.get(string_to_symbol(low)) is None))) or
                        al_bool((not (smap.get(string_to_symbol(("__typ_decl:" + low))) is None)))
                    )
                )
            )
        )
    elif (pairp(texpr) and (xae_proper_list_len_loop(texpr, 0) >= 0) and symbolp(head(texpr))):
        return True
    else:
        return None

# Normalizes both (struct S (f1 f2)) and (struct S f1 f2) field-list syntaxes into a uniform field list.
def xae_defstruct_raw_fields(r2, tpset, smap):
    if (r2 is None):
        return None
    elif ((tail(r2) is None) and ((head(r2) is None) or pairp(head(r2)))):
        f0 = head(r2)
        if (f0 is None):
            return None
        elif (symbolp(head(f0)) and
            pairp(tail(f0)) and
            (tail(tail(f0)) is None) and
            al_truthy(xae_field_texpr_p(head(tail(f0)), tpset, smap))):
            return [f0]
        else:
            return f0
    else:
        return r2

# Extracts normalized runtime type descriptors for each declared struct or ADT variant field.
def xae_field_pts(raw_fields, tpset, smap):
    if pairp(raw_fields):
        return cons(
            (
                xae_norm_type(head(tail(head(raw_fields))), tpset, smap)
                if (pairp(head(raw_fields)) and pairp(tail(head(raw_fields))))
                else 0
            ),
            xae_field_pts(tail(raw_fields), tpset, smap)
        )
    else:
        return None

# Detects unboxed all-i64 structs (1..6 fields, non-generic) whose fields accept full 64-bit raw i64s in AOT.
def xae_all_i64_pts_p(pts: list[Any]) -> bool:
    return xae_list_all_p((lambda pt: al_equal(pt, 1)), pts)

# Replaces fixnum-i64 descriptors with "i64raw" descriptors for unboxed all-i64 struct constructors and updaters.
def xae_raw_i64_pts(pts: list[Any]) -> XaeStrList:
    return xae_list_map_acc((lambda _p: "i64raw"), pts, None)

# Returns nil when all parameter descriptors are trivial so closures omit unnecessary runtime type checks.
def xae_opt_pts(pts: list[Any]) -> list[Any]:
    if al_truthy(xae_all_trivial_p(pts)):
        return None
    else:
        return pts

# Extracts lowercase symbol strings from a generic struct/data tparam list without raising on malformed items.
def xae_collect_sym_strs(xs, acc: XaeStrList) -> XaeStrList:
    if (not pairp(xs)):
        return acc
    elif (symbolp(head(xs)) and (not (head(xs) is None))):
        return xae_collect_sym_strs(tail(xs), cons(string_downcase(str(head(xs))), acc))
    else:
        return xae_collect_sym_strs(tail(xs), acc)

# Records generic struct/data type-parameter strings in smap under '__all_tparams (matching compiler legacy implicit scope).
def xae_smap_add_all_tparams(smap: XaeSymMap, tps: XaeStrList) -> XaeSymMap:
    if (tps is None):
        return smap
    else:
        cur = al_map_get_or(smap, sym("__all_tparams"), {})
        return map_put(smap, sym("__all_tparams"), xae_tparam_set(tps, cur))

# Builds a lookup set map from a list of keys to erase generic type parameters during normalization.
def xae_tparam_set[K](tps: list[K], acc: dict[K, bool]) -> dict[K, bool]:
    if (tps is None):
        return acc
    else:
        return xae_tparam_set(tail(tps), map_put(acc, head(tps), True))

# Rejects top-level definitions and struct/data-generated bindings that would hijack private stdlib twins.
def xae_chk_reserved_name(nm: str) -> bool:
    __xar_case_k = string_to_symbol(string_downcase(str(nm)))
    if al_equal(__xar_case_k, sym("xa-pvec-ok-p")) or al_equal(__xar_case_k, sym("xa-pvec-len")) or al_equal(__xar_case_k, sym("xa-pvec-ref")) or al_equal(__xar_case_k, sym("xa-std-parse-lisp-try")):
        return xae_raise(("Reserved internal name: " + str(nm)))
    else:
        return True

# Defines typed struct-field accessor (S-f) and functional updater (S-with-f) closures in global scope.
def xae_defstruct_fields_loop(nstr, fields, idx, genv, pts, cpts, rawi64):
    if (fields is None):
        return genv
    else:
        fstr = str(head(fields))
        accsym = string_to_symbol((nstr + "-" + fstr))
        updsym = string_to_symbol((nstr + "-with-" + fstr))
        _ra = xae_chk_reserved_name(accsym)
        _ru = xae_chk_reserved_name(updsym)
        stpt = xae_struct_pt(nstr)
        g1 = xae_env_define_global(accsym, xae_make_clo_t([sym("v")], [[sym("__xae_b_vec-ref"), sym("v"), idx]], None, genv, str(accsym), None, None, None, [stpt], ("i64raw" if al_truthy(rawi64) else head(pts))), genv)
        g2 = xae_env_define_global(updsym, xae_make_clo_t([sym("v"), sym("nv")], [[sym("__xae_b_vec-set"), sym("v"), idx, sym("nv")]], None, g1, str(updsym), None, None, None, [stpt, head(cpts)], None), g1)
        return xae_defstruct_fields_loop(nstr, tail(fields), al_wrap((idx + 1)), g2, tail(pts), tail(cpts), rawi64)

# Mirrors the compiler's xa-mac-validate-fields with identical messages: every struct/variant field spec is a bare
# symbol or a 2-element proper (field type) list with a symbol name, and field names are unique case-insensitively.
def xae_validate_fields(fields, pfx: str, ctx: str, seen: XaeStrSet) -> bool:
    if (fields is None):
        return True
    elif (not pairp(fields)):
        return xae_raise((pfx + ": malformed field list in " + ctx))
    else:
        sp = head(fields)
        if (not (symbolp(sp) or
            (pairp(sp) and symbolp(head(sp)) and pairp(tail(sp)) and (tail(tail(sp)) is None)))):
            return xae_raise((pfx + ": invalid field specification in " + ctx))
        else:
            fnm = string_downcase(str((head(sp) if pairp(sp) else sp)))
            if (fnm in seen):
                return xae_raise((pfx + ": duplicate field name " + fnm + " in " + ctx))
            else:
                return xae_validate_fields(tail(fields), pfx, ctx, map_put(seen, fnm, True))

# Mirrors the compiler's struct header checks: a struct may reuse neither an evaluated data type's name nor an earlier
# struct's (the `__typ_decl:` prescan entries exist for every declaration, so evaluation-only markers are used).
def xae_chk_struct_redecl(nstr: str, smap) -> bool:
    if (not (smap.get(string_to_symbol(("__dtype:" + nstr))) is None)):
        return xae_raise(("Struct error: type " + nstr + " conflicts with existing data type"))
    elif (not (smap.get(string_to_symbol(("__stype:" + nstr))) is None)):
        return xae_raise(("Struct error: duplicate struct type " + nstr))
    else:
        return True

# Evaluates (struct/defstruct ...), registering metadata and binding constructor, predicate, accessors, and updaters.
def xae_eval_defstruct(args, genv):
    if (not pairp(args)):
        return xae_raise("defstruct requires struct name")
    else:
        hinfo = xae_parse_type_hdr(head(args), "Struct error")
        nstr = al_at(hinfo, 0)
        _dchk = xae_chk_struct_redecl(nstr, xae_genv_structs(genv))
        _pchk = (
            True
            if al_truthy(xae_proper_list_p(args))
            else xae_raise("Struct error: malformed struct form")
        )
        ntparams = al_at(hinfo, 1)
        tparams = al_at(hinfo, 2)
        tpset = xae_tparam_set(tparams, {})
        sname = string_to_symbol(nstr)
        smap = xae_genv_structs(genv)
        smap0 = xae_smap_add_all_tparams(map_put(smap, string_to_symbol(("__typ_decl:" + nstr)), ntparams), tparams)
        r2 = tail(args)
        raw_fields = xae_defstruct_raw_fields(r2, tpset, smap0)
        _fchk = xae_validate_fields(raw_fields, "Struct error", nstr, {})
        fields = xae_strip_param_types(raw_fields, "defstruct", smap0, tpset)
        nf = xae_proper_list_len_loop(fields, 0)
        pts = xae_field_pts(raw_fields, tpset, smap0)
        rawi64 = (
            ((xae_all_i64_pts_p(pts) if (nf <= 6) else None) if (nf >= 1) else None)
            if al_num_eq(ntparams, 0)
            else None
        )
        cpts = (xae_raw_i64_pts(pts) if al_truthy(rawi64) else pts)
        tag = string_to_symbol(("__struct_" + nstr))
        mp = xae_split_mod_prefix(nstr)
        mksym = string_to_symbol((head(mp) + "make-" + tail(mp)))
        predsym = string_to_symbol((nstr + "-p"))
        _rm = xae_chk_reserved_name(mksym)
        _rp = xae_chk_reserved_name(predsym)
        smap1 = map_put(map_put(smap0, sname, cons(tag, nf)), string_to_symbol(("__stype:" + nstr)), True)
        g1 = xae_genv_with_structs(genv, smap1)
        g2 = xae_env_define_global(mksym, xae_make_clo_t(fields, [cons(sym("__xae_b_vec"), cons([sym("quote"), tag], fields))], None, g1, str(mksym), None, None, None, xae_opt_pts(cpts), None), g1)
        g3 = xae_env_define_global(predsym, xae_make_clo([sym("v")], [
            [
                sym("and"),
                [sym("__xae_b_vecp"), sym("v")],
                [
                    sym("and"),
                    [sym("__xae_b_fx="), [sym("__xae_b_vec-len"), sym("v")], al_wrap((nf + 1))],
                    [sym("__xae_b_eq"), [sym("__xae_b_vec-ref"), sym("v"), 0], [sym("quote"), tag]]
                ]
            ]
        ], None, g2, str(predsym)), g2)
        g4 = xae_defstruct_fields_loop(nstr, fields, 1, g3, pts, cpts, rawi64)
        return (sname, g4)

# Computes the polynomial rolling hash over an ADT type name matching the compiler's variant tag base.
def xae_data_hash_loop(s, i, n, acc):
    if (i >= n):
        return acc
    else:
        return xae_data_hash_loop(s, al_wrap((i + 1)), n, (((acc * 31) + al_at(s, i)) % 100000))

# Derives an ADT's deterministic integer base tag (1000 + hash*64) reserving a 64-tag slot per type.
def xae_data_base_tag(tlow):
    h = xae_data_hash_loop(tlow, 0, al_len(tlow), 7)
    return (1000 + ((h % 100000) * 64))

# Defines variant-checked field accessor closures (V-f) for one ADT variant in global scope.
def xae_data_fields_loop(vlow, fields, idx, nf, vtag, genv, pts, tpt):
    if (fields is None):
        return genv
    else:
        fstr = string_downcase(str(head(fields)))
        accsym = string_to_symbol((vlow + "-" + fstr))
        _ra = xae_chk_reserved_name(accsym)
        chk = [
            sym("and"),
            [sym("__xae_b_vecp"), sym("v")],
            [
                sym("and"),
                [sym("__xae_b_fx="), [sym("__xae_b_vec-len"), sym("v")], al_wrap((nf + 1))],
                [
                    sym("and"),
                    [sym("__xae_b_numberp"), [sym("__xae_b_vec-ref"), sym("v"), 0]],
                    [sym("__xae_b_fx="), [sym("__xae_b_vec-ref"), sym("v"), 0], vtag]
                ]
            ]
        ]
        body = [
            sym("if"),
            chk,
            [sym("__xae_b_vec-ref"), sym("v"), idx],
            [sym("__xa_b_error"), (vlow + "-" + fstr + ": wrong variant")]
        ]
        g1 = xae_env_define_global(accsym, xae_make_clo_t([sym("v")], [body], None, genv, str(accsym), None, None, None, [tpt], head(pts)), genv)
        return xae_data_fields_loop(vlow, tail(fields), al_wrap((idx + 1)), nf, vtag, g1, tail(pts), tpt)

# Mirrors the compiler's per-variant `data` checks in declaration order (malformed variant list, 64-variant cap, variant
# spec shape, reserved nil/t/_ names, field specs) with identical messages, before duplicate-variant checks.
def xae_data_precheck_loop(tstr: str, variants, k: int) -> bool:
    if (variants is None):
        return True
    elif (not pairp(variants)):
        return xae_raise(("Data error: malformed data declaration in " + tstr))
    elif (k >= 64):
        return xae_raise(("Data error: too many variants (max 64) in " + tstr))
    else:
        v = head(variants)
        if (not (symbolp(v) or (pairp(v) and al_truthy(xae_proper_list_p(v)) and symbolp(head(v))))):
            return xae_raise(("Data error: invalid variant spec in " + tstr))
        else:
            vlow = string_downcase(str((v if symbolp(v) else head(v))))
            if (al_equal(vlow, "nil") or al_equal(vlow, "t") or al_equal(vlow, "_")):
                return xae_raise(("Data error: reserved variant name " + vlow))
            else:
                xae_validate_fields((tail(v) if pairp(v) else None), "Data error", (tstr + "/" + vlow), {})
                return xae_data_precheck_loop(tstr, tail(variants), al_wrap((k + 1)))

# Validates ADT variant declarations up front (max 64 variants, unique names, valid field types) before mutating genv.
def xae_data_validate_loop(tstr, variants, k, smap, seen, acc, tpset):
    if (variants is None):
        return reverse(acc)
    elif (not pairp(variants)):
        return xae_raise("data: malformed variant list")
    elif (k >= 64):
        return xae_raise(("Data error: too many variants (max 64) in " + tstr))
    else:
        v = head(variants)
        if (not (symbolp(v) or (pairp(v) and symbolp(head(v))))):
            return xae_raise(("data: malformed variant " + xae_format_sexp(v)))
        else:
            vsym_raw = (v if symbolp(v) else head(v))
            vlow = string_downcase(str(vsym_raw))
            vsym = string_to_symbol(vlow)
            if ((vlow in seen) or (not (smap.get(vsym) is None))):
                return xae_raise(("Data error: duplicate variant name " + vlow))
            else:
                raw_fields = (tail(v) if pairp(v) else None)
                fields = xae_strip_param_types(raw_fields, "data", smap, tpset)
                return xae_data_validate_loop(tstr, tail(variants), al_wrap((k + 1)), smap, map_put(seen, vlow, True), cons([vsym, fields, xae_field_pts(raw_fields, tpset, smap)], acc), tpset)

# Registers each validated ADT variant tag and defines its constructor, variant predicate, and field accessors.
def xae_data_commit_loop(vspecs, base_tag, k, genv, arities_rev, tpt):
    if (vspecs is None):
        return (reverse(arities_rev), genv)
    else:
        spec = head(vspecs)
        vsym_raw = al_at(spec, 0)
        vlow = string_downcase(str(vsym_raw))
        vsym = string_to_symbol(vlow)
        fields = al_at(spec, 1)
        fpts = al_at(spec, 2)
        nf = xae_proper_list_len_loop(fields, 0)
        vtag = (base_tag + k)
        vpredsym = string_to_symbol((vlow + "-p"))
        _rv = xae_chk_reserved_name(vsym)
        _rp = xae_chk_reserved_name(vpredsym)
        g1 = xae_genv_with_structs(genv, map_put(xae_genv_structs(genv), vsym, cons(vtag, nf)))
        g2 = xae_env_define_global(vsym, xae_make_clo_t(fields, [cons(sym("__xae_b_vec"), cons(vtag, fields))], None, g1, vlow, None, None, None, xae_opt_pts(fpts), None), g1)
        g3 = xae_env_define_global(vpredsym, xae_make_clo([sym("v")], [
            [
                sym("and"),
                [sym("__xae_b_vecp"), sym("v")],
                [
                    sym("and"),
                    [sym("__xae_b_fx="), [sym("__xae_b_vec-len"), sym("v")], al_wrap((nf + 1))],
                    [
                        sym("and"),
                        [sym("__xae_b_numberp"), [sym("__xae_b_vec-ref"), sym("v"), 0]],
                        [sym("__xae_b_fx="), [sym("__xae_b_vec-ref"), sym("v"), 0], vtag]
                    ]
                ]
            ]
        ], None, g2, str(vpredsym)), g2)
        g4 = xae_data_fields_loop(vlow, fields, 1, nf, vtag, g3, fpts, tpt)
        return xae_data_commit_loop(tail(vspecs), base_tag, al_wrap((k + 1)), g4, cons(nf, arities_rev), tpt)

# Evaluates (data ...), checking duplicate/hash-collision tags and defining the type predicate plus all variants.
def xae_eval_data(args, genv):
    if (not pairp(args)):
        return xae_raise("data requires type name")
    else:
        hinfo = xae_parse_type_hdr(head(args), "Data error")
        tlow = al_at(hinfo, 0)
        ntparams = al_at(hinfo, 1)
        tname = string_to_symbol(tlow)
        base_tag = xae_data_base_tag(tlow)
        bkey = string_to_symbol(("__data_base:" + str(base_tag)))
        smap = xae_genv_structs(genv)
        bhit = smap.get(bkey)
        if (not (bhit is None)):
            if al_equal(bhit, tlow):
                return xae_raise(("Data error: duplicate data type " + tlow))
            else:
                return xae_raise(("Data error: tag hash collision for " + tlow))
        else:
            _sclash = (
                True
                if (smap.get(string_to_symbol(("__stype:" + tlow))) is None)
                else xae_raise(("Data error: type " + tlow + " conflicts with existing struct type"))
            )
            tpredsym = string_to_symbol((tlow + "-p"))
            _rtp = xae_chk_reserved_name(tpredsym)
            smap0 = xae_smap_add_all_tparams(map_put(smap, string_to_symbol(("__typ_decl:" + tlow)), ntparams), al_at(hinfo, 2))
            _vchk = xae_data_precheck_loop(tlow, tail(args), 0)
            vspecs = xae_data_validate_loop(tlow, tail(args), 0, smap0, {}, None, xae_tparam_set(al_at(hinfo, 2), {}))
            g1 = xae_genv_with_structs(genv, map_put(map_put(smap0, bkey, tlow), string_to_symbol(("__dtype:" + tlow)), cons(base_tag, xae_proper_list_len_loop(vspecs, 0))))
            arities, g2 = xae_data_commit_loop(vspecs, base_tag, 0, g1, None, xae_struct_pt(tlow))
            nv = xae_proper_list_len_loop(arities, 0)
            g3 = (
                xae_env_define_global(tpredsym, xae_make_clo([sym("v")], [None], None, g2, str(tpredsym)), g2)
                if al_num_eq(nv, 0)
                else (
                    lambda avec:
                        xae_env_define_global(tpredsym, xae_make_clo([sym("v")], [
                            [
                                sym("and"),
                                [sym("__xae_b_vecp"), sym("v")],
                                [
                                    sym("and"),
                                    [sym("__xae_b_fx>="), [sym("__xae_b_vec-len"), sym("v")], 1],
                                    [
                                        sym("and"),
                                        [sym("__xae_b_numberp"), [sym("__xae_b_vec-ref"), sym("v"), 0]],
                                        [
                                            sym("let"),
                                            [[sym("idx"), [sym("__xae_b_fx-"), [sym("__xae_b_vec-ref"), sym("v"), 0], base_tag]]],
                                            [
                                                sym("and"),
                                                [sym("__xae_b_fx>="), sym("idx"), 0],
                                                [
                                                    sym("and"),
                                                    [sym("__xae_b_fx<"), sym("idx"), nv],
                                                    [
                                                        sym("__xae_b_fx="),
                                                        [sym("__xae_b_vec-len"), sym("v")],
                                                        [sym("__xae_b_fx+"), [sym("__xae_b_vec-ref"), [sym("quote"), avec], sym("idx")], 1]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ], None, g2, str(tpredsym)), g2)
                )(vec(*arities))
            )
            return (tname, g3)

# Evaluates a (type Alias Target) or (type (Alias T ...) Target) declaration as a no-op returning nil after validation.
def xae_eval_type(args, genv):
    if (not al_num_eq(xae_proper_list_len_loop(args, 0), 2)):
        return xae_raise("Type error: malformed type alias (expected (type Name Target) or (type (Name T ...) Target))")
    else:
        hinfo = xae_parse_type_alias_hdr(head(args))
        aname = al_at(hinfo, 0)
        ntparams = al_at(hinfo, 1)
        tparams = al_at(hinfo, 2)
        rhs = head(tail(args))
        smap = xae_genv_structs(genv)
        prev = xae_lookup_alias(aname, smap)
        decl = xae_lookup_tdecl_arity(aname, smap)
        if ((not (prev is None)) and al_equal(al_at(prev, 0), tparams) and al_equal(al_at(prev, 1), rhs)):
            return (None, genv)
        elif (not (prev is None)):
            return xae_raise(("Type error: duplicate type alias " + aname))
        elif (not (decl is None)):
            return xae_raise(("Type error: duplicate type definition " + aname))
        else:
            smap1 = map_put(map_put(smap, string_to_symbol(("__typ_decl:" + aname)), ntparams), string_to_symbol(("__typ_alias:" + aname)), [tparams, rhs])
            _cyc = xae_alias_check_dfs(aname, {}, {}, smap1)
            _val = xae_validate_and_expand_type(rhs, smap1, xae_tparam_set(tparams, {}))
            return (None, xae_genv_with_structs(genv, smap1))

# Parses recv-match clauses and optional trailing ((:after ms) body...) timeout arm.
def xae_parse_recv_clauses_loop(clauses, seen_after, pcls, after_spec):
    if (clauses is None):
        if ((pcls is None) and (seen_after is None)):
            return xae_raise("recv-match: expected at least one clause")
        else:
            return [reverse(pcls), seen_after, after_spec]
    else:
        cl = head(clauses)
        if (not pairp(cl)):
            return xae_raise("recv-match: invalid clause")
        elif al_truthy(seen_after):
            return xae_raise("recv-match: :after clause must be last")
        else:
            c0 = head(cl)
            if (symbolp(c0) and al_equal(string_downcase(str(c0)), ":after")):
                return xae_raise("recv-match: :after clause must be ((:after timeout-ms) body...)")
            elif (pairp(c0) and symbolp(head(c0)) and al_equal(string_downcase(str(head(c0))), ":after")):
                if ((not pairp(tail(c0))) or (not (tail(tail(c0)) is None))):
                    return xae_raise("recv-match: :after expects 1 timeout expression")
                else:
                    return xae_parse_recv_clauses_loop(tail(clauses), True, pcls, cons(head(tail(c0)), tail(cl)))
            else:
                sc = xae_split_match_clause(cl)
                return xae_parse_recv_clauses_loop(tail(clauses), None, cons(sc, pcls), after_spec)

# Detects whether any recv-match arm mentions an ADT variant to apply ADT pattern rules.
def xae_recv_match_adt_p(pcls, smap):
    if (pcls is None):
        return None
    else:
        pat = al_at(head(pcls), 0)
        if al_truthy(xae_is_adt_match_p([[pat]], smap)):
            return True
        else:
            return xae_recv_match_adt_p(tail(pcls), smap)

# Checks all parsed recv-match clauses up front for duplicate pattern binders and asymmetric or-patterns.
def xae_recv_check_pcls(pcls, genv, is_adt):
    if (pcls is None):
        return True
    else:
        npat = xae_norm_top_pat(al_at(head(pcls), 0), is_adt)
        xae_pat_check_dups(npat, genv, {})
        xae_pat_check_ors(npat, genv)
        return xae_recv_check_pcls(tail(pcls), genv, is_adt)

# Walks the post-guard stash `cur` against the pre-guard FIFO envelopes `sf` (which end at the peeked envelope
# `menv`) by envelope identity, returning `(sk-rev tail stolen)`: survivors of the skipped prefix stay tested.
def xae_recv_reconcile_prefix(sf, cur, menv, nsk):
    if (pairp(cur) and (not al_eq(head(sf), menv))):
        if al_eq(head(cur), head(sf)):
            return xae_recv_reconcile_prefix(tail(sf), tail(cur), menv, cons(head(cur), nsk))
        else:
            return xae_recv_reconcile_prefix(tail(sf), cur, menv, nsk)
    elif (pairp(cur) and al_eq(head(cur), menv)):
        return (nsk, tail(cur), None)
    else:
        return (nsk, cur, True)

# Reconciles the post-guard host stash against the installed `saved` envelope list (O(1) when untouched), so
# duplicate `eq`/`equal` messages are never confused across nested receives, rebuilds or unwinds.
def xae_recv_reconcile(post, saved, menv, sk_rev, q):
    if al_eq(post, saved):
        return (sk_rev, q, None)
    else:
        return xae_recv_reconcile_prefix(saved, post, menv, None)

# Tries recv-match arms and their :when guards against one message (envelope `menv`) using unboxed depth `d`,
# preserving the host TLS[65480] FIFO envelope stash across guard unwinds and threading genv updates.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_recv_match_first_arm_d(pcls, msg, menv, lenv, genv, is_adt, sk_rev, q, q0ok, d: int):
    if (pcls is None):
        return (None, genv, sk_rev, q, None, q0ok)
    else:
        sc = head(pcls)
        pat = al_at(sc, 0)
        hasg = al_at(sc, 1)
        guard = al_at(sc, 2)
        body = al_at(sc, 3)
        res = xae_match_pat(xae_norm_top_pat(pat, is_adt), msg, lenv, genv)
        if (res is None):
            return xae_recv_match_first_arm_d(tail(pcls), msg, menv, lenv, genv, is_adt, sk_rev, q, q0ok, d)
        elif (not al_truthy(hasg)):
            return (cons(tail(res), body), genv, sk_rev, q, None, q0ok)
        else:
            saved = xae_rev_append(sk_rev, cons(menv, q))
            __xa_recv_stash_put(saved)
            gv, ng = xae_eval_nt_d(guard, tail(res), genv, d)
            post = __xa_recv_stash_take()
            nq0ok = (q0ok if al_eq(post, saved) else None)
            nsk, nq, stolen = xae_recv_reconcile(post, saved, menv, sk_rev, q)
            if al_truthy(gv):
                return (cons(tail(res), body), ng, nsk, nq, stolen, nq0ok)
            elif al_truthy(stolen):
                return (None, ng, nsk, nq, True, nq0ok)
            else:
                return xae_recv_match_first_arm_d(tail(pcls), msg, menv, lenv, ng, is_adt, nsk, nq, nq0ok, d)

# Scans host TLS[65480] stashed envelopes, then newly arriving mailbox messages (enveloped on arrival), with depth
# `d`, reusing the untouched incoming stash list on MPSC matches and keeping FIFO order across guard unwinds.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_recv_match_loop_d(pcls, is_adt, deadline, q, sk_rev, q0st, has_after, abody, lenv, genv, d: int):
    q0 = head(q0st)
    q0ok = tail(q0st)
    if pairp(q):
        menv = head(q)
        msg = head(menv)
        nq = tail(q)
        hit, ng, nsk, nq2, stolen, nq0ok = xae_recv_match_first_arm_d(pcls, msg, menv, lenv, genv, is_adt, sk_rev, nq, q0ok, d)
        if al_truthy(hit):
            __xa_recv_stash_put(xae_rev_append(nsk, nq2))
            if (tail(hit) is None):
                return (None, ng)
            else:
                return xae_eval_seq_d(tail(hit), head(hit), ng, d)
        else:
            nq0st = (q0st if al_eq(nq0ok, q0ok) else cons(q0, nq0ok))
            return xae_recv_match_loop_d(pcls, is_adt, deadline, nq2, (nsk if al_truthy(stolen) else cons(menv, nsk)), nq0st, has_after, abody, lenv, ng, d)
    else:
        got, ng1 = xae_recv_mbox_until(deadline, genv)
        if (got is None):
            __xa_recv_stash_put((q0 if al_truthy(q0ok) else (None if (sk_rev is None) else reverse(sk_rev))))
            if (abody is None):
                return (None, ng1)
            else:
                return xae_eval_seq_d(abody, lenv, ng1, d)
        else:
            msg = tail(got)
            menv = cons(msg, None)
            hit, ng2, nsk, nq2, stolen, nq0ok = xae_recv_match_first_arm_d(pcls, msg, menv, lenv, ng1, is_adt, sk_rev, None, q0ok, d)
            if al_truthy(hit):
                __xa_recv_stash_put((q0 if al_truthy(nq0ok) else xae_rev_append(nsk, nq2)))
                if (tail(hit) is None):
                    return (None, ng2)
                else:
                    return xae_eval_seq_d(tail(hit), head(hit), ng2, d)
            else:
                nq0st = (q0st if (q0ok is None) else cons(q0, None))
                return xae_recv_match_loop_d(pcls, is_adt, deadline, nq2, (nsk if al_truthy(stolen) else cons(menv, nsk)), nq0st, has_after, abody, lenv, ng2, d)

# Evaluates selective actor receive (recv-match ...) with explicit depth `d`, host TLS[65480] stash
# preservation across unwinds, fixnum :after timeout parity, and TCO for arm bodies.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_eval_recv_match_d(clauses, lenv, genv, d: int):
    parsed = xae_parse_recv_clauses_loop(clauses, None, None, None)
    pcls = al_at(parsed, 0)
    has_after = al_at(parsed, 1)
    aspec = al_at(parsed, 2)
    is_adt = xae_recv_match_adt_p(pcls, xae_genv_structs(genv))
    xae_recv_check_pcls(pcls, genv, is_adt)
    ams, ng1 = (
    (
        lambda av, ng0:
            (
                lambda iv:
                    ((iv, ng0) if al_truthy(xae_fix61p(iv)) else xae_raise("Expected integer"))
            )(xae_expect_int(av, "recv-match :after"))
    )(*(xae_eval_nt_d(head(aspec), lenv, genv, d)))
    if al_truthy(has_after)
    else (-1, genv)
)
    deadline = (-1 if (not al_truthy(has_after)) else (0 if (ams <= 0) else (lambda cms: (sys_time_ns() + (cms * 1000000)))((1000000000 if (ams > 1000000000) else ams))))
    abody = (tail(aspec) if al_truthy(has_after) else None)
    q = __xa_recv_stash_take()
    return xae_recv_match_loop_d(pcls, is_adt, deadline, q, None, cons(q, True), has_after, abody, lenv, ng1, d)

# Evaluates selective actor receive (recv-match ...) with pattern guards, mailbox stashing, and bounded timeouts.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_eval_recv_match(clauses, lenv, genv):
    return xae_eval_recv_match_d(clauses, lenv, genv, xae_genv_depth(genv))

# Recognizes unshadowable control/effectful builtins that module macro templates shield via __xa_b_* aliases.
def xae_mtp_shielded_bi_p(nm: str) -> bool:
    return (
        al_bool((string_find(nm, "|", 0) < 0)) and
        al_bool((string_find(
            "|error|xa-try|read-file|mmap-file|write-file|append-file|bytes-write-file|sys-exec|proc-spawn|proc-write|proc-read-line|proc-wait|print|print-err|write-stdout|read-line|cli-args|sys-argv|sys-time-ns|sys-stat|sys-readdir|sys-lstat|sys-readlink|sys-getcwd|sys-mkdir|sys-rename|sys-unlink|make-pid|node-listen|node-connect|unix-listen|unix-accept|unix-connect|unix-read-line|unix-read-line-bounded|unix-write|unix-write-bounded|unix-close|spawn|self|send|recv|recv-timeout|monitor|pmap|xa-write-elf-raw|xa-jit-call|xa-jit-sandbox|xa-jit-sandbox-stats|xa-jit-sandbox-isolated|",
            ("|" + (nm + "|")),
            0
        ) >= 0))
    )

# Extracts the canonical builtin name from a shielded __xa_b_* alias string, or nil when not a shielded alias.
def xae_shielded_bi_alias_name(s: str):
    if ((al_len(s) > 7) and al_num_eq(al_at(s, 0), 95) and al_num_eq(al_at(s, 1), 95)):
        low = string_downcase(s)
        if al_equal(al_sub(low, 0, 7), "__xa_b_"):
            bn = al_sub(low, 7, al_len(low))
            if al_truthy(xae_mtp_shielded_bi_p(bn)):
                return bn
            else:
                return None
        else:
            return None
    else:
        return None

# Standard symbol-head function call path (used when a hot builtin is shadowed, redefined, or called with non-fast arity).
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_eval_call_slow(hd, args, lenv, genv, d: int):
    bn = xae_shielded_bi_alias_name(str(hd))
    if al_truthy(bn):
        if ((not al_equal(bn, "error")) and al_truthy(xae_genv_pure_p(genv))):
            return xae_raise(("Undefined variable: " + str(hd)))
        else:
            arg_vals, ng1 = xae_eval_args_d(args, lenv, genv, d)
            return xae_dispatch_builtin_d(string_to_symbol(bn), arg_vals, ng1, d)
    else:
        fn = xae_env_lookup(hd, lenv, genv)
        arg_vals, ng1 = xae_eval_args_d(args, lenv, genv, d)
        return xae_apply_tail_d(fn, arg_vals, ng1, d)

# Returns t iff hot builtin symbol hd has neither been globally redefined nor lexically shadowed in lenv.
def xae_hot_unshadowed_p(hd: str, lenv: XaeLenv, genv: list[Any]) -> bool:
    return (al_bool(al_num_eq(xae_genv_hot_redef(genv), 0)) and al_bool((xae_lenv_find(hd, lenv) is None)))

# Dispatches Alien special forms via O(1) `case` with explicit unboxed depth `d`, preserving Wave 1+2 typing and direct unshadowed hot-builtin fast paths.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_eval_special_d(hd, args, lenv, genv, d: int):
    __xar_case_k = hd
    if al_equal(__xar_case_k, sym("if")):
        if ((not pairp(args)) or
            (not pairp(tail(args))) or
            (pairp(tail(tail(args))) and (not (tail(tail(tail(args))) is None)))):
            return xae_raise("Malformed if")
        else:
            cv, ng1 = xae_eval_nt_d(head(args), lenv, genv, d)
            if al_truthy(cv):
                return xae_eval_raw_d(head(tail(args)), lenv, ng1, d)
            else:
                rest2 = tail(tail(args))
                if pairp(rest2):
                    return xae_eval_raw_d(head(rest2), lenv, ng1, d)
                else:
                    return (None, ng1)
    elif al_equal(__xar_case_k, sym("=")):
        if (pairp(args) and
            pairp(tail(args)) and
            (tail(tail(args)) is None) and
            al_truthy(xae_hot_unshadowed_p(sym("="), lenv, genv))):
            a, ng1 = xae_eval_nt_d(head(args), lenv, genv, d)
            b, ng2 = xae_eval_nt_d(head(tail(args)), lenv, ng1, d)
            if (numberp(a) and numberp(b)):
                return (al_bool(al_num_eq(a, b)), ng2)
            else:
                return (xae_b_num_eq([a, b], ng2), ng2)
        else:
            return xae_eval_call_slow(hd, args, lenv, genv, d)
    elif al_equal(__xar_case_k, sym("-")):
        if (pairp(args) and
            pairp(tail(args)) and
            (tail(tail(args)) is None) and
            al_truthy(xae_hot_unshadowed_p(sym("-"), lenv, genv))):
            a, ng1 = xae_eval_nt_d(head(args), lenv, genv, d)
            b, ng2 = xae_eval_nt_d(head(tail(args)), lenv, ng1, d)
            if (numberp(a) and numberp(b)):
                return ((a - b), ng2)
            else:
                return (xae_b_sub([a, b], ng2), ng2)
        else:
            return xae_eval_call_slow(hd, args, lenv, genv, d)
    elif al_equal(__xar_case_k, sym("+")):
        if (pairp(args) and
            pairp(tail(args)) and
            (tail(tail(args)) is None) and
            al_truthy(xae_hot_unshadowed_p(sym("+"), lenv, genv))):
            a, ng1 = xae_eval_nt_d(head(args), lenv, genv, d)
            b, ng2 = xae_eval_nt_d(head(tail(args)), lenv, ng1, d)
            if (numberp(a) and numberp(b)):
                return ((a + b), ng2)
            else:
                return (xae_b_add([a, b], ng2), ng2)
        else:
            return xae_eval_call_slow(hd, args, lenv, genv, d)
    elif al_equal(__xar_case_k, sym("*")):
        if (pairp(args) and
            pairp(tail(args)) and
            (tail(tail(args)) is None) and
            al_truthy(xae_hot_unshadowed_p(sym("*"), lenv, genv))):
            a, ng1 = xae_eval_nt_d(head(args), lenv, genv, d)
            b, ng2 = xae_eval_nt_d(head(tail(args)), lenv, ng1, d)
            if (numberp(a) and numberp(b)):
                return ((a * b), ng2)
            else:
                return (xae_b_mul([a, b], ng2), ng2)
        else:
            return xae_eval_call_slow(hd, args, lenv, genv, d)
    elif al_equal(__xar_case_k, sym("<")):
        if (pairp(args) and
            pairp(tail(args)) and
            (tail(tail(args)) is None) and
            al_truthy(xae_hot_unshadowed_p(sym("<"), lenv, genv))):
            a, ng1 = xae_eval_nt_d(head(args), lenv, genv, d)
            b, ng2 = xae_eval_nt_d(head(tail(args)), lenv, ng1, d)
            if (numberp(a) and numberp(b)):
                return (al_bool((a < b)), ng2)
            else:
                return (xae_b_lt([a, b], ng2), ng2)
        else:
            return xae_eval_call_slow(hd, args, lenv, genv, d)
    elif al_equal(__xar_case_k, sym(">")):
        if (pairp(args) and
            pairp(tail(args)) and
            (tail(tail(args)) is None) and
            al_truthy(xae_hot_unshadowed_p(sym(">"), lenv, genv))):
            a, ng1 = xae_eval_nt_d(head(args), lenv, genv, d)
            b, ng2 = xae_eval_nt_d(head(tail(args)), lenv, ng1, d)
            if (numberp(a) and numberp(b)):
                return (al_bool((a > b)), ng2)
            else:
                return (xae_b_gt([a, b], ng2), ng2)
        else:
            return xae_eval_call_slow(hd, args, lenv, genv, d)
    elif al_equal(__xar_case_k, sym("<=")):
        if (pairp(args) and
            pairp(tail(args)) and
            (tail(tail(args)) is None) and
            al_truthy(xae_hot_unshadowed_p(sym("<="), lenv, genv))):
            a, ng1 = xae_eval_nt_d(head(args), lenv, genv, d)
            b, ng2 = xae_eval_nt_d(head(tail(args)), lenv, ng1, d)
            if (numberp(a) and numberp(b)):
                return (al_bool((a <= b)), ng2)
            else:
                return (xae_b_le([a, b], ng2), ng2)
        else:
            return xae_eval_call_slow(hd, args, lenv, genv, d)
    elif al_equal(__xar_case_k, sym(">=")):
        if (pairp(args) and
            pairp(tail(args)) and
            (tail(tail(args)) is None) and
            al_truthy(xae_hot_unshadowed_p(sym(">="), lenv, genv))):
            a, ng1 = xae_eval_nt_d(head(args), lenv, genv, d)
            b, ng2 = xae_eval_nt_d(head(tail(args)), lenv, ng1, d)
            if (numberp(a) and numberp(b)):
                return (al_bool((a >= b)), ng2)
            else:
                return (xae_b_ge([a, b], ng2), ng2)
        else:
            return xae_eval_call_slow(hd, args, lenv, genv, d)
    elif al_equal(__xar_case_k, sym("cons")):
        if (pairp(args) and
            pairp(tail(args)) and
            (tail(tail(args)) is None) and
            al_truthy(xae_hot_unshadowed_p(sym("cons"), lenv, genv))):
            a, ng1 = xae_eval_nt_d(head(args), lenv, genv, d)
            b, ng2 = xae_eval_nt_d(head(tail(args)), lenv, ng1, d)
            return (cons(a, b), ng2)
        else:
            return xae_eval_call_slow(hd, args, lenv, genv, d)
    elif al_equal(__xar_case_k, sym("car")):
        if (pairp(args) and
            (tail(args) is None) and
            al_truthy(xae_hot_unshadowed_p(sym("car"), lenv, genv))):
            a, ng1 = xae_eval_nt_d(head(args), lenv, genv, d)
            return (xae_safe_car(a, "car"), ng1)
        else:
            return xae_eval_call_slow(hd, args, lenv, genv, d)
    elif al_equal(__xar_case_k, sym("cdr")):
        if (pairp(args) and
            (tail(args) is None) and
            al_truthy(xae_hot_unshadowed_p(sym("cdr"), lenv, genv))):
            a, ng1 = xae_eval_nt_d(head(args), lenv, genv, d)
            return (xae_safe_cdr(a, "cdr"), ng1)
        else:
            return xae_eval_call_slow(hd, args, lenv, genv, d)
    elif al_equal(__xar_case_k, sym("list")):
        if al_truthy(xae_hot_unshadowed_p(sym("list"), lenv, genv)):
            return xae_eval_args_d(args, lenv, genv, d)
        else:
            return xae_eval_call_slow(hd, args, lenv, genv, d)
    elif al_equal(__xar_case_k, sym("null")) or al_equal(__xar_case_k, sym("not")):
        if (pairp(args) and (tail(args) is None) and al_truthy(xae_hot_unshadowed_p(hd, lenv, genv))):
            a, ng1 = xae_eval_nt_d(head(args), lenv, genv, d)
            return (al_bool((a is None)), ng1)
        else:
            return xae_eval_call_slow(hd, args, lenv, genv, d)
    elif al_equal(__xar_case_k, sym("eq")):
        if (pairp(args) and
            pairp(tail(args)) and
            (tail(tail(args)) is None) and
            al_truthy(xae_hot_unshadowed_p(sym("eq"), lenv, genv))):
            a, ng1 = xae_eval_nt_d(head(args), lenv, genv, d)
            b, ng2 = xae_eval_nt_d(head(tail(args)), lenv, ng1, d)
            return (al_eq(a, b), ng2)
        else:
            return xae_eval_call_slow(hd, args, lenv, genv, d)
    elif al_equal(__xar_case_k, sym("funcall")):
        if (pairp(args) and al_truthy(xae_hot_unshadowed_p(sym("funcall"), lenv, genv))):
            fn, ng1 = xae_eval_nt_d(head(args), lenv, genv, d)
            avals, ng2 = xae_eval_args_d(tail(args), lenv, ng1, d)
            return xae_apply_tail_d(fn, avals, ng2, d)
        else:
            return xae_eval_call_slow(hd, args, lenv, genv, d)
    elif al_equal(__xar_case_k, sym("apply")):
        if (pairp(args) and
            pairp(tail(args)) and
            al_truthy(xae_hot_unshadowed_p(sym("apply"), lenv, genv))):
            if (tail(tail(args)) is None):
                fn, ng1 = xae_eval_nt_d(head(args), lenv, genv, d)
                last_l, ng2 = xae_eval_nt_d(head(tail(args)), lenv, ng1, d)
                _tot = xae_walk_apply_tail(last_l, 0, fn)
                return xae_apply_tail_d(fn, last_l, ng2, d)
            else:
                fn, ng1 = xae_eval_nt_d(head(args), lenv, genv, d)
                rest_vals, ng2 = xae_eval_args_d(tail(args), lenv, ng1, d)
                return xae_apply_tail_d(fn, xae_flatten_apply_args(fn, rest_vals, None, 0), ng2, d)
        else:
            return xae_eval_call_slow(hd, args, lenv, genv, d)
    elif al_equal(__xar_case_k, sym("f64+")):
        if (pairp(args) and
            pairp(tail(args)) and
            (tail(tail(args)) is None) and
            al_truthy(xae_hot_unshadowed_p(sym("f64+"), lenv, genv))):
            a, ng1 = xae_eval_nt_d(head(args), lenv, genv, d)
            b, ng2 = xae_eval_nt_d(head(tail(args)), lenv, ng1, d)
            if (f64p(a) and f64p(b)):
                return ((a + b), ng2)
            else:
                return (xae_b_f64_add([a, b], ng2), ng2)
        else:
            return xae_eval_call_slow(hd, args, lenv, genv, d)
    elif al_equal(__xar_case_k, sym("f64-")):
        if (pairp(args) and
            pairp(tail(args)) and
            (tail(tail(args)) is None) and
            al_truthy(xae_hot_unshadowed_p(sym("f64-"), lenv, genv))):
            a, ng1 = xae_eval_nt_d(head(args), lenv, genv, d)
            b, ng2 = xae_eval_nt_d(head(tail(args)), lenv, ng1, d)
            if (f64p(a) and f64p(b)):
                return ((a - b), ng2)
            else:
                return (xae_b_f64_sub([a, b], ng2), ng2)
        else:
            return xae_eval_call_slow(hd, args, lenv, genv, d)
    elif al_equal(__xar_case_k, sym("fx+")):
        if (pairp(args) and
            pairp(tail(args)) and
            (tail(tail(args)) is None) and
            al_truthy(xae_hot_unshadowed_p(sym("fx+"), lenv, genv))):
            a, ng1 = xae_eval_nt_d(head(args), lenv, genv, d)
            b, ng2 = xae_eval_nt_d(head(tail(args)), lenv, ng1, d)
            if (numberp(a) and al_truthy(xae_fix61p(a)) and numberp(b) and al_truthy(xae_fix61p(b))):
                return (al_wrap((a + b)), ng2)
            else:
                return (xae_b_fx_add([a, b], ng2), ng2)
        else:
            return xae_eval_call_slow(hd, args, lenv, genv, d)
    elif al_equal(__xar_case_k, sym("fx-")):
        if (pairp(args) and
            pairp(tail(args)) and
            (tail(tail(args)) is None) and
            al_truthy(xae_hot_unshadowed_p(sym("fx-"), lenv, genv))):
            a, ng1 = xae_eval_nt_d(head(args), lenv, genv, d)
            b, ng2 = xae_eval_nt_d(head(tail(args)), lenv, ng1, d)
            if (numberp(a) and al_truthy(xae_fix61p(a)) and numberp(b) and al_truthy(xae_fix61p(b))):
                return (al_wrap((a - b)), ng2)
            else:
                return (xae_b_fx_sub([a, b], ng2), ng2)
        else:
            return xae_eval_call_slow(hd, args, lenv, genv, d)
    elif al_equal(__xar_case_k, sym("fx=")):
        if (pairp(args) and
            pairp(tail(args)) and
            (tail(tail(args)) is None) and
            al_truthy(xae_hot_unshadowed_p(sym("fx="), lenv, genv))):
            a, ng1 = xae_eval_nt_d(head(args), lenv, genv, d)
            b, ng2 = xae_eval_nt_d(head(tail(args)), lenv, ng1, d)
            if (numberp(a) and al_truthy(xae_fix61p(a)) and numberp(b) and al_truthy(xae_fix61p(b))):
                return (al_bool(al_num_eq(a, b)), ng2)
            else:
                return (xae_b_fx_eq([a, b], ng2), ng2)
        else:
            return xae_eval_call_slow(hd, args, lenv, genv, d)
    elif al_equal(__xar_case_k, sym("fx<")):
        if (pairp(args) and
            pairp(tail(args)) and
            (tail(tail(args)) is None) and
            al_truthy(xae_hot_unshadowed_p(sym("fx<"), lenv, genv))):
            a, ng1 = xae_eval_nt_d(head(args), lenv, genv, d)
            b, ng2 = xae_eval_nt_d(head(tail(args)), lenv, ng1, d)
            if (numberp(a) and al_truthy(xae_fix61p(a)) and numberp(b) and al_truthy(xae_fix61p(b))):
                return (al_bool((a < b)), ng2)
            else:
                return (xae_b_fx_lt([a, b], ng2), ng2)
        else:
            return xae_eval_call_slow(hd, args, lenv, genv, d)
    elif al_equal(__xar_case_k, sym("fx>")):
        if (pairp(args) and
            pairp(tail(args)) and
            (tail(tail(args)) is None) and
            al_truthy(xae_hot_unshadowed_p(sym("fx>"), lenv, genv))):
            a, ng1 = xae_eval_nt_d(head(args), lenv, genv, d)
            b, ng2 = xae_eval_nt_d(head(tail(args)), lenv, ng1, d)
            if (numberp(a) and al_truthy(xae_fix61p(a)) and numberp(b) and al_truthy(xae_fix61p(b))):
                return (al_bool((a > b)), ng2)
            else:
                return (xae_b_fx_gt([a, b], ng2), ng2)
        else:
            return xae_eval_call_slow(hd, args, lenv, genv, d)
    elif al_equal(__xar_case_k, sym("fx<=")):
        if (pairp(args) and
            pairp(tail(args)) and
            (tail(tail(args)) is None) and
            al_truthy(xae_hot_unshadowed_p(sym("fx<="), lenv, genv))):
            a, ng1 = xae_eval_nt_d(head(args), lenv, genv, d)
            b, ng2 = xae_eval_nt_d(head(tail(args)), lenv, ng1, d)
            if (numberp(a) and al_truthy(xae_fix61p(a)) and numberp(b) and al_truthy(xae_fix61p(b))):
                return (al_bool((a <= b)), ng2)
            else:
                return (xae_b_fx_le([a, b], ng2), ng2)
        else:
            return xae_eval_call_slow(hd, args, lenv, genv, d)
    elif al_equal(__xar_case_k, sym("fx>=")):
        if (pairp(args) and
            pairp(tail(args)) and
            (tail(tail(args)) is None) and
            al_truthy(xae_hot_unshadowed_p(sym("fx>="), lenv, genv))):
            a, ng1 = xae_eval_nt_d(head(args), lenv, genv, d)
            b, ng2 = xae_eval_nt_d(head(tail(args)), lenv, ng1, d)
            if (numberp(a) and al_truthy(xae_fix61p(a)) and numberp(b) and al_truthy(xae_fix61p(b))):
                return (al_bool((a >= b)), ng2)
            else:
                return (xae_b_fx_ge([a, b], ng2), ng2)
        else:
            return xae_eval_call_slow(hd, args, lenv, genv, d)
    elif al_equal(__xar_case_k, sym("quote")):
        if (pairp(args) and (tail(args) is None)):
            return (head(args), genv)
        else:
            return xae_raise("quote expects 1 arg")
    elif al_equal(__xar_case_k, sym("let")):
        if ((not pairp(args)) or (not pairp(tail(args)))):
            return xae_raise("Malformed let")
        else:
            bnds = head(args)
            if (pairp(bnds) and
                (tail(bnds) is None) and
                pairp(head(bnds)) and
                symbolp(head(head(bnds))) and
                pairp(tail(head(bnds))) and
                (tail(tail(head(bnds))) is None)):
                b = head(bnds)
                v, ng1 = xae_eval_nt_d(head(tail(b)), lenv, genv, d)
                return xae_eval_seq_d(tail(args), cons(cons(head(b), v), lenv), ng1, d)
            else:
                body_env, ng1 = xae_eval_let_bnds_d(bnds, lenv, genv, d, lenv, None, "let")
                return xae_eval_seq_d(tail(args), body_env, ng1, d)
    elif al_equal(__xar_case_k, sym("par-let")):
        if ((not pairp(args)) or (not pairp(tail(args)))):
            return xae_raise("Malformed par-let")
        else:
            body_env, ng1 = xae_eval_par_let_bnds_d(head(args), lenv, genv, d)
            return xae_eval_seq_d(tail(args), body_env, ng1, d)
    elif al_equal(__xar_case_k, sym("values")):
        vals, ng1 = xae_eval_args_d(args, lenv, genv, d)
        if (vals is None):
            return (None, ng1)
        elif (tail(vals) is None):
            return (head(vals), ng1)
        else:
            return (cons(xae_mv_sentinel, vals), ng1)
    elif al_equal(__xar_case_k, sym("mv-let")) or al_equal(__xar_case_k, sym("bind")):
        if ((not pairp(args)) or (not pairp(tail(args))) or (not pairp(tail(tail(args))))):
            return xae_raise("mv-let requires vars, producer, and body")
        else:
            vars = (xae_reject_typed_binders(head(args)), xae_strip_param_types(head(args), "mv-let", xae_genv_structs(genv), {}))[-1]
            prod_e = head(tail(args))
            body = tail(tail(args))
            prod, ng1 = xae_eval_nt_raw_d(prod_e, lenv, genv, d)
            mvals = (tail(prod) if al_truthy(xae_mvp(prod)) else [prod])
            nlenv = xae_bind_mv_vars(vars, mvals, lenv)
            return xae_eval_seq_d(body, nlenv, ng1, d)
    elif al_equal(__xar_case_k, sym("progn")):
        return xae_eval_seq_d(args, lenv, genv, d)
    elif al_equal(__xar_case_k, sym("with-arena")):
        return xae_eval_with_arena_d(args, lenv, genv, d)
    elif al_equal(__xar_case_k, sym("and")):
        return xae_eval_and_d(args, lenv, genv, d)
    elif al_equal(__xar_case_k, sym("or")):
        return xae_eval_or_d(args, lenv, genv, d)
    elif al_equal(__xar_case_k, sym("cond")):
        return xae_eval_cond_clauses_d(args, lenv, genv, d)
    elif al_equal(__xar_case_k, sym("case")):
        if (not pairp(args)):
            return xae_raise("case requires a key expression")
        else:
            kv, ng1 = xae_eval_nt_d(head(args), lenv, genv, d)
            return xae_eval_case_clauses_d(kv, tail(args), lenv, ng1, d)
    elif al_equal(__xar_case_k, sym("lambda")):
        if ((not pairp(args)) or (not pairp(tail(args)))):
            return xae_raise("lambda requires params and body")
        else:
            _tb = xae_reject_typed_binders(head(args))
            pinfo = xae_parse_params_with_reqs(head(args), "lambda", xae_genv_structs(genv), {})
            params = head(pinfo)
            preqs = tail(pinfo)
            body = tail(args)
            return (xae_make_clo_cd(params, body, lenv, genv, "<lambda>", preqs, None, None), genv)
    elif al_equal(__xar_case_k, sym("let*")):
        if ((not pairp(args)) or (not pairp(tail(args)))):
            return xae_raise("let* requires bindings and body")
        else:
            nlenv, ng1 = xae_eval_letstar_bnds_d(head(args), lenv, genv, d)
            return xae_eval_seq_d(tail(args), nlenv, ng1, d)
    elif al_equal(__xar_case_k, sym("future")):
        if (pairp(args) and (tail(args) is None)):
            fc = xae_genv_fcache(genv)
            fid = head(fc)
            ng = xae_genv_with_fcache(genv, cons(al_wrap((fid + 1)), tail(fc)))
            return (xae_make_future_id(fid, xae_make_clo(None, [head(args)], lenv, genv, "<future>")), ng)
        else:
            return xae_raise("future expects 1 arg")
    elif al_equal(__xar_case_k, sym("quasiquote")):
        if (pairp(args) and (tail(args) is None)):
            g_sync = xae_sync_depth(genv, d)
            v, ng1 = xae_eval_qq(head(args), 0, lenv, g_sync)
            return (v, xae_unsync_depth(genv, g_sync, ng1))
        else:
            return xae_raise("quasiquote expects 1 arg")
    elif al_equal(__xar_case_k, sym("unquote")):
        return xae_raise("unquote (,) outside quasiquote")
    elif al_equal(__xar_case_k, sym("unquote-splicing")):
        return xae_raise("unquote-splicing (,@) outside quasiquote")
    elif al_equal(__xar_case_k, sym("->>")):
        if ((not pairp(args)) or (not al_truthy(xae_proper_list_p(args)))):
            return xae_raise("Syntax error: ->> requires at least 1 argument")
        elif (tail(args) is None):
            return xae_eval_raw_d(head(args), lenv, genv, d)
        else:
            _chk = xae_thread_validate_steps(tail(args))
            v0, ng1 = xae_eval_nt_d(head(args), lenv, genv, d)
            return xae_eval_thread_steps_d(tail(args), v0, lenv, ng1, d)
    elif al_equal(__xar_case_k, sym("defvar")) or al_equal(__xar_case_k, sym("setq")) or al_equal(__xar_case_k, sym("while")):
        return xae_raise(("Pure error: Alien is strictly pure; " + str(hd) + " is not supported"))
    elif al_equal(__xar_case_k, sym("catch-return")):
        g_sync = xae_sync_depth(genv, d)
        v, ng1 = xae_eval_catch(args, lenv, g_sync)
        return (v, xae_unsync_depth(genv, g_sync, ng1))
    elif al_equal(__xar_case_k, sym("return-val")):
        g_sync = xae_sync_depth(genv, d)
        v, ng1 = (xae_eval_raw(head(args), lenv, g_sync) if pairp(args) else (None, g_sync))
        if al_truthy(xae_genv_barrier(ng1)):
            return xae_raise("return-val outside catch-return")
        else:
            raise ReturnVal([xae_ret_sentinel, v, ng1])
    elif al_equal(__xar_case_k, sym("defun")) or al_equal(__xar_case_k, sym("defun-local")) or al_equal(__xar_case_k, sym("def")) or al_equal(__xar_case_k, sym("def-")):
        if ((not pairp(args)) or (not pairp(tail(args))) or (not pairp(tail(tail(args))))):
            return xae_raise("defun requires name, params, and body")
        else:
            hinfo = xae_parse_fn_hdr(head(args))
            fname = al_at(hinfo, 0)
            _reserved = xae_chk_reserved_name(fname)
            smap = xae_genv_structs(genv)
            tpset = (
                al_map_get_or(smap, sym("__all_tparams"), {})
                if (al_at(hinfo, 1) is None)
                else al_at(hinfo, 2)
            )
            pinfo = xae_parse_params_with_reqs(head(tail(args)), "defun", smap, tpset)
            params = head(pinfo)
            preqs = tail(pinfo)
            after = tail(tail(args))
            has_ret = (pairp(after) and (symbolp(head(after)) and al_equal(string_downcase(str(head(after))), "->")))
            rawret = (
                (
                    head(tail(after))
                    if (pairp(tail(after)) and pairp(tail(tail(after))))
                    else xae_raise("defun -> requires return type and body")
                )
                if al_truthy(has_ret)
                else None
            )
            rpair = (xae_split_ret_refinement(rawret, smap, tpset) if al_truthy(has_ret) else cons(None, None))
            _retchk = (xae_validate_and_expand_type(head(rpair), smap, tpset) if al_truthy(has_ret) else True)
            rpred = tail(rpair)
            after1 = (tail(tail(after)) if al_truthy(has_ret) else after)
            rem = xae_split_defun_cap(after1)
            cinfo = xae_split_contracts_loop(rem, None, None, None)
            reqs = append(preqs, al_at(cinfo, 0))
            ens0 = al_at(cinfo, 1)
            ens = (ens0 if (rpred is None) else cons(rpred, ens0))
            decs = al_at(cinfo, 2)
            body = al_at(cinfo, 3)
            _bchk = xae_validate_exprs_types(body, smap, tpset)
            _qchk = xae_validate_exprs_types(reqs, smap, tpset)
            _echk = xae_validate_exprs_types(ens, smap, tpset)
            _dchk = xae_validate_exprs_types(decs, smap, tpset)
            clo = xae_make_clo_t(params, body, lenv, genv, str(fname), reqs, ens, decs, xae_opt_pts(xae_params_ptypes(head(tail(args)), tpset, smap)), (xae_ret_marker(head(rpair), tpset, smap) if al_truthy(has_ret) else None))
            ng = xae_env_define_global(fname, clo, genv)
            return (fname, ng)
    elif al_equal(__xar_case_k, sym("export")):
        xae_check_sym_list(args, "export")
        return (None, genv)
    elif al_equal(__xar_case_k, sym("defstruct")) or al_equal(__xar_case_k, sym("struct")):
        return xae_eval_defstruct(args, genv)
    elif al_equal(__xar_case_k, sym("data")):
        return xae_eval_data(args, genv)
    elif al_equal(__xar_case_k, sym("match")):
        if (not pairp(args)):
            return xae_raise("match requires a scrutinee expression")
        else:
            scrut, ng1 = xae_eval_nt_d(head(args), lenv, genv, d)
            cls = tail(args)
            is_adt = xae_is_adt_match_p(cls, xae_genv_structs(ng1))
            xae_validate_match_clauses(cls, ng1, is_adt)
            return xae_eval_match_clauses_d(scrut, cls, lenv, ng1, is_adt, d)
    elif al_equal(__xar_case_k, sym("recv-match")):
        return xae_eval_recv_match_d(args, lenv, genv, d)
    elif al_equal(__xar_case_k, sym("module")):
        return xae_raise("Module error: module must be at top level")
    elif al_equal(__xar_case_k, sym("import")):
        return xae_raise("Module error: import must be at top level")
    elif al_equal(__xar_case_k, sym("__xa_vec_lit")):
        return (vec(*args), genv)
    elif al_equal(__xar_case_k, sym("__xae_b_vec")) or al_equal(__xar_case_k, sym("__xae_b_vecp")) or al_equal(__xar_case_k, sym("__xae_b_vec-len")) or al_equal(__xar_case_k, sym("__xae_b_vec-ref")) or al_equal(__xar_case_k, sym("__xae_b_vec-set")) or al_equal(__xar_case_k, sym("__xae_b_eq")) or al_equal(__xar_case_k, sym("__xae_b_fx=")) or al_equal(__xar_case_k, sym("__xae_b_fx>=")) or al_equal(__xar_case_k, sym("__xae_b_fx<")) or al_equal(__xar_case_k, sym("__xae_b_fx-")) or al_equal(__xar_case_k, sym("__xae_b_fx+")) or al_equal(__xar_case_k, sym("__xae_b_numberp")):
        arg_vals, ng1 = xae_eval_args_d(args, lenv, genv, d)
        s = str(hd)
        return xae_dispatch_builtin_d(string_to_symbol(al_sub(s, 8, al_len(s))), arg_vals, ng1, d)
    elif al_equal(__xar_case_k, sym("fxshl")) or al_equal(__xar_case_k, sym("fxshr")):
        if (pairp(args) and
            pairp(tail(args)) and
            (tail(tail(args)) is None) and
            numberp(head(tail(args))) and
            (not al_truthy(xae_fix61p(head(tail(args)))))):
            return xae_eval_raw_d([hd, head(args), (head(tail(args)) % 64)], lenv, genv, d)
        else:
            return xae_eval_call_slow(hd, args, lenv, genv, d)
    else:
        return xae_eval_call_slow(hd, args, lenv, genv, d)

# Short-circuiting logical conjunction threading unboxed depth `d` and preserving tail position on the final form.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_eval_and_d(args, lenv, genv, d: int):
    if (args is None):
        return (True, genv)
    elif (tail(args) is None):
        return xae_eval_raw_d(head(args), lenv, genv, d)
    else:
        v, ng = xae_eval_nt_d(head(args), lenv, genv, d)
        if (v is None):
            return (None, ng)
        else:
            return xae_eval_and_d(tail(args), lenv, ng, d)

# Short-circuiting logical disjunction threading unboxed depth `d` and preserving tail position on the final form.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_eval_or_d(args, lenv, genv, d: int):
    if (args is None):
        return (None, genv)
    elif (tail(args) is None):
        return xae_eval_raw_d(head(args), lenv, genv, d)
    else:
        v, ng = xae_eval_nt_d(head(args), lenv, genv, d)
        if al_truthy(v):
            return (v, ng)
        else:
            return xae_eval_or_d(tail(args), lenv, ng, d)

# Evaluates cond clauses sequentially with explicit unboxed depth `d` and tail-position body evaluation.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_eval_cond_clauses_d(cls, lenv, genv, d: int):
    if (cls is None):
        return (None, genv)
    elif pairp(cls):
        cl = head(cls)
        if (not pairp(cl)):
            return xae_raise("Empty cond clause")
        else:
            tst = head(cl)
            body = tail(cl)
            if al_truthy(xae_cond_default_p(tst, lenv, genv)):
                if (body is None):
                    return (True, genv)
                else:
                    return xae_eval_seq_d(body, lenv, genv, d)
            else:
                cv, ng = xae_eval_nt_d(tst, lenv, genv, d)
                if al_truthy(cv):
                    if (body is None):
                        return (cv, ng)
                    else:
                        return xae_eval_seq_d(body, lenv, ng, d)
                else:
                    return xae_eval_cond_clauses_d(tail(cls), lenv, ng, d)
    else:
        return xae_raise("Malformed cond clauses")

# Dispatches case clauses in order with explicit unboxed depth `d` and tail-position body evaluation.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_eval_case_clauses_d(key, cls, lenv, genv, d: int):
    if (cls is None):
        return (None, genv)
    elif pairp(cls):
        cl = head(cls)
        if (not pairp(cl)):
            return xae_raise("Empty or malformed case clause")
        else:
            chd = head(cl)
            cbody = tail(cl)
            hit = (True if (al_eq(chd, sym("else")) or al_eq(chd, True)) else (xae_raise("Float literal not allowed as a case key (case keys are symbols, integers and strings; compare floats with f64= in an if)") if al_truthy(xae_case_float_key_p(chd)) else (xae_case_match_list(key, xae_case_check_datums(chd)) if pairp(chd) else (None if (chd is None) else al_equal(key, chd)))))
            if al_truthy(hit):
                if (cbody is None):
                    return (None, genv)
                else:
                    return xae_eval_seq_d(cbody, lenv, genv, d)
            else:
                return xae_eval_case_clauses_d(key, tail(cls), lenv, genv, d)
    else:
        return xae_raise("Malformed case clauses")

# Dispatches all Alien special forms and falls back to symbol lookup plus tail-call application.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_eval_special(hd, args, lenv, genv):
    return xae_eval_special_d(hd, args, lenv, genv, xae_genv_depth(genv))

# Evaluates quasiquoted vector elements at nesting depth, handling ,@ splicing at depth 0.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_eval_qq_vec_loop(v, i, n, depth, lenv, genv, acc):
    if (i >= n):
        return (vec(*reverse(acc)), genv)
    else:
        el = al_at(v, i)
        if (al_num_eq(depth, 0) and pairp(el) and al_eq(head(el), sym("unquote-splicing"))):
            if (not (pairp(tail(el)) and (tail(tail(el)) is None))):
                return xae_raise("Malformed unquote-splicing: expects 1 argument")
            else:
                sp, ng1 = xae_eval_nt(head(tail(el)), lenv, genv)
                xae_check_proper_list(sp, "unquote-splicing")
                return xae_eval_qq_vec_loop(v, al_wrap((i + 1)), n, depth, lenv, ng1, append(reverse(sp), acc))
        else:
            ev, ng1 = xae_eval_qq(el, depth, lenv, genv)
            return xae_eval_qq_vec_loop(v, al_wrap((i + 1)), n, depth, lenv, ng1, cons(ev, acc))

# Evaluates quasiquote templates tracking nesting depth for nested `, ,, and ,@ forms and vector literals.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_eval_qq(form, depth, lenv, genv):
    if vecp(form):
        return xae_eval_qq_vec_loop(form, 0, al_len(form), depth, lenv, genv, None)
    elif (not pairp(form)):
        return (form, genv)
    else:
        hd = head(form)
        tl = tail(form)
        if (al_num_eq(depth, 0) and al_eq(hd, sym("__xa_vec_lit"))):
            els, ng = xae_eval_qq(tl, 0, lenv, genv)
            xae_check_proper_list(els, "quasiquote vector")
            return (vec(*els), ng)
        elif al_eq(hd, sym("unquote")):
            if (not (pairp(tl) and (tail(tl) is None))):
                return xae_raise("Malformed unquote: expects 1 argument")
            elif al_num_eq(depth, 0):
                return xae_eval_nt(head(tl), lenv, genv)
            else:
                v, ng = xae_eval_qq(head(tl), al_wrap((depth - 1)), lenv, genv)
                return ([sym("unquote"), v], ng)
        elif al_eq(hd, sym("unquote-splicing")):
            if (not (pairp(tl) and (tail(tl) is None))):
                return xae_raise("Malformed unquote-splicing: expects 1 argument")
            elif al_num_eq(depth, 0):
                return xae_raise("unquote-splicing (,@) only valid inside list quasiquote")
            else:
                v, ng = xae_eval_qq(head(tl), al_wrap((depth - 1)), lenv, genv)
                return ([sym("unquote-splicing"), v], ng)
        elif al_eq(hd, sym("quasiquote")):
            if (not (pairp(tl) and (tail(tl) is None))):
                return xae_raise("Malformed quasiquote: expects 1 argument")
            else:
                v, ng = xae_eval_qq(head(tl), al_wrap((depth + 1)), lenv, genv)
                return ([sym("quasiquote"), v], ng)
        elif (al_num_eq(depth, 0) and pairp(hd) and al_eq(head(hd), sym("unquote-splicing"))):
            if (not (pairp(tail(hd)) and (tail(tail(hd)) is None))):
                return xae_raise("Malformed unquote-splicing: expects 1 argument")
            else:
                sp, ng1 = xae_eval_nt(head(tail(hd)), lenv, genv)
                xae_check_proper_list(sp, "unquote-splicing")
                rest, ng2 = xae_eval_qq(tl, 0, lenv, ng1)
                return (append(sp, rest), ng2)
        else:
            a, ng1 = xae_eval_qq(hd, depth, lenv, genv)
            d, ng2 = xae_eval_qq(tl, depth, lenv, ng1)
            return (cons(a, d), ng2)

# Returns true iff a value is nil or a nil-terminated pair chain.
def xae_proper_list_p(xs):
    if (xs is None):
        return True
    elif pairp(xs):
        return xae_proper_list_p(tail(xs))
    else:
        return None

# Rejects special forms and reserved keywords as ->> thread-last step heads for compiler parity.
def xae_thread_bad_head_p(hn):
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

# Validates that a single ->> pipeline step is a callable symbol or proper list with an allowed head.
def xae_thread_validate_step(step):
    if symbolp(step):
        if ((step is None) or al_truthy(xae_thread_bad_head_p(string_downcase(str(step))))):
            return xae_raise(("Invalid ->> step: " + xae_format_sexp(step)))
        else:
            return True
    elif (pairp(step) and al_truthy(xae_proper_list_p(step))):
        shd = head(step)
        if (pairp(shd) or
            (symbolp(shd) and (not al_truthy(xae_thread_bad_head_p(string_downcase(str(shd))))))):
            return True
        else:
            return xae_raise(("Invalid ->> step: " + xae_format_sexp(step)))
    else:
        return xae_raise(("Invalid ->> step: " + xae_format_sexp(step)))

# Validates every step in a ->> pipeline before evaluating its seed expression.
def xae_thread_validate_steps(steps):
    if (steps is None):
        return True
    else:
        xae_thread_validate_step(head(steps))
        return xae_thread_validate_steps(tail(steps))

# Rewrites one ->> step by appending the quoted prior result as its final argument.
def xae_thread_build_step(step, val):
    _chk = xae_thread_validate_step(step)
    qval = [sym("quote"), val]
    if symbolp(step):
        return [step, qval]
    else:
        return append(step, [qval])

# Evaluates a ->> pipeline step-by-step with explicit unboxed depth `d`, preserving tail position on the final step.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_eval_thread_steps_d(steps, val, lenv, genv, d: int):
    if (tail(steps) is None):
        return xae_eval_raw_d(xae_thread_build_step(head(steps), val), lenv, genv, d)
    else:
        nv, ng1 = xae_eval_nt_d(xae_thread_build_step(head(steps), val), lenv, genv, d)
        return xae_eval_thread_steps_d(tail(steps), nv, lenv, ng1, d)

# Evaluates a ->> pipeline step-by-step while preserving tail position for the final step.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_eval_thread_steps(steps, val, lenv, genv):
    return xae_eval_thread_steps_d(steps, val, lenv, genv, xae_genv_depth(genv))

# Core tail-position expression evaluator threading unboxed depth `d` without per-subexpression genv copies.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_eval_raw_d(expr, lenv, genv, d: int):
    if symbolp(expr):
        return (xae_env_lookup(expr, lenv, genv), genv)
    elif (not pairp(expr)):
        return (expr, genv)
    else:
        hd = head(expr)
        args = tail(expr)
        if symbolp(hd):
            return xae_eval_special_d(hd, args, lenv, genv, d)
        else:
            fn, ng1 = xae_eval_nt_d(hd, lenv, genv, d)
            arg_vals, ng2 = xae_eval_args_d(args, lenv, ng1, d)
            return xae_apply_tail_d(fn, arg_vals, ng2, d)

# Core tail-position expression evaluator returning raw values (including multi-value envelopes) and updated genv.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_eval_raw(expr, lenv, genv):
    return xae_eval_raw_d(expr, lenv, genv, xae_genv_depth(genv))

# Evaluates a top-level progn body sequentially, dispatching nested top-level type declarations via xae-eval.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_eval_top_progn(forms, genv, last):
    if (forms is None):
        return (last, genv)
    else:
        v, ng = xae_eval(head(forms), genv)
        return xae_eval_top_progn(tail(forms), ng, v)

# Top-level single-value expression evaluator in an empty lexical environment, dispatching top-level type aliases.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_eval(expr, genv):
    if (pairp(expr) and symbolp(head(expr)) and al_eq(head(expr), sym("type"))):
        return xae_eval_type(tail(expr), genv)
    elif (pairp(expr) and
        symbolp(head(expr)) and
        al_eq(head(expr), sym("progn")) and
        al_truthy(xae_proper_list_p(expr))):
        return xae_eval_top_progn(tail(expr), genv, None)
    else:
        return xae_eval_nt(expr, None, genv)

# Wraps a generated builtin argument expression in the matching xae-expect-* runtime type guard.
def xae_bmac_wrap_arg(expr, kind, bname):
    __xar_case_k = kind
    if al_equal(__xar_case_k, sym("any")):
        return expr
    elif al_equal(__xar_case_k, sym("str")):
        return [sym("xae-expect-str"), expr, bname]
    elif al_equal(__xar_case_k, sym("int")):
        return [sym("xae-expect-int"), expr, bname]
    elif al_equal(__xar_case_k, sym("idx")):
        return [sym("xae-expect-idx"), expr, bname]
    elif al_equal(__xar_case_k, sym("vec")):
        return [sym("xae-expect-vec"), expr, bname]
    elif al_equal(__xar_case_k, sym("map")):
        return [sym("xae-expect-map"), expr, bname]
    elif al_equal(__xar_case_k, sym("pid")):
        return [sym("xae-expect-pid"), expr, bname]
    elif al_equal(__xar_case_k, sym("slice")):
        return [sym("xae-expect-slice"), expr, bname]
    elif al_equal(__xar_case_k, sym("f64")):
        return [sym("xae-expect-f64"), expr, bname]
    elif al_equal(__xar_case_k, sym("f64num")):
        return [sym("xae-expect-f64num"), expr, bname]
    elif al_equal(__xar_case_k, sym("f64num-f64")):
        return [sym("f64"), [sym("xae-expect-f64num"), expr, bname]]
    elif al_equal(__xar_case_k, sym("f64vec")):
        return [sym("xae-expect-f64vec"), expr, bname]
    elif al_equal(__xar_case_k, sym("i64vec")):
        return [sym("xae-expect-i64vec"), expr, bname]
    elif al_equal(__xar_case_k, sym("f32vec")):
        return [sym("xae-expect-f32vec"), expr, bname]
    elif al_equal(__xar_case_k, sym("i32vec")):
        return [sym("xae-expect-i32vec"), expr, bname]
    elif al_equal(__xar_case_k, sym("u8vec")):
        return [sym("xae-expect-u8vec"), expr, bname]
    elif al_equal(__xar_case_k, sym("i32")):
        return [sym("xae-expect-i32"), expr, bname]
    elif al_equal(__xar_case_k, sym("u8")):
        return [sym("xae-expect-u8"), expr, bname]
    elif al_equal(__xar_case_k, sym("pvec")):
        return [sym("xae-expect-pvec"), expr, bname]
    else:
        raise RuntimeError(("Unknown xae-def-b arg kind: " + str(kind)))

# Builds a 0-to-3-arg builtin handler def with arity checking, argument guards, and optional capability annotation.
def xae_bmac_build(fname, bname, caps, op, kinds, asym, gsym):
    body = ([[sym("xae-arity0"), asym, bname], [op]] if (kinds is None) else ([[op, xae_bmac_wrap_arg([sym("xae-arity1"), asym, bname], head(kinds), bname)]] if (tail(kinds) is None) else ([
        [sym("xae-arity2"), asym, bname],
        [
            op,
            xae_bmac_wrap_arg([sym("car"), asym], head(kinds), bname),
            xae_bmac_wrap_arg([sym("cadr"), asym], head(tail(kinds)), bname)
        ]
    ] if (tail(tail(kinds)) is None) else ([
        [sym("xae-arity3"), asym, bname],
        [
            op,
            xae_bmac_wrap_arg([sym("car"), asym], head(kinds), bname),
            xae_bmac_wrap_arg([sym("cadr"), asym], head(tail(kinds)), bname),
            xae_bmac_wrap_arg([sym("nth"), 2, asym], nth(2, kinds), bname)
        ]
    ] if (tail(tail(tail(kinds))) is None) else raise_err(("Unsupported xae-def-b arity for " + bname))))))
    if (caps is None):
        return cons(sym("def"), cons(fname, cons([asym, gsym], body)))
    else:
        return cons(sym("def"), cons(fname, cons([asym, gsym], cons(caps, body))))

# Defines a pure 0-to-3-arg builtin handler delegating to a native Alien primitive after arity/type checks.
# macro
def xae_def_b(fname, bname, op, *kinds):
    return xae_bmac_build(fname, bname, None, op, kinds, sym("a#"), sym("g#"))

# Defines a capability-annotated 0-to-3-arg builtin handler delegating to a native Alien primitive.
# macro
def xae_def_b_cap(fname, bname, caps, op, *kinds):
    return xae_bmac_build(fname, bname, caps, op, kinds, sym("a#"), sym("g#"))

# Defines a 2-arg indexed-read builtin supporting negative indexing and caller-specific out-of-bounds errors.
# macro
def xae_def_b_ref(fname, bname, ckind, ikind, len_fn, ref_fn):
    asym = sym("a#")
    gsym = sym("g#")
    c_expr = xae_bmac_wrap_arg([sym("car"), asym], ckind, bname)
    i_expr = xae_bmac_wrap_arg([sym("cadr"), asym], ikind, bname)
    is_pvec = al_equal(bname, "pvec-ref")
    oob_expr = (
        [sym("xae-raise-nonl"), "pvec-ref: index out of bounds"]
        if al_truthy(is_pvec)
        else [sym("xae-raise"), "Index out of bounds"]
    )
    return [sym("def"), fname, [asym, gsym], [sym("xae-arity2"), asym, bname], [sym("let*"), [[sym("v#"), c_expr], [sym("idx#"), i_expr], [sym("n#"), [len_fn, sym("v#")]], [sym("ridx#"), [sym("if"), [sym("<"), sym("idx#"), 0], [sym("+"), sym("idx#"), sym("n#")], sym("idx#")]]], [sym("if"), [sym("or"), [sym("<"), sym("ridx#"), 0], [sym(">="), sym("ridx#"), sym("n#")]], oob_expr, [ref_fn, sym("v#"), sym("ridx#")]]]]

# Defines a 3-arg indexed-write builtin supporting negative indexing and caller-specific out-of-bounds errors.
# macro
def xae_def_b_set(fname, bname, ckind, vkind, len_fn, set_fn):
    asym = sym("a#")
    gsym = sym("g#")
    c_expr = xae_bmac_wrap_arg([sym("car"), asym], ckind, bname)
    i_expr = [sym("xae-expect-int"), [sym("cadr"), asym], bname]
    v_expr = xae_bmac_wrap_arg([sym("nth"), 2, asym], vkind, bname)
    is_pvec = al_equal(bname, "pvec-set")
    oob_expr = (
        [sym("xae-raise-nonl"), "pvec-set: index out of bounds"]
        if al_truthy(is_pvec)
        else [sym("xae-raise"), "Index out of bounds"]
    )
    return [sym("def"), fname, [asym, gsym], [sym("xae-arity3"), asym, bname], [sym("let*"), [[sym("v#"), c_expr], [sym("idx#"), i_expr], [sym("val#"), v_expr], [sym("n#"), [len_fn, sym("v#")]], [sym("ridx#"), [sym("if"), [sym("<"), sym("idx#"), 0], [sym("+"), sym("idx#"), sym("n#")], sym("idx#")]]], [sym("if"), [sym("or"), [sym("<"), sym("ridx#"), 0], [sym(">="), sym("ridx#"), sym("n#")]], oob_expr, [set_fn, sym("v#"), sym("ridx#"), sym("val#")]]]]

# Defines a binary typed-vector builtin that checks equal vector lengths before delegating to the native op.
# macro
def xae_def_b_veclen2(fname, bname, vkind, len_fn, op):
    asym = sym("a#")
    gsym = sym("g#")
    a_expr = xae_bmac_wrap_arg([sym("car"), asym], vkind, bname)
    b_expr = xae_bmac_wrap_arg([sym("cadr"), asym], vkind, bname)
    mm = (
        (bname + " length mismatch")
        if (al_equal(bname, "f32-vec-add") or al_equal(bname, "i32-vec-add"))
        else "Index out of bounds"
    )
    return [sym("def"), fname, [asym, gsym], [sym("xae-arity2"), asym, bname], [sym("let"), [[sym("x#"), a_expr], [sym("y#"), b_expr]], [sym("if"), [sym("not"), [sym("fx="), [len_fn, sym("x#")], [len_fn, sym("y#")]]], [sym("xae-raise"), mm], [op, sym("x#"), sym("y#")]]]]

# Defines a fixed-width binary byte-buffer reader checking offset + width bounds against string length.
# macro
def xae_def_b_bytes_at(fname, bname, width, op):
    return [sym("def"), fname, [sym("a#"), sym("g#")], [sym("xae-arity2"), sym("a#"), bname], [sym("let*"), [[sym("s#"), [sym("xae-expect-str"), [sym("car"), sym("a#")], bname]], [sym("off#"), [sym("cadr"), sym("a#")]], [sym("n#"), [sym("len"), sym("s#")]]], [sym("if"), [sym("or"), [sym("not"), [sym("and"), [sym("numberp"), sym("off#")], [sym("xae-fix61p"), sym("off#")]]], [sym("<"), sym("off#"), 0], [sym(">"), [sym("+"), sym("off#"), width], sym("n#")]], [sym("xae-raise"), "Index out of bounds"], [op, sym("s#"), sym("off#")]]]]

xae_def_b(xae_b_cons, "cons", cons, any, any)

# Implements nil-tolerant car matching compiled runtime semantics (nil -> nil, non-pair -> error).
def xae_safe_car(x, who):
    if (x is None):
        return None
    elif pairp(x):
        return head(x)
    else:
        return xae_raise("Expected pair")

# Implements nil-tolerant cdr matching compiled runtime semantics (nil -> nil, non-pair -> error).
def xae_safe_cdr(x, who):
    if (x is None):
        return None
    elif pairp(x):
        return tail(x)
    else:
        return xae_raise("Expected pair")

# Builtin handler for car with nil-tolerance and non-pair error parity.
def xae_b_car(args, genv):
    return xae_safe_car(xae_arity1(args, "car"), "car")

# Builtin handler for cdr with nil-tolerance and non-pair error parity.
def xae_b_cdr(args, genv):
    return xae_safe_cdr(xae_arity1(args, "cdr"), "cdr")

# Builtin handler for cadr composing nil-tolerant cdr then car.
def xae_b_cadr(args, genv):
    return xae_safe_car(xae_safe_cdr(xae_arity1(args, "cadr"), "cadr"), "cadr")

# Builtin handler for cddr composing two nil-tolerant cdr steps.
def xae_b_cddr(args, genv):
    return xae_safe_cdr(xae_safe_cdr(xae_arity1(args, "cddr"), "cddr"), "cddr")

# Builtin handler for caar composing two nil-tolerant car steps.
def xae_b_caar(args, genv):
    return xae_safe_car(xae_safe_car(xae_arity1(args, "caar"), "caar"), "caar")

# Builtin handler for cdar composing nil-tolerant car then cdr.
def xae_b_cdar(args, genv):
    return xae_safe_cdr(xae_safe_car(xae_arity1(args, "cdar"), "cdar"), "cdar")

# Builtin handler for list returning its evaluated argument list directly.
def xae_b_list(args, genv):
    return args

xae_def_b(xae_b_null, "null", null, any)

xae_def_b(xae_b_not, "not", not_, any)

xae_def_b(xae_b_pairp, "pairp", pairp, any)

xae_def_b(xae_b_symbolp, "symbolp", symbolp, any)

xae_def_b(xae_b_stringp, "stringp", stringp, any)

xae_def_b(xae_b_numberp, "numberp", numberp, any)

# Builtin handler for functionp that excludes interpreted futures from matching as functions.
def xae_b_functionp(args, genv):
    v = xae_arity1(args, "functionp")
    return (al_bool((not al_truthy(xae_futurep(v)))) if al_truthy(functionp(v)) else None)

xae_def_b(xae_b_eq, "eq", eq, any, any)

xae_def_b(xae_b_equal, "equal", equal, any, any)

# Validates that all non-final arguments to append are proper lists.
def xae_append_check_prefix(xs):
    if (tail(xs) is None):
        return True
    else:
        xae_check_proper_list(head(xs), "append")
        return xae_append_check_prefix(tail(xs))

# Checks prefix arguments for >1030-arg append calls with compiled-runtime type error parity.
def xae_append_chk_long_rev(rxs):
    if (rxs is None):
        return True
    else:
        a = head(rxs)
        if ((a is None) or pairp(a)):
            return xae_append_chk_long_rev(tail(rxs))
        else:
            return xae_raise(("append expects lists, got " + xae_type_name(a)))

# Builtin handler for append matching compiled non-list tolerance for <=1030 args and strict checks above.
def xae_b_append(args, genv):
    if (args is None):
        return None
    elif al_truthy(xae_len_gt_p(args, 1030)):
        xae_append_chk_long_rev(tail(reverse(args)))
        return append(*args)
    else:
        return append(*args)

xae_def_b(xae_b_reverse, "reverse", reverse, any)

xae_def_b(xae_b_length, "length", length, any)

# Walks a list up to index idx, tolerating non-list tails by returning nil for out-of-range positions.
def xae_nth_walk(idx, cur):
    if ((idx <= 0) or (not pairp(cur))):
        if (al_num_eq(idx, 0) and pairp(cur)):
            return head(cur)
        else:
            return None
    else:
        return xae_nth_walk((idx - 1), tail(cur))

# Builtin handler for nth rejecting BigInt indices and returning nil for negative or out-of-bounds indices.
def xae_b_nth(args, genv):
    xae_arity2(args, "nth")
    idx = xae_expect_idx(head(args), "nth")
    lst = head(tail(args))
    if (idx < 0):
        return None
    else:
        return xae_nth_walk(idx, lst)

# Builtin handler for polymorphic sequence indexing across vectors, strings (with negative index), and lists.
def xae_b_elt(args, genv):
    xae_arity2(args, "elt")
    seq = head(args)
    idx = xae_expect_idx(head(tail(args)), "elt")
    if vecp(seq):
        return xae_b_vec_ref(args, genv)
    elif stringp(seq):
        n = al_len(seq)
        ridx = ((idx + n) if (idx < 0) else idx)
        if ((ridx < 0) or (ridx >= n)):
            return xae_raise("Index out of bounds")
        else:
            return string_ref(seq, ridx)
    else:
        if (idx < 0):
            return None
        else:
            return xae_nth_walk(idx, seq)

xae_def_b(xae_b_assoc, "assoc", assoc, any, any)

xae_def_b(xae_b_member, "member", member, any, any)

# Validates that a value is an f64 float, raising a descriptive type error otherwise.
def xae_expect_f64(v, name):
    if f64p(v):
        return v
    else:
        return xae_raise(("expected an f64 value, got " + xae_type_name(v)))

# Accumulates variadic integer addition while type-checking each operand.
def xae_add_loop(xs, acc):
    if (xs is None):
        return acc
    else:
        return xae_add_loop(tail(xs), (acc + xae_expect_int(head(xs), "+")))

# Accumulates variadic f64 addition after binary float dispatch.
def xae_f64_add_loop(xs, acc):
    if (xs is None):
        return acc
    else:
        return xae_f64_add_loop(tail(xs), (acc + xae_expect_f64(head(xs), "+")))

# Builtin handler for + supporting 0-arg identity, arbitrary-precision ints, and 2+-arg f64 addition.
def xae_b_add(args, genv):
    if (args is None):
        return 0
    elif (tail(args) is None):
        return xae_expect_int(head(args), "+")
    elif (f64p(head(args)) and f64p(head(tail(args)))):
        return xae_f64_add_loop(tail(tail(args)), (head(args) + head(tail(args))))
    else:
        return xae_add_loop(args, 0)

# Accumulates variadic integer subtraction while type-checking each operand.
def xae_sub_loop(xs, acc):
    if (xs is None):
        return acc
    else:
        return xae_sub_loop(tail(xs), (acc - xae_expect_int(head(xs), "-")))

# Accumulates variadic f64 subtraction after binary float dispatch.
def xae_f64_sub_loop(xs, acc):
    if (xs is None):
        return acc
    else:
        return xae_f64_sub_loop(tail(xs), (acc - xae_expect_f64(head(xs), "-")))

# Builtin handler for - supporting unary integer negation and variadic integer or f64 subtraction.
def xae_b_sub(args, genv):
    if (args is None):
        return xae_raise("Arity mismatch")
    else:
        a0 = head(args)
        if (tail(args) is None):
            return (0 - xae_expect_int(a0, "-"))
        elif (f64p(a0) and f64p(head(tail(args)))):
            return xae_f64_sub_loop(tail(tail(args)), (a0 - head(tail(args))))
        else:
            return xae_sub_loop(tail(args), xae_expect_int(a0, "-"))

# Accumulates variadic integer multiplication while type-checking each operand.
def xae_mul_loop(xs, acc):
    if (xs is None):
        return acc
    else:
        return xae_mul_loop(tail(xs), (acc * xae_expect_int(head(xs), "*")))

# Accumulates variadic f64 multiplication after binary float dispatch.
def xae_f64_mul_loop(xs, acc):
    if (xs is None):
        return acc
    else:
        return xae_f64_mul_loop(tail(xs), (acc * xae_expect_f64(head(xs), "*")))

# Builtin handler for * supporting 0-arg identity, arbitrary-precision ints, and 2+-arg f64 products.
def xae_b_mul(args, genv):
    if (args is None):
        return 1
    elif (tail(args) is None):
        return xae_expect_int(head(args), "*")
    elif (f64p(head(args)) and f64p(head(tail(args)))):
        return xae_f64_mul_loop(tail(tail(args)), (head(args) * head(tail(args))))
    else:
        return xae_mul_loop(args, 1)

# Builtin handler for / dispatching f64 division vs exact integer division with zero-divisor error.
def xae_b_div(args, genv):
    xae_arity2(args, "/")
    if (f64p(head(args)) and f64p(head(tail(args)))):
        return al_div(float(head(args)), float(head(tail(args))))
    else:
        a = xae_expect_int(head(args), "/")
        b = xae_expect_int(head(tail(args)), "/")
        if al_num_eq(b, 0):
            return xae_raise("Division by zero")
        else:
            return al_div(a, b)

# Builtin handler for mod enforcing integer operands and raising Division by zero on 0 divisor.
def xae_b_mod(args, genv):
    xae_arity2(args, "mod")
    a = xae_expect_int(head(args), "mod")
    b = xae_expect_int(head(tail(args)), "mod")
    if al_num_eq(b, 0):
        return xae_raise("Division by zero")
    else:
        return (a % b)

# Builtin handler for < dispatching f64 comparison when both operands are f64, else integer comparison.
def xae_b_lt(args, genv):
    xae_arity2(args, "<")
    if (f64p(head(args)) and f64p(head(tail(args)))):
        return al_bool((head(args) < head(tail(args))))
    else:
        return al_bool((xae_expect_int(head(args), "<") < xae_expect_int(head(tail(args)), "<")))

# Builtin handler for > dispatching f64 comparison when both operands are f64, else integer comparison.
def xae_b_gt(args, genv):
    xae_arity2(args, ">")
    if (f64p(head(args)) and f64p(head(tail(args)))):
        return al_bool((head(args) > head(tail(args))))
    else:
        return al_bool((xae_expect_int(head(args), ">") > xae_expect_int(head(tail(args)), ">")))

xae_def_b(xae_b_le, "<=", _lt__eq_, int, int)

xae_def_b(xae_b_ge, ">=", _gt__eq_, int, int)

# Builtin handler for = dispatching IEEE f64= when both operands are f64, else integer equality.
def xae_b_num_eq(args, genv):
    xae_arity2(args, "=")
    if (f64p(head(args)) and f64p(head(tail(args)))):
        return al_bool(al_num_eq(head(args), head(tail(args))))
    else:
        return al_bool(al_num_eq(xae_expect_int(head(args), "="), xae_expect_int(head(tail(args)), "=")))

xae_def_b(xae_b_string_length, "string-length", len, str)

xae_def_b_ref(xae_b_string_ref, "string-ref", str, idx, len, string_ref)

xae_def_b(xae_b_substring, "substring", sub, str, idx, idx)

# Builtin handler for string-append using compiler-parity >1030-arg diagnostics and bytes-concat.
def xae_b_string_append(args, genv):
    if al_truthy(xae_len_gt_p(args, 1030)):
        xae_check_str_list_long(args)
    else:
        xae_check_str_list(args, "string-append")
    return bytes_concat(args)

xae_def_b(xae_b_sha256, "sha256", sha256, str)

xae_def_b(xae_b_hmac_sha256, "hmac-sha256", hmac_sha256, str, str)

xae_def_b(xae_b_string_downcase, "string-downcase", string_downcase, str)

xae_def_b(xae_b_char_code, "char-code", char_code, str)

xae_def_b(xae_b_string_to_symbol, "string-to-symbol", sym, str)

# Builtin handler for symbol-to-string mapping nil to "nil" and rejecting non-symbols with Runtime type error.
def xae_b_symbol_to_string(args, genv):
    x = xae_arity1(args, "symbol-to-string")
    if (x is None):
        return "nil"
    elif symbolp(x):
        return str(x)
    else:
        return xae_raise("Runtime type error")

xae_def_b(xae_b_string_to_number, "string-to-number", int, str)

xae_def_b(xae_b_number_to_string, "number-to-string", str, int)

xae_def_b_ref(xae_b_char_code_at, "char-code-at", str, idx, len, at)

# Builtin handler for string-eq-at returning nil for negative or BigInt offsets instead of trapping.
def xae_b_string_eq_at(args, genv):
    xae_arity3(args, "string-eq-at")
    s = xae_expect_str(head(args), "string-eq-at")
    off = xae_expect_int(head(tail(args)), "string-eq-at")
    pat = xae_expect_str(nth(2, args), "string-eq-at")
    if ((off < 0) or (not al_truthy(xae_fix61p(off)))):
        return None
    else:
        return string_eq_at(s, off, pat)

# Builtin handler for string-find rejecting BigInt start indices and clamping negative starts to 0.
def xae_b_string_find(args, genv):
    xae_arity3(args, "string-find")
    s = xae_expect_str(head(args), "string-find")
    pat = xae_expect_str(head(tail(args)), "string-find")
    st = xae_expect_idx(nth(2, args), "string-find")
    rst = (0 if (st < 0) else st)
    return string_find(s, pat, rst)

# Validates a proper list of strings for string-join and bytes-concat with compiler-parity errors.
def xae_check_join_list(xs):
    if (xs is None):
        return True
    elif pairp(xs):
        if stringp(head(xs)):
            return xae_check_join_list(tail(xs))
        else:
            return xae_raise("Expected string")
    else:
        return xae_raise("Expected pair")

# Builtin handler for string-join checking separator and string-list types before delegating natively.
def xae_b_string_join(args, genv):
    xae_arity2(args, "string-join")
    xs = head(args)
    sep = head(tail(args))
    if (not stringp(sep)):
        return xae_raise("Expected string")
    else:
        xae_check_join_list(xs)
        return string_join(xs, sep)

# Builtin handler for funcall enforcing >=1 argument and tail-applying the target callable.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_b_funcall(args, genv):
    if (args is None):
        return xae_raise_arity_min("funcall", 1, 0)
    else:
        return xae_apply_tail(head(args), tail(args), genv)

# Builtin handler for apply flattening prefix args with the final list under the 1030-arg limit.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_b_apply(args, genv):
    if ((args is None) or (tail(args) is None)):
        return xae_raise_arity_min("apply", 2, xae_proper_list_len_loop(args, 0))
    else:
        return xae_apply_tail(head(args), xae_flatten_apply_args(head(args), tail(args), None, 0), genv)

# Builtin handler for read-file verifying file existence via sys-stat before reading bytes.
# !caps: !fs-ro
def xae_b_read_file(args, genv):
    p = xae_expect_str(xae_arity1(args, "read-file"), "read-file")
    if (sys_stat(p) is None):
        return xae_raise(("read-file failed: " + p))
    else:
        return read_file(p)

xae_def_b_cap(xae_b_write_file, "write-file", _bangfs, write_file, str, str)

xae_def_b_cap(xae_b_write_stdout, "write-stdout", _bangio, write_stdout, str)

xae_def_b_cap(xae_b_append_file, "append-file", _bangfs, append_file, str, str)

xae_def_b_cap(xae_b_read_line, "read-line", _bangio, read_line)

xae_def_b_cap(xae_b_cli_args, "cli-args", _bangio, cli_args)

xae_def_b(xae_b_format_sexp, "format-sexp", xae_format_sexp, any)

xae_def_b(xae_b_format_program, "format-program", xae_format_program, any)

# Builtin handler for parse-lisp wrapping reader errors via xae-raise-nonl for compiled xa-try parity.
def xae_b_parse_lisp(args, genv):
    src = xae_expect_str(xae_arity1(args, "parse-lisp"), "parse-lisp")
    res = catch_return(lambda: cons(xae_ok_sentinel, xae_parse_lisp(src)))
    if (pairp(res) and al_eq(head(res), xae_ok_sentinel)):
        return tail(res)
    else:
        return xae_raise_nonl(xae_err_text(tail(res)))

# Builtin handler for pure try-parse-lisp returning #(ok forms) or #(err msg) without !try.
def xae_b_try_parse_lisp(args, genv):
    src = xae_expect_str(xae_arity1(args, "try-parse-lisp"), "try-parse-lisp")
    res = catch_return(lambda: cons(xae_ok_sentinel, xae_parse_lisp(src)))
    if (pairp(res) and al_eq(head(res), xae_ok_sentinel)):
        return [sym("ok"), tail(res)]
    else:
        return [sym("err"), xae_err_text(tail(res))]

# Private stdlib twin of `try-parse-lisp` (reserved by the compiler; lib/result.aln's parse-lisp-result calls it).
def xae_b_xa_std_parse_lisp_try(args, genv):
    return xae_b_try_parse_lisp(args, genv)

# Formats print/print-err/error arguments space-separated (strings unquoted) and tracks the last value.
def xae_fmt_print_items(args, acc, last):
    if (args is None):
        return cons(string_join(reverse(acc), " "), last)
    else:
        x = head(args)
        s = (x if stringp(x) else xae_format_sexp(x))
        return xae_fmt_print_items(tail(args), cons(s, acc), x)

# Builtin handler for print writing space-separated formatted args to stdout and returning the last value.
# !caps: !io
def xae_b_print(args, genv):
    res = xae_fmt_print_items(args, None, None)
    print(head(res))
    return tail(res)

# Builtin handler for print-err writing space-separated formatted args to stderr and returning the last value.
# !caps: !io
def xae_b_print_err(args, genv):
    res = xae_fmt_print_items(args, None, None)
    print_err(head(res))
    return tail(res)

# Builtin handler for user (error ...) raising a no-trailing-newline error matching compiled runtime output.
def xae_b_error(args, genv):
    res = xae_fmt_print_items(args, None, None)
    return xae_raise_nonl(head(res))

# Builtin handler for vec constructing an immutable vector from arbitrary evaluated arguments.
def xae_b_vec(args, genv):
    return vec(*args)

xae_def_b_ref(xae_b_vec_ref, "vec-ref", vec, int, len, at)

xae_def_b_set(xae_b_vec_set, "vec-set", vec, any, len, put)

xae_def_b(xae_b_vec_len, "vec-len", len, vec)

xae_def_b(xae_b_vecp, "vecp", vecp, any)

xae_def_b(xae_b_make_map, "make-map", map)

xae_def_b(xae_b_map_get, "map-get", get, map, any)

xae_def_b(xae_b_map_put, "map-put", put, map, any, any)

xae_def_b(xae_b_map_del, "map-del", del_, map, any)

xae_def_b(xae_b_map_has, "map-has", has, map, any)

xae_def_b(xae_b_map_len, "map-len", len, map)

xae_def_b(xae_b_map_keys, "map-keys", map_keys, map)

xae_def_b(xae_b_mapp, "mapp", mapp, any)

xae_def_b(xae_b_bytes_byte, "bytes-byte", bytes_byte, int)

xae_def_b(xae_b_bytes_u32, "bytes-u32", bytes_u32, int)

xae_def_b(xae_b_bytes_u64, "bytes-u64", bytes_u64, int)

# Builtin handler for bytes-concat validating a proper list of byte strings before concatenating.
def xae_b_bytes_concat(args, genv):
    xs = xae_arity1(args, "bytes-concat")
    xae_check_join_list(xs)
    return bytes_concat(xs)

# Check byte offsets before inspecting the patch value, matching native type and bounds errors.
def xae_b_bytes_patch_u32(args, genv):
    xae_arity3(args, "bytes-patch-u32")
    s = xae_expect_str(head(args), "bytes-patch-u32")
    off = head(tail(args))
    if ((not (numberp(off) and al_truthy(xae_fix61p(off)))) or (off < 0) or ((off + 4) > al_len(s))):
        return xae_raise("Index out of bounds")
    else:
        return bytes_patch_u32(s, off, (xae_expect_int(nth(2, args), "bytes-patch-u32") % 4294967296))

xae_def_b_cap(xae_b_bytes_write_file, "bytes-write-file", _bangfs, bytes_write_file, str, str, idx)

xae_def_b_bytes_at(xae_b_bytes_u32_at, "bytes-u32-at", 4, bytes_u32_at)

xae_def_b_bytes_at(xae_b_bytes_u64_at, "bytes-u64-at", 8, bytes_u64_at)

xae_def_b(xae_b_fx_add, "fx+", fx_plus_, idx, idx)

# Builtin handler for fx- supporting both unary negation and binary 61-bit fixnum subtraction.
def xae_b_fx_sub(args, genv):
    if (pairp(args) and (tail(args) is None)):
        return al_wrap((-(xae_expect_idx(head(args), "fx-"))))
    elif (pairp(args) and pairp(tail(args)) and (tail(tail(args)) is None)):
        return al_wrap((xae_expect_idx(head(args), "fx-") - xae_expect_idx(head(tail(args)), "fx-")))
    else:
        return xae_raise("Arity mismatch")

xae_def_b(xae_b_fx_mul, "fx*", fx_star_, idx, idx)

# Builtin handler for fx/ enforcing 61-bit fixnum operands and raising Division by zero on 0 divisor.
def xae_b_fx_div(args, genv):
    xae_arity2(args, "fx/")
    a = xae_expect_idx(head(args), "fx/")
    b = xae_expect_idx(head(tail(args)), "fx/")
    if al_num_eq(b, 0):
        return xae_raise("Division by zero")
    else:
        return al_wrap((a // b))

# Builtin handler for fxmod enforcing 61-bit fixnum operands and raising Division by zero on 0 divisor.
def xae_b_fx_mod(args, genv):
    xae_arity2(args, "fxmod")
    a = xae_expect_idx(head(args), "fxmod")
    b = xae_expect_idx(head(tail(args)), "fxmod")
    if al_num_eq(b, 0):
        return xae_raise("Division by zero")
    else:
        return (a % b)

xae_def_b(xae_b_fx_lt, "fx<", fx_lt_, idx, idx)

xae_def_b(xae_b_fx_gt, "fx>", fx_gt_, idx, idx)

xae_def_b(xae_b_fx_le, "fx<=", fx_lt__eq_, idx, idx)

xae_def_b(xae_b_fx_ge, "fx>=", fx_gt__eq_, idx, idx)

xae_def_b(xae_b_fx_eq, "fx=", fx_eq_, idx, idx)

xae_def_b(xae_b_fxand, "fxand", fxand, idx, idx)

xae_def_b(xae_b_fxor, "fxor", fxor, idx, idx)

xae_def_b(xae_b_fxxor, "fxxor", fxxor, idx, idx)

xae_def_b(xae_b_fxshl, "fxshl", fxshl, idx, idx)

xae_def_b(xae_b_fxshr, "fxshr", fxshr, idx, idx)

# Raises spawn's argument-list error with the improper tail's type, as both compiled runtimes report it (like apply).
def xae_check_spawn_args(xs):
    if (xs is None):
        return None
    elif pairp(xs):
        return xae_check_spawn_args(tail(xs))
    else:
        return xae_raise(("spawn: expected proper list, got " + xae_type_name(xs)))

# Builtin handler for spawn snapshotting callable and genv to launch a real OS-thread actor running xae-actor-entry.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_b_spawn(args, genv):
    xae_arity2(args, "spawn")
    fn = head(args)
    a_list = head(tail(args))
    if ((not al_truthy(functionp(fn))) or al_truthy(xae_futurep(fn))):
        return xae_raise("Not callable")
    else:
        xae_check_spawn_args(a_list)
        xae_check_pure(a_list, "spawn")
        fn_snap = xae_snap_fn(fn)
        genv_snap = xae_snap_genv(genv)
        return spawn(xae_actor_entry, [fn_snap, a_list, genv_snap, self()])

xae_def_b_cap(xae_b_self, "self", _bangactors, self)

xae_def_b(xae_b_pidp, "pidp", pidp, any)

# Builtin handler for make-pid validating unsigned 32-bit node and local actor ids before constructing a pid.
# !caps: !net
def xae_b_make_pid(args, genv):
    xae_arity2(args, "make-pid")
    nid = head(args)
    lid = head(tail(args))
    if ((not numberp(nid)) or
        (not numberp(lid)) or
        (nid < 0) or
        (lid < 0) or
        (nid > 4294967295) or
        (lid > 4294967295)):
        return xae_raise("make-pid expects node and local ids in 0..4294967295")
    else:
        return make_pid(nid, lid)

# Builtin handler for send enforcing pure payload immutability and connected-peer checks for remote nodes.
# !caps: !actors
def xae_b_send(args, genv):
    xae_arity2(args, "send")
    pid = xae_expect_pid(head(args), "send")
    msg = head(tail(args))
    xae_check_pure(msg, "send")
    if (not al_truthy(xae_genv_is_child(genv))):
        tnid = xae_pid_node_id(pid)
        lnid = xae_pid_node_id(self())
        if ((not al_num_eq(tnid, lnid)) and (not (tnid in xae_genv_peers(genv)))):
            xae_raise(("send: remote node " + str(tnid) + " is not connected"))
    return send(pid, msg)

# Builtin handler for recv pulling from the selective-receive stash or blocking on the actor mailbox.
# !caps: !actors
def xae_b_recv(args, genv):
    xae_arity0(args, "recv")
    return xae_recv_loop(genv)

# Builtin handler for recv-timeout rejecting BigInt timeouts and draining the stash before waiting.
# !caps: !actors
def xae_b_recv_timeout(args, genv):
    ms = xae_expect_int(xae_arity1(args, "recv-timeout"), "recv-timeout")
    if al_truthy(xae_fix61p(ms)):
        return xae_recv_timeout_loop(ms, genv)
    else:
        return xae_raise("Expected integer")

xae_def_b_cap(xae_b_monitor, "monitor", _bangactors, monitor, pid)

# Security: the interpreter delegates to the host runtime's node-listen / node-connect, so it speaks the identical
# authenticated transport: 127.0.0.1-only bind (opt-in ALIEN_NODE_BIND), mandatory env ALIEN_NODE_COOKIE (>= 16 bytes)
# and the mutual HMAC-SHA256 challenge-response handshake (the cookie never crosses the wire) before any frame
# (see src/xa_rt_actors.aln, rt_nsec_*); sha256 / hmac-sha256 are the same host builtins.
# !caps: !net
def xae_b_node_listen(args, genv):
    xae_arity2(args, "node-listen")
    nid = xae_expect_int(head(args), "node-listen")
    port = xae_expect_int(head(tail(args)), "node-listen")
    if ((nid < 0) or (port < 0) or (port > 65535)):
        return xae_raise("node-listen expects valid node-id and port 0..65535")
    else:
        r = node_listen(nid, port)
        return (r, xae_genv_with_node(genv, nid))

# Builtin handler for node-connect validating peer id/port, opening authenticated TCP link, and recording peer in genv.
# !caps: !net
def xae_b_node_connect(args, genv):
    xae_arity3(args, "node-connect")
    peer = xae_expect_int(head(args), "node-connect")
    host = xae_expect_str(head(tail(args)), "node-connect")
    port = xae_expect_int(nth(2, args), "node-connect")
    if ((peer < 0) or (port <= 0) or (port > 65535)):
        return xae_raise("node-connect expects valid peer-node-id and port 1..65535")
    else:
        r = node_connect(peer, host, port)
        return (r, xae_genv_with_peers(genv, map_put(xae_genv_peers(genv), peer, True)))

# Checks whether an ASCII byte code is a valid leading identifier character (A-Z, a-z, _).
def xae_mod_alpha_p(c):
    return (
        (al_bool((c >= 65)) and al_bool((c <= 90))) or
        ((al_bool((c >= 97)) and al_bool((c <= 122))) or al_bool(al_num_eq(c, 95)))
    )

# Checks whether an ASCII byte code is valid inside a module/alias segment (alphanumeric, _, -).
def xae_mod_rest_p(c):
    return al_or(
        xae_mod_alpha_p(c),
        lambda: ((al_bool((c >= 48)) and al_bool((c <= 57))) or al_bool(al_num_eq(c, 45)))
    )

# Scans remaining bytes of a module alias segment to ensure all match xae-mod-rest-p.
def xae_mod_valid_seg_loop(s, i, n):
    if (i >= n):
        return True
    elif al_truthy(xae_mod_rest_p(al_at(s, i))):
        return xae_mod_valid_seg_loop(s, al_wrap((i + 1)), n)
    else:
        return None

# Validates a single 1..64 char module alias identifier starting with an ASCII letter or underscore.
def xae_mod_valid_seg_p(s):
    return (
        (
            (
                (xae_mod_valid_seg_loop(s, 1, al_len(s)) if al_truthy(xae_mod_alpha_p(al_at(s, 0))) else None)
                if (al_len(s) <= 64)
                else None
            )
            if (al_len(s) >= 1)
            else None
        )
        if stringp(s)
        else None
    )

# Validates dot-separated module path segments (at most 8 segments, each starting with alpha/_).
def xae_mod_valid_name_loop(s, i, n, dotstart, seg_cnt):
    if (i >= n):
        return (al_bool((i > dotstart)) and al_bool((seg_cnt <= 8)))
    else:
        c = al_at(s, i)
        if al_num_eq(c, 46):
            if (al_num_eq(i, dotstart) or (seg_cnt >= 8)):
                return None
            else:
                return xae_mod_valid_name_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), al_wrap((seg_cnt + 1)))
        elif al_num_eq(i, dotstart):
            if al_truthy(xae_mod_alpha_p(c)):
                return xae_mod_valid_name_loop(s, al_wrap((i + 1)), n, dotstart, seg_cnt)
            else:
                return None
        elif al_truthy(xae_mod_rest_p(c)):
            return xae_mod_valid_name_loop(s, al_wrap((i + 1)), n, dotstart, seg_cnt)
        else:
            return None

# Validates a dotted module name (1..64 bytes, 1..8 valid segments) for AOT module parity.
def xae_mod_valid_name_p(s):
    return (
        (
            (xae_mod_valid_name_loop(s, 0, al_len(s), 0, 1) if (al_len(s) <= 64) else None)
            if (al_len(s) >= 1)
            else None
        )
        if stringp(s)
        else None
    )

# Finds the byte index of the rightmost '/' in a string, or -1 if unqualified.
def xae_mod_last_slash(s: str, i: int, last: int) -> int:
    if (i >= al_len(s)):
        return last
    else:
        return xae_mod_last_slash(s, al_wrap((i + 1)), (i if al_num_eq(al_at(s, i), 47) else last))

# Fast-path check testing whether a top-level form list contains any module or import declarations.
def xae_mod_has_forms_p(forms: list[Any]) -> bool:
    if (forms is None):
        return None
    else:
        f = head(forms)
        if (pairp(f) and symbolp(head(f))):
            hn = string_downcase(str(head(f)))
            if (al_equal(hn, "module") or al_equal(hn, "import")):
                return True
            else:
                return xae_mod_has_forms_p(tail(forms))
        else:
            return xae_mod_has_forms_p(tail(forms))

# Validates a module-local identifier symbol, rejecting any '/' character and returning lowercase text.
def xae_mod_check_no_slash_sym(sym_2, what: str) -> str:
    if (not symbolp(sym_2)):
        return xae_raise(("Module error: expected identifier for " + what))
    else:
        s = str(sym_2)
        if (string_find(s, "/", 0) >= 0):
            return xae_raise(("Module error: identifier cannot contain '/': " + s))
        else:
            return string_downcase(s)

# Registers generated struct field accessors (S-f) and updaters (S-with-f) in a module's local def table, stopping at
# an improper tail so the expanded struct's field validator reports it (as the compiler does).
def xae_mod_add_struct_defs(nstr: str, fields: Any, defmap: XaeStrSet) -> XaeStrSet:
    if (not pairp(fields)):
        return defmap
    else:
        f0 = head(fields)
        fsym = (head(f0) if pairp(f0) else f0)
        fnm = string_downcase(str(fsym))
        d1 = map_put(defmap, (nstr + "-" + fnm), True)
        d2 = map_put(d1, (nstr + "-with-" + fnm), True)
        return xae_mod_add_struct_defs(nstr, tail(fields), d2)

# Registers generated ADT variant field accessors (V-f) in a module's local def table, stopping at an improper tail
# so the expanded `data` validator reports it (as the compiler does).
def xae_mod_add_data_var_defs(vname: str, fspecs: Any, defmap: XaeStrSet) -> XaeStrSet:
    if (not pairp(fspecs)):
        return defmap
    else:
        f0 = head(fspecs)
        fsym = (head(f0) if pairp(f0) else f0)
        fnm = string_downcase(str(fsym))
        return xae_mod_add_data_var_defs(vname, tail(fspecs), map_put(defmap, (vname + "-" + fnm), True))

# Registers ADT variant constructors, predicates, accessors, and nullary/ctor tags for a module's data decl (an
# improper variant list or field list is left to the expanded `data` validator, matching the compiler).
def xae_mod_add_data_vars(tname: str, vars: Any, defmap: XaeStrSet, adtset: dict[str, str]) -> tuple[XaeStrSet, dict[str, str]]:
    if (not pairp(vars)):
        return cons(defmap, adtset)
    else:
        v = head(vars)
        vsym = (v if symbolp(v) else (head(v) if pairp(v) else None))
        vn = xae_mod_check_no_slash_sym(vsym, ("variant of " + tname))
        fspecs = (None if symbolp(v) else tail(v))
        d1 = map_put(map_put(defmap, vn, True), (vn + "-p"), True)
        d2 = xae_mod_add_data_var_defs(vn, fspecs, d1)
        a1 = map_put(adtset, vn, (sym("nullary") if (fspecs is None) else sym("ctor")))
        return xae_mod_add_data_vars(tname, tail(vars), d2, a1)

# Collects validated lowercase symbol names from an (export ...) form inside a module body.
def xae_mod_add_exports_loop(syms: list[Any], mname: str, exps: XaeStrList) -> XaeStrList:
    if (syms is None):
        return exps
    else:
        nm = xae_mod_check_no_slash_sym(head(syms), ("export in module " + mname))
        return xae_mod_add_exports_loop(tail(syms), mname, cons(nm, exps))

# Module-pass heuristic distinguishing a typed struct field (f T) from an untyped field name list.
def xae_mod_field_texpr_p(texpr, tpset: XaeStrSet, typmap: XaeStrIntMap) -> bool:
    if al_truthy(xae_known_type_sym_p(texpr)):
        return True
    elif al_truthy(xae_sym_bang_p(texpr)):
        xae_check_bang_type(texpr)
        return True
    elif symbolp(texpr):
        low = string_downcase(str(texpr))
        return (
            al_bool((string_find(low, "/", 0) >= 0)) or
            (al_bool((low in tpset)) or al_bool((low in typmap)))
        )
    elif (pairp(texpr) and (xae_proper_list_len_loop(texpr, 0) >= 0) and symbolp(head(texpr))):
        return True
    else:
        return None

# Normalizes parenthesized vs flat struct field lists during module definition scanning.
def xae_mod_raw_struct_fields(r2, tpset, typmap):
    if (r2 is None):
        return None
    elif ((tail(r2) is None) and ((head(r2) is None) or pairp(head(r2)))):
        f0 = head(r2)
        if (f0 is None):
            return None
        elif (symbolp(head(f0)) and
            pairp(tail(f0)) and
            (tail(tail(f0)) is None) and
            al_truthy(xae_mod_field_texpr_p(head(tail(f0)), tpset, typmap))):
            return [f0]
        else:
            return f0
    else:
        return r2

# Counts elements of a type-parameter list when every element is a symbol, returning -1 otherwise.
def xae_mod_sym_list_len(xs, acc: int) -> int:
    if (xs is None):
        return acc
    elif (pairp(xs) and symbolp(head(xs)) and (not (head(xs) is None)) and (not al_eq(head(xs), True))):
        return xae_mod_sym_list_len(tail(xs), al_wrap((acc + 1)))
    else:
        return -1

# Non-throwing parser for a type header (`Name` or `(Name T ...)`) returning `(name . arity)` or nil.
def xae_mod_try_type_hdr(hdr):
    if (symbolp(hdr) and (not (hdr is None)) and (not al_eq(hdr, True))):
        return cons(string_downcase(str(hdr)), 0)
    elif (pairp(hdr) and
        symbolp(head(hdr)) and
        (not (head(hdr) is None)) and
        (not al_eq(head(hdr), True))):
        n = xae_mod_sym_list_len(tail(hdr), 0)
        if (n >= 0):
            return cons(string_downcase(str(head(hdr))), n)
        else:
            return None
    else:
        return None

# Non-throwing prescan of declared struct/data/type arities in a module body for cross-module import hints.
def xae_mod_prescan_types_safe(body, acc):
    if (body is None):
        return acc
    else:
        f = head(body)
        if (pairp(f) and symbolp(head(f)) and pairp(tail(f))):
            hn = string_downcase(str(head(f)))
            if (al_equal(hn, "struct") or
                al_equal(hn, "defstruct") or
                al_equal(hn, "data") or
                al_equal(hn, "type")):
                hi = xae_mod_try_type_hdr(head(tail(f)))
                if (hi is None):
                    return xae_mod_prescan_types_safe(tail(body), acc)
                else:
                    return xae_mod_prescan_types_safe(tail(body), map_put(acc, head(hi), tail(hi)))
            else:
                return xae_mod_prescan_types_safe(tail(body), acc)
        else:
            return xae_mod_prescan_types_safe(tail(body), acc)

# Collects raw exported symbol names from one `(export ...)` clause without throwing on malformed items.
def xae_mod_prescan_exp_syms(syms, acc):
    if (syms is None):
        return acc
    elif (pairp(syms) and symbolp(head(syms))):
        return xae_mod_prescan_exp_syms(tail(syms), map_put(acc, string_downcase(str(head(syms))), True))
    elif pairp(syms):
        return xae_mod_prescan_exp_syms(tail(syms), acc)
    else:
        return acc

# Walks a module body collecting all declared export names into a map set.
def xae_mod_prescan_mod_exports(body, acc):
    if (body is None):
        return acc
    else:
        f = head(body)
        if (pairp(f) and symbolp(head(f)) and al_equal(string_downcase(str(head(f))), "export")):
            return xae_mod_prescan_mod_exports(tail(body), xae_mod_prescan_exp_syms(tail(f), acc))
        else:
            return xae_mod_prescan_mod_exports(tail(body), acc)

# Restricts a module's prescanned type arity map to the type names listed in its `(export ...)` clauses.
def xae_mod_filter_exp_types(ks, typmap, expset, acc):
    if (ks is None):
        return acc
    else:
        k = head(ks)
        if (k in expset):
            return xae_mod_filter_exp_types(tail(ks), typmap, expset, map_put(acc, k, typmap.get(k)))
        else:
            return xae_mod_filter_exp_types(tail(ks), typmap, expset, acc)

# Pre-indexes every module's exported type names/arities so sibling `(import ...)` forms disambiguate 1-field structs.
def xae_mod_prescan_mod_exptyps(forms, acc):
    if (forms is None):
        return acc
    else:
        f = head(forms)
        if (pairp(f) and
            symbolp(head(f)) and
            al_equal(string_downcase(str(head(f))), "module") and
            pairp(tail(f)) and
            symbolp(head(tail(f))) and
            al_truthy(xae_proper_list_p(f))):
            mname = string_downcase(str(head(tail(f))))
            if (al_truthy(xae_mod_valid_name_p(mname)) and (not (mname in acc))):
                body = tail(tail(f))
                typs = xae_mod_prescan_types_safe(body, {})
                exps = xae_mod_prescan_mod_exports(body, {})
                exptyps = xae_mod_filter_exp_types(map_keys(typs), typs, exps, {})
                return xae_mod_prescan_mod_exptyps(tail(forms), map_put(acc, mname, exptyps))
            else:
                return xae_mod_prescan_mod_exptyps(tail(forms), acc)
        else:
            return xae_mod_prescan_mod_exptyps(tail(forms), acc)

# Non-throwing option scan for `(import mod ...)` returning `#(has-as has-only onlyset)` for field-type hints.
def xae_mod_scan_imp_opts(opts, hasas, hasonly, onlyset):
    if (not pairp(opts)):
        return [hasas, hasonly, onlyset]
    else:
        kw = head(opts)
        if (not symbolp(kw)):
            return [True, None, {}]
        else:
            ks = string_downcase(str(kw))
            if al_equal(ks, ":as"):
                if pairp(tail(opts)):
                    return xae_mod_scan_imp_opts(tail(tail(opts)), True, hasonly, onlyset)
                else:
                    return [True, None, {}]
            elif al_equal(ks, ":only"):
                if (pairp(tail(opts)) and al_truthy(xae_proper_list_p(head(tail(opts))))):
                    return xae_mod_scan_imp_opts(tail(tail(opts)), hasas, True, xae_mod_prescan_exp_syms(head(tail(opts)), onlyset))
                else:
                    return [True, None, {}]
            else:
                return [True, None, {}]

# Merges exported types from an unqualified imported module (filtered by `:only` if present) into `acc`.
def xae_mod_put_imp_types(ks, exptyps, hasonly, onlyset, acc):
    if (ks is None):
        return acc
    else:
        k = head(ks)
        if (al_truthy(hasonly) and (not (k in onlyset))):
            return xae_mod_put_imp_types(tail(ks), exptyps, hasonly, onlyset, acc)
        else:
            return xae_mod_put_imp_types(tail(ks), exptyps, hasonly, onlyset, map_put(acc, k, exptyps.get(k)))

# Updates a module body's field-type map when an unqualified `(import mod ...)` brings exported types in scope.
def xae_mod_scan_imp_types(impform, mod_exptyps, field_types):
    if (al_truthy(xae_proper_list_p(impform)) and
        pairp(tail(impform)) and
        symbolp(head(tail(impform)))):
        tname = string_downcase(str(head(tail(impform))))
        if (not (tname in mod_exptyps)):
            return field_types
        else:
            opts = xae_mod_scan_imp_opts(tail(tail(impform)), None, None, {})
            hasas = al_at(opts, 0)
            hasonly = al_at(opts, 1)
            onlyset = al_at(opts, 2)
            exptyps = mod_exptyps.get(tname)
            if al_truthy(hasas):
                return field_types
            else:
                return xae_mod_put_imp_types(map_keys(exptyps), exptyps, hasonly, onlyset, field_types)
    else:
        return field_types

# Prescans type headers so forward declarations and outer types disambiguate one-field structs.
def xae_mod_prescan_types(forms, acc):
    if (forms is None):
        return acc
    else:
        f = head(forms)
        hn = (string_downcase(str(head(f))) if (pairp(f) and symbolp(head(f)) and pairp(tail(f))) else "")
        if al_equal(hn, "type"):
            hinfo = xae_parse_type_alias_hdr(head(tail(f)))
            return xae_mod_prescan_types(tail(forms), map_put(acc, al_at(hinfo, 0), al_at(hinfo, 1)))
        elif (al_equal(hn, "struct") or al_equal(hn, "defstruct") or al_equal(hn, "data")):
            hinfo = xae_parse_type_hdr(head(tail(f)), "Type error")
            return xae_mod_prescan_types(tail(forms), map_put(acc, al_at(hinfo, 0), al_at(hinfo, 1)))
        else:
            return xae_mod_prescan_types(tail(forms), acc)

# Scans a module body to collect exports, local definitions, type arities, and ADT constructors, rejecting nested modules/defvar.
def xae_mod_scan_body(field_types, mod_exptyps, body, mname, exps, defmap, typmap, adtset):
    if (body is None):
        return [reverse(exps), defmap, typmap, adtset]
    else:
        f = head(body)
        if (pairp(f) and symbolp(head(f))):
            hn = string_downcase(str(head(f)))
            if al_equal(hn, "module"):
                return xae_raise("Module error: nested modules are not allowed")
            elif al_equal(hn, "import"):
                return xae_mod_scan_body(xae_mod_scan_imp_types(f, mod_exptyps, field_types), mod_exptyps, tail(body), mname, exps, defmap, typmap, adtset)
            elif al_equal(hn, "export"):
                if (xae_proper_list_len_loop(f, 0) < 0):
                    return xae_raise(("Module error: invalid export form in module " + mname))
                else:
                    return xae_mod_scan_body(field_types, mod_exptyps, tail(body), mname, xae_mod_add_exports_loop(tail(f), mname, exps), defmap, typmap, adtset)
            elif (al_equal(hn, "def") or
                al_equal(hn, "def-") or
                al_equal(hn, "defun") or
                al_equal(hn, "defun-local")):
                if (not pairp(tail(f))):
                    return xae_raise(("Module error: malformed definition in module " + mname))
                else:
                    hinfo = xae_parse_fn_hdr(head(tail(f)))
                    nm = xae_mod_check_no_slash_sym(al_at(hinfo, 0), (hn + " in module " + mname))
                    return xae_mod_scan_body(field_types, mod_exptyps, tail(body), mname, exps, map_put(defmap, nm, True), typmap, adtset)
            elif al_equal(hn, "defmacro"):
                if (not pairp(tail(f))):
                    return xae_raise(("Module error: malformed definition in module " + mname))
                else:
                    nm = xae_mod_check_no_slash_sym(head(tail(f)), (hn + " in module " + mname))
                    return xae_mod_scan_body(field_types, mod_exptyps, tail(body), mname, exps, map_put(defmap, nm, True), typmap, adtset)
            elif al_equal(hn, "type"):
                if (not al_num_eq(xae_proper_list_len_loop(f, 0), 3)):
                    return xae_raise("Type error: malformed type alias (expected (type Name Target) or (type (Name T ...) Target))")
                else:
                    hinfo = xae_parse_type_alias_hdr(head(tail(f)))
                    aname = al_at(hinfo, 0)
                    ntparams = al_at(hinfo, 1)
                    _chk = (
                        xae_raise(("Module error: type alias name cannot contain '/': " + aname))
                        if (string_find(aname, "/", 0) >= 0)
                        else True
                    )
                    return xae_mod_scan_body(field_types, mod_exptyps, tail(body), mname, exps, map_put(defmap, aname, True), map_put(typmap, aname, ntparams), adtset)
            elif al_equal(hn, "defvar"):
                return xae_raise("Pure error: Alien is strictly pure; defvar is not supported")
            elif (al_equal(hn, "struct") or al_equal(hn, "defstruct")):
                if (not pairp(tail(f))):
                    return xae_raise(("Module error: invalid struct in module " + mname))
                else:
                    hinfo = xae_parse_type_hdr(head(tail(f)), "Struct error")
                    sname = al_at(hinfo, 0)
                    ntparams = al_at(hinfo, 1)
                    _chk = (
                        xae_raise(("Module error: struct name cannot contain '/': " + sname))
                        if (string_find(sname, "/", 0) >= 0)
                        else True
                    )
                    _pchk = (True if al_truthy(xae_proper_list_p(f)) else xae_raise("Struct error: malformed struct form"))
                    tpset = xae_tparam_set(al_at(hinfo, 2), {})
                    fields = xae_mod_raw_struct_fields(tail(tail(f)), tpset, map_merge(field_types, typmap))
                    d0 = map_put(map_put(map_put(defmap, sname, True), ("make-" + sname), True), (sname + "-p"), True)
                    d1 = xae_mod_add_struct_defs(sname, fields, d0)
                    return xae_mod_scan_body(field_types, mod_exptyps, tail(body), mname, exps, d1, map_put(typmap, sname, ntparams), adtset)
            elif al_equal(hn, "data"):
                if (not pairp(tail(f))):
                    return xae_raise(("Module error: invalid data type in module " + mname))
                else:
                    hinfo = xae_parse_type_hdr(head(tail(f)), "Data error")
                    tname = al_at(hinfo, 0)
                    ntparams = al_at(hinfo, 1)
                    _chk = (
                        xae_raise(("Module error: data name cannot contain '/': " + tname))
                        if (string_find(tname, "/", 0) >= 0)
                        else True
                    )
                    d0 = map_put(map_put(defmap, tname, True), (tname + "-p"), True)
                    res = xae_mod_add_data_vars(tname, tail(tail(f)), d0, adtset)
                    return xae_mod_scan_body(field_types, mod_exptyps, tail(body), mname, exps, head(res), map_put(typmap, tname, ntparams), tail(res))
            else:
                return xae_mod_scan_body(field_types, mod_exptyps, tail(body), mname, exps, defmap, typmap, adtset)
        else:
            return xae_mod_scan_body(field_types, mod_exptyps, tail(body), mname, exps, defmap, typmap, adtset)

# Verifies every symbol named in (export ...) is actually defined in the module and builds the export map.
def xae_mod_verify_exports(exps: XaeStrList, defmap: XaeStrSet, mname: str, acc: XaeStrSet) -> XaeStrSet:
    if (exps is None):
        return acc
    else:
        e = head(exps)
        if (not (e in defmap)):
            return xae_raise(("Module error: exported symbol " + e + " is not defined in module " + mname))
        else:
            return xae_mod_verify_exports(tail(exps), defmap, mname, map_put(acc, e, True))

# Collects lowercase names of all defmacro definitions inside a module body for import conflict checks.
def xae_mod_macro_names(body, acc: XaeStrSet) -> XaeStrSet:
    if (not pairp(body)):
        return acc
    else:
        f = head(body)
        if (pairp(f) and
            symbolp(head(f)) and
            al_equal(string_downcase(str(head(f))), "defmacro") and
            pairp(tail(f)) and
            symbolp(head(tail(f)))):
            return xae_mod_macro_names(tail(body), map_put(acc, string_downcase(str(head(tail(f)))), True))
        else:
            return xae_mod_macro_names(tail(body), acc)

# First pass over a program indexing all modules and top-level definitions/types/ADTs before rewriting.
def xae_mod_collect_loop(outer_types, mod_exptyps, forms, modmap, topdefs, toptypes, topadt):
    if (forms is None):
        return [modmap, topdefs, toptypes, topadt]
    else:
        f = head(forms)
        if (pairp(f) and symbolp(head(f))):
            hn = string_downcase(str(head(f)))
            if al_equal(hn, "module"):
                if ((xae_proper_list_len_loop(f, 0) < 0) or (not pairp(tail(f))) or (not symbolp(head(tail(f))))):
                    return xae_raise("Module error: expected (module name ...)")
                else:
                    mname = string_downcase(str(head(tail(f))))
                    if (not al_truthy(xae_mod_valid_name_p(mname))):
                        return xae_raise(("Module error: invalid module name " + str(head(tail(f)))))
                    elif (mname in modmap):
                        return xae_raise(("Module error: duplicate module " + mname))
                    else:
                        local_types = xae_mod_prescan_types(tail(tail(f)), {})
                        sc = xae_mod_scan_body(outer_types, mod_exptyps, tail(tail(f)), mname, None, {}, local_types, {})
                        expmap = xae_mod_verify_exports(al_at(sc, 0), al_at(sc, 1), mname, {})
                        mrec = [expmap, al_at(sc, 1), al_at(sc, 2), al_at(sc, 3), xae_mod_macro_names(tail(tail(f)), {})]
                        return xae_mod_collect_loop(outer_types, mod_exptyps, tail(forms), map_put(modmap, mname, mrec), topdefs, toptypes, topadt)
            elif (al_equal(hn, "def") or
                al_equal(hn, "def-") or
                al_equal(hn, "defun") or
                al_equal(hn, "defun-local")):
                if pairp(tail(f)):
                    hinfo = xae_parse_fn_hdr(head(tail(f)))
                    nm = xae_mod_check_no_slash_sym(al_at(hinfo, 0), hn)
                    return xae_mod_collect_loop(outer_types, mod_exptyps, tail(forms), modmap, map_put(topdefs, nm, True), toptypes, topadt)
                else:
                    return xae_mod_collect_loop(outer_types, mod_exptyps, tail(forms), modmap, topdefs, toptypes, topadt)
            elif al_equal(hn, "defmacro"):
                if pairp(tail(f)):
                    nm = xae_mod_check_no_slash_sym(head(tail(f)), hn)
                    return xae_mod_collect_loop(outer_types, mod_exptyps, tail(forms), modmap, map_put(topdefs, nm, True), toptypes, topadt)
                else:
                    return xae_mod_collect_loop(outer_types, mod_exptyps, tail(forms), modmap, topdefs, toptypes, topadt)
            elif al_equal(hn, "type"):
                if (not al_num_eq(xae_proper_list_len_loop(f, 0), 3)):
                    return xae_raise("Type error: malformed type alias (expected (type Name Target) or (type (Name T ...) Target))")
                else:
                    hinfo = xae_parse_type_alias_hdr(head(tail(f)))
                    aname = al_at(hinfo, 0)
                    ntparams = al_at(hinfo, 1)
                    _chk = (
                        xae_raise(("Module error: identifier cannot contain '/': " + aname))
                        if (string_find(aname, "/", 0) >= 0)
                        else True
                    )
                    return xae_mod_collect_loop(outer_types, mod_exptyps, tail(forms), modmap, topdefs, map_put(toptypes, aname, ntparams), topadt)
            elif al_equal(hn, "defvar"):
                return xae_raise("Pure error: Alien is strictly pure; defvar is not supported")
            elif (al_equal(hn, "struct") or al_equal(hn, "defstruct")):
                if (not pairp(tail(f))):
                    return xae_raise("Struct error: invalid struct form")
                else:
                    hinfo = xae_parse_type_hdr(head(tail(f)), "Struct error")
                    sname = al_at(hinfo, 0)
                    ntparams = al_at(hinfo, 1)
                    _chk = (
                        xae_raise(("Module error: identifier cannot contain '/': " + sname))
                        if (string_find(sname, "/", 0) >= 0)
                        else True
                    )
                    _pchk = (True if al_truthy(xae_proper_list_p(f)) else xae_raise("Struct error: malformed struct form"))
                    return xae_mod_collect_loop(outer_types, mod_exptyps, tail(forms), modmap, topdefs, map_put(toptypes, sname, ntparams), topadt)
            elif al_equal(hn, "data"):
                if (not pairp(tail(f))):
                    return xae_raise("Data error: invalid data form")
                else:
                    hinfo = xae_parse_type_hdr(head(tail(f)), "Data error")
                    tname = al_at(hinfo, 0)
                    ntparams = al_at(hinfo, 1)
                    _chk = (
                        xae_raise(("Module error: identifier cannot contain '/': " + tname))
                        if (string_find(tname, "/", 0) >= 0)
                        else True
                    )
                    res = xae_mod_add_data_vars(tname, tail(tail(f)), topdefs, topadt)
                    return xae_mod_collect_loop(outer_types, mod_exptyps, tail(forms), modmap, head(res), map_put(toptypes, tname, ntparams), tail(res))
            else:
                return xae_mod_collect_loop(outer_types, mod_exptyps, tail(forms), modmap, topdefs, toptypes, topadt)
        else:
            return xae_mod_collect_loop(outer_types, mod_exptyps, tail(forms), modmap, topdefs, toptypes, topadt)

# Validates every symbol in an import's :only (...) list against the target module's exports.
def xae_mod_parse_only_list(syms: list[Any], tname: str, expmap: XaeStrSet, onlyset: XaeStrSet) -> XaeStrSet:
    if (syms is None):
        return onlyset
    else:
        s = xae_mod_check_no_slash_sym(head(syms), (":only import of " + tname))
        if (not (s in expmap)):
            return xae_raise(("Module error: symbol " + s + " is not exported by module " + tname))
        else:
            return xae_mod_parse_only_list(tail(syms), tname, expmap, map_put(onlyset, s, True))

# Parses optional :as alias and :only (...) modifiers on an (import ...) form, rejecting duplicates or unknown keys.
def xae_mod_parse_imp_opts(opts, tname, expmap, alias, onlyset, hasonly):
    if (opts is None):
        return [alias, onlyset, hasonly]
    else:
        kw = head(opts)
        if (not symbolp(kw)):
            return xae_raise(("Module error: invalid import option in import of " + tname))
        else:
            ks = string_downcase(str(kw))
            if al_equal(ks, ":as"):
                if (not (alias is None)):
                    return xae_raise(("Module error: duplicate :as option in import of " + tname))
                elif ((not pairp(tail(opts))) or (not symbolp(head(tail(opts))))):
                    return xae_raise(("Module error: invalid :as option in import of " + tname))
                else:
                    al = string_downcase(str(head(tail(opts))))
                    if (not al_truthy(xae_mod_valid_seg_p(al))):
                        return xae_raise(("Module error: invalid import alias " + str(head(tail(opts)))))
                    else:
                        return xae_mod_parse_imp_opts(tail(tail(opts)), tname, expmap, al, onlyset, hasonly)
            elif al_equal(ks, ":only"):
                if (al_truthy(hasonly) or
                    (not pairp(tail(opts))) or
                    (xae_proper_list_len_loop(head(tail(opts)), 0) < 0)):
                    return xae_raise(("Module error: invalid :only option in import of " + tname))
                else:
                    os = xae_mod_parse_only_list(head(tail(opts)), tname, expmap, {})
                    return xae_mod_parse_imp_opts(tail(tail(opts)), tname, expmap, alias, os, True)
            else:
                return xae_raise(("Module error: unknown import option " + ks))

# Binds unqualified imported names while rejecting conflicts with local defs, top-level defs, top-level macros, or other imports.
def xae_mod_bind_unqual_keys(keys: XaeStrList, tname: str, curmod, localdefs: XaeStrSet, unqual: dict[str, XaeStrPair], macset: XaeStrSet) -> dict[str, XaeStrPair]:
    if (keys is None):
        return unqual
    else:
        k = head(keys)
        if ((not (curmod is None)) and (k in localdefs)):
            return xae_raise(("Module error: ambiguous import of " + k + " conflicts with local definition in " + curmod))
        else:
            prev = unqual.get(k)
            nq = (tname + "/" + k)
            if ((curmod is None) and (k in localdefs)):
                if (k in macset):
                    xae_raise(("Module error: local definition of " + k + " conflicts with imported macro " + nq))
                else:
                    xae_raise(("Module error: top-level definition of " + k + " conflicts with imported " + nq))
            if ((not (prev is None)) and (not al_equal(tail(prev), nq))):
                return xae_raise(("Module error: ambiguous unqualified import of " + k + " from " + head(prev) + " and " + tname))
            else:
                return xae_mod_bind_unqual_keys(tail(keys), tname, curmod, localdefs, map_put(unqual, k, cons(tname, nq)), macset)

# Validates an (import ...) declaration against modmap and updates unqualified bindings and alias tables.
def xae_mod_process_import(impform, curmod, localdefs, unqual, aliases, modmap):
    if ((xae_proper_list_len_loop(impform, 0) < 0) or
        (not pairp(tail(impform))) or
        (not symbolp(head(tail(impform))))):
        return xae_raise("Module error: invalid import declaration")
    else:
        tname = string_downcase(str(head(tail(impform))))
        if (not al_truthy(xae_mod_valid_name_p(tname))):
            return xae_raise(("Module error: invalid module name " + str(head(tail(impform)))))
        elif ((not (curmod is None)) and al_equal(tname, curmod)):
            return xae_raise(("Module error: module cannot import itself: " + curmod))
        else:
            mrec = modmap.get(tname)
            if (mrec is None):
                return xae_raise(("Module error: unknown module " + tname))
            else:
                expmap = al_at(mrec, 0)
                opts = xae_mod_parse_imp_opts(tail(tail(impform)), tname, expmap, None, {}, None)
                alias = al_at(opts, 0)
                onlyset = al_at(opts, 1)
                hasonly = al_at(opts, 2)
                allowed = (onlyset if al_truthy(hasonly) else expmap)
                qallowed = (expmap if (alias is None) else allowed)
                apfx = (tname if (alias is None) else alias)
                aprev = aliases.get(apfx)
                if ((not (aprev is None)) and (not al_equal(al_at(aprev, 0), tname))):
                    return xae_raise(("Module error: duplicate import alias " + apfx))
                else:
                    naliases = map_put(aliases, apfx, [tname, qallowed, expmap])
                    if (alias is None):
                        nunqual = xae_mod_bind_unqual_keys(map_keys(allowed), tname, curmod, localdefs, unqual, al_at(mrec, 4))
                        return cons(nunqual, naliases)
                    else:
                        return cons(unqual, naliases)

# Checks whether a symbol is both exported and declared as a struct/data type by a given module.
def xae_mod_is_exported_type_p(tmod: str, nm: str, modmap: dict[str, list[Any]]) -> bool:
    mrec = modmap.get(tmod)
    if (mrec is None):
        return None
    else:
        return (al_bool((nm in al_at(mrec, 0))) and al_bool((nm in al_at(mrec, 2))))

# Checks whether an unqualified name resolves to a local or imported nullary ADT variant constructor.
def xae_mod_is_adt_ctor_p(nm, unqual, env):
    curmod = al_at(env, 0)
    adtset = al_at(env, 3)
    modmap = al_at(env, 6)
    if ((not (curmod is None)) and al_eq(adtset.get(nm), sym("nullary"))):
        return True
    else:
        uhit = unqual.get(nm)
        if (uhit is None):
            return None
        else:
            mrec = modmap.get(head(uhit))
            if (mrec is None):
                return None
            else:
                return (al_bool((nm in al_at(mrec, 0))) and al_eq((al_at(mrec, 3)).get(nm), sym("nullary")))

# Qualifies a free symbol reference using lexical shadowing, alias/module lookup, and export visibility rules.
def xae_mod_rw_sym(s, lex, istype, env):
    if (not symbolp(s)):
        return s
    else:
        nm = string_downcase(str(s))
        if (al_equal(nm, "/") or al_equal(nm, "fx/") or al_equal(nm, "f64/") or (nm in lex)):
            return s
        else:
            curmod = al_at(env, 0)
            defmap = al_at(env, 1)
            typmap = al_at(env, 2)
            unqual = al_at(env, 4)
            aliases = al_at(env, 5)
            modmap = al_at(env, 6)
            sl = xae_mod_last_slash(nm, 0, -1)
            if (sl >= 0):
                pfx = al_sub(nm, 0, sl)
                mem = al_sub(nm, al_wrap((sl + 1)), al_len(nm))
                if (al_num_eq(al_len(pfx), 0) or al_num_eq(al_len(mem), 0)):
                    return xae_raise(("Module error: invalid qualified symbol " + nm))
                else:
                    ahit = aliases.get(pfx)
                    if (ahit is None):
                        mrec = modmap.get(pfx)
                        if (mrec is None):
                            return xae_raise(("Module error: undefined alias " + pfx + " in " + nm))
                        elif (not (mem in al_at(mrec, 0))):
                            return xae_raise(("Module error: symbol " + mem + " is not exported by module " + pfx))
                        else:
                            return xae_raise(("Module error: module " + pfx + " is not imported for " + nm))
                    else:
                        tm = al_at(ahit, 0)
                        if (not (mem in al_at(ahit, 2))):
                            return xae_raise(("Module error: symbol " + mem + " is not exported by module " + tm))
                        elif (not (mem in al_at(ahit, 1))):
                            return xae_raise(("Module error: symbol " + mem + " is not imported from module " + tm))
                        else:
                            return string_to_symbol((tm + "/" + mem))
            elif al_truthy(istype):
                if ((not (curmod is None)) and (nm in typmap)):
                    return string_to_symbol((curmod + "/" + nm))
                else:
                    uhit = unqual.get(nm)
                    if ((not (uhit is None)) and al_truthy(xae_mod_is_exported_type_p(head(uhit), nm, modmap))):
                        return string_to_symbol(tail(uhit))
                    else:
                        return s
            elif ((not (curmod is None)) and (nm in defmap)):
                return string_to_symbol((curmod + "/" + nm))
            else:
                uhit = unqual.get(nm)
                if (not (uhit is None)):
                    return string_to_symbol(tail(uhit))
                else:
                    return s

# Reads the active function type-parameter set stored on slot 11 of a module rewrite env, or an empty map.
def xae_mod_env_tpset(env: list[Any]) -> XaeStrSet:
    return al_vec_get_or(env, 11, {})

# Returns a copy of a module rewrite env with its active function type-parameter set replaced on slot 11.
def xae_mod_env_with_tpset(env: list[Any], tpset: XaeStrSet) -> list[Any]:
    return [
        al_at(env, 0),
        al_at(env, 1),
        al_at(env, 2),
        al_at(env, 3),
        al_at(env, 4),
        al_at(env, 5),
        al_at(env, 6),
        al_at(env, 7),
        al_at(env, 8),
        al_at(env, 9),
        al_at(env, 10),
        tpset
    ]

# Qualifies user-defined struct/data/alias type names inside a type expression while leaving ! types and generics intact.
def xae_mod_rw_type(texpr, tpset, env):
    if (texpr is None):
        return None
    elif symbolp(texpr):
        s = str(texpr)
        if ((al_len(s) > 0) and al_num_eq(al_at(s, 0), 33)):
            return texpr
        else:
            return xae_mod_rw_sym(texpr, tpset, True, env)
    elif (pairp(texpr) and (xae_proper_list_len_loop(texpr, 0) >= 0)):
        return xae_mod_rw_type_list(texpr, tpset, env, None)
    else:
        return texpr

# Maps xae-mod-rw-type across argument type expressions inside a compound type form.
def xae_mod_rw_type_list(xs, tpset, env, acc):
    if (xs is None):
        return reverse(acc)
    else:
        return xae_mod_rw_type_list(tail(xs), tpset, env, cons(xae_mod_rw_type(head(xs), tpset, env), acc))

# Rewrites pattern constructor heads/nullary ADT variants to qualified names while collecting pattern-bound variables
# (a bare top-level else clause head binds nothing; an else nested in a pattern is a variable, like the compiler).
def xae_mod_pat_eval(pat, headp, env, pvars):
    if (symbolp(pat) and (not (pat is None)) and al_equal(string_downcase(str(pat)), "else")):
        return cons(pat, pvars)
    else:
        return xae_mod_subpat_eval(pat, headp, env, pvars)

# Rewrites one (sub-)pattern for xae-mod-pat-eval, collecting every bound variable (else included).
def xae_mod_subpat_eval(pat, headp, env, pvars):
    if ((pat is None) or al_eq(pat, True) or numberp(pat) or stringp(pat)):
        return cons(pat, pvars)
    elif symbolp(pat):
        sn = string_downcase(str(pat))
        if (al_equal(sn, "_") or al_equal(sn, "nil") or al_equal(sn, "t")):
            return cons(pat, pvars)
        elif al_truthy(headp):
            return cons(xae_mod_rw_sym(pat, {}, None, env), pvars)
        elif ((xae_mod_last_slash(sn, 0, -1) >= 0) or
            al_truthy(xae_mod_is_adt_ctor_p(sn, al_at(env, 4), env))):
            return cons(xae_mod_rw_sym(pat, {}, None, env), pvars)
        else:
            return cons(pat, map_put(pvars, sn, True))
    elif (not pairp(pat)):
        return cons(pat, pvars)
    else:
        hd = head(pat)
        if (not symbolp(hd)):
            return cons(pat, pvars)
        else:
            hn = string_downcase(str(hd))
            if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                return cons(pat, pvars)
            elif (not al_truthy(xae_proper_list_p(tail(pat)))):
                return xae_raise(("match: invalid or pattern" if al_equal(hn, "or") else "match: invalid pattern list"))
            else:
                nhd = (
                    hd
                    if (al_equal(hn, "cons") or al_equal(hn, "vec") or al_equal(hn, "list") or al_equal(hn, "or"))
                    else xae_mod_rw_sym(hd, {}, None, env)
                )
                res = xae_mod_pat_list(tail(pat), env, pvars, None)
                return cons(cons(nhd, head(res)), tail(res))

# Rewrites a list of sub-patterns left-to-right, threading accumulated pattern variable bindings.
def xae_mod_pat_list(xs, env, pvars, acc):
    if (xs is None):
        return cons(reverse(acc), pvars)
    else:
        r1 = xae_mod_subpat_eval(head(xs), None, env, pvars)
        return xae_mod_pat_list(tail(xs), env, tail(r1), cons(head(r1), acc))

# Adds parameter or binding variable names (bare or typed pairs) into a lexical shadowing map.
def xae_mod_add_syms_lex(xs: list[Any], lex: XaeStrSet) -> XaeStrSet:
    if (xs is None):
        return lex
    else:
        x = head(xs)
        s = (head(x) if pairp(x) else x)
        nlex = (map_put(lex, string_downcase(str(s)), True) if symbolp(s) else lex)
        return xae_mod_add_syms_lex(tail(xs), nlex)

# Rewrites the optional type annotation on a let/let* binding LHS without renaming the bound variable.
def xae_mod_rw_bnd_pair(b, lex, env):
    if pairp(b):
        lhs = head(b)
        if pairp(lhs):
            return [head(lhs), xae_mod_rw_type(head(tail(lhs)), xae_mod_env_tpset(env), env)]
        else:
            return lhs
    else:
        return b

# Extracts the variable symbols from a reversed list of rewritten let binding pairs.
def xae_mod_rw_bnd_names(rbnds, acc):
    if (rbnds is None):
        return reverse(acc)
    else:
        lhs = head(head(rbnds))
        s = (head(lhs) if pairp(lhs) else lhs)
        return xae_mod_rw_bnd_names(tail(rbnds), cons(s, acc))

# Rewrites let/par-let/let* binding initializers and returns rewritten bindings plus the extended lexical map.
def xae_mod_rw_let_bnds(bnds, lex, baselex, isstar, env, acc):
    if (bnds is None):
        rbnds = reverse(acc)
        return cons(
            rbnds,
            (lex if al_truthy(isstar) else xae_mod_add_syms_lex(xae_mod_rw_bnd_names(rbnds, None), baselex))
        )
    else:
        b = head(bnds)
        nlhs = xae_mod_rw_bnd_pair(b, lex, env)
        nrhs = xae_mod_rw_expr(head(tail(b)), lex, env)
        vname = string_downcase(str((head(nlhs) if pairp(nlhs) else nlhs)))
        nlex = (map_put(lex, vname, True) if al_truthy(isstar) else lex)
        return xae_mod_rw_let_bnds(tail(bnds), nlex, baselex, isstar, env, cons([nlhs, nrhs], acc))

# Rewrites test and body expressions across every clause of a cond form.
def xae_mod_rw_cond_cls(cls, lex, env, acc):
    if (cls is None):
        return reverse(acc)
    else:
        return xae_mod_rw_cond_cls(tail(cls), lex, env, cons(xae_mod_rw_exprs(head(cls), lex, env), acc))

# Rewrites case clause bodies while leaving literal datum keys untouched.
def xae_mod_rw_case_cls(cls, lex, env, acc):
    if (cls is None):
        return reverse(acc)
    else:
        cl = head(cls)
        return xae_mod_rw_case_cls(tail(cls), lex, env, cons(cons(head(cl), xae_mod_rw_exprs(tail(cl), lex, env)), acc))

# Rewrites match and recv-match clauses (including :after timeouts) with per-arm pattern-bound lexical scopes.
def xae_mod_rw_match_cls(cls, isrecv, lex, env, acc):
    if (cls is None):
        return reverse(acc)
    else:
        cl = head(cls)
        if (al_truthy(isrecv) and
            pairp(head(cl)) and
            symbolp(head(head(cl))) and
            al_equal(string_downcase(str(head(head(cl)))), ":after")):
            a0 = head(cl)
            nt = xae_mod_rw_expr(head(tail(a0)), lex, env)
            nb = xae_mod_rw_exprs(tail(cl), lex, env)
            return xae_mod_rw_match_cls(tail(cls), isrecv, lex, env, cons(cons([sym(":after"), nt], nb), acc))
        else:
            pr = xae_mod_pat_eval(head(cl), None, env, lex)
            npat = head(pr)
            clex = tail(pr)
            nb = xae_mod_rw_exprs(tail(cl), clex, env)
            return xae_mod_rw_match_cls(tail(cls), isrecv, lex, env, cons(cons(npat, nb), acc))

# Extends lexical scope with function parameter names and rewrites parameter type/refinement expressions.
def xae_mod_rw_params(ps, lex, env):
    nlex = xae_mod_add_syms_lex(ps, lex)
    return cons(xae_mod_rw_params_loop(ps, nlex, env, None), nlex)

# Rewrites parameter type annotations and optional refinement predicates for each parameter entry.
def xae_mod_rw_params_loop(ps, lex, env, acc):
    if (ps is None):
        return reverse(acc)
    else:
        p = head(ps)
        if pairp(p):
            nt = xae_mod_rw_type(head(tail(p)), xae_mod_env_tpset(env), env)
            if (pairp(tail(p)) and pairp(tail(tail(p)))):
                np = xae_mod_rw_expr(nth(2, p), lex, env)
                return xae_mod_rw_params_loop(tail(ps), lex, env, cons([head(p), nt, np], acc))
            else:
                return xae_mod_rw_params_loop(tail(ps), lex, env, cons([head(p), nt], acc))
        else:
            return xae_mod_rw_params_loop(tail(ps), lex, env, cons(p, acc))

# ---- flow analysis: which quasiquote nodes / quoted symbols of a module's macros (and of the helper functions
# whose result reaches a macro result) can become part of an expansion ----
# fl is t when the value of the expression may reach the macro result (the default for anything the analysis does
# not positively know to be consumed as data). The only constructs that stop the flow are listed in
# xae-mfl-consume-p (comparisons, predicates, arithmetic, string builders), conditions of if/cond, case keys and
# the key/probe arguments of lookups (assoc/member/map-get/get). acc collects the nodes (pairs) that are
# templates and, as strings, the names of variables and functions that were seen in a flowing position (fv, the
# set of those names from the previous pass, makes let-bound variables and helper results flow: fixpoint).
# Identifies data-consuming primitives (comparisons, predicates, math, string builders) that halt template flow.
def xae_mfl_consume_p(hn):
    return (
        al_equal(hn, "equal") or
        (
            al_equal(hn, "eq") or
            (
                al_equal(hn, "null") or
                (
                    al_equal(hn, "not") or
                    (
                        al_equal(hn, "pairp") or
                        (
                            al_equal(hn, "symbolp") or
                            (
                                al_equal(hn, "numberp") or
                                (
                                    al_equal(hn, "stringp") or
                                    (
                                        al_equal(hn, "atom") or
                                        (
                                            al_equal(hn, "length") or
                                            (
                                                al_equal(hn, "len") or
                                                (
                                                    al_equal(hn, "has") or
                                                    (
                                                        al_equal(hn, "map-has") or
                                                        (
                                                            al_equal(hn, "str") or
                                                            (
                                                                al_equal(hn, "cat") or
                                                                (
                                                                    al_equal(hn, "format-sexp") or
                                                                    (
                                                                        al_equal(hn, "error") or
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
                                                                                                                    al_equal(hn, "fx=") or
                                                                                                                    (
                                                                                                                        al_equal(hn, "fx<") or
                                                                                                                        (
                                                                                                                            al_equal(hn, "fx>") or
                                                                                                                            (al_equal(hn, "fx<=") or (al_equal(hn, "fx>=") or (al_equal(hn, "fx+") or al_equal(hn, "fx-"))))
                                                                                                                        )
                                                                                                                    )
                                                                                                                )
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# results are (parts of) their arguments: the arguments flow when the call's value does
def xae_mfl_derive_p(hn):
    return (
        al_equal(hn, "car") or
        (
            al_equal(hn, "cdr") or
            (
                al_equal(hn, "cadr") or
                (
                    al_equal(hn, "cddr") or
                    (
                        al_equal(hn, "caar") or
                        (
                            al_equal(hn, "nth") or
                            (
                                al_equal(hn, "first") or
                                (
                                    al_equal(hn, "second") or
                                    (al_equal(hn, "third") or (al_equal(hn, "rest") or al_equal(hn, "last")))
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Recognizes lookup primitives (assoc, member, map-get, get) whose quoted probe keys are data, not templates.
def xae_mfl_lookup_p(hn):
    return (
        al_equal(hn, "assoc") or
        (al_equal(hn, "member") or (al_equal(hn, "map-get") or al_equal(hn, "get")))
    )

# Pointer-identity membership test used to recognize flow-tagged AST template nodes without structural equality.
def xae_mfl_memq[A](x: A, xs: list[A]) -> bool:
    if (xs is None):
        return None
    elif al_eq(x, head(xs)):
        return True
    else:
        return xae_mfl_memq(x, tail(xs))

# Checks whether a symbol's lowercase name is in the set of flowing variable/helper names.
def xae_mfl_name_in_p(v, fv):
    return (
        symbolp(v) and
        (al_bool((not (v is None))) and al_bool((not (fv.get(string_downcase(str(v))) is None))))
    )

# Checks whether any variable in a bind/mv-let target list is in the flowing-names set.
def xae_mfl_names_in_p(vs, fv):
    if (pairp(vs) is None):
        return None
    elif al_truthy(xae_mfl_name_in_p(head(vs), fv)):
        return True
    else:
        return xae_mfl_names_in_p(tail(vs), fv)

# Recognizes (quote ...) AST nodes during macro template flow analysis.
def xae_mfl_quote_form_p(x):
    return (
        pairp(x) and
        (symbolp(head(x)) and (al_equal(string_downcase(str(head(x))), "quote") and pairp(tail(x))))
    )

# Recognizes quoted def/defun/def-/defun-local/defmacro keywords so emitted definition names stay use-site local.
def xae_mfl_definer_quote_p(x):
    return (
        (
            (
                lambda s:
                    (
                        al_equal(s, "def") or
                        (
                            al_equal(s, "defun") or
                            (al_equal(s, "def-") or (al_equal(s, "defun-local") or al_equal(s, "defmacro")))
                        )
                    )
            )(string_downcase(str(nth(1, x))))
            if symbolp(nth(1, x))
            else None
        )
        if al_truthy(xae_mfl_quote_form_p(x))
        else None
    )

# Mutual-recursion helper dispatching sub-expression flow analysis to xae-mfl-expr.
def xae_mfl_sub(e, fl, fv, acc):
    return xae_mfl_expr(e, fl, fv, acc)

# Runs flow analysis across every expression in a list with a uniform flowing flag.
def xae_mfl_list(xs, fl, fv, acc):
    if pairp(xs):
        return xae_mfl_list(tail(xs), fl, fv, xae_mfl_sub(head(xs), fl, fv, acc))
    else:
        return acc

# lookup arguments: quoted probes are only compared, the other arguments (the table) flow with the call
# a table that is itself computed (a call) and probed with a quoted key is data: its quoted keys must keep matching the
# plain probe, so it is not a template and the helpers building it keep their run-time values
# Recognizes non-quote call expressions when detecting computed lookup tables probed by quoted keys.
def xae_mfl_call_form_p(x):
    return (pairp(x) and (symbolp(head(x)) and al_bool((not al_truthy(xae_mfl_quote_form_p(x))))))

# Checks whether any argument to a lookup call is a quoted probe literal.
def xae_mfl_any_quote_p(xs):
    if (not pairp(xs)):
        return None
    elif al_truthy(xae_mfl_quote_form_p(head(xs))):
        return True
    else:
        return xae_mfl_any_quote_p(tail(xs))

# Analyzes lookup arguments so quoted probes and computed tables probed by quoted keys do not flow as templates.
def xae_mfl_lookup_args_in(xs, fl, qp, fv, acc):
    if pairp(xs):
        return xae_mfl_lookup_args_in(tail(xs), fl, qp, fv, xae_mfl_sub(head(xs), (
            (
                al_bool((not al_truthy(xae_mfl_quote_form_p(head(xs))))) and
                al_bool((not (al_truthy(qp) and al_truthy(xae_mfl_call_form_p(head(xs))))))
            )
            if al_truthy(fl)
            else None
        ), fv, acc))
    else:
        return acc

# Entry wrapper analyzing assoc/member/map-get/get arguments for data-vs-template flow.
def xae_mfl_lookup_args(xs, fl, fv, acc):
    return xae_mfl_lookup_args_in(xs, fl, xae_mfl_any_quote_p(xs), fv, acc)

# (list 'def 'name ...) builds a definition: the quoted name belongs to the use site
def xae_mfl_list_args(xs, fv, acc):
    if (pairp(xs) and al_truthy(xae_mfl_definer_quote_p(head(xs))) and pairp(tail(xs))):
        return xae_mfl_list(tail(tail(xs)), True, fv, xae_mfl_sub(nth(1, xs), al_bool((not al_truthy(xae_mfl_quote_form_p(nth(1, xs))))), fv, acc))
    else:
        return xae_mfl_list(xs, True, fv, acc)

# Iterative quasiquote walker that propagates flow into depth-0 unquote holes except under quoted holes ',x.
def xae_mfl_qq_loop(stk, fl, fv, acc):
    if (stk is None):
        return acc
    else:
        top = head(stk)
        q = head(top)
        depth = tail(top)
        rem = tail(stk)
        if (pairp(q) is None):
            return xae_mfl_qq_loop(rem, fl, fv, acc)
        else:
            hd = head(q)
            tl = tail(q)
            if (symbolp(hd) and
                (al_equal(string_downcase(str(hd)), "unquote") or
                    al_equal(string_downcase(str(hd)), "unquote-splicing")) and
                pairp(tl) and
                (tail(tl) is None)):
                if al_equal(depth, 0):
                    return xae_mfl_qq_loop(rem, fl, fv, xae_mfl_sub(head(tl), fl, fv, acc))
                else:
                    return xae_mfl_qq_loop(cons(cons(head(tl), (depth - 1)), rem), fl, fv, acc)
            elif (symbolp(hd) and
                al_equal(string_downcase(str(hd)), "quasiquote") and
                pairp(tl) and
                (tail(tl) is None)):
                return xae_mfl_qq_loop(cons(cons(head(tl), (depth + 1)), rem), fl, fv, acc)
            elif (symbolp(hd) and
                al_equal(string_downcase(str(hd)), "quote") and
                al_equal(depth, 0) and
                pairp(tl) and
                (tail(tl) is None) and
                al_truthy(xae_mtp_hole_p(head(tl)))):
                return xae_mfl_qq_loop(rem, fl, fv, xae_mfl_sub(nth(1, head(tl)), None, fv, acc))
            else:
                return xae_mfl_qq_loop(cons(cons(hd, depth), cons(cons(tl, depth), rem)), fl, fv, acc)

# Analyzes cond clauses treating tests as non-flowing conditions and trailing bodies as flowing with the cond.
def xae_mfl_clauses(cls, fl, fv, acc):
    if (pairp(cls) is None):
        return acc
    else:
        cl = head(cls)
        return xae_mfl_clauses(tail(cls), fl, fv, (acc if (pairp(cl) is None) else (xae_mfl_sub(head(cl), fl, fv, acc) if (pairp(tail(cl)) is None) else xae_mfl_list(tail(cl), fl, fv, xae_mfl_sub(head(cl), None, fv, acc)))))

# Analyzes case/match/recv-match arm bodies while ignoring pattern/key heads.
def xae_mfl_body_clauses(cls, fl, fv, acc):
    if (pairp(cls) is None):
        return acc
    else:
        cl = head(cls)
        return xae_mfl_body_clauses(tail(cls), fl, fv, (xae_mfl_list(tail(cl), fl, fv, acc) if pairp(cl) else acc))

# Propagates flow to a let binding's initializer only if the bound variable itself is in the flowing-names set.
def xae_mfl_let_bnds(bnds, fv, acc):
    if (pairp(bnds) is None):
        return acc
    else:
        b = head(bnds)
        return xae_mfl_let_bnds(tail(bnds), fv, (
            xae_mfl_sub(nth(1, b), xae_mfl_name_in_p((head(head(b)) if pairp(head(b)) else head(b)), fv), fv, acc)
            if (pairp(b) and pairp(tail(b)))
            else acc
        ))

# Records flowing call nodes/callee names and routes argument flow according to consume/derive/lookup/list rules.
def xae_mfl_call(e, hd, hn, tl, fl, fv, acc):
    acc1 = (cons(e, cons(hn, acc)) if (al_truthy(fl) and (not (hd is None))) else acc)
    if al_truthy(xae_mfl_consume_p(hn)):
        return xae_mfl_list(tl, None, fv, acc1)
    elif al_truthy(xae_mfl_derive_p(hn)):
        return xae_mfl_list(tl, fl, fv, acc1)
    elif al_truthy(xae_mfl_lookup_p(hn)):
        return xae_mfl_lookup_args(tl, fl, fv, acc1)
    elif (al_equal(hn, "map-get-or") or al_equal(hn, "get-or")):
        if (pairp(tl) and pairp(tail(tl))):
            acc2 = xae_mfl_lookup_args([head(tl), head(tail(tl))], fl, fv, acc1)
            return xae_mfl_list(tail(tail(tl)), fl, fv, acc2)
        else:
            return xae_mfl_list(tl, fl, fv, acc1)
    elif al_equal(hn, "list"):
        return xae_mfl_list_args(tl, fv, acc1)
    else:
        return xae_mfl_list(tl, True, fv, acc1)

# Core flow-analysis visitor collecting quasiquote/quoted-symbol template nodes and flowing variable/helper names.
def xae_mfl_expr(e, fl, fv, acc):
    if symbolp(e):
        if (al_truthy(fl) and (not (e is None))):
            return cons(string_downcase(str(e)), acc)
        else:
            return acc
    elif (pairp(e) is None):
        return acc
    else:
        hd = head(e)
        tl = tail(e)
        if (symbolp(hd) is None):
            return xae_mfl_list(e, True, fv, acc)
        else:
            hn = string_downcase(str(hd))
            if al_equal(hn, "__xa_vec_lit"):
                return acc
            elif al_equal(hn, "quote"):
                if (al_truthy(fl) and pairp(tl) and symbolp(head(tl)) and (not (head(tl) is None))):
                    return cons(e, acc)
                else:
                    return acc
            elif al_equal(hn, "quasiquote"):
                if (pairp(tl) and (tail(tl) is None)):
                    return xae_mfl_qq_loop([cons(head(tl), 0)], fl, fv, (cons(e, acc) if al_truthy(fl) else acc))
                else:
                    return acc
            elif al_equal(hn, "if"):
                if pairp(tl):
                    return xae_mfl_list(tail(tl), fl, fv, xae_mfl_sub(head(tl), None, fv, acc))
                else:
                    return acc
            elif al_equal(hn, "cond"):
                return xae_mfl_clauses(tl, fl, fv, acc)
            elif (al_equal(hn, "let") or al_equal(hn, "let*") or al_equal(hn, "par-let")):
                if pairp(tl):
                    return xae_mfl_list(tail(tl), fl, fv, xae_mfl_let_bnds(head(tl), fv, acc))
                else:
                    return acc
            elif (al_equal(hn, "bind") or al_equal(hn, "mv-let")):
                if (pairp(tl) and pairp(tail(tl))):
                    return xae_mfl_list(tail(tail(tl)), fl, fv, xae_mfl_sub(nth(1, tl), xae_mfl_names_in_p(head(tl), fv), fv, acc))
                else:
                    return acc
            elif al_equal(hn, "lambda"):
                if pairp(tl):
                    return xae_mfl_list(tail(tl), fl, fv, acc)
                else:
                    return acc
            elif al_equal(hn, "case"):
                if pairp(tl):
                    return xae_mfl_body_clauses(tail(tl), fl, fv, xae_mfl_sub(head(tl), None, fv, acc))
                else:
                    return acc
            elif al_equal(hn, "match"):
                if pairp(tl):
                    return xae_mfl_body_clauses(tail(tl), fl, fv, xae_mfl_sub(head(tl), True, fv, acc))
                else:
                    return acc
            elif al_equal(hn, "recv-match"):
                return xae_mfl_body_clauses(tl, fl, fv, acc)
            elif (al_equal(hn, "and") or
                al_equal(hn, "or") or
                al_equal(hn, "progn") or
                al_equal(hn, "values") or
                al_equal(hn, "catch-return") or
                al_equal(hn, "return-val") or
                al_equal(hn, "with-arena") or
                al_equal(hn, "future") or
                al_equal(hn, "->>")):
                return xae_mfl_list(tl, fl, fv, acc)
            else:
                return xae_mfl_call(e, hd, hn, tl, fl, fv, acc)

# Analyzes a function/macro body so only the final tail expression flows into its return value.
def xae_mfl_body_loop(xs, fv, acc):
    if (pairp(xs) is None):
        return acc
    elif (pairp(tail(xs)) is None):
        return xae_mfl_sub(head(xs), True, fv, acc)
    else:
        return xae_mfl_body_loop(tail(xs), fv, xae_mfl_sub(head(xs), None, fv, acc))

# body forms of a (def name params [-> ret] [!caps] body...) form
def xae_mfl_def_body(f):
    after = tail(tail(tail(f)))
    hasret = (pairp(after) and (symbolp(head(after)) and al_equal(string_downcase(str(head(after))), "->")))
    after1 = (tail(tail(after)) if al_truthy(hasret) else after)
    hascap = (
        (
            al_or(
                xae_sym_bang_p(head(after1)),
                lambda: (xae_sym_bang_p(head(head(after1))) if pairp(head(after1)) else None)
            )
            if pairp(tail(after1))
            else None
        )
        if pairp(after1)
        else None
    )
    if al_truthy(hascap):
        return tail(after1)
    else:
        return after1

# the analysable functions of a module: (macro-p name body-forms); macros always return their body's value,
# helper functions only when some flowing position names them (name in fv)
def xae_mfl_specs(forms, acc):
    if (pairp(forms) is None):
        return reverse(acc)
    else:
        f = head(forms)
        return xae_mfl_specs(tail(forms), (
            (
                lambda hn:
                    (cons([True, "", tail(tail(tail(f)))], acc) if (al_equal(hn, "defmacro") and symbolp(nth(1, f))) else (cons([None, string_downcase(str(xae_def_hdr_name(nth(1, f)))), xae_mfl_def_body(f)], acc) if ((al_equal(hn, "def") or
                            al_equal(hn, "defun") or
                            al_equal(hn, "def-") or
                            al_equal(hn, "defun-local")) and
                        (not (xae_def_hdr_name(nth(1, f)) is None))) else acc))
            )(string_downcase(str(head(f))))
            if (pairp(f) and symbolp(head(f)) and pairp(tail(f)) and pairp(tail(tail(f))))
            else acc
        ))

# Checks whether a module defines at least one defmacro so hygiene flow analysis can be skipped otherwise.
def xae_mfl_has_macro_p(specs):
    if (specs is None):
        return None
    elif al_truthy(head(head(specs))):
        return True
    else:
        return xae_mfl_has_macro_p(tail(specs))

# Runs one flow-analysis pass over all module macros and any helper functions currently marked flowing.
def xae_mfl_pass(specs, fv, acc):
    if (specs is None):
        return acc
    else:
        sp = head(specs)
        return xae_mfl_pass(tail(specs), fv, (
            xae_mfl_body_loop(nth(2, sp), fv, acc)
            if (al_truthy(nth(0, sp)) or (not (fv.get(nth(1, sp)) is None)))
            else acc
        ))

# Adds newly discovered flowing variable and helper names into the fixpoint set fv.
def xae_mfl_grow(acc, fv):
    if (acc is None):
        return fv
    elif (stringp(head(acc)) and (fv.get(head(acc)) is None)):
        return xae_mfl_grow(tail(acc), map_put(fv, head(acc), True))
    else:
        return xae_mfl_grow(tail(acc), fv)

# Filters collected flow-analysis entries down to the pair AST nodes representing hygienic templates.
def xae_mfl_nodes(acc, out):
    if (acc is None):
        return out
    elif pairp(head(acc)):
        return xae_mfl_nodes(tail(acc), cons(head(acc), out))
    else:
        return xae_mfl_nodes(tail(acc), out)

# Iterates flow-analysis passes until the flowing-names set reaches a fixpoint, returning (fv . template-nodes).
def xae_mfl_fix(specs, fv):
    acc = xae_mfl_pass(specs, fv, None)
    nf = xae_mfl_grow(acc, fv)
    if al_eq(nf, fv):
        return cons(fv, xae_mfl_nodes(acc, None))
    else:
        return xae_mfl_fix(specs, nf)

# (flowing-names . template-nodes) of a module body (list of forms)
def xae_mfl_module(forms):
    specs = xae_mfl_specs(forms, None)
    if al_truthy(xae_mfl_has_macro_p(specs)):
        return xae_mfl_fix(specs, {})
    else:
        return cons({}, None)

# ---- scope-aware template walker ----
# Recognizes unary (unquote ...) and (unquote-splicing ...) holes inside a quasiquote template.
def xae_mtp_hole_p(x):
    return (
        (
            (
                (
                    (
                        lambda hn:
                            (al_equal(hn, "unquote") or al_equal(hn, "unquote-splicing"))
                    )(string_downcase(str(head(x))))
                    if (tail(tail(x)) is None)
                    else None
                )
                if pairp(tail(x))
                else None
            )
            if symbolp(head(x))
            else None
        )
        if pairp(x)
        else None
    )

# Rewrites the expression inside an unquote/unquote-splicing hole using the macro's own lexical scope.
def xae_mtp_hole(x, mlex, env):
    return [head(x), xae_mod_rw_expr(nth(1, x), mlex, env)]

# template data / unsupported shapes: nothing is renamed, only unquote holes are processed
def xae_mtp_opaque(f, mlex, env):
    return xae_mod_rw_qq(f, 0, mlex, env)

# Qualifies a free template symbol in the defining module, leaving unknown-prefix slash symbols untouched.
def xae_mtp_sym(s, sc, env):
    nm = string_downcase(str(s))
    sl = xae_mod_last_slash(nm, 0, -1)
    if ((sl >= 0) and ((sl <= 0) or ((al_at(env, 5)).get(al_sub(nm, 0, sl)) is None))):
        return s
    else:
        return xae_mod_rw_sym(s, sc, None, env)

# Records a template-introduced binder (skipping &rest and unquote holes) into the template lexical scope.
def xae_mtp_bind(x, sc):
    s = (head(x) if (pairp(x) and (xae_mtp_hole_p(x) is None)) else x)
    if (symbolp(s) and (not (s is None)) and (not al_equal(string_downcase(str(s)), "&rest"))):
        return map_put(sc, string_downcase(str(s)), True)
    else:
        return sc

# Reverses accumulated template elements onto a possibly dotted tail without losing improper-list shape.
def xae_mtp_rev_onto(acc, tail_2):
    if (acc is None):
        return tail_2
    else:
        return xae_mtp_rev_onto(tail(acc), cons(head(acc), tail_2))

# Mutual-recursion helper dispatching template sub-form rewriting to xae-mtp-expr.
def xae_mtp_sub(f, sc, mlex, env):
    return xae_mtp_expr(f, sc, mlex, env)

# Rewrites a sequence of template expressions while preserving dotted tails and tail unquote holes.
def xae_mtp_list_loop(xs, sc, mlex, env, acc):
    if (xs is None):
        return reverse(acc)
    elif (pairp(xs) is None):
        return xae_mtp_rev_onto(acc, xs)
    elif al_truthy(xae_mtp_hole_p(xs)):
        return xae_mtp_rev_onto(acc, xae_mtp_hole(xs, mlex, env))
    else:
        return xae_mtp_list_loop(tail(xs), sc, mlex, env, cons(xae_mtp_sub(head(xs), sc, mlex, env), acc))

# Rewrites a list of template sub-expressions under the current template and macro lexical scopes.
def xae_mtp_list(xs, sc, mlex, env):
    return xae_mtp_list_loop(xs, sc, mlex, env, None)

# names a (proper) parameter / variable list binds; nil when the shape is not a plain list of symbols,
# typed pairs (name type [default]) and unquote holes
def xae_mtp_params_ok(ps):
    if (ps is None):
        return True
    elif (pairp(ps) is None):
        return None
    elif al_truthy(xae_mtp_hole_p(ps)):
        return True
    else:
        p = head(ps)
        if (symbolp(p) or
            al_truthy(xae_mtp_hole_p(p)) or
            (pairp(p) and
                symbolp(head(p)) and
                pairp(tail(p)) and
                al_truthy(xae_proper_list_p(p)) and
                (xae_proper_list_len_loop(p, 0) <= 3))):
            return xae_mtp_params_ok(tail(ps))
        else:
            return None

# Maps xae-mtp-rw-type across compound type arguments inside a hygienic macro template.
def xae_mtp_rw_type_list(xs, mlex, env, acc):
    if (xs is None):
        return reverse(acc)
    else:
        return xae_mtp_rw_type_list(tail(xs), mlex, env, cons(xae_mtp_rw_type(head(xs), mlex, env), acc))

# Rewrites a type expression inside a macro template, honoring unquote holes and active generic tparams.
def xae_mtp_rw_type(texpr, mlex, env):
    if (texpr is None):
        return None
    elif al_truthy(xae_mtp_hole_p(texpr)):
        return xae_mtp_hole(texpr, mlex, env)
    elif symbolp(texpr):
        return xae_mod_rw_type(texpr, xae_mod_env_tpset(env), env)
    elif (pairp(texpr) and al_truthy(xae_proper_list_p(texpr))):
        return xae_mtp_rw_type_list(texpr, mlex, env, None)
    else:
        return xae_mtp_opaque(texpr, mlex, env)

# Checks that every type parameter entry in a template generic def header is a non-nil symbol or unquote hole.
def xae_mtp_hdr_tps_ok(tps):
    if (tps is None):
        return True
    elif (pairp(tps) is None):
        return None
    elif ((symbolp(head(tps)) and (not (head(tps) is None))) or al_truthy(xae_mtp_hole_p(head(tps)))):
        return xae_mtp_hdr_tps_ok(tail(tps))
    else:
        return None

# Checks whether a template def header is a valid plain name, unquote hole, or generic (name tp1 ...) list.
def xae_mtp_hdr_ok(hdr):
    return (
        True
        if (symbolp(hdr) and (not (hdr is None)))
        else al_or(
            xae_mtp_hole_p(hdr),
            lambda: (
                (
                    (
                        (
                            xae_mtp_hdr_tps_ok(tail(hdr))
                            if al_truthy((True if (symbolp(head(hdr)) and (not (head(hdr) is None))) else xae_mtp_hole_p(head(hdr))))
                            else None
                        )
                        if pairp(tail(hdr))
                        else None
                    )
                    if al_truthy(xae_proper_list_p(hdr))
                    else None
                )
                if pairp(hdr)
                else None
            )
        )
    )

# Collects literal type-parameter names from a template generic def header into a tpset map.
def xae_mtp_hdr_tpset(tps, acc: XaeStrSet) -> XaeStrSet:
    if (pairp(tps) is None):
        return acc
    elif (symbolp(head(tps)) and (not (head(tps) is None))):
        return xae_mtp_hdr_tpset(tail(tps), map_put(acc, string_downcase(str(head(tps))), True))
    else:
        return xae_mtp_hdr_tpset(tail(tps), acc)

# Rewrites unquote holes inside a generic template def header while leaving literal name and tparams intact.
def xae_mtp_rw_hdr_list(xs, mlex, env, acc):
    if (xs is None):
        return reverse(acc)
    else:
        x = head(xs)
        return xae_mtp_rw_hdr_list(tail(xs), mlex, env, cons((xae_mtp_hole(x, mlex, env) if al_truthy(xae_mtp_hole_p(x)) else x), acc))

# Rewrites a plain or generic template def header, processing only unquote holes.
def xae_mtp_rw_hdr(hdr, mlex, env):
    if al_truthy(xae_mtp_hole_p(hdr)):
        return xae_mtp_hole(hdr, mlex, env)
    elif pairp(hdr):
        return xae_mtp_rw_hdr_list(hdr, mlex, env, None)
    else:
        return hdr

# Rewrites a template def's -> return type or (T pred) refinement hygienically under the def's tpset and scope.
def xae_mtp_rw_ret(rawret, sc, mlex, env):
    if al_truthy(xae_mtp_hole_p(rawret)):
        return xae_mtp_hole(rawret, mlex, env)
    else:
        typs = xae_mod_all_types_map(env)
        aliases = al_at(env, 5)
        modmap = al_at(env, 6)
        tpset = xae_mod_env_tpset(env)
        if (pairp(rawret) and al_num_eq(xae_proper_list_len_loop(rawret, 0), 2)):
            t0 = head(rawret)
            p0 = head(tail(rawret))
            res_tp = al_bool(("result" in tpset))
            has_res = (xae_ret_mentions_result_p(p0) if (not al_truthy(res_tp)) else None)
            if al_truthy(xae_mtp_hole_p(p0)):
                return xae_mtp_rw_type(rawret, mlex, env)
            elif ((not al_truthy(res_tp)) and al_eq(p0, sym("result"))):
                return [xae_mtp_rw_type(t0, mlex, env), xae_mtp_sub(p0, sc, mlex, env)]
            elif (not pairp(p0)):
                return xae_mtp_rw_type(rawret, mlex, env)
            elif (symbolp(t0) and (not (t0 is None))):
                ts = string_downcase(str(t0))
                if (al_equal(ts, "values") or
                    al_equal(ts, "fn") or
                    al_equal(ts, "function") or
                    al_equal(ts, "struct")):
                    return xae_mtp_rw_type(rawret, mlex, env)
                elif (al_equal(ts, "list") or
                    al_equal(ts, "vec") or
                    al_equal(ts, "pvec") or
                    al_equal(ts, "!vec") or
                    al_equal(ts, "map") or
                    al_equal(ts, "!map") or
                    al_equal(ts, "pair")):
                    if (al_truthy(has_res) or al_truthy(xae_ret_pred_head_p(p0))):
                        return [xae_mtp_rw_type(t0, mlex, env), xae_mtp_sub(p0, sc, mlex, env)]
                    else:
                        return xae_mtp_rw_type(rawret, mlex, env)
                else:
                    ar = xae_mod_lookup_type_arity(ts, typs, aliases, modmap)
                    if ((not (ar is None)) and (ar > 0)):
                        if (al_num_eq(ar, 1) and
                            (not al_truthy(has_res)) and
                            al_truthy(xae_mod_type_expr_p(p0, typs, aliases, modmap, tpset))):
                            return xae_mtp_rw_type(rawret, mlex, env)
                        elif al_truthy(has_res):
                            return [xae_mtp_rw_type(t0, mlex, env), xae_mtp_sub(p0, sc, mlex, env)]
                        else:
                            return xae_mtp_rw_type(rawret, mlex, env)
                    elif al_truthy(xae_mod_type_expr_p(rawret, typs, aliases, modmap, tpset)):
                        return xae_mtp_rw_type(rawret, mlex, env)
                    else:
                        return [xae_mtp_rw_type(t0, mlex, env), xae_mtp_sub(p0, sc, mlex, env)]
            else:
                return [xae_mtp_rw_type(t0, mlex, env), xae_mtp_sub(p0, sc, mlex, env)]
        else:
            return xae_mtp_rw_type(rawret, mlex, env)

# Collects literal parameter names before rewriting refinements, leaving unquote holes opaque.
def xae_mtp_params_scope(ps, sc):
    if ((pairp(ps) is None) or al_truthy(xae_mtp_hole_p(ps))):
        return sc
    else:
        return xae_mtp_params_scope(tail(ps), xae_mtp_bind(head(ps), sc))

# Rewrites template parameter types, in-scope refinements, and unquote holes.
def xae_mtp_params_loop(ps, sc, mlex, env, acc):
    if (ps is None):
        return reverse(acc)
    elif (pairp(ps) is None):
        return xae_mtp_rev_onto(acc, ps)
    elif al_truthy(xae_mtp_hole_p(ps)):
        return xae_mtp_rev_onto(acc, xae_mtp_hole(ps, mlex, env))
    else:
        p = head(ps)
        return xae_mtp_params_loop(tail(ps), sc, mlex, env, cons(
            (xae_mtp_hole(p, mlex, env) if al_truthy(xae_mtp_hole_p(p)) else ((
                [head(p), xae_mtp_rw_type(nth(1, p), mlex, env), xae_mtp_sub(nth(2, p), sc, mlex, env)]
                if pairp(tail(tail(p)))
                else [head(p), xae_mtp_rw_type(nth(1, p), mlex, env)]
            ) if pairp(p) else p)),
            acc
        ))

# Returns rewritten template parameters and their scope for the surrounding body and contracts.
def xae_mtp_params(ps, sc, mlex, env):
    psc = xae_mtp_params_scope(ps, sc)
    return cons(xae_mtp_params_loop(ps, psc, mlex, env, None), psc)

# Scope-aware template rewriter for (lambda params body...), falling back to opaque on non-standard shapes.
def xae_mtp_lambda(f, sc, mlex, env):
    if (pairp(tail(f)) and al_truthy(xae_mtp_params_ok(nth(1, f)))):
        pr = xae_mtp_params(nth(1, f), sc, mlex, env)
        return cons(head(f), cons(head(pr), xae_mtp_list(tail(tail(f)), tail(pr), mlex, env)))
    else:
        return xae_mtp_opaque(f, mlex, env)

# Rewrites leading requires/ensures/decreases clauses of a template def body, scoping result only inside ensures.
def xae_mtp_contracts_body(xs, sc, mlex, env, acc):
    if (xs is None):
        return reverse(acc)
    elif (pairp(xs) is None):
        return xae_mtp_rev_onto(acc, xs)
    elif al_truthy(xae_mtp_hole_p(xs)):
        return xae_mtp_rev_onto(acc, xae_mtp_hole(xs, mlex, env))
    else:
        f = head(xs)
        if al_truthy(xae_mtp_hole_p(f)):
            return xae_mtp_contracts_body(tail(xs), sc, mlex, env, cons(xae_mtp_hole(f, mlex, env), acc))
        elif ((not (tail(xs) is None)) and pairp(f) and symbolp(head(f))):
            hn = string_downcase(str(head(f)))
            if al_equal(hn, "ensures"):
                return xae_mtp_contracts_body(tail(xs), sc, mlex, env, cons(cons(head(f), xae_mtp_list(tail(f), map_put(sc, "result", True), mlex, env)), acc))
            elif (al_equal(hn, "requires") or al_equal(hn, "decreases")):
                return xae_mtp_contracts_body(tail(xs), sc, mlex, env, cons(cons(head(f), xae_mtp_list(tail(f), sc, mlex, env)), acc))
            else:
                return xae_mtp_list_loop(xs, sc, mlex, env, acc)
        else:
            return xae_mtp_list_loop(xs, sc, mlex, env, acc)

# (def name|(name tp1 ...) params [-> ret] [!caps] body...) emitted by a template: name/tparams belong to use site; params scope contracts/body (`result` only in return refinements and `ensures`).
def xae_mtp_def(f, sc, mlex, env):
    hdr = (nth(1, f) if pairp(tail(f)) else None)
    after = (tail(tail(tail(f))) if (pairp(tail(f)) and pairp(tail(tail(f)))) else None)
    isdm = al_equal(string_downcase(str(head(f))), "defmacro")
    if (pairp(tail(f)) and
        pairp(tail(tail(f))) and
        al_truthy(xae_mtp_hdr_ok(hdr)) and
        (symbolp(hdr) or al_truthy(xae_mtp_hole_p(hdr)) or (not al_truthy(isdm))) and
        al_truthy(xae_mtp_params_ok(nth(2, f)))):
        hasret = (
            al_bool((not al_truthy(isdm))) and
            (pairp(after) and (symbolp(head(after)) and al_equal(string_downcase(str(head(after))), "->")))
        )
        retok = (al_bool((not al_truthy(hasret))) or (pairp(tail(after)) and pairp(tail(tail(after)))))
        if (not al_truthy(retok)):
            return xae_mtp_opaque(f, mlex, env)
        else:
            tpset = (
                xae_mtp_hdr_tpset(tail(hdr), {})
                if (pairp(hdr) and (not al_truthy(xae_mtp_hole_p(hdr))))
                else {}
            )
            env1 = xae_mod_env_with_tpset(env, tpset)
            pr = xae_mtp_params(nth(2, f), sc, mlex, env1)
            bsc = tail(pr)
            nhdr = xae_mtp_rw_hdr(hdr, mlex, env)
            nret = (
                xae_mtp_rw_ret(head(tail(after)), map_put(bsc, "result", True), mlex, env1)
                if al_truthy(hasret)
                else None
            )
            after1 = (tail(tail(after)) if al_truthy(hasret) else after)
            hascap = (
                (
                    (
                        al_or(
                            xae_sym_bang_p(head(after1)),
                            lambda: (xae_sym_bang_p(head(head(after1))) if pairp(head(after1)) else None)
                        )
                        if pairp(tail(after1))
                        else None
                    )
                    if pairp(after1)
                    else None
                )
                if (not al_truthy(isdm))
                else None
            )
            rem = (tail(after1) if al_truthy(hascap) else after1)
            nbody = (
                xae_mtp_list(rem, bsc, mlex, env1)
                if al_truthy(isdm)
                else xae_mtp_contracts_body(rem, bsc, mlex, env1, None)
            )
            wcap = (cons(head(after1), nbody) if al_truthy(hascap) else nbody)
            nrest = (cons(head(after), cons(nret, wcap)) if al_truthy(hasret) else wcap)
            return cons(head(f), cons(nhdr, cons(head(pr), nrest)))
    else:
        return xae_mtp_opaque(f, mlex, env)

# Validates that a template let/let* binding list has standard symbol, hole, or (lhs init) entries.
def xae_mtp_bnds_ok(bnds):
    if (bnds is None):
        return True
    elif (pairp(bnds) is None):
        return None
    else:
        b = head(bnds)
        if ((symbolp(b) and (not (b is None))) or
            al_truthy(xae_mtp_hole_p(b)) or
            (pairp(b) and
                al_truthy(xae_proper_list_p(b)) and
                pairp(tail(b)) and
                (tail(tail(b)) is None) and
                (symbolp(head(b)) or
                    al_truthy(xae_mtp_hole_p(head(b))) or
                    (pairp(head(b)) and
                        symbolp(head(head(b))) and
                        pairp(tail(head(b))) and
                        (tail(tail(head(b))) is None))))):
            return xae_mtp_bnds_ok(tail(bnds))
        else:
            return None

# rewrite the inits of a let-style binding list; returns (rewritten-bindings . scope-for-body)
def xae_mtp_bnds_loop(bnds, sc, isstar, nsc, mlex, env, acc):
    if (pairp(bnds) is None):
        return cons(reverse(acc), nsc)
    else:
        b = head(bnds)
        if al_truthy(xae_mtp_hole_p(b)):
            return xae_mtp_bnds_loop(tail(bnds), sc, isstar, nsc, mlex, env, cons(xae_mtp_hole(b, mlex, env), acc))
        elif pairp(b):
            lhs = head(b)
            init = xae_mtp_sub(nth(1, b), (nsc if al_truthy(isstar) else sc), mlex, env)
            nlhs = (xae_mtp_hole(lhs, mlex, env) if al_truthy(xae_mtp_hole_p(lhs)) else ([head(lhs), xae_mtp_rw_type(nth(1, lhs), mlex, env)] if pairp(lhs) else lhs))
            return xae_mtp_bnds_loop(tail(bnds), sc, isstar, xae_mtp_bind(lhs, nsc), mlex, env, cons([nlhs, init], acc))
        else:
            return xae_mtp_bnds_loop(tail(bnds), sc, isstar, xae_mtp_bind(b, nsc), mlex, env, cons(b, acc))

# Scope-aware template rewriter for let/let*/par-let, propagating sequential vs parallel binder scopes.
def xae_mtp_let(f, sc, mlex, env):
    bnds = nth(1, f)
    if (pairp(tail(f)) is None):
        return xae_mtp_opaque(f, mlex, env)
    elif al_truthy(xae_mtp_hole_p(bnds)):
        return cons(head(f), cons(xae_mtp_hole(bnds, mlex, env), xae_mtp_list(tail(tail(f)), sc, mlex, env)))
    elif al_truthy(xae_mtp_bnds_ok(bnds)):
        isstar = al_equal(string_downcase(str(head(f))), "let*")
        br = xae_mtp_bnds_loop(bnds, sc, isstar, sc, mlex, env, None)
        return cons(head(f), cons(head(br), xae_mtp_list(tail(tail(f)), tail(br), mlex, env)))
    else:
        return xae_mtp_opaque(f, mlex, env)

# Scope-aware template rewriter for (bind/mv-let vars producer body...), scoping vars only over body.
def xae_mtp_bind_form(f, sc, mlex, env):
    if (pairp(tail(f)) and pairp(tail(tail(f))) and al_truthy(xae_mtp_params_ok(nth(1, f)))):
        pr = xae_mtp_params(nth(1, f), sc, mlex, env)
        return cons(
            head(f),
            cons(
                head(pr),
                cons(xae_mtp_sub(nth(2, f), sc, mlex, env), xae_mtp_list(tail(tail(tail(f))), tail(pr), mlex, env))
            )
        )
    else:
        return xae_mtp_opaque(f, mlex, env)

# Rewrites template cond clauses while preserving unquote holes and dotted tails.
def xae_mtp_cond_cls(cls, sc, mlex, env, acc):
    if (cls is None):
        return reverse(acc)
    elif (pairp(cls) is None):
        return xae_mtp_rev_onto(acc, cls)
    elif al_truthy(xae_mtp_hole_p(cls)):
        return xae_mtp_rev_onto(acc, xae_mtp_hole(cls, mlex, env))
    else:
        cl = head(cls)
        return xae_mtp_cond_cls(tail(cls), sc, mlex, env, cons(
            (
                xae_mtp_hole(cl, mlex, env)
                if al_truthy(xae_mtp_hole_p(cl))
                else xae_mtp_list(cl, sc, mlex, env)
            ),
            acc
        ))

# Rewrites template case clauses keeping datum keys opaque (holes only) and rewriting arm bodies.
def xae_mtp_case_cls(cls, sc, mlex, env, acc):
    if (cls is None):
        return reverse(acc)
    elif (pairp(cls) is None):
        return xae_mtp_rev_onto(acc, cls)
    elif al_truthy(xae_mtp_hole_p(cls)):
        return xae_mtp_rev_onto(acc, xae_mtp_hole(cls, mlex, env))
    else:
        cl = head(cls)
        return xae_mtp_case_cls(tail(cls), sc, mlex, env, cons(
            (xae_mtp_hole(cl, mlex, env) if al_truthy(xae_mtp_hole_p(cl)) else (cons(xae_mtp_opaque(head(cl), mlex, env), xae_mtp_list(tail(cl), sc, mlex, env)) if pairp(cl) else cl)),
            acc
        ))

# Iteratively detects whether a match pattern contains any unquote/unquote-splicing hole.
def xae_mtp_pat_has_hole(stk):
    if (stk is None):
        return None
    elif al_truthy(xae_mtp_hole_p(head(stk))):
        return True
    elif pairp(head(stk)):
        return xae_mtp_pat_has_hole(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))))
    else:
        return xae_mtp_pat_has_hole(tail(stk))

# variables an opaque (hole-carrying) pattern may bind: every symbol except list heads, quoted data, _ and t
def xae_mtp_pat_syms(stk, sc):
    if (stk is None):
        return sc
    elif symbolp(head(stk)):
        s = string_downcase(str(head(stk)))
        if ((head(stk) is None) or al_equal(s, "_") or al_equal(s, "t")):
            return xae_mtp_pat_syms(tail(stk), sc)
        else:
            return xae_mtp_pat_syms(tail(stk), map_put(sc, s, True))
    elif pairp(head(stk)):
        p = head(stk)
        if (symbolp(head(p)) and
            (al_equal(string_downcase(str(head(p))), "quote") or
                al_equal(string_downcase(str(head(p))), "__xa_vec_lit"))):
            return xae_mtp_pat_syms(tail(stk), sc)
        else:
            return xae_mtp_pat_syms(cons(
                (tail(p) if symbolp(head(p)) else head(p)),
                cons((None if symbolp(head(p)) else tail(p)), tail(stk))
            ), sc)
    else:
        return xae_mtp_pat_syms(tail(stk), sc)

# Rewrites template match/recv-match clauses (including :after and hole-carrying patterns) with per-arm scopes.
def xae_mtp_match_cls(cls, isrecv, sc, mlex, env, acc):
    if (cls is None):
        return reverse(acc)
    elif (pairp(cls) is None):
        return xae_mtp_rev_onto(acc, cls)
    elif al_truthy(xae_mtp_hole_p(cls)):
        return xae_mtp_rev_onto(acc, xae_mtp_hole(cls, mlex, env))
    else:
        cl = head(cls)
        return xae_mtp_match_cls(tail(cls), isrecv, sc, mlex, env, cons(
            (xae_mtp_hole(cl, mlex, env) if al_truthy(xae_mtp_hole_p(cl)) else (cl if (pairp(cl) is None) else (cons(
                [head(head(cl)), xae_mtp_sub(nth(1, head(cl)), sc, mlex, env)],
                xae_mtp_list(tail(cl), sc, mlex, env)
            ) if (al_truthy(isrecv) and
                pairp(head(cl)) and
                symbolp(head(head(cl))) and
                al_equal(string_downcase(str(head(head(cl)))), ":after") and
                pairp(tail(head(cl)))) else (cons(
                xae_mtp_opaque(head(cl), mlex, env),
                xae_mtp_list(tail(cl), xae_mtp_pat_syms([head(cl)], sc), mlex, env)
            ) if al_truthy(xae_mtp_pat_has_hole([head(cl)])) else (
                lambda pr:
                    cons(head(pr), xae_mtp_list(tail(cl), tail(pr), mlex, env))
            )(xae_mod_pat_eval(head(cl), None, env, sc)))))),
            acc
        ))

# Qualifies a macro-template call head, rewriting unshadowed control/effectful builtins to unshadowable __xa_b_* aliases.
def xae_mtp_call_head(s, sc, env):
    r = xae_mtp_sym(s, sc, env)
    if (symbolp(r) and al_eq(r, s) and (not (s is None))):
        nm = string_downcase(str(s))
        if ((al_bool((nm in sc)) is None) and al_truthy(xae_mtp_shielded_bi_p(nm))):
            return string_to_symbol(("__xa_b_" + nm))
        else:
            return r
    else:
        return r

# Main scope-aware quasiquote template rewriter qualifying free module symbols without capturing template binders.
def xae_mtp_expr(f, sc, mlex, env):
    if vecp(f):
        return xae_mtp_opaque(f, mlex, env)
    elif (pairp(f) is None):
        if (symbolp(f) and (not (f is None))):
            return xae_mtp_sym(f, sc, env)
        else:
            return f
    elif al_truthy(xae_mtp_hole_p(f)):
        return xae_mtp_hole(f, mlex, env)
    elif (xae_proper_list_p(f) is None):
        return xae_mtp_opaque(f, mlex, env)
    elif (symbolp(head(f)) is None):
        return xae_mtp_list(f, sc, mlex, env)
    else:
        hn = string_downcase(str(head(f)))
        if (al_equal(hn, "quote") or
            al_equal(hn, "__xa_vec_lit") or
            al_equal(hn, "quasiquote") or
            al_equal(hn, "unquote") or
            al_equal(hn, "unquote-splicing") or
            al_equal(hn, "struct") or
            al_equal(hn, "defstruct") or
            al_equal(hn, "data") or
            al_equal(hn, "type") or
            al_equal(hn, "module") or
            al_equal(hn, "import") or
            al_equal(hn, "export")):
            return xae_mtp_opaque(f, mlex, env)
        elif (al_equal(hn, "let") or al_equal(hn, "let*") or al_equal(hn, "par-let")):
            return xae_mtp_let(f, sc, mlex, env)
        elif al_equal(hn, "lambda"):
            return xae_mtp_lambda(f, sc, mlex, env)
        elif (al_equal(hn, "bind") or al_equal(hn, "mv-let")):
            return xae_mtp_bind_form(f, sc, mlex, env)
        elif (al_equal(hn, "def") or
            al_equal(hn, "defun") or
            al_equal(hn, "def-") or
            al_equal(hn, "defun-local") or
            al_equal(hn, "defmacro")):
            return xae_mtp_def(f, sc, mlex, env)
        elif al_equal(hn, "cond"):
            return cons(head(f), xae_mtp_cond_cls(tail(f), sc, mlex, env, None))
        elif al_equal(hn, "case"):
            if pairp(tail(f)):
                return cons(
                    head(f),
                    cons(xae_mtp_sub(nth(1, f), sc, mlex, env), xae_mtp_case_cls(tail(tail(f)), sc, mlex, env, None))
                )
            else:
                return f
        elif al_equal(hn, "match"):
            if pairp(tail(f)):
                return cons(
                    head(f),
                    cons(
                        xae_mtp_sub(nth(1, f), sc, mlex, env),
                        xae_mtp_match_cls(tail(tail(f)), None, sc, mlex, env, None)
                    )
                )
            else:
                return f
        elif al_equal(hn, "recv-match"):
            return cons(head(f), xae_mtp_match_cls(tail(f), True, sc, mlex, env, None))
        elif (al_equal(hn, "if") or
            al_equal(hn, "and") or
            al_equal(hn, "or") or
            al_equal(hn, "progn") or
            al_equal(hn, "__xa_while") or
            al_equal(hn, "catch-return") or
            al_equal(hn, "return-val") or
            al_equal(hn, "values") or
            al_equal(hn, "with-arena") or
            al_equal(hn, "future") or
            al_equal(hn, "->>")):
            return cons(head(f), xae_mtp_list(tail(f), sc, mlex, env))
        else:
            return cons(xae_mtp_call_head(head(f), sc, env), xae_mtp_list(tail(f), sc, mlex, env))

# names a template defines itself (def/defun/defmacro heads at any depth): they belong to the use site
def xae_mtp_def_names(stk, sc):
    if (stk is None):
        return sc
    elif (pairp(head(stk)) is None):
        return xae_mtp_def_names(tail(stk), sc)
    else:
        x = head(stk)
        hd = head(x)
        hn = (string_downcase(str(hd)) if symbolp(hd) else "")
        dnm = (
            xae_def_hdr_name(nth(1, x))
            if ((al_equal(hn, "def") or
                    al_equal(hn, "defun") or
                    al_equal(hn, "def-") or
                    al_equal(hn, "defun-local") or
                    al_equal(hn, "defmacro")) and
                pairp(tail(x)))
            else None
        )
        sc2 = (map_put(sc, string_downcase(str(dnm)), True) if (not (dnm is None)) else sc)
        return xae_mtp_def_names(cons(head(x), cons(tail(x), tail(stk))), sc2)

# Entry point for hygienic module template rewriting, pre-seeding scope with use-site def names in the template.
def xae_mod_tpl_root(form, mlex, env):
    return xae_mtp_expr(form, xae_mtp_def_names([form], {}), mlex, env)

# Rewrites expressions inside unquote holes within a quasiquoted vector literal.
def xae_mod_rw_qq_vec(v, i, n, depth, lex, env, acc):
    if (i >= n):
        return vec(*reverse(acc))
    else:
        return xae_mod_rw_qq_vec(v, al_wrap((i + 1)), n, depth, lex, env, cons(xae_mod_rw_qq(al_at(v, i), depth, lex, env), acc))

# Non-template quasiquote rewriter that leaves template data untouched and rewrites only depth-0 unquote holes.
def xae_mod_rw_qq(form, depth, lex, env):
    if vecp(form):
        return xae_mod_rw_qq_vec(form, 0, al_len(form), depth, lex, env, None)
    elif (not pairp(form)):
        return form
    else:
        hd = head(form)
        tl = tail(form)
        if (symbolp(hd) and
            (al_equal(string_downcase(str(hd)), "unquote") or
                al_equal(string_downcase(str(hd)), "unquote-splicing")) and
            pairp(tl) and
            (tail(tl) is None)):
            if al_num_eq(depth, 0):
                return [hd, xae_mod_rw_expr(head(tl), lex, env)]
            else:
                return [hd, xae_mod_rw_qq(head(tl), al_wrap((depth - 1)), lex, env)]
        elif (symbolp(hd) and
            al_equal(string_downcase(str(hd)), "quasiquote") and
            pairp(tl) and
            (tail(tl) is None)):
            return [hd, xae_mod_rw_qq(head(tl), al_wrap((depth + 1)), lex, env)]
        else:
            return cons(xae_mod_rw_qq(hd, depth, lex, env), xae_mod_rw_qq(tl, depth, lex, env))

# macro-time code (a defmacro body, a macro-time helper copy) calls a flowing module helper through its
# macro-time copy `<mod>/__xa_mh_<name>`; the helper's own run-time definition is never altered
def xae_mod_rw_csym(s, lex, env, callp):
    r = xae_mod_rw_sym(s, lex, None, env)
    if (al_truthy(callp) and
        (al_len(env) > 10) and
        (not (al_at(env, 7) is None)) and
        (not (al_at(env, 0) is None)) and
        symbolp(s) and
        (not (s is None))):
        nm = string_downcase(str(s))
        if ((not (nm in lex)) and
            (nm in al_at(env, 10)) and
            al_equal(string_downcase(str(r)), (al_at(env, 0) + "/" + nm))):
            return string_to_symbol((al_at(env, 0) + "/__xa_mh_" + nm))
        else:
            return r
    else:
        return r

# A let-shaped datum is rewritten as a binding form only if every entry is (lhs rhs).
def xae_mod_bnds_pair_list_p(xs):
    if (xs is None):
        return True
    elif (not pairp(xs)):
        return None
    else:
        b = head(xs)
        return (
            (
                (xae_mod_bnds_pair_list_p(tail(xs)) if (tail(tail(b)) is None) else None)
                if pairp(tail(b))
                else None
            )
            if pairp(b)
            else None
        )

# Clause walkers require a proper list of nonempty proper clauses, not raw macro data.
def xae_mod_all_proper_pairs_p(xs):
    if (xs is None):
        return True
    elif (not pairp(xs)):
        return None
    elif (pairp(head(xs)) and al_truthy(xae_proper_list_p(head(xs)))):
        return xae_mod_all_proper_pairs_p(tail(xs))
    else:
        return None

# Rewrites module expressions without applying special-form walkers to opaque macro arguments.
def xae_mod_rw_expr(expr, lex, env):
    if (not pairp(expr)):
        if symbolp(expr):
            return xae_mod_rw_csym(expr, lex, env, True)
        else:
            return expr
    elif (not al_truthy(xae_proper_list_p(tail(expr)))):
        return expr
    else:
        hd = head(expr)
        args = tail(expr)
        if (not symbolp(hd)):
            return xae_mod_rw_exprs(expr, lex, env)
        else:
            hn = string_downcase(str(hd))
            if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                if (al_equal(hn, "quote") and
                    (al_len(env) > 7) and
                    (not (al_at(env, 7) is None)) and
                    pairp(args) and
                    al_truthy(xae_mfl_memq(expr, al_at(env, 8)))):
                    return [hd, xae_mtp_sym(head(args), {}, env)]
                else:
                    return expr
            elif al_equal(hn, "quasiquote"):
                if (not (pairp(args) and (tail(args) is None))):
                    return xae_raise("Malformed quasiquote: expects 1 argument")
                else:
                    return [
                        hd,
                        (
                            xae_mod_tpl_root(head(args), lex, env)
                            if ((al_len(env) > 7) and
                                (not (al_at(env, 7) is None)) and
                                al_truthy(xae_mfl_memq(expr, al_at(env, 8))))
                            else xae_mod_rw_qq(head(args), 0, lex, env)
                        )
                    ]
            elif al_equal(hn, "module"):
                return xae_raise("Module error: module must be at top level")
            elif al_equal(hn, "import"):
                return xae_raise("Module error: import must be at top level")
            elif ((al_equal(hn, "let") or al_equal(hn, "par-let") or al_equal(hn, "let*")) and
                pairp(args) and
                al_truthy(xae_mod_bnds_pair_list_p(head(args)))):
                br = xae_mod_rw_let_bnds(head(args), lex, lex, al_equal(hn, "let*"), env, None)
                rbnds = head(br)
                blex = tail(br)
                return cons(hd, cons(rbnds, xae_mod_rw_exprs(tail(args), blex, env)))
            elif ((al_equal(hn, "mv-let") or al_equal(hn, "bind")) and
                pairp(args) and
                pairp(tail(args)) and
                al_truthy(xae_proper_list_p(head(args)))):
                nlex = xae_mod_add_syms_lex(head(args), lex)
                return cons(
                    hd,
                    cons(
                        head(args),
                        cons(xae_mod_rw_expr(head(tail(args)), lex, env), xae_mod_rw_exprs(tail(tail(args)), nlex, env))
                    )
                )
            elif (al_equal(hn, "lambda") and pairp(args) and al_truthy(xae_proper_list_p(head(args)))):
                pr = xae_mod_rw_params(head(args), lex, env)
                return cons(hd, cons(head(pr), xae_mod_rw_exprs(tail(args), tail(pr), env)))
            elif (al_equal(hn, "case") and pairp(args) and al_truthy(xae_mod_all_proper_pairs_p(tail(args)))):
                return cons(
                    hd,
                    cons(xae_mod_rw_expr(head(args), lex, env), xae_mod_rw_case_cls(tail(args), lex, env, None))
                )
            elif (al_equal(hn, "cond") and al_truthy(xae_mod_all_proper_pairs_p(args))):
                return cons(hd, xae_mod_rw_cond_cls(args, lex, env, None))
            elif (al_equal(hn, "match") and pairp(args) and al_truthy(xae_mod_all_proper_pairs_p(tail(args)))):
                return cons(
                    hd,
                    cons(xae_mod_rw_expr(head(args), lex, env), xae_mod_rw_match_cls(tail(args), None, lex, env, None))
                )
            elif (al_equal(hn, "recv-match") and al_truthy(xae_mod_all_proper_pairs_p(args))):
                return cons(hd, xae_mod_rw_match_cls(args, True, lex, env, None))
            elif (al_equal(hn, "if") or
                al_equal(hn, "and") or
                al_equal(hn, "or") or
                al_equal(hn, "progn") or
                al_equal(hn, "catch-return") or
                al_equal(hn, "return-val") or
                al_equal(hn, "values") or
                al_equal(hn, "with-arena") or
                al_equal(hn, "future") or
                al_equal(hn, "->>") or
                al_equal(hn, "let") or
                al_equal(hn, "let*") or
                al_equal(hn, "par-let") or
                al_equal(hn, "mv-let") or
                al_equal(hn, "bind") or
                al_equal(hn, "lambda") or
                al_equal(hn, "case") or
                al_equal(hn, "cond") or
                al_equal(hn, "match") or
                al_equal(hn, "recv-match")):
                return cons(hd, xae_mod_rw_exprs(args, lex, env))
            elif (al_equal(hn, "setq") or al_equal(hn, "defvar") or al_equal(hn, "while")):
                return xae_raise(("Pure error: Alien is strictly pure; " + hn + " is not supported"))
            else:
                nhd = xae_mod_rw_csym(hd, lex, env, xae_mfl_memq(expr, al_at(env, 8)))
                return cons(nhd, xae_mod_rw_exprs(args, lex, env))

# Tail-recursively applies xae-mod-rw-expr across a list of expressions.
def xae_mod_rw_exprs_loop(xs, lex, env, acc):
    if (xs is None):
        return reverse(acc)
    else:
        return xae_mod_rw_exprs_loop(tail(xs), lex, env, cons(xae_mod_rw_expr(head(xs), lex, env), acc))

# Rewrites a list of module expressions under the current lexical shadowing map.
def xae_mod_rw_exprs(xs, lex, env):
    if (xs is None):
        return None
    else:
        return xae_mod_rw_exprs_loop(xs, lex, env, None)

# Merges local module type arities with exported types brought in via unqualified imports.
def xae_mod_all_types_map(env: list[Any]) -> XaeStrIntMap:
    typmap = al_at(env, 2)
    unqual = al_at(env, 4)
    modmap = al_at(env, 6)
    return xae_mod_collect_typs_unqual(map_keys(unqual), unqual, modmap, typmap)

# Populates a type-arity map with every unqualified-imported symbol that names an exported struct or data type.
def xae_mod_collect_typs_unqual(ks: XaeStrList, unqual: dict[str, XaeStrPair], modmap: dict[str, list[Any]], acc: XaeStrIntMap) -> XaeStrIntMap:
    if (ks is None):
        return acc
    else:
        k = head(ks)
        tmod = head(unqual.get(k))
        if al_truthy(xae_mod_is_exported_type_p(tmod, k, modmap)):
            mrec = modmap.get(tmod)
            ar0 = (0 if (mrec is None) else (al_at(mrec, 2)).get(k))
            ar = (ar0 if numberp(ar0) else 0)
            return xae_mod_collect_typs_unqual(tail(ks), unqual, modmap, map_put(acc, k, ar))
        else:
            return xae_mod_collect_typs_unqual(tail(ks), unqual, modmap, acc)

# Resolves the generic parameter arity of a local or alias/module-qualified type name.
def xae_mod_lookup_type_arity(hs, typs, aliases, modmap):
    sl = xae_mod_last_slash(hs, 0, -1)
    if ((sl > 0) and (al_wrap((sl + 1)) < al_len(hs))):
        pfx = al_sub(hs, 0, sl)
        mem = al_sub(hs, al_wrap((sl + 1)), al_len(hs))
        ah = (None if (aliases is None) else aliases.get(pfx))
        tm = (pfx if (ah is None) else al_at(ah, 0))
        mrec = (None if (modmap is None) else modmap.get(tm))
        if (mrec is None):
            return None
        else:
            return (al_at(mrec, 2)).get(mem)
    else:
        return typs.get(hs)

# Checks that every argument in a module-level compound type expression is a valid type expression.
def xae_mod_type_expr_list_p(xs, typs, aliases, modmap, tpset):
    if (xs is None):
        return True
    elif (pairp(xs) and al_truthy(xae_mod_type_expr_p(head(xs), typs, aliases, modmap, tpset))):
        return xae_mod_type_expr_list_p(tail(xs), typs, aliases, modmap, tpset)
    else:
        return None

# Module-pass predicate distinguishing valid type expressions from return-type refinement pairs (T pred).
def xae_mod_type_expr_p(expr, typs, aliases, modmap, tpset):
    if symbolp(expr):
        ls = xae_unbang_type_str(expr)
        return al_or(
            xae_known_type_sym_p(expr),
            lambda: al_or(
                (xae_type_fbip_base_p(ls) if al_truthy(xae_sym_bang_p(expr)) else None),
                lambda: (
                    True
                    if (string_downcase(str(expr)) in tpset)
                    else (
                        lambda ar:
                            (al_bool((not (ar is None))) and al_bool(al_num_eq(ar, 0)))
                    )(xae_mod_lookup_type_arity(ls, typs, aliases, modmap))
                )
            )
        )
    elif (pairp(expr) and
        (xae_proper_list_len_loop(expr, 0) >= 0) and
        symbolp(head(expr)) and
        (not (head(expr) is None)) and
        (not al_eq(head(expr), True))):
        hd = head(expr)
        args = tail(expr)
        raw_s = string_downcase(str(hd))
        is_bang = xae_sym_bang_p(hd)
        s = xae_unbang_type_str(hd)
        n = xae_proper_list_len_loop(args, 0)
        if (al_truthy(is_bang) and al_equal(s, "vec")):
            return (xae_mod_type_expr_p(head(args), typs, aliases, modmap, tpset) if al_num_eq(n, 1) else None)
        elif (al_truthy(is_bang) and al_equal(s, "map")):
            return (xae_mod_type_expr_list_p(args, typs, aliases, modmap, tpset) if al_num_eq(n, 2) else None)
        elif al_truthy(is_bang):
            return None
        elif (al_equal(s, "list") or al_equal(s, "vec") or al_equal(s, "pvec")):
            return (xae_mod_type_expr_p(head(args), typs, aliases, modmap, tpset) if al_num_eq(n, 1) else None)
        elif (al_equal(s, "map") or al_equal(s, "pair")):
            return (xae_mod_type_expr_list_p(args, typs, aliases, modmap, tpset) if al_num_eq(n, 2) else None)
        elif al_equal(s, "values"):
            return xae_mod_type_expr_list_p(args, typs, aliases, modmap, tpset)
        elif al_equal(s, "struct"):
            return (xae_mod_type_expr_p(head(args), typs, aliases, modmap, tpset) if al_num_eq(n, 1) else None)
        elif (al_equal(s, "fn") or al_equal(s, "function")):
            return (
                (
                    (
                        xae_mod_type_expr_p(head(tail(args)), typs, aliases, modmap, tpset)
                        if al_truthy(xae_mod_type_expr_list_p(head(args), typs, aliases, modmap, tpset))
                        else None
                    )
                    if (xae_proper_list_len_loop(head(args), 0) >= 0)
                    else None
                )
                if al_num_eq(n, 2)
                else None
            )
        else:
            ar = xae_mod_lookup_type_arity(raw_s, typs, aliases, modmap)
            return (
                (
                    (xae_mod_type_expr_list_p(args, typs, aliases, modmap, tpset) if al_num_eq(n, ar) else None)
                    if (ar > 0)
                    else None
                )
                if (not (ar is None))
                else None
            )
    else:
        return None

# Rewrites a function's -> return type and optional refinement predicate (binding result in scope).
def xae_mod_rw_ret_sig(rawret, lex, env):
    typs = xae_mod_all_types_map(env)
    aliases = al_at(env, 5)
    modmap = al_at(env, 6)
    tpset = xae_mod_env_tpset(env)
    if (pairp(rawret) and al_num_eq(xae_proper_list_len_loop(rawret, 0), 2)):
        t0 = head(rawret)
        p0 = head(tail(rawret))
        res_tp = al_bool(("result" in tpset))
        has_res = (xae_ret_mentions_result_p(p0) if (not al_truthy(res_tp)) else None)
        if ((not al_truthy(res_tp)) and al_eq(p0, sym("result"))):
            return [xae_mod_rw_type(t0, tpset, env), xae_mod_rw_expr(p0, map_put(lex, "result", True), env)]
        elif (not pairp(p0)):
            return xae_mod_rw_type(rawret, tpset, env)
        elif (symbolp(t0) and (not (t0 is None))):
            ts = string_downcase(str(t0))
            if (al_equal(ts, "values") or
                al_equal(ts, "fn") or
                al_equal(ts, "function") or
                al_equal(ts, "struct")):
                return xae_mod_rw_type(rawret, tpset, env)
            elif (al_equal(ts, "list") or
                al_equal(ts, "vec") or
                al_equal(ts, "pvec") or
                al_equal(ts, "!vec") or
                al_equal(ts, "map") or
                al_equal(ts, "!map") or
                al_equal(ts, "pair")):
                if (al_truthy(has_res) or al_truthy(xae_ret_pred_head_p(p0))):
                    return [xae_mod_rw_type(t0, tpset, env), xae_mod_rw_expr(p0, map_put(lex, "result", True), env)]
                else:
                    return xae_mod_rw_type(rawret, tpset, env)
            else:
                ar = xae_mod_lookup_type_arity(ts, typs, aliases, modmap)
                if ((not (ar is None)) and (ar > 0)):
                    if (al_num_eq(ar, 1) and
                        (not al_truthy(has_res)) and
                        al_truthy(xae_mod_type_expr_p(p0, typs, aliases, modmap, tpset))):
                        return xae_mod_rw_type(rawret, tpset, env)
                    elif al_truthy(has_res):
                        return [xae_mod_rw_type(t0, tpset, env), xae_mod_rw_expr(p0, map_put(lex, "result", True), env)]
                    else:
                        return xae_mod_rw_type(rawret, tpset, env)
                elif al_truthy(xae_mod_type_expr_p(rawret, typs, aliases, modmap, tpset)):
                    return xae_mod_rw_type(rawret, tpset, env)
                else:
                    return [xae_mod_rw_type(t0, tpset, env), xae_mod_rw_expr(p0, map_put(lex, "result", True), env)]
        else:
            return [xae_mod_rw_type(t0, tpset, env), xae_mod_rw_expr(p0, map_put(lex, "result", True), env)]
    else:
        return xae_mod_rw_type(rawret, tpset, env)

# Rewrites leading requires/decreases/ensures contract clauses (binding result in ensures) followed by body forms.
def xae_mod_rw_contracts_body(xs, lex, env, acc):
    if (xs is None):
        return reverse(acc)
    else:
        f = head(xs)
        if (pairp(f) and symbolp(head(f))):
            hn = string_downcase(str(head(f)))
            if al_equal(hn, "ensures"):
                return xae_mod_rw_contracts_body(tail(xs), lex, env, cons(cons(head(f), xae_mod_rw_exprs(tail(f), map_put(lex, "result", True), env)), acc))
            elif (al_equal(hn, "requires") or al_equal(hn, "decreases")):
                return xae_mod_rw_contracts_body(tail(xs), lex, env, cons(cons(head(f), xae_mod_rw_exprs(tail(f), lex, env)), acc))
            else:
                return append(reverse(acc), xae_mod_rw_exprs(xs, lex, env))
        else:
            return append(reverse(acc), xae_mod_rw_exprs(xs, lex, env))

# the same environment in macro-time mode: templates are qualified and flowing helpers are called through their copies
def xae_mod_env_mt(env):
    return [
        al_at(env, 0),
        al_at(env, 1),
        al_at(env, 2),
        al_at(env, 3),
        al_at(env, 4),
        al_at(env, 5),
        al_at(env, 6),
        True,
        al_at(env, 8),
        al_at(env, 9),
        al_at(env, 10),
        xae_mod_env_tpset(env)
    ]

# names of the module's function definitions that some flowing position names (they get a macro-time copy)
def xae_mfl_copyset(forms, fv, acc):
    if (not pairp(forms)):
        return acc
    else:
        f = head(forms)
        return xae_mfl_copyset(tail(forms), fv, (
            lambda dnm:
                (
                    map_put(acc, string_downcase(str(dnm)), True)
                    if ((not (dnm is None)) and (string_downcase(str(dnm)) in fv))
                    else acc
                )
        )((
                xae_def_hdr_name(head(tail(f)))
                if (pairp(f) and
                    symbolp(head(f)) and
                    pairp(tail(f)) and
                    pairp(tail(tail(f))) and
                    al_truthy((
                        lambda hn:
                            (
                                al_equal(hn, "def") or
                                (al_equal(hn, "defun") or (al_equal(hn, "def-") or al_equal(hn, "defun-local")))
                            )
                    )(string_downcase(str(head(f))))))
                else None
            )))

# Rewrites a def/defun/def-/defun-local definition, qualifying its name, params, return sig, contracts, and body.
def xae_mod_rw_def_form(f, env):
    curmod = al_at(env, 0)
    hdr = head(tail(f))
    hinfo = xae_parse_fn_hdr(hdr)
    fnm = al_at(hinfo, 0)
    tparams = al_at(hinfo, 1)
    tpset = al_at(hinfo, 2)
    nfnm = (fnm if (curmod is None) else string_to_symbol((curmod + "/" + string_downcase(str(fnm)))))
    nhdr = (nfnm if (tparams is None) else cons(nfnm, tail(hdr)))
    env1 = xae_mod_env_with_tpset(env, tpset)
    pr = xae_mod_rw_params(nth(2, f), {}, env1)
    nparams = head(pr)
    lex0 = tail(pr)
    after = tail(tail(tail(f)))
    hasret = (pairp(after) and (symbolp(head(after)) and al_equal(string_downcase(str(head(after))), "->")))
    nret = (xae_mod_rw_ret_sig(head(tail(after)), lex0, env1) if al_truthy(hasret) else None)
    after1 = (tail(tail(after)) if al_truthy(hasret) else after)
    hascap = (
        (
            al_or(
                xae_sym_bang_p(head(after1)),
                lambda: (xae_sym_bang_p(head(head(after1))) if pairp(head(after1)) else None)
            )
            if pairp(tail(after1))
            else None
        )
        if pairp(after1)
        else None
    )
    rawcap = (head(after1) if al_truthy(hascap) else None)
    rem = (tail(after1) if al_truthy(hascap) else after1)
    nbody = xae_mod_rw_contracts_body(rem, lex0, env1, None)
    withcap = (cons(rawcap, nbody) if al_truthy(hascap) else nbody)
    nrest = (cons(sym("->"), cons(nret, withcap)) if al_truthy(hasret) else withcap)
    return cons(head(f), cons(nhdr, cons(nparams, nrest)))

# Rewrites field type annotations inside a module struct or ADT variant declaration, keeping extra spec elements and an
# improper tail verbatim so the expanded declaration is still rejected exactly as it would be at top level.
def xae_mod_rw_struct_fields(fields, tpset, env, acc):
    if (fields is None):
        return reverse(acc)
    elif (not pairp(fields)):
        return xae_rev_onto(acc, fields)
    else:
        sp = head(fields)
        if (pairp(sp) and pairp(tail(sp))):
            return xae_mod_rw_struct_fields(tail(fields), tpset, env, cons(cons(head(sp), cons(xae_mod_rw_type(head(tail(sp)), tpset, env), tail(tail(sp)))), acc))
        else:
            return xae_mod_rw_struct_fields(tail(fields), tpset, env, cons(sp, acc))

# Prepends the reversed accumulator onto tail (restoring source order before an improper tail).
def xae_rev_onto(acc, tail_2):
    if pairp(acc):
        return xae_rev_onto(tail(acc), cons(head(acc), tail_2))
    else:
        return tail_2

# Rewrites ADT variant constructors and field types, qualifying variant names with the enclosing module and keeping
# malformed variants and an improper variant tail verbatim for the expanded `data` validator.
def xae_mod_rw_data_vars(vars, curmod, tpset, env, acc):
    if (vars is None):
        return reverse(acc)
    elif (not pairp(vars)):
        return xae_rev_onto(acc, vars)
    else:
        v = head(vars)
        if symbolp(v):
            vn = string_downcase(str(v))
            nv = (v if (curmod is None) else string_to_symbol((curmod + "/" + vn)))
            return xae_mod_rw_data_vars(tail(vars), curmod, tpset, env, cons(nv, acc))
        elif pairp(v):
            vn = string_downcase(str(head(v)))
            nv = (head(v) if (curmod is None) else string_to_symbol((curmod + "/" + vn)))
            rfs = xae_mod_rw_struct_fields(tail(v), tpset, env, None)
            return xae_mod_rw_data_vars(tail(vars), curmod, tpset, env, cons(cons(nv, rfs), acc))
        else:
            return xae_mod_rw_data_vars(tail(vars), curmod, tpset, env, cons(v, acc))

# Qualifies a bare or generic struct/data header type name with the enclosing module prefix.
def xae_mod_rw_top_hdr(hdr, curmod):
    if (curmod is None):
        return hdr
    elif symbolp(hdr):
        return string_to_symbol((curmod + "/" + string_downcase(str(hdr))))
    else:
        return cons(string_to_symbol((curmod + "/" + string_downcase(str(head(hdr))))), tail(hdr))

# the macro-time copy of a flowing helper definition: same source, qualified templates, copy-calling, fresh name
def xae_mod_rw_def_copy(f, env):
    curmod = al_at(env, 0)
    hdr = head(tail(f))
    fnm = xae_def_hdr_name(hdr)
    lowfn = ("" if (fnm is None) else string_downcase(str(fnm)))
    if ((not (curmod is None)) and
        (not (fnm is None)) and
        (al_len(env) > 10) and
        (lowfn in al_at(env, 10))):
        mhsym = string_to_symbol(("__xa_mh_" + lowfn))
        mhhdr = (cons(mhsym, tail(hdr)) if pairp(hdr) else mhsym)
        cf = xae_mod_rw_def_form(cons(head(f), cons(mhhdr, tail(tail(f)))), xae_mod_env_mt(env))
        return cons(sym("defun-local"), tail(cf))
    else:
        return None

# Flattens modules and imports into top-level qualified forms, emitting macro-time helper copies and __xa_mod_top wrappers.
def xae_mod_rw_top_list(outer_types, forms, env, stk, acc):
    if (forms is None):
        if (stk is None):
            return reverse(acc)
        else:
            top = head(stk)
            return xae_mod_rw_top_list(outer_types, tail(top), head(top), tail(stk), acc)
    else:
        f = head(forms)
        curmod = al_at(env, 0)
        if (pairp(f) and symbolp(head(f))):
            hn = string_downcase(str(head(f)))
            if al_equal(hn, "module"):
                mname = string_downcase(str(head(tail(f))))
                mrec = (al_at(env, 6)).get(mname)
                mfl = xae_mfl_module(tail(tail(f)))
                menv = [
                    mname,
                    al_at(mrec, 1),
                    al_at(mrec, 2),
                    al_at(mrec, 3),
                    {},
                    {},
                    al_at(env, 6),
                    None,
                    tail(mfl),
                    head(mfl),
                    ({} if al_num_eq(al_len(head(mfl)), 0) else xae_mfl_copyset(tail(tail(f)), head(mfl), {}))
                ]
                return xae_mod_rw_top_list(outer_types, tail(tail(f)), menv, cons(cons(env, tail(forms)), stk), acc)
            elif al_equal(hn, "import"):
                res = xae_mod_process_import(f, curmod, al_at(env, 1), al_at(env, 4), al_at(env, 5), al_at(env, 6))
                nenv = [
                    curmod,
                    al_at(env, 1),
                    al_at(env, 2),
                    al_at(env, 3),
                    head(res),
                    tail(res),
                    al_at(env, 6),
                    None,
                    al_at(env, 8),
                    al_at(env, 9),
                    al_at(env, 10)
                ]
                return xae_mod_rw_top_list(outer_types, tail(forms), nenv, stk, acc)
            elif al_equal(hn, "export"):
                if (curmod is None):
                    return xae_mod_rw_top_list(outer_types, tail(forms), env, stk, cons(f, acc))
                else:
                    return xae_mod_rw_top_list(outer_types, tail(forms), env, stk, acc)
            elif (al_equal(hn, "def") or
                al_equal(hn, "def-") or
                al_equal(hn, "defun") or
                al_equal(hn, "defun-local")):
                cp = xae_mod_rw_def_copy(f, env)
                return xae_mod_rw_top_list(outer_types, tail(forms), env, stk, (
                    cons(xae_mod_rw_def_form(f, env), acc)
                    if (cp is None)
                    else cons(cp, cons(xae_mod_rw_def_form(f, env), acc))
                ))
            elif al_equal(hn, "defmacro"):
                if ((not al_truthy(xae_proper_list_p(f))) or
                    (xae_proper_list_len_loop(f, 0) < 4) or
                    (not symbolp(head(tail(f))))):
                    return xae_raise("Malformed defmacro")
                else:
                    fnm = head(tail(f))
                    nfnm = (fnm if (curmod is None) else string_to_symbol((curmod + "/" + string_downcase(str(fnm)))))
                    ps = nth(2, f)
                    mlex = xae_mac_bind_ps(ps, {})
                    menv2 = (
                        env
                        if ((curmod is None) and
                            al_num_eq(al_len(al_at(env, 4)), 0) and
                            al_num_eq(al_len(al_at(env, 5)), 0))
                        else xae_mod_env_mt(env)
                    )
                    nbody = xae_mod_rw_exprs(tail(tail(tail(f))), mlex, menv2)
                    return xae_mod_rw_top_list(outer_types, tail(forms), env, stk, cons(cons(sym("defmacro"), cons(nfnm, cons(ps, nbody))), acc))
            elif (al_equal(hn, "struct") or al_equal(hn, "defstruct")):
                hinfo = xae_parse_type_hdr(head(tail(f)), "Struct error")
                _pchk = (True if al_truthy(xae_proper_list_p(f)) else xae_raise("Struct error: malformed struct form"))
                tpset = xae_tparam_set(al_at(hinfo, 2), {})
                typs = map_merge(outer_types, xae_mod_all_types_map(env))
                fields = xae_mod_raw_struct_fields(tail(tail(f)), tpset, typs)
                qname = (al_at(hinfo, 0) if (curmod is None) else (curmod + "/" + al_at(hinfo, 0)))
                _fchk = xae_validate_fields(fields, "Struct error", qname, {})
                nhdr = xae_mod_rw_top_hdr(head(tail(f)), curmod)
                nfs = xae_mod_rw_struct_fields(fields, tpset, env, None)
                return xae_mod_rw_top_list(outer_types, tail(forms), env, stk, cons(cons(head(f), cons(nhdr, nfs)), acc))
            elif al_equal(hn, "data"):
                hinfo = xae_parse_type_hdr(head(tail(f)), "Data error")
                tpset = xae_tparam_set(al_at(hinfo, 2), {})
                nhdr = xae_mod_rw_top_hdr(head(tail(f)), curmod)
                nvs = xae_mod_rw_data_vars(tail(tail(f)), curmod, tpset, env, None)
                return xae_mod_rw_top_list(outer_types, tail(forms), env, stk, cons(cons(sym("data"), cons(nhdr, nvs)), acc))
            elif al_equal(hn, "type"):
                if (not al_num_eq(xae_proper_list_len_loop(f, 0), 3)):
                    return xae_raise("Type error: malformed type alias (expected (type Name Target) or (type (Name T ...) Target))")
                else:
                    hinfo = xae_parse_type_alias_hdr(head(tail(f)))
                    tpset = xae_tparam_set(al_at(hinfo, 2), {})
                    nhdr = xae_mod_rw_top_hdr(head(tail(f)), curmod)
                    nrhs = xae_mod_rw_type(nth(2, f), tpset, env)
                    return xae_mod_rw_top_list(outer_types, tail(forms), env, stk, cons([sym("type"), nhdr, nrhs], acc))
            elif al_equal(hn, "defvar"):
                return xae_raise("Pure error: Alien is strictly pure; defvar is not supported")
            else:
                rw = xae_mod_rw_expr(f, {}, env)
                outf = (rw if (curmod is None) else [sym("__xa_mod_top"), curmod, rw])
                return xae_mod_rw_top_list(outer_types, tail(forms), env, stk, cons(outf, acc))
        else:
            rw = xae_mod_rw_expr(f, {}, env)
            outf = (rw if (curmod is None) else [sym("__xa_mod_top"), curmod, rw])
            return xae_mod_rw_top_list(outer_types, tail(forms), env, stk, cons(outf, acc))

# Records all non-exported module definitions as qualified private keys mapped to their owning module.
def xae_mod_add_privs_for(mname: str, ks: XaeStrList, expmap: XaeStrSet, acc: XaeStrMap) -> XaeStrMap:
    if (ks is None):
        return acc
    else:
        d = head(ks)
        if (d in expmap):
            return xae_mod_add_privs_for(mname, tail(ks), expmap, acc)
        else:
            return xae_mod_add_privs_for(mname, tail(ks), expmap, map_put(acc, (mname + "/" + d), mname))

# Builds the global map of private qualified module symbols used to enforce encapsulation after macro expansion.
def xae_mod_build_privmap_loop(mns: XaeStrList, modmap: dict[str, list[Any]], acc: XaeStrMap) -> XaeStrMap:
    if (mns is None):
        return acc
    else:
        mn = head(mns)
        mrec = modmap.get(mn)
        expmap = al_at(mrec, 0)
        defmap = al_at(mrec, 1)
        return xae_mod_build_privmap_loop(tail(mns), modmap, xae_mod_add_privs_for(mn, map_keys(defmap), expmap, acc))

# Extracts the owning module prefix from a qualified function name, or nil for top-level definitions.
def xae_mod_priv_of_fn(fnm: str):
    low = string_downcase(fnm)
    sl = xae_mod_last_slash(low, 0, -1)
    if (sl < 0):
        return None
    else:
        return al_sub(low, 0, sl)

# Iteratively scans an AST tree and raises a Module error if any private symbol is referenced outside its owning module.
def xae_mod_chk_priv_stk(stk: list[Any], privmap: XaeStrMap, ownmod) -> bool:
    if (al_num_eq(al_len(privmap), 0) or (stk is None)):
        return True
    else:
        x = head(stk)
        rem = tail(stk)
        if symbolp(x):
            low = string_downcase(str(x))
            pmod = privmap.get(low)
            if ((not (pmod is None)) and ((ownmod is None) or (not al_equal(pmod, ownmod)))):
                sl = xae_mod_last_slash(low, 0, -1)
                mem = (low if (sl < 0) else al_sub(low, al_wrap((sl + 1)), al_len(low)))
                return xae_raise(("Module error: symbol " + mem + " is not exported by module " + pmod))
            else:
                return xae_mod_chk_priv_stk(rem, privmap, ownmod)
        elif pairp(x):
            return xae_mod_chk_priv_stk(cons(head(x), cons(tail(x), rem)), privmap, ownmod)
        elif vecp(x):
            return xae_mod_chk_priv_stk(xae_push_vec_work(x, al_wrap((al_len(x) - 1)), rem), privmap, ownmod)
        else:
            return xae_mod_chk_priv_stk(rem, privmap, ownmod)

# Enforces module privacy across all top-level forms and unwraps internal __xa_mod_top ownership markers.
def xae_mod_enforce_privs_loop(forms: list[Any], privmap: XaeStrMap, acc: list[Any]) -> list[Any]:
    if (forms is None):
        return reverse(acc)
    else:
        f = head(forms)
        if (pairp(f) and symbolp(head(f))):
            hn = string_downcase(str(head(f)))
            if (al_equal(hn, "__xa_mod_top") and
                pairp(tail(f)) and
                pairp(tail(tail(f))) and
                (tail(tail(tail(f))) is None)):
                own = head(tail(f))
                inn = nth(2, f)
                _ok = xae_mod_chk_priv_stk([inn], privmap, own)
                return xae_mod_enforce_privs_loop(tail(forms), privmap, cons(inn, acc))
            elif ((al_equal(hn, "def") or
                    al_equal(hn, "defun") or
                    al_equal(hn, "def-") or
                    al_equal(hn, "defun-local")) and
                pairp(tail(f)) and
                (not (xae_def_hdr_name(head(tail(f))) is None))):
                own = xae_mod_priv_of_fn(str(xae_def_hdr_name(head(tail(f)))))
                _ok = xae_mod_chk_priv_stk(tail(tail(f)), privmap, own)
                return xae_mod_enforce_privs_loop(tail(forms), privmap, cons(f, acc))
            elif (al_equal(hn, "type") and pairp(tail(f)) and (not (xae_def_hdr_name(head(tail(f))) is None))):
                own = xae_mod_priv_of_fn(str(xae_def_hdr_name(head(tail(f)))))
                _ok = xae_mod_chk_priv_stk(tail(tail(f)), privmap, own)
                return xae_mod_enforce_privs_loop(tail(forms), privmap, cons(f, acc))
            elif (al_equal(hn, "struct") or al_equal(hn, "defstruct") or al_equal(hn, "data")):
                return xae_mod_enforce_privs_loop(tail(forms), privmap, cons(f, acc))
            else:
                _ok = xae_mod_chk_priv_stk([f], privmap, None)
                return xae_mod_enforce_privs_loop(tail(forms), privmap, cons(f, acc))
        else:
            _ok = xae_mod_chk_priv_stk([f], privmap, None)
            return xae_mod_enforce_privs_loop(tail(forms), privmap, cons(f, acc))

# Collects lowercase symbol names from a top-level import's :only list without raising on malformed input.
def xae_mod_imp_only_set(syms, acc):
    if (syms is None):
        return cons(True, acc)
    elif (pairp(syms) and symbolp(head(syms)) and (not (head(syms) is None))):
        return xae_mod_imp_only_set(tail(syms), map_put(acc, string_downcase(str(head(syms))), True))
    else:
        return None

# Parses top-level import options to detect unqualified imports (:as absent) and any :only filter without raising.
def xae_mod_imp_unqual_opts(opts, hasonly, onlyset):
    if (opts is None):
        return [True, hasonly, onlyset]
    elif (not symbolp(head(opts))):
        return None
    else:
        ks = string_downcase(str(head(opts)))
        if al_equal(ks, ":as"):
            return None
        elif al_equal(ks, ":only"):
            if (al_truthy(hasonly) or
                (not pairp(tail(opts))) or
                (not al_truthy(xae_proper_list_p(head(tail(opts)))))):
                return None
            else:
                os = xae_mod_imp_only_set(head(tail(opts)), {})
                if (os is None):
                    return None
                else:
                    return xae_mod_imp_unqual_opts(tail(tail(opts)), True, tail(os))
        else:
            return None

# Adds unqualified-imported exported type arities from one module into the top-level type map for struct parsing.
def xae_mod_imp_add_types(ks, expmap, typmap, hasonly, onlyset, acc):
    if (ks is None):
        return acc
    else:
        k = head(ks)
        if ((k in expmap) and ((hasonly is None) or (k in onlyset))):
            ar0 = typmap.get(k)
            ar = (ar0 if numberp(ar0) else 0)
            return xae_mod_imp_add_types(tail(ks), expmap, typmap, hasonly, onlyset, map_put(acc, k, ar))
        else:
            return xae_mod_imp_add_types(tail(ks), expmap, typmap, hasonly, onlyset, acc)

# Extends top-level type arities with exported types brought into scope by an unqualified top-level (import ...).
def xae_mod_imp_types_step(impform, modmap, typs):
    if ((not al_truthy(xae_proper_list_p(impform))) or
        (not pairp(tail(impform))) or
        (not symbolp(head(tail(impform))))):
        return typs
    else:
        mrec = modmap.get(string_downcase(str(head(tail(impform)))))
        if (mrec is None):
            return typs
        else:
            opts = xae_mod_imp_unqual_opts(tail(tail(impform)), None, {})
            if (opts is None):
                return typs
            else:
                typmap = al_at(mrec, 2)
                return xae_mod_imp_add_types(map_keys(typmap), al_at(mrec, 0), typmap, al_at(opts, 1), al_at(opts, 2), typs)

# Adds the names a top-level struct/data/type declaration defines (type name, constructor, predicate, accessors,
# updaters) to the top-level definition set, tracking unqualified imported types in source order so single-field
# structs referencing imported types parse accurately before collision checks.
def xae_mod_top_decl_defs(forms, modmap, toptypes, defs):
    if (forms is None):
        return defs
    else:
        f = head(forms)
        if (pairp(f) and symbolp(head(f)) and pairp(tail(f))):
            hn = string_downcase(str(head(f)))
            if al_equal(hn, "import"):
                return xae_mod_top_decl_defs(tail(forms), modmap, xae_mod_imp_types_step(f, modmap, toptypes), defs)
            elif (al_equal(hn, "struct") or al_equal(hn, "defstruct")):
                hinfo = xae_parse_type_hdr(head(tail(f)), "Struct error")
                sname = al_at(hinfo, 0)
                d0 = map_put(map_put(map_put(defs, sname, True), ("make-" + sname), True), (sname + "-p"), True)
                d1 = (
                    (
                        lambda fields:
                            (xae_mod_add_struct_defs(sname, fields, d0) if al_truthy(xae_proper_list_p(fields)) else d0)
                    )(xae_mod_raw_struct_fields(tail(tail(f)), xae_tparam_set(al_at(hinfo, 2), {}), toptypes))
                    if al_truthy(xae_proper_list_p(f))
                    else d0
                )
                return xae_mod_top_decl_defs(tail(forms), modmap, toptypes, d1)
            elif al_equal(hn, "data"):
                tname = al_at(xae_parse_type_hdr(head(tail(f)), "Data error"), 0)
                return xae_mod_top_decl_defs(tail(forms), modmap, toptypes, map_put(map_put(defs, tname, True), (tname + "-p"), True))
            elif al_equal(hn, "type"):
                aname = al_at(xae_parse_type_alias_hdr(head(tail(f))), 0)
                return xae_mod_top_decl_defs(tail(forms), modmap, toptypes, map_put(defs, aname, True))
            else:
                return xae_mod_top_decl_defs(tail(forms), modmap, toptypes, defs)
        else:
            return xae_mod_top_decl_defs(tail(forms), modmap, toptypes, defs)

# Runs module collection, rewriting, and privacy-map construction, returning (rewritten-forms . privmap).
def xae_expand_modules_with_privs(forms):
    outer_types = xae_mod_prescan_types(forms, {})
    mod_exptyps = xae_mod_prescan_mod_exptyps(forms, {})
    col = xae_mod_collect_loop(outer_types, mod_exptyps, forms, {}, {}, {}, {})
    modmap = al_at(col, 0)
    privmap = xae_mod_build_privmap_loop(map_keys(modmap), modmap, {})
    topdefs = xae_mod_top_decl_defs(forms, modmap, al_at(col, 2), al_at(col, 1))
    topmfl = (cons({}, None) if al_num_eq(al_len(modmap), 0) else xae_mfl_module(forms))
    env0 = [None, topdefs, al_at(col, 2), al_at(col, 3), {}, {}, modmap, None, tail(topmfl), head(topmfl), {}]
    rewritten = xae_mod_rw_top_list(outer_types, forms, env0, None, None)
    return cons(rewritten, privmap)

# Expands all module/import forms and immediately enforces module export privacy.
def xae_expand_modules(forms):
    pr = xae_expand_modules_with_privs(forms)
    return xae_mod_enforce_privs_loop(head(pr), tail(pr), None)

# Pass 1 of type prescanning: indexes struct, data, and type alias arities/bodies while rejecting alias name collisions.
def xae_prescan_collect_loop(forms, smap, sd_seen, al_seen, al_names):
    if (forms is None):
        return cons(smap, reverse(al_names))
    else:
        f = head(forms)
        if (pairp(f) and symbolp(head(f)) and pairp(tail(f))):
            hn = string_downcase(str(head(f)))
            if (al_equal(hn, "progn") and al_truthy(xae_proper_list_p(f))):
                return xae_prescan_collect_loop(append(tail(f), tail(forms)), smap, sd_seen, al_seen, al_names)
            elif (al_equal(hn, "struct") or al_equal(hn, "defstruct") or al_equal(hn, "data")):
                hdr = head(tail(f))
                if (symbolp(hdr) and (not (hdr is None))):
                    nm = string_downcase(str(hdr))
                    if (nm in al_seen):
                        return xae_raise(("Type error: duplicate type definition " + nm))
                    else:
                        return xae_prescan_collect_loop(tail(forms), map_put(smap, string_to_symbol(("__typ_decl:" + nm)), 0), map_put(sd_seen, nm, True), al_seen, al_names)
                elif (pairp(hdr) and
                    symbolp(head(hdr)) and
                    (not (head(hdr) is None)) and
                    (xae_proper_list_len_loop(tail(hdr), 0) > 0)):
                    nm = string_downcase(str(head(hdr)))
                    ar = xae_proper_list_len_loop(tail(hdr), 0)
                    tps = xae_collect_sym_strs(tail(hdr), None)
                    if (nm in al_seen):
                        return xae_raise(("Type error: duplicate type definition " + nm))
                    else:
                        return xae_prescan_collect_loop(tail(forms), xae_smap_add_all_tparams(map_put(smap, string_to_symbol(("__typ_decl:" + nm)), ar), tps), map_put(sd_seen, nm, True), al_seen, al_names)
                else:
                    return xae_prescan_collect_loop(tail(forms), smap, sd_seen, al_seen, al_names)
            elif al_equal(hn, "type"):
                if (not al_num_eq(xae_proper_list_len_loop(f, 0), 3)):
                    return xae_raise("Type error: malformed type alias (expected (type Name Target) or (type (Name T ...) Target))")
                else:
                    hinfo = xae_parse_type_alias_hdr(head(tail(f)))
                    nm = al_at(hinfo, 0)
                    ar = al_at(hinfo, 1)
                    tps = al_at(hinfo, 2)
                    rhs = nth(2, f)
                    if (nm in al_seen):
                        return xae_raise(("Type error: duplicate type alias " + nm))
                    elif (nm in sd_seen):
                        return xae_raise(("Type error: duplicate type definition " + nm))
                    else:
                        sm1 = map_put(map_put(smap, string_to_symbol(("__typ_decl:" + nm)), ar), string_to_symbol(("__typ_alias:" + nm)), [tps, rhs])
                        return xae_prescan_collect_loop(tail(forms), sm1, sd_seen, map_put(al_seen, nm, True), cons(nm, al_names))
            else:
                return xae_prescan_collect_loop(tail(forms), smap, sd_seen, al_seen, al_names)
        else:
            return xae_prescan_collect_loop(tail(forms), smap, sd_seen, al_seen, al_names)

# Pass 2 of type prescanning: validates every collected type alias RHS for boundness, arities, and expanded validity.
def xae_prescan_validate_aliases(al_names, smap):
    if (al_names is None):
        return True
    else:
        arec = xae_lookup_alias(head(al_names), smap)
        if (not (arec is None)):
            xae_validate_and_expand_type(al_at(arec, 1), smap, xae_tparam_set(al_at(arec, 0), {}))
        else:
            True
        return xae_prescan_validate_aliases(tail(al_names), smap)

# Lenient type prescan for intermediate macro-expansion waves where macro-emitted types may not yet be expanded.
def xae_prescan_type_decls_soft(forms, smap):
    res = catch_return(lambda: cons(xae_ok_sentinel, head(xae_prescan_collect_loop(forms, smap, {}, {}, None))))
    if (pairp(res) and al_eq(head(res), xae_ok_sentinel)):
        return tail(res)
    else:
        return smap

# Pre-populates struct, data, and type alias declarations into smap and verifies alias acyclicity and well-formedness.
def xae_prescan_type_decls_loop(forms, smap):
    res = xae_prescan_collect_loop(forms, smap, {}, {}, None)
    sm1 = head(res)
    al_names = tail(res)
    if (not (al_names is None)):
        xae_alias_check_all(al_names, {}, sm1)
        xae_prescan_validate_aliases(al_names, sm1)
    else:
        True
    return sm1

# Up-front program validation (parity with the compiler's xa-check-no-internal-ops): the whole program is walked
# before anything runs, so malformed special-form shapes (let/case/cond/lambda/... anywhere in a body, reachable or not),
# duplicate else clauses and forbidden internal compiler names are rejected exactly like the compilers do.
# Returns proper list length or -1 for improper tails during up-front AST validation.
def xae_pv_plen(xs, n):
    if pairp(xs):
        return xae_pv_plen(tail(xs), (n + 1))
    elif (xs is None):
        return n
    else:
        return -1

# String-equality membership check over small fixed keyword and internal-op lists.
def xae_pv_member(s: str, names: XaeStrList) -> bool:
    return xae_list_any_p((lambda nm: al_equal(s, nm)), names)

# Recognizes compiler-internal __xa_* operator names forbidden in user code.
def xae_pv_internal_op_p(hn):
    return xae_pv_member(hn, [
        "__xa_raw_f64_struct",
        "__xa_raw_f64_ref",
        "__xa_raw_i64_struct",
        "__xa_raw_i64_ref",
        "__xa_recv_stash_take",
        "__xa_recv_stash_put",
        "__xa_recv_deadline",
        "__xa_recv_mbox_raw",
        "__xa_uniq",
        "__xa_while",
        "__xa_setq",
        "__xa_str_range_to_sym",
        "__xa_map_get_str_range",
        "__xa_mod_priv_meta",
        "__xa_mod_top",
        "__xa_contract_fail",
        "__xa_contract_nonnegative",
        "__xa_str_range_eq",
        "__xa_str_range_to_str",
        "__xa_slice_chk",
        "__xa_struct_meta",
        "__xa_data_meta",
        "__xa_par_run",
        "__xa_future",
        "__xa_par_vec",
        "__xa_par_ref"
    ])

# Checks whether a symbol name carries the reserved __xa_ compiler prefix.
def xae_pv_xa_pfx_p(s):
    return (al_bool((al_len(s) >= 5)) and al_equal(al_sub(string_downcase(s), 0, 5), "__xa_"))

# Checks whether a symbol name carries the __xa_licm_ loop-invariant code motion prefix allowed in let/setq.
def xae_pv_licm_pfx_p(s):
    return (al_bool((al_len(s) >= 10)) and al_equal(al_sub(string_downcase(s), 0, 10), "__xa_licm_"))

# Rejects forbidden internal names (__xa_*, __xam_*, quote, __xa_vec_lit) in binder positions.
def xae_pv_bad_bind_p(s, allow_licm):
    low = string_downcase(s)
    if (al_equal(low, "quote") or al_equal(low, "__xa_vec_lit")):
        return True
    elif al_truthy(xae_pv_internal_op_p(low)):
        return True
    elif al_truthy(xae_mac_xam_pfx_p(low)):
        return True
    elif al_truthy(xae_pv_xa_pfx_p(low)):
        if al_truthy(allow_licm):
            return al_bool((xae_pv_licm_pfx_p(low) is None))
        else:
            return True
    else:
        return None

# Rejects forbidden internal compiler symbols appearing in expression value positions.
def xae_pv_bad_val_sym_p(s):
    low = string_downcase(s)
    return (
        True
        if al_equal(low, "__xa_vec_lit")
        else al_or(
            xae_pv_internal_op_p(low),
            lambda: al_or(
                xae_mac_xam_pfx_p(low),
                lambda: (al_bool((xae_pv_licm_pfx_p(low) is None)) if al_truthy(xae_pv_xa_pfx_p(low)) else None)
            )
        )
    )

# Rejects forbidden internal compiler symbols in call-head position (permitting __xa_vec_lit and shielded hygienic builtin aliases).
def xae_pv_bad_op_head_p(s):
    low = string_downcase(s)
    return al_or(
        xae_pv_internal_op_p(low),
        lambda: al_or(
            xae_mac_xam_pfx_p(low),
            lambda: (
                True
                if ((al_len(low) >= 8) and al_equal(al_sub(low, 0, 8), "__xae_b_"))
                else (
                    (
                        al_bool((not al_equal(low, "__xa_vec_lit"))) and
                        al_bool((xae_shielded_bi_alias_name(low) is None))
                    )
                    if al_truthy(xae_pv_xa_pfx_p(low))
                    else None
                )
            )
        )
    )

# Raises the compiler-parity error for forbidden internal compiler operators in user code.
def xae_pv_forbid(s):
    return xae_raise(("Forbidden internal compiler op in user code: " + s))

# Recognizes case default clause heads else and t for duplicate-else detection.
def xae_pv_case_else_p(hd):
    if (symbolp(hd) is None):
        return None
    else:
        nm = str(hd)
        return (al_equal(nm, "else") or al_equal(nm, "t"))

# Identifies special forms whose argument list shape is validated up front before execution.
def xae_pv_shape_special_p(hn):
    return xae_pv_member(hn, [
        "if",
        "let",
        "par-let",
        "let*",
        "quote",
        "setq",
        "while",
        "lambda",
        "bind",
        "mv-let",
        "case",
        "cond",
        "defvar",
        "match",
        "def",
        "defun",
        "def-",
        "defun-local",
        "return-val",
        "progn",
        "and",
        "or",
        "with-arena",
        "catch-return",
        "values",
        "future",
        "->>"
    ])

# Validates that every let/par-let/let* binding entry is a proper 2-element (lhs init) pair.
def xae_pv_shape_let_bnds(bnds, hn):
    if (bnds is None):
        return True
    elif (pairp(bnds) is None):
        return xae_raise(("Malformed " + hn + " bindings list"))
    else:
        b = head(bnds)
        n = (xae_pv_plen(b, 0) if pairp(b) else -1)
        if (al_equal(n, 2) and
            (al_bool((head(b) is None)) is None) and
            (symbolp(head(b)) or (pairp(head(b)) and symbolp(head(head(b)))))):
            return xae_pv_shape_let_bnds(tail(bnds), hn)
        else:
            return xae_raise(("Invalid " + hn + " binding: " + xae_format_sexp(b)))

# Validates that a parameter/binder list is a proper list of non-nil symbols or (name ...) pairs.
def xae_pv_shape_params(ps):
    if (ps is None):
        return True
    elif (pairp(ps) is None):
        return xae_raise("Malformed argument list")
    else:
        p = head(ps)
        if ((symbolp(p) and (al_bool((p is None)) is None)) or (pairp(p) and symbolp(head(p)))):
            return xae_pv_shape_params(tail(ps))
        else:
            return xae_raise("Malformed argument list")

# Validates case clause shapes, proper datum lists, and rejects duplicate else/t clauses.
def xae_pv_shape_case_cls(cls, seen):
    if (cls is None):
        return True
    else:
        cl = head(cls)
        if (pairp(cl) is None):
            return xae_raise("Malformed case clauses")
        elif (xae_pv_plen(cl, 0) < 1):
            return xae_raise("Malformed case clauses")
        elif (pairp(head(cl)) and (xae_pv_plen(head(cl), 0) < 0)):
            return xae_raise("Malformed case datum list")
        elif al_truthy(xae_pv_case_else_p(head(cl))):
            if al_truthy(seen):
                return xae_raise("Duplicate else clause in case")
            else:
                return xae_pv_shape_case_cls(tail(cls), True)
        else:
            return xae_pv_shape_case_cls(tail(cls), seen)

# Validates that every cond clause is a non-empty proper list.
def xae_pv_shape_cond_cls(cls):
    if (cls is None):
        return True
    else:
        cl = head(cls)
        if (cl is None):
            return xae_raise("Empty cond clause")
        elif (xae_pv_plen(cl, 0) < 1):
            return xae_raise("Malformed cond clauses")
        else:
            return xae_pv_shape_cond_cls(tail(cls))

# Validates that every match clause is a non-empty proper list.
def xae_pv_shape_match_cls(cls):
    if (cls is None):
        return True
    elif (xae_pv_plen(head(cls), 0) < 1):
        return xae_raise("Malformed match clauses")
    else:
        return xae_pv_shape_match_cls(tail(cls))

# Validates arity and sub-clause structure for case, cond, defvar, match, def*, return-val, future, and ->>.
def xae_pv_shape_form_b(hn, args, n):
    if al_equal(hn, "case"):
        if (n < 1):
            return xae_raise("case requires a key expression")
        else:
            return xae_pv_shape_case_cls(tail(args), None)
    elif al_equal(hn, "cond"):
        return xae_pv_shape_cond_cls(args)
    elif al_equal(hn, "defvar"):
        if (al_equal(n, 2) and symbolp(head(args)) and (al_bool((head(args) is None)) is None)):
            return True
        else:
            return xae_raise("defvar requires name and value")
    elif al_equal(hn, "match"):
        if (n < 1):
            return xae_raise("match requires a scrutinee expression")
        else:
            return xae_pv_shape_match_cls(tail(args))
    elif (al_equal(hn, "def") or
        al_equal(hn, "defun") or
        al_equal(hn, "def-") or
        al_equal(hn, "defun-local")):
        if (n < 3):
            return xae_raise("defun requires name, params, and body")
        else:
            _h = xae_parse_fn_hdr(head(args))
            return xae_pv_shape_params(nth(1, args))
    elif al_equal(hn, "return-val"):
        if (n > 1):
            return xae_raise("return-val expects at most 1 arg")
        else:
            return True
    elif al_equal(hn, "future"):
        if al_equal(n, 1):
            return True
        else:
            return xae_raise("future expects 1 arg")
    elif al_equal(hn, "->>"):
        if (n < 1):
            return xae_raise("Syntax error: ->> requires at least 1 argument")
        else:
            return xae_thread_validate_steps(tail(args))
    else:
        return True

# Validates arity and binder structure for if, let*, quote, setq, while, lambda, and bind/mv-let.
def xae_pv_shape_form_a(hn, args, n):
    if al_equal(hn, "if"):
        if ((n < 2) or (n > 3)):
            return xae_raise("Malformed if")
        else:
            return True
    elif (al_equal(hn, "let") or al_equal(hn, "par-let") or al_equal(hn, "let*")):
        if (n < 2):
            return xae_raise(("Malformed " + hn))
        else:
            return xae_pv_shape_let_bnds(head(args), hn)
    elif al_equal(hn, "quote"):
        if al_equal(n, 1):
            return True
        else:
            return xae_raise("quote expects 1 arg")
    elif al_equal(hn, "setq"):
        if (al_equal(n, 2) is None):
            return xae_raise("Malformed setq")
        elif (symbolp(head(args)) and (al_bool((head(args) is None)) is None)):
            return True
        else:
            return xae_raise(("setq target must be symbol: " + xae_format_sexp(head(args))))
    elif al_equal(hn, "while"):
        if (n < 1):
            return xae_raise("Malformed while")
        else:
            return True
    elif al_equal(hn, "lambda"):
        if (n < 2):
            return xae_raise("lambda requires params and body")
        else:
            _r = xae_reject_typed_binders(head(args))
            return xae_pv_shape_params(head(args))
    elif (al_equal(hn, "bind") or al_equal(hn, "mv-let")):
        if (n < 3):
            return xae_raise("mv-let requires vars, producer, and body")
        else:
            _r = xae_reject_typed_binders(head(args))
            return xae_pv_shape_params(head(args))
    else:
        return xae_pv_shape_form_b(hn, args, n)

# Rejects impure setq/while/defvar up front and delegates remaining special-form shape checks.
def xae_pv_shape_form(hn, args):
    if (al_equal(hn, "setq") or al_equal(hn, "while") or al_equal(hn, "defvar")):
        return xae_raise(("Pure error: Alien is strictly pure; " + hn + " is not supported"))
    else:
        return xae_pv_shape_form_c(hn, args)

# Verifies proper argument lists on recognized special forms before dispatching shape validation.
def xae_pv_shape_form_c(hn, args):
    if al_truthy(xae_pv_shape_special_p(hn)):
        n = xae_pv_plen(args, 0)
        if (n < 0):
            return xae_raise(("Malformed " + hn + ": improper argument list"))
        else:
            return xae_pv_shape_form_a(hn, args, n)
    else:
        return True

# declarations (type names, binder heads): every symbol is checked as a binder name
def xae_pv_decl(d):
    if symbolp(d):
        if al_truthy(xae_pv_bad_bind_p(str(d), None)):
            return xae_pv_forbid(str(d))
        else:
            return True
    elif pairp(d):
        return xae_pv_decl_list(d)
    else:
        return True

# Walks a declaration list or dotted pair validating every symbol with xae-pv-decl.
def xae_pv_decl_list(d):
    if pairp(d):
        _a = xae_pv_decl(head(d))
        return xae_pv_decl_list(tail(d))
    elif (d is None):
        return True
    else:
        return xae_pv_decl(d)

# Recursively runs up-front program validation over every expression in a list.
def xae_pv_exprs(xs, istop):
    if pairp(xs):
        _a = xae_pv_expr(head(xs), istop)
        return xae_pv_exprs(tail(xs), istop)
    elif (xs is None):
        return True
    else:
        return xae_pv_expr(xs, istop)

# Validates only the body expressions of case/match clauses (skipping literal keys/patterns).
def xae_pv_clauses_bodies(cls):
    if pairp(cls):
        cl = head(cls)
        _a = (xae_pv_exprs(tail(cl), None) if pairp(cl) else xae_pv_expr(cl, None))
        return xae_pv_clauses_bodies(tail(cls))
    else:
        return True

# Validates both test and body expressions of every cond clause.
def xae_pv_clauses_all(cls):
    if pairp(cls):
        cl = head(cls)
        _a = (xae_pv_exprs(cl, None) if pairp(cl) else xae_pv_expr(cl, None))
        return xae_pv_clauses_all(tail(cls))
    else:
        return True

# Validates recv-match clause timeouts (:after), guards (:when), and bodies while skipping pattern heads.
def xae_pv_recv_clauses(cls):
    if pairp(cls):
        cl = head(cls)
        _a = (
            xae_pv_expr(cl, None)
            if (pairp(cl) is None)
            else (
                lambda pat:
                    (
                        (lambda _b: xae_pv_exprs(tail(cl), None))(xae_pv_exprs(tail(pat), None))
                        if (pairp(pat) and symbolp(head(pat)) and al_equal(string_downcase(str(head(pat))), ":after"))
                        else (
                            lambda rest:
                                xae_pv_exprs((
                                    tail(rest)
                                    if (pairp(rest) and symbolp(head(rest)) and al_equal(string_downcase(str(head(rest))), ":when"))
                                    else rest
                                ), None)
                        )(tail(cl))
                    )
            )(head(cl))
        )
        return xae_pv_recv_clauses(tail(cls))
    else:
        return True

# Validates let/par-let/let* binding names against forbidden internal symbols and checks initializer expressions.
def xae_pv_let_bnds(bnds):
    if pairp(bnds):
        b = head(bnds)
        _a = ((
            lambda v:
                (
                    lambda _n:
                        xae_pv_exprs(tail(b), None)
                )(((xae_pv_forbid(str(v)) if al_truthy(xae_pv_bad_bind_p(str(v), True)) else True) if symbolp(v) else ((
                        lambda _h:
                            xae_pv_decl_list(tail(v))
                    )((xae_pv_forbid(str(head(v))) if al_truthy(xae_pv_bad_bind_p(str(head(v)), True)) else True)) if (pairp(v) and symbolp(head(v))) else (xae_pv_decl(v) if pairp(v) else True))))
        )(head(b)) if pairp(b) else (xae_pv_forbid(str(b)) if (symbolp(b) and al_truthy(xae_pv_bad_bind_p(str(b), True))) else True))
        return xae_pv_let_bnds(tail(bnds))
    else:
        return True

# Validates lambda/mv-let/bind/export binder lists against forbidden internal symbols.
def xae_pv_syms_or_exprs(xs, allow_licm):
    if (xs is None):
        return True
    elif (pairp(xs) is None):
        if symbolp(xs):
            if al_truthy(xae_pv_bad_bind_p(str(xs), allow_licm)):
                return xae_pv_forbid(str(xs))
            else:
                return True
        else:
            return xae_pv_expr(xs, None)
    else:
        x = head(xs)
        _a = (
            (xae_pv_forbid(str(x)) if al_truthy(xae_pv_bad_bind_p(str(x), allow_licm)) else True)
            if symbolp(x)
            else xae_pv_expr(x, None)
        )
        return xae_pv_syms_or_exprs(tail(xs), allow_licm)

# Validates def/defun typed parameter lists (plain, (name type), or (name type pred)) against forbidden internal names.
def xae_pv_typed_params(ps):
    if (ps is None):
        return True
    elif (pairp(ps) is None):
        if (symbolp(ps) and al_truthy(xae_pv_bad_bind_p(str(ps), None))):
            return xae_pv_forbid(str(ps))
        else:
            return True
    else:
        p = head(ps)
        _a = ((xae_pv_forbid(str(p)) if al_truthy(xae_pv_bad_bind_p(str(p), None)) else True) if symbolp(p) else ((
            lambda _n, _t:
                xae_pv_expr(nth(2, p), None)
        )((
                (xae_pv_forbid(str(head(p))) if al_truthy(xae_pv_bad_bind_p(str(head(p)), None)) else True)
                if symbolp(head(p))
                else xae_pv_decl(head(p))
            ), xae_pv_decl(head(tail(p)))) if (pairp(p) and pairp(tail(p)) and pairp(tail(tail(p))) and (tail(tail(tail(p))) is None)) else (xae_pv_decl(p) if pairp(p) else True)))
        return xae_pv_typed_params(tail(ps))

# Checks whether a def parameter list has valid bare-symbol, (name type), or (name type pred) entries.
def xae_pv_param_list_p(ps):
    if (ps is None):
        return True
    elif (pairp(ps) is None):
        return None
    else:
        p = head(ps)
        if (symbolp(p) or
            (pairp(p) and symbolp(head(p)) and pairp(tail(p)) and (tail(tail(p)) is None)) or
            (pairp(p) and
                symbolp(head(p)) and
                pairp(tail(p)) and
                pairp(tail(tail(p))) and
                (tail(tail(tail(p))) is None))):
            return xae_pv_param_list_p(tail(ps))
        else:
            return None

# Validates a top-level def/defun name (or generic header), parameter list, optional -> return type, and body expressions.
def xae_pv_def_form(args):
    fn = (xae_def_hdr_name(head(args)) if pairp(args) else None)
    if ((not (fn is None)) and pairp(tail(args)) and al_truthy(xae_pv_param_list_p(nth(1, args)))):
        _f = (xae_pv_forbid(str(fn)) if al_truthy(xae_pv_bad_bind_p(str(fn), None)) else True)
        _tp = (xae_pv_decl_list(tail(head(args))) if pairp(head(args)) else True)
        _p = xae_pv_typed_params(nth(1, args))
        rest = tail(tail(args))
        if (pairp(rest) and symbolp(head(rest)) and al_equal(str(head(rest)), "->") and pairp(tail(rest))):
            _r = xae_pv_decl(nth(1, rest))
            return xae_pv_exprs(tail(tail(rest)), None)
        else:
            return xae_pv_exprs(rest, None)
    else:
        return xae_pv_exprs(args, None)

# Dispatches AST validation for lambda, bind, setq/defvar, top-level defs, struct/data/type, export, and module forms.
def xae_pv_form_b(hn, args, istop):
    if (al_equal(hn, "lambda") or al_equal(hn, "mv-let") or al_equal(hn, "bind")):
        if pairp(args):
            _a = xae_pv_syms_or_exprs(head(args), None)
            return xae_pv_exprs(tail(args), None)
        else:
            return xae_pv_exprs(args, None)
    elif (al_equal(hn, "setq") or al_equal(hn, "defvar")):
        if (pairp(args) and symbolp(head(args))):
            if al_truthy(xae_pv_bad_bind_p(str(head(args)), al_equal(hn, "setq"))):
                return xae_pv_forbid(str(head(args)))
            else:
                return xae_pv_exprs(tail(args), None)
        else:
            return xae_pv_exprs(args, None)
    elif (al_truthy(istop) and al_equal(hn, "progn")):
        return xae_pv_exprs(args, True)
    elif (al_truthy(istop) and
        (al_equal(hn, "defun") or
            al_equal(hn, "def") or
            al_equal(hn, "def-") or
            al_equal(hn, "defun-local"))):
        return xae_pv_def_form(args)
    elif (al_truthy(istop) and
        (al_equal(hn, "defstruct") or al_equal(hn, "struct") or al_equal(hn, "data"))):
        return xae_pv_decl_list(args)
    elif (al_truthy(istop) and al_equal(hn, "type")):
        n = xae_pv_plen(args, 0)
        if (not al_equal(n, 2)):
            return xae_raise("Type error: malformed type alias (expected (type Name Target) or (type (Name T ...) Target))")
        else:
            _h = xae_parse_type_alias_hdr(head(args))
            return xae_pv_decl_list(args)
    elif (al_truthy(istop) and al_equal(hn, "export")):
        return xae_pv_syms_or_exprs(args, None)
    elif (al_truthy(istop) and al_equal(hn, "module")):
        return xae_pv_exprs((tail(args) if pairp(args) else args), True)
    else:
        return xae_pv_exprs(args, None)

# Walks elements of a quasiquote list during up-front program validation.
def xae_pv_qq_list(xs, depth):
    if pairp(xs):
        _a = xae_pv_qq_walk(head(xs), depth)
        return xae_pv_qq_list(tail(xs), depth)
    elif (xs is None):
        return True
    else:
        return xae_pv_qq_walk(xs, depth)

# Walks elements of a quasiquote vector during up-front program validation.
def xae_pv_qq_vec(v, i, n, depth):
    if (i >= n):
        return True
    else:
        _a = xae_pv_qq_walk(al_at(v, i), depth)
        return xae_pv_qq_vec(v, al_wrap((i + 1)), n, depth)

# Tracks quasiquote nesting depth so only depth-0 unquote/unquote-splicing holes are validated as code.
def xae_pv_qq_walk(e, depth):
    if vecp(e):
        return xae_pv_qq_vec(e, 0, al_len(e), depth)
    elif (pairp(e) is None):
        return True
    else:
        hd = head(e)
        tl = tail(e)
        if symbolp(hd):
            hn = string_downcase(str(hd))
            if ((al_equal(hn, "unquote") or al_equal(hn, "unquote-splicing")) and
                pairp(tl) and
                (tail(tl) is None)):
                if al_num_eq(depth, 0):
                    return xae_pv_expr(head(tl), None)
                else:
                    return xae_pv_qq_walk(head(tl), al_wrap((depth - 1)))
            elif (al_equal(hn, "quasiquote") and pairp(tl) and (tail(tl) is None)):
                return xae_pv_qq_walk(head(tl), al_wrap((depth + 1)))
            else:
                _a = xae_pv_qq_walk(hd, depth)
                return xae_pv_qq_list(tl, depth)
        else:
            _a = xae_pv_qq_walk(hd, depth)
            return xae_pv_qq_list(tl, depth)

# Duplicate binder / case-key checks (mirror of the compiler's xa-chk-dup-form; same messages)
# Extracts the bare symbol name from a plain or (name ...) binder form for duplicate-binder checking.
def xae_pv_binder_name(b):
    if symbolp(b):
        return b
    elif (pairp(b) and symbolp(head(b))):
        return head(b)
    else:
        return None

# Rejects case-insensitive duplicate parameter or variable names in def/lambda/bind/mv-let forms.
def xae_pv_dup_binders(xs, seen, what, ctx):
    if (pairp(xs) is None):
        return True
    else:
        nm = xae_pv_binder_name(head(xs))
        if (nm is None):
            return xae_pv_dup_binders(tail(xs), seen, what, ctx)
        else:
            key = string_downcase(str(nm))
            if (key in seen):
                return xae_raise(("Duplicate " + what + " " + str(nm) + " in " + ctx))
            else:
                return xae_pv_dup_binders(tail(xs), map_put(seen, key, True), what, ctx)

# Rejects case-insensitive duplicate binding names in let and par-let forms.
def xae_pv_dup_let_bnds(bnds, seen, hn):
    if (pairp(bnds) is None):
        return True
    else:
        b = head(bnds)
        nm = (xae_pv_binder_name(head(b)) if pairp(b) else xae_pv_binder_name(b))
        if (nm is None):
            return xae_pv_dup_let_bnds(tail(bnds), seen, hn)
        else:
            key = string_downcase(str(nm))
            if (key in seen):
                return xae_raise(("Duplicate binding " + str(nm) + " in " + hn))
            else:
                return xae_pv_dup_let_bnds(tail(bnds), map_put(seen, key, True), hn)

# Encodes a case datum with a type prefix (y:/n:/s:/o:) so distinct types with matching string forms do not collide.
def xae_pv_case_key_tag(k):
    if (k is None):
        return "o:nil"
    elif symbolp(k):
        return ("y:" + string_downcase(str(k)))
    elif numberp(k):
        return ("n:" + str(k))
    elif stringp(k):
        return ("s:" + k)
    else:
        return ("o:" + str(k))

# Checks a clause's case keys against already-seen tags, raising on duplicate case keys.
def xae_pv_case_keys(ks, seen):
    if (pairp(ks) is None):
        return seen
    else:
        tag = xae_pv_case_key_tag(head(ks))
        if (tag in seen):
            return xae_raise(("Duplicate case key " + ("nil" if (head(ks) is None) else str(head(ks)))))
        else:
            return xae_pv_case_keys(tail(ks), map_put(seen, tag, True))

# Scans all non-else clauses of a case form to reject duplicate datum keys across arms.
def xae_pv_case_dups(cls, seen):
    if (pairp(cls) is None):
        return True
    else:
        cl = head(cls)
        if (pairp(cl) and (xae_pv_case_else_p(head(cl)) is None)):
            hd = head(cl)
            return xae_pv_case_dups(tail(cls), xae_pv_case_keys((hd if pairp(hd) else (None if (hd is None) else [hd])), seen))
        else:
            return xae_pv_case_dups(tail(cls), seen)

# Dispatches up-front duplicate binder and duplicate case-key checks for binding and case forms.
def xae_pv_dup_form(hn, args):
    if (al_equal(hn, "def") or
        al_equal(hn, "defun") or
        al_equal(hn, "def-") or
        al_equal(hn, "defun-local")):
        fn = (xae_def_hdr_name(head(args)) if pairp(args) else None)
        if ((not (fn is None)) and pairp(tail(args))):
            return xae_pv_dup_binders(nth(1, args), {}, "parameter", str(fn))
        else:
            return True
    elif al_equal(hn, "lambda"):
        if pairp(args):
            return xae_pv_dup_binders(head(args), {}, "parameter", "lambda")
        else:
            return True
    elif (al_equal(hn, "bind") or al_equal(hn, "mv-let")):
        if pairp(args):
            return xae_pv_dup_binders(head(args), {}, "variable", hn)
        else:
            return True
    elif (al_equal(hn, "let") or al_equal(hn, "par-let")):
        if pairp(args):
            return xae_pv_dup_let_bnds(head(args), {}, hn)
        else:
            return True
    elif (al_equal(hn, "case") and pairp(args)):
        return xae_pv_case_dups(tail(args), {})
    else:
        return True

# Validates one special form or call expression for shape, duplicates, forbidden ops, and sub-expressions.
def xae_pv_form(hd, hn, args, istop):
    _shape = xae_pv_shape_form(hn, args)
    _dup = (True if al_equal(hn, "quote") else xae_pv_dup_form(hn, args))
    if al_equal(hn, "quote"):
        return True
    elif al_equal(hn, "quasiquote"):
        if (pairp(args) and (tail(args) is None)):
            return xae_pv_qq_walk(head(args), 0)
        else:
            return xae_raise("quasiquote expects 1 arg")
    elif al_equal(hn, "__xa_vec_lit"):
        if (xae_pv_plen(args, 0) < 0):
            return xae_raise("Malformed vector literal: improper argument list")
        else:
            return True
    elif al_truthy(xae_pv_bad_op_head_p(hn)):
        return xae_pv_forbid(str(hd))
    elif (al_equal(hn, "let") or al_equal(hn, "par-let") or al_equal(hn, "let*")):
        if pairp(args):
            _a = xae_pv_let_bnds(head(args))
            return xae_pv_exprs(tail(args), None)
        else:
            return xae_pv_exprs(args, None)
    elif al_equal(hn, "cond"):
        return xae_pv_clauses_all(args)
    elif (al_equal(hn, "case") or al_equal(hn, "match")):
        if pairp(args):
            _a = xae_pv_expr(head(args), None)
            return xae_pv_clauses_bodies(tail(args))
        else:
            return xae_pv_exprs(args, None)
    elif al_equal(hn, "recv-match"):
        return xae_pv_recv_clauses(args)
    else:
        return xae_pv_form_b(hn, args, istop)

# Recursively validates a single expression node for forbidden symbols and malformed special forms.
def xae_pv_expr(e, istop):
    if symbolp(e):
        if ((al_bool((e is None)) is None) and al_truthy(xae_pv_bad_val_sym_p(str(e)))):
            return xae_pv_forbid(str(e))
        else:
            return True
    elif (pairp(e) is None):
        return True
    elif symbolp(head(e)):
        return xae_pv_form(head(e), string_downcase(str(head(e))), tail(e), istop)
    else:
        return xae_pv_exprs(e, None)

# Entry point running full up-front compiler-parity program validation across top-level forms.
def xae_prevalidate(forms):
    return xae_pv_exprs(forms, True)

# Pre-macro internal-op scan (runs even when defmacro is present so unexpanded
# defmacro bodies, discarded macro args, and def/def- __xam_* names are checked).
# Walks a quasiquote list during the pre-macro internal-op scan.
def xae_pvi_qq_list(xs, depth):
    if pairp(xs):
        _a = xae_pvi_qq_walk(head(xs), depth)
        return xae_pvi_qq_list(tail(xs), depth)
    elif (xs is None):
        return True
    else:
        return xae_pvi_qq_walk(xs, depth)

# Walks a quasiquote vector during the pre-macro internal-op scan.
def xae_pvi_qq_vec(v, i, n, depth):
    if (i >= n):
        return True
    else:
        _a = xae_pvi_qq_walk(al_at(v, i), depth)
        return xae_pvi_qq_vec(v, al_wrap((i + 1)), n, depth)

# Tracks quasiquote nesting depth during the pre-macro scan to check depth-0 unquote holes for forbidden ops.
def xae_pvi_qq_walk(e, depth):
    if vecp(e):
        return xae_pvi_qq_vec(e, 0, al_len(e), depth)
    elif (pairp(e) is None):
        return True
    else:
        hd = head(e)
        tl = tail(e)
        if symbolp(hd):
            hn = string_downcase(str(hd))
            if ((al_equal(hn, "unquote") or al_equal(hn, "unquote-splicing")) and
                pairp(tl) and
                (tail(tl) is None)):
                if al_num_eq(depth, 0):
                    return xae_pvi_expr(head(tl))
                else:
                    return xae_pvi_qq_walk(head(tl), al_wrap((depth - 1)))
            elif (al_equal(hn, "quasiquote") and pairp(tl) and (tail(tl) is None)):
                return xae_pvi_qq_walk(head(tl), al_wrap((depth + 1)))
            else:
                _a = xae_pvi_qq_walk(hd, depth)
                return xae_pvi_qq_list(tl, depth)
        else:
            _a = xae_pvi_qq_walk(hd, depth)
            return xae_pvi_qq_list(tl, depth)

# Checks let/par-let/let* bindings for forbidden __xa_/__xam_ symbols before macro expansion runs.
def xae_pvi_let_bnds(bnds):
    if pairp(bnds):
        b = head(bnds)
        _a = ((
            lambda v:
                (
                    lambda _n:
                        xae_pvi_list(tail(b))
                )(((xae_pv_forbid(str(v)) if al_truthy(xae_pv_bad_bind_p(str(v), True)) else True) if symbolp(v) else ((
                        lambda _h:
                            xae_pv_decl_list(tail(v))
                    )((xae_pv_forbid(str(head(v))) if al_truthy(xae_pv_bad_bind_p(str(head(v)), True)) else True)) if (pairp(v) and symbolp(head(v))) else (xae_pv_decl(v) if pairp(v) else True))))
        )(head(b)) if pairp(b) else (xae_pv_forbid(str(b)) if (symbolp(b) and al_truthy(xae_pv_bad_bind_p(str(b), True))) else True))
        return xae_pvi_let_bnds(tail(bnds))
    else:
        return True

# Runs the pre-macro internal-op scan across every form in a list.
def xae_pvi_list(xs):
    if pairp(xs):
        _a = xae_pvi_expr(head(xs))
        return xae_pvi_list(tail(xs))
    elif (xs is None):
        return True
    else:
        return xae_pvi_expr(xs)

# Rejects forbidden internal prefixes in defmacro parameter lists before macro registration.
def xae_pvi_mac_params(ps):
    if (ps is None):
        return True
    elif symbolp(ps):
        low = string_downcase(str(ps))
        if (al_truthy(xae_pv_xa_pfx_p(low)) or
            al_truthy(xae_mac_xam_pfx_p(low)) or
            al_truthy(xae_pv_internal_op_p(low))):
            return xae_pv_forbid(str(ps))
        else:
            return True
    elif pairp(ps):
        _a = xae_pvi_mac_params(head(ps))
        return xae_pvi_mac_params(tail(ps))
    else:
        return True

# Rejects forbidden internal prefixes in def/defun parameter names, types, and refinement predicates pre-macro.
def xae_pvi_def_params(ps):
    if (ps is None):
        return True
    elif symbolp(ps):
        if al_truthy(xae_pv_bad_bind_p(str(ps), None)):
            return xae_pv_forbid(str(ps))
        else:
            return True
    elif pairp(ps):
        p = head(ps)
        _a = ((xae_pv_forbid(str(p)) if al_truthy(xae_pv_bad_bind_p(str(p), None)) else True) if symbolp(p) else ((
            lambda _n, _t:
                xae_pvi_list(tail(tail(p)))
        )((
                (xae_pv_forbid(str(head(p))) if al_truthy(xae_pv_bad_bind_p(str(head(p)), None)) else True)
                if symbolp(head(p))
                else xae_pv_decl(head(p))
            ), xae_pv_decl(head(tail(p)))) if (pairp(p) and pairp(tail(p)) and pairp(tail(tail(p)))) else (xae_pv_decl(p) if pairp(p) else True)))
        return xae_pvi_def_params(tail(ps))
    else:
        return True

# Pre-macro AST walker rejecting forbidden internal ops and malformed quote/quasiquote/vector literals even in unexpanded code.
def xae_pvi_expr(e):
    if symbolp(e):
        if ((not (e is None)) and al_truthy(xae_pv_bad_val_sym_p(str(e)))):
            return xae_pv_forbid(str(e))
        else:
            return True
    elif (not pairp(e)):
        return True
    elif symbolp(head(e)):
        hd = head(e)
        hn = string_downcase(str(hd))
        tl = tail(e)
        if al_equal(hn, "quote"):
            if (pairp(tl) and (tail(tl) is None)):
                return True
            else:
                return xae_raise("Malformed quote: expects 1 argument")
        elif al_equal(hn, "__xa_vec_lit"):
            if (xae_pv_plen(tl, 0) < 0):
                return xae_raise("Malformed vector literal: improper argument list")
            else:
                return True
        elif al_equal(hn, "quasiquote"):
            if (pairp(tl) and (tail(tl) is None)):
                return xae_pvi_qq_walk(head(tl), 0)
            else:
                return xae_raise("quasiquote expects 1 arg")
        elif al_truthy(xae_pv_bad_op_head_p(hn)):
            return xae_pv_forbid(str(hd))
        elif (al_equal(hn, "let") or al_equal(hn, "par-let") or al_equal(hn, "let*")):
            if pairp(tl):
                _a = xae_pvi_let_bnds(head(tl))
                return xae_pvi_list(tail(tl))
            else:
                return xae_pvi_list(tl)
        elif al_equal(hn, "defmacro"):
            _n = (
                xae_pv_forbid(str(head(tl)))
                if (pairp(tl) and symbolp(head(tl)) and al_truthy(xae_pv_bad_bind_p(str(head(tl)), None)))
                else True
            )
            if (pairp(tl) and pairp(tail(tl))):
                _p = xae_pvi_mac_params(head(tail(tl)))
                return xae_pvi_list(tail(tail(tl)))
            else:
                return xae_pvi_list((tail(tl) if pairp(tl) else tl))
        elif (al_equal(hn, "def") or
            al_equal(hn, "defun") or
            al_equal(hn, "def-") or
            al_equal(hn, "defun-local")):
            fn = (xae_def_hdr_name(head(tl)) if pairp(tl) else None)
            _n = (
                xae_pv_forbid(str(fn))
                if ((not (fn is None)) and al_truthy(xae_pv_bad_bind_p(str(fn), None)))
                else True
            )
            _tp = (xae_pv_decl_list(tail(head(tl))) if (pairp(tl) and pairp(head(tl))) else True)
            if (pairp(tl) and pairp(tail(tl))):
                _p = xae_pvi_def_params(head(tail(tl)))
                return xae_pvi_list(tail(tail(tl)))
            else:
                return xae_pvi_list((tail(tl) if pairp(tl) else tl))
        else:
            return xae_pvi_list(tl)
    else:
        return xae_pvi_list(e)

# Pre-macro internal-op scan for one top-level form, treating only top-level/module/progn `(type ...)` as declarations.
def xae_pvi_top(e):
    if (pairp(e) and symbolp(head(e))):
        hn = string_downcase(str(head(e)))
        tl = tail(e)
        if al_equal(hn, "type"):
            return xae_pv_decl_list(tl)
        elif al_equal(hn, "progn"):
            return xae_pvi_top_list(tl)
        elif (al_equal(hn, "module") and pairp(tl)):
            return xae_pvi_top_list(tail(tl))
        else:
            return xae_pvi_expr(e)
    else:
        return xae_pvi_expr(e)

# Runs the top-level pre-macro internal-op scan across a sequence of top-level forms.
def xae_pvi_top_list(xs):
    if pairp(xs):
        _a = xae_pvi_top(head(xs))
        return xae_pvi_top_list(tail(xs))
    elif (xs is None):
        return True
    else:
        return xae_pvi_expr(xs)

# Entry point running the pre-macro internal-op scan over a raw program before defmacro expansion.
def xae_pvi_forms(forms):
    return xae_pvi_top_list(forms)

# Evaluates a sequence of top-level forms in order, threading genv and returning the final form's value.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_eval_forms_loop(forms, genv, last):
    if (forms is None):
        return (last, genv)
    else:
        v, ng = xae_eval(head(forms), genv)
        return xae_eval_forms_loop(tail(forms), ng, v)

# Adds one non-&rest parameter or binding symbol into a macro-shadowing lexical map.
def xae_mac_bind_one(p, lex):
    s = (head(p) if pairp(p) else p)
    if (symbolp(s) and (not (s is None)) and (not al_eq(s, sym("&rest")))):
        return map_put(lex, string_downcase(str(s)), True)
    else:
        return lex

# Adds a proper or dotted parameter list into a macro-shadowing lexical map.
def xae_mac_bind_ps(ps, lex):
    if (ps is None):
        return lex
    elif pairp(ps):
        return xae_mac_bind_ps(tail(ps), xae_mac_bind_one(head(ps), lex))
    else:
        return xae_mac_bind_one(ps, lex)

# Fast-path check testing whether a program (including inside modules) defines any defmacro.
def xae_has_defmacro_p(forms):
    if (forms is None):
        return None
    elif (pairp(head(forms)) and symbolp(head(head(forms)))):
        hn = string_downcase(str(head(head(forms))))
        if al_equal(hn, "defmacro"):
            return True
        elif (al_equal(hn, "module") and pairp(tail(head(forms))) and pairp(tail(tail(head(forms))))):
            return al_or(xae_has_defmacro_p(tail(tail(head(forms)))), lambda: xae_has_defmacro_p(tail(forms)))
        else:
            return xae_has_defmacro_p(tail(forms))
    else:
        return xae_has_defmacro_p(tail(forms))

# Detects !cap annotations on defmacro bodies so impure macros can be rejected.
def xae_mac_cap_spec_p(x):
    return al_or(xae_sym_bang_p(x), lambda: (xae_sym_bang_p(head(x)) if pairp(x) else None))

# Checks whether a symbol carries the reserved __xam_ internal macro-expander prefix.
def xae_mac_xam_pfx_p(s):
    low = string_downcase(s)
    return (al_bool((al_len(low) >= 6)) and al_equal(al_sub(low, 0, 6), "__xam_"))

# Lists special forms, contract/proof keywords, and reserved prefixes that cannot be named by defmacro.
def xae_mac_reserved_p(hn):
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
                                                                                                                        al_equal(hn, "type") or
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
                                                                                                                                                                                                        (al_bool((al_len(hn) >= 5)) and al_equal(al_sub(hn, 0, 5), "__xa_")) or
                                                                                                                                                                                                        (
                                                                                                                                                                                                            (al_bool((al_len(hn) >= 6)) and al_equal(al_sub(hn, 0, 6), "__xam_")) or
                                                                                                                                                                                                            (
                                                                                                                                                                                                                (al_bool((al_len(hn) >= 7)) and al_equal(al_sub(hn, 0, 7), "xa-std-")) or
                                                                                                                                                                                                                (al_bool((al_len(hn) >= 8)) and al_equal(al_sub(hn, 0, 8), "xa-pvec-"))
                                                                                                                                                                                                            )
                                                                                                                                                                                                        )
                                                                                                                                                                                                    )
                                                                                                                                                                                                )
                                                                                                                                                                                            )
                                                                                                                                                                                        )
                                                                                                                                                                                    )
                                                                                                                                                                                )
                                                                                                                                                                            )
                                                                                                                                                                        )
                                                                                                                                                                    )
                                                                                                                                                                )
                                                                                                                                                            )
                                                                                                                                                        )
                                                                                                                                                    )
                                                                                                                                                )
                                                                                                                                            )
                                                                                                                                        )
                                                                                                                                    )
                                                                                                                                )
                                                                                                                            )
                                                                                                                        )
                                                                                                                    )
                                                                                                                )
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Parses the numeric expansion id out of a __mg_<id>_... gensym name, returning -1 if malformed.
def xae_mac_mgid_loop(s, i, n, acc):
    if (i >= n):
        return -1
    else:
        c = al_at(s, i)
        if al_num_eq(c, 95):
            if (i > 5):
                return acc
            else:
                return -1
        elif ((c >= 48) and (c <= 57)):
            return xae_mac_mgid_loop(s, al_wrap((i + 1)), n, ((acc * 10) + al_wrap((c - 48))))
        else:
            return -1

# Collects all __mg_<id>_... gensym symbols passed into a macro via its arguments as legitimate pass-throughs.
def xae_mac_mg_collect(stk: list[Any], am: XaeStrSet) -> XaeStrSet:
    if (stk is None):
        return am
    else:
        x = head(stk)
        rem = tail(stk)
        if symbolp(x):
            s = string_downcase(str(x))
            if ((al_len(s) >= 7) and
                al_equal(al_sub(s, 0, 5), "__mg_") and
                (xae_mac_mgid_loop(s, 5, al_len(s), 0) >= 0)):
                return xae_mac_mg_collect(rem, map_put(am, s, True))
            else:
                return xae_mac_mg_collect(rem, am)
        elif pairp(x):
            return xae_mac_mg_collect(cons(head(x), cons(tail(x), rem)), am)
        elif vecp(x):
            return xae_mac_mg_collect(xae_push_vec_work(x, al_wrap((al_len(x) - 1)), rem), am)
        else:
            return xae_mac_mg_collect(rem, am)

# Macro output may only contain gensym-prefixed (__mg_<id>_...) symbols that this expansion generated itself
# (id == its own expansion id) or that were handed to it in its arguments; anything else is a forged name.
# Inserts a list of allowed keys into a membership set map.
def xae_mac_ids_put[K](ids: list[K], am: dict[K, bool]) -> dict[K, bool]:
    if (ids is None):
        return am
    else:
        return xae_mac_ids_put(tail(ids), map_put(am, head(ids), True))

# a name derived from a received/defined gensym: the full name followed by a suffix whose first character is not alphanumeric
def xae_mac_derived_p(s: str, am: XaeStrSet, i: int, n: int) -> bool:
    if (i >= n):
        return None
    elif al_truthy((
        lambda c:
            al_bool((not (((c >= 48) and (c <= 57)) or ((c >= 97) and (c <= 122)) or ((c >= 65) and (c <= 90)))))
    )(al_at(s, i))):
        if (al_sub(s, 0, i) in am):
            return True
        else:
            return xae_mac_derived_p(s, am, al_wrap((i + 1)), n)
    else:
        return xae_mac_derived_p(s, am, al_wrap((i + 1)), n)

# Audits macro expansion output, rejecting emitted __xa_/__xam_ internals and forged/colliding __mg_ gensyms; returns updated global gensym map.
def xae_mac_chk_out_loop(stk: list[Any], args, mid, am, dids: XaeStrList, gm: dict[str, Any]) -> dict[str, Any]:
    if (stk is None):
        return gm
    else:
        x = head(stk)
        rem = tail(stk)
        if symbolp(x):
            s = string_downcase(str(x))
            if (((al_len(s) >= 5) and al_equal(al_sub(s, 0, 5), "__xa_")) or
                ((al_len(s) >= 6) and al_equal(al_sub(s, 0, 6), "__xam_"))):
                return xae_raise(("Macro output cannot emit internal symbol " + str(x)))
            elif ((al_len(s) >= 7) and al_equal(al_sub(s, 0, 5), "__mg_")):
                id = xae_mac_mgid_loop(s, 5, al_len(s), 0)
                if (id < 0):
                    return xae_mac_chk_out_loop(rem, args, mid, am, dids, gm)
                elif al_num_eq(id, mid):
                    return xae_mac_chk_out_loop(rem, args, mid, am, dids, map_put(gm, s, mid))
                else:
                    am2 = (xae_mac_ids_put(dids, xae_mac_mg_collect([args], {})) if numberp(am) else am)
                    if (s in am2):
                        return xae_mac_chk_out_loop(rem, args, mid, am2, dids, gm)
                    elif (al_truthy(xae_mac_derived_p(s, am2, 7, al_len(s))) and
                        al_truthy((lambda ow: (al_bool((ow is None)) or al_equal(ow, mid)))(gm.get(s)))):
                        return xae_mac_chk_out_loop(rem, args, mid, am2, dids, map_put(gm, s, mid))
                    else:
                        return xae_raise(("Macro output cannot emit reserved gensym symbol " + str(x)))
            else:
                return xae_mac_chk_out_loop(rem, args, mid, am, dids, gm)
        elif pairp(x):
            if (symbolp(head(x)) and
                al_truthy((
                    lambda sh:
                        (al_equal(sh, "__xa_vec_lit") or al_bool((not (xae_shielded_bi_alias_name(sh) is None))))
                )(string_downcase(str(head(x)))))):
                return xae_mac_chk_out_loop(cons(tail(x), rem), args, mid, am, dids, gm)
            else:
                return xae_mac_chk_out_loop(cons(head(x), cons(tail(x), rem)), args, mid, am, dids, gm)
        elif vecp(x):
            return xae_mac_chk_out_loop(xae_push_vec_work(x, al_wrap((al_len(x) - 1)), rem), args, mid, am, dids, gm)
        else:
            return xae_mac_chk_out_loop(rem, args, mid, am, dids, gm)

# Verifies user source code contains no forbidden __xam_ internal macro symbols.
def xae_mac_chk_no_xam(stk):
    if (stk is None):
        return True
    else:
        x = head(stk)
        rem = tail(stk)
        if symbolp(x):
            if al_truthy(xae_mac_xam_pfx_p(str(x))):
                return xae_raise(("Forbidden internal macro symbol in user code: " + str(x)))
            else:
                return xae_mac_chk_no_xam(rem)
        elif pairp(x):
            return xae_mac_chk_no_xam(cons(head(x), cons(tail(x), rem)))
        elif vecp(x):
            return xae_mac_chk_no_xam(xae_push_vec_work(x, al_wrap((al_len(x) - 1)), rem))
        else:
            return xae_mac_chk_no_xam(rem)

# Parses defmacro fixed and &rest/dotted parameters, rejecting reserved, internal, and duplicate names.
def xae_mac_parse_params(ps, seen, fixed, mname):
    if (ps is None):
        return cons(reverse(fixed), None)
    elif symbolp(ps):
        pn = string_downcase(str(ps))
        if (al_equal(pn, "nil") or
            al_equal(pn, "t") or
            al_equal(pn, "&rest") or
            al_truthy(xae_mac_xam_pfx_p(pn)) or
            al_truthy(xae_pv_bad_bind_p(pn, None))):
            return xae_raise(("Invalid defmacro rest parameter in " + mname))
        elif (pn in seen):
            return xae_raise(("Duplicate defmacro parameter " + pn + " in " + mname))
        else:
            return cons(reverse(fixed), ps)
    elif pairp(ps):
        p = head(ps)
        tl = tail(ps)
        if ((symbolp(p) is None) or (p is None) or al_eq(p, True)):
            return xae_raise(("Invalid defmacro parameter in " + mname))
        else:
            pn = string_downcase(str(p))
            if al_equal(pn, "&rest"):
                if ((not pairp(tl)) or
                    (not (tail(tl) is None)) or
                    (not symbolp(head(tl))) or
                    (head(tl) is None) or
                    al_eq(head(tl), True)):
                    return xae_raise(("Malformed &rest parameter in defmacro " + mname))
                else:
                    rn = string_downcase(str(head(tl)))
                    if (al_equal(rn, "&rest") or
                        al_truthy(xae_mac_xam_pfx_p(rn)) or
                        al_truthy(xae_pv_bad_bind_p(rn, None))):
                        return xae_raise(("Invalid &rest parameter name in defmacro " + mname))
                    elif (rn in seen):
                        return xae_raise(("Duplicate defmacro parameter " + rn + " in " + mname))
                    else:
                        return cons(reverse(fixed), head(tl))
            elif (al_truthy(xae_mac_xam_pfx_p(pn)) or al_truthy(xae_pv_bad_bind_p(pn, None))):
                return xae_raise(("Invalid defmacro parameter " + pn + " in " + mname))
            elif (pn in seen):
                return xae_raise(("Duplicate defmacro parameter " + pn + " in " + mname))
            else:
                return xae_mac_parse_params(tl, map_put(seen, pn, True), cons(p, fixed), mname)
    else:
        return xae_raise(("Malformed parameter list in defmacro " + mname))

# Rewrites auto-gensym foo# symbols inside quasiquoted vectors within a defmacro body.
def xae_mac_rw_gs_vec(v, i, n, depth, acc):
    if (i >= n):
        return vec(*reverse(acc))
    else:
        return xae_mac_rw_gs_vec(v, al_wrap((i + 1)), n, depth, cons(xae_mac_rw_gs(al_at(v, i), True, depth), acc))

# Rewrites depth-0 quasiquoted foo# symbols into ,(sym (cat "__mg_" (str __xam_mid) "_foo")) hygiene forms.
def xae_mac_rw_gs(form, in_qq, depth):
    if symbolp(form):
        if (al_truthy(in_qq) and al_num_eq(depth, 0)):
            st = str(form)
            n = al_len(st)
            if ((n >= 2) and al_num_eq(al_at(st, al_wrap((n - 1))), 35)):
                return [
                    sym("unquote"),
                    [
                        sym("sym"),
                        [sym("cat"), "__mg_", [sym("str"), sym("__xam_mid")], ("_" + al_sub(st, 0, al_wrap((n - 1))))]
                    ]
                ]
            else:
                return form
        else:
            return form
    elif vecp(form):
        if al_truthy(in_qq):
            return xae_mac_rw_gs_vec(form, 0, al_len(form), depth, None)
        else:
            return form
    elif (not pairp(form)):
        return form
    else:
        hd = head(form)
        tl = tail(form)
        if (not al_truthy(in_qq)):
            if (symbolp(hd) and
                al_truthy((lambda hn: (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")))(string_downcase(str(hd))))):
                return form
            elif (symbolp(hd) and
                al_equal(string_downcase(str(hd)), "quasiquote") and
                pairp(tl) and
                (tail(tl) is None)):
                return [hd, xae_mac_rw_gs(head(tl), True, 0)]
            else:
                return cons(xae_mac_rw_gs(hd, None, 0), xae_mac_rw_gs(tl, None, 0))
        elif (symbolp(hd) and
            al_truthy((
                lambda hn:
                    (al_equal(hn, "unquote") or al_equal(hn, "unquote-splicing"))
            )(string_downcase(str(hd)))) and
            pairp(tl) and
            (tail(tl) is None)):
            if al_num_eq(depth, 0):
                return [hd, xae_mac_rw_gs(head(tl), None, 0)]
            else:
                return [hd, xae_mac_rw_gs(head(tl), True, al_wrap((depth - 1)))]
        elif (symbolp(hd) and
            al_equal(string_downcase(str(hd)), "quasiquote") and
            pairp(tl) and
            (tail(tl) is None)):
            return [hd, xae_mac_rw_gs(head(tl), True, al_wrap((depth + 1)))]
        else:
            return cons(xae_mac_rw_gs(hd, True, depth), xae_mac_rw_gs(tl, True, depth))

# Parses the numeric expansion id from a __mg_<id>_... symbol while scanning macro definitions and inputs.
def xae_mac_parse_mg_id(s, i, n, acc):
    if (i >= n):
        return -1
    else:
        c = al_at(s, i)
        if al_num_eq(c, 95):
            if (i > 5):
                return acc
            else:
                return -1
        elif ((c >= 48) and (c <= 57)):
            return xae_mac_parse_mg_id(s, al_wrap((i + 1)), n, ((acc * 10) + al_wrap((c - 48))))
        else:
            return -1

# Collects all pre-existing __mg_<id>_... symbol names embedded in a defmacro's own definition body.
def xae_mac_mg_ids(stk, acc):
    if (stk is None):
        return acc
    else:
        x = head(stk)
        rem = tail(stk)
        if symbolp(x):
            s = string_downcase(str(x))
            n = al_len(s)
            v = (xae_mac_parse_mg_id(s, 5, n, 0) if ((n > 6) and al_equal(al_sub(s, 0, 5), "__mg_")) else -1)
            return xae_mac_mg_ids(rem, (cons(s, acc) if (v >= 0) else acc))
        elif pairp(x):
            return xae_mac_mg_ids(cons(head(x), cons(tail(x), rem)), acc)
        elif vecp(x):
            return xae_mac_mg_ids(xae_push_vec_work(x, al_wrap((al_len(x) - 1)), rem), acc)
        else:
            return xae_mac_mg_ids(rem, acc)

# Finds the highest __mg_<id>_... expansion id already present in source so fresh gensym ids never collide.
def xae_mac_max_mg(stk, best):
    if (stk is None):
        return best
    else:
        x = head(stk)
        rem = tail(stk)
        if symbolp(x):
            s = string_downcase(str(x))
            n = al_len(s)
            if ((n > 6) and al_equal(al_sub(s, 0, 5), "__mg_")):
                v = xae_mac_parse_mg_id(s, 5, n, 0)
                return xae_mac_max_mg(rem, (v if (v > best) else best))
            else:
                return xae_mac_max_mg(rem, best)
        elif pairp(x):
            return xae_mac_max_mg(cons(head(x), cons(tail(x), rem)), best)
        elif vecp(x):
            return xae_mac_max_mg(xae_push_vec_work(x, al_wrap((al_len(x) - 1)), rem), best)
        else:
            return xae_mac_max_mg(rem, best)

# Checks whether any depth-0 unquote hole inside a quasiquoted vector references a macro in mset.
def xae_mac_uses_code_qq_vec(v, i, n, depth, mset, lex):
    if (i >= n):
        return None
    elif al_truthy(xae_mac_uses_code_qq(al_at(v, i), depth, mset, lex)):
        return True
    else:
        return xae_mac_uses_code_qq_vec(v, al_wrap((i + 1)), n, depth, mset, lex)

# Walks a quasiquote template to detect unshadowed macro references inside evaluated unquote holes.
def xae_mac_uses_code_qq(form, depth, mset, lex):
    if vecp(form):
        return xae_mac_uses_code_qq_vec(form, 0, al_len(form), depth, mset, lex)
    elif (not pairp(form)):
        return None
    else:
        hd = head(form)
        tl = tail(form)
        if (symbolp(hd) and
            al_truthy((
                lambda hn:
                    (al_equal(hn, "unquote") or al_equal(hn, "unquote-splicing"))
            )(string_downcase(str(hd)))) and
            pairp(tl) and
            (tail(tl) is None)):
            if al_num_eq(depth, 0):
                return xae_mac_uses_code([cons(head(tl), lex)], mset)
            else:
                return xae_mac_uses_code_qq(head(tl), al_wrap((depth - 1)), mset, lex)
        elif (symbolp(hd) and
            al_equal(string_downcase(str(hd)), "quasiquote") and
            pairp(tl) and
            (tail(tl) is None)):
            return xae_mac_uses_code_qq(head(tl), al_wrap((depth + 1)), mset, lex)
        else:
            return al_or(
                xae_mac_uses_code_qq(hd, depth, mset, lex),
                lambda: xae_mac_uses_code_qq(tl, depth, mset, lex)
            )

# Pushes each sub-expression paired with the current lexical map onto the macro-usage search work stack.
def xae_mac_push_lex(xs, lex, stk):
    if (xs is None):
        return stk
    elif pairp(xs):
        return xae_mac_push_lex(tail(xs), lex, cons(cons(head(xs), lex), stk))
    else:
        return cons(cons(xs, lex), stk)

# Pushes let/let*/par-let initializers with appropriate shadowing maps onto the macro-usage work stack.
def xae_mac_uses_let_bnds(bnds, lex, blex, is_star, stk):
    if (not pairp(bnds)):
        return cons(stk, blex)
    else:
        b = head(bnds)
        if (pairp(b) and pairp(tail(b)) and (tail(tail(b)) is None)):
            return xae_mac_uses_let_bnds(tail(bnds), lex, xae_mac_bind_one(head(b), blex), is_star, cons(cons(head(tail(b)), (blex if al_truthy(is_star) else lex)), stk))
        else:
            nb = (xae_mac_bind_one(head(b), blex) if pairp(b) else xae_mac_bind_one(b, blex))
            return xae_mac_uses_let_bnds(tail(bnds), lex, nb, is_star, stk)

# Pushes case clause bodies (skipping literal keys) onto the macro-usage work stack.
def xae_mac_uses_case_cls(cls, lex, stk):
    if (not pairp(cls)):
        return stk
    else:
        cl = head(cls)
        return xae_mac_uses_case_cls(tail(cls), lex, (xae_mac_push_lex(tail(cl), lex, stk) if pairp(cl) else stk))

# Pushes match/recv-match arm bodies (and :after timeouts) with pattern-bound shadowing onto the work stack.
def xae_mac_uses_match_cls(cls, isrecv, lex, stk):
    if (not pairp(cls)):
        return stk
    else:
        cl = head(cls)
        if (not pairp(cl)):
            return xae_mac_uses_match_cls(tail(cls), isrecv, lex, stk)
        else:
            pat = head(cl)
            crem = tail(cl)
            if (al_truthy(isrecv) and
                pairp(pat) and
                symbolp(head(pat)) and
                al_equal(string_downcase(str(head(pat))), ":after") and
                pairp(tail(pat))):
                return xae_mac_uses_match_cls(tail(cls), isrecv, lex, cons(cons(head(tail(pat)), lex), xae_mac_push_lex(crem, lex, stk)))
            else:
                nlex = xae_mac_clause_pat_lex(pat, lex)
                return xae_mac_uses_match_cls(tail(cls), isrecv, lex, xae_mac_push_lex(crem, nlex, stk))

# Scope-aware check testing whether an AST contains any unshadowed reference to a macro in mset.
def xae_mac_uses_code(stk, mset):
    if (stk is None):
        return None
    else:
        it = head(stk)
        rem = tail(stk)
        x = head(it)
        lex = tail(it)
        if symbolp(x):
            sn = string_downcase(str(x))
            if ((sn in mset) and (not (sn in lex))):
                return True
            else:
                return xae_mac_uses_code(rem, mset)
        elif (not pairp(x)):
            return xae_mac_uses_code(rem, mset)
        elif (not symbolp(head(x))):
            return xae_mac_uses_code(xae_mac_push_lex(x, lex, rem), mset)
        else:
            hd = head(x)
            tl = tail(x)
            hn = string_downcase(str(head(x)))
            if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                return xae_mac_uses_code(rem, mset)
            elif (al_equal(hn, "quasiquote") and pairp(tl) and (tail(tl) is None)):
                if al_truthy(xae_mac_uses_code_qq(head(tl), 0, mset, lex)):
                    return True
                else:
                    return xae_mac_uses_code(rem, mset)
            elif ((al_equal(hn, "let") or al_equal(hn, "let*") or al_equal(hn, "par-let")) and pairp(tl)):
                pr = xae_mac_uses_let_bnds(head(tl), lex, lex, al_equal(hn, "let*"), rem)
                return xae_mac_uses_code(xae_mac_push_lex(tail(tl), tail(pr), head(pr)), mset)
            elif ((al_equal(hn, "mv-let") or al_equal(hn, "bind")) and pairp(tl) and pairp(tail(tl))):
                nlex = xae_mac_bind_ps(head(tl), lex)
                return xae_mac_uses_code(cons(cons(head(tail(tl)), lex), xae_mac_push_lex(tail(tail(tl)), nlex, rem)), mset)
            elif (al_equal(hn, "lambda") and pairp(tl)):
                return xae_mac_uses_code(xae_mac_push_lex(tail(tl), xae_mac_bind_ps(head(tl), lex), rem), mset)
            elif (al_equal(hn, "case") and pairp(tl)):
                return xae_mac_uses_code(cons(cons(head(tl), lex), xae_mac_uses_case_cls(tail(tl), lex, rem)), mset)
            elif (al_equal(hn, "match") and pairp(tl)):
                return xae_mac_uses_code(cons(cons(head(tl), lex), xae_mac_uses_match_cls(tail(tl), None, lex, rem)), mset)
            elif al_equal(hn, "recv-match"):
                return xae_mac_uses_code(xae_mac_uses_match_cls(tl, True, lex, rem), mset)
            else:
                return xae_mac_uses_code(cons(cons(hd, lex), xae_mac_push_lex(tl, lex, rem)), mset)

# Fast syntactic pre-check testing whether any symbol in an AST matches a registered macro name.
def xae_mac_uses_any(stk: list[Any], mset: XaeStrSet) -> bool:
    if (stk is None):
        return None
    else:
        x = head(stk)
        rem = tail(stk)
        if symbolp(x):
            if (string_downcase(str(x)) in mset):
                return True
            else:
                return xae_mac_uses_any(rem, mset)
        elif pairp(x):
            return xae_mac_uses_any(cons(head(x), cons(tail(x), rem)), mset)
        elif vecp(x):
            return xae_mac_uses_any(xae_push_vec_work(x, al_wrap((al_len(x) - 1)), rem), mset)
        else:
            return xae_mac_uses_any(rem, mset)

# Pre-scans top-level defmacro forms to validate names, purity, uniqueness, and parameters before expansion.
def xae_mac_collect_set(forms: list[Any], acc: XaeStrSet) -> XaeStrSet:
    if (forms is None):
        return acc
    else:
        f = head(forms)
        if (pairp(f) and symbolp(head(f)) and al_equal(string_downcase(str(head(f))), "defmacro")):
            if ((not al_truthy(xae_proper_list_p(f))) or
                (xae_proper_list_len_loop(f, 0) < 4) or
                (not symbolp(head(tail(f))))):
                return xae_raise("Malformed defmacro")
            else:
                mn = string_downcase(str(head(tail(f))))
                body = tail(tail(tail(f)))
                if al_truthy(xae_mac_reserved_p(mn)):
                    return xae_raise(("Cannot define defmacro with reserved name: " + mn))
                elif (mn in acc):
                    return xae_raise(("Duplicate defmacro: " + mn))
                elif (pairp(tail(body)) and al_truthy(xae_mac_cap_spec_p(head(body)))):
                    return xae_raise(("defmacro must be pure; capability annotations are not allowed on " + mn))
                else:
                    _p = xae_mac_parse_params(nth(2, f), {}, None, mn)
                    return xae_mac_collect_set(tail(forms), map_put(acc, mn, True))
        else:
            return xae_mac_collect_set(tail(forms), acc)

# Binds macro call arguments to fixed parameters and an optional &rest parameter, raising on arity mismatch.
def xae_mac_bind_args(fixed, rest_sym, args, lenv, mname):
    if (fixed is None):
        if (rest_sym is None):
            if (args is None):
                return lenv
            else:
                return xae_raise(("Macro " + mname + " arity mismatch"))
        else:
            return cons(cons(rest_sym, args), lenv)
    elif (not pairp(args)):
        return xae_raise(("Macro " + mname + " expects more arguments"))
    else:
        return xae_mac_bind_args(tail(fixed), rest_sym, tail(args), cons(cons(head(fixed), head(args)), lenv), mname)

# Executes one defmacro invocation in the sandboxed macro env with a fresh __xam_mid and audits its output against gm.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_mac_apply(mrec, args, mid, menv, gm):
    mname = al_at(mrec, 0)
    fixed = al_at(mrec, 1)
    rest_sym = al_at(mrec, 2)
    body = al_at(mrec, 3)
    lenv0 = [cons(sym("__xam_mid"), mid)]
    nargs = xae_proper_list_len_loop(args, 0)
    nfix = xae_proper_list_len_loop(fixed, 0)
    _arity = (True if (nargs < 0) else (xae_raise(("Macro " + mname + " expects " + str(nfix) + " arg(s)")) if ((rest_sym is None) and (not al_num_eq(nargs, nfix))) else (xae_raise(("Macro " + mname + " expects at least " + str(nfix) + " arg(s)")) if ((not (rest_sym is None)) and (nargs < nfix)) else True)))
    lenv = xae_mac_bind_args(fixed, rest_sym, args, lenv0, mname)
    res, _ng = xae_eval_nt(body, lenv, menv)
    gm2 = xae_mac_chk_out_loop([res], args, mid, 0, al_vec_get_or(mrec, 4, None), gm)
    return (res, gm2)

# Macro-expands a list of expressions left-to-right, threading the gensym counter and total expansion budget.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_mac_exp_list(xs, mmap, lex, mid, tot, menv, acc):
    if (xs is None):
        return (reverse(acc), mid, tot)
    else:
        v, m1, t1 = xae_mac_exp_expr(head(xs), mmap, lex, 0, mid, tot, menv)
        return xae_mac_exp_list(tail(xs), mmap, lex, m1, t1, menv, cons(v, acc))

# Macro-expands unquote holes inside a quasiquoted vector literal.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_mac_exp_qq_vec(v, i, n, depth, mmap, lex, mid, tot, menv, acc):
    if (i >= n):
        return (vec(*reverse(acc)), mid, tot)
    else:
        ev, m1, t1 = xae_mac_exp_qq(al_at(v, i), depth, mmap, lex, mid, tot, menv)
        return xae_mac_exp_qq_vec(v, al_wrap((i + 1)), n, depth, mmap, lex, m1, t1, menv, cons(ev, acc))

# Macro-expands only depth-0 unquote/unquote-splicing holes inside quasiquote templates.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_mac_exp_qq(form, depth, mmap, lex, mid, tot, menv):
    if vecp(form):
        return xae_mac_exp_qq_vec(form, 0, al_len(form), depth, mmap, lex, mid, tot, menv, None)
    elif (not pairp(form)):
        return (form, mid, tot)
    else:
        hd = head(form)
        tl = tail(form)
        if (symbolp(hd) and
            al_truthy((
                lambda hn:
                    (al_equal(hn, "unquote") or al_equal(hn, "unquote-splicing"))
            )(string_downcase(str(hd)))) and
            pairp(tl) and
            (tail(tl) is None)):
            if al_num_eq(depth, 0):
                v, m1, t1 = xae_mac_exp_expr(head(tl), mmap, lex, 0, mid, tot, menv)
                return ([hd, v], m1, t1)
            else:
                v, m1, t1 = xae_mac_exp_qq(head(tl), al_wrap((depth - 1)), mmap, lex, mid, tot, menv)
                return ([hd, v], m1, t1)
        elif (symbolp(hd) and
            al_equal(string_downcase(str(hd)), "quasiquote") and
            pairp(tl) and
            (tail(tl) is None)):
            v, m1, t1 = xae_mac_exp_qq(head(tl), al_wrap((depth + 1)), mmap, lex, mid, tot, menv)
            return ([hd, v], m1, t1)
        else:
            a, m1, t1 = xae_mac_exp_qq(hd, depth, mmap, lex, mid, tot, menv)
            d, m2, t2 = xae_mac_exp_qq(tl, depth, mmap, lex, m1, t1, menv)
            return (cons(a, d), m2, t2)

# Macro-expands let/let*/par-let initializers while tracking sequential vs parallel lexical shadowing of macros.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_mac_exp_let_bnds(bnds, mmap, lex, blex, is_star, mid, tot, menv, acc):
    if (not pairp(bnds)):
        return (reverse(acc), blex, mid, tot)
    else:
        b = head(bnds)
        if (pairp(b) and pairp(tail(b)) and (tail(tail(b)) is None)):
            v, m1, t1 = xae_mac_exp_expr(head(tail(b)), mmap, (blex if al_truthy(is_star) else lex), 0, mid, tot, menv)
            return xae_mac_exp_let_bnds(tail(bnds), mmap, lex, xae_mac_bind_one(head(b), blex), is_star, m1, t1, menv, cons([head(b), v], acc))
        elif (pairp(b) and (tail(b) is None)):
            return xae_mac_exp_let_bnds(tail(bnds), mmap, lex, xae_mac_bind_one(head(b), blex), is_star, mid, tot, menv, cons(b, acc))
        elif symbolp(b):
            return xae_mac_exp_let_bnds(tail(bnds), mmap, lex, xae_mac_bind_one(b, blex), is_star, mid, tot, menv, cons(b, acc))
        else:
            return xae_mac_exp_let_bnds(tail(bnds), mmap, lex, blex, is_star, mid, tot, menv, cons(b, acc))

# Macro-expands test and body forms across all clauses of a cond expression.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_mac_exp_cond(cls, mmap, lex, mid, tot, menv, acc):
    if (not pairp(cls)):
        return (reverse(acc), mid, tot)
    else:
        cl = head(cls)
        if pairp(cl):
            ncl, m1, t1 = xae_mac_exp_list(cl, mmap, lex, mid, tot, menv, None)
            return xae_mac_exp_cond(tail(cls), mmap, lex, m1, t1, menv, cons(ncl, acc))
        else:
            return xae_mac_exp_cond(tail(cls), mmap, lex, mid, tot, menv, cons(cl, acc))

# Macro-expands body expressions of case clauses while leaving datum keys unexpanded.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_mac_exp_case(cls, mmap, lex, mid, tot, menv, acc):
    if (not pairp(cls)):
        return (reverse(acc), mid, tot)
    else:
        cl = head(cls)
        if pairp(cl):
            nb, m1, t1 = xae_mac_exp_list(tail(cl), mmap, lex, mid, tot, menv, None)
            return xae_mac_exp_case(tail(cls), mmap, lex, m1, t1, menv, cons(cons(head(cl), nb), acc))
        else:
            return xae_mac_exp_case(tail(cls), mmap, lex, mid, tot, menv, cons(cl, acc))

# Pushes all elements (and dotted tail) of a pattern list onto the pattern-binder extraction stack.
def xae_mac_push_any(xs, stk):
    if (xs is None):
        return stk
    elif pairp(xs):
        return xae_mac_push_any(tail(xs), cons(head(xs), stk))
    else:
        return cons(xs, stk)

# Extracts pattern-bound variable names into the lexical map so macro calls shadowed by match vars are skipped; a
# nested `else` binds like any name (a bare top-level `else` head is handled by `xae-mac-clause-pat-lex`).
def xae_mac_pat_lex(stk, lex):
    if (stk is None):
        return lex
    else:
        p = head(stk)
        rem = tail(stk)
        if ((p is None) or al_eq(p, True) or numberp(p) or stringp(p)):
            return xae_mac_pat_lex(rem, lex)
        elif symbolp(p):
            s = string_downcase(str(p))
            if al_equal(s, "_"):
                return xae_mac_pat_lex(rem, lex)
            else:
                return xae_mac_pat_lex(rem, map_put(lex, s, True))
        elif pairp(p):
            if (symbolp(head(p)) and (al_eq(head(p), sym("quote")) or al_eq(head(p), sym("__xa_vec_lit")))):
                return xae_mac_pat_lex(rem, lex)
            else:
                return xae_mac_pat_lex(xae_mac_push_any(tail(p), rem), lex)
        else:
            return xae_mac_pat_lex(rem, lex)

# Shadowing scope of one clause pattern: a bare top-level `else` catch-all binds nothing, mirroring the compiler.
def xae_mac_clause_pat_lex(pat, lex):
    if (symbolp(pat) and (not (pat is None)) and al_equal(string_downcase(str(pat)), "else")):
        return lex
    else:
        return xae_mac_pat_lex([pat], lex)

# Macro-expands match/recv-match guards, bodies, and :after timeouts under per-arm pattern-bound scopes.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_mac_exp_match(cls, isrecv, mmap, lex, mid, tot, menv, acc):
    if (not pairp(cls)):
        return (reverse(acc), mid, tot)
    else:
        cl = head(cls)
        if (not (pairp(cl) and pairp(tail(cl)))):
            return xae_mac_exp_match(tail(cls), isrecv, mmap, lex, mid, tot, menv, cons(cl, acc))
        else:
            pat = head(cl)
            crem = tail(cl)
            if (al_truthy(isrecv) and
                pairp(pat) and
                symbolp(head(pat)) and
                al_equal(string_downcase(str(head(pat))), ":after") and
                pairp(tail(pat))):
                nt, m1, t1 = xae_mac_exp_expr(head(tail(pat)), mmap, lex, 0, mid, tot, menv)
                nb, m2, t2 = xae_mac_exp_list(crem, mmap, lex, m1, t1, menv, None)
                return xae_mac_exp_match(tail(cls), isrecv, mmap, lex, m2, t2, menv, cons(cons([head(pat), nt], nb), acc))
            else:
                nlex = xae_mac_clause_pat_lex(pat, lex)
                if (symbolp(head(crem)) and
                    al_equal(string_downcase(str(head(crem))), ":when") and
                    pairp(tail(crem)) and
                    pairp(tail(tail(crem)))):
                    ng, m1, t1 = xae_mac_exp_expr(head(tail(crem)), mmap, nlex, 0, mid, tot, menv)
                    nb, m2, t2 = xae_mac_exp_list(tail(tail(crem)), mmap, nlex, m1, t1, menv, None)
                    return xae_mac_exp_match(tail(cls), isrecv, mmap, lex, m2, t2, menv, cons(cons(pat, cons(head(crem), cons(ng, nb))), acc))
                else:
                    nb, m1, t1 = xae_mac_exp_list(crem, mmap, nlex, mid, tot, menv, None)
                    return xae_mac_exp_match(tail(cls), isrecv, mmap, lex, m1, t1, menv, cons(cons(pat, nb), acc))

# Macro-expands ->> pipeline steps: expands arguments for symbol-headed steps and head+arguments for compound-headed steps.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_mac_exp_tsteps(sts, mmap, lex, mid, tot, menv, acc):
    if (not pairp(sts)):
        return (reverse(acc), mid, tot)
    else:
        st = head(sts)
        if (pairp(st) and symbolp(head(st))):
            na, m1, t1 = xae_mac_exp_list(tail(st), mmap, lex, mid, tot, menv, None)
            return xae_mac_exp_tsteps(tail(sts), mmap, lex, m1, t1, menv, cons(cons(head(st), na), acc))
        elif (pairp(st) and pairp(head(st)) and al_truthy(xae_proper_list_p(st))):
            ns, m1, t1 = xae_mac_exp_list(st, mmap, lex, mid, tot, menv, None)
            return xae_mac_exp_tsteps(tail(sts), mmap, lex, m1, t1, menv, cons(ns, acc))
        else:
            return xae_mac_exp_tsteps(tail(sts), mmap, lex, mid, tot, menv, cons(st, acc))

# Core recursive macro expander enforcing lexical shadowing, depth limit (256), and total count limit (200,000).
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_mac_exp_expr(expr, mmap, lex, step, mid, tot, menv):
    if (not pairp(expr)):
        return (expr, mid, tot)
    elif (al_num_eq(step, 0) and (not al_truthy(xae_mac_uses_any([expr], mmap)))):
        return (expr, mid, tot)
    elif (not al_truthy(xae_proper_list_p(expr))):
        if (symbolp(head(expr)) and
            al_truthy((
                lambda hn:
                    (al_bool((hn in mmap)) and al_bool((not (hn in lex))))
            )(string_downcase(str(head(expr)))))):
            return xae_raise(("Malformed macro call: improper argument list in " + str(head(expr))))
        else:
            return (expr, mid, tot)
    else:
        hd = head(expr)
        args = tail(expr)
        if (not symbolp(hd)):
            return xae_mac_exp_list(expr, mmap, lex, mid, tot, menv, None)
        else:
            hn = string_downcase(str(hd))
            if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                return (expr, mid, tot)
            elif (al_equal(hn, "quasiquote") and pairp(args) and (tail(args) is None)):
                v, m1, t1 = xae_mac_exp_qq(head(args), 0, mmap, lex, mid, tot, menv)
                return ([hd, v], m1, t1)
            elif ((al_equal(hn, "let") or al_equal(hn, "let*") or al_equal(hn, "par-let")) and pairp(args)):
                nb, blex, m1, t1 = xae_mac_exp_let_bnds(head(args), mmap, lex, lex, al_equal(hn, "let*"), mid, tot, menv, None)
                nbody, m2, t2 = xae_mac_exp_list(tail(args), mmap, blex, m1, t1, menv, None)
                return (cons(hd, cons(nb, nbody)), m2, t2)
            elif ((al_equal(hn, "bind") or al_equal(hn, "mv-let")) and pairp(args) and pairp(tail(args))):
                np, m1, t1 = xae_mac_exp_expr(head(tail(args)), mmap, lex, 0, mid, tot, menv)
                nbody, m2, t2 = xae_mac_exp_list(tail(tail(args)), mmap, xae_mac_bind_ps(head(args), lex), m1, t1, menv, None)
                return (cons(hd, cons(head(args), cons(np, nbody))), m2, t2)
            elif (al_equal(hn, "lambda") and pairp(args)):
                nbody, m1, t1 = xae_mac_exp_list(tail(args), mmap, xae_mac_bind_ps(head(args), lex), mid, tot, menv, None)
                return (cons(hd, cons(head(args), nbody)), m1, t1)
            elif al_equal(hn, "cond"):
                ncls, m1, t1 = xae_mac_exp_cond(args, mmap, lex, mid, tot, menv, None)
                return (cons(hd, ncls), m1, t1)
            elif (al_equal(hn, "case") and pairp(args)):
                nk, m1, t1 = xae_mac_exp_expr(head(args), mmap, lex, 0, mid, tot, menv)
                ncls, m2, t2 = xae_mac_exp_case(tail(args), mmap, lex, m1, t1, menv, None)
                return (cons(hd, cons(nk, ncls)), m2, t2)
            elif (al_equal(hn, "match") and pairp(args)):
                ns, m1, t1 = xae_mac_exp_expr(head(args), mmap, lex, 0, mid, tot, menv)
                ncls, m2, t2 = xae_mac_exp_match(tail(args), None, mmap, lex, m1, t1, menv, None)
                return (cons(hd, cons(ns, ncls)), m2, t2)
            elif al_equal(hn, "recv-match"):
                ncls, m1, t1 = xae_mac_exp_match(args, True, mmap, lex, mid, tot, menv, None)
                return (cons(hd, ncls), m1, t1)
            elif (al_equal(hn, "->>") and pairp(args)):
                nf, m1, t1 = xae_mac_exp_expr(head(args), mmap, lex, 0, mid, tot, menv)
                nsts, m2, t2 = xae_mac_exp_tsteps(tail(args), mmap, lex, m1, t1, menv, None)
                return (cons(hd, cons(nf, nsts)), m2, t2)
            elif ((hn in mmap) and (not (hn in lex))):
                if (step >= 256):
                    return xae_raise(("Macro expansion depth limit exceeded in " + hn))
                elif (head(tot) >= 200000):
                    return xae_raise("Macro expansion count limit exceeded")
                else:
                    ex, gm2 = xae_mac_apply(mmap.get(hn), args, mid, menv, tail(tot))
                    return xae_mac_exp_expr(ex, mmap, lex, al_wrap((step + 1)), (mid + 1), cons(al_wrap((head(tot) + 1)), gm2), menv)
            else:
                na, m1, t1 = xae_mac_exp_list(args, mmap, lex, mid, tot, menv, None)
                return (cons(hd, na), m1, t1)

# Repeatedly expands a top-level macro call until its head is no longer a macro, enforcing depth/count limits.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_mac_exp_top_mac(f, mmap, step, mid, tot, menv):
    if (pairp(f) and symbolp(head(f)) and (string_downcase(str(head(f))) in mmap)):
        hn = string_downcase(str(head(f)))
        if (not al_truthy(xae_proper_list_p(f))):
            return xae_raise(("Malformed macro call in " + hn))
        elif (step >= 256):
            return xae_raise(("Macro expansion depth limit exceeded in " + hn))
        elif (head(tot) >= 200000):
            return xae_raise("Macro expansion count limit exceeded")
        else:
            ex, gm2 = xae_mac_apply(mmap.get(hn), tail(f), mid, menv, tail(tot))
            return xae_mac_exp_top_mac(ex, mmap, al_wrap((step + 1)), (mid + 1), cons(al_wrap((head(tot) + 1)), gm2), menv)
    else:
        return (f, mid, tot)

# Macro-expands inline refinement predicates on typed (name type pred) parameters.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_mac_exp_params(ps, mmap, lex, mid, tot, menv, acc):
    if (not pairp(ps)):
        return (reverse(acc), mid, tot)
    else:
        p = head(ps)
        if (pairp(p) and al_num_eq(xae_proper_list_len_loop(p, 0), 3)):
            np, m1, t1 = xae_mac_exp_expr(nth(2, p), mmap, lex, 0, mid, tot, menv)
            return xae_mac_exp_params(tail(ps), mmap, lex, m1, t1, menv, cons([head(p), head(tail(p)), np], acc))
        else:
            return xae_mac_exp_params(tail(ps), mmap, lex, mid, tot, menv, cons(p, acc))

# Re-wraps macro-expanded forms emitted inside a module body with __xa_mod_top ownership tags.
def xae_mac_wrap_mtop_onto(own, xs, acc):
    if (xs is None):
        return acc
    else:
        return xae_mac_wrap_mtop_onto(own, tail(xs), cons([sym("__xa_mod_top"), own, head(xs)], acc))

# Expands top-level forms (splicing progn outputs, rejecting emitted modules, and expanding defs/laws).
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_mac_exp_top_loop(todo, mmap, mid, tot, menv, acc):
    if (todo is None):
        return (reverse(acc), mid, tot)
    else:
        f = head(todo)
        rem = tail(todo)
        if (pairp(f) and symbolp(head(f))):
            hn = string_downcase(str(head(f)))
            if al_equal(hn, "module"):
                return xae_raise("Macro expansion cannot emit (module ...) declarations")
            elif al_equal(hn, "defmacro"):
                if (pairp(tail(f)) and symbolp(head(tail(f))) and (string_downcase(str(head(tail(f)))) in mmap)):
                    return xae_mac_exp_top_loop(rem, mmap, mid, tot, menv, acc)
                elif (al_truthy(xae_mac_uses_any([f], mmap)) and (xae_proper_list_len_loop(f, 0) >= 4)):
                    mlex = xae_mac_bind_ps(nth(2, f), {})
                    nb, m1, t1 = xae_mac_exp_list(tail(tail(tail(f))), mmap, mlex, mid, tot, menv, None)
                    return xae_mac_exp_top_loop(rem, mmap, m1, t1, menv, cons(cons(head(f), cons(head(tail(f)), cons(nth(2, f), nb))), acc))
                else:
                    return xae_mac_exp_top_loop(rem, mmap, mid, tot, menv, cons(f, acc))
            elif (hn in mmap):
                ef, m1, t1 = xae_mac_exp_top_mac(f, mmap, 0, mid, tot, menv)
                if (pairp(ef) and
                    symbolp(head(ef)) and
                    al_equal(string_downcase(str(head(ef))), "progn") and
                    al_truthy(xae_proper_list_p(ef))):
                    return xae_mac_exp_top_loop(append(tail(ef), rem), mmap, m1, t1, menv, acc)
                else:
                    return xae_mac_exp_top_loop(cons(ef, rem), mmap, m1, t1, menv, acc)
            elif (al_equal(hn, "progn") and al_truthy(xae_proper_list_p(f))):
                return xae_mac_exp_top_loop(append(tail(f), rem), mmap, mid, tot, menv, acc)
            elif (al_equal(hn, "struct") or
                al_equal(hn, "defstruct") or
                al_equal(hn, "data") or
                al_equal(hn, "type") or
                al_equal(hn, "export")):
                return xae_mac_exp_top_loop(rem, mmap, mid, tot, menv, cons(f, acc))
            elif (not al_truthy(xae_mac_uses_any([f], mmap))):
                return xae_mac_exp_top_loop(rem, mmap, mid, tot, menv, cons(f, acc))
            elif (al_equal(hn, "__xa_mod_top") and al_num_eq(xae_proper_list_len_loop(f, 0), 3)):
                own = head(tail(f))
                inn = nth(2, f)
                eout, m1, t1 = xae_mac_exp_top_loop([inn], mmap, mid, tot, menv, None)
                return xae_mac_exp_top_loop(rem, mmap, m1, t1, menv, xae_mac_wrap_mtop_onto(own, eout, acc))
            elif ((al_equal(hn, "law") or al_equal(hn, "bidi-law") or al_equal(hn, "verify-theorem")) and
                al_num_eq(xae_proper_list_len_loop(f, 0), 5)):
                lex = xae_mac_bind_ps(nth(2, f), {})
                e1, m1, t1 = xae_mac_exp_expr(nth(3, f), mmap, lex, 0, mid, tot, menv)
                e2, m2, t2 = xae_mac_exp_expr(nth(4, f), mmap, lex, 0, m1, t1, menv)
                return xae_mac_exp_top_loop(rem, mmap, m2, t2, menv, cons([head(f), head(tail(f)), nth(2, f), e1, e2], acc))
            elif ((al_equal(hn, "def") or
                    al_equal(hn, "defun") or
                    al_equal(hn, "def-") or
                    al_equal(hn, "defun-local")) and
                pairp(tail(f)) and
                pairp(tail(tail(f))) and
                pairp(tail(tail(tail(f))))):
                ps = nth(2, f)
                lex = xae_mac_bind_ps(ps, {})
                after = tail(tail(tail(f)))
                has_ret = (
                    pairp(after) and
                    (
                        symbolp(head(after)) and
                        (
                            al_equal(string_downcase(str(head(after))), "->") and
                            (pairp(tail(after)) and pairp(tail(tail(after))))
                        )
                    )
                )
                after1 = (tail(tail(after)) if al_truthy(has_ret) else after)
                has_cap = ((xae_mac_cap_spec_p(head(after1)) if pairp(tail(after1)) else None) if pairp(after1) else None)
                body = (tail(after1) if al_truthy(has_cap) else after1)
                nps, m0, t0 = xae_mac_exp_params(ps, mmap, lex, mid, tot, menv, None)
                nret, m1, t1 = (
    (
        lambda rp, mr, tr:
            ([head(head(tail(after))), rp], mr, tr)
    )(*(xae_mac_exp_expr(head(tail(head(tail(after)))), mmap, map_put(lex, "result", True), 0, m0, t0, menv)))
    if (al_truthy(has_ret) and
        pairp(head(tail(after))) and
        al_num_eq(xae_proper_list_len_loop(head(tail(after)), 0), 2) and
        pairp(head(tail(head(tail(after))))))
    else ((head(tail(after)) if al_truthy(has_ret) else None), m0, t0)
)
                nb, m2, t2 = xae_mac_exp_list(body, mmap, lex, m1, t1, menv, None)
                wcap = (cons(head(after1), nb) if al_truthy(has_cap) else nb)
                wret = (cons(head(after), cons(nret, wcap)) if al_truthy(has_ret) else wcap)
                nf = cons(head(f), cons(head(tail(f)), cons(nps, wret)))
                return xae_mac_exp_top_loop(rem, mmap, m2, t2, menv, cons(nf, acc))
            else:
                ef, m1, t1 = xae_mac_exp_expr(f, mmap, {}, 0, mid, tot, menv)
                return xae_mac_exp_top_loop(rem, mmap, m1, t1, menv, cons(ef, acc))
        else:
            return xae_mac_exp_top_loop(rem, mmap, mid, tot, menv, cons(f, acc))

# Checks whether a def/defun carries a capability annotation so impure helpers are excluded from the macro env.
def xae_mac_def_has_cap_p(f):
    after = tail(tail(tail(f)))
    has_ret = (
        pairp(after) and
        (
            symbolp(head(after)) and
            (
                al_equal(string_downcase(str(head(after))), "->") and
                (pairp(tail(after)) and pairp(tail(tail(after))))
            )
        )
    )
    after1 = (tail(tail(after)) if al_truthy(has_ret) else after)
    return ((xae_mac_cap_spec_p(head(after1)) if pairp(tail(after1)) else None) if pairp(after1) else None)

# Single pass marking helper functions as blocked if they reference any currently blocked macro or helper.
def xae_mac_blocked_pass(forms, blocked, changed):
    if (forms is None):
        return cons(blocked, changed)
    else:
        f = head(forms)
        if (pairp(f) and
            symbolp(head(f)) and
            pairp(tail(f)) and
            (not (xae_def_hdr_name(head(tail(f))) is None))):
            hn = string_downcase(str(head(f)))
            if ((al_equal(hn, "def") or
                    al_equal(hn, "defun") or
                    al_equal(hn, "def-") or
                    al_equal(hn, "defun-local")) and
                pairp(tail(tail(f))) and
                pairp(tail(tail(tail(f))))):
                nm = string_downcase(str(xae_def_hdr_name(head(tail(f)))))
                hlex = xae_mac_bind_ps(nth(2, f), {})
                if ((not (nm in blocked)) and
                    al_truthy(xae_mac_uses_code(xae_mac_push_lex(tail(tail(tail(f))), hlex, None), blocked))):
                    return xae_mac_blocked_pass(tail(forms), map_put(blocked, nm, True), True)
                else:
                    return xae_mac_blocked_pass(tail(forms), blocked, changed)
            else:
                return xae_mac_blocked_pass(tail(forms), blocked, changed)
        else:
            return xae_mac_blocked_pass(tail(forms), blocked, changed)

# Computes the transitive closure of definitions depending on active macros so wave expansion orders dependencies.
def xae_mac_blocked_closure(forms, blocked):
    r = xae_mac_blocked_pass(forms, blocked, None)
    if al_truthy(tail(r)):
        return xae_mac_blocked_closure(forms, head(r))
    else:
        return head(r)

# Evaluates a pure helper or type form into the sandboxed macro env, skipping forms that depend on unexpanded macro types.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_mac_try_eval(f, menv):
    res = catch_return(lambda: (lambda _v, ng: cons(xae_ok_sentinel, ng))(*(xae_eval(f, menv))))
    if (pairp(res) and al_eq(head(res), xae_ok_sentinel)):
        return tail(res)
    else:
        return menv

# Registers unblocked defmacros and evaluates unblocked pure helpers/types into the sandboxed macro environment.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_mac_prep_wave(forms, blocked, menv, mmap):
    if (forms is None):
        return (menv, mmap)
    else:
        f = head(forms)
        if (pairp(f) and symbolp(head(f))):
            hn = string_downcase(str(head(f)))
            if al_equal(hn, "defmacro"):
                mname = string_downcase(str(head(tail(f))))
                raw_body = tail(tail(tail(f)))
                body0 = (head(raw_body) if (tail(raw_body) is None) else cons(sym("progn"), raw_body))
                mlex = xae_mac_bind_ps(nth(2, f), {})
                if al_truthy(xae_mac_uses_code([cons(body0, mlex)], blocked)):
                    return xae_mac_prep_wave(tail(forms), blocked, menv, mmap)
                else:
                    _nx = xae_mac_chk_no_xam([f])
                    ps = xae_mac_parse_params(nth(2, f), {}, None, mname)
                    body1 = xae_mac_rw_gs(body0, None, 0)
                    return xae_mac_prep_wave(tail(forms), blocked, menv, map_put(mmap, mname, [mname, head(ps), tail(ps), body1, xae_mac_mg_ids([body0], None)]))
            elif (al_equal(hn, "def") or
                al_equal(hn, "defun") or
                al_equal(hn, "def-") or
                al_equal(hn, "defun-local")):
                fnm = (xae_def_hdr_name(head(tail(f))) if pairp(tail(f)) else None)
                nm = (string_downcase(str(fnm)) if (not (fnm is None)) else "")
                if (al_truthy(xae_mac_xam_pfx_p(nm)) or
                    al_truthy(xae_mac_def_has_cap_p(f)) or
                    (pairp(tail(tail(f))) and
                        pairp(tail(tail(tail(f)))) and
                        al_truthy(xae_mac_uses_code(xae_mac_push_lex(tail(tail(tail(f))), xae_mac_bind_ps(nth(2, f), {}), None), blocked)))):
                    return xae_mac_prep_wave(tail(forms), blocked, menv, mmap)
                else:
                    return xae_mac_prep_wave(tail(forms), blocked, xae_mac_try_eval(f, menv), mmap)
            elif (al_equal(hn, "struct") or
                al_equal(hn, "defstruct") or
                al_equal(hn, "data") or
                al_equal(hn, "type")):
                if al_truthy(xae_mac_uses_code([cons(f, {})], blocked)):
                    return xae_mac_prep_wave(tail(forms), blocked, menv, mmap)
                else:
                    return xae_mac_prep_wave(tail(forms), blocked, xae_mac_try_eval(f, menv), mmap)
            else:
                return xae_mac_prep_wave(tail(forms), blocked, menv, mmap)
        else:
            return xae_mac_prep_wave(tail(forms), blocked, menv, mmap)

# Rejects programs that define the same symbol as both a function and a defmacro.
def xae_mac_chk_fn_clash(forms, mset):
    if (not pairp(forms)):
        return True
    else:
        f = head(forms)
        if (pairp(f) and
            symbolp(head(f)) and
            pairp(tail(f)) and
            (not (xae_def_hdr_name(head(tail(f))) is None))):
            hn = string_downcase(str(head(f)))
            nm = string_downcase(str(xae_def_hdr_name(head(tail(f)))))
            if ((al_equal(hn, "def") or
                    al_equal(hn, "defun") or
                    al_equal(hn, "def-") or
                    al_equal(hn, "defun-local")) and
                (nm in mset)):
                return xae_raise(("Name defined as both a function and a macro: " + nm))
            else:
                return xae_mac_chk_fn_clash(tail(forms), mset)
        else:
            return xae_mac_chk_fn_clash(tail(forms), mset)

# Iterates multi-wave macro expansion (up to 16 meta-passes) until no defmacro forms remain or a cycle is detected.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_mac_run_waves(forms, start_id, pass_num):
    if (not al_truthy(xae_has_defmacro_p(forms))):
        return forms
    elif (pass_num >= 16):
        return xae_raise("Macro expansion meta-pass limit exceeded (max 16)")
    else:
        all_mset = xae_mac_collect_set(forms, {})
        _clash = xae_mac_chk_fn_clash(forms, all_mset)
        blocked = xae_mac_blocked_closure(forms, all_mset)
        menv0 = xae_make_pure_env()
        menv1 = xae_genv_with_structs(menv0, xae_prescan_type_decls_soft(forms, xae_genv_structs(menv0)))
        menv, mmap = xae_mac_prep_wave(forms, blocked, menv1, {})
        if al_num_eq(al_len(mmap), 0):
            return xae_raise("Macro dependency cycle: no defmacro can expand without another active defmacro")
        else:
            nforms, nid, _tot = xae_mac_exp_top_loop(forms, mmap, start_id, cons(0, xae_mac_mg_collect([forms], {})), menv, None)
            return xae_mac_run_waves(nforms, nid, al_wrap((pass_num + 1)))

# Pre-macro privacy audit checking that no form (including defmacro bodies) references another module's private symbols.
def xae_mod_chk_all_privs_pre(forms, privmap):
    if (al_num_eq(al_len(privmap), 0) or (forms is None)):
        return True
    else:
        f = head(forms)
        if (pairp(f) and symbolp(head(f))):
            hn = string_downcase(str(head(f)))
            if (al_equal(hn, "__xa_mod_top") and
                pairp(tail(f)) and
                pairp(tail(tail(f))) and
                (tail(tail(tail(f))) is None)):
                xae_mod_chk_priv_stk([nth(2, f)], privmap, head(tail(f)))
                return xae_mod_chk_all_privs_pre(tail(forms), privmap)
            elif ((al_equal(hn, "def") or
                    al_equal(hn, "defun") or
                    al_equal(hn, "def-") or
                    al_equal(hn, "defun-local") or
                    al_equal(hn, "defmacro")) and
                pairp(tail(f)) and
                (not (xae_def_hdr_name(head(tail(f))) is None))):
                xae_mod_chk_priv_stk(tail(tail(f)), privmap, xae_mod_priv_of_fn(str(xae_def_hdr_name(head(tail(f))))))
                return xae_mod_chk_all_privs_pre(tail(forms), privmap)
            elif (al_equal(hn, "type") and pairp(tail(f)) and (not (xae_def_hdr_name(head(tail(f))) is None))):
                xae_mod_chk_priv_stk(tail(tail(f)), privmap, xae_mod_priv_of_fn(str(xae_def_hdr_name(head(tail(f))))))
                return xae_mod_chk_all_privs_pre(tail(forms), privmap)
            elif (al_equal(hn, "struct") or al_equal(hn, "defstruct") or al_equal(hn, "data")):
                return xae_mod_chk_all_privs_pre(tail(forms), privmap)
            else:
                xae_mod_chk_priv_stk([f], privmap, None)
                return xae_mod_chk_all_privs_pre(tail(forms), privmap)
        else:
            xae_mod_chk_priv_stk([f], privmap, None)
            return xae_mod_chk_all_privs_pre(tail(forms), privmap)

# Normalize f64 literals in code position -> (quote <f64>) before macro expansion
# (matching the compiler's xa-norm-vec-lits AST view while keeping vecp as vecp).
# Iteratively scans an AST to check whether any f64 literal is present before running normalization.
def xae_nfl_has_f64(stk):
    if (stk is None):
        return None
    else:
        x = head(stk)
        if pairp(x):
            return xae_nfl_has_f64(cons(head(x), cons(tail(x), tail(stk))))
        elif vecp(x):
            return xae_nfl_has_f64(xae_push_vec_work(x, al_wrap((al_len(x) - 1)), tail(stk)))
        elif f64p(x):
            return True
        else:
            return xae_nfl_has_f64(tail(stk))

# Pushes vector elements in index order paired with their normalization mode onto the iterative f64-literal stack.
def xae_nfl_push_vec_elems(v, i, mode, acc):
    if (i < 0):
        return acc
    else:
        return xae_nfl_push_vec_elems(v, al_wrap((i - 1)), mode, cons(cons(mode, al_at(v, i)), acc))

# Collects pair-chain elements in reverse order for iterative f64-literal AST traversal.
def xae_nfl_rev_kids(x, acc):
    if pairp(x):
        return xae_nfl_rev_kids(tail(x), cons(head(x), acc))
    else:
        return acc

# Pushes reversed list children onto the f64-literal normalization stack with distinct modes for positions 0, 1, and >=2.
def xae_nfl_pk3(rev, i, ma, mb, mc, stk):
    if (rev is None):
        return stk
    else:
        return xae_nfl_pk3(tail(rev), al_wrap((i - 1)), ma, mb, mc, cons(cons((ma if al_num_eq(i, 0) else (mb if al_num_eq(i, 1) else mc)), head(rev)), stk))

# Counts cons cells along the spine of a possibly improper list for iterative f64-literal reconstruction.
def xae_nfl_list_len(x, n):
    if pairp(x):
        return xae_nfl_list_len(tail(x), al_wrap((n + 1)))
    else:
        return n

# Returns the terminating tail (nil or dotted cdr) of a pair chain for f64-literal reconstruction.
def xae_nfl_list_tail(x):
    if pairp(x):
        return xae_nfl_list_tail(tail(x))
    else:
        return x

# Pops n reconstructed child values from a value stack onto a target tail (list or dotted atom).
def xae_nfl_pop_n(n: int, vals: list[Any], acc) -> tuple[Any, Any]:
    if al_num_eq(n, 0):
        return cons(acc, vals)
    else:
        return xae_nfl_pop_n(al_wrap((n - 1)), tail(vals), cons(head(vals), acc))

# Wraps an f64 literal as (quote x) in code position, leaves it bare in quoted data, and rejects it as a case key.
def xae_nfl_f64_atom(kind, x):
    if al_num_eq(kind, 4):
        return x
    elif al_num_eq(kind, 6):
        return xae_raise("Float literal not allowed as a case key (case keys are symbols, integers and strings; compare floats with f64= in an if)")
    else:
        return [sym("quote"), x]

# Keeps case-key rejection mode inside vectors while treating all other vector contents as quoted data.
def xae_nfl_vec_mode(kind):
    if al_num_eq(kind, 6):
        return kind
    else:
        return 4

# Selects child traversal modes (code, quoted data, case clause, case key) based on parent mode and head symbol.
def xae_nfl_modes(kind, hn):
    if al_num_eq(kind, 4):
        return [4, 4, 4]
    elif al_num_eq(kind, 6):
        return [6, 6, 6]
    elif al_num_eq(kind, 5):
        return [6, 1, 1]
    elif al_equal(hn, "quote"):
        return [1, 4, 4]
    elif al_equal(hn, "case"):
        return [1, 1, 5]
    elif al_equal(hn, "__xa_vec_lit"):
        return [4, 4, 4]
    else:
        return [1, 1, 1]

# Expands a pair node into child work items and a reconstruction frame on the iterative f64-literal normalizer stack.
def xae_nfl_visit_pair(kind, x, stk, vals):
    n = xae_nfl_list_len(x, 0)
    tl = xae_nfl_list_tail(x)
    hn = (string_downcase(str(head(x))) if symbolp(head(x)) else "")
    md = xae_nfl_modes(kind, hn)
    stk1 = (
        cons(cons(nth(2, md), tl), cons(cons(7, n), stk))
        if ((not (tl is None)) and (al_num_eq(kind, 4) or (al_num_eq(kind, 6) and f64p(tl))))
        else cons(cons(2, cons(n, tl)), stk)
    )
    return xae_nfl_loop(xae_nfl_pk3(xae_nfl_rev_kids(x, None), al_wrap((n - 1)), head(md), nth(1, md), nth(2, md), stk1), vals)

# Dispatches a single node (pair, vector, f64, or other atom) during iterative f64-literal normalization.
def xae_nfl_visit(kind, x, stk, vals):
    if pairp(x):
        return xae_nfl_visit_pair(kind, x, stk, vals)
    elif vecp(x):
        n = al_len(x)
        return xae_nfl_loop(xae_nfl_push_vec_elems(x, al_wrap((n - 1)), xae_nfl_vec_mode(kind), cons(cons(3, n), stk)), vals)
    elif f64p(x):
        return xae_nfl_loop(stk, cons(xae_nfl_f64_atom(kind, x), vals))
    else:
        return xae_nfl_loop(stk, cons(x, vals))

# Iterative stack machine normalizing code-position f64 literals to (quote <f64>) and rejecting float case keys.
def xae_nfl_loop(stk, vals):
    if (stk is None):
        return head(vals)
    else:
        fr = head(stk)
        kind = head(fr)
        x = tail(fr)
        if al_num_eq(kind, 2):
            pr = xae_nfl_pop_n(head(x), vals, tail(x))
            return xae_nfl_loop(tail(stk), cons(head(pr), tail(pr)))
        elif al_num_eq(kind, 3):
            pr = xae_nfl_pop_n(x, vals, None)
            return xae_nfl_loop(tail(stk), cons(vec(*head(pr)), tail(pr)))
        elif al_num_eq(kind, 7):
            pr = xae_nfl_pop_n(x, tail(vals), head(vals))
            return xae_nfl_loop(tail(stk), cons(head(pr), tail(pr)))
        else:
            return xae_nfl_visit(kind, x, tail(stk), vals)

# Fast-path entry normalizing code-position f64 literals only when the program actually contains an f64 value.
def xae_norm_f64_lits(forms):
    if al_truthy(xae_nfl_has_f64([forms])):
        return xae_nfl_loop([cons(1, forms)], None)
    else:
        return forms

# macro-time helper copies only serve the macro expansion: drop them from the expanded program
def xae_mh_copy_form_p(f):
    fnm = (
        xae_def_hdr_name(head(tail(f)))
        if (pairp(f) and symbolp(head(f)) and pairp(tail(f)))
        else None
    )
    return (
        (
            al_bool((string_find(string_downcase(str(fnm)), "/__xa_mh_", 0) >= 0))
            if al_truthy((
                lambda hn:
                    (
                        al_equal(hn, "def") or
                        (al_equal(hn, "defun") or (al_equal(hn, "def-") or al_equal(hn, "defun-local")))
                    )
            )(string_downcase(str(head(f)))))
            else None
        )
        if (not (fnm is None))
        else None
    )

# Strips temporary /__xa_mh_* macro-time helper copies out of the form list after macro expansion completes.
def xae_mh_strip_loop(forms, acc):
    if (forms is None):
        return reverse(acc)
    elif al_truthy(xae_mh_copy_form_p(head(forms))):
        return xae_mh_strip_loop(tail(forms), acc)
    else:
        return xae_mh_strip_loop(tail(forms), cons(head(forms), acc))

# Full program pipeline: normalize f64 lits, prevalidate, expand modules & macros, enforce privacy, prescan types, and eval.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_eval_program(forms0, genv):
    forms = xae_norm_f64_lits(forms0)
    _nxam = (xae_mac_chk_no_xam(forms) if al_truthy(xae_has_defmacro_p(forms)) else True)
    hasmac = xae_has_defmacro_p(forms)
    _pv0 = (xae_pvi_forms(forms) if al_truthy(hasmac) else xae_prevalidate(forms))
    hasm = xae_mod_has_forms_p(forms)
    mpr = (xae_expand_modules_with_privs(forms) if al_truthy(hasm) else cons(forms, {}))
    expanded0 = head(mpr)
    privmap = tail(mpr)
    _pchk0 = (xae_mod_chk_all_privs_pre(expanded0, privmap) if al_truthy(hasm) else True)
    expanded1 = (
        xae_mac_run_waves(expanded0, (xae_mac_max_mg([expanded0], 0) + 1), 0)
        if al_truthy(xae_has_defmacro_p(expanded0))
        else expanded0
    )
    expanded = (
        xae_mod_enforce_privs_loop(xae_mh_strip_loop(expanded1, None), privmap, None)
        if al_truthy(hasm)
        else expanded1
    )
    _pv1 = (xae_prevalidate(expanded) if al_truthy(hasmac) else True)
    smap1 = xae_prescan_type_decls_loop(expanded, xae_genv_structs(genv))
    _tchk = xae_validate_top_types(expanded, smap1)
    g1 = xae_genv_with_structs(genv, smap1)
    return xae_eval_forms_loop(expanded, g1, None)

# Builtin handler for xa-jit-call evaluating forms in a fresh isolated env and invoking only a newly defined user closure.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_b_xa_jit_call(args, genv):
    xae_arity3(args, "xa-jit-call")
    forms = head(args)
    fn_name = xae_expect_str(head(tail(args)), "xa-jit-call")
    call_args = nth(2, args)
    xae_check_proper_list(forms, "xa-jit-call")
    xae_check_proper_list(call_args, "xa-jit-call")
    jit_env0 = xae_genv_with_nest_try(xae_genv_with_try_depth(xae_make_env(), xae_genv_try_depth(genv)), xae_genv_nest_try(genv))
    fn_sym = string_to_symbol(fn_name)
    bm0 = xae_genv_bindings(jit_env0)
    pre_val = al_map_get_or(bm0, fn_sym, xae_ok_sentinel)
    _res, jit_env1 = xae_eval_program(forms, jit_env0)
    bm1 = xae_genv_bindings(jit_env1)
    if (not (fn_sym in bm1)):
        return xae_raise(("Unknown user function in xa-jit-call: " + fn_name))
    else:
        fn = bm1.get(fn_sym)
        if (al_eq(fn, pre_val) or
            (not al_truthy(functionp(fn))) or
            (not al_eq(al_at(fn(), 0), sym("xae-clo")))):
            return xae_raise(("Unknown user function in xa-jit-call: " + fn_name))
        else:
            cres, _jit_env2 = xae_apply_tail(fn, call_args, jit_env1)
            return xae_single(cres)

xae_def_b_cap(xae_b_sys_argv, "sys-argv", _bangio, sys_argv)

xae_def_b_cap(xae_b_sys_stat, "sys-stat", _bangfs_ro, sys_stat, str)

xae_def_b_cap(xae_b_sys_lstat, "sys-lstat", _bangfs_ro, sys_lstat, str)

xae_def_b_cap(xae_b_sys_readlink, "sys-readlink", _bangfs_ro, sys_readlink, str)

xae_def_b_cap(xae_b_sys_getcwd, "sys-getcwd", _bangfs_ro, sys_getcwd)

xae_def_b_cap(xae_b_sys_mkdir, "sys-mkdir", _bangfs, sys_mkdir, str)

xae_def_b_cap(xae_b_sys_rename, "sys-rename", _bangfs, sys_rename, str, str)

xae_def_b_cap(xae_b_sys_unlink, "sys-unlink", _bangfs, sys_unlink, str)

xae_def_b_cap(xae_b_sys_time_ns, "sys-time-ns", _bangio, sys_time_ns)

xae_def_b_cap(xae_b_sys_readdir, "sys-readdir", _bangfs_ro, sys_readdir, str)

# Builtin handler for sys-exec validating a non-empty string argv list and string stdin before executing.
# !caps: !exec
def xae_b_sys_exec(args, genv):
    xae_arity2(args, "sys-exec")
    argv = head(args)
    stdin_s = xae_expect_str(head(tail(args)), "sys-exec")
    if (not pairp(argv)):
        return xae_raise("sys-exec expects non-empty argv list")
    else:
        xae_check_str_list(argv, "sys-exec")
        return sys_exec(argv, stdin_s)

# Builtin handler for proc-spawn delegating argv validation to the host runtime so every error message (Expected pair,
# Expected string, NUL byte, >256 args) is byte-identical to the compiled backends.
# !caps: !exec
def xae_b_proc_spawn(args, genv):
    return proc_spawn(xae_arity1(args, "proc-spawn"))

# Builtin handler for proc-write delegating to the host runtime, which validates the handle before the data argument
# exactly like the compiled backends (binary-safe string write, or nil to close the child's stdin).
# !caps: !exec
def xae_b_proc_write(args, genv):
    xae_arity2(args, "proc-write")
    return proc_write(head(args), head(tail(args)))

# Builtin handler for proc-read-line reading one dynamic newline-delimited line from child stdout.
# !caps: !exec
def xae_b_proc_read_line(args, genv):
    h = xae_arity1(args, "proc-read-line")
    return proc_read_line(h)

# Builtin handler for proc-wait closing stdin, draining stdout to EOF, reaping the child, and returning normalized exit status.
# !caps: !exec
def xae_b_proc_wait(args, genv):
    h = xae_arity1(args, "proc-wait")
    return proc_wait(h)

# Sequentially evaluates pmap over a proper list under the non-tail task barrier, preserving compiled error parity.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_pmap_loop(fn, xs, genv, acc):
    if (xs is None):
        return (reverse(acc), genv)
    elif pairp(xs):
        v, ng = xae_apply_task_nt(fn, [head(xs)], genv)
        return xae_pmap_loop(fn, tail(xs), ng, cons(v, acc))
    else:
        return xae_raise("pmap expects proper list")

# Builtin handler for pmap validating a callable function (excluding futures) and mapping over a proper list.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_b_pmap(args, genv):
    xae_arity2(args, "pmap")
    fn = head(args)
    xs = head(tail(args))
    if ((not al_truthy(functionp(fn))) or al_truthy(xae_futurep(fn))):
        return xae_raise("Not callable")
    else:
        return xae_pmap_loop(fn, xs, genv, None)

# Builtin handler for force evaluating a future thunk under the task barrier and memoizing the result by future id.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_b_force(args, genv):
    f = xae_arity1(args, "force")
    if al_truthy(xae_futurep(f)):
        desc = f()
        thunk = al_at(desc, 1)
        fid = al_vec_get_or(desc, 2, -1)
        fc = xae_genv_fcache(genv)
        cmap = tail(fc)
        if ((fid >= 0) and (fid in cmap)):
            return (cmap.get(fid), genv)
        else:
            v, ng = xae_apply_task(thunk, None, genv)
            sv = xae_single(v)
            fc2 = xae_genv_fcache(ng)
            ng2 = (xae_genv_with_fcache(ng, cons(head(fc2), map_put(tail(fc2), fid, sv))) if (fid >= 0) else ng)
            return (sv, ng2)
    else:
        return xae_raise(("force expects future, got " + xae_format_sexp(f)))

xae_def_b(xae_b_futurep, "futurep", xae_futurep, any)

# Maps a callable across vector elements under the task barrier, returning a new immutable vector.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_pmap_vec_loop(fn, v, i, n, genv, acc):
    if (i >= n):
        return (vec(*reverse(acc)), genv)
    else:
        val, ng = xae_apply_task(fn, [al_at(v, i)], genv)
        return xae_pmap_vec_loop(fn, v, al_wrap((i + 1)), n, ng, cons(xae_single(val), acc))

# Builtin handler for pmap-vec validating callable and vector arguments before running task-isolated mapping.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_b_pmap_vec(args, genv):
    xae_arity2(args, "pmap-vec")
    fn = head(args)
    v = xae_expect_vec(head(tail(args)), "pmap-vec")
    if ((not al_truthy(functionp(fn))) or al_truthy(xae_futurep(fn))):
        return xae_raise("Not callable")
    else:
        return xae_pmap_vec_loop(fn, v, 0, al_len(v), genv, None)

# Evaluates one pfold element by applying fn then combine under the task barrier.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_pfold_step(fn, combine, el, acc, genv):
    mapped, ng1 = xae_apply_task(fn, [el], genv)
    nacc, ng2 = xae_apply_task(combine, [acc, xae_single(mapped)], ng1)
    return (xae_single(nacc), ng2)

# Folds a proper list left-to-right with xae-pfold-step under the task barrier.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_pfold_list_loop(fn, combine, xs, acc, genv):
    if (xs is None):
        return (acc, genv)
    elif pairp(xs):
        nacc, ng = xae_pfold_step(fn, combine, head(xs), acc, genv)
        return xae_pfold_list_loop(fn, combine, tail(xs), nacc, ng)
    else:
        return xae_raise("pfold expects proper list")

# Reads element i from a generic or packed typed vector (vec, i64, f64, f32, i32, u8) for pfold.
def xae_pfold_elem(coll, kind, i):
    __xar_case_k = kind
    if al_equal(__xar_case_k, sym("vec")):
        return al_at(coll, i)
    elif al_equal(__xar_case_k, sym("i64")):
        return al_vec_ref(coll, i)
    elif al_equal(__xar_case_k, sym("f64")):
        return al_vec_ref(coll, i)
    elif al_equal(__xar_case_k, sym("f32")):
        return al_vec_ref(coll, i)
    elif al_equal(__xar_case_k, sym("i32")):
        return al_vec_ref(coll, i)
    else:
        return al_vec_ref(coll, i)

# Folds a contiguous chunk [i, n) of an indexed collection using xae-pfold-step.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_pfold_idx_loop(fn, combine, coll, kind, i, n, acc, genv):
    if (i >= n):
        return (acc, genv)
    else:
        nacc, ng = xae_pfold_step(fn, combine, xae_pfold_elem(coll, kind, i), acc, genv)
        return xae_pfold_idx_loop(fn, combine, coll, kind, al_wrap((i + 1)), n, nacc, ng)

# Computes the chunk count floor(n/32) clamped to [1, 4096], matching the compiled runtime's pfold reduction tree.
def xae_pfold_k(n):
    k = al_div(n, 32)
    if (k < 1):
        return 1
    elif (k > 4096):
        return 4096
    else:
        return k

# Reduces chunks independently from init and merges chunk totals with combine to mirror compiled pfold associativity.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_pfold_chunks(fn, combine, init, coll, kind, n, k, j, lo, total, genv):
    if (j >= k):
        return (total, genv)
    else:
        hi = al_div(((j + 1) * n), k)
        r, g1 = xae_pfold_idx_loop(fn, combine, coll, kind, lo, hi, init, genv)
        if al_num_eq(j, 0):
            return xae_pfold_chunks(fn, combine, init, coll, kind, n, k, (j + 1), hi, r, g1)
        else:
            nt, g2 = xae_apply_task(combine, [total, xae_single(r)], g1)
            return xae_pfold_chunks(fn, combine, init, coll, kind, n, k, (j + 1), hi, xae_single(nt), g2)

# Dispatches chunked pfold reduction over an indexed collection, returning init directly when empty.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_pfold_run(fn, combine, init, coll, kind, n, genv):
    if (n <= 0):
        return (init, genv)
    else:
        return xae_pfold_chunks(fn, combine, init, coll, kind, n, xae_pfold_k(n), 0, 0, None, genv)

# Builtin handler for pfold validating callables and dispatching across vec, packed vectors, and proper lists.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_b_pfold(args, genv):
    xae_arity4(args, "pfold")
    fn = head(args)
    combine = head(tail(args))
    init = nth(2, args)
    coll = nth(3, args)
    if ((not al_truthy(functionp(fn))) or al_truthy(xae_futurep(fn))):
        return xae_raise("Not callable")
    elif ((not al_truthy(functionp(combine))) or al_truthy(xae_futurep(combine))):
        return xae_raise("Not callable")
    elif vecp(coll):
        return xae_pfold_run(fn, combine, init, coll, sym("vec"), al_len(coll), genv)
    elif isinstance(coll, list):
        return xae_pfold_run(fn, combine, init, coll, sym("i64"), al_len(coll), genv)
    elif isinstance(coll, list):
        return xae_pfold_run(fn, combine, init, coll, sym("f32"), al_len(coll), genv)
    elif isinstance(coll, list):
        return xae_pfold_run(fn, combine, init, coll, sym("i32"), al_len(coll), genv)
    elif isinstance(coll, list):
        return xae_pfold_run(fn, combine, init, coll, sym("u8"), al_len(coll), genv)
    elif isinstance(coll, list):
        return xae_pfold_run(fn, combine, init, coll, sym("f64"), al_len(coll), genv)
    elif ((coll is None) or pairp(coll)):
        xae_check_proper_list(coll, "pfold")
        return xae_pfold_run(fn, combine, init, vec(*coll), sym("vec"), al_len(coll), genv)
    else:
        return xae_raise(("pfold expects vec, packed vec, or proper list, got " + xae_format_sexp(coll)))

# Scan only after native-style fixnum checks (scanner positions are clamped, not bounds-checked).
def xae_b_byte_scan(args, name, op):
    xae_arity2(args, name)
    s = xae_expect_str(head(args), name)
    i = head(tail(args))
    if (numberp(i) and al_truthy(xae_fix61p(i))):
        return op(s, i)
    else:
        return xae_raise("Index out of bounds")

# Dispatch the ASCII-whitespace scanner with native offset errors.
def xae_b_bytes_skip_ws(args, genv):
    return xae_b_byte_scan(args, "bytes-skip-ws", bytes_skip_ws)

# Dispatch the atom-delimiter scanner with native offset errors.
def xae_b_bytes_scan_atom(args, genv):
    return xae_b_byte_scan(args, "bytes-scan-atom", bytes_scan_atom)

# Check both fixnum arguments before searching; a valid fixnum needle is masked to a byte.
def xae_b_bytes_find_byte(args, genv):
    xae_arity3(args, "bytes-find-byte")
    s = xae_expect_str(head(args), "bytes-find-byte")
    i = head(tail(args))
    b = nth(2, args)
    if (numberp(i) and al_truthy(xae_fix61p(i)) and numberp(b) and al_truthy(xae_fix61p(b))):
        return bytes_find_byte(s, i, b)
    else:
        return xae_raise("Index out of bounds")

xae_def_b_bytes_at(xae_b_bytes_i64_at, "bytes-i64-at", 8, bytes_i64_at)

# Builtin handler for slice validating string/slice bounds (0 <= start <= end <= len) before creating a sub-slice.
def xae_b_slice(args, genv):
    xae_arity3(args, "slice")
    src = head(args)
    n = (al_len(src) if stringp(src) else (al_len(src) if al_truthy(slicep(src)) else xae_raise("Expected string")))
    st = xae_expect_int(head(tail(args)), "slice")
    en = xae_expect_int(nth(2, args), "slice")
    if ((st < 0) or (st > en) or (en > n)):
        return xae_raise("Index out of bounds")
    else:
        return al_sub(src, st, en)

xae_def_b(xae_b_slicep, "slicep", slicep, any)

xae_def_b(xae_b_slice_len, "slice-len", len, slice)

xae_def_b_ref(xae_b_slice_ref, "slice-ref", slice, int, len, at)

xae_def_b(xae_b_slice_to_string, "slice-to-string", str, slice)

xae_def_b(xae_b_slice_to_symbol, "slice-to-symbol", sym, slice)

# Builtin handler for slice-eq comparing byte contents of any combination of strings and slices.
def xae_b_slice_eq(args, genv):
    xae_arity2(args, "slice-eq")
    a = head(args)
    b = head(tail(args))
    if ((stringp(a) or al_truthy(slicep(a))) and (stringp(b) or al_truthy(slicep(b)))):
        return slice_eq(a, b)
    else:
        return xae_raise("Expected string")

# Validates that a value is a proper list of cons pairs for map-from-pairs.
def xae_check_alist(xs, who):
    if (xs is None):
        return True
    elif (pairp(xs) and pairp(head(xs))):
        return xae_check_alist(tail(xs), who)
    else:
        return xae_raise((who + ": expected proper list of pairs"))

# Builtin handler for map-from-pairs returning an empty map for non-list inputs and validating alists otherwise.
def xae_b_map_from_pairs(args, genv):
    ps = xae_arity1(args, "map-from-pairs")
    if ((ps is None) or pairp(ps)):
        xae_check_alist(ps, "map-from-pairs")
        return map_from_pairs(ps)
    else:
        return {}

xae_def_b(xae_b_map_merge, "map-merge", map_merge, map, map)

# Validates a proper list of f64 or integer values for f64-vec-from-list.
def xae_check_f64num_list(xs, who):
    if (xs is None):
        return True
    elif pairp(xs):
        xae_expect_f64num(head(xs), who)
        return xae_check_f64num_list(tail(xs), who)
    else:
        return xae_raise("Expected pair")

# Validates that a builtin argument is a packed f64-vec.
def xae_expect_f64vec(v, name):
    if isinstance(v, list):
        return v
    else:
        return xae_raise(("f64-vec operation expects an f64-vec, got " + xae_type_name(v)))

xae_def_b(xae_b_f64_vecp, "f64-vecp", f64_vecp, any)

# Builtin handler for f64-vec-from-list checking numeric list elements before constructing a packed f64-vec.
def xae_b_f64_vec_from_list(args, genv):
    xs = xae_arity1(args, "f64-vec-from-list")
    xae_check_f64num_list(xs, "f64-vec-from-list")
    return [float(_x) for _x in xs]

xae_def_b(xae_b_f64_vec_len, "f64-vec-len", f64_vec_len, f64vec)

xae_def_b_ref(xae_b_f64_vec_ref, "f64-vec-ref", f64vec, idx, f64_vec_len, f64_vec_ref)

xae_def_b_set(xae_b_f64_vec_set, "f64-vec-set", f64vec, f64num_f64, f64_vec_len, f64_vec_set)

xae_def_b_veclen2(xae_b_f64_vec_dot, "f64-vec-dot", f64vec, f64_vec_len, f64_vec_dot)

xae_def_b_veclen2(xae_b_f64_vec_add, "f64-vec-add", f64vec, f64_vec_len, f64_vec_add)

xae_def_b_veclen2(xae_b_f64_vec_mul, "f64-vec-mul", f64vec, f64_vec_len, f64_vec_mul)

xae_def_b(xae_b_f64_vec_scale, "f64-vec-scale", f64_vec_scale, f64vec, f64)

xae_def_b(xae_b_f64_vec_sum, "f64-vec-sum", f64_vec_sum, f64vec)

# Builtin handler for f64-vec-axpy verifying scalar f64 and matching vector lengths before computing a*x + y.
def xae_b_f64_vec_axpy(args, genv):
    xae_arity3(args, "f64-vec-axpy")
    a = xae_expect_f64(head(args), "f64-vec-axpy")
    x = xae_expect_f64vec(head(tail(args)), "f64-vec-axpy")
    y = xae_expect_f64vec(head(tail(tail(args))), "f64-vec-axpy")
    if (not al_num_eq(al_len(x), al_len(y))):
        return xae_raise("Index out of bounds")
    else:
        return f64_vec_axpy(a, x, y)

# Validates that a builtin argument is a packed i64-vec.
def xae_expect_i64vec(v, name):
    if isinstance(v, list):
        return v
    else:
        return xae_raise(("i64-vec operation expects an i64-vec, got " + xae_type_name(v)))

# Checks a packed i64 lane before calling the native builtin, preserving its integer error.
def xae_expect_i64_elem(v):
    if al_truthy(xae_fix64p(v)):
        return v
    else:
        return xae_raise("Expected integer")

# Validates a proper list of signed 64-bit integers for i64-vec-from-list.
def xae_check_i64_list(xs):
    if (xs is None):
        return True
    elif pairp(xs):
        xae_expect_i64_elem(head(xs))
        return xae_check_i64_list(tail(xs))
    else:
        return xae_raise("Expected pair")

xae_def_b(xae_b_i64_vecp, "i64-vecp", i64_vecp, any)

xae_def_b(xae_b_i64_vec_len, "i64-vec-len", i64_vec_len, i64vec)

# Builtin handler for i64-vec-make enforcing size 0..33554432 and a signed 64-bit fill value.
def xae_b_i64_vec_make(args, genv):
    xae_arity2(args, "i64-vec-make")
    n = xae_expect_idx(head(args), "i64-vec-make")
    if ((n < 0) or (n > 33554432)):
        return xae_raise("Vector size out of range (valid sizes are 0 to 33554432 elements)")
    else:
        fill = xae_expect_i64_elem(head(tail(args)))
        return ([fill] * n)

# Builtin handler for i64-vec-from-list checking signed 64-bit elements before constructing a packed i64-vec.
def xae_b_i64_vec_from_list(args, genv):
    xs = xae_arity1(args, "i64-vec-from-list")
    xae_check_i64_list(xs)
    return list(xs)

xae_def_b_ref(xae_b_i64_vec_ref, "i64-vec-ref", i64vec, int, i64_vec_len, i64_vec_ref)

# Builtin handler for i64-vec-set supporting negative fixnum indices and signed 64-bit elements.
def xae_b_i64_vec_set(args, genv):
    xae_arity3(args, "i64-vec-set")
    v = xae_expect_i64vec(head(args), "i64-vec-set")
    idx = xae_expect_idx(head(tail(args)), "i64-vec-set")
    n = al_len(v)
    ridx = ((idx + n) if (idx < 0) else idx)
    if ((ridx < 0) or (ridx >= n)):
        return xae_raise("Index out of bounds")
    else:
        val = xae_expect_i64_elem(nth(2, args))
        return i64_vec_set(v, ridx, val)

xae_def_b(xae_b_i64_vec_sum, "i64-vec-sum", i64_vec_sum, i64vec)

# Validates that a builtin argument is a packed f32-vec.
def xae_expect_f32vec(v, name):
    if isinstance(v, list):
        return v
    else:
        return xae_raise(("f32-vec operation expects an f32-vec, got " + xae_type_name(v)))

# Validates that a builtin argument is a packed i32-vec.
def xae_expect_i32vec(v, name):
    if isinstance(v, list):
        return v
    else:
        return xae_raise(("i32-vec operation expects an i32-vec, got " + xae_type_name(v)))

# Validates that a builtin argument is a packed u8-vec.
def xae_expect_u8vec(v, name):
    if isinstance(v, list):
        return v
    else:
        return xae_raise(("u8-vec operation expects a u8-vec, got " + xae_type_name(v)))

# Validates that a value is an integer within signed 32-bit range (-2^31..2^31-1).
def xae_expect_i32(v, name):
    n = xae_expect_int(v, name)
    if ((n >= -2147483648) and (n <= 2147483647)):
        return n
    else:
        return xae_raise("i32 element out of range (expected -2147483648..2147483647)")

# Validates that a value is an integer within unsigned byte range (0..255).
def xae_expect_u8(v, name):
    n = xae_expect_int(v, name)
    if ((n >= 0) and (n <= 255)):
        return n
    else:
        return xae_raise("u8 element out of range (expected 0..255)")

# Validates a proper list of i32 elements within the 134,217,724-element i32-vec cap.
def xae_check_i32_list(xs, who, cnt):
    if (xs is None):
        return True
    elif pairp(xs):
        if (cnt >= 134217724):
            return xae_raise((who + ": list exceeds max i32-vec length"))
        else:
            xae_expect_i32(head(xs), who)
            return xae_check_i32_list(tail(xs), who, (cnt + 1))
    else:
        return xae_raise("Expected pair")

# Validates a proper list of u8 bytes within the 268,435,456-element u8-vec cap.
def xae_check_u8_list(xs, who, cnt):
    if (xs is None):
        return True
    elif pairp(xs):
        if (cnt >= 268435456):
            return xae_raise((who + ": list exceeds max u8-vec length"))
        else:
            xae_expect_u8(head(xs), who)
            return xae_check_u8_list(tail(xs), who, (cnt + 1))
    else:
        return xae_raise("Expected pair")

# Validates a proper list of numeric f32 elements within the 134,217,724-element f32-vec cap.
def xae_check_f32_list(xs, who, cnt):
    if (xs is None):
        return True
    elif pairp(xs):
        if (cnt >= 134217724):
            return xae_raise((who + ": list exceeds max f32-vec length"))
        else:
            xae_expect_f64num(head(xs), who)
            return xae_check_f32_list(tail(xs), who, (cnt + 1))
    else:
        return xae_raise("Expected pair")

xae_def_b(xae_b_f32_vecp, "f32-vecp", f32_vecp, any)

xae_def_b(xae_b_f32_vec_len, "f32-vec-len", f32_vec_len, f32vec)

# Builtin handler for f32-vec-make enforcing size 0..134217724 and numeric fill value.
def xae_b_f32_vec_make(args, genv):
    xae_arity2(args, "f32-vec-make")
    n = xae_expect_idx(head(args), "f32-vec-make")
    if ((n < 0) or (n > 134217724)):
        return xae_raise("Vector size out of range (valid sizes are 0 to 134217724 elements)")
    else:
        fill = xae_expect_f64num(head(tail(args)), "f32-vec-make")
        return ([fill] * n)

# Builtin handler for f32-vec-from-list checking list length and element types before building an f32-vec.
def xae_b_f32_vec_from_list(args, genv):
    xs = xae_arity1(args, "f32-vec-from-list")
    xae_check_f32_list(xs, "f32-vec-from-list", 0)
    return list(xs)

xae_def_b_ref(xae_b_f32_vec_ref, "f32-vec-ref", f32vec, int, f32_vec_len, f32_vec_ref)

xae_def_b_set(xae_b_f32_vec_set, "f32-vec-set", f32vec, f64num, f32_vec_len, f32_vec_set)

xae_def_b_veclen2(xae_b_f32_vec_dot, "f32-vec-dot", f32vec, f32_vec_len, f32_vec_dot)

xae_def_b_veclen2(xae_b_f32_vec_add, "f32-vec-add", f32vec, f32_vec_len, f32_vec_add)

xae_def_b(xae_b_f32_vec_scale, "f32-vec-scale", f32_vec_scale, f32vec, f64num)

xae_def_b(xae_b_f32_vec_sum, "f32-vec-sum", f32_vec_sum, f32vec)

xae_def_b(xae_b_i32_vecp, "i32-vecp", i32_vecp, any)

xae_def_b(xae_b_i32_vec_len, "i32-vec-len", i32_vec_len, i32vec)

# Builtin handler for i32-vec-make enforcing size 0..134217724 and signed 32-bit fill value.
def xae_b_i32_vec_make(args, genv):
    xae_arity2(args, "i32-vec-make")
    n = xae_expect_idx(head(args), "i32-vec-make")
    if ((n < 0) or (n > 134217724)):
        return xae_raise("Vector size out of range (valid sizes are 0 to 134217724 elements)")
    else:
        fill = xae_expect_i32(head(tail(args)), "i32-vec-make")
        return ([fill] * n)

# Builtin handler for i32-vec-from-list checking list length and i32 element range before building an i32-vec.
def xae_b_i32_vec_from_list(args, genv):
    xs = xae_arity1(args, "i32-vec-from-list")
    xae_check_i32_list(xs, "i32-vec-from-list", 0)
    return list(xs)

xae_def_b_ref(xae_b_i32_vec_ref, "i32-vec-ref", i32vec, int, i32_vec_len, i32_vec_ref)

xae_def_b_set(xae_b_i32_vec_set, "i32-vec-set", i32vec, i32, i32_vec_len, i32_vec_set)

xae_def_b_veclen2(xae_b_i32_vec_add, "i32-vec-add", i32vec, i32_vec_len, i32_vec_add)

# i32-vec-dot is exact (mathematical integer, BigInt when needed).
def xae_i32_dot_loop(a, b, i, n, acc):
    if (i >= n):
        return acc
    else:
        return xae_i32_dot_loop(a, b, al_wrap((i + 1)), n, (acc + (al_vec_ref(a, i) * al_vec_ref(b, i))))

# Builtin handler for i32-vec-dot checking equal lengths and computing an exact arbitrary-precision dot product.
def xae_b_i32_vec_dot(args, genv):
    xae_arity2(args, "i32-vec-dot")
    a = xae_expect_i32vec(head(args), "i32-vec-dot")
    b = xae_expect_i32vec(head(tail(args)), "i32-vec-dot")
    if (not al_num_eq(al_len(a), al_len(b))):
        return xae_raise("Index out of bounds")
    else:
        return xae_i32_dot_loop(a, b, 0, al_len(a), 0)

xae_def_b(xae_b_i32_vec_sum, "i32-vec-sum", i32_vec_sum, i32vec)

xae_def_b(xae_b_u8_vecp, "u8-vecp", u8_vecp, any)

xae_def_b(xae_b_u8_vec_len, "u8-vec-len", u8_vec_len, u8vec)

# Builtin handler for u8-vec-make enforcing size 0..268435456 and byte fill value in 0..255.
def xae_b_u8_vec_make(args, genv):
    xae_arity2(args, "u8-vec-make")
    n = xae_expect_idx(head(args), "u8-vec-make")
    if ((n < 0) or (n > 268435456)):
        return xae_raise("Vector size out of range (valid sizes are 0 to 268435456 elements)")
    else:
        fill = xae_expect_u8(head(tail(args)), "u8-vec-make")
        return ([fill] * n)

# Builtin handler for u8-vec-from-list checking list length and byte element range before building a u8-vec.
def xae_b_u8_vec_from_list(args, genv):
    xs = xae_arity1(args, "u8-vec-from-list")
    xae_check_u8_list(xs, "u8-vec-from-list", 0)
    return list(xs)

xae_def_b_ref(xae_b_u8_vec_ref, "u8-vec-ref", u8vec, int, u8_vec_len, u8_vec_ref)

xae_def_b_set(xae_b_u8_vec_set, "u8-vec-set", u8vec, u8, u8_vec_len, u8_vec_set)

# Builtin handler for u8-vec-find checking target byte range and start offset in 0..len before scanning.
def xae_b_u8_vec_find(args, genv):
    xae_arity3(args, "u8-vec-find")
    v = xae_expect_u8vec(head(args), "u8-vec-find")
    b = xae_expect_u8(head(tail(args)), "u8-vec-find")
    st = xae_expect_int(nth(2, args), "u8-vec-find")
    n = al_len(v)
    if ((st < 0) or (st > n)):
        return xae_raise("Index out of bounds")
    else:
        return u8_vec_find(v, b, st)

xae_def_b(xae_b_u8_vec_sum, "u8-vec-sum", u8_vec_sum, u8vec)

# Builtin handler for f64 converting an integer, f64, or numeric string into an IEEE-754 f64.
def xae_b_f64(args, genv):
    v = xae_arity1(args, "f64")
    if (numberp(v) or f64p(v) or stringp(v)):
        return f64(v)
    else:
        return xae_raise("Expected integer")

xae_def_b(xae_b_f64_to_int, "f64->int", f64_to_int, f64num)

xae_def_b(xae_b_f64_to_str, "f64->str", f64_to_str, f64num)

xae_def_b(xae_b_f64p, "f64p", f64p, any)

xae_def_b(xae_b_f64_add, "f64+", f64_plus_, f64num, f64num)

xae_def_b(xae_b_f64_sub, "f64-", f64_, f64num, f64num)

xae_def_b(xae_b_f64_mul, "f64*", f64_star_, f64num, f64num)

xae_def_b(xae_b_f64_div, "f64/", f64_div_, f64num, f64num)

xae_def_b(xae_b_f64sqrt, "f64sqrt", f64sqrt, f64num)

xae_def_b(xae_b_f64_lt, "f64<", f64_lt_, f64num, f64num)

xae_def_b(xae_b_f64_gt, "f64>", f64_gt_, f64num, f64num)

xae_def_b(xae_b_f64_eq, "f64=", f64_eq_, f64num, f64num)

# Validates that a builtin argument is a persistent vector (pvec), raising a nonl error matching AOT.
def xae_expect_pvec(v, name):
    if al_truthy(pvecp(v)):
        return v
    else:
        return xae_raise_nonl((name + ": expected pvec"))

xae_def_b(xae_b_pvec_empty, "pvec-empty", pvec_empty)

xae_def_b(xae_b_pvecp, "pvecp", pvecp, any)

xae_def_b(xae_b_pvec_len, "pvec-len", pvec_len, pvec)

xae_def_b_ref(xae_b_pvec_ref, "pvec-ref", pvec, int, pvec_len, pvec_ref)

xae_def_b_set(xae_b_pvec_set, "pvec-set", pvec, any, pvec_len, pvec_set)

xae_def_b(xae_b_pvec_push, "pvec-push", pvec_push, pvec, any)

# Private stdlib twin of `pvecp` (reserved by the compiler; lib/result.aln calls it so user overrides cannot hijack it).
def xae_b_xa_pvec_ok_p(args, genv):
    return xae_b_pvecp(args, genv)

# Private stdlib twin of `pvec-len` used by lib/result.aln (same checks and messages as the public builtin).
def xae_b_xa_pvec_len(args, genv):
    return xae_b_pvec_len(args, genv)

# Private stdlib twin of `pvec-ref` used by lib/result.aln (same checks and messages as the public builtin).
def xae_b_xa_pvec_ref(args, genv):
    return xae_b_pvec_ref(args, genv)

# Builds a persistent map from flat alternating key/value arguments, raising on odd argument counts.
def xae_map_kv_loop(xs, acc):
    if (xs is None):
        return acc
    elif (tail(xs) is None):
        return xae_raise("map expects even number of key/value arguments")
    else:
        return xae_map_kv_loop(tail(tail(xs)), map_put(acc, head(xs), head(tail(xs))))

# Builtin handler for variadic (map k1 v1 ...) map construction.
def xae_b_map(args, genv):
    return xae_map_kv_loop(args, {})

# Builtin handler for polymorphic len across nil, strings, vecs, packed vecs, maps, slices, pvecs, and lists.
def xae_b_len(args, genv):
    x = xae_arity1(args, "len")
    if (x is None):
        return 0
    elif stringp(x):
        return al_len(x)
    elif vecp(x):
        return al_len(x)
    elif isinstance(x, list):
        return al_len(x)
    elif isinstance(x, list):
        return al_len(x)
    elif isinstance(x, list):
        return al_len(x)
    elif isinstance(x, list):
        return al_len(x)
    elif isinstance(x, list):
        return al_len(x)
    elif mapp(x):
        return al_len(x)
    elif al_truthy(slicep(x)):
        return al_len(x)
    elif al_truthy(pvecp(x)):
        return pvec_len(x)
    elif pairp(x):
        return al_len(x)
    else:
        return xae_raise(("len expects str, vec, map, slice, or list, got " + xae_type_name(x)))

# Builtin handler for polymorphic at dispatching indexed access across vecs, packed vecs, pvecs, slices, strings, and lists.
def xae_b_at(args, genv):
    xae_arity2(args, "at")
    seq = head(args)
    if vecp(seq):
        return xae_b_vec_ref(args, genv)
    elif isinstance(seq, list):
        return xae_b_i64_vec_ref(args, genv)
    elif isinstance(seq, list):
        return xae_b_f64_vec_ref(args, genv)
    elif isinstance(seq, list):
        return xae_b_f32_vec_ref(args, genv)
    elif isinstance(seq, list):
        return xae_b_i32_vec_ref(args, genv)
    elif isinstance(seq, list):
        return xae_b_u8_vec_ref(args, genv)
    elif al_truthy(pvecp(seq)):
        return xae_b_pvec_ref(args, genv)
    elif al_truthy(slicep(seq)):
        return xae_b_slice_ref(args, genv)
    elif stringp(seq):
        return xae_b_char_code_at(args, genv)
    elif (pairp(seq) or (seq is None)):
        idx = xae_expect_idx(head(tail(args)), "at")
        if (idx < 0):
            return None
        else:
            return xae_nth_walk(idx, seq)
    else:
        return xae_raise(("at expects str, list, vec, typed vec, or slice, got " + xae_type_name(seq)))

# Builtin handler for polymorphic put dispatching functional update across maps, vecs, packed vecs, and pvecs.
def xae_b_put(args, genv):
    xae_arity3(args, "put")
    col = head(args)
    if mapp(col):
        return map_put(col, head(tail(args)), nth(2, args))
    elif vecp(col):
        return xae_b_vec_set(args, genv)
    elif isinstance(col, list):
        return xae_b_i64_vec_set(args, genv)
    elif isinstance(col, list):
        return xae_b_f32_vec_set(args, genv)
    elif isinstance(col, list):
        return xae_b_i32_vec_set(args, genv)
    elif isinstance(col, list):
        return xae_b_u8_vec_set(args, genv)
    elif al_truthy(pvecp(col)):
        return xae_b_pvec_set(args, genv)
    elif isinstance(col, list):
        return xae_b_f64_vec_set(args, genv)
    else:
        return xae_raise(("put expects vec, typed vec, f64-vec, or map, got " + xae_type_name(col)))

# Builtin handler for polymorphic str converting atoms directly and falling back to xae-format-sexp for containers.
def xae_b_str(args, genv):
    x = xae_arity1(args, "str")
    if stringp(x):
        return x
    elif (x is None):
        return "nil"
    elif al_eq(x, True):
        return "t"
    elif symbolp(x):
        return str(x)
    elif numberp(x):
        return str(x)
    elif f64p(x):
        return str(x)
    elif al_truthy(slicep(x)):
        return str(x)
    else:
        return xae_format_sexp(x)

# Builtin handler for sym interning a symbol from a symbol, string, or byte slice.
def xae_b_sym(args, genv):
    x = xae_arity1(args, "sym")
    if symbolp(x):
        return x
    elif stringp(x):
        return string_to_symbol(x)
    elif al_truthy(slicep(x)):
        return string_to_symbol(x)
    else:
        return xae_raise(("sym expects str, sym, or slice, got " + xae_type_name(x)))

# Builtin handler for int converting integers, f64s, or lenient decimal strings into integers.
def xae_b_int(args, genv):
    x = xae_arity1(args, "int")
    if numberp(x):
        return x
    elif f64p(x):
        return al_int(x)
    elif stringp(x):
        return al_int(x)
    else:
        return xae_raise(("int expects integer, str, or f64, got " + xae_type_name(x)))

# Builtin handler for byte aliasing 2-arg char-code-at string byte indexing.
def xae_b_byte(args, genv):
    xae_arity2(args, "byte")
    return xae_b_char_code_at(args, genv)

# Builtin handler for 3-arg map-get-or / get-or returning the stored value (including nil) when present or default otherwise.
def xae_b_map_get_or(args, genv):
    xae_arity3(args, "map-get-or")
    m = head(args)
    k = head(tail(args))
    default = nth(2, args)
    if (not mapp(m)):
        return xae_raise_nonl("map-get-or: expected map")
    else:
        return al_map_get_or(m, k, default)

# Builtin handler for 3-arg vec-get-or supporting negative indices and returning default when out of bounds.
def xae_b_vec_get_or(args, genv):
    xae_arity3(args, "vec-get-or")
    v = head(args)
    i = head(tail(args))
    default = nth(2, args)
    if (not vecp(v)):
        return xae_raise_nonl("vec-get-or: expected vec")
    elif (not numberp(i)):
        return xae_raise_nonl("vec-get-or: expected integer index")
    else:
        return al_vec_get_or(v, i, default)

# Builtin handler for 3-arg pvec-get-or supporting negative indices and returning default when out of bounds.
def xae_b_pvec_get_or(args, genv):
    xae_arity3(args, "pvec-get-or")
    v = head(args)
    i = head(tail(args))
    default = nth(2, args)
    if (not al_truthy(pvecp(v))):
        return xae_raise_nonl("pvec-get-or: expected pvec")
    elif (not numberp(i)):
        return xae_raise_nonl("pvec-get-or: expected integer index")
    else:
        return al_vec_get_or(v, i, default)

# Builtin handler for 2-arg list-head-or returning car on pairs, default on nil, or raising on non-lists.
def xae_b_list_head_or(args, genv):
    xae_arity2(args, "list-head-or")
    xs = head(args)
    default = head(tail(args))
    if pairp(xs):
        return head(xs)
    elif (xs is None):
        return default
    else:
        return xae_raise_nonl("list-head-or: expected list")

# Probes once whether the host compiled runtime supports native nested xa-try (1 yes, -1 no).
# !caps: !try
def xae_probe_native_nest_try():
    p = xa_try((lambda : xa_try((lambda : True))))
    if (vecp(p) and
        al_eq(al_at(p, 0), sym("ok")) and
        vecp(al_at(p, 1)) and
        al_eq(al_at(al_at(p, 1), 0), sym("ok"))):
        return 1
    else:
        return -1

# (xa-try thunk) -> #(ok v) | #(err msg); catches evaluator errors and native
# runtime errors alike (used for batch differential testing). Nestable both
# before and after native nestable xa-try lands.
# Translates native xa-try + catch-return envelopes into #(ok v) or #(err msg) with AOT newline parity and state restoration.
def xae_try_unwrap(r, genv):
    d0 = xae_genv_depth(genv)
    c0 = xae_genv_chk(genv)
    b0 = xae_genv_barrier(genv)
    td0 = xae_genv_try_depth(genv)
    if al_eq(al_at(r, 0), sym("ok")):
        res = al_at(r, 1)
        if (vecp(res) and al_num_eq(al_len(res), 3) and al_eq(al_at(res, 0), xae_ok_sentinel)):
            return ([sym("ok"), al_at(res, 1)], xae_genv_with_try_depth(xae_genv_with_barrier(xae_genv_with_chk(xae_genv_with_depth(al_at(res, 2), d0), c0), b0), td0))
        elif (pairp(res) and al_eq(head(res), xae_err_sentinel)):
            return ([sym("err"), (al_at(tail(res), 1) if vecp(tail(res)) else (tail(res) + "\n"))], genv)
        elif (vecp(res) and al_num_eq(al_len(res), 3) and al_eq(al_at(res, 0), xae_ret_sentinel)):
            return ([sym("err"), "return-val outside catch-return\n"], genv)
        else:
            raise ReturnVal(res)
    else:
        return (r, genv)

# Builtin handler for nestable xa-try catching both evaluator-raised and native runtime errors into #(ok v) or #(err msg).
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_b_xa_try(args, genv):
    f = xae_arity1(args, "xa-try")
    if ((not al_truthy(functionp(f))) or al_truthy(xae_futurep(f))):
        return xae_raise("xa-try expects a 0-arg function")
    else:
        td = xae_genv_try_depth(genv)
        nc0 = xae_genv_nest_try(genv)
        nc = (xae_probe_native_nest_try() if (al_num_eq(td, 0) and al_num_eq(nc0, 0)) else nc0)
        g0 = (genv if al_num_eq(nc, nc0) else xae_genv_with_nest_try(genv, nc))
        igenv = xae_genv_with_try_depth(xae_genv_with_barrier(g0, None), al_wrap((td + 1)))
        if ((td > 0) and (not al_num_eq(nc, 1))):
            return xae_try_unwrap([
                sym("ok"),
                catch_return(lambda: (lambda v, ng: [xae_ok_sentinel, v, ng])(*(xae_apply_nt(f, None, igenv))))
            ], g0)
        else:
            return xae_try_unwrap(xa_try((lambda : catch_return(lambda: (lambda v, ng: [xae_ok_sentinel, v, ng])(*(xae_apply_nt(f, None, igenv)))))), g0)

# Second-stage pure builtin case dispatcher covering fixnum ops, slices, packed vectors, f64, pvec, and 1-token aliases.
def xae_dispatch_pure_2(bname, arg_vals, genv):
    __xar_case_k = bname
    if al_equal(__xar_case_k, sym("fx+")):
        return xae_b_fx_add(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("fx-")):
        return xae_b_fx_sub(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("fx*")):
        return xae_b_fx_mul(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("fx/")):
        return xae_b_fx_div(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("fxmod")):
        return xae_b_fx_mod(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("fx<")):
        return xae_b_fx_lt(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("fx>")):
        return xae_b_fx_gt(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("fx<=")):
        return xae_b_fx_le(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("fx>=")):
        return xae_b_fx_ge(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("fx=")):
        return xae_b_fx_eq(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("fxand")):
        return xae_b_fxand(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("fxor")):
        return xae_b_fxor(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("fxxor")):
        return xae_b_fxxor(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("fxshl")):
        return xae_b_fxshl(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("fxshr")):
        return xae_b_fxshr(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("bytes-skip-ws")):
        return xae_b_bytes_skip_ws(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("bytes-scan-atom")):
        return xae_b_bytes_scan_atom(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("bytes-find-byte")):
        return xae_b_bytes_find_byte(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("bytes-i64-at")):
        return xae_b_bytes_i64_at(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("slice")):
        return xae_b_slice(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("slicep")):
        return xae_b_slicep(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("slice-len")):
        return xae_b_slice_len(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("slice-ref")):
        return xae_b_slice_ref(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("slice-to-string")):
        return xae_b_slice_to_string(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("slice-to-symbol")):
        return xae_b_slice_to_symbol(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("slice-eq")):
        return xae_b_slice_eq(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("map-from-pairs")):
        return xae_b_map_from_pairs(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("map-merge")):
        return xae_b_map_merge(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("f64-vec-from-list")):
        return xae_b_f64_vec_from_list(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("f64-vec-len")):
        return xae_b_f64_vec_len(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("f64-vec-ref")):
        return xae_b_f64_vec_ref(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("f64-vec-set")):
        return xae_b_f64_vec_set(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("f64-vec-dot")):
        return xae_b_f64_vec_dot(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("f64-vec-add")):
        return xae_b_f64_vec_add(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("f64-vec-mul")):
        return xae_b_f64_vec_mul(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("f64-vec-scale")):
        return xae_b_f64_vec_scale(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("f64-vec-sum")):
        return xae_b_f64_vec_sum(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("f64-vecp")):
        return xae_b_f64_vecp(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("f64-vec-axpy")):
        return xae_b_f64_vec_axpy(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("i64-vec-make")):
        return xae_b_i64_vec_make(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("i64-vec-from-list")):
        return xae_b_i64_vec_from_list(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("i64-vec-len")):
        return xae_b_i64_vec_len(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("i64-vec-ref")):
        return xae_b_i64_vec_ref(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("i64-vec-set")):
        return xae_b_i64_vec_set(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("i64-vec-sum")):
        return xae_b_i64_vec_sum(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("i64-vecp")):
        return xae_b_i64_vecp(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("f32-vec-make")):
        return xae_b_f32_vec_make(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("f32-vec-from-list")):
        return xae_b_f32_vec_from_list(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("f32-vecp")):
        return xae_b_f32_vecp(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("f32-vec-len")):
        return xae_b_f32_vec_len(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("f32-vec-ref")):
        return xae_b_f32_vec_ref(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("f32-vec-set")):
        return xae_b_f32_vec_set(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("f32-vec-dot")):
        return xae_b_f32_vec_dot(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("f32-vec-add")):
        return xae_b_f32_vec_add(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("f32-vec-scale")):
        return xae_b_f32_vec_scale(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("f32-vec-sum")):
        return xae_b_f32_vec_sum(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("i32-vec-make")):
        return xae_b_i32_vec_make(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("i32-vec-from-list")):
        return xae_b_i32_vec_from_list(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("i32-vecp")):
        return xae_b_i32_vecp(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("i32-vec-len")):
        return xae_b_i32_vec_len(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("i32-vec-ref")):
        return xae_b_i32_vec_ref(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("i32-vec-set")):
        return xae_b_i32_vec_set(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("i32-vec-add")):
        return xae_b_i32_vec_add(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("i32-vec-dot")):
        return xae_b_i32_vec_dot(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("i32-vec-sum")):
        return xae_b_i32_vec_sum(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("u8-vec-make")):
        return xae_b_u8_vec_make(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("u8-vec-from-list")):
        return xae_b_u8_vec_from_list(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("u8-vecp")):
        return xae_b_u8_vecp(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("u8-vec-len")):
        return xae_b_u8_vec_len(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("u8-vec-ref")):
        return xae_b_u8_vec_ref(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("u8-vec-set")):
        return xae_b_u8_vec_set(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("u8-vec-find")):
        return xae_b_u8_vec_find(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("u8-vec-sum")):
        return xae_b_u8_vec_sum(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("f64")):
        return xae_b_f64(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("f64->int")):
        return xae_b_f64_to_int(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("f64->str")):
        return xae_b_f64_to_str(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("f64p")):
        return xae_b_f64p(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("f64+")):
        return xae_b_f64_add(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("f64-")):
        return xae_b_f64_sub(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("f64*")):
        return xae_b_f64_mul(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("f64/")):
        return xae_b_f64_div(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("f64sqrt")):
        return xae_b_f64sqrt(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("f64<")):
        return xae_b_f64_lt(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("f64>")):
        return xae_b_f64_gt(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("f64=")):
        return xae_b_f64_eq(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("pvec-empty")):
        return xae_b_pvec_empty(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("pvecp")):
        return xae_b_pvecp(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("pvec-len")):
        return xae_b_pvec_len(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("pvec-ref")):
        return xae_b_pvec_ref(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("pvec-set")):
        return xae_b_pvec_set(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("pvec-push")):
        return xae_b_pvec_push(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("xa-pvec-ok-p")):
        return xae_b_xa_pvec_ok_p(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("xa-pvec-len")):
        return xae_b_xa_pvec_len(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("xa-pvec-ref")):
        return xae_b_xa_pvec_ref(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("map")):
        return xae_b_map(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("len")):
        return xae_b_len(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("at")):
        return xae_b_at(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("put")):
        return xae_b_put(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("str")):
        return xae_b_str(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("sym")):
        return xae_b_sym(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("int")):
        return xae_b_int(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("cat")):
        return xae_b_string_append(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("sub")):
        return xae_b_substring(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("byte")):
        return xae_b_byte(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("get")):
        return xae_b_map_get(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("has")):
        return xae_b_map_has(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("del")):
        return xae_b_map_del(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("map-get-or")):
        return xae_b_map_get_or(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("get-or")):
        return xae_b_map_get_or(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("vec-get-or")):
        return xae_b_vec_get_or(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("pvec-get-or")):
        return xae_b_pvec_get_or(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("list-head-or")):
        return xae_b_list_head_or(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("try-parse-lisp")):
        return xae_b_try_parse_lisp(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("xa-std-parse-lisp-try")):
        return xae_b_xa_std_parse_lisp_try(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("futurep")):
        return xae_b_futurep(arg_vals, genv)
    else:
        return xae_raise(("Unknown builtin: " + str(bname)))

# First-stage pure builtin case dispatcher covering pairs, arithmetic, strings, vecs, maps, bytes, and formatting.
def xae_dispatch_pure_1(bname, arg_vals, genv):
    __xar_case_k = bname
    if al_equal(__xar_case_k, sym("cons")):
        return xae_b_cons(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("car")):
        return xae_b_car(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("cdr")):
        return xae_b_cdr(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("cadr")):
        return xae_b_cadr(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("cddr")):
        return xae_b_cddr(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("caar")):
        return xae_b_caar(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("cdar")):
        return xae_b_cdar(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("list")):
        return xae_b_list(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("null")):
        return xae_b_null(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("not")):
        return xae_b_not(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("pairp")):
        return xae_b_pairp(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("symbolp")):
        return xae_b_symbolp(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("stringp")):
        return xae_b_stringp(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("numberp")):
        return xae_b_numberp(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("functionp")):
        return xae_b_functionp(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("eq")):
        return xae_b_eq(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("equal")):
        return xae_b_equal(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("append")):
        return xae_b_append(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("reverse")):
        return xae_b_reverse(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("length")):
        return xae_b_length(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("nth")):
        return xae_b_nth(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("elt")):
        return xae_b_elt(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("assoc")):
        return xae_b_assoc(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("member")):
        return xae_b_member(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("+")):
        return xae_b_add(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("-")):
        return xae_b_sub(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("*")):
        return xae_b_mul(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("/")):
        return xae_b_div(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("mod")):
        return xae_b_mod(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("<")):
        return xae_b_lt(arg_vals, genv)
    elif al_equal(__xar_case_k, sym(">")):
        return xae_b_gt(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("<=")):
        return xae_b_le(arg_vals, genv)
    elif al_equal(__xar_case_k, sym(">=")):
        return xae_b_ge(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("=")):
        return xae_b_num_eq(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("string-length")):
        return xae_b_string_length(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("string-ref")):
        return xae_b_string_ref(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("substring")):
        return xae_b_substring(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("string-append")):
        return xae_b_string_append(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("string-downcase")):
        return xae_b_string_downcase(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("sha256")):
        return xae_b_sha256(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("hmac-sha256")):
        return xae_b_hmac_sha256(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("char-code")):
        return xae_b_char_code(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("string-to-symbol")):
        return xae_b_string_to_symbol(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("symbol-to-string")):
        return xae_b_symbol_to_string(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("string-to-number")):
        return xae_b_string_to_number(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("number-to-string")):
        return xae_b_number_to_string(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("format-sexp")):
        return xae_b_format_sexp(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("format-program")):
        return xae_b_format_program(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("parse-lisp")):
        return xae_b_parse_lisp(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("error")):
        return xae_b_error(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("vec")):
        return xae_b_vec(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("vec-ref")):
        return xae_b_vec_ref(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("vec-set")):
        return xae_b_vec_set(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("vec-len")):
        return xae_b_vec_len(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("vecp")):
        return xae_b_vecp(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("make-map")):
        return xae_b_make_map(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("map-get")):
        return xae_b_map_get(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("map-put")):
        return xae_b_map_put(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("map-del")):
        return xae_b_map_del(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("map-has")):
        return xae_b_map_has(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("map-len")):
        return xae_b_map_len(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("map-keys")):
        return xae_b_map_keys(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("mapp")):
        return xae_b_mapp(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("bytes-byte")):
        return xae_b_bytes_byte(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("bytes-u32")):
        return xae_b_bytes_u32(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("bytes-u64")):
        return xae_b_bytes_u64(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("bytes-concat")):
        return xae_b_bytes_concat(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("bytes-patch-u32")):
        return xae_b_bytes_patch_u32(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("bytes-u32-at")):
        return xae_b_bytes_u32_at(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("bytes-u64-at")):
        return xae_b_bytes_u64_at(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("char-code-at")):
        return xae_b_char_code_at(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("string-eq-at")):
        return xae_b_string_eq_at(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("string-find")):
        return xae_b_string_find(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("string-join")):
        return xae_b_string_join(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("pidp")):
        return xae_b_pidp(arg_vals, genv)
    else:
        return xae_dispatch_pure_2(bname, arg_vals, genv)

# Top-level builtin dispatcher handling effectful, state-threading, and higher-order builtins before pure fallback.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_dispatch_builtin(bname, arg_vals, genv):
    __xar_case_k = bname
    if al_equal(__xar_case_k, sym("funcall")):
        return xae_b_funcall(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("apply")):
        return xae_b_apply(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("read-file")):
        return (xae_b_read_file(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("mmap-file")):
        return (xae_b_read_file(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("write-file")):
        return (xae_b_write_file(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("write-stdout")):
        return (xae_b_write_stdout(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("append-file")):
        return (xae_b_append_file(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("read-line")):
        return (xae_b_read_line(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("cli-args")):
        return (xae_b_cli_args(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("print")):
        return (xae_b_print(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("print-err")):
        return (xae_b_print_err(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("bytes-write-file")):
        return (xae_b_bytes_write_file(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("spawn")):
        return (xae_b_spawn(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("self")):
        return (xae_b_self(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("make-pid")):
        return (xae_b_make_pid(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("send")):
        return (xae_b_send(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("recv")):
        return xae_b_recv(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("recv-timeout")):
        return xae_b_recv_timeout(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("monitor")):
        return (xae_b_monitor(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("node-listen")):
        return xae_b_node_listen(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("node-connect")):
        return xae_b_node_connect(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("xa-jit-call")):
        return (xae_b_xa_jit_call(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("sys-argv")):
        return (xae_b_sys_argv(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("sys-stat")):
        return (xae_b_sys_stat(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("sys-lstat")):
        return (xae_b_sys_lstat(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("sys-readlink")):
        return (xae_b_sys_readlink(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("sys-getcwd")):
        return (xae_b_sys_getcwd(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("sys-mkdir")):
        return (xae_b_sys_mkdir(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("sys-rename")):
        return (xae_b_sys_rename(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("sys-unlink")):
        return (xae_b_sys_unlink(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("sys-time-ns")):
        return (xae_b_sys_time_ns(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("sys-readdir")):
        return (xae_b_sys_readdir(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("sys-exec")):
        return (xae_b_sys_exec(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("proc-spawn")):
        return (xae_b_proc_spawn(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("proc-write")):
        return (xae_b_proc_write(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("proc-read-line")):
        return (xae_b_proc_read_line(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("proc-wait")):
        return (xae_b_proc_wait(arg_vals, genv), genv)
    elif al_equal(__xar_case_k, sym("pmap")):
        return xae_b_pmap(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("xa-try")):
        return xae_b_xa_try(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("pmap-vec")):
        return xae_b_pmap_vec(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("pfold")):
        return xae_b_pfold(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("force")):
        return xae_b_force(arg_vals, genv)
    else:
        return (xae_dispatch_pure_1(bname, arg_vals, genv), genv)

# Registers a list of builtin symbol names as descriptor closures in the global binding map.
def xae_reg_builtins(m: XaeSymMap, specs: XaeSymList) -> XaeSymMap:
    if (specs is None):
        return m
    else:
        sym_2 = head(specs)
        return xae_reg_builtins(map_put(m, sym_2, xae_make_builtin(sym_2)), tail(specs))

# Constructs a fresh full evaluator genv populated with all 115+ builtins and child-actor flag.
def xae_make_env_ex(is_child: bool) -> list[Any]:
    m0 = {}
    m1 = xae_reg_builtins(m0, [
        sym("cons"),
        sym("car"),
        sym("cdr"),
        sym("cadr"),
        sym("cddr"),
        sym("caar"),
        sym("cdar"),
        sym("list"),
        sym("null"),
        sym("not"),
        sym("pairp"),
        sym("symbolp"),
        sym("stringp"),
        sym("numberp"),
        sym("functionp"),
        sym("eq"),
        sym("equal"),
        sym("append"),
        sym("reverse"),
        sym("length"),
        sym("nth"),
        sym("elt"),
        sym("assoc"),
        sym("member"),
        sym("+"),
        sym("-"),
        sym("*"),
        sym("/"),
        sym("mod"),
        sym("<"),
        sym(">"),
        sym("<="),
        sym(">="),
        sym("="),
        sym("string-length"),
        sym("string-ref"),
        sym("substring"),
        sym("string-append"),
        sym("string-downcase"),
        sym("sha256"),
        sym("hmac-sha256"),
        sym("char-code"),
        sym("string-to-symbol"),
        sym("symbol-to-string"),
        sym("string-to-number"),
        sym("number-to-string"),
        sym("funcall"),
        sym("apply"),
        sym("read-file"),
        sym("mmap-file"),
        sym("write-file"),
        sym("write-stdout"),
        sym("append-file"),
        sym("read-line"),
        sym("cli-args"),
        sym("format-sexp"),
        sym("format-program"),
        sym("parse-lisp"),
        sym("print"),
        sym("print-err"),
        sym("error")
    ])
    m2 = xae_reg_builtins(m1, [
        sym("vec"),
        sym("vec-ref"),
        sym("vec-set"),
        sym("vec-len"),
        sym("vecp"),
        sym("make-map"),
        sym("map-get"),
        sym("map-put"),
        sym("map-del"),
        sym("map-has"),
        sym("map-len"),
        sym("map-keys"),
        sym("mapp"),
        sym("bytes-byte"),
        sym("bytes-u32"),
        sym("bytes-u64"),
        sym("bytes-concat"),
        sym("bytes-patch-u32"),
        sym("bytes-write-file"),
        sym("bytes-u32-at"),
        sym("bytes-u64-at"),
        sym("char-code-at"),
        sym("string-eq-at"),
        sym("string-find"),
        sym("string-join"),
        sym("fx+"),
        sym("fx-"),
        sym("fx*"),
        sym("fx/"),
        sym("fxmod"),
        sym("fx<"),
        sym("fx>"),
        sym("fx<="),
        sym("fx>="),
        sym("fx="),
        sym("fxand"),
        sym("fxor"),
        sym("fxxor"),
        sym("fxshl"),
        sym("fxshr"),
        sym("spawn"),
        sym("self"),
        sym("pidp"),
        sym("make-pid"),
        sym("send"),
        sym("recv"),
        sym("recv-timeout"),
        sym("monitor"),
        sym("node-listen"),
        sym("node-connect"),
        sym("xa-jit-call"),
        sym("sys-argv"),
        sym("sys-stat"),
        sym("sys-lstat"),
        sym("sys-readlink"),
        sym("sys-getcwd"),
        sym("sys-mkdir"),
        sym("sys-rename"),
        sym("sys-unlink"),
        sym("sys-time-ns"),
        sym("sys-readdir"),
        sym("sys-exec"),
        sym("proc-spawn"),
        sym("proc-write"),
        sym("proc-read-line"),
        sym("proc-wait"),
        sym("pmap"),
        sym("pmap-vec"),
        sym("pfold"),
        sym("force"),
        sym("futurep"),
        sym("bytes-skip-ws"),
        sym("bytes-scan-atom"),
        sym("bytes-find-byte"),
        sym("bytes-i64-at"),
        sym("slice"),
        sym("slicep"),
        sym("slice-len"),
        sym("slice-ref"),
        sym("slice-to-string"),
        sym("slice-to-symbol"),
        sym("slice-eq"),
        sym("map-from-pairs"),
        sym("map-merge"),
        sym("f64-vec-from-list"),
        sym("f64-vec-len"),
        sym("f64-vec-ref"),
        sym("f64-vec-set"),
        sym("f64-vec-dot"),
        sym("f64-vec-add"),
        sym("f64-vec-mul"),
        sym("f64-vec-scale"),
        sym("f64-vec-sum"),
        sym("f64-vecp"),
        sym("f64-vec-axpy"),
        sym("i64-vec-make"),
        sym("i64-vec-from-list"),
        sym("i64-vec-len"),
        sym("i64-vec-ref"),
        sym("i64-vec-set"),
        sym("i64-vec-sum"),
        sym("i64-vecp"),
        sym("f32-vec-make"),
        sym("f32-vec-from-list"),
        sym("f32-vecp"),
        sym("f32-vec-len"),
        sym("f32-vec-ref"),
        sym("f32-vec-set"),
        sym("f32-vec-dot"),
        sym("f32-vec-add"),
        sym("f32-vec-scale"),
        sym("f32-vec-sum"),
        sym("i32-vec-make"),
        sym("i32-vec-from-list"),
        sym("i32-vecp"),
        sym("i32-vec-len"),
        sym("i32-vec-ref"),
        sym("i32-vec-set"),
        sym("i32-vec-add"),
        sym("i32-vec-dot"),
        sym("i32-vec-sum"),
        sym("u8-vec-make"),
        sym("u8-vec-from-list"),
        sym("u8-vecp"),
        sym("u8-vec-len"),
        sym("u8-vec-ref"),
        sym("u8-vec-set"),
        sym("u8-vec-find"),
        sym("u8-vec-sum"),
        sym("f64"),
        sym("f64->int"),
        sym("f64->str"),
        sym("f64p"),
        sym("f64+"),
        sym("f64-"),
        sym("f64*"),
        sym("f64/"),
        sym("f64sqrt"),
        sym("f64<"),
        sym("f64>"),
        sym("f64="),
        sym("pvec-empty"),
        sym("pvecp"),
        sym("pvec-len"),
        sym("pvec-ref"),
        sym("pvec-set"),
        sym("pvec-push"),
        sym("xa-pvec-ok-p"),
        sym("xa-pvec-len"),
        sym("xa-pvec-ref"),
        sym("xa-std-parse-lisp-try"),
        sym("map"),
        sym("len"),
        sym("at"),
        sym("put"),
        sym("str"),
        sym("sym"),
        sym("int"),
        sym("cat"),
        sym("sub"),
        sym("byte"),
        sym("xa-try"),
        sym("get"),
        sym("has"),
        sym("del"),
        sym("map-get-or"),
        sym("get-or"),
        sym("vec-get-or"),
        sym("pvec-get-or"),
        sym("list-head-or"),
        sym("try-parse-lisp")
    ])
    return [
        m2,
        0,
        {},
        {},
        is_child,
        {},
        None,
        cons(sym("env-id"), is_child),
        0,
        None,
        None,
        cons(0, {}),
        None,
        0,
        0,
        0,
        0
    ]

# Removes a list of keys from a map (used to strip impure builtins from macro environments).
def xae_del_syms[K, V](m: dict[K, V], syms: list[K]) -> dict[K, V]:
    if (syms is None):
        return m
    else:
        return xae_del_syms(map_del(m, head(syms)), tail(syms))

# Constructs a sandboxed pure evaluator environment for macro expansion by stripping all IO/FS/net/actor/JIT builtins.
def xae_make_pure_env() -> list[Any]:
    env = xae_make_env_ex(None)
    bm = xae_del_syms(xae_genv_bindings(env), [
        sym("read-file"),
        sym("mmap-file"),
        sym("write-file"),
        sym("write-stdout"),
        sym("append-file"),
        sym("read-line"),
        sym("cli-args"),
        sym("print"),
        sym("print-err"),
        sym("bytes-write-file"),
        sym("spawn"),
        sym("self"),
        sym("make-pid"),
        sym("send"),
        sym("recv"),
        sym("recv-timeout"),
        sym("monitor"),
        sym("node-listen"),
        sym("node-connect"),
        sym("xa-jit-call"),
        sym("sys-argv"),
        sym("sys-stat"),
        sym("sys-lstat"),
        sym("sys-readlink"),
        sym("sys-getcwd"),
        sym("sys-mkdir"),
        sym("sys-rename"),
        sym("sys-unlink"),
        sym("sys-time-ns"),
        sym("sys-readdir"),
        sym("sys-exec"),
        sym("proc-spawn"),
        sym("proc-write"),
        sym("proc-read-line"),
        sym("proc-wait"),
        sym("xa-try")
    ])
    return map_put(xae_genv_with_bindings(env, bm), 7, cons(sym("pure-env"), None))

# Constructs a fresh top-level evaluator environment with default (non-contract-checking) settings.
def xae_make_env() -> list[Any]:
    return xae_make_env_ex(None)

# Contracts (requires/ensures/decreases/refinements) are only checked when
# enabled (CLI --check-contracts), matching the compiled default.
def xae_make_env_ct() -> list[Any]:
    return xae_genv_with_ctr(xae_make_env_ex(None), True)

# Returns (values ok-p val-or-err new-genv).
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_try_run_ex(src: str, genv: list[Any]):
    res = catch_return(lambda: (
        lambda forms:
            (lambda v, ng: [xae_ok_sentinel, v, ng])(*(xae_eval_program(forms, genv)))
    )(xae_parse_lisp(src)))
    if (vecp(res) and al_num_eq(al_len(res), 3) and al_eq(al_at(res, 0), xae_ok_sentinel)):
        return (True, al_at(res, 1), al_at(res, 2))
    elif (pairp(res) and al_eq(head(res), xae_err_sentinel)):
        return (None, xae_err_text(tail(res)), genv)
    else:
        return (None, "Uncaught return-val outside catch-return", genv)

# Returns (cons t value) on success, or (cons nil err-msg) on interpreter error.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_try_run(src: str, genv: list[Any]) -> XaeTryRes:
    ok, v, _ng = xae_try_run_ex(src, genv)
    return cons(ok, v)

# Invokes a named global function with pre-parsed args inside catch-return, returning (t . val) or (nil . err).
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_try_call(genv: list[Any], fn_name: str, call_args: list[Any]) -> XaeTryRes:
    res = catch_return(lambda: (
        lambda fn:
            (lambda v, _ng: cons(xae_ok_sentinel, xae_single(v)))(*(xae_apply_tail(fn, call_args, genv)))
    )(xae_env_lookup(string_to_symbol(fn_name), None, genv)))
    if (pairp(res) and al_eq(head(res), xae_ok_sentinel)):
        return cons(True, tail(res))
    elif (pairp(res) and al_eq(head(res), xae_err_sentinel)):
        return cons(None, xae_err_text(tail(res)))
    else:
        return cons(None, "Uncaught return-val outside catch-return")

# Parses the CLI --args string and validates it is a single proper list S-expression.
def xae_try_parse_args(args_str: str) -> XaeTryRes:
    res = catch_return(lambda: (
        lambda forms:
            (
                (
                    lambda al:
                        (xae_check_proper_list(al, "cli --args"), cons(xae_ok_sentinel, al))[-1]
                )(head(forms))
                if (pairp(forms) and (tail(forms) is None))
                else xae_raise("--args must be a single proper list S-expression")
            )
    )(xae_parse_lisp(args_str)))
    if (pairp(res) and al_eq(head(res), xae_ok_sentinel)):
        return cons(True, tail(res))
    else:
        return cons(None, xae_err_text(tail(res)))

# Self-test assertion comparing an actual value against expected via equal and printing diagnostic details on mismatch.
# !caps: !io
def xae_assert_ok(label, got, exp):
    if al_equal(got, exp):
        return True
    else:
        print("FAIL", label, "GOT:", xae_format_sexp(got), "EXP:", xae_format_sexp(exp))
        return None

# Self-test helper evaluating Alien source in genv, asserting expected value, and returning (values ok-p new-genv).
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_assert_run_ex(label, src, exp, genv):
    ok, v, ng = xae_try_run_ex(src, genv)
    if al_truthy(ok):
        return (xae_assert_ok(label, v, exp), ng)
    else:
        print("FAIL", label, "UNEXPECTED ERROR:", v)
        return (None, ng)

# Self-test helper evaluating Alien source in genv and asserting the resulting value equals expected.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_assert_run(label, src, exp, genv):
    ok, _ng = xae_assert_run_ex(label, src, exp, genv)
    return ok

# Self-test helper asserting that evaluating Alien source raises an interpreter error.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_assert_err(label, src, genv):
    r = xae_try_run(src, genv)
    if (head(r) is None):
        return True
    else:
        print("FAIL", label, "EXPECTED ERROR, GOT:", xae_format_sexp(tail(r)))
        return None

# Suite 1: Flat Immutable Vectors (vec)
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_test_vec():
    env = xae_make_env()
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
                                                xae_assert_err("vec-unclosed", "#(1 2", xae_make_env())
                                                if al_truthy(xae_assert_err("vec-dotted", "#(1 . 2)", xae_make_env()))
                                                else None
                                            )
                                            if al_truthy(xae_assert_err("vec-len-nonvec", "(vec-len '(1 2))", xae_make_env()))
                                            else None
                                        )
                                        if al_truthy(xae_assert_err("vec-set-empty", "(vec-set #() 0 1)", xae_make_env()))
                                        else None
                                    )
                                    if al_truthy(xae_assert_err("vec-nonvec", "(vec-ref '(1 2) 0)", xae_make_env()))
                                    else None
                                )
                                if al_truthy(xae_assert_err("vec-oob-neg", "(vec-ref #(1 2) -3)", xae_make_env()))
                                else None
                            )
                            if al_truthy(xae_assert_err("vec-oob-pos", "(vec-ref #(1 2) 2)", xae_make_env()))
                            else None
                        )
                        if al_truthy(xae_assert_run("vec-quote-eval", "'#(1 2 #(3))", [1, 2, [3]], xae_make_env()))
                        else None
                    )
                    if al_truthy(xae_assert_ok("vec-quote-fmt", xae_format_sexp(head(xae_parse_lisp("'#(1 2 #(3))"))), "'#(1 2 #(3))"))
                    else None
                )
                if al_truthy(xae_assert_err("macro cannot emit a generated builtin", "(defmacro bad () (list (sym \"__xae_b_vec-set\") '(vec 1) 0 9)) (bad)", env))
                else None
            )
            if al_truthy(xae_assert_err("generated builtin is not source syntax", "(__xae_b_vec-set (vec 1) 0 9)", env))
            else None
        )
        if al_truthy(xae_assert_run("vec-main", "(let* ((v0 #())\n                (v1 #(1 2 3))\n                (v2 (vec 1 2 3))\n                (v3 (vec-set v1 1 99))\n                (v4 (vec-set v1 -1 77))\n                (nested #(1 (a #(2 3)) \"hi\")))\n           (list\n             (vecp v0) (vecp v1) (vecp '(1 2)) (vecp nil)\n             (if v0 'truthy 'falsy)\n             (vec-len v0) (vec-len v1)\n             (length v1) (elt v1 1) (elt v1 -1)\n             (vec-ref v1 0) (vec-ref v1 2) (vec-ref v1 -1) (vec-ref v1 -3)\n             (vec-ref v3 1) (vec-ref v1 1)\n             (vec-ref v4 2) (vec-ref v1 2)\n             (equal v1 v2) (eq v1 v2) (eq v1 v1)\n             (equal nested (vec 1 (list 'a (vec 2 3)) \"hi\"))\n             (equal '#(a b) (vec 'a 'b))\n             (format-sexp v0)\n             (format-sexp v1)\n             (format-sexp nested)\n             (format-sexp (list v0 v1))\n             (format-sexp (cons v1 v0))\n             (car (cdr (assoc #(1 2) (list (list #(1 2) 'found) (list #(3 4) 'other)))))\n             (not (null (member #(2 3) (list #(1 2) #(2 3)))))))", [
            True,
            True,
            None,
            None,
            sym("truthy"),
            0,
            3,
            3,
            2,
            3,
            1,
            3,
            3,
            1,
            99,
            2,
            77,
            3,
            True,
            None,
            True,
            True,
            True,
            "#()",
            "#(1 2 3)",
            "#(1 (a #(2 3)) \"hi\")",
            "(#() #(1 2 3))",
            "(#(1 2 3) . #())",
            sym("found"),
            True
        ], env))
        else None
    )

# Suite 2: Multiple Return Values (mv)
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_test_mv():
    env = xae_make_env()
    ok1, env1 = xae_assert_run_ex("mv-main", "(defun divmod (a b) (values (/ a b) (mod a b)))\n         (defun quad (x) (values x (+ x 1) (+ x 2) (+ x 3)))\n         (defun tail-chain (flag x)\n           (if flag\n             (let ((y (+ x 10)))\n               (let* ((z (+ y 5)))\n                 (progn\n                   (+ 1 1)\n                   (cond\n                     ((= x 0) (values 0 0 0))\n                     (t (mv-let (q r) (divmod z 4) (values q r (+ q r))))))))\n             (values -1 -2 -3)))\n         (defun tco-mv (n acc)\n           (if (= n 0)\n             (values n acc (+ acc 1))\n             (tco-mv (- n 1) (+ acc n))))\n         (defun catch-mv (k)\n           (catch-return\n             (if (= k 1) (return-val (values 11 22 33)) nil)\n             (values 44 55 66)))\n         (list\n           (mv-let (q r) (divmod 17 5) (list q r))\n           (mv-let (a b c d) (quad 10) (list a b c d))\n           (mv-let (a b) (values) (list a b))\n           (mv-let (a b c) (values 42) (list a b c))\n           (mv-let (a b) (quad 10) (list a b))\n           (mv-let (a b c d e) (divmod 7 3) (list a b c d e))\n           (mv-let (a b) 99 (list a b))\n           (mv-let () (divmod 9 2) 'discarded)\n           (+ (divmod 17 5) 10)\n           (let ((x (divmod 17 5))) x)\n           (if (values nil 123) 'bad 'good)\n           (if (values 1 nil) 'good 'bad)\n           ((lambda (s) s) (values 88 99))\n           (and (values 1 nil) (values 2 3))\n           (or (values nil 5) (values 7 8))\n           (mv-let (a b c) (tail-chain t 5) (list a b c))\n           (mv-let (a b c) (tail-chain nil 5) (list a b c))\n           (mv-let (a b c) (funcall (lambda (k) (values k (* k 2) (* k 3))) 4) (list a b c))\n           (mv-let (q r) (apply divmod '(23 6)) (list q r))\n           (mv-let (x y z) (catch-mv 1) (list x y z))\n           (mv-let (x y z) (catch-mv 0) (list x y z))\n           (mv-let (z s s1) (tco-mv 20000 0) (list z s s1))\n           (let ((x 1)) (let ((x (values 2 3)) (y x)) (list x y)))\n           (let* ((x 1) (y (values (+ x 1) 3)) (x y)) (list x y))\n           (let ((x 1)) (par-let ((x (values 2 3)) (y x)) (list x y))))", [
    [3, 2],
    [10, 11, 12, 13],
    [None, None],
    [42, None, None],
    [10, 11],
    [2, 1, None, None, None],
    [99, None],
    sym("discarded"),
    13,
    3,
    sym("good"),
    sym("good"),
    88,
    2,
    7,
    [5, 0, 5],
    [-1, -2, -3],
    [4, 8, 12],
    [3, 5],
    [11, 22, 33],
    [44, 55, 66],
    [0, 200010000, 200010001],
    [2, 1],
    [2, 2],
    [2, 1]
], env)
    return (
        (
            (
                (
                    lambda c:
                        (xae_assert_ok("mv-call", tail(c), 3) if al_truthy(head(c)) else None)
                )(xae_try_call(env1, "divmod", [17, 5]))
                if al_truthy(xae_assert_run("mv-empty", "(values)", None, xae_make_env()))
                else None
            )
            if al_truthy(xae_assert_run("mv-top", "(values 101 202 303)", 101, xae_make_env()))
            else None
        )
        if al_truthy(ok1)
        else None
    )

# Suite 3: 61-Bit Signed Fixnum & Bitwise (fx)
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_test_fx():
    max61 = 1152921504606846975
    min61 = -1152921504606846976
    return (
        (
            (
                xae_assert_err("fx-badtype", "(fx+ \"a\" 1)", xae_make_env())
                if al_truthy(xae_assert_err("fx-mod0", "(fxmod 1 0)", xae_make_env()))
                else None
            )
            if al_truthy(xae_assert_err("fx-div0", "(fx/ 1 0)", xae_make_env()))
            else None
        )
        if al_truthy(xae_assert_run("fx-main", "(list\n           (fx+ 10 25)\n           (fx+ 1152921504606846975 1)\n           (fx- -1152921504606846976 1)\n           (fx- 42)\n           (fx- -1152921504606846976)\n           (fx* 1152921504606846975 2)\n           (fx/ -7 2)\n           (fxmod -7 2)\n           (fx/ 7 -2)\n           (fxmod 7 -2)\n           (fx< -5 3) (fx< 3 -5)\n           (fx> 5 3) (fx> 3 5)\n           (fx<= 3 3) (fx<= 4 3)\n           (fx>= 3 3) (fx>= 2 3)\n           (fx= 7 7) (fx= 7 8)\n           (fxand -1 255)\n           (fxand 12 10)\n           (fxor 12 10)\n           (fxxor 12 10)\n           (fxxor -1 0)\n           (fxshl 1 60)\n           (fxshl 1 61)\n           (fxshl 1 64)\n           (fxshr -16 2)\n           (fxshr -1 60)\n           (fxshr -1152921504606846976 60)\n           (fxshr 1152921504606846975 59)\n           (funcall fx- 19)\n           (funcall fx- 19 7))", [
            35,
            min61,
            max61,
            -42,
            min61,
            -2,
            -4,
            1,
            -4,
            -1,
            True,
            None,
            True,
            None,
            True,
            None,
            True,
            None,
            True,
            None,
            255,
            8,
            14,
            6,
            -1,
            min61,
            0,
            1,
            -4,
            -1,
            -1,
            1,
            -19,
            12
        ], xae_make_env()))
        else None
    )

# Suite 4: Dispatch Special Form (case)
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_test_case():
    return xae_assert_run("case-main", "(defun bump (x) (send (self) 'key-eval) x)\n     (let ((r1 (case (bump 2) ((1) 'one) ((2 3) 'two-or-three) (else 'other)))\n           (eval-count (if (and (equal (recv-timeout 0) '(ok . key-eval)) (null (recv-timeout 0))) 1 0))\n           (r2 (case 'beta ((alpha) 1) ((beta gamma) 2) (t 3)))\n           (r3 (case \"hi\" ((\"lo\") 10) ((\"mid\" \"hi\") 20) (else 30)))\n           (r4 (case 999 ((1 2) 'a) (else 'fallback-else)))\n           (r5 (case 999 ((1 2) 'a) (t 'fallback-t)))\n           (r6 (case 999 ((1 2) 'a) ((3 4) 'b)))\n           (r7 (case #(1 2) ((#(1 2)) 'vec-hit) (else 'miss)))\n           (r8 (case 't (((1) 2) 'no) ((t) 'matched-t-sym) (else 'miss)))\n           (r9 (mv-let (a b) (case 1 ((1) (values 10 20)) (else (values 0 0))) (list a b)))\n           (r10 (case nil (() 'empty-list-no-match) ((nil) 'matched-nil) (else 'miss)))\n           (r11 (case 0 (0 'single-zero) (1 'single-one) (else 'miss))))\n       (list eval-count r1 r2 r3 r4 r5 r6 r7 r8 r9 r10 r11))", [
        1,
        sym("two-or-three"),
        2,
        20,
        sym("fallback-else"),
        sym("fallback-t"),
        None,
        sym("vec-hit"),
        sym("matched-t-sym"),
        [10, 20],
        sym("matched-nil"),
        sym("single-zero")
    ], xae_make_env())

# Suite 5: Pure Immutable Persistent Maps (pmap)
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_test_pmap():
    return (
        (
            (
                (
                    xae_assert_err("pmap-no-tblp", "(tblp nil)", xae_make_env())
                    if al_truthy(xae_assert_err("pmap-no-tbl", "(make-tbl)", xae_make_env()))
                    else None
                )
                if al_truthy(xae_assert_err("pmap-badtype", "(map-get '(1) 'a)", xae_make_env()))
                else None
            )
            if al_truthy(xae_assert_run("pmap-stress", "(defun pmap-put-loop (m i n)\n         (if (fx>= i n) m\n           (pmap-put-loop (map-put m (list 'k i) (fx* i i)) (fx+ i 1) n)))\n       (defun pmap-del-loop (m j n)\n         (if (fx>= j n) m\n           (pmap-del-loop (map-del m (list 'k (fx* j 2))) (fx+ j 1) n)))\n       (let* ((snap (pmap-put-loop (make-map) 0 500))\n              (m (pmap-del-loop snap 0 250)))\n         (list (map-len snap) (map-len m)\n               (map-get snap '(k 0)) (map-has m '(k 0))\n               (map-get snap '(k 498)) (map-has m '(k 498))\n               (map-get m '(k 499)) (map-get snap '(k 499))\n               (length (map-keys m))))", [500, 250, 0, None, 248004, None, 249001, 249001, 250], xae_make_env()))
            else None
        )
        if al_truthy(xae_assert_run("pmap-main", "(let* ((m0 (make-map))\n              (m1 (map-put m0 42 \"forty-two\"))\n              (m2 (map-put m1 \"str-key\" 100))\n              (m3 (map-put m2 'sym-key 'sym-val))\n              (m4 (map-put m3 (list 1 2) 'pair-val))\n              (m5 (map-put m4 #(3 4) 'vec-val))\n              (m6 (map-put m5 'nil-val-key nil))\n              (m7 (map-put m6 (list 1 2) 'pair-val-2))\n              (m8 (map-del m7 'sym-key))\n              (m9 (map-del m8 'sym-key))\n              (branch-a (map-put m1 'k 'a))\n              (branch-b (map-put m1 'k 'b))\n              (ord1 (map-put (map-put (map-put (make-map) 'a 1) 'b 2) #(9) '(x y)))\n              (ord2 (map-del (map-put (map-put (map-put (map-put (make-map) #(9) '(x y)) 'b 2) 'tmp 99) 'a 1) 'tmp))\n              (outer (map-put (make-map) ord1 'found-map-key))\n              (pid-map (map-put (make-map) (make-pid 2 7) 'pid-val))\n              (ks (map-keys m8)))\n         (list\n           (mapp m0) (mapp nil) (mapp '(1 2)) (if m0 'truthy 'falsy)\n           (format-sexp m0) (format-sexp m6) (format-sexp (list m8))\n           (map-len m0) (map-has m0 42)\n           (map-len m1) (map-get m1 \"str-key\")\n           (map-get m6 (list 1 2)) (map-get m7 (list 1 2))\n           (map-get branch-a 'k) (map-get branch-b 'k) (map-has m1 'k)\n           (map-get m7 42)\n           (map-get m7 \"str-key\")\n           (map-get m7 (vec 3 4))\n           (map-has m7 'nil-val-key) (map-get m7 'nil-val-key)\n           (map-has m7 'absent) (map-get m7 'absent)\n           (map-len m7) (map-len m8) (map-len m9)\n           (map-has m7 'sym-key) (map-has m8 'sym-key)\n           (length ks) (not (null (member #(3 4) ks)))\n           (equal ord1 ord2)\n           (equal branch-a branch-b)\n           (map-get outer ord2)\n           (map-get pid-map (make-pid 2 7))))", [
            True,
            None,
            None,
            sym("truthy"),
            "#<map:0>",
            "#<map:6>",
            "(#<map:5>)",
            0,
            None,
            1,
            None,
            sym("pair-val"),
            sym("pair-val-2"),
            sym("a"),
            sym("b"),
            None,
            "forty-two",
            100,
            sym("vec-val"),
            True,
            None,
            None,
            None,
            6,
            5,
            5,
            True,
            None,
            5,
            True,
            True,
            None,
            sym("found-map-key"),
            sym("pid-val")
        ], xae_make_env()))
        else None
    )

# Suite 6: Pure Immutable Byte Operations (bytes)
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_test_bytes():
    tmp = ("/tmp/xae_bytes_" + str(sys_time_ns()) + ".bin")
    code = ("(let* ((orig (bytes-concat (list (bytes-byte 127) \"ELF\" (bytes-u32 0) (bytes-u64 72623859790382856))))\n                         (patched (bytes-patch-u32 orig 4 -1))\n                         (w (bytes-write-file patched \"" + tmp + "\" 493))\n                         (st (sys-stat \"" + tmp + "\"))\n                         (raw (read-file \"" + tmp + "\"))\n                         (code (bytes-concat (list (bytes-byte 72) (bytes-byte 137) (bytes-byte 229) (bytes-byte 195))))\n                         (raw-c3a9 (bytes-concat (list (bytes-byte 195) (bytes-byte 169)))))\n                    (list\n                      (string-length orig)\n                      (string-length patched)\n                      (char-code-at orig 4) (char-code-at orig 7)\n                      (char-code-at patched 4) (char-code-at patched 7)\n                      (equal orig patched)\n                      (bytes-u32-at orig 4)\n                      (bytes-u32-at patched 4)\n                      (bytes-u64-at patched 8)\n                      (equal raw patched)\n                      (fxand (nth 2 st) 511)\n                      (string-length code) (char-code-at code 0) (char-code-at code 3)\n                      (string-length raw-c3a9) (char-code-at raw-c3a9 0) (char-code-at raw-c3a9 1)\n                      (bytes-concat nil)\n                      w))")
    ok = (
        (
            (
                (
                    (
                        (
                            (
                                xae_assert_err("bytes-no-bufp", "(bufp nil)", xae_make_env())
                                if al_truthy(xae_assert_err("bytes-no-buf", "(make-buf)", xae_make_env()))
                                else None
                            )
                            if al_truthy(xae_assert_err("bytes-u64at-oob", "(bytes-u64-at \"abcdefg\" 0)", xae_make_env()))
                            else None
                        )
                        if al_truthy(xae_assert_err("bytes-u32at-oob", "(bytes-u32-at \"abc\" 0)", xae_make_env()))
                        else None
                    )
                    if al_truthy(xae_assert_err("bytes-patch-oob", "(bytes-patch-u32 \"abcd\" 1 1)", xae_make_env()))
                    else None
                )
                if al_truthy(xae_assert_err("bytes-patch-neg", "(bytes-patch-u32 \"abcd\" -1 1)", xae_make_env()))
                else None
            )
            if al_truthy(xae_assert_err("bytes-patch-short", "(bytes-patch-u32 \"abc\" 0 1)", xae_make_env()))
            else None
        )
        if al_truthy(xae_assert_run("bytes-main", code, [
            16,
            16,
            0,
            0,
            255,
            255,
            None,
            0,
            4294967295,
            72623859790382856,
            True,
            493,
            4,
            72,
            195,
            2,
            195,
            169,
            "",
            True
        ], xae_make_env()))
        else None
    )
    sys_unlink(tmp)
    return ok

# Suite 7: Zero-Alloc String Builtins (str)
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_test_str():
    return (
        (
            xae_assert_err("str-oob-neg", "(char-code-at \"ab\" -3)", xae_make_env())
            if al_truthy(xae_assert_err("str-oob-pos", "(char-code-at \"ab\" 2)", xae_make_env()))
            else None
        )
        if al_truthy(xae_assert_run("str-main", "(list\n         (char-code-at \"ABC\" 0)\n         (char-code-at \"ABC\" 2)\n         (char-code-at \"ABC\" -1)\n         (char-code-at \"ABC\" -3)\n         (string-eq-at \"hello world\" 0 \"hello\")\n         (string-eq-at \"hello world\" 6 \"world\")\n         (string-eq-at \"hello world\" 6 \"worlds\")\n         (string-eq-at \"hello world\" -1 \"h\")\n         (string-eq-at \"hello\" 5 \"\")\n         (string-eq-at \"hello\" 6 \"\")\n         (string-find \"abracadabra\" \"abra\" 0)\n         (string-find \"abracadabra\" \"abra\" 1)\n         (string-find \"abracadabra\" \"abra\" -10)\n         (string-find \"abracadabra\" \"xyz\" 0)\n         (string-find \"abracadabra\" \"abra\" 8)\n         (string-join '(\"a\" \"b\" \"c\") \"-\")\n         (string-join '(\"solo\") \",\")\n         (string-join nil \",\"))", [65, 67, 67, 65, True, True, None, None, True, None, 0, 7, 0, -1, -1, "a-b-c", "solo", ""], xae_make_env()))
        else None
    )

# Suite 8: Visibility Special Forms (vis)
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_test_vis():
    env = xae_make_env()
    ok1, env1 = xae_assert_run_ex("vis-main", "(export public-fn another-fn)\n         (defun-local secret-helper (x) (+ x 100))\n         (defun public-fn (x) (secret-helper (* x 2)))\n         (list (export foo bar) (public-fn 7) (secret-helper 5))", [None, 114, 105], env)
    return (
        (
            lambda c1, c2:
                (
                    (
                        (xae_assert_ok("vis-c2", tail(c2), 110) if al_truthy(head(c2)) else None)
                        if al_truthy(xae_assert_ok("vis-c1", tail(c1), 120))
                        else None
                    )
                    if al_truthy(head(c1))
                    else None
                )
        )(xae_try_call(env1, "public-fn", [10]), xae_try_call(env1, "secret-helper", [10]))
        if al_truthy(ok1)
        else None
    )

# Suite 9: In-Process JIT Builtin (jit)
# Self-test helper asserting that evaluating source fails with an error message containing an expected substring.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_assert_err_msg(label, src, substr, genv):
    r = xae_try_run(src, genv)
    if ((head(r) is None) and stringp(tail(r)) and (string_find(tail(r), substr, 0) >= 0)):
        return True
    else:
        print("FAIL", label, "EXPECTED ERR CONTAINING:", substr, "GOT:", xae_format_sexp(r))
        return None

# Suite 9 self-test verifying xa-jit-call isolation, nested JIT calls, and rejection of host builtins/defvar.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_test_jit():
    return (
        (
            (
                (
                    (
                        xae_assert_err_msg("jit-unknown-user-fn", "(xa-jit-call '((defun foo (x) x)) \"bar\" '(1))", "Unknown user function in xa-jit-call", xae_make_env())
                        if al_truthy(xae_assert_err_msg("jit-no-defvar", "(xa-jit-call '((defvar myexec sys-exec)) \"myexec\" '((\"/bin/sh\" \"-c\" \"echo pwn\") \"\"))", "Pure error", xae_make_env()))
                        else None
                    )
                    if al_truthy(xae_assert_err_msg("jit-no-host-write-file", "(xa-jit-call '() \"write-file\" '(\"/tmp/xae_pwn_blocked\" \"x\"))", "Unknown user function in xa-jit-call", xae_make_env()))
                    else None
                )
                if al_truthy(xae_assert_err_msg("jit-no-host-read-file", "(xa-jit-call '() \"read-file\" '(\"/etc/passwd\"))", "Unknown user function in xa-jit-call", xae_make_env()))
                else None
            )
            if al_truthy(xae_assert_err_msg("jit-no-host-sys-exec", "(xa-jit-call '() \"sys-exec\" '((\"/bin/sh\" \"-c\" \"echo pwn\") \"\"))", "Unknown user function in xa-jit-call", xae_make_env()))
            else None
        )
        if al_truthy(xae_assert_run("jit-main", "(defun outer-val () 999)\n       (let* ((prog '((defun outer-val () 1)\n                      (defun-local helper (a b) (fx+ a b))\n                      (export entry)\n                      (defun entry (v k)\n                        (mv-let (x y) (values (vec-ref v 0) (helper (vec-ref v 1) k))\n                          (let ((m (map-put (make-map) 'sum (fx+ x y))))\n                            (list x y (outer-val) (map-get m 'sum)))))))\n              (jit-res (xa-jit-call prog \"entry\" (list #(10 20) 5)))\n              (nested-jit (xa-jit-call\n                            '((defun run (n)\n                                (xa-jit-call '((defun sq (z) (* z z))) \"sq\" (list n))))\n                            \"run\"\n                            '(9)))\n              (sym-arg-jit (xa-jit-call '((defun id (x) x)) \"id\" '(hello))))\n         (list jit-res (outer-val) nested-jit sym-arg-jit))", [[10, 25, 1, 35], 999, 81, sym("hello")], xae_make_env()))
        else None
    )

# Suite 10: Erlang-Style Multicore Actors (actor)
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_test_actor():
    env = xae_make_env()
    return (
        (
            (
                (
                    (
                        xae_assert_err("actor-spawn-bad", "(spawn 123 nil)", env)
                        if al_truthy(xae_assert_err("actor-spawn-clo", "(spawn (lambda (x) x) (list (lambda (y) y)))", env))
                        else None
                    )
                    if al_truthy(xae_assert_err("actor-send-map", "(send (self) (map-put (make-map) 'f (lambda (x) x)))", env))
                    else None
                )
                if al_truthy(xae_assert_err("actor-send-nest", "(send (self) (list 1 (vec (lambda (x) x))))", env))
                else None
            )
            if al_truthy(xae_assert_err("actor-send-clo", "(send (self) (lambda (x) x))", env))
            else None
        )
        if al_truthy(xae_assert_run("actor-main", "(defun worker-sq (reply-to tag n)\n           (send reply-to (list tag (self) (map-put (make-map) 'sq (fx* n n)))))\n         (defun waiter-normal (parent)\n           (send parent (cons 'ready (self)))\n           (let ((cmd (recv)))\n             (send parent (cons 'done cmd))))\n         (defun waiter-crash (parent)\n           (send parent (cons 'ready-crash (self)))\n           (recv)\n           (error \"intentional-actor-crash\"))\n         (defun collect-sq (cnt acc)\n           (if (fx>= cnt 4)\n             acc\n             (let ((msg (recv)))\n               (collect-sq (fx+ cnt 1)\n                 (map-put acc (car msg) (map-get (car (cdr (cdr msg))) 'sq))))))\n         (let* ((me (self))\n                (p-manual (make-pid 0 1))\n                (p-other (make-pid 3 42))\n                (s1 (send me 'ping))\n                (r1 (recv))\n                (s2 (send me nil))\n                (r2 (recv-timeout 500))\n                (s3 (send me 123))\n                (r3 (recv-timeout 500))\n                (r-to (recv-timeout 15))\n                (w1 (spawn worker-sq (list me 'w1 3)))\n                (w2 (spawn worker-sq (list me 'w2 4)))\n                (w3 (spawn worker-sq (list me 'w3 5)))\n                (w4 (spawn worker-sq (list me 'w4 6)))\n                (acc (collect-sq 0 (make-map))))\n           (let* ((pn (spawn waiter-normal (list me)))\n                  (rdy-n (recv))\n                  (m-ok-n (monitor pn)))\n             (send pn 'go)\n             (let* ((done-n (recv))\n                    (down-n (recv))\n                    (pe (spawn waiter-crash (list me)))\n                    (rdy-e (recv))\n                    (m-ok-e (monitor pe)))\n               (send pe 'boom)\n               (let* ((down-e (recv))\n                      (m-ok-dead (monitor pn))\n                      (down-dead (recv))\n                      (ghost (make-pid 0 9999))\n                      (m-ok-ghost (monitor ghost))\n                      (down-ghost (recv)))\n                 (list\n                   (pidp me) (pidp nil) (if me 'truthy 'falsy)\n                   (equal me p-manual) (equal me p-other)\n                   (format-sexp me) (format-sexp p-other)\n                   s1 r1 s2 r2 s3 r3 (format-sexp r3) r-to\n                   (map-get acc 'w1) (map-get acc 'w2) (map-get acc 'w3) (map-get acc 'w4)\n                   (equal (cdr rdy-n) pn) m-ok-n done-n\n                   (equal down-n (list 'down pn 'normal))\n                   (equal (cdr rdy-e) pe) m-ok-e\n                   (equal down-e (list 'down pe 'error))\n                   m-ok-dead (equal down-dead (list 'down pn 'noproc))\n                   m-ok-ghost (equal down-ghost (list 'down ghost 'noproc)))))))", [
            True,
            None,
            sym("truthy"),
            True,
            None,
            "#<pid:0.1>",
            "#<pid:3.42>",
            sym("ping"),
            sym("ping"),
            None,
            cons(sym("ok"), None),
            123,
            cons(sym("ok"), 123),
            "(ok . 123)",
            None,
            9,
            16,
            25,
            36,
            True,
            True,
            cons(sym("done"), sym("go")),
            True,
            True,
            True,
            True,
            True,
            True,
            True,
            True
        ], env))
        else None
    )

# Suite 11: Real 2-Process Loopback TCP Distributed Messaging (dist)
# Needs env ALIEN_NODE_COOKIE (>= 16 bytes, `make test` generates one); the child process inherits it via sys-exec.
# Helper worker executed in child OS process via `--dist-node2 <p1> <p2> <echo-lid>`
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_run_dist_node2(p1_str, p2_str, elid_str):
    env2 = xae_make_env()
    code = ("(let* ((ok-l (node-listen 2 " + p2_str + "))\n                         (ok-c (node-connect 1 \"127.0.0.1\" " + p1_str + "))\n                         (raw-bin (bytes-concat (list (bytes-u32 -1) (bytes-byte 195) (bytes-byte 169))))\n                         (pm (map-put (map-put (make-map) 'k1 #(10 20)) \"bin\" raw-bin))\n                         (payload (list 'hello 1000000000000000000000123456789 nil (cons 'dot 99) pm (self) \"dist-utf8-ok\"))\n                         (target-main (make-pid 1 1))\n                         (target-echo (make-pid 1 " + elid_str + ")))\n                    (send target-main (list 'ready-n2 (self) " + p2_str + "))\n                    (let ((ack (recv-timeout 5000)))\n                      (send target-echo (cons (self) payload))\n                      (send target-main (list 'direct-hi (self) 777))\n                      (let ((reply (recv-timeout 5000)))\n                        (list ok-l ok-c (format-sexp (self)) (car ack)\n                              (car reply) (car (cdr reply))\n                              (equal (car (cdr (cdr (cdr reply)))) payload)\n                              (string-length (map-get (nth 4 (car (cdr (cdr (cdr reply))))) \"bin\"))\n                              (char-code-at (map-get (nth 4 (car (cdr (cdr (cdr reply))))) \"bin\") 4)\n                              (char-code-at (map-get (nth 4 (car (cdr (cdr (cdr reply))))) \"bin\") 5)))))")
    r = xae_try_run(code, env2)
    err_unconn = xae_try_run("(send (make-pid 99 1) 'nope)", env2)
    if (al_truthy(head(r)) and
        (head(err_unconn) is None) and
        al_equal(tail(r), [True, True, "#<pid:2.1>", sym("ok"), sym("ok"), sym("echo-from"), True, 6, 195, 169])):
        print("DIST_NODE2_PASS")
        return 0
    else:
        print("DIST_NODE2_FAIL", xae_format_sexp(r), xae_format_sexp(err_unconn))
        return 1

# Helper actor thread invoking the evaluator binary with --dist-node2 via sys-exec and reporting its result to parent.
# !caps: (!exec !actors)
def xae_dist_child_runner(parent, exe, p1_s, p2_s, elid_s):
    res = sys_exec([exe, "--dist-node2", p1_s, p2_s, elid_s], "")
    return send(parent, cons(sym("child-done"), res))

# Ports are chosen below the kernel ephemeral range (32768-60999) so outgoing
# connections cannot steal them; a bind collision is retried on a fresh port pair.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_test_dist():
    return xae_test_dist_try(3)

# Retries Suite 11 distributed loopback TCP tests up to left times on fresh non-ephemeral port pairs.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_test_dist_try(left):
    if al_truthy(xae_test_dist_at(al_wrap((19000 + ((sys_time_ns() >> 7) % 990))))):
        return True
    elif (left > 1):
        return xae_test_dist_try(al_wrap((left - 1)))
    else:
        return None

# Executes one 2-process loopback TCP actor round-trip test using ports base and base+1.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_test_dist_at(base):
    exe = head(sys_argv())
    p1 = base
    p2 = al_wrap((base + 1))
    p1_s = str(p1)
    p2_s = str(p2)
    env1 = xae_make_env()
    init_ok, init_val, env2 = xae_try_run_ex(("(defun remote-echo ()\n             (let ((msg (recv)))\n               (let ((reply-to (car msg))\n                     (payload (cdr msg)))\n                 (send reply-to (list 'echo-from (self) payload)))))\n           (let* ((ok-l (node-listen 1 " + p1_s + "))\n                  (me1 (self))\n                  (echo-pid (spawn remote-echo nil)))\n             (list ok-l (format-sexp me1) echo-pid))"), env1)
    if (not al_truthy(init_ok)):
        print("FAIL dist-init", init_val)
        return None
    else:
        ok_l = nth(0, init_val)
        me1_s = nth(1, init_val)
        echo_pid = nth(2, init_val)
        elid_s = str(xae_pid_local_id(echo_pid))
        driver = spawn(xae_dist_child_runner, [self(), exe, p1_s, p2_s, elid_s])
        n2_ok, n2_val, env3 = xae_try_run_ex("(let ((m1 (recv-timeout 5000)))\n                 (if (and (pairp m1) (pairp (cdr m1)) (eq (car (cdr m1)) 'ready-n2))\n                   (let* ((rpid (nth 1 (cdr m1)))\n                          (rport (nth 2 (cdr m1)))\n                          (ok-c (node-connect 2 \"127.0.0.1\" rport)))\n                     (send rpid 'go-n2)\n                     (let ((direct (recv-timeout 5000)))\n                       (list ok-c direct)))\n                   (list 'bad-m1 m1)))", env2)
        child_msg = recv_timeout(5000)
        c_ok = (
            pairp(child_msg) and
            (pairp(tail(child_msg)) and al_eq(head(tail(child_msg)), sym("child-done")))
        )
        c_res = (tail(tail(child_msg)) if al_truthy(c_ok) else None)
        c_rc = (nth(0, c_res) if al_truthy(c_ok) else -1)
        c_out = (nth(1, c_res) if al_truthy(c_ok) else "")
        return (
            (
                (
                    (
                        (
                            xae_assert_err("dist-unconn", "(send (make-pid 99 1) 'nope)", env3)
                            if al_truthy(xae_assert_ok("dist-child-out", al_bool((string_find(c_out, "DIST_NODE2_PASS", 0) >= 0)), True))
                            else None
                        )
                        if al_truthy(xae_assert_ok("dist-child-rc", c_rc, 0))
                        else None
                    )
                    if al_truthy(xae_assert_ok("dist-n1-rx", (n2_val if al_truthy(n2_ok) else None), [True, cons(sym("ok"), [sym("direct-hi"), make_pid(2, 1), 777])]))
                    else None
                )
                if al_truthy(xae_assert_ok("dist-me1", me1_s, "#<pid:1.1>"))
                else None
            )
            if al_truthy(xae_assert_ok("dist-ok-l", ok_l, True))
            else None
        )

# Suite 12: OS Builtins (sys)
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_test_sys():
    dir = ("/tmp/xae_sys_" + str(sys_time_ns()))
    f1 = (dir + "/alpha.txt")
    f2 = (dir + "/beta.txt")
    code = ("(let* ((av (sys-argv))\n                         (t0 (sys-time-ns))\n                         (mk (sys-mkdir \"" + dir + "\"))\n                         (st-d (sys-stat \"" + dir + "\"))\n                         (wf (write-file \"" + f1 + "\" \"hello-sys\"))\n                         (st-f (sys-stat \"" + f1 + "\"))\n                         (rd1 (sys-readdir \"" + dir + "\"))\n                         (rn (sys-rename \"" + f1 + "\" \"" + f2 + "\"))\n                         (st-old (sys-stat \"" + f1 + "\"))\n                         (st-new (sys-stat \"" + f2 + "\"))\n                         (rd2 (sys-readdir \"" + dir + "\"))\n                         (ex (sys-exec '(\"/bin/cat\") \"pipe-ok\"))\n                         (ul (sys-unlink \"" + f2 + "\"))\n                         (st-gone (sys-stat \"" + f2 + "\"))\n                         (t1 (sys-time-ns)))\n                    (list\n                      (and (pairp av) (stringp (car av)))\n                      mk\n                      (nth 3 st-d)\n                      wf\n                      (nth 0 st-f)\n                      (nth 3 st-f)\n                      (not (null (member \"alpha.txt\" rd1)))\n                      rn\n                      st-old\n                      (nth 0 st-new)\n                      (not (null (member \"beta.txt\" rd2)))\n                      ex\n                      ul\n                      st-gone\n                      (>= t1 t0)))")
    ok = xae_assert_run("sys-main", code, [True, True, True, True, 9, None, True, True, None, 9, True, [0, "pipe-ok", ""], True, None, True], xae_make_env())
    sys_unlink(f1)
    sys_unlink(f2)
    sys_exec(["/bin/rmdir", dir], "")
    return ok

# Suite 13: Wave 1-3 Builtins, pvec, defstruct, match & sequential pmap (v2)
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_test_v2():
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
                                                        (
                                                            (
                                                                (
                                                                    (
                                                                        xae_assert_err("v2-data-over-64-variants", "(data TooMany\n         v0 v1 v2 v3 v4 v5 v6 v7 v8 v9\n         v10 v11 v12 v13 v14 v15 v16 v17 v18 v19\n         v20 v21 v22 v23 v24 v25 v26 v27 v28 v29\n         v30 v31 v32 v33 v34 v35 v36 v37 v38 v39\n         v40 v41 v42 v43 v44 v45 v46 v47 v48 v49\n         v50 v51 v52 v53 v54 v55 v56 v57 v58 v59\n         v60 v61 v62 v63 v64)", xae_make_env())
                                                                        if al_truthy(xae_assert_err("v2-data-hash-collision", "(data aaaa (V1)) (data dlbz (V2))", xae_make_env()))
                                                                        else None
                                                                    )
                                                                    if al_truthy(xae_assert_run("v2-adt-top-t-wildcard-vs-nested", "(data FlagBox (FB (v any)) (FBEmpty))\n       (list\n         (match (FB 42) ((FBEmpty) 1) (t 2))\n         (match (FB nil) ((FB t) 1) (t 2))\n         (match (FB t) ((FB t) 1) (t 2))\n         (match 5 (t 1) (_ 2)))", [2, 2, 1, 2], xae_make_env()))
                                                                    else None
                                                                )
                                                                if al_truthy(xae_assert_err("v2-data-redef-same-name", "(data Redef (R1)) (data Redef (R2))", xae_make_env()))
                                                                else None
                                                            )
                                                            if al_truthy(xae_assert_err("v2-data-dup-variant-case", "(data DupCase (Foo) (foo))", xae_make_env()))
                                                            else None
                                                        )
                                                        if al_truthy(xae_assert_err("v2-data-dup-variant", "(data Dup (A) (A))", xae_make_env()))
                                                        else None
                                                    )
                                                    if al_truthy(xae_assert_run("v2-match-valid-or-pvar", "(match (cons 7 2) ((or (cons x 1) (cons x 2)) x) (_ 0))", 7, xae_make_env()))
                                                    else None
                                                )
                                                if al_truthy(xae_assert_err("v2-match-dup-or-pvar", "(match (cons 1 2) ((cons (or x y) x) x))", xae_make_env()))
                                                else None
                                            )
                                            if al_truthy(xae_assert_err("v2-match-dup-pvar", "(match (cons 1 2) ((cons x x) x))", xae_make_env()))
                                            else None
                                        )
                                        if al_truthy(xae_assert_run("v2-adt-0field-match", "(data Opt (None) (Some (val i64)))\n       (def opt-or ((o Opt) (d i64)) -> i64\n         (match o (None d) ((Some v) v)))\n       (list (opt-or (Some 42) 77) (opt-or (None) 77))", [42, 77], xae_make_env()))
                                        else None
                                    )
                                    if al_truthy(xae_assert_err("v2-contract-decreases-err", "(def bad-dec ((n i64)) -> i64\n         (decreases n)\n         n)\n       (bad-dec -1)", xae_make_env_ct()))
                                    else None
                                )
                                if al_truthy(xae_assert_run("v2-data-decreases-axpy", "(data Expr (Lit (n i64)) (Add (a Expr) (b Expr)))\n       (def eval-expr ((e Expr)) -> i64\n         (match e\n           ((Lit n) n)\n           ((Add a b) (+ (eval-expr a) (eval-expr b)))))\n       (def sum-to ((n i64)) -> i64\n         (requires (>= n 0))\n         (decreases n)\n         (ensures (>= result 0))\n         (if (= n 0) 0 (+ n (sum-to (- n 1)))))\n       (let* ((e (Add (Lit 10) (Add (Lit 20) (Lit 12))))\n              (fv1 (f64-vec-from-list (list (f64 \"1.5\") (f64 \"2.5\"))))\n              (fv2 (f64-vec-from-list (list (f64 \"2.0\") (f64 \"4.0\"))))\n              (ax (f64-vec-axpy (f64 \"2.0\") fv1 fv2)))\n         (list\n           (expr-p e) (expr-p (Lit 1)) (expr-p #(1 2))\n           (lit-p (Lit 5)) (add-p (Lit 5)) (add-p e)\n           (lit-n (Lit 7)) (lit-n (add-a e))\n           (eval-expr e)\n           (sum-to 5)\n           (f64->str (f64-vec-sum ax))\n           (mmap-file \"/dev/null\")))", [True, True, None, True, None, True, 7, 10, 42, 15, "14.0", ""], xae_make_env()))
                                else None
                            )
                            if al_truthy(xae_assert_err("v2-contract-ensures-err", "(def bad-abs ((x i64)) -> i64\n         (ensures (>= result 0))\n         x)\n       (bad-abs -5)", xae_make_env_ct()))
                            else None
                        )
                        if al_truthy(xae_assert_run("v2-contract-off-by-default", "(def clamp ((x i64) (lo i64) (hi i64)) -> i64\n         (requires (<= lo hi))\n         (ensures (and (>= result lo) (<= result hi)))\n         (if (< x lo) lo (if (> x hi) hi x)))\n       (def bad-dec ((n i64)) -> i64 (decreases n) n)\n       (def pos ((x i64 (> x 0))) -> (i64 (> result 0)) (- x 5))\n       (list (clamp 5 10 1) (bad-dec -1) (pos 1))", [10, -1, -4], xae_make_env()))
                        else None
                    )
                    if al_truthy(xae_assert_err("v2-contract-requires-err", "(def clamp ((x i64) (lo i64) (hi i64)) -> i64\n         (requires (<= lo hi))\n         (ensures (and (>= result lo) (<= result hi)))\n         (if (< x lo) lo (if (> x hi) hi x)))\n       (clamp 5 10 1)", xae_make_env_ct()))
                    else None
                )
                if al_truthy(xae_assert_run("v2-contracts-and-wave1", "(def clamp ((x i64) (lo i64) (hi i64)) -> i64\n         (requires (<= lo hi))\n         (ensures (and (>= result lo) (<= result hi)))\n         (if (< x lo) lo (if (> x hi) hi x)))\n       (def abs-val ((x i64)) -> i64\n         (ensures (>= result 0))\n         (if (< x 0) (- 0 x) x))\n       (let* ((iv0 (i64-vec-make 3 10))\n              (iv1 (i64-vec-from-list '(1 2 3 4)))\n              (iv2 (i64-vec-set iv0 1 25))\n              (fv1 (f64-vec-from-list (list (f64 \"1.5\") (f64 \"2.5\"))))\n              (fv2 (f64-vec-from-list (list (f64 \"2.0\") (f64 \"4.0\"))))\n              (fv-add (f64-vec-add fv1 fv2))\n              (fv-mul (f64-vec-mul fv1 fv2))\n              (fv-sc (f64-vec-scale fv1 (f64 \"2.0\")))\n              (fv-set (f64-vec-set fv1 1 5))\n              (fv-put (put fv1 -1 9)))\n         (list\n           (clamp 5 1 10) (clamp -3 1 10) (clamp 99 1 10)\n           (abs-val -7) (abs-val 4)\n           (i64-vecp iv0) (i64-vecp '(1 2))\n           (i64-vec-len iv0) (i64-vec-ref iv2 1) (i64-vec-ref iv0 1) (i64-vec-ref iv1 -1)\n           (i64-vec-sum iv1) (i64-vec-sum iv2)\n           (len iv1) (at iv1 2) (i64-vec-ref (put iv1 0 99) 0)\n           (f64->str (f64-vec-sum fv-add))\n           (f64->str (f64-vec-sum fv-mul))\n           (f64->str (f64-vec-sum fv-sc))\n           (f64->str (f64-vec-sum fv-set))\n           (f64->str (f64-vec-ref fv-put 1))))", [5, 1, 10, 7, 4, True, None, 3, 25, 10, 4, 10, 45, 4, 3, 99, "10.0", "13.0", "8.0", "6.5", "9.0"], xae_make_env()))
                else None
            )
            if al_truthy(xae_assert_run("v2-short-syntax", "(struct dpt (x i64) (y i64))\n       (def dadd ((a i64) (b i64)) -> i64 (+ a b))\n       (def- dmul2 (x) (* x 2))\n       (bind (q r) (values 7 8)\n         (let* ((dp (make-dpt q r))\n                (m0 (map 'a 10 'b 20))\n                (m1 (put m0 'c 30))\n                (m2 (del m1 'a))\n                (v0 (put #(1 2 3) 1 99))\n                (sl (slice \"hello\" 1 4)))\n           (list\n             (dpt-p dp) (dpt-x (dpt-with-x dp 9)) (dadd (dpt-x dp) (dpt-y dp)) (dmul2 6)\n             (len (map)) (len m0) (get m0 'a) (has m0 'b) (get m1 'c) (has m2 'a)\n             (at v0 1) (at v0 -1)\n             (len \"hello\") (len #(1 2 3 4)) (len '(1 2)) (len nil) (len sl)\n             (at \"hello\" 1) (at \"hello\" -1) (at '(10 20 30) 1) (at sl 0)\n             (str 42) (str (f64 \"1.5\")) (str 'abc) (str \"hi\") (str sl)\n             (sym \"foo\") (sym sl) (sym 'bar)\n             (int \"42\") (int (f64 \"3.9\")) (int 7)\n             (cat \"ab\" \"cd\") (sub \"abcdef\" 1 4) (byte \"ABC\" 1) (byte \"ABC\" -1)\n             (str (+ (f64 \"1.5\") (f64 \"2.5\")))\n             (str (- (f64 \"5.0\") (f64 \"1.5\")))\n             (str (f64- (f64 \"0.0\") (f64 \"2.5\")))\n             (str (* (f64 \"2.0\") (f64 \"3.5\")))\n             (str (/ (f64 \"7.0\") (f64 \"2.0\")))\n             (< (f64 \"1.5\") (f64 \"2.5\"))\n             (> (f64 \"2.5\") (f64 \"1.5\"))\n             (= (f64 \"2.0\") (f64 2)))))", [
                True,
                9,
                15,
                12,
                0,
                2,
                10,
                True,
                30,
                None,
                99,
                3,
                5,
                4,
                2,
                0,
                3,
                101,
                111,
                20,
                101,
                "42",
                "1.5",
                "abc",
                "hi",
                "ell",
                sym("foo"),
                sym("ell"),
                sym("bar"),
                42,
                3,
                7,
                "abcd",
                "bcd",
                66,
                67,
                "4.0",
                "3.5",
                "-2.5",
                "7.0",
                "3.5",
                True,
                True,
                True
            ], xae_make_env()))
            else None
        )
        if al_truthy(xae_assert_run("v2-main", "(defstruct xpt x y)\n       (defstruct tpt (x i64) (y i64))\n       (defstruct tbox (val i64))\n       (defstruct lpt (a b))\n       (defun typed-add ((x i64) (y i64)) -> i64 (+ x y))\n       (defun-local typed-scale ((p tpt) (k i64)) -> i64 (fx* (tpt-x p) k))\n       (defun msum (xs acc)\n         (match xs\n           (nil acc)\n           ((cons h tl) (msum tl (fx+ acc h)))))\n       (let* ((sl (slice (slice \"xxFooBarzz\" 2 8) 3 6))\n              (mp (map-from-pairs '((a . 1) (b . 2))))\n              (mm (map-merge mp (map-from-pairs '((b . 9) (c . 3)))))\n              (va (f64-vec-from-list (list (f64 \"1.5\") 2)))\n              (vb (f64-vec-from-list '(4 5)))\n              (pv (pvec-push (pvec-push (pvec-empty) 10) 20))\n              (pv2 (pvec-set pv 0 99))\n              (pt (make-xpt 3 4))\n              (tp (make-tpt 5 6))\n              (tb (make-tbox 42))\n              (lp (make-lpt 8 9)))\n         (list\n           (bytes-skip-ws \"  \\tfoo\" 0)\n           (bytes-scan-atom \"foo(bar)\" 0)\n           (bytes-find-byte \"hello\" 0 108)\n           (bytes-find-byte \"hello\" 0 122)\n           (bytes-i64-at (bytes-u64 -7) 0)\n           (slicep sl) (slice-len sl) (slice-ref sl -1)\n           (slice-to-string sl) (slice-to-symbol sl) (slice-eq sl \"Bar\")\n           (map-get mm 'a) (map-get mm 'b) (map-get mm 'c)\n           (f64p (f64 1)) (f64->int (f64 \"3.9\")) (f64->str (f64sqrt (f64 \"2.25\")))\n           (f64->str (f64/ (f64- (f64* (f64+ (f64 1) (f64 2)) (f64 3)) (f64 1)) (f64 4)))\n           (f64< (f64 1) (f64 2)) (f64> (f64 2) (f64 1)) (f64= (f64 2) (f64 \"2.0\"))\n           (f64-vec-len va) (f64->str (f64-vec-ref va 0)) (f64->str (f64-vec-dot va vb))\n           (pvecp pv) (pvec-len pv) (pvec-ref pv 0) (pvec-ref pv2 0) (pvec-ref pv2 -1)\n           (pmap (lambda (x) (fx* x x)) '(1 2 3 4))\n           (xpt-p pt) (xpt-x (xpt-with-x pt 7))\n           (tpt-p tp) (tpt-y tp) (tbox-p tb) (tbox-val tb) (lpt-p lp) (lpt-b lp)\n           (typed-add 10 20) (typed-scale tp 3)\n           (match pt ((xpt a b) (fx+ a b)) (_ 0))\n           (msum '(1 2 3 4 5) 0)))", [
            3,
            3,
            2,
            -1,
            -7,
            True,
            3,
            114,
            "Bar",
            sym("bar"),
            True,
            1,
            9,
            3,
            True,
            3,
            "1.5",
            "2.0",
            True,
            True,
            True,
            2,
            "1.5",
            "16.0",
            True,
            2,
            10,
            99,
            20,
            [1, 4, 9, 16],
            True,
            7,
            True,
            6,
            True,
            42,
            True,
            9,
            30,
            15,
            7,
            15
        ], xae_make_env()))
        else None
    )

# Suite 14: Sprint 2-4 Parity (27 packed vecs, !T, !caps, with-arena, generics, refinements, :when, recv-match, module/import)
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_test_sprint234():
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
                                                                                                                            xae_assert_err("sp234-let-dup", "(let ((x 1) (x 2)) x)", xae_make_env())
                                                                                                                            if al_truthy(xae_assert_err("sp234-parlet-dup", "(par-let ((x 1) (x 2)) x)", xae_make_env()))
                                                                                                                            else None
                                                                                                                        )
                                                                                                                        if al_truthy(xae_assert_run("sp234-future-spawn-capture", "(let ((me (self)) (f (future 42))) (spawn (lambda () (send me (force f))) nil) (recv))", 42, xae_make_env()))
                                                                                                                        else None
                                                                                                                    )
                                                                                                                    if al_truthy(xae_assert_err("sp234-future-send-reject", "(send (self) (future 42))", xae_make_env()))
                                                                                                                    else None
                                                                                                                )
                                                                                                                if al_truthy(xae_assert_run("sp234-future-memo", "(let ((f (future (vec 1 2)))) (eq (force f) (force f)))", True, xae_make_env()))
                                                                                                                else None
                                                                                                            )
                                                                                                            if al_truthy(xae_assert_err("sp234-pfold-dotted", "(pfold (lambda (x) x) + 0 '(1 . 2))", xae_make_env()))
                                                                                                            else None
                                                                                                        )
                                                                                                        if al_truthy(xae_assert_err("sp234-pmapvec-non-vec", "(pmap-vec (lambda (x) x) '(1 2))", xae_make_env()))
                                                                                                        else None
                                                                                                    )
                                                                                                    if al_truthy(xae_assert_err("sp234-call-future", "((future 1))", xae_make_env()))
                                                                                                    else None
                                                                                                )
                                                                                                if al_truthy(xae_assert_err("sp234-force-lazy-err", "(let ((f (future (/ 1 0)))) (force f))", xae_make_env()))
                                                                                                else None
                                                                                            )
                                                                                            if al_truthy(xae_assert_err("sp234-force-non-future", "(force 42)", xae_make_env()))
                                                                                            else None
                                                                                        )
                                                                                        if al_truthy(xae_assert_run("sp234-parlet-future-pmapvec-pfold", "(module ParMod\n         (export compute)\n         (def compute ((x i64)) -> (list any)\n           (par-let (((x i64) (+ x 10))\n                     (y x))\n             (let* ((f1 (future (+ x y)))\n                    (f2 (future (+ x y)))\n                    (flazy (future (/ 1 0)))\n                    (v (pmap-vec (lambda (n) (* n 2)) #(1 2 3)))\n                    (f64s (pfold (lambda (k) k) (lambda (a b) (f64+ a b)) (f64 \"0.0\")\n                                 (f64-vec-from-list (list (f64 \"1.5\") (f64 \"2.5\")))))\n                    (f32s (pfold (lambda (k) k) (lambda (a b) (f64+ a b)) (f64 \"0.0\")\n                                 (f32-vec-from-list (list (f64 \"1.5\") (f64 \"2.5\"))))))\n               (list\n                 (+ x y)\n                 (futurep f1)\n                 (futurep flazy)\n                 (futurep 42)\n                 (functionp f1)\n                 (vecp f1)\n                 (format-sexp f1)\n                 (equal f1 f1)\n                 (equal f1 f2)\n                 (force f1)\n                 (force f1)\n                 (pfold (lambda (k) k) (lambda (a b) (cons b a)) nil '(1 2 3))\n                 (pfold (lambda (k) (+ k 1)) (lambda (a b) (+ a b)) 0 v)\n                 (pfold (lambda (k) k) (lambda (a b) (- a b)) 100 (i64-vec-from-list '(10 20 30)))\n                 (pfold (lambda (k) k) (lambda (a b) (+ a b)) 0 (i32-vec-from-list '(4 5)))\n                 (pfold (lambda (k) k) (lambda (a b) (+ a b)) 0 (u8-vec-from-list '(1 2 3)))\n                 (f64->str f64s)\n                 (f64->str f32s))))))\n       (import ParMod :only (compute))\n       (list (let ((f (future (/ 1 0)))) 42) (compute 5))", [
                                                                                            42,
                                                                                            [
                                                                                                20,
                                                                                                True,
                                                                                                True,
                                                                                                None,
                                                                                                None,
                                                                                                None,
                                                                                                "#<future>",
                                                                                                True,
                                                                                                None,
                                                                                                20,
                                                                                                20,
                                                                                                [3, 2, 1],
                                                                                                15,
                                                                                                40,
                                                                                                9,
                                                                                                6,
                                                                                                "4.0",
                                                                                                "4.0"
                                                                                            ]
                                                                                        ], xae_make_env()))
                                                                                        else None
                                                                                    )
                                                                                    if al_truthy(xae_assert_err("sp234-mod-unexported", "(module A (export pub) (def priv () 1) (def pub () (priv)))\n       (module B (import A) (def f () (A/priv)))", xae_make_env()))
                                                                                    else None
                                                                                )
                                                                                if al_truthy(xae_assert_run("sp234-module-import", "(module Core\n         (export Pair make-pair pair-a Option None Some box-it Box make-box box-val)\n         (data (Option a) (None) (Some (val a)))\n         (struct (Box a) (val a))\n         (struct Pair (a i64) (b i64))\n         (def box-it ((x i64)) -> (Box i64) (make-box x)))\n       (module Use\n         (export run-use)\n         (import Core :only (make-pair pair-a Some None box-it box-val) :as c)\n         (import Core)\n         (def run-use ((k i64)) -> i64\n           (let* ((p (c/make-pair k 9))\n                  (bx (c/box-it (c/pair-a p)))\n                  (o (Some (box-val bx))))\n             (match o\n               ((Some v) :when (> v 0) v)\n               ((Some _) 0)\n               (None -1)))))\n       (import Use :as u)\n       (list (u/run-use 7) (u/run-use -2))", [7, 0], xae_make_env()))
                                                                                else None
                                                                            )
                                                                            if al_truthy(xae_assert_run("sp234-recv-match", "(data Msg (Ping (n i64)) (Pong (s str)))\n       (defun sender (p)\n         (send p (Pong \"hi\"))\n         (send p (Ping 42)))\n       (let ((me (self)))\n         (send me 1)\n         (send me 20)\n         (send me 3)\n         (let* ((a (recv-match\n                     (n :when (> n 10) n)))\n                (b (recv-match\n                     ((:after 0) 'empty)))\n                (c (recv-match\n                     (x :when (< x 5) (* x 10))\n                     ((:after 0) 'none)))\n                (d (recv-timeout 100)))\n           (spawn sender (list me))\n           (let* ((p1 (recv-match\n                        ((Ping v) :when (> v 10) v)\n                        ((:after 2000) -1)))\n                  (s1 (recv-match\n                        ((Pong s) s)\n                        ((:after 2000) \"miss\"))))\n             (list a b c d p1 s1))))", [20, sym("empty"), 10, cons(sym("ok"), 3), 42, "hi"], xae_make_env()))
                                                                            else None
                                                                        )
                                                                        if al_truthy(xae_assert_run("sp234-bigint-str-idx-and-arena-depth", "(def arena-n (n) (if (= n 0) 7 (with-arena (arena-n (- n 1)))))\n       (def arena-esc (n) (if (= n 0) (return-val 9) (with-arena (arena-esc (- n 1)))))\n       (list\n         (xa-try (lambda () (string-ref \"abc\" 18446744073709551616)))\n         (xa-try (lambda () (char-code-at \"abc\" -9223372036854775809)))\n         (arena-n 64)\n         (xa-try (lambda () (arena-n 65)))\n         (catch-return (arena-esc 40))\n         (arena-n 64))", [
                                                                            [sym("err"), "Expected integer\n"],
                                                                            [sym("err"), "Expected integer\n"],
                                                                            7,
                                                                            [sym("err"), "with-arena nesting depth exceeded"],
                                                                            9,
                                                                            7
                                                                        ], xae_make_env()))
                                                                        else None
                                                                    )
                                                                    if al_truthy(xae_assert_err("sp234-bad-bang", "(def f ((x !i64)) x)", xae_make_env()))
                                                                    else None
                                                                )
                                                                if al_truthy(xae_assert_run("sp234-accept-dyn-cap", "(def f (g x) (!io !dyn) (funcall g x)) (f (lambda (u) (+ u 1)) 41)", 42, xae_make_env()))
                                                                else None
                                                            )
                                                            if al_truthy(xae_assert_err("sp234-reject-while", "(while nil 1)", xae_make_env()))
                                                            else None
                                                        )
                                                        if al_truthy(xae_assert_err("sp234-reject-setq", "(let ((x 1)) (setq x 2))", xae_make_env()))
                                                        else None
                                                    )
                                                    if al_truthy(xae_assert_err("sp234-reject-defvar", "(defvar g 1)", xae_make_env()))
                                                    else None
                                                )
                                                if al_truthy(xae_assert_err("sp234-reject-pure-cap", "(def f (x) !pure x)", xae_make_env()))
                                                else None
                                            )
                                            if al_truthy(xae_assert_err("sp234-bad-cap", "(def f (x) (!pure !io) x)", xae_make_env()))
                                            else None
                                        )
                                        if al_truthy(xae_assert_err("sp234-bad-ret-ref", "(def mk-bad ((x i64)) -> (i64 (> result 0)) (- x 10)) (mk-bad 5)", xae_make_env_ct()))
                                        else None
                                    )
                                    if al_truthy(xae_assert_err("sp234-bad-param-ref", "(def mk-pos ((x i64 (> x 0))) -> i64 x) (mk-pos 0)", xae_make_env_ct()))
                                    else None
                                )
                                if al_truthy(xae_assert_run("sp234-arena-caps-gen-ref-when", "(data (Option a) (None) (Some (val a)))\n       (data (Result a e) (Ok (val a)) (Err (err e)))\n       (struct (Box a) (val a))\n       (def mk-pos ((x i64 (> x 0))) -> (i64 (> result 0))\n         (+ x 1))\n       (def safe-opt ((o (Option i64))) -> ((Option i64) (some-p result)) (!io !fs-ro)\n         o)\n       (def dyn-apply ((f (fn (i64) i64)) (x i64)) -> i64 !dyn\n         (funcall f x))\n       (def fall ((o (Option i64))) -> i64\n         (match o\n           ((Some v) :when (> v 10) v)\n           ((Some v) (+ v 100))\n           (None -1)))\n       (def var-fall ((x i64)) -> i64\n         (match x\n           (n :when (> n 5) (* n 2))\n           (_ 0)))\n       (with-arena\n         (let (((v !f32-vec) (f32-vec-make 2 3))\n               ((bx (Box (Option i64))) (make-box (Some 12))))\n           (list\n             (mk-pos 4)\n             (some-val (safe-opt (box-val bx)))\n             (fall (box-val bx))\n             (fall (Some 3))\n             (fall (None))\n             (var-fall 7)\n             (var-fall 3)\n             (ok-p (Ok 1)) (err-p (Err \"e\"))\n             (box-p bx) (f64->int (f32-vec-sum v)))))", [5, 12, 12, 103, -1, 14, 0, True, True, True, 6], xae_make_env()))
                                else None
                            )
                            if al_truthy(xae_assert_err("sp234-f32-len-mis", "(f32-vec-dot (f32-vec-make 2 1) (f32-vec-make 3 1))", xae_make_env()))
                            else None
                        )
                        if al_truthy(xae_assert_err("sp234-i32-oob-val", "(i32-vec-from-list '(2147483648))", xae_make_env()))
                        else None
                    )
                    if al_truthy(xae_assert_err("sp234-u8-oob-val", "(u8-vec-make 2 256)", xae_make_env()))
                    else None
                )
                if al_truthy(xae_assert_err("sp234-u8-find-oob", "(u8-vec-find (u8-vec-from-list '(1 2)) 1 3)", xae_make_env()))
                else None
            )
            if al_truthy(xae_assert_err("sp234-u8-find-neg", "(u8-vec-find (u8-vec-from-list '(1 2)) 1 -1)", xae_make_env()))
            else None
        )
        if al_truthy(xae_assert_run("sp234-packed-vecs", "(let* ((fv0 (f32-vec-make 3 (f64 \"1.5\")))\n              (fv1 (f32-vec-from-list (list 2 (f64 \"3.5\") -1)))\n              (fv2 (f32-vec-set fv1 -1 (f64 \"4.0\")))\n              (fva (f32-vec-add fv0 fv2))\n              (fvs (f32-vec-scale fv1 (f64 \"2.0\")))\n              (iv0 (i32-vec-make 2 2147483647))\n              (iv1 (i32-vec-from-list '(1 2)))\n              (iv-wrap (i32-vec-add iv0 iv1))\n              (iv-big (i32-vec-from-list '(2147483647 2147483647)))\n              (iv-d1 (i32-vec-from-list '(46341 46341)))\n              (iv-set (i32-vec-set iv1 -1 -5))\n              (uv0 (u8-vec-make 4 65))\n              (uv1 (u8-vec-from-list '(10 65 200 65 255)))\n              (uv2 (u8-vec-set uv1 -1 0)))\n         (list\n           (f32-vecp fv0) (f32-vecp uv0) (f32-vec-len fv0)\n           (f64->str (f32-vec-ref fv0 1)) (f64->str (f32-vec-ref fv2 -1))\n           (f64->str (f32-vec-ref fv1 2))\n           (f64->str (f32-vec-dot fv0 fv2))\n           (f64->str (f32-vec-sum fva))\n           (f64->str (f32-vec-sum fvs))\n           (i32-vecp iv0) (i32-vec-len iv-wrap)\n           (i32-vec-ref iv-wrap 0) (i32-vec-ref iv-wrap -1)\n           (i32-vec-ref iv-set 1)\n           (i32-vec-sum iv-big)\n           (i32-vec-dot iv-d1 iv-d1)\n           (u8-vecp uv1) (u8-vec-len uv1)\n           (u8-vec-ref uv1 -1) (u8-vec-ref uv2 4)\n           (u8-vec-find uv1 65 0) (u8-vec-find uv1 65 2) (u8-vec-find uv1 99 0)\n           (u8-vec-sum uv1)\n           (len fv0) (len iv1) (len uv1)\n           (f64->str (at fv1 1)) (at iv-set -1) (at uv1 2)\n           (i32-vec-ref (put iv1 0 77) 0) (u8-vec-ref (put uv2 0 123) 0)\n           (equal (f32-vec-from-list '(1 2)) (f32-vec-from-list '(1 2)))\n           (equal (i32-vec-from-list '(1 2)) (i32-vec-from-list '(1 3)))\n           (equal (u8-vec-from-list '(1 2)) (u8-vec-from-list '(1 2)))\n           (progn (send (self) (list fv0 iv1 uv1))\n                  (let ((m (recv)))\n                    (list (f32-vecp (nth 0 m)) (i32-vec-sum (nth 1 m)) (u8-vec-sum (nth 2 m)))))))", [
            True,
            None,
            3,
            "1.5",
            "4.0",
            "-1.0",
            "14.25",
            "14.0",
            "9.0",
            True,
            2,
            -2147483648,
            -2147483647,
            -5,
            4294967294,
            4294976562,
            True,
            5,
            255,
            0,
            1,
            3,
            -1,
            595,
            3,
            2,
            5,
            "3.5",
            -5,
            200,
            77,
            123,
            True,
            None,
            True,
            [True, 3, 595]
        ], xae_make_env()))
        else None
    )

# Dispatches a single built-in self-test suite by short name across all 15 verification suites.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_run_suite_by_name(nm):
    if al_equal(nm, "vec"):
        return xae_test_vec()
    elif al_equal(nm, "mv"):
        return xae_test_mv()
    elif al_equal(nm, "fx"):
        return xae_test_fx()
    elif al_equal(nm, "case"):
        return xae_test_case()
    elif al_equal(nm, "pmap"):
        return xae_test_pmap()
    elif al_equal(nm, "bytes"):
        return xae_test_bytes()
    elif al_equal(nm, "str"):
        return xae_test_str()
    elif al_equal(nm, "vis"):
        return xae_test_vis()
    elif al_equal(nm, "jit"):
        return xae_test_jit()
    elif al_equal(nm, "actor"):
        return xae_test_actor()
    elif al_equal(nm, "dist"):
        return xae_test_dist()
    elif al_equal(nm, "sys"):
        return xae_test_sys()
    elif al_equal(nm, "v2"):
        return xae_test_v2()
    elif al_equal(nm, "sprint234"):
        return xae_test_sprint234()
    elif al_equal(nm, "parity"):
        return xae_test_parity()
    else:
        return None

# An error (or return-val unwinding) must not leave stale recursion-depth /
# pending-return-check state behind in a reused environment.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_parity_state_reuse():
    ok, _v, env = xae_try_run_ex("(def deep (n) (if (= n 0) 0 (+ 1 (deep (- n 1))))) (def tt ((n i64)) -> i64 (if (= n 0) 0 (+ 1 (tt (- n 1)))))", xae_make_env())
    return (
        (
            (
                (
                    xae_assert_run("par-state-4", "(list (deep 3000) (tt 3000) (catch-return (+ 1 (return-val 5))))", [3000, 3000, 5], env)
                    if al_truthy(xae_assert_err("par-state-3", "(tt \"x\")", env))
                    else None
                )
                if al_truthy(xae_assert_err("par-state-2", "(tt 1000000)", env))
                else None
            )
            if al_truthy(xae_assert_err("par-state-1", "(deep 1000000)", env))
            else None
        )
        if al_truthy(ok)
        else None
    )

# Suite 15: compiled-runtime parity regressions (reference evaluator must agree with AOT)
# Error-message wording parity with the compiled runtime (DF-7 / DF-11 / apply limit / arity / string-append).
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_parity_error_wording():
    return xae_assert_run("par-err-wording", "(def id (x) x)\n     (def two (a b) (+ a b))\n     (def ti ((x i64)) (+ x 1))\n     (def il (n acc) (if (<= n 0) acc (il (- n 1) (cons n acc))))\n     (def rt-msg (e) (if (and (vecp e) (eq (at e 0) 'err)) (at e 1) e))\n     (list\n       (rt-msg (xa-try (lambda () (parse-lisp (id nil)))))\n       (rt-msg (xa-try (lambda () (apply two (il 1031 nil)))))\n       (rt-msg (xa-try (lambda () (apply (lambda (x) x) 1 (il 1031 nil)))))\n       (rt-msg (xa-try (lambda () (apply (id car) (il 1031 nil)))))\n       (rt-msg (xa-try (lambda () (apply string-append (il 1100 nil)))))\n       (rt-msg (xa-try (lambda () (apply cat (il 1100 nil)))))\n       (rt-msg (xa-try (lambda () (apply append (il 1 nil) (il 1100 nil)))))\n       (rt-msg (xa-try (lambda () (string-append (id 5) \"a\"))))\n       (rt-msg (xa-try (lambda () (cat (id 5)))))\n       (rt-msg (xa-try (lambda () (funcall (id two) 1))))\n       (rt-msg (xa-try (lambda () (funcall (id two) 1 2 3))))\n       (rt-msg (xa-try (lambda () (funcall (lambda (a) a)))))\n       (rt-msg (xa-try (lambda () ((id (lambda (a) a)) 1 2))))\n       (rt-msg (xa-try (lambda () (apply (id two) (cons 1 2)))))\n       (rt-msg (xa-try (lambda () ((id 5) 1))))\n       (rt-msg (xa-try (lambda () (ti (id \"s\")))))\n       (rt-msg (xa-try (lambda () (vec-ref (vec 1 2) (id 5)))))\n       (rt-msg (xa-try (lambda () (+ 1 (id \"a\")))))\n       (rt-msg (xa-try (lambda () (map-get (id 5) 1))))\n       (rt-msg (xa-try (lambda () (i64-vec-make (id -1) 0))))\n       (rt-msg (xa-try (lambda () (u8-vec-make (id 999999999) 0))))\n       (rt-msg (xa-try (lambda () (i64-vec-ref (id (vec 1)) 0))))\n       (rt-msg (xa-try (lambda () (f64-vec-sum (id 5)))))\n       (rt-msg (xa-try (lambda () (u8-vec-ref (id \"s\") 0))))\n       (rt-msg (xa-try (lambda () (f64-vec-scale (f64-vec-from-list (list 1.5)) (id 2)))))\n       (rt-msg (xa-try (lambda () (f64-vec-axpy (id \"s\") (f64-vec-from-list (list 1.5)) (f64-vec-from-list (list 1.5))))))\n       (rt-msg (xa-try (lambda () (len (id 5)))))\n       (rt-msg (xa-try (lambda () (error \"user boom\")))))", [
        "Expected string\n",
        "Arity mismatch: apply of two with more than 1030 arguments exceeds the apply argument limit of 1030 (only +, *, list, vec, append and string-append accept longer lists)\n",
        "Arity mismatch: apply of function with more than 1030 arguments exceeds the apply argument limit of 1030 (only +, *, list, vec, append and string-append accept longer lists)\n",
        "Arity mismatch: apply of function with more than 1030 arguments exceeds the apply argument limit of 1030 (only +, *, list, vec, append and string-append accept longer lists)\n",
        "string-append expects strings, got integer\n",
        "string-append expects strings, got integer\n",
        "append expects lists, got integer\n",
        "Expected string\n",
        "Expected string\n",
        "Arity mismatch: two expects 2 arguments, got 1\n",
        "Arity mismatch: two expects 2 arguments, got 3\n",
        "Arity mismatch: function expects 1 argument, got 0\n",
        "Arity mismatch: function expects 1 argument, got 2\n",
        "apply expects a proper list as its last argument, got integer\n",
        "Not callable\n",
        "Type error: expected i64, got string\n",
        "Index out of bounds\n",
        "Expected integer\n",
        "Expected map\n",
        "Vector size out of range (valid sizes are 0 to 33554432 elements)\n",
        "Vector size out of range (valid sizes are 0 to 268435456 elements)\n",
        "i64-vec operation expects an i64-vec, got vec\n",
        "f64-vec operation expects an f64-vec, got integer\n",
        "u8-vec operation expects a u8-vec, got string\n",
        "expected an f64 value, got integer\n",
        "expected an f64 value, got string\n",
        "len expects str, vec, map, slice, or list, got integer\n",
        "user boom"
    ], xae_make_env())

# Protect the runtime twins across def/struct/data/defmacro spellings, including mixed-case generic headers.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_test_reserved_twins():
    env = xae_make_env()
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
                                                        xae_assert_run("public-pvec-override", "(def pvec-len (pv) 987) (list (pvec-len (pvec-empty)) (xa-pvec-len (pvec-empty)))", [987, 0], env)
                                                        if al_truthy(xae_assert_err_msg("reserved-defmacro-pvec", "(defmacro xa-pvec-len (x) 999) (xa-pvec-len (pvec-empty))", "reserved name", env))
                                                        else None
                                                    )
                                                    if al_truthy(xae_assert_err_msg("reserved-struct-parse-acc", "(struct xa-std-parse-lisp (try i64))", "Reserved internal name: xa-std-parse-lisp-try", env))
                                                    else None
                                                )
                                                if al_truthy(xae_assert_err_msg("reserved-struct-pvec-acc", "(struct xa-pvec (len i64) (ref i64))", "Reserved internal name: xa-pvec-len", env))
                                                else None
                                            )
                                            if al_truthy(xae_assert_err_msg("reserved-struct-pred", "(struct xa-pvec-ok (v i64))", "Reserved internal name: xa-pvec-ok-p", env))
                                            else None
                                        )
                                        if al_truthy(xae_assert_err_msg("reserved-data-field-acc", "(data Fake (xa-pvec (ref any)))", "Reserved internal name: xa-pvec-ref", env))
                                        else None
                                    )
                                    if al_truthy(xae_assert_err_msg("reserved-data-var-pred", "(data Fake (xa-pvec-ok (x any)))", "Reserved internal name: xa-pvec-ok-p", env))
                                    else None
                                )
                                if al_truthy(xae_assert_err_msg("reserved-data-pvec-pred", "(data xa-pvec-ok (V))", "Reserved internal name: xa-pvec-ok-p", env))
                                else None
                            )
                            if al_truthy(xae_assert_err_msg("reserved-data-pvec-len", "(data Fake (xa-pvec-len (x any)))", "Reserved internal name: xa-pvec-len", env))
                            else None
                        )
                        if al_truthy(xae_assert_err_msg("reserved-data-parse", "(data Fake (xa-std-parse-lisp-try (x any)))", "Reserved internal name: xa-std-parse-lisp-try", env))
                        else None
                    )
                    if al_truthy(xae_assert_err_msg("reserved-parse", "(defun-local (|XA-Std-Parse-Lisp-Try| a) ((x a)) x)", "Reserved internal name:", env))
                    else None
                )
                if al_truthy(xae_assert_err_msg("reserved-pvec-ref", "(def- xa-pvec-ref (x i) nil)", "Reserved internal name: xa-pvec-ref", env))
                else None
            )
            if al_truthy(xae_assert_err_msg("reserved-pvec-len", "(defun xa-pvec-len (x) nil)", "Reserved internal name: xa-pvec-len", env))
            else None
        )
        if al_truthy(xae_assert_err_msg("reserved-pvec-p", "(def xa-pvec-ok-p (x) nil)", "Reserved internal name: xa-pvec-ok-p", env))
        else None
    )

# Suite 15 self-test covering compiled-runtime parity: non-list tolerance, lenient int, BigInt indices, typed guards, TCO, macros, and error wording.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_test_parity():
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
                                                                                                                                                                                                                                                                                                                                                                                                    (xae_parity_wave2_typing() if al_truthy(xae_parity_error_wording()) else None)
                                                                                                                                                                                                                                                                                                                                                                                                    if al_truthy(xae_parity_state_reuse())
                                                                                                                                                                                                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                                                                                                                                                                if al_truthy(xae_assert_run("par-xa-try-nested-jit-call", "(xa-try (lambda ()\n         (xa-jit-call '((def f () !try (xa-try (lambda () (error \"inner\"))))) \"f\" nil)))", [sym("ok"), [sym("err"), "inner"]], xae_make_env()))
                                                                                                                                                                                                                                                                                                                                                                                                else None
                                                                                                                                                                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                                                                                                                                                                            if al_truthy(xae_assert_run("par-mod-mac-map-get-or-default", "(module M\n         (def helper (x) (+ x 10))\n         (def- mk (x) `(helper ,x))\n         (defmacro m1 (x) (map-get-or (map 'a 1) 'missing `(helper ,x)))\n         (defmacro m2 (x) (get-or (map 'a 1) 'missing (mk x)))\n         (export helper m1 m2))\n       (import M :only (m1 m2))\n       (list (m1 5) (m2 7))", [15, 17], xae_make_env()))
                                                                                                                                                                                                                                                                                                                                                                                            else None
                                                                                                                                                                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                                                                                                                                                                        if al_truthy(xae_assert_err("par-param-function-type-check", "(def f ((g (function (i64) i64))) g) (f 123)", xae_make_env()))
                                                                                                                                                                                                                                                                                                                                                                                        else None
                                                                                                                                                                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                                                                                                                                                                    if al_truthy(xae_assert_err("par-param-container-bad-arity-map", "(struct S (m (map i64))) 1", xae_make_env()))
                                                                                                                                                                                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                                                                                                                                                if al_truthy(xae_assert_err("par-param-container-bad-arity-vec", "(def f ((v (vec i64 str))) v) (f #(1 2))", xae_make_env()))
                                                                                                                                                                                                                                                                                                                                                                                else None
                                                                                                                                                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                                                                                                                                                            if al_truthy(xae_assert_err("par-param-container-bad-bang-i64vec", "(def f ((v (!i64-vec i64))) v) (f \"bad\")", xae_make_env()))
                                                                                                                                                                                                                                                                                                                                                                            else None
                                                                                                                                                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                                                                                                                                                        if al_truthy(xae_assert_err("par-param-container-bad-arity-umap", "(def f ((m (!map i64))) m) (f (map 'a 1))", xae_make_env()))
                                                                                                                                                                                                                                                                                                                                                                        else None
                                                                                                                                                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                                                                                                                                                    if al_truthy(xae_assert_err("par-param-container-bad-arity-uvec", "(def f ((v (!vec i64 str))) v) (f #(1 2))", xae_make_env()))
                                                                                                                                                                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                                                                                                                                if al_truthy(xae_assert_err("par-param-container-bad-bang-list", "(def f ((xs (!list i64))) xs) (f '(1))", xae_make_env()))
                                                                                                                                                                                                                                                                                                                                                                else None
                                                                                                                                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                                                                                                                                            if al_truthy(xae_assert_err("par-param-container-bad-pv", "(def f ((p (pvec i64))) -> (pvec i64) p) (f #(1 2))", xae_make_env()))
                                                                                                                                                                                                                                                                                                                                                            else None
                                                                                                                                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                                                                                                                                        if al_truthy(xae_assert_err("par-param-container-bad-um", "(def f ((m (!map str i64))) -> (!map str i64) m) (f #(1))", xae_make_env()))
                                                                                                                                                                                                                                                                                                                                                        else None
                                                                                                                                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                                                                                                                                    if al_truthy(xae_assert_err("par-param-container-bad-uv", "(def f ((v (!vec i64))) -> (!vec i64) v) (f '(1 2))", xae_make_env()))
                                                                                                                                                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                                                                                                                if al_truthy(xae_assert_run("par-param-containers", "(struct Box (vs (vec i64)) (pv (pvec i64)) (mp (map str i64)) (pr (pair str i64)) (ls (list i64)))\n       (data Cont (CV (v (!vec i64))) (CM (m (!map str i64))) (CP (pv (pvec i64))))\n       (def f-uv ((v (!vec i64))) -> (!vec i64) (vec-set v 0 99))\n       (def f-um ((m (!map str i64))) -> (!map str i64) (map-put m \"k\" 7))\n       (def f-pv ((p (pvec i64))) -> (pvec i64) (pvec-push p 5))\n       (def f-ls ((xs (list i64)) (pr (pair str i64))) -> (pair str i64) (cons (car pr) (list-head-or xs 0)))\n       (let* (((v (!vec i64)) #(1 2))\n              ((m (!map str i64)) (map \"a\" 1))\n              ((p (pvec i64)) (pvec-push (pvec-empty) 3))\n              (b (make-box v p m (cons \"x\" 4) '(10 20))))\n         (list (vec-ref (f-uv v) 0)\n               (map-get (f-um m) \"k\")\n               (pvec-len (f-pv p))\n               (f-ls (box-ls b) (box-pr b))\n               (cv-p (CV v))\n               (cm-p (CM m))\n               (cp-p (CP p))))", [99, 7, 2, cons("x", 10), True, True, True], xae_make_env()))
                                                                                                                                                                                                                                                                                                                                                else None
                                                                                                                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                                                                                                                            if al_truthy(xae_assert_run("par-xa-try-nested", "(list\n         (xa-try (lambda () (xa-try (lambda () (error \"inner\")))))\n         (xa-try (lambda () (xa-try (lambda () (xa-try (lambda () 42))))))\n         (xa-try (lambda ()\n                   (let ((r1 (xa-try (lambda () (error \"e1\"))))\n                         (r2 (xa-try (lambda () 7))))\n                     (list r1 r2))))\n         (xa-try (lambda ()\n                   (let ((_ (xa-try (lambda () 1))))\n                     (error \"outer\"))))\n         (catch-return\n           (xa-try (lambda ()\n                     (xa-try (lambda () (return-val 99)))))))", [
                                                                                                                                                                                                                                                                                                                                                [sym("ok"), [sym("err"), "inner"]],
                                                                                                                                                                                                                                                                                                                                                [sym("ok"), [sym("ok"), [sym("ok"), 42]]],
                                                                                                                                                                                                                                                                                                                                                [sym("ok"), [[sym("err"), "e1"], [sym("ok"), 7]]],
                                                                                                                                                                                                                                                                                                                                                [sym("err"), "outer"],
                                                                                                                                                                                                                                                                                                                                                [sym("ok"), [sym("err"), "return-val outside catch-return\n"]]
                                                                                                                                                                                                                                                                                                                                            ], xae_make_env()))
                                                                                                                                                                                                                                                                                                                                            else None
                                                                                                                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                                                                                                                        if al_truthy(xae_assert_run("par-stdlib-get-or-errs", "(list\n         (xa-try (lambda () (map-get-or 5 'a 0)))\n         (xa-try (lambda () (get-or 5 'a 0)))\n         (xa-try (lambda () (vec-get-or '(1) 0 0)))\n         (xa-try (lambda () (vec-get-or #(1) \"x\" 0)))\n         (xa-try (lambda () (pvec-get-or #(1) 0 0)))\n         (xa-try (lambda () (pvec-get-or (pvec-empty) \"x\" 0)))\n         (xa-try (lambda () (list-head-or 42 0)))\n         (xa-try (lambda () (try-parse-lisp 123)))\n         (equal (vec-ref (try-parse-lisp \"(a b\") 1)\n                (vec-ref (xa-try (lambda () (parse-lisp \"(a b\"))) 1)))", [
                                                                                                                                                                                                                                                                                                                                            [sym("err"), "map-get-or: expected map"],
                                                                                                                                                                                                                                                                                                                                            [sym("err"), "map-get-or: expected map"],
                                                                                                                                                                                                                                                                                                                                            [sym("err"), "vec-get-or: expected vec"],
                                                                                                                                                                                                                                                                                                                                            [sym("err"), "vec-get-or: expected integer index"],
                                                                                                                                                                                                                                                                                                                                            [sym("err"), "pvec-get-or: expected pvec"],
                                                                                                                                                                                                                                                                                                                                            [sym("err"), "pvec-get-or: expected integer index"],
                                                                                                                                                                                                                                                                                                                                            [sym("err"), "list-head-or: expected list"],
                                                                                                                                                                                                                                                                                                                                            [sym("err"), "Expected string\n"],
                                                                                                                                                                                                                                                                                                                                            True
                                                                                                                                                                                                                                                                                                                                        ], xae_make_env()))
                                                                                                                                                                                                                                                                                                                                        else None
                                                                                                                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                                                                                                                    if al_truthy(xae_assert_run("par-stdlib-get-or", "(let ((m (map 'a 1 'b nil)) (v #(10 20 30)) (pv (pvec-push (pvec-push (pvec-empty) 7) 8)))\n         (list\n           (map-get-or m 'a 99)\n           (map-get-or m 'b 99)\n           (map-get-or m 'c 99)\n           (get-or m 'a 99)\n           (get-or m 'b 99)\n           (get-or m 'c 99)\n           (vec-get-or v 0 -1)\n           (vec-get-or v -1 -1)\n           (vec-get-or v 3 -1)\n           (vec-get-or v -4 -1)\n           (vec-get-or v 100000000000000000000 -1)\n           (vec-get-or #() 0 -1)\n           (pvec-get-or pv 0 -1)\n           (pvec-get-or pv -1 -1)\n           (pvec-get-or pv 2 -1)\n           (pvec-get-or pv -3 -1)\n           (pvec-get-or (pvec-empty) 0 -1)\n           (list-head-or '(5 6) -1)\n           (list-head-or nil -1)\n           (list-head-or (cons 9 10) -1)\n           (try-parse-lisp \"(+ 1 2) 3\")\n           (vec-ref (try-parse-lisp \"(1 2\") 0)))", [
                                                                                                                                                                                                                                                                                                                                        1,
                                                                                                                                                                                                                                                                                                                                        None,
                                                                                                                                                                                                                                                                                                                                        99,
                                                                                                                                                                                                                                                                                                                                        1,
                                                                                                                                                                                                                                                                                                                                        None,
                                                                                                                                                                                                                                                                                                                                        99,
                                                                                                                                                                                                                                                                                                                                        10,
                                                                                                                                                                                                                                                                                                                                        30,
                                                                                                                                                                                                                                                                                                                                        -1,
                                                                                                                                                                                                                                                                                                                                        -1,
                                                                                                                                                                                                                                                                                                                                        -1,
                                                                                                                                                                                                                                                                                                                                        -1,
                                                                                                                                                                                                                                                                                                                                        7,
                                                                                                                                                                                                                                                                                                                                        8,
                                                                                                                                                                                                                                                                                                                                        -1,
                                                                                                                                                                                                                                                                                                                                        -1,
                                                                                                                                                                                                                                                                                                                                        -1,
                                                                                                                                                                                                                                                                                                                                        5,
                                                                                                                                                                                                                                                                                                                                        -1,
                                                                                                                                                                                                                                                                                                                                        9,
                                                                                                                                                                                                                                                                                                                                        [sym("ok"), [[sym("+"), 1, 2], 3]],
                                                                                                                                                                                                                                                                                                                                        sym("err")
                                                                                                                                                                                                                                                                                                                                    ], xae_make_pure_env()))
                                                                                                                                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                                                                                                if al_truthy(xae_assert_run("par-qq-f64", "(list (f64p (car `(2.0))) (f64p (car `(,2.0))) (f64p (vec-ref `#(2.0) 0)))", [None, True, True], xae_make_env()))
                                                                                                                                                                                                                                                                                                                                else None
                                                                                                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                                                                                                            if al_truthy(xae_assert_run("par-mac-f64-ast", "(defmacro m (x) (f64p x)) (list (m 2.0) (m '2.0))", [None, None], xae_make_env()))
                                                                                                                                                                                                                                                                                                                            else None
                                                                                                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                                                                                                        if al_truthy(xae_assert_err("par-mac-param-dot-quote", "(defmacro m (a . quote) 1) 42", xae_make_env()))
                                                                                                                                                                                                                                                                                                                        else None
                                                                                                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                                                                                                    if al_truthy(xae_assert_err("par-mac-param-rest-quote", "(defmacro m (&rest quote) 1) 42", xae_make_env()))
                                                                                                                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                                                                                if al_truthy(xae_assert_err("par-mac-param-quote", "(defmacro m (quote) 1) 42", xae_make_env()))
                                                                                                                                                                                                                                                                                                                else None
                                                                                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                                                                                            if al_truthy(xae_assert_err("par-preval-vec-xam", "(defmacro id (x) x) #(__xam_bad)", xae_make_env()))
                                                                                                                                                                                                                                                                                                            else None
                                                                                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                                                                                        if al_truthy(xae_assert_err("par-preval-defminus-xam", "(def- __xam_bad () 1) 42", xae_make_env()))
                                                                                                                                                                                                                                                                                                        else None
                                                                                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                                                                                    if al_truthy(xae_assert_err("par-preval-def-xam", "(def __xam_bad () 1) 42", xae_make_env()))
                                                                                                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                                                                if al_truthy(xae_assert_err("par-preval-qq-vec", "(defmacro id (x) x) `#(,__xa_raw_i64_ref)", xae_make_env()))
                                                                                                                                                                                                                                                                                                else None
                                                                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                                                                            if al_truthy(xae_assert_err("par-preval-drop-mac", "(defmacro drop (x) 42) (drop __xa_raw_i64_ref)", xae_make_env()))
                                                                                                                                                                                                                                                                                            else None
                                                                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                                                                        if al_truthy(xae_assert_err("par-preval-unused-mac", "(defmacro unused () __xa_raw_i64_ref) 42", xae_make_env()))
                                                                                                                                                                                                                                                                                        else None
                                                                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                                                                    if al_truthy(xae_assert_run("par-mod-rw-qq-vec", "(module m (export f) (def- h () 42) (def f () `#(,(h)))) (import m) (m/f)", [42], xae_make_env()))
                                                                                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                                                if al_truthy(xae_assert_run("par-mac-uses-any-vec", "(defmacro inc (x) `(+ ,x 1)) `#(1 ,(inc 41) ,@(list (inc 2)))", [1, 42, 3], xae_make_env()))
                                                                                                                                                                                                                                                                                else None
                                                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                                                            if al_truthy(xae_assert_run("par-mac-uses-code-qq-vec", "(defmacro m1 (x) `(+ ,x 1)) (defmacro m2 (y) `#(,(m1 y))) (m2 41)", [42], xae_make_env()))
                                                                                                                                                                                                                                                                            else None
                                                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                                                        if al_truthy(xae_assert_run("par-mac-max-mg-bigint", "(defmacro m () `(let ((a# 99)) (list 'a# a#))) (let ((__mg_1000000000000000_a 42) (v #(__mg_1000000000000000_a)) (r (m))) (list __mg_1000000000000000_a (not (eq (car r) (vec-ref v 0))) (cadr r)))", [42, True, 99], xae_make_env()))
                                                                                                                                                                                                                                                                        else None
                                                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                                                    if al_truthy(xae_assert_run("par-mac-vec-rw-gs", "(defmacro m (v) `(let ((a# 10)) (list #(a# ,v) a#))) (let ((r (m 20))) (list (vecp (car r)) (symbolp (vec-ref (car r) 0)) (not (equal (vec-ref (car r) 0) 'a#)) (vec-ref (car r) 1) (cadr r)))", [True, True, True, 20, 10], xae_make_env()))
                                                                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                                if al_truthy(xae_assert_err("par-mac-vec-out-vlit", "(defmacro bad2 () (vec (sym \"__xa_vec_lit\"))) (bad2)", xae_make_env()))
                                                                                                                                                                                                                                                                else None
                                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                                            if al_truthy(xae_assert_err("par-mac-vec-out-mtop", "(defmacro bad () (vec (sym \"__xa_mod_top\"))) (bad)", xae_make_env()))
                                                                                                                                                                                                                                                            else None
                                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                                        if al_truthy(xae_assert_err("par-mod-9seg", "(module a.b.c.d.e.f.g.h.i (export f) (def f () 1))", xae_make_env()))
                                                                                                                                                                                                                                                        else None
                                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                                    if al_truthy(xae_assert_run("par-xa-try", "(list (vec-ref (xa-try (lambda () (car 5))) 0) (xa-try (lambda () 7)) (vec-ref (xa-try (lambda () (vec-ref (vec 1) 5))) 0) (vec-ref (xa-try (lambda () (nth 100000000000000000000 (list 1)))) 0))", [sym("err"), [sym("ok"), 7], sym("err"), sym("err")], xae_make_env()))
                                                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                if al_truthy(xae_assert_run("par-deep-recovers", "(def deep (n) (if (= n 0) 0 (+ 1 (deep (- n 1))))) (list (vec-ref (xa-try (lambda () (deep 1000000))) 0) (deep 100))", [sym("err"), 100], xae_make_env()))
                                                                                                                                                                                                                                                else None
                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                            if al_truthy(xae_assert_err("par-deep-overflow-pmap", "(def deep (n) (if (= n 0) 0 (+ 1 (car (pmap deep (list (- n 1))))))) (deep 1000000)", xae_make_env()))
                                                                                                                                                                                                                                            else None
                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                        if al_truthy(xae_assert_err("par-deep-overflow-typed", "(def deep ((n i64)) -> i64 (if (= n 0) 0 (+ 1 (deep (- n 1))))) (deep 1000000)", xae_make_env()))
                                                                                                                                                                                                                                        else None
                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                    if al_truthy(xae_assert_err("par-deep-overflow-let", "(def deep (n) (if (= n 0) 0 (let ((r (deep (- n 1)))) (+ r 1)))) (deep 1000000)", xae_make_env()))
                                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                if al_truthy(xae_assert_err("par-if-extra-args", "(if t 1 2 3)", xae_make_env()))
                                                                                                                                                                                                                                else None
                                                                                                                                                                                                                            )
                                                                                                                                                                                                                            if al_truthy(xae_assert_err("par-unary-sub-f64", "(- (f64 \"1.5\"))", xae_make_env()))
                                                                                                                                                                                                                            else None
                                                                                                                                                                                                                        )
                                                                                                                                                                                                                        if al_truthy(xae_assert_err("par-deep-overflow", "(def deep (n) (if (= n 0) 0 (+ 1 (deep (- n 1))))) (deep 1000000)", xae_make_env()))
                                                                                                                                                                                                                        else None
                                                                                                                                                                                                                    )
                                                                                                                                                                                                                    if al_truthy(xae_assert_run("par-deep-ok", "(def deep (n) (if (= n 0) 0 (+ 1 (deep (- n 1))))) (deep 3000)", 3000, xae_make_env()))
                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                )
                                                                                                                                                                                                                if al_truthy(xae_assert_run("par-typed-tco", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (def lp ((n i64) (acc i64)) -> i64 (if (= n 0) acc (lp (- n 1) (+ acc 1)))) (def ev1 ((n i64)) -> i64 (if (= n 0) 0 (od1 (- n 1)))) (def od1 ((n i64)) -> i64 (if (= n 0) 1 (ev1 (- n 1)))) (list (lp 300000 0) (ev1 300001))", [300000, 1], xae_make_env()))
                                                                                                                                                                                                                else None
                                                                                                                                                                                                            )
                                                                                                                                                                                                            if al_truthy(xae_assert_run("par-typed-match-unchecked", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (list (match (id (vec-set (Lit 5) 1 \"evil\")) ((Lit n) n) (_ 0)) (let ((p (id 7))) p))", ["evil", 7], xae_make_env()))
                                                                                                                                                                                                            else None
                                                                                                                                                                                                        )
                                                                                                                                                                                                        if al_truthy(xae_assert_err("par-typed-return-tail", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (def f5 (x) -> i64 (f6 x)) (def f6 (x) -> str x) (f5 (id 5))", xae_make_env()))
                                                                                                                                                                                                        else None
                                                                                                                                                                                                    )
                                                                                                                                                                                                    if al_truthy(xae_assert_err("par-typed-return", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (def f4 (x) -> i64 x) (f4 (id \"a\"))", xae_make_env()))
                                                                                                                                                                                                    else None
                                                                                                                                                                                                )
                                                                                                                                                                                                if al_truthy(xae_assert_err("par-typed-param-data", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (def f3 ((e Expr)) 1) (f3 (id nil))", xae_make_env()))
                                                                                                                                                                                                else None
                                                                                                                                                                                            )
                                                                                                                                                                                            if al_truthy(xae_assert_err("par-typed-param-struct", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (def f2 ((p Pt)) 1) (f2 (id (Lit 1)))", xae_make_env()))
                                                                                                                                                                                            else None
                                                                                                                                                                                        )
                                                                                                                                                                                        if al_truthy(xae_assert_err("par-typed-param", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (def f1 ((x i64)) x) (f1 (id \"a\"))", xae_make_env()))
                                                                                                                                                                                        else None
                                                                                                                                                                                    )
                                                                                                                                                                                    if al_truthy(xae_assert_err("par-typed-wrong-data", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (lit-n (id 5))", xae_make_env()))
                                                                                                                                                                                    else None
                                                                                                                                                                                )
                                                                                                                                                                                if al_truthy(xae_assert_err("par-typed-wrong-struct", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (pt-x (id (Lit 1)))", xae_make_env()))
                                                                                                                                                                                else None
                                                                                                                                                                            )
                                                                                                                                                                            if al_truthy(xae_assert_err("par-typed-forged-struct", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (pt-x (id (vec-set (make-pt 1 \"a\") 1 \"evil\")))", xae_make_env()))
                                                                                                                                                                            else None
                                                                                                                                                                        )
                                                                                                                                                                        if al_truthy(xae_assert_err("par-typed-forged-add", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (add-l (id (vec-set (Add (Lit 1) (Lit 2)) 1 5)))", xae_make_env()))
                                                                                                                                                                        else None
                                                                                                                                                                    )
                                                                                                                                                                    if al_truthy(xae_assert_err("par-typed-forged-accessor", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (lit-n (id (vec-set (Lit 5) 1 \"evil\")))", xae_make_env()))
                                                                                                                                                                    else None
                                                                                                                                                                )
                                                                                                                                                                if al_truthy(xae_assert_err("par-typed-f64vec-field", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (make-fv (id \"hello\"))", xae_make_env()))
                                                                                                                                                                else None
                                                                                                                                                            )
                                                                                                                                                            if al_truthy(xae_assert_err("par-typed-raw-i64-big", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (make-iq (id 100000000000000000000))", xae_make_env()))
                                                                                                                                                            else None
                                                                                                                                                        )
                                                                                                                                                        if al_truthy(xae_assert_err("par-typed-struct-with", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (pt-with-x (make-pt 1 \"a\") (id \"z\"))", xae_make_env()))
                                                                                                                                                        else None
                                                                                                                                                    )
                                                                                                                                                    if al_truthy(xae_assert_err("par-typed-struct-ctor2", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (make-pt 1 (id 2))", xae_make_env()))
                                                                                                                                                    else None
                                                                                                                                                )
                                                                                                                                                if al_truthy(xae_assert_err("par-typed-struct-ctor", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (make-pt (id \"x\") \"a\")", xae_make_env()))
                                                                                                                                                else None
                                                                                                                                            )
                                                                                                                                            if al_truthy(xae_assert_err("par-typed-data-ctor-list", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (Ls (id 1))", xae_make_env()))
                                                                                                                                            else None
                                                                                                                                        )
                                                                                                                                        if al_truthy(xae_assert_err("par-typed-data-ctor-f64", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (Fl (id 5))", xae_make_env()))
                                                                                                                                        else None
                                                                                                                                    )
                                                                                                                                    if al_truthy(xae_assert_err("par-typed-data-ctor-str-field", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (Nm (id 5))", xae_make_env()))
                                                                                                                                    else None
                                                                                                                                )
                                                                                                                                if al_truthy(xae_assert_err("par-typed-data-ctor-nested", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (Add (Lit 1) (id 2))", xae_make_env()))
                                                                                                                                else None
                                                                                                                            )
                                                                                                                            if al_truthy(xae_assert_err("par-typed-data-ctor-big", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (Lit (id 1152921504606846976))", xae_make_env()))
                                                                                                                            else None
                                                                                                                        )
                                                                                                                        if al_truthy(xae_assert_err("par-typed-data-ctor-nil", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (Lit (id nil))", xae_make_env()))
                                                                                                                        else None
                                                                                                                    )
                                                                                                                    if al_truthy(xae_assert_err("par-typed-data-ctor-str", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (Lit (id \"s\"))", xae_make_env()))
                                                                                                                    else None
                                                                                                                )
                                                                                                                if al_truthy(xae_assert_run("par-typed-ok", "(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (list (lit-n (Lit 5)) (lit-n (add-l (Add (Lit 1) (Lit 2)))) (nm-s (Nm \"a\")) (fl-f (Fl (f64 2))) (ls-x (Ls nil)) (ls-x (Ls (list 1))) (pt-x (make-pt 3 \"a\")) (pt-s (pt-with-s (make-pt 3 \"a\") \"b\")) (iq-a (make-iq 1152921504606846976)) (fv-v (make-fv (f64-vec-from-list nil))) (zero-p (Zero)))", [5, 1, "a", f64("2.0"), None, [1], 3, "b", 1152921504606846976, [float(_x) for _x in None], True], xae_make_env()))
                                                                                                                else None
                                                                                                            )
                                                                                                            if al_truthy(xae_assert_run("par-i32-dot-exact", "(list (i32-vec-dot (i32-vec-from-list (list 2147483647 2147483647 2147483647)) (i32-vec-from-list (list 2147483647 2147483647 2147483647))) (i32-vec-dot (i32-vec-from-list (list -2147483648 -2147483648)) (i32-vec-from-list (list -2147483648 -2147483648))))", [13835058042397261827, 9223372036854775808], xae_make_env()))
                                                                                                            else None
                                                                                                        )
                                                                                                        if al_truthy(xae_assert_err("par-f64-vec-axpy-int", "(f64-vec-axpy 1 (f64-vec-from-list (list (f64 1))) (f64-vec-from-list (list (f64 1))))", xae_make_env()))
                                                                                                        else None
                                                                                                    )
                                                                                                    if al_truthy(xae_assert_err("par-f64-vec-scale-int", "(f64-vec-scale (f64-vec-from-list (list (f64 1))) 5)", xae_make_env()))
                                                                                                    else None
                                                                                                )
                                                                                                if al_truthy(xae_assert_err("par-bigidx-bytes-skip-ws", "(bytes-skip-ws \"hello\" 100000000000000000000)", xae_make_env()))
                                                                                                else None
                                                                                            )
                                                                                            if al_truthy(xae_assert_err("par-bigidx-bytes-find-byte", "(bytes-find-byte \"hello\" 100000000000000000000 1)", xae_make_env()))
                                                                                            else None
                                                                                        )
                                                                                        if al_truthy(xae_assert_err("par-bigidx-fx<", "(fx< 0 100000000000000000000)", xae_make_env()))
                                                                                        else None
                                                                                    )
                                                                                    if al_truthy(xae_assert_run("par-bigidx-fxshr-literal-neg-masked", "(fxshr -1024 -100000000000000000001)", -1, xae_make_env()))
                                                                                    else None
                                                                                )
                                                                                if al_truthy(xae_assert_run("par-bigidx-fxshl-literal-masked", "(fxshl 1 100000000000000000003)", 8, xae_make_env()))
                                                                                else None
                                                                            )
                                                                            if al_truthy(xae_assert_err("par-bigidx-fxshl-dynamic", "(let ((n 100000000000000000000)) (fxshl 1 n))", xae_make_env()))
                                                                            else None
                                                                        )
                                                                        if al_truthy(xae_assert_err("par-bigidx-fx+", "(fx+ 1 100000000000000000000)", xae_make_env()))
                                                                        else None
                                                                    )
                                                                    if al_truthy(xae_assert_err("par-bigidx-at", "(at (list 1) 100000000000000000000)", xae_make_env()))
                                                                    else None
                                                                )
                                                                if al_truthy(xae_assert_err("par-bigidx-elt", "(elt (list 1) 100000000000000000000)", xae_make_env()))
                                                                else None
                                                            )
                                                            if al_truthy(xae_assert_err("par-bigidx-string-find", "(string-find \"hello\" \"l\" 100000000000000000000)", xae_make_env()))
                                                            else None
                                                        )
                                                        if al_truthy(xae_assert_err("par-bigidx-substring", "(substring \"hello\" 100000000000000000000 2)", xae_make_env()))
                                                        else None
                                                    )
                                                    if al_truthy(xae_assert_err("par-bigidx-sub", "(sub \"hello\" 0 100000000000000000000)", xae_make_env()))
                                                    else None
                                                )
                                                if al_truthy(xae_assert_err("par-bigidx-nth", "(nth 100000000000000000000 (list 1 2))", xae_make_env()))
                                                else None
                                            )
                                            if al_truthy(xae_assert_err("par-df10-slice-eq-nonstring-b", "(slice-eq \"a\" 1)", xae_make_env()))
                                            else None
                                        )
                                        if al_truthy(xae_assert_err("par-df10-slice-eq-nonstring-a", "(slice-eq 1 \"a\")", xae_make_env()))
                                        else None
                                    )
                                    if al_truthy(xae_assert_err("par-df10-string-join-improper", "(string-join (cons \"a\" 5) \",\")", xae_make_env()))
                                    else None
                                )
                                if al_truthy(xae_assert_err("par-df10-string-join-nonlist", "(string-join 5 \",\")", xae_make_env()))
                                else None
                            )
                            if al_truthy(xae_assert_err("par-df10-bytes-concat-improper", "(bytes-concat (cons \"a\" 5))", xae_make_env()))
                            else None
                        )
                        if al_truthy(xae_assert_err("par-df10-bytes-concat-nonlist", "(bytes-concat 5)", xae_make_env()))
                        else None
                    )
                    if al_truthy(xae_assert_run("par-lenient-lists", "(list (f64->str 1) (f64->int 7) (f64-vec-ref (f64-vec-from-list (list 1 2 3)) -1) (mapp (map-from-pairs 5)) (eq \"ab\" \"ab\") (eq 100000000000000000000 100000000000000000000) (eq (cat \"a\" \"b\") \"ab\"))", ["1.0", 7, f64("3.0"), True, True, True, None], xae_make_env()))
                    else None
                )
                if al_truthy(xae_assert_run("par-int-lenient", "(list (int \"12\") (int \"abc\") (int \"\") (int \"12abc\") (int \" 12\") (int \"-\") (int \"1.5\") (int \"+5\") (int \"-0\") (int \"00012\") (int \"--5\") (int \"99999999999999999999999\") (int \"-123456789012345678901234567890x\") (string-to-number \"12\") (string-to-number \"abc\") (string-to-number \"-5\") (string-to-number \"+5\") (string-to-number \"1e3\") (string-to-number \"\"))", [
                    12,
                    0,
                    0,
                    12,
                    12,
                    0,
                    1,
                    5,
                    0,
                    12,
                    0,
                    99999999999999999999999,
                    -123456789012345678901234567890,
                    12,
                    0,
                    -5,
                    5,
                    1,
                    0
                ], xae_make_env()))
                else None
            )
            if al_truthy(xae_assert_run("par-seq-nonlist", "(list (at \"abc\" 0) (at \"abc\" -1) (at (list 1 2 3) -1) (at (list 1 2 3) 1) (length (cons 1 2)) (length 5) (length \"abc\") (length nil) (append 1 (list 2)) (append (cons 1 2) (list 3)) (reverse (cons 1 2)) (reverse 5) (char-code \"\") (char-code \"A\") (len (cons 1 2)))", [97, 99, None, 2, 1, 0, 3, 0, [2], [1, 3], [1], None, 0, 65, 1], xae_make_env()))
            else None
        )
        if al_truthy(xae_test_reserved_twins())
        else None
    )

# Verifies Wave 2 Haskell-style typing parity: generic fn tparams, scoped tparams, type aliases, cycles, modules, and fn types.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_parity_wave2_typing():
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
                                                                                                                                                                                                                                                                                                                                                    xae_assert_run("thread-compound-head-macro-parity", "(defmacro add10 (x) `(+ ,x 10))\n       (defmacro get-adder (k) `(lambda (x) (+ ,k x)))\n       (list\n         (->> 1 ((lambda (a b) (add10 (+ a b))) (add10 2)))\n         (->> 10 ((get-adder 5))))", [23, 15], xae_make_env())
                                                                                                                                                                                                                                                                                                                                                    if al_truthy(xae_assert_err_msg("w2-alias-exp-blowup-budget", "(type (D0 a) (pair a a))\n       (type (D1 a) (D0 (D0 a)))\n       (type (D2 a) (D1 (D1 a)))\n       (type (D3 a) (D2 (D2 a)))\n       (type (D4 a) (D3 (D3 a)))\n       (type (D5 a) (D4 (D4 a)))\n       (def f ((x (D5 i64))) x)\n       1", "Type error: type alias expansion limit exceeded", xae_make_env()))
                                                                                                                                                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                                                                                                                if al_truthy(xae_assert_err("w2-l1-ret-pred-f64-le-enforced", "(def f64<= (a b) (or (f64< a b) (f64= a b)))\n       (def f () -> (list (f64<= (f64 3) (f64 2))) '(1))\n       (f)", xae_make_env_ct()))
                                                                                                                                                                                                                                                                                                                                                else None
                                                                                                                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                                                                                                                            if al_truthy(xae_assert_run("w2-l1-ret-pred-f64-le-ge", "(def f64<= (a b) (or (f64< a b) (f64= a b)))\n       (def f64>= (a b) (or (f64> a b) (f64= a b)))\n       (def f () -> (list (f64<= (f64 1) (f64 2))) '(1))\n       (def g () -> (list (f64>= (f64 2) (f64 1))) '(2))\n       (list (car (f)) (car (g)))", [1, 2], xae_make_env_ct()))
                                                                                                                                                                                                                                                                                                                                            else None
                                                                                                                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                                                                                                                        if al_truthy(xae_assert_run("w2-m3-qq-vec-generic-tparam-ok", "(def (f a) ((x a)) `#(,(let (((y a) x)) y))) (f 7)", [7], xae_make_env()))
                                                                                                                                                                                                                                                                                                                                        else None
                                                                                                                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                                                                                                                    if al_truthy(xae_assert_err_msg("w2-m3-qq-vec-unquote-type", "`#(,(let (((y UnknownType) 1)) y))", "Type error:", xae_make_env()))
                                                                                                                                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                                                                                                if al_truthy(xae_assert_err_msg("w2-m3-cond-def-clause-type", "(let ((def t)) (cond (def (let (((y UnknownType) 1)) y))))", "Type error:", xae_make_env()))
                                                                                                                                                                                                                                                                                                                                else None
                                                                                                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                                                                                                            if al_truthy(xae_assert_run("w2-m2-progn-top-type-ok", "(progn (type Score i64) (let (((x Score) 42)) x))", 42, xae_make_env()))
                                                                                                                                                                                                                                                                                                                            else None
                                                                                                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                                                                                                        if al_truthy(xae_assert_err_msg("w2-m2-progn-struct-type-collision", "(progn (struct Foo (x i64)) (type Foo str)) 1", "Type error:", xae_make_env()))
                                                                                                                                                                                                                                                                                                                        else None
                                                                                                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                                                                                                    if al_truthy(xae_assert_run("w2-m2-mod-def-type-ok", "(module M\n         (export type call-t)\n         (def type ((x i64)) -> i64 (+ x 1))\n         (def call-t () -> i64 (type 10)))\n       (import M)\n       (+ (M/call-t) (M/type 20))", 32, xae_make_env()))
                                                                                                                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                                                                                if al_truthy(xae_assert_run("w2-m2-def-and-shadow-type-ok", "(type Score i64)\n       (def type ((x Score)) -> Score (+ x 1))\n       (def f () -> (list i64)\n         (list (type 10)\n               (->> 10 type)\n               (let ((type (lambda (a b) (+ a b)))) (type 10 20))))\n       (f)", [11, 11, 30], xae_make_env()))
                                                                                                                                                                                                                                                                                                                else None
                                                                                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                                                                                            if al_truthy(xae_assert_err_msg("w2-m2-nontop-type-in-mod-def", "(module M (export f) (def f () (type Bad i64) 1)) (import M) (M/f)", "Unbound symbol: type", xae_make_env()))
                                                                                                                                                                                                                                                                                                            else None
                                                                                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                                                                                        if al_truthy(xae_assert_err_msg("w2-m2-nontop-type-in-let", "(let ((x 1)) (type Bad i64) x)", "Unbound symbol: type", xae_make_env()))
                                                                                                                                                                                                                                                                                                        else None
                                                                                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                                                                                    if al_truthy(xae_assert_err_msg("w2-m2-nontop-type-in-def", "(def f () (type Bad i64) 1) (f)", "Unbound symbol: type", xae_make_env()))
                                                                                                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                                                                if al_truthy(xae_assert_err("w2-m1-ret-map-refinement-enforced", "(def f () -> (map (> (len result) 0)) (map)) (f)", xae_make_env_ct()))
                                                                                                                                                                                                                                                                                                else None
                                                                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                                                                            if al_truthy(xae_assert_run("w2-m1-ret-map-refinement-ok", "(def f () -> (map (> (len result) 0)) (map \"k\" 1)) (map-get (f) \"k\")", 1, xae_make_env_ct()))
                                                                                                                                                                                                                                                                                            else None
                                                                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                                                                        if al_truthy(xae_assert_err_msg("w2-m1-mod-ret-map-bogus", "(module M (export f) (def f () -> (map (Bogus)) (map))) (import M) (M/f)", "Type error:", xae_make_env()))
                                                                                                                                                                                                                                                                                        else None
                                                                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                                                                    if al_truthy(xae_assert_err_msg("w2-m1-ret-umap-bogus", "(def f () -> (!map (Bogus)) (map)) (f)", "Type error:", xae_make_env()))
                                                                                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                                                if al_truthy(xae_assert_err_msg("w2-m1-ret-pair-bogus", "(def f () -> (pair (Bogus)) (cons 1 2)) (f)", "Type error:", xae_make_env()))
                                                                                                                                                                                                                                                                                else None
                                                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                                                            if al_truthy(xae_assert_err_msg("w2-m1-ret-map-bogus", "(def f () -> (map (Bogus)) (map)) (f)", "Type error:", xae_make_env()))
                                                                                                                                                                                                                                                                            else None
                                                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                                                        if al_truthy(xae_assert_err_msg("w2-h2-mod-macro-generic-def-alias-guard", "(module M\n         (export Score helper mk-swap)\n         (type Score i64)\n         (def helper ((x i64)) -> i64 (+ x 1))\n         (defmacro mk-swap (nm)\n           `(def (,nm a b) ((p (pair a b)) (s Score)) -> (pair b Score)\n              (cons (cdr p) (helper s)))))\n       (import M :only (mk-swap))\n       (mk-swap do-swap)\n       (do-swap (cons 1 \"ok\") \"bad\")", "Type error: expected i64", xae_make_env()))
                                                                                                                                                                                                                                                                        else None
                                                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                                                    if al_truthy(xae_assert_run("w2-h2-mod-macro-generic-def-hygiene", "(module M\n         (export Score helper mk-swap)\n         (type Score i64)\n         (type a str)\n         (def helper ((x i64)) -> i64 (+ x 1))\n         (defmacro mk-swap (nm)\n           `(def (,nm a b) ((p (pair a b)) (s Score)) -> (pair b Score)\n              (let (((fst a) (car p))\n                    ((snd b) (cdr p))\n                    ((n Score) (helper s)))\n                (cons snd n)))))\n       (import M :only (mk-swap))\n       (mk-swap do-swap)\n       (do-swap (cons 99 \"ok\") 41)", cons("ok", 42), xae_make_env()))
                                                                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                                if al_truthy(xae_assert_run("w2-h1-mod-tparam-named-result", "(module M\n         (export Box make-box box-val f g)\n         (struct (Box a) (val a))\n         (def (f result) ((x (Box (vec result)))) -> (Box (vec result)) x)\n         (def (g result) ((x (list result))) -> (list result) x))\n       (import M)\n       (list (vec-ref (box-val (f (make-box #(3 4)))) 0) (cadr (g '(5 6))))", [3, 6], xae_make_env_ct()))
                                                                                                                                                                                                                                                                else None
                                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                                            if al_truthy(xae_assert_run("w2-h1-tparam-named-result", "(struct (Box a) (val a))\n       (def (f result) ((x (Box (vec result)))) -> (Box (vec result)) x)\n       (def (g result) ((x (list result))) -> (list result) x)\n       (list (vec-ref (box-val (f (make-box #(10 20)))) 1) (car (g '(7 8))))", [20, 7], xae_make_env_ct()))
                                                                                                                                                                                                                                                            else None
                                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                                        if al_truthy(xae_assert_run("w2-macro-emitted-alias", "(defmacro mk-alias (n ty) `(type ,n ,ty))\n       (mk-alias Score i64)\n       (def (id a) ((x a)) -> a x)\n       (def f ((s Score)) -> Score (+ (id s) 1))\n       (f 41)", 42, xae_make_env()))
                                                                                                                                                                                                                                                        else None
                                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                                    if al_truthy(xae_assert_err("w2-m5-ret-refinement-enforced", "(def f ((x i64)) -> (list (= x 5)) (list x)) (f 6)", xae_make_env_ct()))
                                                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                if al_truthy(xae_assert_run("w2-m5-ret-refinement-still-works", "(def f ((x i64)) -> (list (= x 5)) (list x))\n       (def g () -> (vec (> (vec-len result) 0)) #(1 2))\n       (list (f 5) (vec-len (g)))", [[5], 2], xae_make_env_ct()))
                                                                                                                                                                                                                                                else None
                                                                                                                                                                                                                                            )
                                                                                                                                                                                                                                            if al_truthy(xae_assert_err_msg("w2-m5-mod-ret-vec-bogus", "(module M (export f) (def f () -> (vec (Bogus)) #(1))) (import M) (M/f)", "Type error:", xae_make_env()))
                                                                                                                                                                                                                                            else None
                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                        if al_truthy(xae_assert_err_msg("w2-m5-ret-uvec-bogus", "(def f () -> (!vec (Bogus)) #(1)) (f)", "Type error:", xae_make_env()))
                                                                                                                                                                                                                                        else None
                                                                                                                                                                                                                                    )
                                                                                                                                                                                                                                    if al_truthy(xae_assert_err_msg("w2-m5-ret-pvec-bogus", "(def f () -> (pvec (Bogus)) (pvec-empty)) (f)", "Type error:", xae_make_env()))
                                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                if al_truthy(xae_assert_err_msg("w2-m5-ret-vec-bad-arity", "(def f () -> (vec (vec i64 str)) #(1)) (f)", "Type error:", xae_make_env()))
                                                                                                                                                                                                                                else None
                                                                                                                                                                                                                            )
                                                                                                                                                                                                                            if al_truthy(xae_assert_err_msg("w2-m5-ret-vec-bogus", "(def f () -> (vec (Bogus)) #(1)) (f)", "Type error:", xae_make_env()))
                                                                                                                                                                                                                            else None
                                                                                                                                                                                                                        )
                                                                                                                                                                                                                        if al_truthy(xae_assert_err_msg("w2-m5-container-arg-t", "(def f ((v (vec t))) v) 1", "Type error:", xae_make_env()))
                                                                                                                                                                                                                        else None
                                                                                                                                                                                                                    )
                                                                                                                                                                                                                    if al_truthy(xae_assert_err_msg("w2-m5-container-arg-nil", "(def f ((p (pair nil i64))) p) 1", "Type error:", xae_make_env()))
                                                                                                                                                                                                                    else None
                                                                                                                                                                                                                )
                                                                                                                                                                                                                if al_truthy(xae_assert_err_msg("w2-m5-container-arg-wild", "(def f ((xs (list _))) xs) 1", "Type error:", xae_make_env()))
                                                                                                                                                                                                                else None
                                                                                                                                                                                                            )
                                                                                                                                                                                                            if al_truthy(xae_assert_err_msg("w2-m5-container-arg-values", "(def f ((v (vec values))) v) 1", "Type error:", xae_make_env()))
                                                                                                                                                                                                            else None
                                                                                                                                                                                                        )
                                                                                                                                                                                                        if al_truthy(xae_assert_err_msg("w2-m5-container-arg-str", "(def f ((xs (list \"foo\"))) xs) 1", "Type error:", xae_make_env()))
                                                                                                                                                                                                        else None
                                                                                                                                                                                                    )
                                                                                                                                                                                                    if al_truthy(xae_assert_err_msg("w2-m5-container-arg-int", "(def f ((v (vec 1))) v) 1", "Type error:", xae_make_env()))
                                                                                                                                                                                                    else None
                                                                                                                                                                                                )
                                                                                                                                                                                                if al_truthy(xae_assert_err_msg("w2-m5-nested-bang-via-alias", "(type UVec (!vec i64)) (def f ((xs (list UVec))) xs) 1", "Type error:", xae_make_env()))
                                                                                                                                                                                                else None
                                                                                                                                                                                            )
                                                                                                                                                                                            if al_truthy(xae_assert_err_msg("w2-m5-nested-bang-let", "(let (((v (vec !vec)) #(1))) v)", "Type error:", xae_make_env()))
                                                                                                                                                                                            else None
                                                                                                                                                                                        )
                                                                                                                                                                                        if al_truthy(xae_assert_err_msg("w2-m5-nested-bang-vec-bare", "(def f ((v (vec !vec))) v) 1", "Type error:", xae_make_env()))
                                                                                                                                                                                        else None
                                                                                                                                                                                    )
                                                                                                                                                                                    if al_truthy(xae_assert_err_msg("w2-m5-nested-bang-vec-uvec", "(def f ((v (vec (!vec i64)))) v) 1", "Type error:", xae_make_env()))
                                                                                                                                                                                    else None
                                                                                                                                                                                )
                                                                                                                                                                                if al_truthy(xae_assert_err_msg("w2-m5-nested-bang-uvec-umap", "(def f ((v (!vec (!map str i64)))) v) 1", "Type error:", xae_make_env()))
                                                                                                                                                                                else None
                                                                                                                                                                            )
                                                                                                                                                                            if al_truthy(xae_assert_err_msg("w2-fn-type-malformed-arity", "(def f ((g (fn (i64)))) g)\n       1", "Type error:", xae_make_env()))
                                                                                                                                                                            else None
                                                                                                                                                                        )
                                                                                                                                                                        if al_truthy(xae_assert_err_msg("w2-fn-type-malformed-noparen", "(def f ((g (fn i64 i64))) g)\n       1", "Type error:", xae_make_env()))
                                                                                                                                                                        else None
                                                                                                                                                                    )
                                                                                                                                                                    if al_truthy(xae_assert_err("w2-fn-thunk-param-guard", "(def (run-thunk a) ((f (fn () a))) -> a (f))\n       (run-thunk 123)", xae_make_env()))
                                                                                                                                                                    else None
                                                                                                                                                                )
                                                                                                                                                                if al_truthy(xae_assert_err("w2-fn-type-param-guard", "(def (apply-fn a b) ((f (fn (a) b)) (x a)) -> b (f x))\n       (apply-fn 123 1)", xae_make_env()))
                                                                                                                                                                else None
                                                                                                                                                            )
                                                                                                                                                            if al_truthy(xae_assert_run("w2-fn-types-with-tparams-and-aliases", "(type Score i64)\n       (type (Mapper a b) (fn (a) b))\n       (type (Thunk a) (fn () a))\n       (def (apply-fn a b) ((f (fn (a) b)) (x a)) -> b (f x))\n       (def (apply-mapper a b) ((f (Mapper a b)) (x a)) -> b (f x))\n       (def (run-thunk a) ((f (fn () a))) -> a (f))\n       (def (run-thunk-alias a) ((f (Thunk a))) -> a (f))\n       (def (combine a b c) ((f (fn (a b) c)) (x a) (y b)) -> c (f x y))\n       (def apply-nested ((f (fn ((pair Score str)) (list Score))) (p (pair Score str))) -> (list Score)\n         (f p))\n       (list\n         (apply-fn (lambda (n) (+ n 1)) 41)\n         (apply-mapper (lambda (s) (len s)) \"hello\")\n         (run-thunk (lambda () 99))\n         (run-thunk-alias (lambda () \"ok\"))\n         (combine (lambda (x y) (cons y x)) 1 \"a\")\n         (apply-nested (lambda (p) (list (car p) (+ (car p) 1))) (cons 10 \"k\")))", [42, 5, 99, "ok", cons("a", 1), [10, 11]], xae_make_env()))
                                                                                                                                                            else None
                                                                                                                                                        )
                                                                                                                                                        if al_truthy(xae_assert_err_msg("w2-module-private-alias-blocked", "(module M\n         (export pub)\n         (type Priv i64)\n         (def pub () 1))\n       (import M :as m)\n       (def f ((x m/Priv)) x)\n       1", "Module error:", xae_make_env()))
                                                                                                                                                        else None
                                                                                                                                                    )
                                                                                                                                                    if al_truthy(xae_assert_err_msg("w2-module-alias-guard", "(module M\n         (export Score bump)\n         (type Score i64)\n         (def bump ((s Score)) -> Score (+ s 1)))\n       (import M :as m)\n       (m/bump \"bad\")", "Type error: expected i64", xae_make_env()))
                                                                                                                                                    else None
                                                                                                                                                )
                                                                                                                                                if al_truthy(xae_assert_run("w2-module-aliases-and-generic-defs", "(module M\n         (export Env Table Score swap put-tbl bump)\n         (type PrivInt i64)\n         (type Score PrivInt)\n         (type Env (map str Score))\n         (type (Table v) (map str v))\n         (def (swap a b) ((p (pair a b))) -> (pair b a)\n           (cons (cdr p) (car p)))\n         (def (put-tbl v) ((t (Table v)) (k str) (x v)) -> (Table v)\n           (map-put t k x))\n         (def bump ((s PrivInt)) -> Score (+ s 1)))\n       (import M :as m)\n       (import M :only (Env swap))\n       (def read-env ((e m/Env) (k str)) -> m/Score (map-get e k))\n       (let* (((e Env) (m/put-tbl (map) \"a\" 10))\n              (sw1 (m/swap (cons 1 \"x\")))\n              (sw2 (swap (cons \"y\" 2))))\n         (list (read-env e \"a\") (m/bump 41) sw1 sw2))", [10, 42, cons("x", 1), cons(2, "y")], xae_make_env()))
                                                                                                                                                else None
                                                                                                                                            )
                                                                                                                                            if al_truthy(xae_assert_err_msg("w2-alias-builtin-name", "(type i64 str)\n       1", "Type error:", xae_make_env()))
                                                                                                                                            else None
                                                                                                                                        )
                                                                                                                                        if al_truthy(xae_assert_err_msg("w2-alias-empty-tparams", "(type (Bad) i64)\n       1", "Type error:", xae_make_env()))
                                                                                                                                        else None
                                                                                                                                    )
                                                                                                                                    if al_truthy(xae_assert_err_msg("w2-alias-malformed-arity", "(type OnlyName)\n       1", "Type error:", xae_make_env()))
                                                                                                                                    else None
                                                                                                                                )
                                                                                                                                if al_truthy(xae_assert_err_msg("w2-alias-unbound-rhs", "(type (Bad a) (pair a b))\n       1", "Type error:", xae_make_env()))
                                                                                                                                else None
                                                                                                                            )
                                                                                                                            if al_truthy(xae_assert_err_msg("w2-alias-arity-on-zero", "(type Score i64)\n       (def f ((s (Score i64))) s)\n       1", "Type error:", xae_make_env()))
                                                                                                                            else None
                                                                                                                        )
                                                                                                                        if al_truthy(xae_assert_err_msg("w2-alias-arity-bare", "(type (Table v) (map str v))\n       (def f ((t Table)) t)\n       1", "Type error:", xae_make_env()))
                                                                                                                        else None
                                                                                                                    )
                                                                                                                    if al_truthy(xae_assert_err_msg("w2-alias-arity-too-many", "(type (Table v) (map str v))\n       (def f ((t (Table i64 str))) t)\n       1", "Type error:", xae_make_env()))
                                                                                                                    else None
                                                                                                                )
                                                                                                                if al_truthy(xae_assert_err_msg("w2-alias-cycle-param", "(type (F a) (G a))\n       (type (G b) (pair b (F b)))\n       1", "Type error: cyclic type alias", xae_make_env()))
                                                                                                                else None
                                                                                                            )
                                                                                                            if al_truthy(xae_assert_err_msg("w2-alias-cycle-mutual", "(type A (vec B))\n       (type B (map str A))\n       1", "Type error: cyclic type alias", xae_make_env()))
                                                                                                            else None
                                                                                                        )
                                                                                                        if al_truthy(xae_assert_err_msg("w2-alias-cycle-self", "(type A A)\n       1", "Type error: cyclic type alias", xae_make_env()))
                                                                                                        else None
                                                                                                    )
                                                                                                    if al_truthy(xae_assert_err_msg("w2-alias-cycle-direct", "(type Loop (list Loop))\n       1", "Type error: cyclic type alias", xae_make_env()))
                                                                                                    else None
                                                                                                )
                                                                                                if al_truthy(xae_assert_err_msg("w2-alias-data-field-guard", "(type Score i64)\n       (data D (DS (x Score)))\n       (DS \"bad\")", "Type error: expected i64", xae_make_env()))
                                                                                                else None
                                                                                            )
                                                                                            if al_truthy(xae_assert_err_msg("w2-alias-struct-field-guard", "(type Score i64)\n       (struct S (x Score))\n       (make-s \"bad\")", "Type error: expected i64", xae_make_env()))
                                                                                            else None
                                                                                        )
                                                                                        if al_truthy(xae_assert_err("w2-alias-env-param-guard", "(type Env (map str i64))\n       (def f ((e Env)) -> Env e)\n       (f '(1 2))", xae_make_env()))
                                                                                        else None
                                                                                    )
                                                                                    if al_truthy(xae_assert_err_msg("w2-alias-ret-guard", "(type Score i64)\n       (def bad-ret (x) -> Score x)\n       (bad-ret \"nope\")", "Type error: expected i64", xae_make_env()))
                                                                                    else None
                                                                                )
                                                                                if al_truthy(xae_assert_err_msg("w2-alias-param-guard", "(type Score i64)\n       (def inc-score ((s Score)) -> Score (+ s 1))\n       (inc-score \"bad\")", "Type error: expected i64", xae_make_env()))
                                                                                else None
                                                                            )
                                                                            if al_truthy(xae_assert_run("w2-type-aliases-core", "(type Score i64)\n       (type Env (map str Score))\n       (type (Table v) (map str v))\n       (type (Pair2 a) (pair a a))\n       (type Quad (Pair2 (Pair2 Score)))\n       (type (Multi a b) (values a b))\n       (struct Record (hi Score) (env Env))\n       (data Entry (EScore (s Score)) (EEmpty))\n       (def add-score ((a Score) (b Score)) -> Score (+ a b))\n       (def (tbl-get v) ((t (Table v)) (k str)) -> v (map-get t k))\n       (def (mk-pair2 a) ((x a)) -> (Pair2 a) (cons x x))\n       (def (dup2 a) ((x a)) -> (Multi a a) (values x x))\n       (let* (((e Env) (map \"x\" 10))\n              ((q Quad) (cons (cons 1 2) (cons 3 4)))\n              (r (make-record 99 e))\n              (en (EScore 7)))\n         (bind (u v) (dup2 5)\n           (list (add-score 3 4)\n                 (tbl-get e \"x\")\n                 (mk-pair2 8)\n                 (car (car q))\n                 (record-hi r)\n                 (escore-s en)\n                 (+ u v))))", [7, 10, cons(8, 8), 1, 99, 7, 10], xae_make_env()))
                                                                            else None
                                                                        )
                                                                        if al_truthy(xae_assert_run("w2-type-alias-noop", "(type Score i64)", None, xae_make_env()))
                                                                        else None
                                                                    )
                                                                    if al_truthy(xae_assert_err_msg("w2-bad-hdr-improper", "(def (f a . b) (x) x)", "Type error:", xae_make_env()))
                                                                    else None
                                                                )
                                                                if al_truthy(xae_assert_err_msg("w2-bad-hdr-nonsym", "(def (f 123) (x) x)", "Type error:", xae_make_env()))
                                                                else None
                                                            )
                                                            if al_truthy(xae_assert_err_msg("w2-bad-hdr-slash", "(def (f m/a) (x) x)", "Type error:", xae_make_env()))
                                                            else None
                                                        )
                                                        if al_truthy(xae_assert_err_msg("w2-bad-hdr-bang", "(def (f !vec) (x) x)", "Type error:", xae_make_env()))
                                                        else None
                                                    )
                                                    if al_truthy(xae_assert_err_msg("w2-bad-hdr-builtin-type", "(def (f type) ((x type)) x)", "Type error:", xae_make_env()))
                                                    else None
                                                )
                                                if al_truthy(xae_assert_err_msg("w2-bad-hdr-builtin-i64", "(def (f i64) ((x i64)) x)", "Type error:", xae_make_env()))
                                                else None
                                            )
                                            if al_truthy(xae_assert_err_msg("w2-bad-hdr-dup-case", "(def (f a A) ((x a)) x)", "Type error:", xae_make_env()))
                                            else None
                                        )
                                        if al_truthy(xae_assert_err_msg("w2-bad-hdr-dup", "(def (f a a) ((x a)) x)", "Type error:", xae_make_env()))
                                        else None
                                    )
                                    if al_truthy(xae_assert_err_msg("w2-bad-hdr-empty", "(def (f) (x) x)", "Type error:", xae_make_env()))
                                    else None
                                )
                                if al_truthy(xae_assert_err_msg("w2-tparam-no-leak-top-let", "(def (fn1 a) ((x a)) -> a x)\n       (let (((y a) 1)) y)", "Type error:", xae_make_env()))
                                else None
                            )
                            if al_truthy(xae_assert_err_msg("w2-tparam-unbound-in-own-let", "(def (fn1 a) ((x a)) -> a (let (((y b) x)) y))\n       (fn1 1)", "Type error:", xae_make_env()))
                            else None
                        )
                        if al_truthy(xae_assert_err_msg("w2-tparam-no-leak-body-let", "(def (fn1 a) ((x a)) -> a (let (((y a) x)) y))\n       (def fn2 (x) (let (((y a) x)) y))\n       (fn1 1)", "Type error:", xae_make_env()))
                        else None
                    )
                    if al_truthy(xae_assert_err_msg("w2-tparam-no-leak-ret", "(def (fn1 a) ((x a)) -> a x)\n       (def fn2 (x) -> a x)\n       (fn2 1)", "Type error:", xae_make_env()))
                    else None
                )
                if al_truthy(xae_assert_err_msg("w2-tparam-no-leak-param", "(def (fn1 a) ((x a)) -> a x)\n       (def fn2 ((x a)) -> a x)\n       (fn2 1)", "Type error:", xae_make_env()))
                else None
            )
            if al_truthy(xae_assert_err("w2-generic-swap-param-guard", "(def (swap a b) ((p (pair a b))) -> (pair b a) (cons (cdr p) (car p)))\n       (swap 42)", xae_make_env()))
            else None
        )
        if al_truthy(xae_assert_run("w2-generic-defs", "(def (swap a b) ((p (pair a b))) -> (pair b a)\n         (let (((fst a) (car p))\n               ((snd b) (cdr p)))\n           (cons snd fst)))\n       (def- (id a) ((x a)) -> a x)\n       (defun (wrap-pair a b) ((x a) (y b)) -> (pair a b) (cons x y))\n       (defun-local (second-of a b) ((p (pair a b))) -> b (cdr p))\n       (list\n         (swap (cons 1 \"hi\"))\n         (id 42)\n         (id \"ok\")\n         (wrap-pair 'k 9)\n         (second-of (cons \"a\" 7)))", [cons("hi", 1), 42, "ok", cons(sym("k"), 9), 7], xae_make_env()))
        else None
    )

# Runs the list of self-test suite names, tallying passes and failures and printing the aggregate summary.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_run_all_suites(suites: XaeStrList, passed: XaeStrList, failed: XaeStrList) -> int:
    if (suites is None):
        if (failed is None):
            print(("xa_eval_ext self-test PASS (15/15 suites: " + string_join(reverse(passed), ", ") + ")"))
            return 0
        else:
            print(("xa_eval_ext self-test FAIL (failed: " + string_join(reverse(failed), ", ") + ")"))
            return 1
    else:
        nm = head(suites)
        ok = xae_run_suite_by_name(nm)
        if al_truthy(ok):
            return xae_run_all_suites(tail(suites), cons(nm, passed), failed)
        else:
            return xae_run_all_suites(tail(suites), passed, cons(nm, failed))

# Runs all 15 built-in reference-evaluator verification suites for CLI --self-test.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_run_self_test() -> int:
    return xae_run_all_suites([
        "vec",
        "mv",
        "fx",
        "case",
        "pmap",
        "bytes",
        "str",
        "vis",
        "jit",
        "actor",
        "dist",
        "sys",
        "v2",
        "sprint234",
        "parity"
    ], None, None)

# Parse flags once so a path or argument that spells --check-contracts stays data.
def xae_cli_parse(argv: XaeStrList, mode, eval_file, call_fn, args_str, raw_flag: bool, eval_expr, dist_args, contracts: bool) -> list[Any]:
    if (argv is None):
        return [mode, eval_file, call_fn, args_str, raw_flag, eval_expr, dist_args, contracts]
    else:
        a = head(argv)
        rem = tail(argv)
        if al_equal(a, "--"):
            return [mode, eval_file, call_fn, args_str, raw_flag, eval_expr, dist_args, contracts]
        elif (al_equal(a, "--gc-size") or al_equal(a, "--gc-thresh")):
            if pairp(rem):
                return xae_cli_parse(tail(rem), mode, eval_file, call_fn, args_str, raw_flag, eval_expr, dist_args, contracts)
            else:
                return [sym("err"), ("Missing value for " + a)]
        elif (al_equal(a, "--gc-stats") or al_equal(a, "--profile")):
            return xae_cli_parse(rem, mode, eval_file, call_fn, args_str, raw_flag, eval_expr, dist_args, contracts)
        elif al_equal(a, "--check-contracts"):
            return xae_cli_parse(rem, mode, eval_file, call_fn, args_str, raw_flag, eval_expr, dist_args, True)
        elif (al_equal(a, "--help") or al_equal(a, "-h")):
            return [sym("help")]
        elif al_equal(a, "--self-test"):
            return xae_cli_parse(rem, sym("self-test"), eval_file, call_fn, args_str, raw_flag, eval_expr, dist_args, contracts)
        elif al_equal(a, "--raw"):
            return xae_cli_parse(rem, mode, eval_file, call_fn, args_str, True, eval_expr, dist_args, contracts)
        elif al_equal(a, "--eval-file"):
            if pairp(rem):
                return xae_cli_parse(tail(rem), sym("eval-file"), head(rem), call_fn, args_str, raw_flag, eval_expr, dist_args, contracts)
            else:
                return [sym("err"), "Missing path for --eval-file"]
        elif al_equal(a, "--call"):
            if pairp(rem):
                return xae_cli_parse(tail(rem), mode, eval_file, head(rem), args_str, raw_flag, eval_expr, dist_args, contracts)
            else:
                return [sym("err"), "Missing fn for --call"]
        elif al_equal(a, "--args"):
            if pairp(rem):
                return xae_cli_parse(tail(rem), mode, eval_file, call_fn, head(rem), raw_flag, eval_expr, dist_args, contracts)
            else:
                return [sym("err"), "Missing sexp for --args"]
        elif al_equal(a, "--eval"):
            if pairp(rem):
                return xae_cli_parse(tail(rem), sym("eval-expr"), eval_file, call_fn, args_str, raw_flag, head(rem), dist_args, contracts)
            else:
                return [sym("err"), "Missing expr for --eval"]
        elif al_equal(a, "--dist-node2"):
            if (pairp(rem) and pairp(tail(rem)) and pairp(tail(tail(rem)))):
                return xae_cli_parse(tail(tail(tail(rem))), sym("dist-node2"), eval_file, call_fn, args_str, raw_flag, eval_expr, [head(rem), head(tail(rem)), nth(2, rem)], contracts)
            else:
                return [sym("err"), "Missing args for --dist-node2"]
        else:
            return [sym("err"), ("Unknown CLI option: " + a)]

# Prints an evaluation result either raw (for strings under --raw) or formatted via xae-format-sexp.
# !caps: !io
def xae_print_result(val, raw_flag):
    if (al_truthy(raw_flag) and stringp(val)):
        return print(val)
    else:
        return print(xae_format_sexp(val))

# Loads and evaluates a source file from disk, optionally invoking --call with parsed --args, and returns a process exit code.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_cli_eval_file(path, call_fn, args_str, raw_flag, contracts: bool):
    if (sys_stat(path) is None):
        print("Error: file not found:", path)
        return 1
    else:
        src = read_file(path)
        env = (xae_make_env_ct() if al_truthy(contracts) else xae_make_env())
        load_ok, load_val, env1 = xae_try_run_ex(src, env)
        if (not al_truthy(load_ok)):
            print("LispError:", load_val)
            return 1
        elif (call_fn is None):
            xae_print_result(load_val, raw_flag)
            return 0
        else:
            parsed_a = (cons(True, None) if (args_str is None) else xae_try_parse_args(args_str))
            if (not al_truthy(head(parsed_a))):
                print("LispError:", tail(parsed_a))
                return 1
            else:
                call_r = xae_try_call(env1, call_fn, tail(parsed_a))
                if (not al_truthy(head(call_r))):
                    print("LispError:", tail(call_r))
                    return 1
                else:
                    xae_print_result(tail(call_r), raw_flag)
                    return 0

# Evaluates an inline --eval expression string (honoring --check-contracts and --raw) and returns a process exit code.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xae_cli_eval_expr(src, raw_flag, contracts: bool):
    env = (xae_make_env_ct() if al_truthy(contracts) else xae_make_env())
    r = xae_try_run(src, env)
    if al_truthy(head(r)):
        xae_print_result(tail(r), raw_flag)
        return 0
    else:
        print("LispError:", tail(r))
        return 1

# Returns the canonical CLI usage line for alien-eval.
def xae_usage_line() -> str:
    return "Usage: alien-eval --self-test | --eval-file <path> [--call <fn>] [--args <sexp>] [--raw] [--check-contracts] | --eval <expr> [--raw] [--check-contracts] | --help"

# Standalone CLI entry point for alien-eval dispatching self-test, file/expr evaluation, distributed test worker, and help.
# !caps: (!io !fs !net !exec !actors !jit !try)
def xa_cli_main():
    cfg = xae_cli_parse(tail(sys_argv()), None, None, None, None, None, None, None, None)
    mode = al_at(cfg, 0)
    if al_eq(mode, sym("self-test")):
        return xae_run_self_test()
    elif al_eq(mode, sym("eval-file")):
        return xae_cli_eval_file(al_at(cfg, 1), al_at(cfg, 2), al_at(cfg, 3), al_at(cfg, 4), al_at(cfg, 7))
    elif al_eq(mode, sym("eval-expr")):
        return xae_cli_eval_expr(al_at(cfg, 5), al_at(cfg, 4), al_at(cfg, 7))
    elif al_eq(mode, sym("dist-node2")):
        da = al_at(cfg, 6)
        return xae_run_dist_node2(nth(0, da), nth(1, da), nth(2, da))
    elif al_eq(mode, sym("err")):
        print("Error:", al_at(cfg, 1))
        return 1
    elif al_eq(mode, sym("help")):
        print(xae_usage_line())
        return 0
    else:
        print(xae_usage_line())
        return 1

