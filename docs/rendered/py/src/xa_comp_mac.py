# [Alien pure view (python) | 889 fns, 0 structs | 0 effectful]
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
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# List of strings used in compiler-analysis symbol and binding passes.
type XaCompAnaStrList = list[str]

# Pair of strings used in compiler-analysis rename and alias maps.
type XaCompAnaStrPair = tuple[str, str]

# Generic list of `(a . b)` pairs for compiler-analysis association tables.
type XaCompAnaPairList[A, B] = list[tuple[A, B]]

# Constructs the 26-field compiler module state (hot/cold code streams, label counter, and 23-slot metadata vector).
def make_xa_cmod(xcmcode, xcmcold, xcmid, xcmfuns, xcmfunord, xcmglobs, xcmglobord, xcmtops, xcmlams, xcmsyms, xcmsymord, xcmstrs, xcmstrord, xcmbigs, xcmbigord, xcmquos, xcmdata, xcminline, xcmlocals, xcmexports, xcmfixparams, xcmprof, xcmobjpfx, xcmpure, xcmo2, xcmqlbls):
    return cons(
        xcmcode,
        cons(
            xcmcold,
            cons(
                xcmid,
                [
                    xcmfuns,
                    xcmfunord,
                    xcmglobs,
                    xcmglobord,
                    xcmtops,
                    xcmlams,
                    xcmsyms,
                    xcmsymord,
                    xcmstrs,
                    xcmstrord,
                    xcmbigs,
                    xcmbigord,
                    xcmquos,
                    xcmdata,
                    xcminline,
                    xcmlocals,
                    xcmexports,
                    xcmfixparams,
                    xcmprof,
                    xcmobjpfx,
                    xcmpure,
                    xcmo2,
                    xcmqlbls
                ]
            )
        )
    )

# Functionally replaces the 23-slot metadata vector of an xa-cmod while keeping its hot/cold code lists and id counter.
def xa_cmod_with_v(mod, nv):
    r1 = tail(mod)
    r2 = tail(r1)
    return cons(head(mod), cons(head(r1), cons(head(r2), nv)))

# Returns the module's hot IR instruction stream (stored in reverse emission order).
def xa_cmod_xcmcode(item):
    return head(item)

# Returns the module's cold IR instruction stream for slow paths and runtime error traps.
def xa_cmod_xcmcold(item):
    return head(tail(item))

# Returns the module's next monotonic numeric id for labels, symbols, strings, and quoted data.
def xa_cmod_xcmid(item):
    return head(tail(tail(item)))

# Returns the module's compiled function table mapping function names to metadata.
def xa_cmod_xcmfuns(item):
    return al_at(tail(tail(tail(item))), 0)

# Returns the deterministic emission order list of compiled functions in the module.
def xa_cmod_xcmfunord(item):
    return al_at(tail(tail(tail(item))), 1)

# Returns the module's global variable table.
def xa_cmod_xcmglobs(item):
    return al_at(tail(tail(tail(item))), 2)

# Returns the deterministic declaration order list of module globals.
def xa_cmod_xcmglobord(item):
    return al_at(tail(tail(tail(item))), 3)

# Returns the list of top-level initialization expressions to emit into the module entry point.
def xa_cmod_xcmtops(item):
    return al_at(tail(tail(tail(item))), 4)

# Returns the table of closure-lifted anonymous lambda definitions in the module.
def xa_cmod_xcmlams(item):
    return al_at(tail(tail(tail(item))), 5)

# Returns the interned symbol lookup map (lowercased name -> numeric symbol id).
def xa_cmod_xcmsyms(item):
    return al_at(tail(tail(tail(item))), 6)

# Returns the deterministic registration order of interned symbols for static data emission.
def xa_cmod_xcmsymord(item):
    return al_at(tail(tail(tail(item))), 7)

# Returns the interned string literal map (string -> numeric string id).
def xa_cmod_xcmstrs(item):
    return al_at(tail(tail(tail(item))), 8)

# Returns the deterministic registration order of interned string literals.
def xa_cmod_xcmstrord(item):
    return al_at(tail(tail(tail(item))), 9)

# Returns the interned bigint literal map (decimal string -> numeric bigint id).
def xa_cmod_xcmbigs(item):
    return al_at(tail(tail(tail(item))), 10)

# Returns the deterministic registration order of interned bigint literals.
def xa_cmod_xcmbigord(item):
    return al_at(tail(tail(tail(item))), 11)

# Returns the list of registered quoted-datum constants awaiting static/init construction.
def xa_cmod_xcmquos(item):
    return al_at(tail(tail(tail(item))), 12)

# Returns the module's static data segment entries.
def xa_cmod_xcmdata(item):
    return al_at(tail(tail(tail(item))), 13)

# Returns the inline-candidate table populated for direct function inlining.
def xa_cmod_xcminline(item):
    return al_at(tail(tail(tail(item))), 14)

# Returns the set of module-local (`defun-local`/`def-`) function names.
def xa_cmod_xcmlocals(item):
    return al_at(tail(tail(tail(item))), 15)

# Returns the module's explicit export list for cross-module visibility and tree shaking.
def xa_cmod_xcmexports(item):
    return al_at(tail(tail(tail(item))), 16)

# Returns the fixnum-parameter analysis table recording parameters proven to hold tagged fixnums.
def xa_cmod_xcmfixparams(item):
    return al_at(tail(tail(tail(item))), 17)

# Returns whether compiler profiling instrumentation is enabled for the module.
def xa_cmod_xcmprof(item):
    return al_at(tail(tail(tail(item))), 18)

# Returns the symbol/label prefix used when compiling separate `.xao` object files.
def xa_cmod_xcmobjpfx(item):
    return al_at(tail(tail(tail(item))), 19)

# Returns whether `--pure` immutability semantics are enforced on the module.
def xa_cmod_xcmpure(item):
    return al_at(tail(tail(tail(item))), 20)

# Returns the `-O2` flag or extended analysis tuple `(o2-p lintbl typtbl cflags retguard extra)`.
def xa_cmod_xcmo2(item):
    return al_at(tail(tail(tail(item))), 21)

# Reports whether `-O2` optimization mode is enabled, handling both bare boolean and tuple `xcmo2` forms.
def xa_cmod_o2_p(mod):
    o2 = xa_cmod_xcmo2(mod)
    if pairp(o2):
        return head(o2)
    else:
        return al_bool((not (o2 is None)))

# Extracts the FBIP linear-ownership table from slot 1 of the module's `xcmo2` tuple.
def xa_cmod_lintbl(mod):
    o2 = xa_cmod_xcmo2(mod)
    if pairp(o2):
        r1 = tail(o2)
        if pairp(r1):
            return head(r1)
        else:
            return r1
    else:
        return None

# Extracts the gradual type-checker table `(fntypes . stypes)` from slot 2 of `xcmo2`.
def xa_cmod_typtbl(mod):
    o2 = xa_cmod_xcmo2(mod)
    if (pairp(o2) and pairp(tail(o2)) and pairp(tail(tail(o2)))):
        return nth(2, o2)
    else:
        return None

# Extracts the compiler-flags tuple `(contracts caps sandbox trace-fn)` from slot 3 of `xcmo2`.
def xa_cmod_cflags(mod):
    o2 = xa_cmod_xcmo2(mod)
    if (pairp(o2) and pairp(tail(o2)) and pairp(tail(tail(o2))) and pairp(tail(tail(tail(o2))))):
        return nth(3, o2)
    else:
        return None

# Reports whether runtime `requires`/`ensures`/`decreases` contract checking is active.
def xa_cmod_contracts_p(mod):
    cf = xa_cmod_cflags(mod)
    if pairp(cf):
        return al_bool((not (head(cf) is None)))
    else:
        return None

# Extracts the static `--caps` capability allowlist from the module's compiler flags.
def xa_cmod_caps(mod):
    cf = xa_cmod_cflags(mod)
    if (pairp(cf) and pairp(tail(cf))):
        return nth(1, cf)
    else:
        return None

# Reports whether sandbox compilation mode is enabled (disallowing JIT and capability escapes).
def xa_cmod_sandbox_p(mod):
    cf = xa_cmod_cflags(mod)
    if (pairp(cf) and pairp(tail(cf)) and pairp(tail(tail(cf)))):
        return al_bool((not (nth(2, cf) is None)))
    else:
        return None

# Extracts the optional `--trace` target function pattern from the module's compiler flags.
def xa_cmod_trace_fn(mod):
    cf = xa_cmod_cflags(mod)
    if (pairp(cf) and pairp(tail(cf)) and pairp(tail(tail(cf))) and pairp(tail(tail(tail(cf))))):
        return nth(3, cf)
    else:
        return None

# Returns t when `fname` is an internal embedded stdlib helper excluded from `--trace "*"` (preventing recursive
# tracing when the tracer calls `xa-std-json-str` -> `xa-json-*` escapers, or traced key sorts reach `xa-u32-cmp`).
def xa_trace_std_helper_p(fname: str) -> bool:
    n = al_len(fname)
    return (
        (al_bool((n >= 7)) and al_equal(al_sub(fname, 0, 7), "xa-std-")) or
        (
            (al_bool((n >= 8)) and al_equal(al_sub(fname, 0, 8), "xa-json-")) or
            (
                (al_bool((n >= 7)) and al_equal(al_sub(fname, 0, 7), "xa-u32-")) or
                (
                    (al_bool((n >= 8)) and al_equal(al_sub(fname, 0, 8), "xa-kcmp-")) or
                    (al_bool((n >= 8)) and al_equal(al_sub(fname, 0, 8), "xa-pvec-"))
                )
            )
        )
    )

# Tests whether a function name matches the `--trace` filter; wildcard `*` excludes internal stdlib helpers.
def xa_trace_matches_p(tfn, fname: str) -> bool:
    if ((tfn is None) or al_equal(al_len(tfn), 0) or al_equal(al_len(fname), 0)):
        return None
    elif al_equal(tfn, "*"):
        return al_bool((not al_truthy(xa_trace_std_helper_p(fname))))
    else:
        return al_equal(tfn, fname)

# Bounds-safe list indexing helper for reading optional trailing slots of versioned metadata tuples.
def xa_nth_safe(n, xs):
    if (pairp(xs) is None):
        return None
    elif al_equal(n, 0):
        return head(xs)
    else:
        return xa_nth_safe((n - 1), tail(xs))

# Rejects incompatible `--strict-types` and `--no-typecheck` flags when both `cflags` slots 6 and 8 are set.
def xa_check_strict_notc_conflict(mod):
    cf = xa_cmod_cflags(mod)
    if ((not (xa_nth_safe(6, cf) is None)) and (not (xa_nth_safe(8, cf) is None))):
        raise RuntimeError("CLI error: --strict-types cannot be combined with --no-typecheck")
    else:
        return True

# Extracts the return-guard analysis table from slot 4 of the module's `xcmo2` tuple.
def xa_cmod_retguard(mod):
    o2 = xa_cmod_xcmo2(mod)
    if pairp(o2):
        return xa_nth_safe(4, o2)
    else:
        return None

# Extracts the extended analysis pair `(utbl fncaps)` from slot 5 of `xcmo2`.
def xa_cmod_extra(mod):
    o2 = xa_cmod_xcmo2(mod)
    if pairp(o2):
        return xa_nth_safe(5, o2)
    else:
        return None

# Functionally replaces slot 21 (`xcmo2`) inside the module's metadata vector.
def xa_cmod_set_o2(mod, o2val):
    return xa_cmod_with_v(mod, map_put(tail(tail(tail(mod))), 21, o2val))

# Updates the FBIP linear-ownership table inside `xcmo2` while preserving all sibling slots.
def xa_cmod_set_lintbl(mod, lintbl):
    return xa_cmod_set_o2(mod, [
        xa_cmod_o2_p(mod),
        lintbl,
        xa_cmod_typtbl(mod),
        xa_cmod_cflags(mod),
        xa_cmod_retguard(mod),
        xa_cmod_extra(mod)
    ])

# Updates the gradual type table inside `xcmo2` while preserving all sibling slots.
def xa_cmod_set_typtbl(mod, typtbl):
    return xa_cmod_set_o2(mod, [
        xa_cmod_o2_p(mod),
        xa_cmod_lintbl(mod),
        typtbl,
        xa_cmod_cflags(mod),
        xa_cmod_retguard(mod),
        xa_cmod_extra(mod)
    ])

# Updates the compiler-flags tuple inside `xcmo2` while preserving all sibling slots.
def xa_cmod_set_cflags(mod, cflags):
    return xa_cmod_set_o2(mod, [
        xa_cmod_o2_p(mod),
        xa_cmod_lintbl(mod),
        xa_cmod_typtbl(mod),
        cflags,
        xa_cmod_retguard(mod),
        xa_cmod_extra(mod)
    ])

# Updates the extended analysis tuple `(utbl fncaps)` in slot 5 of `xcmo2`.
def xa_cmod_set_extra(mod, extra):
    return xa_cmod_set_o2(mod, [
        xa_cmod_o2_p(mod),
        xa_cmod_lintbl(mod),
        xa_cmod_typtbl(mod),
        xa_cmod_cflags(mod),
        xa_cmod_retguard(mod),
        extra
    ])

# Extracts the affine/linear uniqueness (`!T`) ownership table from the module's extra payload.
def xa_cmod_utbl(mod):
    ex = xa_cmod_extra(mod)
    if pairp(ex):
        return head(ex)
    else:
        return None

# Updates the uniqueness-ownership table in the module's extra payload while keeping `fncaps` and `ffi`.
def xa_cmod_set_utbl(mod, utbl):
    return xa_cmod_set_extra(mod, [utbl, xa_cmod_fncaps(mod), xa_cmod_ffi(mod)])

# Extracts the per-function capability table from slot 1 of the module's extra payload.
def xa_cmod_fncaps(mod):
    ex = xa_cmod_extra(mod)
    if (pairp(ex) and pairp(tail(ex))):
        return head(tail(ex))
    else:
        return None

# Updates the per-function capability table in the module's extra payload while keeping `utbl` and `ffi`.
def xa_cmod_set_fncaps(mod, fncaps):
    return xa_cmod_set_extra(mod, [xa_cmod_utbl(mod), fncaps, xa_cmod_ffi(mod)])

# Extracts the FFI declarations pair `(externs . exports)` from slot 2 of the module's extra payload.
def xa_cmod_ffi(mod):
    ex = xa_cmod_extra(mod)
    if (pairp(ex) and pairp(tail(ex)) and pairp(tail(tail(ex)))):
        return head(tail(tail(ex)))
    else:
        return None

# Updates the FFI declarations pair `(externs . exports)` in the module's extra payload while keeping `utbl` and `fncaps`.
def xa_cmod_set_ffi(mod, ffi):
    return xa_cmod_set_extra(mod, [xa_cmod_utbl(mod), xa_cmod_fncaps(mod), ffi])

# Constructs the 14-slot per-function codegen context tracking stack layout, lexical env, TCO/leaf state, and regs.
def make_xa_fnctx(xfcfn, xfcbodylbl, xfcenv, xfcparlocs, xfcslot, xfcmaxslot, xfcboxed, xfccapt, xfcparams, xfcmut, xfcleaf, xfcfreeregs, xfcinlinedepth, xfcfix):
    return [
        xfcfn,
        xfcbodylbl,
        xfcenv,
        xfcparlocs,
        xfcslot,
        xfcmaxslot,
        xfcboxed,
        xfccapt,
        xfcparams,
        xfcmut,
        xfcleaf,
        xfcfreeregs,
        xfcinlinedepth,
        xfcfix
    ]

# Returns the name of the function currently being compiled.
def xa_fnctx_xfcfn(item):
    return al_at(item, 0)

# Returns the loop-entry label used by self-tail-call optimization (self-TCO).
def xa_fnctx_xfcbodylbl(item):
    return al_at(item, 1)

# Returns the lexical variable-to-location environment for the current function.
def xa_fnctx_xfcenv(item):
    return al_at(item, 2)

# Returns the ordered parameter storage locations used to reload arguments on self-TCO jumps.
def xa_fnctx_xfcparlocs(item):
    return al_at(item, 3)

# Returns the next available stack-frame spill slot index.
def xa_fnctx_xfcslot(item):
    return al_at(item, 4)

# Returns the high-water mark of stack slots allocated in the current function frame.
def xa_fnctx_xfcmaxslot(item):
    return al_at(item, 5)

# Returns the set of mutable captured variables allocated in heap boxes.
def xa_fnctx_xfcboxed(item):
    return al_at(item, 6)

# Returns the closure capture list for the current lambda or function.
def xa_fnctx_xfccapt(item):
    return al_at(item, 7)

# Returns the current function's formal parameter list.
def xa_fnctx_xfcparams(item):
    return al_at(item, 8)

# Returns the set of variables mutated via assignment inside the current function.
def xa_fnctx_xfcmut(item):
    return al_at(item, 9)

# Returns whether the current function is a zero-call leaf eligible for frameless/fast codegen.
def xa_fnctx_xfcleaf(item):
    return al_at(item, 10)

# Returns the list of currently unallocated callee-saved registers available for local bindings.
def xa_fnctx_xfcfreeregs(item):
    return al_at(item, 11)

# Returns the current direct-inlining recursion depth to bound code growth.
def xa_fnctx_xfcinlinedepth(item):
    return al_at(item, 12)

# Returns the set of variables statically known to hold tagged fixnums in the current function.
def xa_fnctx_xfcfix(item):
    return al_at(item, 13)

# Linear string-key alist lookup used by the `xa-cmod-upd` and `xa-fnctx-upd` record-update macros.
def xa_upd_assoc_get(k, al):
    if (al is None):
        return None
    elif al_equal(k, head(head(al))):
        return head(al)
    else:
        return xa_upd_assoc_get(k, tail(al))

# Validates keyword/value pairs for record-update macros, rejecting odd counts, unknown fields, and duplicates.
def xa_upd_parse_kvs(kvs, fields, seen):
    if (kvs is None):
        return seen
    elif (pairp(tail(kvs)) is None):
        raise RuntimeError("xa-upd: odd number of keyword/value arguments")
    elif (symbolp(head(kvs)) is None):
        raise RuntimeError("xa-upd: expected keyword symbol")
    else:
        kn = string_downcase(str(head(kvs)))
        if (xa_upd_assoc_get(kn, fields) is None):
            raise RuntimeError(("xa-upd: unknown field " + kn))
        elif (not (xa_upd_assoc_get(kn, seen) is None)):
            raise RuntimeError(("xa-upd: duplicate field " + kn))
        else:
            return xa_upd_parse_kvs(tail(tail(kvs)), fields, cons(cons(kn, head(tail(kvs))), seen))

# Builds the positional constructor argument list for a record-update macro, keeping unchanged fields via getters.
def xa_upd_build_args(fields, mvar, kvmap, acc):
    if (fields is None):
        return reverse(acc)
    else:
        f = head(fields)
        hit = xa_upd_assoc_get(head(f), kvmap)
        expr = ([tail(f), mvar] if (hit is None) else tail(hit))
        return xa_upd_build_args(tail(fields), mvar, kvmap, cons(expr, acc))

# Canonical ordered keyword-to-accessor table for all 26 `xa-cmod` fields, driving `xa-cmod-upd`.
def xa_cmod_fields_alist():
    return [
        cons(":code", sym("xa-cmod-xcmcode")),
        cons(":cold", sym("xa-cmod-xcmcold")),
        cons(":id", sym("xa-cmod-xcmid")),
        cons(":funs", sym("xa-cmod-xcmfuns")),
        cons(":funord", sym("xa-cmod-xcmfunord")),
        cons(":globs", sym("xa-cmod-xcmglobs")),
        cons(":globord", sym("xa-cmod-xcmglobord")),
        cons(":tops", sym("xa-cmod-xcmtops")),
        cons(":lams", sym("xa-cmod-xcmlams")),
        cons(":syms", sym("xa-cmod-xcmsyms")),
        cons(":symord", sym("xa-cmod-xcmsymord")),
        cons(":strs", sym("xa-cmod-xcmstrs")),
        cons(":strord", sym("xa-cmod-xcmstrord")),
        cons(":bigs", sym("xa-cmod-xcmbigs")),
        cons(":bigord", sym("xa-cmod-xcmbigord")),
        cons(":quos", sym("xa-cmod-xcmquos")),
        cons(":data", sym("xa-cmod-xcmdata")),
        cons(":inline", sym("xa-cmod-xcminline")),
        cons(":locals", sym("xa-cmod-xcmlocals")),
        cons(":exports", sym("xa-cmod-xcmexports")),
        cons(":fixparams", sym("xa-cmod-xcmfixparams")),
        cons(":prof", sym("xa-cmod-xcmprof")),
        cons(":objpfx", sym("xa-cmod-xcmobjpfx")),
        cons(":pure", sym("xa-cmod-xcmpure")),
        cons(":o2", sym("xa-cmod-xcmo2")),
        cons(":qlbls", sym("xa-cmod-xcmqlbls"))
    ]

# Canonical ordered keyword-to-accessor table for all 14 `xa-fnctx` fields, driving `xa-fnctx-upd`.
def xa_fnctx_fields_alist():
    return [
        cons(":fn", sym("xa-fnctx-xfcfn")),
        cons(":bodylbl", sym("xa-fnctx-xfcbodylbl")),
        cons(":env", sym("xa-fnctx-xfcenv")),
        cons(":parlocs", sym("xa-fnctx-xfcparlocs")),
        cons(":slot", sym("xa-fnctx-xfcslot")),
        cons(":maxslot", sym("xa-fnctx-xfcmaxslot")),
        cons(":boxed", sym("xa-fnctx-xfcboxed")),
        cons(":capt", sym("xa-fnctx-xfccapt")),
        cons(":params", sym("xa-fnctx-xfcparams")),
        cons(":mut", sym("xa-fnctx-xfcmut")),
        cons(":leaf", sym("xa-fnctx-xfcleaf")),
        cons(":freeregs", sym("xa-fnctx-xfcfreeregs")),
        cons(":inlinedepth", sym("xa-fnctx-xfcinlinedepth")),
        cons(":fix", sym("xa-fnctx-xfcfix"))
    ]

# Functional record-update macro for `xa-cmod`; binds non-symbol targets once to avoid duplicate evaluation.
# macro
def xa_cmod_upd(mod, *kvs):
    fields = xa_cmod_fields_alist()
    kvmap = xa_upd_parse_kvs(kvs, fields, None)
    if symbolp(mod):
        return cons(sym("make-xa-cmod"), xa_upd_build_args(fields, mod, kvmap, None))
    else:
        mv = sym("m#")
        return [sym("let"), [[mv, mod]], cons(sym("make-xa-cmod"), xa_upd_build_args(fields, mv, kvmap, None))]

# Functional record-update macro for `xa-fnctx`; binds non-symbol targets once to avoid duplicate evaluation.
# macro
def xa_fnctx_upd(ctx, *kvs):
    fields = xa_fnctx_fields_alist()
    kvmap = xa_upd_parse_kvs(kvs, fields, None)
    if symbolp(ctx):
        return cons(sym("make-xa-fnctx"), xa_upd_build_args(fields, ctx, kvmap, None))
    else:
        cv = sym("c#")
        return [sym("let"), [[cv, ctx]], cons(sym("make-xa-fnctx"), xa_upd_build_args(fields, cv, kvmap, None))]

# Expands a list of string keys into `(equal v ...)` test forms for `xa-str-in` and `xa-str-case`.
# local
def xa_str_eq_list(v, ks, acc):
    if (ks is None):
        return reverse(acc)
    elif (pairp(ks) and stringp(head(ks))):
        return xa_str_eq_list(v, tail(ks), cons([sym("equal"), v, head(ks)], acc))
    else:
        raise RuntimeError("xa-str-case: invalid key pattern")

# Lowers `xa-str-case` branches into `cond` clauses, validating string/list keys and requiring `else`/`t` last.
# local
def xa_str_case_clauses(v, cls, acc):
    if (cls is None):
        return reverse(acc)
    else:
        cl = head(cls)
        if ((pairp(cl) is None) or (tail(cl) is None)):
            raise RuntimeError("xa-str-case: malformed clause")
        else:
            pat = head(cl)
            body = tail(cl)
            if (symbolp(pat) and (al_eq(pat, True) or al_equal(string_downcase(str(pat)), "else"))):
                if (not (tail(cls) is None)):
                    raise RuntimeError("xa-str-case: else/t clause must be last")
                else:
                    return xa_str_case_clauses(v, tail(cls), cons(cons(True, body), acc))
            elif stringp(pat):
                return xa_str_case_clauses(v, tail(cls), cons(cons([sym("equal"), v, pat], body), acc))
            elif (pairp(pat) and (tail(pat) is None) and stringp(head(pat))):
                return xa_str_case_clauses(v, tail(cls), cons(cons([sym("equal"), v, head(pat)], body), acc))
            elif pairp(pat):
                return xa_str_case_clauses(v, tail(cls), cons(cons(cons(sym("or"), xa_str_eq_list(v, pat, None)), body), acc))
            else:
                raise RuntimeError("xa-str-case: invalid key pattern")

# Stage-0 string membership macro expanding to `equal` tests while evaluating non-atomic scrutinees once.
# macro
def xa_str_in(v, *ks):
    if (ks is None):
        if (symbolp(v) or stringp(v) or numberp(v)):
            return None
        else:
            return [sym("progn"), v, None]
    elif (tail(ks) is None):
        return [sym("equal"), v, head(ks)]
    elif (symbolp(v) and (not (v is None)) and (not al_eq(v, True))):
        return cons(sym("or"), xa_str_eq_list(v, ks, None))
    else:
        sv = sym("v#")
        return [sym("let"), [[sv, v]], cons(sym("or"), xa_str_eq_list(sv, ks, None))]

# Stage-0 string dispatch macro expanding to `cond` over `equal` tests with single scrutinee evaluation.
# macro
def xa_str_case(v, *clauses):
    if (clauses is None):
        if (symbolp(v) or stringp(v) or numberp(v)):
            return None
        else:
            return [sym("progn"), v, None]
    elif (symbolp(v) and (not (v is None)) and (not al_eq(v, True))):
        return cons(sym("cond"), xa_str_case_clauses(v, clauses, None))
    else:
        sv = sym("v#")
        return [sym("let"), [[sv, v]], cons(sym("cond"), xa_str_case_clauses(sv, clauses, None))]

# Initializes a fresh empty `xa-cmod` with label counter 1, `--pure` enabled by default, and empty tables.
def xa_cmod_new():
    return make_xa_cmod(None, None, 1, None, None, None, None, None, None, None, None, None, None, None, None, None, None, None, None, None, None, None, "", True, None, None)

# Allocates the next monotonic integer id from `xa-cmod` in O(1) without copying the 23-slot metadata vector.
def xa_cmod_next_id(mod):
    r1 = tail(mod)
    r2 = tail(r1)
    nid = head(r2)
    __th_1 = cons(al_wrap((nid + 1)), tail(r2))
    __th_2 = cons(head(r1), __th_1)
    __th_3 = cons(head(mod), __th_2)
    return cons(nid, __th_3)

# Allocates a fresh numeric code label id on the module.
def xa_cmod_label(pfx, mod):
    return xa_cmod_next_id(mod)

# Prepends one IR instruction to the module's hot code stream in O(1).
def xa_cmod_emit(ins, mod):
    return cons(cons(ins, head(mod)), tail(mod))

# Prepends one static data item to the module's data segment (metadata slot 13).
def xa_cmod_emit_data(ins, mod):
    v = tail(tail(tail(mod)))
    return xa_cmod_with_v(mod, map_put(v, 13, cons(ins, al_at(v, 13))))

# Case-insensitively interns a symbol in the module table, assigning a deterministic id and recording emission order.
def xa_cmod_intern_sym(sname, mod):
    low = string_downcase(sname)
    hit = xa_sb_get_val(low, xa_cmod_xcmsyms(mod))
    if (not (hit is None)):
        return cons(hit, mod)
    else:
        pair = xa_cmod_next_id(mod)
        sid = head(pair)
        mod2 = tail(pair)
        v = tail(tail(tail(mod2)))
        ntbl = xa_sb_put(low, sid, al_at(v, 6))
        __th_1 = cons(cons(sid, low), al_at(v, 7))
        __th_2 = map_put(map_put(v, 6, ntbl), 7, __th_1)
        __th_3 = xa_cmod_with_v(mod2, __th_2)
        return cons(sid, __th_3)

# Interns a string literal in the module pool, deduplicating static data while preserving emission order.
def xa_cmod_intern_str(sval, mod):
    hit = xa_sb_get_val(sval, xa_cmod_xcmstrs(mod))
    if (not (hit is None)):
        return cons(hit, mod)
    else:
        pair = xa_cmod_next_id(mod)
        sid = head(pair)
        mod2 = tail(pair)
        v = tail(tail(tail(mod2)))
        ntbl = xa_sb_put(sval, sid, al_at(v, 8))
        __th_1 = cons(cons(sid, sval), al_at(v, 9))
        __th_2 = map_put(map_put(v, 8, ntbl), 9, __th_1)
        __th_3 = xa_cmod_with_v(mod2, __th_2)
        return cons(sid, __th_3)

# Interns a decimal bigint literal string in the module pool for static initialization.
def xa_cmod_intern_big(decstr, mod):
    hit = xa_sb_get_val(decstr, xa_cmod_xcmbigs(mod))
    if (not (hit is None)):
        return cons(hit, mod)
    else:
        pair = xa_cmod_next_id(mod)
        bid = head(pair)
        mod2 = tail(pair)
        v = tail(tail(tail(mod2)))
        ntbl = xa_sb_put(decstr, bid, al_at(v, 10))
        __th_1 = cons(cons(bid, decstr), al_at(v, 11))
        __th_2 = map_put(map_put(v, 10, ntbl), 11, __th_1)
        __th_3 = xa_cmod_with_v(mod2, __th_2)
        return cons(bid, __th_3)

# Registers a quoted datum in the module's quote table under a fresh id.
def xa_cmod_add_quote(qval, mod):
    pair = xa_cmod_next_id(mod)
    qid = head(pair)
    mod2 = tail(pair)
    v = tail(tail(tail(mod2)))
    nq = cons(cons(qid, qval), al_at(v, 12))
    return cons(qid, xa_cmod_with_v(mod2, map_put(v, 12, nq)))

# Checks whether a non-f64 integer fits in Alien's 61-bit signed tagged fixnum range `[-2^60, 2^60 - 1]`.
def xa_fixnum_fits(n):
    return (
        al_bool((not f64p(n))) and
        (al_bool((n >= -1152921504606846976)) and al_bool((n <= 1152921504606846975)))
    )

# Builtin table partition (`a*`): maps name to `(arity direct-rt-label closure-rt-label)`.
def xa_builtin_info_a(name):
    if al_equal(name, "at"):
        return [2, "rt_b_at", "rt_clo_at"]
    elif al_equal(name, "append"):
        return [-1, "rt_b_append", "rt_clo_append"]
    elif al_equal(name, "append-file"):
        return [2, "rt_b_append_file", "rt_clo_append_file"]
    elif al_equal(name, "assoc"):
        return [2, "rt_b_assoc", "rt_clo_assoc"]
    elif al_equal(name, "apply"):
        return [-1, "rt_b_apply", "rt_clo_apply"]
    else:
        return None

# Builtin table partition (`b*`): byte/bytes primitives mapped to `(arity direct-rt-label closure-rt-label)`.
def xa_builtin_info_b(name):
    if al_equal(name, "byte"):
        return [2, "rt_b_char_code_at", "rt_clo_char_code_at"]
    elif al_equal(name, "bytes-byte"):
        return [1, "rt_b_bytes_byte", "rt_clo_bytes_byte"]
    elif al_equal(name, "bytes-u32"):
        return [1, "rt_b_bytes_u32", "rt_clo_bytes_u32"]
    elif al_equal(name, "bytes-u64"):
        return [1, "rt_b_bytes_u64", "rt_clo_bytes_u64"]
    elif al_equal(name, "bytes-concat"):
        return [1, "rt_b_bytes_concat", "rt_clo_bytes_concat"]
    elif al_equal(name, "bytes-patch-u32"):
        return [3, "rt_b_bytes_patch_u32", "rt_clo_bytes_patch_u32"]
    elif al_equal(name, "bytes-write-file"):
        return [3, "rt_b_bytes_write_file", "rt_clo_bytes_write_file"]
    elif al_equal(name, "bytes-u32-at"):
        return [2, "rt_b_bytes_u32_at", "rt_clo_bytes_u32_at"]
    elif al_equal(name, "bytes-u64-at"):
        return [2, "rt_b_bytes_u64_at", "rt_clo_bytes_u64_at"]
    elif al_equal(name, "bytes-skip-ws"):
        return [2, "rt_b_bytes_skip_ws", "rt_clo_bytes_skip_ws"]
    elif al_equal(name, "bytes-scan-atom"):
        return [2, "rt_b_bytes_scan_atom", "rt_clo_bytes_scan_atom"]
    elif al_equal(name, "bytes-find-byte"):
        return [3, "rt_b_bytes_find_byte", "rt_clo_bytes_find_byte"]
    elif al_equal(name, "bytes-find-non-ascii"):
        return [2, "rt_b_bytes_find_non_ascii", "rt_clo_bytes_find_non_ascii"]
    elif al_equal(name, "bytes-find-byte-in"):
        return [4, "rt_b_bytes_find_byte_in", "rt_clo_bytes_find_byte_in"]
    elif al_equal(name, "bytes-find-json-special"):
        return [3, "rt_b_bytes_find_json_special", "rt_clo_bytes_find_json_special"]
    elif al_equal(name, "bytes-skip-json-ws"):
        return [3, "rt_b_bytes_skip_json_ws", "rt_clo_bytes_skip_json_ws"]
    elif al_equal(name, "bytes-span-eq"):
        return [3, "rt_b_string_eq_at", "rt_clo_string_eq_at"]
    elif al_equal(name, "bytes-i64-at"):
        return [2, "rt_b_bytes_i64_at", "rt_clo_bytes_i64_at"]
    else:
        return None

# Builtin table partition (`c*`): cons/list/char/cli primitives mapped to `(arity direct-rt-label closure-rt-label)`.
def xa_builtin_info_c(name):
    if al_equal(name, "cat"):
        return [-1, "rt_b_string_append", "rt_clo_string_append"]
    elif al_equal(name, "cons"):
        return [2, "rt_b_cons", "rt_clo_cons"]
    elif al_equal(name, "car"):
        return [1, "rt_b_car", "rt_clo_car"]
    elif al_equal(name, "cdr"):
        return [1, "rt_b_cdr", "rt_clo_cdr"]
    elif al_equal(name, "cadr"):
        return [1, "rt_b_cadr", "rt_clo_cadr"]
    elif al_equal(name, "cddr"):
        return [1, "rt_b_cddr", "rt_clo_cddr"]
    elif al_equal(name, "caar"):
        return [1, "rt_b_caar", "rt_clo_caar"]
    elif al_equal(name, "cdar"):
        return [1, "rt_b_cdar", "rt_clo_cdar"]
    elif al_equal(name, "char-code"):
        return [1, "rt_b_char_code", "rt_clo_char_code"]
    elif al_equal(name, "char-code-at"):
        return [2, "rt_b_char_code_at", "rt_clo_char_code_at"]
    elif al_equal(name, "cli-args"):
        return [0, "rt_b_cli_args", "rt_clo_cli_args"]
    else:
        return None

# Builtin table partition (`e*`): equality, element access, and error mapped to runtime labels.
def xa_builtin_info_e(name):
    if al_equal(name, "eq"):
        return [2, "rt_b_eq", "rt_clo_eq"]
    elif al_equal(name, "equal"):
        return [2, "rt_b_equal", "rt_clo_equal"]
    elif al_equal(name, "elt"):
        return [2, "rt_b_elt", "rt_clo_elt"]
    elif al_equal(name, "error"):
        return [-1, "rt_b_error", "rt_clo_error"]
    else:
        return None

# Builtin table partition (`fx*`): tagged fixnum arithmetic, comparisons, and bitwise ops.
def xa_builtin_info_fx(name):
    if al_equal(name, "fx+"):
        return [2, "rt_b_fx_add", "rt_clo_fx_add"]
    elif al_equal(name, "fx-"):
        return [-1, "rt_b_fx_sub_v", "rt_clo_fx_sub"]
    elif al_equal(name, "fx*"):
        return [2, "rt_b_fx_mul", "rt_clo_fx_mul"]
    elif al_equal(name, "fx/"):
        return [2, "rt_b_fx_div", "rt_clo_fx_div"]
    elif al_equal(name, "fxmod"):
        return [2, "rt_b_fx_mod", "rt_clo_fx_mod"]
    elif al_equal(name, "fx<"):
        return [2, "rt_b_fx_lt", "rt_clo_fx_lt"]
    elif al_equal(name, "fx>"):
        return [2, "rt_b_fx_gt", "rt_clo_fx_gt"]
    elif al_equal(name, "fx<="):
        return [2, "rt_b_fx_le", "rt_clo_fx_le"]
    elif al_equal(name, "fx>="):
        return [2, "rt_b_fx_ge", "rt_clo_fx_ge"]
    elif al_equal(name, "fx="):
        return [2, "rt_b_fx_eq", "rt_clo_fx_eq"]
    elif al_equal(name, "fxand"):
        return [2, "rt_b_fxand", "rt_clo_fxand"]
    elif al_equal(name, "fxor"):
        return [2, "rt_b_fxor", "rt_clo_fxor"]
    elif al_equal(name, "fxxor"):
        return [2, "rt_b_fxxor", "rt_clo_fxxor"]
    elif al_equal(name, "fxshl"):
        return [2, "rt_b_fxshl", "rt_clo_fxshl"]
    elif al_equal(name, "fxshr"):
        return [2, "rt_b_fxshr", "rt_clo_fxshr"]
    else:
        return None

# Builtin table partition (`f64*`): scalar f64 math and unboxed f64-vec SIMD/vector ops.
def xa_builtin_info_f64(name):
    if al_equal(name, "f64-vec-from-list"):
        return [1, "rt_b_f64_vec_from_list", "rt_clo_f64_vec_from_list"]
    elif al_equal(name, "f64-vec-len"):
        return [1, "rt_b_f64_vec_len", "rt_clo_f64_vec_len"]
    elif al_equal(name, "f64-vec-ref"):
        return [2, "rt_b_f64_vec_ref", "rt_clo_f64_vec_ref"]
    elif al_equal(name, "f64-vec-dot"):
        return [2, "rt_b_f64_vec_dot", "rt_clo_f64_vec_dot"]
    elif al_equal(name, "f64-vec-add"):
        return [2, "rt_b_f64_vec_add", "rt_clo_f64_vec_add"]
    elif al_equal(name, "f64-vec-mul"):
        return [2, "rt_b_f64_vec_mul", "rt_clo_f64_vec_mul"]
    elif al_equal(name, "f64-vec-scale"):
        return [2, "rt_b_f64_vec_scale", "rt_clo_f64_vec_scale"]
    elif al_equal(name, "f64-vec-sum"):
        return [1, "rt_b_f64_vec_sum", "rt_clo_f64_vec_sum"]
    elif al_equal(name, "f64"):
        return [1, "rt_b_f64", "rt_clo_f64"]
    elif al_equal(name, "f64->int"):
        return [1, "rt_b_f64_to_int", "rt_clo_f64_to_int"]
    elif al_equal(name, "f64->str"):
        return [1, "rt_b_f64_to_str", "rt_clo_f64_to_str"]
    elif al_equal(name, "f64p"):
        return [1, "rt_b_f64p", "rt_clo_f64p"]
    elif al_equal(name, "f64+"):
        return [2, "rt_b_f64_add", "rt_clo_f64_add"]
    elif al_equal(name, "f64-"):
        return [2, "rt_b_f64_sub", "rt_clo_f64_sub"]
    elif al_equal(name, "f64*"):
        return [2, "rt_b_f64_mul", "rt_clo_f64_mul"]
    elif al_equal(name, "f64/"):
        return [2, "rt_b_f64_div", "rt_clo_f64_div"]
    elif al_equal(name, "f64sqrt"):
        return [1, "rt_b_f64_sqrt", "rt_clo_f64_sqrt"]
    elif al_equal(name, "f64<"):
        return [2, "rt_b_f64_lt", "rt_clo_f64_lt"]
    elif al_equal(name, "f64>"):
        return [2, "rt_b_f64_gt", "rt_clo_f64_gt"]
    elif al_equal(name, "f64="):
        return [2, "rt_b_f64_eq", "rt_clo_f64_eq"]
    elif al_equal(name, "f64-vec-axpy"):
        return [3, "rt_b_f64_vec_axpy", "rt_clo_f64_vec_axpy"]
    elif al_equal(name, "f64-vec-set"):
        return [3, "rt_b_f64_vec_set", "rt_clo_f64_vec_set"]
    elif al_equal(name, "f64-vecp"):
        return [1, "rt_b_f64_vecp", "rt_clo_f64_vecp"]
    else:
        return None

# Builtin table partition (`f32*`): unboxed f32-vec constructors, element ops, and reductions.
def xa_builtin_info_f32(name):
    if al_equal(name, "f32-vec-make"):
        return [2, "rt_b_f32_vec_make", "rt_clo_f32_vec_make"]
    elif al_equal(name, "f32-vec-from-list"):
        return [1, "rt_b_f32_vec_from_list", "rt_clo_f32_vec_from_list"]
    elif al_equal(name, "f32-vecp"):
        return [1, "rt_b_f32_vecp", "rt_clo_f32_vecp"]
    elif al_equal(name, "f32-vec-len"):
        return [1, "rt_b_f32_vec_len", "rt_clo_f32_vec_len"]
    elif al_equal(name, "f32-vec-ref"):
        return [2, "rt_b_f32_vec_ref", "rt_clo_f32_vec_ref"]
    elif al_equal(name, "f32-vec-set"):
        return [3, "rt_b_f32_vec_set", "rt_clo_f32_vec_set"]
    elif al_equal(name, "f32-vec-dot"):
        return [2, "rt_b_f32_vec_dot", "rt_clo_f32_vec_dot"]
    elif al_equal(name, "f32-vec-add"):
        return [2, "rt_b_f32_vec_add", "rt_clo_f32_vec_add"]
    elif al_equal(name, "f32-vec-scale"):
        return [2, "rt_b_f32_vec_scale", "rt_clo_f32_vec_scale"]
    elif al_equal(name, "f32-vec-sum"):
        return [1, "rt_b_f32_vec_sum", "rt_clo_f32_vec_sum"]
    else:
        return None

# Builtin table partition (`ffi-*`): foreign memory and null-pointer primitives.
def xa_builtin_info_ffi(name):
    if al_equal(name, "ffi-null-ptr"):
        return [0, "rt_ffi_null_ptr", "rt_clo_ffi_null_ptr"]
    elif al_equal(name, "ffi-ptr-null?"):
        return [1, "rt_ffi_ptr_null_p", "rt_clo_ffi_ptr_null_p"]
    elif al_equal(name, "ffi-ptr-add"):
        return [2, "rt_ffi_ptr_add", "rt_clo_ffi_ptr_add"]
    elif al_equal(name, "ffi-read-bytes"):
        return [2, "rt_ffi_read_bytes", "rt_clo_ffi_read_bytes"]
    elif al_equal(name, "ffi-write-bytes"):
        return [3, "rt_ffi_write_bytes", "rt_clo_ffi_write_bytes"]
    elif al_equal(name, "ffi-read-str"):
        return [2, "rt_ffi_read_str", "rt_clo_ffi_read_str"]
    elif al_equal(name, "ffi-read-cstr"):
        return [2, "rt_ffi_read_cstr", "rt_clo_ffi_read_cstr"]
    elif al_equal(name, "ffi-read-i64"):
        return [2, "rt_ffi_read_i64", "rt_clo_ffi_read_i64"]
    elif al_equal(name, "ffi-write-i64"):
        return [3, "rt_ffi_write_i64", "rt_clo_ffi_write_i64"]
    elif al_equal(name, "ffi-read-f64"):
        return [2, "rt_ffi_read_f64", "rt_clo_ffi_read_f64"]
    elif al_equal(name, "ffi-write-f64"):
        return [3, "rt_ffi_write_f64", "rt_clo_ffi_write_f64"]
    elif al_equal(name, "ffi-alloc-buf"):
        return [1, "rt_ffi_alloc_buf", "rt_clo_ffi_alloc_buf"]
    elif al_equal(name, "ffi-free-buf"):
        return [2, "rt_ffi_free_buf", "rt_clo_ffi_free_buf"]
    elif al_equal(name, "ffi-read-u8"):
        return [2, "rt_ffi_read_u8", "rt_clo_ffi_read_u8"]
    elif al_equal(name, "ffi-write-u8"):
        return [3, "rt_ffi_write_u8", "rt_clo_ffi_write_u8"]
    elif al_equal(name, "ffi-memcpy"):
        return [3, "rt_ffi_memcpy", "rt_clo_ffi_memcpy"]
    elif al_equal(name, "ffi-find-json-special"):
        return [3, "rt_ffi_find_json_special", "rt_clo_ffi_find_json_special"]
    elif al_equal(name, "ffi-skip-json-ws"):
        return [3, "rt_ffi_skip_json_ws", "rt_clo_ffi_skip_json_ws"]
    elif al_equal(name, "ffi-memset"):
        return [3, "rt_ffi_memset", "rt_clo_ffi_memset"]
    elif al_equal(name, "ffi-span-eq"):
        return [3, "rt_ffi_span_eq", "rt_clo_ffi_span_eq"]
    elif al_equal(name, "ffi-copy-at"):
        return [5, "rt_ffi_copy_at", "rt_clo_ffi_copy_at"]
    elif al_equal(name, "ffi-scan-copy-json-str"):
        return [6, "rt_ffi_scan_copy_json_str", "rt_clo_ffi_scan_copy_json_str"]
    elif al_equal(name, "ffi-parse-i64-to"):
        return [5, "rt_ffi_parse_i64_to", "rt_clo_ffi_parse_i64_to"]
    elif al_equal(name, "ffi-parse-f64-to"):
        return [5, "rt_ffi_parse_f64_to", "rt_clo_ffi_parse_f64_to"]
    elif al_equal(name, "ffi-read-f64-vec"):
        return [2, "rt_ffi_read_f64_vec", "rt_clo_ffi_read_f64_vec"]
    elif al_equal(name, "ffi-read-f64-vec-into!"):
        return [3, "rt_ffi_read_f64_vec_into", "rt_clo_ffi_read_f64_vec_into"]
    elif al_equal(name, "ffi-write-f64-vec"):
        return [3, "rt_ffi_write_f64_vec", "rt_clo_ffi_write_f64_vec"]
    elif al_equal(name, "ffi-read-i64-vec"):
        return [2, "rt_ffi_read_i64_vec", "rt_clo_ffi_read_i64_vec"]
    elif al_equal(name, "ffi-write-i64-vec"):
        return [3, "rt_ffi_write_i64_vec", "rt_clo_ffi_write_i64_vec"]
    elif al_equal(name, "ffi-f64-dot-ptr"):
        return [3, "rt_ffi_f64_dot_ptr", "rt_clo_ffi_f64_dot_ptr"]
    elif al_equal(name, "ffi-f64-dot-norm-ptr"):
        return [3, "rt_ffi_f64_dot_norm_ptr", "rt_clo_ffi_f64_dot_norm_ptr"]
    else:
        return None

# Second-char dispatcher for `f*` builtins (`fx*`, `f64*`, `f32*`, `ffi-*`, function/future/format/force).
def xa_builtin_info_f(name):
    if (al_len(name) < 2):
        return None
    else:
        __xar_case_k = al_at(name, 1)
        if al_equal(__xar_case_k, 102):
            return xa_builtin_info_ffi(name)
        elif al_equal(__xar_case_k, 120):
            return xa_builtin_info_fx(name)
        elif al_equal(__xar_case_k, 54):
            return xa_builtin_info_f64(name)
        elif al_equal(__xar_case_k, 51):
            return xa_builtin_info_f32(name)
        elif al_equal(__xar_case_k, 117):
            if al_equal(name, "functionp"):
                return [1, "rt_b_functionp", "rt_clo_functionp"]
            elif al_equal(name, "funcall"):
                return [-1, "rt_b_funcall", "rt_clo_funcall"]
            elif al_equal(name, "futurep"):
                return [1, "rt_b_futurep", "rt_clo_futurep"]
            else:
                return None
        elif al_equal(__xar_case_k, 100):
            return xa_builtin_info_fd(name)
        elif al_equal(__xar_case_k, 105):
            if al_equal(name, "fixnump"):
                return [1, "rt_b_fixnump", "rt_clo_fixnump"]
            else:
                return None
        elif al_equal(__xar_case_k, 111):
            if al_equal(name, "format-sexp"):
                return [1, "rt_b_format_sexp", "rt_clo_format_sexp"]
            elif al_equal(name, "format-program"):
                return [1, "rt_b_format_program", "rt_clo_format_program"]
            elif al_equal(name, "force"):
                return [1, "rt_b_force", "rt_clo_force"]
            else:
                return None
        else:
            return None

# Builtin table partition for `fd-*` file descriptor I/O builtins.
def xa_builtin_info_fd(name):
    if al_equal(name, "fd-open"):
        return [3, "rt_b_fd_open", "rt_clo_fd_open"]
    elif al_equal(name, "fd-close"):
        return [1, "rt_b_fd_close", "rt_clo_fd_close"]
    elif al_equal(name, "fd-size"):
        return [1, "rt_b_fd_size", "rt_clo_fd_size"]
    elif al_equal(name, "fd-pread"):
        return [3, "rt_b_fd_pread", "rt_clo_fd_pread"]
    elif al_equal(name, "fd-pwrite"):
        return [3, "rt_b_fd_pwrite", "rt_clo_fd_pwrite"]
    elif al_equal(name, "fd-write-append"):
        return [2, "rt_b_fd_write_append", "rt_clo_fd_write_append"]
    elif al_equal(name, "fd-pread-u8"):
        return [3, "rt_b_fd_pread_u8", "rt_clo_fd_pread_u8"]
    elif al_equal(name, "fd-pwrite-u8"):
        return [5, "rt_b_fd_pwrite_u8", "rt_clo_fd_pwrite_u8"]
    elif al_equal(name, "fd-fdatasync"):
        return [1, "rt_b_fd_fdatasync", "rt_clo_fd_fdatasync"]
    elif al_equal(name, "fd-ftruncate"):
        return [2, "rt_b_fd_ftruncate", "rt_clo_fd_ftruncate"]
    elif al_equal(name, "fd-fsync-dir"):
        return [1, "rt_b_fd_fsync_dir", "rt_clo_fd_fsync_dir"]
    elif al_equal(name, "fd-flock"):
        return [2, "rt_b_fd_flock", "rt_clo_fd_flock"]
    elif al_equal(name, "fd-mmap-ro"):
        return [3, "rt_b_fd_mmap_ro", "rt_clo_fd_mmap_ro"]
    elif al_equal(name, "fd-munmap"):
        return [1, "rt_b_fd_munmap", "rt_clo_fd_munmap"]
    elif al_equal(name, "fd-mmap-len"):
        return [1, "rt_b_fd_mmap_len", "rt_clo_fd_mmap_len"]
    elif al_equal(name, "fd-mmap-read-u8"):
        return [3, "rt_b_fd_mmap_read_u8", "rt_clo_fd_mmap_read_u8"]
    elif al_equal(name, "fd-mmap-read-i64"):
        return [2, "rt_b_fd_mmap_read_i64", "rt_clo_fd_mmap_read_i64"]
    elif al_equal(name, "fd-mmap-read-i64-vec"):
        return [3, "rt_b_fd_mmap_read_i64_vec", "rt_clo_fd_mmap_read_i64_vec"]
    elif al_equal(name, "fd-mmap-read-f64-vec"):
        return [3, "rt_b_fd_mmap_read_f64_vec", "rt_clo_fd_mmap_read_f64_vec"]
    else:
        return None

# Builtin table partition (`m*`): HAMT map, actor monitor, mmap, and list member ops.
def xa_builtin_info_m(name):
    if al_equal(name, "mod"):
        return [2, "rt_mod2", "rt_clo_mod"]
    elif al_equal(name, "member"):
        return [2, "rt_b_member", "rt_clo_member"]
    elif al_equal(name, "make-map"):
        return [0, "rt_b_make_map", "rt_clo_make_map"]
    elif al_equal(name, "map"):
        return [-1, "rt_b_map_new", "rt_clo_map"]
    elif al_equal(name, "make-pid"):
        return [2, "rt_b_make_pid", "rt_clo_make_pid"]
    elif al_equal(name, "map-get"):
        return [2, "rt_b_map_get", "rt_clo_map_get"]
    elif al_equal(name, "map-put"):
        return [3, "rt_b_map_put", "rt_clo_map_put"]
    elif al_equal(name, "map-has"):
        return [2, "rt_b_map_has", "rt_clo_map_has"]
    elif al_equal(name, "map-del"):
        return [2, "rt_b_map_del", "rt_clo_map_del"]
    elif al_equal(name, "map-len"):
        return [1, "rt_b_map_len", "rt_clo_map_len"]
    elif al_equal(name, "map-keys"):
        return [1, "rt_b_map_keys", "rt_clo_map_keys"]
    elif al_equal(name, "mapp"):
        return [1, "rt_b_mapp", "rt_clo_mapp"]
    elif al_equal(name, "map-from-pairs"):
        return [1, "rt_b_map_from_pairs", "rt_clo_map_from_pairs"]
    elif al_equal(name, "map-merge"):
        return [2, "rt_b_map_merge", "rt_clo_map_merge"]
    elif al_equal(name, "monitor"):
        return [1, "rt_b_monitor", "rt_clo_monitor"]
    elif al_equal(name, "mmap-file"):
        return [1, "rt_b_mmap_file", "rt_clo_mmap_file"]
    else:
        return None

# Builtin table partition (`n*`): null/not/number predicates, nth, and distributed node ops.
def xa_builtin_info_n(name):
    if al_equal(name, "null"):
        return [1, "rt_b_null", "rt_clo_null"]
    elif al_equal(name, "not"):
        return [1, "rt_b_not", "rt_clo_not"]
    elif al_equal(name, "numberp"):
        return [1, "rt_b_numberp", "rt_clo_numberp"]
    elif al_equal(name, "nth"):
        return [2, "rt_b_nth", "rt_clo_nth"]
    elif al_equal(name, "number-to-string"):
        return [1, "rt_b_number_to_string", "rt_clo_number_to_string"]
    elif al_equal(name, "node-listen"):
        return [2, "rt_b_node_listen", "rt_clo_node_listen"]
    elif al_equal(name, "node-connect"):
        return [3, "rt_b_node_connect", "rt_clo_node_connect"]
    else:
        return None

# Builtin table partition (`p*`): pair/pid predicates, I/O print, parallel map/fold, and Lisp parser.
def xa_builtin_info_p(name):
    if al_equal(name, "put"):
        return [3, "rt_b_put", "rt_clo_put"]
    elif al_equal(name, "pairp"):
        return [1, "rt_b_pairp", "rt_clo_pairp"]
    elif al_equal(name, "print"):
        return [-1, "rt_b_print", "rt_clo_print"]
    elif al_equal(name, "print-err"):
        return [-1, "rt_b_print_err", "rt_clo_print_err"]
    elif al_equal(name, "pidp"):
        return [1, "rt_b_pidp", "rt_clo_pidp"]
    elif al_equal(name, "pmap"):
        return [2, "rt_b_pmap", "rt_clo_pmap"]
    elif al_equal(name, "pmap-vec"):
        return [2, "rt_b_pmap_vec", "rt_clo_pmap_vec"]
    elif al_equal(name, "pfold"):
        return [4, "rt_b_pfold", "rt_clo_pfold"]
    elif al_equal(name, "parse-lisp"):
        return [1, "rt_b_parse_lisp", "rt_clo_parse_lisp"]
    elif al_equal(name, "proc-spawn"):
        return [1, "rt_b_proc_spawn", "rt_clo_proc_spawn"]
    elif al_equal(name, "proc-write"):
        return [2, "rt_b_proc_write", "rt_clo_proc_write"]
    elif al_equal(name, "proc-read-line"):
        return [1, "rt_b_proc_read_line", "rt_clo_proc_read_line"]
    elif al_equal(name, "proc-wait"):
        return [1, "rt_b_proc_wait", "rt_clo_proc_wait"]
    else:
        return None

# Builtin table partition (`r*`): list reverse, file/stdin reads, and actor mailbox recv.
def xa_builtin_info_r(name):
    if al_equal(name, "reverse"):
        return [1, "rt_b_reverse", "rt_clo_reverse"]
    elif al_equal(name, "read-file"):
        return [1, "rt_b_read_file", "rt_clo_read_file"]
    elif al_equal(name, "read-line"):
        return [0, "rt_b_read_line", "rt_clo_read_line"]
    elif al_equal(name, "recv"):
        return [0, "rt_b_recv", "rt_clo_recv"]
    elif al_equal(name, "recv-timeout"):
        return [1, "rt_b_recv_timeout", "rt_clo_recv_timeout"]
    else:
        return None

# Builtin table partition (`st*`): string inspection, search, join, and conversion primitives.
def xa_builtin_info_st(name):
    if al_equal(name, "strbuf-new"):
        return [1, "rt_b_strbuf_new", "rt_clo_strbuf_new"]
    elif al_equal(name, "strbufp"):
        return [1, "rt_b_strbufp", "rt_clo_strbufp"]
    elif al_equal(name, "strbuf-len"):
        return [1, "rt_b_strbuf_len", "rt_clo_strbuf_len"]
    elif al_equal(name, "strbuf-push-byte!"):
        return [2, "rt_b_strbuf_push_byte", "rt_clo_strbuf_push_byte"]
    elif al_equal(name, "strbuf-push-str!"):
        return [2, "rt_b_strbuf_push_str", "rt_clo_strbuf_push_str"]
    elif al_equal(name, "strbuf-push-slice!"):
        return [4, "rt_b_strbuf_push_slice", "rt_clo_strbuf_push_slice"]
    elif al_equal(name, "strbuf-push-backref!"):
        return [3, "rt_b_strbuf_push_backref", "rt_clo_strbuf_push_backref"]
    elif al_equal(name, "strbuf-push-i64!"):
        return [2, "rt_b_strbuf_push_i64", "rt_clo_strbuf_push_i64"]
    elif al_equal(name, "strbuf-to-str"):
        return [1, "rt_b_strbuf_to_str", "rt_clo_strbuf_to_str"]
    elif al_equal(name, "strbuf-clear!"):
        return [1, "rt_b_strbuf_clear", "rt_clo_strbuf_clear"]
    elif al_equal(name, "str"):
        return [1, "rt_b_str", "rt_clo_str"]
    elif al_equal(name, "stringp"):
        return [1, "rt_b_stringp", "rt_clo_stringp"]
    elif al_equal(name, "string-length"):
        return [1, "rt_b_string_length", "rt_clo_string_length"]
    elif al_equal(name, "string-ref"):
        return [2, "rt_b_string_ref", "rt_clo_string_ref"]
    elif al_equal(name, "string-append"):
        return [-1, "rt_b_string_append", "rt_clo_string_append"]
    elif al_equal(name, "string-downcase"):
        return [1, "rt_b_string_downcase", "rt_clo_string_downcase"]
    elif al_equal(name, "string-to-symbol"):
        return [1, "rt_b_string_to_symbol", "rt_clo_string_to_symbol"]
    elif al_equal(name, "string-to-number"):
        return [1, "rt_b_string_to_number", "rt_clo_string_to_number"]
    elif al_equal(name, "string-eq-at"):
        return [3, "rt_b_string_eq_at", "rt_clo_string_eq_at"]
    elif al_equal(name, "string-find"):
        return [3, "rt_b_string_find", "rt_clo_string_find"]
    elif al_equal(name, "string-join"):
        return [2, "rt_b_string_join", "rt_clo_string_join"]
    else:
        return None

# Builtin table partition (`sy*`): symbol conversions and Linux filesystem/process syscalls.
def xa_builtin_info_sy(name):
    if al_equal(name, "sym"):
        return [1, "rt_b_sym", "rt_clo_sym"]
    elif al_equal(name, "symbolp"):
        return [1, "rt_b_symbolp", "rt_clo_symbolp"]
    elif al_equal(name, "symbol-to-string"):
        return [1, "rt_b_symbol_to_string", "rt_clo_symbol_to_string"]
    elif al_equal(name, "sys-argv"):
        return [0, "rt_b_sys_argv", "rt_clo_sys_argv"]
    elif al_equal(name, "sys-stat"):
        return [1, "rt_b_sys_stat", "rt_clo_sys_stat"]
    elif al_equal(name, "sys-random-bytes"):
        return [1, "rt_b_sys_random_bytes", "rt_clo_sys_random_bytes"]
    elif al_equal(name, "sys-lstat"):
        return [1, "rt_b_sys_lstat", "rt_clo_sys_lstat"]
    elif al_equal(name, "sys-readlink"):
        return [1, "rt_b_sys_readlink", "rt_clo_sys_readlink"]
    elif al_equal(name, "sys-getcwd"):
        return [0, "rt_b_sys_getcwd", "rt_clo_sys_getcwd"]
    elif al_equal(name, "sys-mkdir"):
        return [1, "rt_b_sys_mkdir", "rt_clo_sys_mkdir"]
    elif al_equal(name, "sys-rename"):
        return [2, "rt_b_sys_rename", "rt_clo_sys_rename"]
    elif al_equal(name, "sys-unlink"):
        return [1, "rt_b_sys_unlink", "rt_clo_sys_unlink"]
    elif al_equal(name, "sys-time-ns"):
        return [0, "rt_b_sys_time_ns", "rt_clo_sys_time_ns"]
    elif al_equal(name, "sys-readdir"):
        return [1, "rt_b_sys_readdir", "rt_clo_sys_readdir"]
    elif al_equal(name, "sys-exec"):
        return [2, "rt_b_sys_exec", "rt_clo_sys_exec"]
    elif al_equal(name, "sys-fd-read-ptr"):
        return [3, "rt_b_sys_fd_read_ptr", "rt_clo_sys_fd_read_ptr"]
    elif al_equal(name, "sys-fd-read-exact-ptr"):
        return [3, "rt_b_sys_fd_read_exact_ptr", "rt_clo_sys_fd_read_exact_ptr"]
    elif al_equal(name, "sys-fd-write-ptr"):
        return [3, "rt_b_sys_fd_write_ptr", "rt_clo_sys_fd_write_ptr"]
    elif al_equal(name, "sys-fd-read-bytes"):
        return [2, "rt_b_sys_fd_read_bytes", "rt_clo_sys_fd_read_bytes"]
    elif al_equal(name, "sys-fd-write-bytes"):
        return [4, "rt_b_sys_fd_write_bytes", "rt_clo_sys_fd_write_bytes"]
    else:
        return None

# Builtin table partition (`sl*`): zero-copy string slice primitives.
def xa_builtin_info_sl(name):
    if al_equal(name, "slice"):
        return [3, "rt_b_slice", "rt_clo_slice"]
    elif al_equal(name, "slicep"):
        return [1, "rt_b_slicep", "rt_clo_slicep"]
    elif al_equal(name, "slice-len"):
        return [1, "rt_b_slice_len", "rt_clo_slice_len"]
    elif al_equal(name, "slice-ref"):
        return [2, "rt_b_slice_ref", "rt_clo_slice_ref"]
    elif al_equal(name, "slice-to-string"):
        return [1, "rt_b_slice_to_string", "rt_clo_slice_to_string"]
    elif al_equal(name, "slice-to-symbol"):
        return [1, "rt_b_slice_to_symbol", "rt_clo_slice_to_symbol"]
    elif al_equal(name, "slice-eq"):
        return [2, "rt_b_slice_eq", "rt_clo_slice_eq"]
    else:
        return None

# Second-char dispatcher for `s*` builtins (`st*`, `sy*`, `sl*`, `sha256`, `shm-ring-*`, `sub`, `spawn`, `self`, `send`).
def xa_builtin_info_s(name):
    if (al_len(name) < 2):
        return None
    else:
        __xar_case_k = al_at(name, 1)
        if al_equal(__xar_case_k, 116):
            return xa_builtin_info_st(name)
        elif al_equal(__xar_case_k, 104):
            if al_equal(name, "sha256"):
                return [1, "rt_b_sha256", "rt_clo_sha256"]
            elif al_equal(name, "shm-ring-attach"):
                return [1, "rt_b_shm_ring_attach", "rt_clo_shm_ring_attach"]
            elif al_equal(name, "shm-ring-call"):
                return [3, "rt_b_shm_ring_call", "rt_clo_shm_ring_call"]
            elif al_equal(name, "shm-ring-close"):
                return [1, "rt_b_shm_ring_close", "rt_clo_shm_ring_close"]
            else:
                return None
        elif al_equal(__xar_case_k, 121):
            return xa_builtin_info_sy(name)
        elif al_equal(__xar_case_k, 108):
            return xa_builtin_info_sl(name)
        elif al_equal(__xar_case_k, 117):
            if (al_equal(name, "substring") or al_equal(name, "sub")):
                return [3, "rt_b_substring", "rt_clo_substring"]
            else:
                return None
        elif al_equal(__xar_case_k, 112):
            if al_equal(name, "spawn"):
                return [2, "rt_b_spawn", "rt_clo_spawn"]
            else:
                return None
        elif al_equal(__xar_case_k, 101):
            if al_equal(name, "self"):
                return [0, "rt_b_self", "rt_clo_self"]
            elif al_equal(name, "send"):
                return [2, "rt_b_send", "rt_clo_send"]
            else:
                return None
        else:
            return None

# Builtin table partition (`v*`): boxed polymorphic vector primitives.
def xa_builtin_info_v(name):
    if al_equal(name, "vec"):
        return [-1, "rt_b_vec", "rt_clo_vec"]
    elif al_equal(name, "vec-ref"):
        return [2, "rt_b_vec_ref", "rt_clo_vec_ref"]
    elif al_equal(name, "vec-set"):
        return [3, "rt_b_vec_set", "rt_clo_vec_set"]
    elif al_equal(name, "vec-len"):
        return [1, "rt_b_vec_len", "rt_clo_vec_len"]
    elif al_equal(name, "vecp"):
        return [1, "rt_b_vecp", "rt_clo_vecp"]
    else:
        return None

# Builtin table partition (`i32*`): unboxed i32-vec constructors, element ops, and reductions.
def xa_builtin_info_i32(name):
    if al_equal(name, "i32-vec-make"):
        return [2, "rt_b_i32_vec_make", "rt_clo_i32_vec_make"]
    elif al_equal(name, "i32-vec-from-list"):
        return [1, "rt_b_i32_vec_from_list", "rt_clo_i32_vec_from_list"]
    elif al_equal(name, "i32-vecp"):
        return [1, "rt_b_i32_vecp", "rt_clo_i32_vecp"]
    elif al_equal(name, "i32-vec-len"):
        return [1, "rt_b_i32_vec_len", "rt_clo_i32_vec_len"]
    elif al_equal(name, "i32-vec-ref"):
        return [2, "rt_b_i32_vec_ref", "rt_clo_i32_vec_ref"]
    elif al_equal(name, "i32-vec-set"):
        return [3, "rt_b_i32_vec_set", "rt_clo_i32_vec_set"]
    elif al_equal(name, "i32-vec-add"):
        return [2, "rt_b_i32_vec_add", "rt_clo_i32_vec_add"]
    elif al_equal(name, "i32-vec-dot"):
        return [2, "rt_b_i32_vec_dot", "rt_clo_i32_vec_dot"]
    elif al_equal(name, "i32-vec-sum"):
        return [1, "rt_b_i32_vec_sum", "rt_clo_i32_vec_sum"]
    else:
        return None

# Builtin table partition (`i*`): `int` conversion, the exact-integer predicate, unboxed `i64-vec*`, and fallback to `i32-vec*`.
def xa_builtin_info_i(name):
    if al_equal(name, "int"):
        return [1, "rt_b_int", "rt_clo_int"]
    elif al_equal(name, "integerp"):
        return [1, "rt_b_numberp", "rt_clo_numberp"]
    elif al_equal(name, "i64-vec-make"):
        return [2, "rt_b_i64_vec_make", "rt_clo_i64_vec_make"]
    elif al_equal(name, "i64-vec-from-list"):
        return [1, "rt_b_i64_vec_from_list", "rt_clo_i64_vec_from_list"]
    elif al_equal(name, "i64-vec-len"):
        return [1, "rt_b_i64_vec_len", "rt_clo_i64_vec_len"]
    elif al_equal(name, "i64-vec-ref"):
        return [2, "rt_b_i64_vec_ref", "rt_clo_i64_vec_ref"]
    elif al_equal(name, "i64-vec-set"):
        return [3, "rt_b_i64_vec_set", "rt_clo_i64_vec_set"]
    elif al_equal(name, "i64-vec-sum"):
        return [1, "rt_b_i64_vec_sum", "rt_clo_i64_vec_sum"]
    elif al_equal(name, "i64-vecp"):
        return [1, "rt_b_i64_vecp", "rt_clo_i64_vecp"]
    else:
        return xa_builtin_info_i32(name)

# Builtin table partition (`u8*`): unboxed byte-vector (`u8-vec`) constructors, indexing, find, and sum.
def xa_builtin_info_u8(name):
    if al_equal(name, "u8-vec-make"):
        return [2, "rt_b_u8_vec_make", "rt_clo_u8_vec_make"]
    elif al_equal(name, "u8-vec-from-list"):
        return [1, "rt_b_u8_vec_from_list", "rt_clo_u8_vec_from_list"]
    elif al_equal(name, "u8-vecp"):
        return [1, "rt_b_u8_vecp", "rt_clo_u8_vecp"]
    elif al_equal(name, "u8-vec-len"):
        return [1, "rt_b_u8_vec_len", "rt_clo_u8_vec_len"]
    elif al_equal(name, "u8-vec-ref"):
        return [2, "rt_b_u8_vec_ref", "rt_clo_u8_vec_ref"]
    elif al_equal(name, "u8-vec-set"):
        return [3, "rt_b_u8_vec_set", "rt_clo_u8_vec_set"]
    elif al_equal(name, "u8-vec-copy-str"):
        return [3, "rt_b_u8_vec_copy_str", "rt_clo_u8_vec_copy_str"]
    elif al_equal(name, "u8-vec-find"):
        return [3, "rt_b_u8_vec_find", "rt_clo_u8_vec_find"]
    elif al_equal(name, "u8-vec-sum"):
        return [1, "rt_b_u8_vec_sum", "rt_clo_u8_vec_sum"]
    else:
        return None

# Builtin table partition (`u*`): Unix-domain socket I/O primitives with fallback to `u8-vec*`.
def xa_builtin_info_u(name):
    if al_equal(name, "unix-listen"):
        return [1, "rt_b_unix_listen", "rt_clo_unix_listen"]
    elif al_equal(name, "unix-accept"):
        return [1, "rt_b_unix_accept", "rt_clo_unix_accept"]
    elif al_equal(name, "unix-connect"):
        return [1, "rt_b_unix_connect", "rt_clo_unix_connect"]
    elif al_equal(name, "unix-read-line"):
        return [1, "rt_b_unix_read_line", "rt_clo_unix_read_line"]
    elif al_equal(name, "unix-read-line-bounded"):
        return [3, "rt_b_unix_read_line_bounded", "rt_clo_unix_read_line_bounded"]
    elif al_equal(name, "unix-write"):
        return [2, "rt_b_unix_write", "rt_clo_unix_write"]
    elif al_equal(name, "unix-write-bounded"):
        return [3, "rt_b_unix_write_bounded", "rt_clo_unix_write_bounded"]
    elif al_equal(name, "unix-close"):
        return [1, "rt_b_unix_close", "rt_clo_unix_close"]
    elif al_equal(name, "uring-probe"):
        return [0, "rt_b_uring_probe", "rt_clo_uring_probe"]
    elif al_equal(name, "uring-batch-pwrite-sync"):
        return [4, "rt_b_uring_batch_pwrite_sync", "rt_clo_uring_batch_pwrite_sync"]
    elif al_equal(name, "uring-batch-pread-u8"):
        return [3, "rt_b_uring_batch_pread_u8", "rt_clo_uring_batch_pread_u8"]
    else:
        return xa_builtin_info_u8(name)

# Builtin table partition (`__*`): internal compiler runtime hooks for `recv-match`, `par-let`, and `future`.
def xa_builtin_info_under(name):
    if al_equal(name, "__xa_recv_stash_take"):
        return [0, "rt_b_recv_stash_take", "rt_clo_recv_stash_take"]
    elif al_equal(name, "__xa_recv_stash_put"):
        return [1, "rt_b_recv_stash_put", "rt_clo_recv_stash_put"]
    elif al_equal(name, "__xa_recv_deadline"):
        return [1, "rt_b_recv_deadline", "rt_clo_recv_deadline"]
    elif al_equal(name, "__xa_recv_mbox_raw"):
        return [1, "rt_b_recv_mbox_raw", "rt_clo_recv_mbox_raw"]
    elif al_equal(name, "__xa_par_run"):
        return [1, "rt_b_par_run", "rt_clo_par_run"]
    elif al_equal(name, "__xa_par_vec"):
        return [-1, "rt_b_vec", "rt_clo_vec"]
    elif al_equal(name, "__xa_par_ref"):
        return [2, "rt_b_vec_ref", "rt_clo_vec_ref"]
    elif al_equal(name, "__xa_future"):
        return [1, "rt_b_future", "rt_clo_future"]
    else:
        return None

# First-character indexed lookup for the 142+ runtime builtins returning `(arity direct-label closure-label)` or nil.
def xa_builtin_info(name):
    if al_num_eq(al_len(name), 0):
        return None
    else:
        __xar_case_k = al_at(name, 0)
        if al_equal(__xar_case_k, 42):
            if al_equal(name, "*"):
                return [-1, "rt_b_mul", "rt_clo_mul"]
            else:
                return None
        elif al_equal(__xar_case_k, 43):
            if al_equal(name, "+"):
                return [-1, "rt_b_add", "rt_clo_add"]
            else:
                return None
        elif al_equal(__xar_case_k, 45):
            if al_equal(name, "-"):
                return [-1, "rt_b_sub", "rt_clo_sub"]
            else:
                return None
        elif al_equal(__xar_case_k, 47):
            if al_equal(name, "/"):
                return [2, "rt_div2", "rt_clo_div"]
            else:
                return None
        elif al_equal(__xar_case_k, 60):
            if al_equal(name, "<"):
                return [2, "rt_b_lt", "rt_clo_lt"]
            elif al_equal(name, "<="):
                return [2, "rt_b_le", "rt_clo_le"]
            else:
                return None
        elif al_equal(__xar_case_k, 61):
            if al_equal(name, "="):
                return [2, "rt_b_num_eq", "rt_clo_num_eq"]
            else:
                return None
        elif al_equal(__xar_case_k, 62):
            if al_equal(name, ">"):
                return [2, "rt_b_gt", "rt_clo_gt"]
            elif al_equal(name, ">="):
                return [2, "rt_b_ge", "rt_clo_ge"]
            else:
                return None
        elif al_equal(__xar_case_k, 95):
            return xa_builtin_info_under(name)
        elif al_equal(__xar_case_k, 97):
            return xa_builtin_info_a(name)
        elif al_equal(__xar_case_k, 98):
            return xa_builtin_info_b(name)
        elif al_equal(__xar_case_k, 99):
            return xa_builtin_info_c(name)
        elif al_equal(__xar_case_k, 100):
            if al_equal(name, "del"):
                return [2, "rt_b_map_del", "rt_clo_map_del"]
            else:
                return None
        elif al_equal(__xar_case_k, 101):
            return xa_builtin_info_e(name)
        elif al_equal(__xar_case_k, 102):
            return xa_builtin_info_f(name)
        elif al_equal(__xar_case_k, 103):
            if al_equal(name, "get"):
                return [2, "rt_b_map_get", "rt_clo_map_get"]
            else:
                return None
        elif al_equal(__xar_case_k, 105):
            return xa_builtin_info_i(name)
        elif al_equal(__xar_case_k, 104):
            if al_equal(name, "has"):
                return [2, "rt_b_map_has", "rt_clo_map_has"]
            elif al_equal(name, "hmac-sha256"):
                return [2, "rt_b_hmac_sha256", "rt_clo_hmac_sha256"]
            else:
                return None
        elif al_equal(__xar_case_k, 108):
            if al_equal(name, "len"):
                return [1, "rt_b_len", "rt_clo_len"]
            elif al_equal(name, "list"):
                return [-1, "rt_b_list", "rt_clo_list"]
            elif al_equal(name, "length"):
                return [1, "rt_b_length", "rt_clo_length"]
            else:
                return None
        elif al_equal(__xar_case_k, 109):
            return xa_builtin_info_m(name)
        elif al_equal(__xar_case_k, 110):
            return xa_builtin_info_n(name)
        elif al_equal(__xar_case_k, 112):
            return xa_builtin_info_p(name)
        elif al_equal(__xar_case_k, 114):
            return xa_builtin_info_r(name)
        elif al_equal(__xar_case_k, 115):
            return xa_builtin_info_s(name)
        elif al_equal(__xar_case_k, 117):
            return xa_builtin_info_u(name)
        elif al_equal(__xar_case_k, 118):
            return xa_builtin_info_v(name)
        elif al_equal(__xar_case_k, 119):
            if al_equal(name, "write-file"):
                return [2, "rt_b_write_file", "rt_clo_write_file"]
            elif al_equal(name, "write-stdout"):
                return [1, "rt_b_write_stdout", "rt_clo_write_stdout"]
            else:
                return None
        elif al_equal(__xar_case_k, 120):
            if al_equal(name, "xa-jit-call"):
                return [3, "rt_b_xa_jit_call", "rt_clo_xa_jit_call"]
            elif al_equal(name, "xa-jit-sandbox"):
                return [-1, "rt_b_xa_jit_sandbox", "rt_clo_xa_jit_sandbox"]
            elif al_equal(name, "xa-jit-sandbox-stats"):
                return [-1, "rt_b_xa_jit_sandbox_stats", "rt_clo_xa_jit_sandbox_stats"]
            elif al_equal(name, "xa-jit-sandbox-isolated"):
                return [-1, "rt_b_xa_jit_sandbox_isolated", "rt_clo_xa_jit_sandbox_isolated"]
            elif al_equal(name, "xa-write-elf-raw"):
                return [2, "rt_b_write_elf_raw", "rt_clo_write_elf_raw"]
            elif al_equal(name, "xa-try"):
                return [1, "rt_b_xa_try", "rt_clo_xa_try"]
            else:
                return None
        else:
            return None

# Accepted argument-count range (min . max, max -1 = unbounded) of a builtin. Fixed-arity entries accept exactly
# their table arity; the variadic (-1) entries are listed here from their runtime implementations.
def xa_builtin_arity_range(name, arity):
    if (arity >= 0):
        return cons(arity, arity)
    elif al_equal(name, "-"):
        return cons(1, -1)
    elif al_equal(name, "apply"):
        return cons(2, -1)
    elif al_equal(name, "funcall"):
        return cons(1, -1)
    elif al_equal(name, "fx-"):
        return cons(1, 2)
    elif (al_equal(name, "xa-jit-sandbox") or al_equal(name, "xa-jit-sandbox-stats")):
        return cons(6, 6)
    elif al_equal(name, "xa-jit-sandbox-isolated"):
        return cons(6, 7)
    else:
        return cons(0, -1)

# Formats and raises a compile-time arity mismatch error from an `(min . max)` range and actual count.
def xa_arity_error(name, rng, argc):
    raise RuntimeError(("Arity mismatch: " + (name + (" expects " + (((str(head(rng)) + (" argument" if al_equal(head(rng), 1) else " arguments")) if al_equal(head(rng), tail(rng)) else (("at least " + (str(head(rng)) + (" argument" if al_equal(head(rng), 1) else " arguments"))) if (tail(rng) < 0) else (str(head(rng)) + (" to " + (str(tail(rng)) + " arguments"))))) + (", got " + str(argc)))))))

# Verifies an argument count satisfies an `(min . max)` range (negative max = unbounded), failing on mismatch.
def xa_arity_check(name, rng, argc):
    if ((argc >= head(rng)) and ((tail(rng) < 0) or (argc <= tail(rng)))):
        return True
    else:
        return xa_arity_error(name, rng, argc)

# Recognizes container base types eligible for `!T` affine uniqueness ownership and FBIP in-place updates.
def xa_type_fbip_base_p(s):
    return (
        al_equal(s, "strbuf") or
        (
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
    )

# Recognizes the five packed length-indexed vector constructors, whose element type is fixed by the kind
# itself so `(f64-vec N)` takes only the compile-time length.
def xa_vecn_packed_kind_p(s):
    return (
        al_equal(s, "f64-vec") or
        (
            al_equal(s, "i64-vec") or
            (al_equal(s, "f32-vec") or (al_equal(s, "i32-vec") or al_equal(s, "u8-vec")))
        )
    )

# Upper bound on a compile-time vector length index; it keeps `(vec T N)` lengths inside the fixnum range
# every static length computation (index bounds, descriptor strings) assumes.
def xa_vecn_max_len():
    return 1048576

# Tests whether `n` is a usable compile-time vector length literal (a non-negative fixnum within the budget).
def xa_vecn_len_ok_p(n):
    return (
        numberp(n) and
        (al_bool((f64p(n) is None)) and (al_bool((n >= 0)) and al_bool((n <= xa_vecn_max_len()))))
    )

# Element type term of a packed length-indexed vector kind (`f64`-valued vs `i64`-valued lanes).
def xa_vecn_packed_elem(kind):
    if (al_equal(kind, "f64-vec") or al_equal(kind, "f32-vec")):
        return "f64"
    else:
        return "i64"

# Runtime descriptor prefix of a length-indexed vector kind, the locked `xa-norm-type` contract shared with
# the AIR lowering and evaluator guards (`(f64-vec 16)` -> `"f64vn:16"`).
def xa_vecn_desc_pfx(kind):
    if al_equal(kind, "vec"):
        return "vecn:"
    elif al_equal(kind, "f64-vec"):
        return "f64vn:"
    elif al_equal(kind, "i64-vec"):
        return "i64vn:"
    elif al_equal(kind, "f32-vec"):
        return "f32vn:"
    elif al_equal(kind, "i32-vec"):
        return "i32vn:"
    else:
        return "u8vn:"

# Builds the runtime descriptor string of a length-indexed vector type.
def xa_vecn_desc(kind, n):
    return (xa_vecn_desc_pfx(kind) + str(n))

# Recovers the vector kind of a length-indexed runtime descriptor string, or `nil` for any other type code.
def xa_typ_vecn_kind(tp):
    if ((stringp(tp) is None) or (al_len(tp) < 6)):
        return None
    elif al_equal(al_sub(tp, 0, 5), "vecn:"):
        return "vec"
    elif al_equal(al_sub(tp, 0, 6), "f64vn:"):
        return "f64-vec"
    elif al_equal(al_sub(tp, 0, 6), "i64vn:"):
        return "i64-vec"
    elif al_equal(al_sub(tp, 0, 6), "f32vn:"):
        return "f32-vec"
    elif al_equal(al_sub(tp, 0, 6), "i32vn:"):
        return "i32-vec"
    elif al_equal(al_sub(tp, 0, 5), "u8vn:"):
        return "u8-vec"
    else:
        return None

# Tests whether a runtime descriptor string is length-indexed.
def xa_typ_is_vecn_p(tp):
    return al_bool((not (xa_typ_vecn_kind(tp) is None)))

# Parses the declared length out of a length-indexed runtime descriptor string.
def xa_typ_vecn_len(tp):
    k = xa_typ_vecn_kind(tp)
    if (k is None):
        return None
    else:
        return xa_parse_uint_str(al_sub(tp, al_len(xa_vecn_desc_pfx(k)), al_len(tp)), 0, 0)

# Recognizes the generic-unifier term of a length-indexed vector, `("vn" kind elem N)`.
def xa_gtyp_vn_p(tp):
    return (pairp(tp) and al_equal(head(tp), "vn"))

# Constructs the generic-unifier term of a length-indexed vector type.
def xa_gtyp_mk_vn(kind, elem, n):
    return ["vn", kind, elem, n]

# Constructs a length-indexed vector term keeping the `'inf` marker of an INFERRED length (a `*-make`
# call), which constant-index bounds rejection must not treat as a programmer-declared length.
def xa_gtyp_mk_vn_k(kind, elem, n, inf):
    if (inf is None):
        return ["vn", kind, elem, n]
    else:
        return ["vn", kind, elem, n, inf]

# Tests whether a length-indexed vector term's length was inferred from a constructor rather than declared.
def xa_gtyp_vn_inferred_p(tp):
    return al_bool((not (xa_nth_safe(4, tp) is None)))

# Predicate testing whether a type symbol or string carries the `!` uniqueness-ownership prefix.
def xa_type_is_unique_p(typ):
    if (symbolp(typ) or stringp(typ)):
        s = (typ if stringp(typ) else str(typ))
        return (al_bool((al_len(s) > 0)) and al_equal(al_at(s, 0), 33))
    elif (pairp(typ) and symbolp(head(typ))):
        s = str(head(typ))
        return (al_bool((al_len(s) > 0)) and al_equal(al_at(s, 0), 33))
    else:
        return None

# Recognizes a length-indexed vector type expression (`(vec T N)`, `(!vec T N)`, `(f64-vec N)`, `(!u8-vec N)`),
# returning `(kind elem-raw raw-N)` with the length argument still unvalidated, else `nil`.
def xa_vecn_parse(typ):
    if ((pairp(typ) is None) or (symbolp(head(typ)) is None) or (xa_proper_list_p(typ) is None)):
        return None
    else:
        raw = string_downcase(str(head(typ)))
        kind = (al_sub(raw, 1, al_len(raw)) if ((al_len(raw) > 1) and al_equal(al_at(raw, 0), 33)) else raw)
        args = tail(typ)
        argc = xa_list_len(args)
        if (al_equal(kind, "vec") and al_equal(argc, 2) and al_truthy(xa_vecn_int_lit_p(nth(1, args)))):
            return [kind, nth(0, args), nth(1, args)]
        elif (al_truthy(xa_vecn_packed_kind_p(kind)) and
            al_equal(argc, 1) and
            al_truthy(xa_vecn_int_lit_p(nth(0, args)))):
            return [kind, None, nth(0, args)]
        else:
            return None

# Tests whether a type argument is an integer literal, the only shape that turns `(vec T x)` into a
# length-indexed vector instead of the historical wrong-arity diagnostic.
def xa_vecn_int_lit_p(n):
    return (numberp(n) and al_bool((f64p(n) is None)))

# Validates the length argument of a parsed length-indexed vector type, raising a compile-time error for a
# negative or over-budget `N`.
def xa_vecn_check_len(pr, typ):
    n = nth(2, pr)
    if al_truthy(xa_vecn_len_ok_p(n)):
        return n
    else:
        raise RuntimeError(("Type error: " + (nth(0, pr) + (" length must be a non-negative integer literal <= 1048576, got " + str(nth(2, pr))))))

# Strips the `!` prefix and enforces that only FBIP-capable container types carry uniqueness annotations.
def xa_type_unique_base(typ):
    if (symbolp(typ) or stringp(typ)):
        s = (typ if stringp(typ) else str(typ))
        base = (string_downcase(al_sub(s, 1, al_len(s))) if (al_len(s) > 1) else "")
        if al_truthy(xa_type_fbip_base_p(base)):
            return base
        else:
            raise RuntimeError("Uniqueness annotation ! only supported on vec/map/i64-vec/f64-vec/f32-vec/i32-vec/u8-vec")
    elif (pairp(typ) and symbolp(head(typ))):
        if (xa_proper_list_p(typ) is None):
            raise RuntimeError(("Type error: invalid unique parameterized type " + str(typ)))
        else:
            s = str(head(typ))
            base = (string_downcase(al_sub(s, 1, al_len(s))) if (al_len(s) > 1) else "")
            argc = xa_list_len(tail(typ))
            if al_equal(base, "vec"):
                if al_equal(argc, 1):
                    return "vec"
                elif (al_equal(argc, 2) and (not (xa_vecn_parse(typ) is None))):
                    return "vec"
                else:
                    raise RuntimeError(("Type error: Type !vec expects 1 type argument, got " + str(argc)))
            elif al_equal(base, "map"):
                if al_equal(argc, 2):
                    return "map"
                else:
                    raise RuntimeError(("Type error: Type !map expects 2 type arguments, got " + str(argc)))
            elif (al_truthy(xa_vecn_packed_kind_p(base)) and
                al_equal(argc, 1) and
                (not (xa_vecn_parse(typ) is None))):
                return base
            else:
                raise RuntimeError(("Uniqueness annotation ! parameterized form only supported on (!vec T), (!vec T N), (!map K V) and (!f64-vec N), got " + s))
    else:
        raise RuntimeError("Uniqueness annotation ! only supported on vec/map/i64-vec/f64-vec/f32-vec/i32-vec/u8-vec")

# Recognizes built-in parameterized type constructors (`vec`, `list`, `pvec`, `map`, `pair`, `values`, `fn`, `struct`, `?`, `tuple`, `future`, `pid`, `or`).
def xa_builtin_type_ctor_p(s):
    return (
        al_equal(s, "vec") or
        (
            al_equal(s, "list") or
            (
                al_equal(s, "pvec") or
                (
                    al_equal(s, "map") or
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

# Recognizes the Wave-T11 numeric type names `num` / `number`. They are ordinary built-in types that any
# declaration may still shadow (a pre-existing `(trait (Num a) ...)` or `(type num i64)` keeps working), so
# they stay out of the reserved-name list and are recognized as atomic type arguments here instead.
def xa_numeric_type_name_p(s):
    return (al_equal(s, "num") or al_equal(s, "number"))

# Recognizes reserved built-in type names so generic declarations reject them as type parameter names.
def xa_builtin_type_name_p(s):
    return xa_str_in(s, "any", "t", "nil", "_", "i64", "int", "fixnum", "f64", "float", "bool", "boolean", "str", "string", "sym", "symbol", "slice", "strbuf", "f64-vec", "i64-vec", "f32-vec", "i32-vec", "u8-vec", "vec", "vector", "pvec", "map", "pid", "pair", "list", "fn", "function", "values", "struct", "data", "type", "module", "import", "?", "tuple", "future", "or")

# True for the two Wave-T11 numeric-tower spellings. They name the `num` primitive in every signature, but a
# user program may still declare a `Num` struct, ADT, alias or trait that shadows them, so they are kept out
# of `xa-builtin-type-name-p`, which is what guards declaration names.
def xa_num_prim_name_p(s):
    return (al_equal(s, "num") or al_equal(s, "number"))

# True for every name a type annotation resolves to a primitive: the builtin type names plus `num` and
# `number`. This is the predicate a type-parameter name is rejected against, so `(trait (Ord num) ...)`,
# `(def (pick (num Ord)) ...)` and `(impl ((num Show)) ...)` are refused exactly as `alien-eval` and
# `alien-verify` refuse them.
def xa_prim_type_name_p(s):
    return al_or(xa_builtin_type_name_p(s), lambda: xa_num_prim_name_p(s))

# True when the program declares a struct, ADT or type alias named `s`. The normalizer is handed two shapes
# of declaration table: the `__typ_decl:` map macro expansion builds, and the `struct:` / `data:` /
# ` ?typmeta:` keys of the struct-type table the later passes carry. Only `num` and `number` ever need this
# question asked, so both shapes are consulted rather than threading a flag through every caller.
def xa_tdecl_any_p(s, stbl):
    return (
        al_bool((not (stbl is None))) and
        (
            al_bool((not (xa_avl_get(("__typ_decl:" + s), stbl) is None))) or
            (
                al_bool((not (xa_sb_get_val((" ?typmeta:" + s), stbl) is None))) or
                (
                    al_bool((not (xa_sb_has_p(("data:" + s), stbl) is None))) or
                    al_bool((not (xa_sb_has_p(("struct:" + s), stbl) is None)))
                )
            )
        )
    )

# True when `s` names a primitive *here*: as `xa-prim-type-name-p`, except that a `num` or `number` the
# program declares a struct, ADT or alias for resolves to that declaration instead. Recognition sites ask
# this one so a user `(struct Num (v i64))` shadows the primitive cleanly.
def xa_prim_type_name_in_p(s, stbl, isstypes):
    return al_or(
        xa_builtin_type_name_p(s),
        lambda: (
            (
                al_bool((xa_lookup_tdecl_info(s, stbl, isstypes) is None)) and
                al_bool((xa_tdecl_any_p(s, stbl) is None))
            )
            if al_truthy(xa_num_prim_name_p(s))
            else None
        )
    )

# Tail-recursive scan locating the final `/` in a qualified name to separate module prefix from local name.
def xa_split_mod_prefix_loop(s: str, i: int, last: int) -> XaCompAnaStrPair:
    if (i >= al_len(s)):
        if (last < 0):
            return cons("", s)
        else:
            return cons(al_sub(s, 0, (last + 1)), al_sub(s, (last + 1), al_len(s)))
    else:
        return xa_split_mod_prefix_loop(s, (i + 1), (i if al_equal(al_at(s, i), 47) else last))

# Splits a qualified name into `(mod-prefix-with-slash . base-name)` so generated helpers preserve module scope.
def xa_split_mod_prefix(s: str) -> XaCompAnaStrPair:
    return xa_split_mod_prefix_loop(s, 0, -1)

# Builds an AVL membership set from a list of strings for O(log n) type-parameter and name lookups.
def xa_str_list_to_avl(xs, acc):
    if (xs is None):
        return acc
    else:
        return xa_str_list_to_avl(tail(xs), xa_avl_put(head(xs), True, acc))

# Tail-recursively checks that a list is nil-terminated (rejecting improper dotted lists).
def xa_proper_list_p(xs):
    if (xs is None):
        return True
    elif pairp(xs):
        return xa_proper_list_p(tail(xs))
    else:
        return None

# Validates generic type parameters on `struct`/`data` headers, rejecting non-symbols, `!`, `/`, builtins, and dups.
def xa_parse_tparams_loop(ps, nstr, seen, acc):
    if (ps is None):
        return reverse(acc)
    else:
        p = head(ps)
        if (symbolp(p) is None):
            raise RuntimeError(("Type error: invalid type parameter " + (str(p) + (" in " + nstr))))
        else:
            raw = str(p)
            low = string_downcase(raw)
            if (al_equal(al_len(raw), 0) or
                al_equal(al_at(raw, 0), 33) or
                (string_find(raw, "/", 0) >= 0) or
                al_truthy(xa_prim_type_name_p(low))):
                raise RuntimeError(("Type error: invalid type parameter " + (raw + (" in " + nstr))))
            elif (not (xa_sb_has_p(low, seen) is None)):
                raise RuntimeError(("Type error: duplicate type parameter " + (low + (" in " + nstr))))
            else:
                return xa_parse_tparams_loop(tail(ps), nstr, xa_avl_put(low, True, seen), cons(low, acc))

# Validates the parameters of a `struct`/`data`/`type` header in declaration order, accepting generic type
# parameters and `!e` effect parameters (kept with their `!` prefix) while rejecting `/`-qualified names,
# builtin type names, concrete capabilities such as `!io` as binders, and duplicates in either namespace.
def xa_parse_tparams_ord_loop(ps, nstr, seen_tp, seen_eff, acc):
    if (ps is None):
        return reverse(acc)
    else:
        p = head(ps)
        if (symbolp(p) is None):
            raise RuntimeError(("Type error: invalid type parameter " + (str(p) + (" in " + nstr))))
        else:
            raw = str(p)
            low = string_downcase(raw)
            if (al_equal(al_len(raw), 0) or (string_find(raw, "/", 0) >= 0)):
                raise RuntimeError(("Type error: invalid type parameter " + (raw + (" in " + nstr))))
            elif al_equal(al_at(raw, 0), 33):
                ename = (al_sub(low, 1, al_len(low)) if (al_len(low) > 1) else "")
                if (al_equal(al_len(ename), 0) or
                    al_equal(ename, "pure") or
                    al_equal(ename, "unique") or
                    al_truthy(xa_cap_name_valid_p(ename)) or
                    al_truthy(xa_type_fbip_base_p(ename))):
                    raise RuntimeError(("Type error: invalid effect parameter " + (raw + (" in " + nstr))))
                elif (not (xa_sb_has_p(ename, seen_eff) is None)):
                    raise RuntimeError(("Type error: duplicate effect parameter " + (raw + (" in " + nstr))))
                else:
                    return xa_parse_tparams_ord_loop(tail(ps), nstr, seen_tp, xa_avl_put(ename, True, seen_eff), cons(low, acc))
            elif al_truthy(xa_prim_type_name_p(low)):
                raise RuntimeError(("Type error: invalid type parameter " + (raw + (" in " + nstr))))
            elif (not (xa_sb_has_p(low, seen_tp) is None)):
                raise RuntimeError(("Type error: duplicate type parameter " + (low + (" in " + nstr))))
            else:
                return xa_parse_tparams_ord_loop(tail(ps), nstr, xa_avl_put(low, True, seen_tp), seen_eff, cons(low, acc))

# Keeps only the generic type parameters of an ordered header parameter list.
def xa_hdr_tparams_only(ps, acc):
    if (ps is None):
        return reverse(acc)
    elif al_equal(al_at(head(ps), 0), 33):
        return xa_hdr_tparams_only(tail(ps), acc)
    else:
        return xa_hdr_tparams_only(tail(ps), cons(head(ps), acc))

# Keeps only the effect parameters of an ordered header parameter list, without their `!` prefix.
def xa_hdr_effparams_only(ps, acc):
    if (ps is None):
        return reverse(acc)
    elif al_equal(al_at(head(ps), 0), 33):
        return xa_hdr_effparams_only(tail(ps), cons(al_sub(head(ps), 1, al_len(head(ps))), acc))
    else:
        return xa_hdr_effparams_only(tail(ps), acc)

# Parses a plain or generic `(Name T1 ... !e ...)` type header into
# `(name arity ordered-params effparams)`; `ordered-params` keeps declaration order with effect parameters
# marked by their `!` prefix, so arity checks and positional type-argument binding stay uniform.
def xa_parse_type_hdr(hdr, errpfx):
    if symbolp(hdr):
        return [string_downcase(str(hdr)), 0, None, None]
    elif (pairp(hdr) and al_truthy(xa_proper_list_p(hdr)) and symbolp(head(hdr))):
        nstr = string_downcase(str(head(hdr)))
        if (pairp(tail(hdr)) is None):
            raise RuntimeError(("Type error: generic " + (nstr + " expects at least 1 type parameter")))
        else:
            tps = xa_parse_tparams_ord_loop(tail(hdr), nstr, None, None, None)
            return [nstr, xa_list_len(tps), tps, xa_hdr_effparams_only(tps, None)]
    else:
        raise RuntimeError((errpfx + ": expected type name"))

# Tests whether a `(a Trait1 Trait2)` constraint list names only plain trait symbols.
def xa_tr_cnames_ok_p(xs):
    if (xs is None):
        return True
    elif (pairp(xs) is None):
        return None
    elif (symbolp(head(xs)) and
        (al_bool((head(xs) is None)) is None) and
        (xa_sym_bang_p(head(xs)) is None)):
        return xa_tr_cnames_ok_p(tail(xs))
    else:
        return None

# Unwraps a trait-constrained header parameter `(a Ord)` to its bare type-parameter symbol so every
# existing header consumer keeps seeing a plain parameter list; plain parameters pass through.
def xa_tr_hdr_param_sym(p, nstr):
    if (pairp(p) is None):
        return p
    elif (al_truthy(xa_proper_list_p(p)) and
        symbolp(head(p)) and
        (al_bool((head(p) is None)) is None) and
        (xa_sym_bang_p(head(p)) is None) and
        pairp(tail(p)) and
        al_truthy(xa_tr_cnames_ok_p(tail(p)))):
        return head(p)
    else:
        raise RuntimeError(("Type error: invalid type parameter " + (format_sexp(p) + (" in " + nstr))))

# Validates generic type parameters and `!e` effect parameters on a `def`/`defun` header, separating them into `(tparams effparams)`.
def xa_parse_fn_tparams_loop(ps, nstr, seen_tp, seen_eff, tp_acc, eff_acc):
    if (ps is None):
        return [reverse(tp_acc), reverse(eff_acc)]
    else:
        p = xa_tr_hdr_param_sym(head(ps), nstr)
        if (symbolp(p) is None):
            raise RuntimeError(("Type error: invalid type parameter " + (str(p) + (" in " + nstr))))
        else:
            raw = str(p)
            low = string_downcase(raw)
            if (al_equal(al_len(raw), 0) or (string_find(raw, "/", 0) >= 0)):
                raise RuntimeError(("Type error: invalid type parameter " + (raw + (" in " + nstr))))
            elif al_equal(al_at(raw, 0), 33):
                ename = (al_sub(low, 1, al_len(low)) if (al_len(low) > 1) else "")
                if (al_equal(al_len(ename), 0) or
                    al_equal(ename, "pure") or
                    al_equal(ename, "unique") or
                    al_truthy(xa_cap_name_valid_p(ename)) or
                    al_truthy(xa_type_fbip_base_p(ename))):
                    raise RuntimeError(("Type error: invalid effect parameter " + (raw + (" in " + nstr))))
                elif (not (xa_sb_has_p(ename, seen_eff) is None)):
                    raise RuntimeError(("Type error: duplicate effect parameter " + (raw + (" in " + nstr))))
                else:
                    return xa_parse_fn_tparams_loop(tail(ps), nstr, seen_tp, xa_avl_put(ename, True, seen_eff), tp_acc, cons(ename, eff_acc))
            elif al_truthy(xa_prim_type_name_p(low)):
                raise RuntimeError(("Type error: invalid type parameter " + (raw + (" in " + nstr))))
            elif (not (xa_sb_has_p(low, seen_tp) is None)):
                raise RuntimeError(("Type error: duplicate type parameter " + (low + (" in " + nstr))))
            else:
                return xa_parse_fn_tparams_loop(tail(ps), nstr, xa_avl_put(low, True, seen_tp), seen_eff, cons(low, tp_acc), eff_acc)

# Parses a plain or generic `(Name T1 ... !e ...)` function header into `(name ntparams tparams effparams)`.
def xa_parse_fn_hdr(hdr, errpfx):
    if symbolp(hdr):
        return [string_downcase(str(hdr)), 0, None, None]
    elif (pairp(hdr) and al_truthy(xa_proper_list_p(hdr)) and symbolp(head(hdr))):
        nstr = string_downcase(str(head(hdr)))
        if (pairp(tail(hdr)) is None):
            raise RuntimeError(("Type error: generic " + (nstr + " expects at least 1 type parameter")))
        else:
            res = xa_parse_fn_tparams_loop(tail(hdr), nstr, None, None, None, None)
            tps = nth(0, res)
            eps = nth(1, res)
            return [nstr, xa_list_len(tps), tps, eps]
    else:
        raise RuntimeError((errpfx + ": expected function name"))

# Checks whether every element of an effect-spec list `(!c1 !e1 ...)` is a syntactically valid capability or effect var.
def xa_fn_eff_list_syntax_p(xs):
    if (xs is None):
        return True
    elif (pairp(xs) is None):
        return None
    elif symbolp(head(xs)):
        raw = str(head(xs))
        low = (string_downcase(al_sub(raw, 1, al_len(raw))) if (al_len(raw) > 1) else "")
        if ((al_len(raw) > 1) and
            al_equal(al_at(raw, 0), 33) and
            (string_find(raw, "/", 0) < 0) and
            (not al_equal(low, "pure")) and
            (al_truthy(xa_cap_name_valid_p(low)) or (xa_type_fbip_base_p(low) is None))):
            return xa_fn_eff_list_syntax_p(tail(xs))
        else:
            return None
    else:
        return None

# Classifies a bare `!x` symbol appearing in type position: `'cap` for a concrete capability or `!pure`,
# the lowercase variable name for an effect variable, and `nil` for a uniqueness annotation (`!vec`,
# `!map`, `!f64-vec`, ...) or anything that is not an effect token at all.
def xa_eff_token_name(x):
    if (symbolp(x) is None):
        return None
    else:
        raw = str(x)
        if ((al_len(raw) < 2) or (al_equal(al_at(raw, 0), 33) is None) or (string_find(raw, "/", 0) >= 0)):
            return None
        else:
            low = string_downcase(al_sub(raw, 1, al_len(raw)))
            if al_equal(low, "pure"):
                return sym("cap")
            elif al_truthy(xa_cap_name_valid_p(low)):
                return sym("cap")
            elif al_truthy(xa_type_fbip_base_p(low)):
                return None
            else:
                return low

# Predicate testing syntactic validity of a `(fn (A ...) R eff)` effect argument (`()`, `!pure`, `!cap`, `!e`, or `(!c ...)`).
def xa_fn_eff_syntax_p(eff):
    if (eff is None):
        return True
    elif symbolp(eff):
        raw = str(eff)
        low = (string_downcase(al_sub(raw, 1, al_len(raw))) if (al_len(raw) > 1) else "")
        return (
            (
                (
                    (
                        True
                        if al_equal(low, "pure")
                        else al_or(xa_cap_name_valid_p(low), lambda: al_bool((xa_type_fbip_base_p(low) is None)))
                    )
                    if (string_find(raw, "/", 0) < 0)
                    else None
                )
                if al_equal(al_at(raw, 0), 33)
                else None
            )
            if (al_len(raw) > 1)
            else None
        )
    elif (pairp(eff) and al_truthy(xa_proper_list_p(eff))):
        return xa_fn_eff_list_syntax_p(eff)
    else:
        return None

# Parses a non-empty list of `!cap`/`!e` items inside `(fn (A ...) R (!c ...))` into `("eff" mask evars)`.
def xa_parse_fn_type_eff_list(xs, effset, check_scope, mask, seen, evs):
    if (xs is None):
        return ["eff", mask, reverse(evs)]
    else:
        it = head(xs)
        if (symbolp(it) is None):
            raise RuntimeError(("Type error: invalid fn effect specifier " + str(it)))
        else:
            raw = str(it)
            if ((al_len(raw) < 2) or (not al_equal(al_at(raw, 0), 33)) or (string_find(raw, "/", 0) >= 0)):
                raise RuntimeError(("Type error: invalid fn effect specifier " + raw))
            else:
                low = string_downcase(al_sub(raw, 1, al_len(raw)))
                if al_equal(low, "pure"):
                    raise RuntimeError("Type error: !pure cannot be combined inside an effect list")
                elif al_truthy(xa_cap_name_valid_p(low)):
                    return xa_parse_fn_type_eff_list(tail(xs), effset, check_scope, (mask | xa_cap_one_mask(low)), seen, evs)
                elif al_truthy(xa_type_fbip_base_p(low)):
                    raise RuntimeError(("Type error: invalid fn effect specifier " + raw))
                elif (al_truthy(check_scope) and ((effset is None) or (xa_sb_has_p(low, effset) is None))):
                    raise RuntimeError(("Capability error: undeclared effect variable " + raw))
                elif al_truthy(xa_sb_has_p(low, seen)):
                    return xa_parse_fn_type_eff_list(tail(xs), effset, check_scope, mask, seen, evs)
                else:
                    return xa_parse_fn_type_eff_list(tail(xs), effset, check_scope, mask, xa_avl_put(low, True, seen), cons(low, evs))

# Parses and validates the optional 3rd effect argument of `(fn (A ...) R eff)` into `("eff" mask evars)`.
def xa_parse_fn_type_eff(eff, effset, check_scope):
    if (eff is None):
        return ["eff", 0, None]
    elif symbolp(eff):
        raw = str(eff)
        if ((al_len(raw) < 2) or (not al_equal(al_at(raw, 0), 33)) or (string_find(raw, "/", 0) >= 0)):
            raise RuntimeError(("Type error: invalid fn effect specifier " + raw))
        else:
            low = string_downcase(al_sub(raw, 1, al_len(raw)))
            if al_equal(low, "pure"):
                return ["eff", 0, None]
            elif al_truthy(xa_cap_name_valid_p(low)):
                return ["eff", xa_cap_one_mask(low), None]
            elif al_truthy(xa_type_fbip_base_p(low)):
                raise RuntimeError(("Type error: invalid fn effect specifier " + raw))
            elif (al_truthy(check_scope) and ((effset is None) or (xa_sb_has_p(low, effset) is None))):
                raise RuntimeError(("Capability error: undeclared effect variable " + raw))
            else:
                return ["eff", 0, [low]]
    elif (pairp(eff) and al_truthy(xa_proper_list_p(eff))):
        return xa_parse_fn_type_eff_list(eff, effset, check_scope, 0, None, None)
    else:
        raise RuntimeError(("Type error: invalid fn effect specifier " + str(eff)))

# Queries declared type existence and generic arity from either the typechecker's `stypes` or macro AVL table.
def xa_lookup_tdecl_info(nm, stbl, isstypes):
    if (stbl is None):
        return None
    elif al_truthy(isstypes):
        tm = xa_sb_get_val((" ?typmeta:" + nm), stbl)
        if (not (tm is None)):
            return [True, head(tm)]
        elif al_truthy(xa_sb_has_p(("data:" + nm), stbl)):
            return [True, 0]
        elif al_truthy(xa_sb_has_p(("struct:" + nm), stbl)):
            return [True, 0]
        else:
            return None
    else:
        th = xa_avl_get(("__typ_decl:" + nm), stbl)
        if (al_bool((th is None)) is None):
            return [True, nth(1, tail(th))]
        else:
            return None

# Non-nil members of a closed union's member list, in order. A `nil` member spells nullability, so
# `(or nil T ...)` is exactly `(? (or T ...))`; only the other members are type arguments.
def xa_or_nonnil_args(xs, acc):
    if (pairp(xs) is None):
        return reverse(acc)
    elif (head(xs) is None):
        return xa_or_nonnil_args(tail(xs), acc)
    else:
        return xa_or_nonnil_args(tail(xs), cons(head(xs), acc))

# Maps every `nil` member of a closed union's member list to the `"nil"` type the canonicalizer hoists into
# the surrounding `(? ...)`, so a raw `(or nil T)` infers as `(? T)` instead of being poisoned to `any`.
def xa_or_nil_members_as_type(xs, acc):
    if (pairp(xs) is None):
        return reverse(acc)
    elif (head(xs) is None):
        return xa_or_nil_members_as_type(tail(xs), cons("nil", acc))
    else:
        return xa_or_nil_members_as_type(tail(xs), cons(head(xs), acc))

# Checks whether a name appears in the module-wide set of declared generic type parameter names.
def xa_all_tparams_has_p(low, stbl, isstypes):
    if (stbl is None):
        return None
    elif al_truthy(isstypes):
        hit = xa_sb_get(" ?all_tparams", stbl)
        if (hit is None):
            return None
        else:
            return al_bool((not (xa_sb_has_p(low, tail(hit)) is None)))
    else:
        hit = xa_avl_get("__all_tparams", stbl)
        if (hit is None):
            return None
        else:
            return al_bool((not (xa_sb_has_p(low, tail(hit)) is None)))

# Pushes type arguments onto an explicit validation worklist tagged with `intarg` context.
def xa_push_targs_tag(xs, tag, stk):
    if (xs is None):
        return stk
    else:
        return xa_push_targs_tag(tail(xs), tag, cons(cons(head(xs), tag), stk))

# Explicit-stack walk checking whether an expression contains an unquoted reference to `result`.
def xa_ret_mentions_result_loop(stk):
    if (stk is None):
        return None
    else:
        expr = head(stk)
        rem = tail(stk)
        if symbolp(expr):
            if al_equal(string_downcase(str(expr)), "result"):
                return True
            else:
                return xa_ret_mentions_result_loop(rem)
        elif pairp(expr):
            hd = head(expr)
            if (symbolp(hd) and
                (al_equal(string_downcase(str(hd)), "quote") or al_equal(str(hd), "__xa_vec_lit"))):
                return xa_ret_mentions_result_loop(rem)
            else:
                return xa_ret_mentions_result_loop(cons(head(expr), cons(tail(expr), rem)))
        else:
            return xa_ret_mentions_result_loop(rem)

# Detects whether a return-annotation subform mentions `result`, distinguishing refinement predicates from type args.
def xa_ret_mentions_result_p(expr):
    return xa_ret_mentions_result_loop([expr])

# Recognizes the list spelling of an effect type argument, `(!io !actors)`, so an effect-parameterized struct,
# ADT or alias takes several effects where a bare `!io` token supplies one; `(!vec i64)` stays a uniqueness
# annotation because its head is an FBIP base, not a capability or effect variable.
def xa_eff_list_targ_p(expr):
    return (
        (
            (xa_fn_eff_list_syntax_p(expr) if symbolp(head(expr)) else None)
            if al_truthy(xa_proper_list_p(expr))
            else None
        )
        if pairp(expr)
        else None
    )

# Explicit-stack predicate verifying syntactic well-formedness and arity of a gradual/generic type expression.
def xa_is_type_expr_loop(stk, stbl, isstypes, tpset, allow_alltp, strict):
    if (stk is None):
        return True
    else:
        expr = head(head(stk))
        intarg = tail(head(stk))
        rem = tail(stk)
        if symbolp(expr):
            s = string_downcase(str(expr))
            if ((al_len(s) > 1) and al_equal(al_at(s, 0), 33)):
                if (not (xa_eff_token_name(expr) is None)):
                    return xa_is_type_expr_loop(rem, stbl, isstypes, tpset, allow_alltp, strict)
                elif ((intarg is None) and al_truthy(xa_type_fbip_base_p(al_sub(s, 1, al_len(s))))):
                    return xa_is_type_expr_loop(rem, stbl, isstypes, tpset, allow_alltp, strict)
                else:
                    return None
            elif al_truthy(xa_prim_type_name_in_p(s, stbl, isstypes)):
                if (al_equal(s, "values") or
                    al_equal(s, "struct") or
                    al_equal(s, "data") or
                    al_equal(s, "type") or
                    al_equal(s, "module") or
                    al_equal(s, "import") or
                    al_equal(s, "t") or
                    al_equal(s, "nil") or
                    al_equal(s, "_") or
                    al_equal(s, "?") or
                    al_equal(s, "or") or
                    al_equal(s, "tuple")):
                    return None
                else:
                    return xa_is_type_expr_loop(rem, stbl, isstypes, tpset, allow_alltp, strict)
            elif ((not (tpset is None)) and (not (xa_sb_has_p(s, tpset) is None))):
                return xa_is_type_expr_loop(rem, stbl, isstypes, tpset, allow_alltp, strict)
            elif (al_truthy(allow_alltp) and al_truthy(xa_all_tparams_has_p(s, stbl, isstypes))):
                return xa_is_type_expr_loop(rem, stbl, isstypes, tpset, allow_alltp, strict)
            else:
                td = xa_lookup_tdecl_info(s, stbl, isstypes)
                if (td is None):
                    if (al_truthy(strict) or al_truthy(intarg)):
                        return None
                    else:
                        return xa_is_type_expr_loop(rem, stbl, isstypes, tpset, allow_alltp, strict)
                elif (nth(1, td) > 0):
                    return None
                else:
                    return xa_is_type_expr_loop(rem, stbl, isstypes, tpset, allow_alltp, strict)
        elif (pairp(expr) and al_truthy(xa_proper_list_p(expr)) and symbolp(head(expr))):
            s = string_downcase(str(head(expr)))
            args = tail(expr)
            argc = xa_list_len(args)
            td = xa_lookup_tdecl_info(s, stbl, isstypes)
            if ((not (intarg is None)) and al_truthy(xa_eff_list_targ_p(expr))):
                return xa_is_type_expr_loop(rem, stbl, isstypes, tpset, allow_alltp, strict)
            elif ((not (td is None)) and (nth(1, td) > 0)):
                if al_equal(nth(1, td), argc):
                    return xa_is_type_expr_loop(xa_push_targs_tag(reverse(args), True, rem), stbl, isstypes, tpset, allow_alltp, strict)
                else:
                    return None
            elif (not (xa_vecn_parse(expr) is None)):
                pr = xa_vecn_parse(expr)
                if (xa_vecn_len_ok_p(nth(2, pr)) is None):
                    return None
                elif (al_equal(al_at(s, 0), 33) and (not (intarg is None))):
                    return None
                elif al_equal(nth(0, pr), "vec"):
                    return xa_is_type_expr_loop(cons(cons(nth(1, pr), True), rem), stbl, isstypes, tpset, allow_alltp, strict)
                else:
                    return xa_is_type_expr_loop(rem, stbl, isstypes, tpset, allow_alltp, strict)
            elif al_equal(s, "!vec"):
                if ((intarg is None) and al_equal(argc, 1)):
                    return xa_is_type_expr_loop(xa_push_targs_tag(reverse(args), True, rem), stbl, isstypes, tpset, allow_alltp, strict)
                else:
                    return None
            elif al_equal(s, "!map"):
                if ((intarg is None) and al_equal(argc, 2)):
                    return xa_is_type_expr_loop(xa_push_targs_tag(reverse(args), True, rem), stbl, isstypes, tpset, allow_alltp, strict)
                else:
                    return None
            elif al_truthy(xa_builtin_type_ctor_p(s)):
                if al_equal(s, "struct"):
                    if (al_equal(argc, 1) and symbolp(head(args))):
                        return xa_is_type_expr_loop(rem, stbl, isstypes, tpset, allow_alltp, strict)
                    else:
                        return None
                elif (al_equal(s, "vec") or
                    al_equal(s, "list") or
                    al_equal(s, "pvec") or
                    al_equal(s, "?") or
                    al_equal(s, "future") or
                    al_equal(s, "pid")):
                    if al_equal(argc, 1):
                        return xa_is_type_expr_loop(xa_push_targs_tag(reverse(args), True, rem), stbl, isstypes, tpset, allow_alltp, strict)
                    else:
                        return None
                elif al_equal(s, "or"):
                    nn = xa_or_nonnil_args(args, None)
                    if ((argc >= 2) and pairp(nn)):
                        return xa_is_type_expr_loop(xa_push_targs_tag(reverse(nn), True, rem), stbl, isstypes, tpset, allow_alltp, strict)
                    else:
                        return None
                elif (al_equal(s, "map") or al_equal(s, "pair")):
                    if al_equal(argc, 2):
                        return xa_is_type_expr_loop(xa_push_targs_tag(reverse(args), True, rem), stbl, isstypes, tpset, allow_alltp, strict)
                    else:
                        return None
                elif (al_equal(s, "values") or al_equal(s, "tuple")):
                    if (argc >= 1):
                        return xa_is_type_expr_loop(xa_push_targs_tag(reverse(args), True, rem), stbl, isstypes, tpset, allow_alltp, strict)
                    else:
                        return None
                elif ((al_equal(argc, 2) or (al_equal(argc, 3) and al_truthy(xa_fn_eff_syntax_p(nth(2, args))))) and
                    al_truthy(xa_proper_list_p(head(args)))):
                    return xa_is_type_expr_loop(xa_push_targs_tag(reverse(head(args)), True, cons(cons(nth(1, args), True), rem)), stbl, isstypes, tpset, allow_alltp, strict)
                else:
                    return None
            else:
                return None
        else:
            return None

# Validates a type expression, leaving a field provisional only in isolated XIF discovery.
def xa_norm_type_validate_loop(stk, stbl, isstypes, tpset, allow_alltp):
    return xa_norm_type_validate_core(stk, stbl, isstypes, tpset, allow_alltp, (
        al_bool((isstypes is None)) and
        al_bool((not (xa_avl_get("__xif_partial_fields", stbl) is None)))
    ), None)

# Explicit-stack validation; returns nil if a Phase-1 field refers to any unresolved external type argument. A nested
# `(values ...)` is rejected except in a `(fn (A ...) R)` return slot (tagged `'fnret`); it is only a return type.
def xa_norm_type_validate_core(stk, stbl, isstypes, tpset, allow_alltp, partial, pending):
    if (stk is None):
        return al_bool((pending is None))
    else:
        expr = head(head(stk))
        intarg = tail(head(stk))
        rem = tail(stk)
        if ((expr is None) or al_equal(expr, 0) or al_equal(expr, 1)):
            if al_truthy(intarg):
                raise RuntimeError(("Type error: invalid type argument " + str(expr)))
            else:
                return xa_norm_type_validate_core(rem, stbl, isstypes, tpset, allow_alltp, partial, pending)
        elif stringp(expr):
            if al_truthy(intarg):
                raise RuntimeError(("Type error: invalid type argument " + expr))
            else:
                return xa_norm_type_validate_core(rem, stbl, isstypes, tpset, allow_alltp, partial, pending)
        elif symbolp(expr):
            s = string_downcase(str(expr))
            if ((al_len(s) > 0) and al_equal(al_at(s, 0), 33)):
                if (not (xa_eff_token_name(expr) is None)):
                    return xa_norm_type_validate_core(rem, stbl, isstypes, tpset, allow_alltp, partial, pending)
                elif al_truthy(intarg):
                    raise RuntimeError("Type error: uniqueness annotation ! is only allowed at top level")
                else:
                    _ub = xa_type_unique_base(s)
                    return xa_norm_type_validate_core(rem, stbl, isstypes, tpset, allow_alltp, partial, pending)
            elif al_truthy(xa_prim_type_name_in_p(s, stbl, isstypes)):
                if al_equal(s, "?"):
                    raise RuntimeError("Type error: Type ? expects 1 type argument, got 0")
                elif al_equal(s, "or"):
                    raise RuntimeError("Type error: Type or expects at least 2 type arguments, got 0")
                elif al_equal(s, "tuple"):
                    raise RuntimeError("Type error: tuple expects at least 1 type argument")
                elif ((intarg is None) and al_equal(s, "values")):
                    raise RuntimeError("Type error: invalid type expression values")
                elif (al_equal(s, "values") or
                    al_equal(s, "struct") or
                    al_equal(s, "data") or
                    al_equal(s, "type") or
                    al_equal(s, "module") or
                    al_equal(s, "import") or
                    al_equal(s, "_")):
                    raise RuntimeError((("Type error: invalid type argument " if al_truthy(intarg) else "Type error: invalid type ") + s))
                elif (al_truthy(intarg) and (al_equal(s, "t") or al_equal(s, "nil"))):
                    raise RuntimeError(("Type error: invalid type argument " + s))
                else:
                    return xa_norm_type_validate_core(rem, stbl, isstypes, tpset, allow_alltp, partial, pending)
            elif (((not (tpset is None)) and (not (xa_sb_has_p(s, tpset) is None))) or
                (al_truthy(allow_alltp) and al_truthy(xa_all_tparams_has_p(s, stbl, isstypes)))):
                return xa_norm_type_validate_core(rem, stbl, isstypes, tpset, allow_alltp, partial, pending)
            else:
                td = xa_lookup_tdecl_info(s, stbl, isstypes)
                if ((not (td is None)) and (nth(1, td) > 0)):
                    raise RuntimeError(("Type error: Type " + (s + (" expects " + (str(nth(1, td)) + ((" type argument" if al_equal(nth(1, td), 1) else " type arguments") + ", got 0"))))))
                elif ((td is None) and al_truthy(intarg) and al_truthy(xa_numeric_type_name_p(s))):
                    return xa_norm_type_validate_core(rem, stbl, isstypes, tpset, allow_alltp, partial, pending)
                elif ((td is None) and al_truthy(intarg)):
                    if al_truthy(partial):
                        return xa_norm_type_validate_core(rem, stbl, isstypes, tpset, allow_alltp, partial, True)
                    else:
                        raise RuntimeError(("Type error: unknown type argument " + s))
                else:
                    return xa_norm_type_validate_core(rem, stbl, isstypes, tpset, allow_alltp, partial, pending)
        elif (pairp(expr) and al_truthy(xa_proper_list_p(expr)) and symbolp(head(expr))):
            hs = string_downcase(str(head(expr)))
            args = tail(expr)
            td = xa_lookup_tdecl_info(hs, stbl, isstypes)
            got = xa_list_len(args)
            if (not (xa_vecn_parse(expr) is None)):
                pr = xa_vecn_parse(expr)
                _n = xa_vecn_check_len(pr, expr)
                if (al_equal(al_at(hs, 0), 33) and (not (intarg is None))):
                    raise RuntimeError("Type error: uniqueness annotation ! is only allowed at top level")
                elif al_equal(nth(0, pr), "vec"):
                    return xa_norm_type_validate_core(cons(cons(nth(1, pr), True), rem), stbl, isstypes, tpset, allow_alltp, partial, pending)
                else:
                    return xa_norm_type_validate_core(rem, stbl, isstypes, tpset, allow_alltp, partial, pending)
            elif ((al_len(hs) > 0) and al_equal(al_at(hs, 0), 33)):
                if ((not (intarg is None)) and al_truthy(xa_eff_list_targ_p(expr))):
                    return xa_norm_type_validate_core(rem, stbl, isstypes, tpset, allow_alltp, partial, pending)
                elif al_truthy(intarg):
                    raise RuntimeError("Type error: uniqueness annotation ! is only allowed at top level")
                else:
                    _ub = xa_type_unique_base(expr)
                    return xa_norm_type_validate_core(xa_push_targs_tag(reverse(args), True, rem), stbl, isstypes, tpset, allow_alltp, partial, pending)
            elif ((not (td is None)) and (nth(1, td) > 0)):
                want = nth(1, td)
                if (not al_equal(want, got)):
                    raise RuntimeError(("Type error: Type " + (hs + (" expects " + (str(want) + ((" type argument, got " if al_equal(want, 1) else " type arguments, got ") + str(got)))))))
                else:
                    return xa_norm_type_validate_core(xa_push_targs_tag(reverse(args), True, rem), stbl, isstypes, tpset, allow_alltp, partial, pending)
            elif al_truthy(xa_builtin_type_ctor_p(hs)):
                if al_equal(hs, "struct"):
                    if ((not al_equal(got, 1)) or (symbolp(head(args)) is None)):
                        raise RuntimeError("Type error: invalid struct type specifier")
                    else:
                        return xa_norm_type_validate_core(rem, stbl, isstypes, tpset, allow_alltp, partial, pending)
                elif (al_equal(hs, "vec") or
                    al_equal(hs, "list") or
                    al_equal(hs, "pvec") or
                    al_equal(hs, "?") or
                    al_equal(hs, "future") or
                    al_equal(hs, "pid")):
                    if (not al_equal(got, 1)):
                        raise RuntimeError(("Type error: Type " + (hs + (" expects 1 type argument, got " + str(got)))))
                    else:
                        return xa_norm_type_validate_core(xa_push_targs_tag(reverse(args), True, rem), stbl, isstypes, tpset, allow_alltp, partial, pending)
                elif al_equal(hs, "or"):
                    nn = xa_or_nonnil_args(args, None)
                    if (got < 2):
                        raise RuntimeError(("Type error: Type or expects at least 2 type arguments, got " + str(got)))
                    elif (nn is None):
                        raise RuntimeError("Type error: union type or cannot contain only nil")
                    else:
                        return xa_norm_type_validate_core(xa_push_targs_tag(reverse(nn), True, rem), stbl, isstypes, tpset, allow_alltp, partial, pending)
                elif (al_equal(hs, "map") or al_equal(hs, "pair")):
                    if (not al_equal(got, 2)):
                        raise RuntimeError(("Type error: Type " + (hs + (" expects 2 type arguments, got " + str(got)))))
                    else:
                        return xa_norm_type_validate_core(xa_push_targs_tag(reverse(args), True, rem), stbl, isstypes, tpset, allow_alltp, partial, pending)
                elif al_equal(hs, "values"):
                    if (got < 1):
                        raise RuntimeError("Type error: Type values expects at least 1 type argument, got 0")
                    elif (al_truthy(intarg) and (not al_eq(intarg, sym("fnret")))):
                        raise RuntimeError(("Type error: (values ...) is only allowed as a return type, got " + format_sexp(expr)))
                    else:
                        return xa_norm_type_validate_core(xa_push_targs_tag(reverse(args), True, rem), stbl, isstypes, tpset, allow_alltp, partial, pending)
                elif al_equal(hs, "tuple"):
                    if (got < 1):
                        raise RuntimeError("Type error: tuple expects at least 1 type argument")
                    else:
                        return xa_norm_type_validate_core(xa_push_targs_tag(reverse(args), True, rem), stbl, isstypes, tpset, allow_alltp, partial, pending)
                elif al_equal(hs, "fn"):
                    if (((not al_equal(got, 2)) and (not al_equal(got, 3))) or (xa_proper_list_p(head(args)) is None)):
                        raise RuntimeError("Type error: invalid fn type specifier")
                    else:
                        _eff = (xa_parse_fn_type_eff(nth(2, args), None, None) if al_equal(got, 3) else None)
                        return xa_norm_type_validate_core(xa_push_targs_tag(reverse(head(args)), True, cons(cons(nth(1, args), sym("fnret")), rem)), stbl, isstypes, tpset, allow_alltp, partial, pending)
                else:
                    raise RuntimeError(("Type error: invalid type expression " + str(expr)))
            elif (td is None):
                if al_truthy(xa_prim_type_name_p(hs)):
                    raise RuntimeError(("Type error: Type " + (hs + (" expects 0 type arguments, got " + str(got)))))
                elif al_truthy(partial):
                    return xa_norm_type_validate_core(xa_push_targs_tag(reverse(args), True, rem), stbl, isstypes, tpset, allow_alltp, partial, True)
                else:
                    raise RuntimeError(("Type error: unknown parameterized type " + hs))
            else:
                want = nth(1, td)
                if (not al_equal(want, got)):
                    raise RuntimeError(("Type error: Type " + (hs + (" expects " + (str(want) + ((" type argument, got " if al_equal(want, 1) else " type arguments, got ") + str(got)))))))
                else:
                    return xa_norm_type_validate_core(xa_push_targs_tag(reverse(args), True, rem), stbl, isstypes, tpset, allow_alltp, partial, pending)
        else:
            raise RuntimeError(("Type error: invalid type expression " + str(expr)))

# Validates a surface type expression against declared types and normalizes it to internal gradual-type form.
def xa_norm_type_val_in(typ, stbl, isstypes, tpset, allow_alltp):
    _v = xa_norm_type_validate_loop([cons(typ, None)], stbl, isstypes, tpset, allow_alltp)
    return xa_norm_type_in(typ, stbl, isstypes, tpset, allow_alltp)

# Peels one or more `(? ...)` nullable wrappers and normalizes the inner type to its runtime guard code.
def xa_norm_opt_type_in(inner, stbl, isstypes, tpset, allow_alltp):
    if (pairp(inner) and
        symbolp(head(inner)) and
        al_equal(string_downcase(str(head(inner))), "?") and
        pairp(tail(inner))):
        return xa_norm_opt_type_in(nth(1, inner), stbl, isstypes, tpset, allow_alltp)
    else:
        c = xa_norm_type_in(inner, stbl, isstypes, tpset, allow_alltp)
        if (al_equal(c, 0) or al_equal(c, "bool") or al_equal(c, "list")):
            return c
        elif al_equal(c, 1):
            return "opt:i64"
        elif (stringp(c) and (al_len(c) >= 4) and al_equal(al_sub(c, 0, 4), "opt:")):
            return c
        elif stringp(c):
            return ("opt:" + c)
        elif (pairp(c) and al_eq(head(c), sym("opt"))):
            return c
        elif al_truthy(xa_norm_or_desc_p(c)):
            return cons(sym("opt"), c)
        else:
            return 0

# Tests whether a normalized runtime type descriptor is the closed-union form `(or m1 m2 ...)`.
def xa_norm_or_desc_p(c):
    return (pairp(c) and al_eq(head(c), sym("or")))

# Tests whether a normalized runtime type descriptor carries no runtime information (`any`-like), so a
# union containing it degrades to the unguarded `0` descriptor.
def xa_norm_or_trivial_p(c):
    return (al_equal(c, 0) or (al_equal(c, "any") or al_equal(c, "bool")))

# Tail-recursive membership test deduplicating normalized union members by structural equality.
def xa_norm_desc_member_p(c, xs):
    if (xs is None):
        return None
    elif al_equal(head(xs), c):
        return True
    else:
        return xa_norm_desc_member_p(c, tail(xs))

# Prepends one normalized member to a union accumulator `(reversed-members . nullable-flag)`, flattening
# nested `(or ...)` / `(opt ...)` descriptors, hoisting `"opt:<inner>"` nullability, and skipping duplicates.
def xa_norm_or_add(c, acc):
    if al_truthy(xa_norm_or_desc_p(c)):
        return xa_norm_or_add_list(tail(c), acc)
    elif (pairp(c) and al_eq(head(c), sym("opt"))):
        return xa_norm_or_add(tail(c), cons(head(acc), True))
    elif (stringp(c) and al_truthy(xa_typ_is_opt_p(c))):
        return xa_norm_or_add(xa_typ_opt_inner(c), cons(head(acc), True))
    elif al_truthy(xa_norm_desc_member_p(c, head(acc))):
        return acc
    else:
        return cons(cons(c, head(acc)), tail(acc))

# Folds a member list into a deduplicated union accumulator.
def xa_norm_or_add_list(ms, acc):
    if (ms is None):
        return acc
    else:
        return xa_norm_or_add_list(tail(ms), xa_norm_or_add(head(ms), acc))

# Finalizes normalized union members into a runtime descriptor, keeping the legacy `"opt:<inner>"` string
# form for a single nullable member so existing guard emitters stay unchanged.
def xa_norm_or_fin(rs, optp):
    if (rs is None):
        return 0
    elif ((tail(rs) is None) and (optp is None)):
        return head(rs)
    elif (tail(rs) is None):
        m = head(rs)
        if al_equal(m, 1):
            return "opt:i64"
        elif stringp(m):
            return ("opt:" + m)
        else:
            return cons(sym("opt"), m)
    elif al_truthy(optp):
        return cons(sym("opt"), cons(sym("or"), rs))
    else:
        return cons(sym("or"), rs)

# Normalizes `(or T1 T2 ...)` to its runtime descriptor: `0` when any member is trivial (`any`/`bool`),
# otherwise the deduplicated, nullability-hoisted `(or ...)` / `(opt or ...)` descriptor (a `nil` member
# only marks the union nullable).
def xa_norm_or_members(ms, stbl, isstypes, tpset, allow_alltp, acc):
    if (ms is None):
        return xa_norm_or_fin(reverse(head(acc)), tail(acc))
    elif (head(ms) is None):
        return xa_norm_or_members(tail(ms), stbl, isstypes, tpset, allow_alltp, cons(head(acc), True))
    else:
        c = xa_norm_type_in(head(ms), stbl, isstypes, tpset, allow_alltp)
        if al_truthy(xa_norm_or_trivial_p(c)):
            return 0
        else:
            return xa_norm_or_members(tail(ms), stbl, isstypes, tpset, allow_alltp, xa_norm_or_add(c, acc))

# Normalizes a closed union type expression's member list to one runtime descriptor.
def xa_norm_or_type_in(ms, stbl, isstypes, tpset, allow_alltp):
    return xa_norm_or_members(ms, stbl, isstypes, tpset, allow_alltp, cons(None, None))

# Normalizes a type annotation to internal representation (`0`=any, `1`=i64, or canonical string), erasing type vars.
def xa_norm_type_in(typ, stbl, isstypes, tpset, allow_alltp):
    resolved = (
        True
        if (stbl is None)
        else xa_norm_type_validate_loop([cons(typ, None)], stbl, isstypes, tpset, allow_alltp)
    )
    if ((resolved is None) or (typ is None)):
        return 0
    elif (al_equal(typ, 0) or al_equal(typ, 1)):
        return typ
    elif (not (xa_vecn_parse(typ) is None)):
        pr = xa_vecn_parse(typ)
        return xa_vecn_desc(nth(0, pr), xa_vecn_check_len(pr, typ))
    elif al_truthy(xa_type_is_unique_p(typ)):
        return xa_type_unique_base(typ)
    elif stringp(typ):
        if al_equal(typ, "any"):
            return 0
        elif (al_equal(typ, "i64") or al_equal(typ, "fixnum")):
            return 1
        elif al_equal(typ, "int"):
            return "int"
        elif (al_equal(typ, "num") or al_equal(typ, "number")):
            return "num"
        else:
            return typ
    elif symbolp(typ):
        s = string_downcase(str(typ))
        if (((not (tpset is None)) and (not (xa_sb_has_p(s, tpset) is None))) or
            (al_truthy(allow_alltp) and al_truthy(xa_all_tparams_has_p(s, stbl, isstypes)))):
            return 0
        elif (al_truthy(xa_num_prim_name_p(s)) and
            ((not (xa_lookup_tdecl_info(s, stbl, isstypes) is None)) or al_truthy(xa_tdecl_any_p(s, stbl)))):
            return ("struct:" + s)
        else:
            return xa_norm_sym_type(s)
    elif (pairp(typ) and symbolp(head(typ))):
        hs = string_downcase(str(head(typ)))
        td = xa_lookup_tdecl_info(hs, stbl, isstypes)
        if ((not (td is None)) and (nth(1, td) > 0)):
            return ("struct:" + hs)
        elif al_equal(hs, "vec"):
            return "vec"
        elif al_equal(hs, "list"):
            return "list"
        elif al_equal(hs, "pvec"):
            return "pvec"
        elif al_equal(hs, "map"):
            return "map"
        elif al_equal(hs, "pair"):
            return "pair"
        elif al_equal(hs, "values"):
            return 0
        elif al_equal(hs, "fn"):
            return "fn"
        elif al_equal(hs, "future"):
            return "future"
        elif al_equal(hs, "pid"):
            return "pid"
        elif al_equal(hs, "or"):
            return xa_norm_or_type_in(tail(typ), stbl, isstypes, tpset, allow_alltp)
        elif al_equal(hs, "tuple"):
            return ("tup:" + str(xa_list_len(tail(typ))))
        elif al_equal(hs, "?"):
            return xa_norm_opt_type_in(nth(1, typ), stbl, isstypes, tpset, allow_alltp)
        elif (al_equal(hs, "struct") and pairp(tail(typ)) and symbolp(nth(1, typ))):
            return ("struct:" + string_downcase(str(nth(1, typ))))
        else:
            return ("struct:" + hs)
    else:
        return 0

# Maps a lowercased atomic type symbol to `0` (`any`), `1` (`i64`), a primitive tag, or `"struct:<name>"`.
def xa_norm_sym_type(s):
    if (al_equal(s, "any") or al_equal(s, "t") or al_equal(s, "nil")):
        return 0
    elif (al_equal(s, "i64") or al_equal(s, "fixnum")):
        return 1
    elif al_equal(s, "int"):
        return "int"
    elif (al_equal(s, "num") or al_equal(s, "number")):
        return "num"
    elif (al_equal(s, "f64") or al_equal(s, "float")):
        return "f64"
    elif (al_equal(s, "bool") or al_equal(s, "boolean")):
        return "bool"
    elif (al_equal(s, "str") or al_equal(s, "string")):
        return "str"
    elif (al_equal(s, "sym") or al_equal(s, "symbol")):
        return "sym"
    elif al_equal(s, "slice"):
        return "slice"
    elif al_equal(s, "strbuf"):
        return "strbuf"
    elif (al_equal(s, "f64-vec") or
        al_equal(s, "i64-vec") or
        al_equal(s, "f32-vec") or
        al_equal(s, "i32-vec") or
        al_equal(s, "u8-vec")):
        return s
    elif (al_equal(s, "vec") or al_equal(s, "vector")):
        return "vec"
    elif al_equal(s, "pvec"):
        return "pvec"
    elif al_equal(s, "map"):
        return "map"
    elif al_equal(s, "pid"):
        return "pid"
    elif al_equal(s, "pair"):
        return "pair"
    elif al_equal(s, "list"):
        return "list"
    elif (al_equal(s, "fn") or al_equal(s, "function")):
        return "fn"
    elif al_equal(s, "future"):
        return "future"
    else:
        return ("struct:" + s)

# Formats an internal gradual-type tag (`0`, `1`, string, or `(or ...)` / `(opt ...)` descriptor) back into a displayable name for error messages.
def xa_typ_name(typ):
    if al_equal(typ, 0):
        return "any"
    elif al_equal(typ, 1):
        return "i64"
    elif stringp(typ):
        return typ
    elif pairp(typ):
        return xa_typ_desc_name(typ)
    else:
        return "any"

# Formats a compound runtime type descriptor (`(or m ...)`, `(opt . inner)`) for diagnostics.
def xa_typ_desc_name(typ):
    if al_eq(head(typ), sym("or")):
        return ("(or" + (xa_typ_name_join(tail(typ), "") + ")"))
    elif al_eq(head(typ), sym("opt")):
        return ("(? " + (xa_typ_name(tail(typ)) + ")"))
    else:
        return "any"

# Appends space-separated displayable names of every union member onto `acc`.
def xa_typ_name_join(xs, acc):
    if (xs is None):
        return acc
    else:
        return xa_typ_name_join(tail(xs), (acc + (" " + xa_typ_name(head(xs)))))

# Tests whether an internal gradual type represents a user-defined struct or ADT (`"struct:..."`).
def xa_typ_is_struct_p(tp):
    return (stringp(tp) and (al_bool((al_len(tp) >= 7)) and al_equal(al_sub(tp, 0, 7), "struct:")))

# Tests whether an internal gradual type represents a nullable wrapper (`"opt:..."`).
def xa_typ_is_opt_p(tp):
    return (stringp(tp) and (al_bool((al_len(tp) >= 4)) and al_equal(al_sub(tp, 0, 4), "opt:")))

# Unwraps an `"opt:..."` internal gradual type to its underlying non-nullable code (`"opt:i64"` -> `1`).
def xa_typ_opt_inner(tp):
    s = al_sub(tp, 4, al_len(tp))
    if al_equal(s, "i64"):
        return 1
    else:
        return s

# Tests whether an internal gradual type represents a fixed-arity tuple (`"tup:..."`).
def xa_typ_is_tup_p(tp):
    return (stringp(tp) and (al_bool((al_len(tp) >= 4)) and al_equal(al_sub(tp, 0, 4), "tup:")))

# Coarse mono-pass compatibility between a length-indexed vector descriptor and another type code: a
# length-indexed vector interoperates with its own unindexed kind (and `vec` with tuples/structs), while
# precise length agreement is enforced by the generic checker.
def xa_typ_vecn_compat_p(t1, t2):
    k1 = xa_typ_vecn_kind(t1)
    k2 = xa_typ_vecn_kind(t2)
    if ((not (k1 is None)) and (not (k2 is None))):
        return al_equal(k1, k2)
    elif (not (k1 is None)):
        return (
            True
            if al_equal(t2, k1)
            else (al_or(xa_typ_is_tup_p(t2), lambda: xa_typ_is_struct_p(t2)) if al_equal(k1, "vec") else None)
        )
    else:
        return (
            True
            if al_equal(t1, k2)
            else (al_or(xa_typ_is_tup_p(t1), lambda: xa_typ_is_struct_p(t1)) if al_equal(k2, "vec") else None)
        )

# Exact-integer and numeric widening of the mono pass's descriptors: `i64 <: int <: num` and `f64 <: num`
# hold one way only, so a `num` or `int` actual never satisfies a narrower `i64`/`f64` slot and only a
# predicate refinement (`fixnump`, `integerp`, `f64p`) can recover the narrower type.
def xa_typ_num_widen_ok_p(t1, t2):
    if al_equal(t2, "num"):
        return (al_equal(t1, 1) or (al_equal(t1, "int") or (al_equal(t1, "f64") or al_equal(t1, "num"))))
    elif al_equal(t2, "int"):
        return (al_equal(t1, 1) or al_equal(t1, "int"))
    else:
        return None

# Gradual type compatibility predicate for non-optional base types: `any` matches all, structs/tuples match `vec`, and `list`/`pair` interoperate.
def xa_typ_compat_core_p(t1, t2):
    if (al_equal(t1, 0) or al_equal(t2, 0)):
        return True
    elif al_equal(t1, t2):
        return True
    elif al_truthy(xa_typ_num_widen_ok_p(t1, t2)):
        return True
    elif (al_truthy(xa_typ_is_vecn_p(t1)) or al_truthy(xa_typ_is_vecn_p(t2))):
        return xa_typ_vecn_compat_p(t1, t2)
    elif (al_truthy(xa_typ_is_struct_p(t1)) and al_equal(t2, "vec")):
        return True
    elif (al_truthy(xa_typ_is_tup_p(t1)) and al_equal(t2, "vec")):
        return True
    elif (al_equal(t1, "vec") and al_truthy(xa_typ_is_tup_p(t2))):
        return True
    else:
        return (
            (al_equal(t1, "list") and al_equal(t2, "pair")) or
            (al_equal(t1, "pair") and al_equal(t2, "list"))
        )

# Tests whether `nil` inhabits some member of a mono union descriptor (`nil`, `bool`, `list`, or a
# nullable `opt:` member), so `nil` may flow into `(or (list i64) str)` and `(or bool i64)`.
def xa_typ_nil_ok_some_p(ms):
    if (ms is None):
        return None
    elif (al_equal(head(ms), "nil") or
        al_equal(head(ms), "bool") or
        al_equal(head(ms), "list") or
        al_truthy(xa_typ_is_opt_p(head(ms))) or
        (pairp(head(ms)) and al_eq(head(head(ms)), sym("opt")))):
        return True
    else:
        return xa_typ_nil_ok_some_p(tail(ms))

# Coarse gradual type compatibility predicate for the legacy mono pass: enforces `"nil"` vs non-nullable
# types while unwrapping `opt:` so flow-sensitive narrowing is enforced by `xa-gtyp-check-mod-lim`. Closed-union
# descriptors stay permissive here (one matching member suffices); `xa-gtyp-check-mod-lim` applies the precise rule.
def xa_typ_compat_p(t1, t2):
    if (al_equal(t1, 0) or al_equal(t2, 0)):
        return True
    elif (al_equal(t1, "nil") and al_truthy(xa_norm_or_desc_p(t2))):
        return xa_typ_nil_ok_some_p(tail(t2))
    elif al_truthy(xa_norm_or_desc_p(t2)):
        return xa_typ_compat_into_some_p(tail(t2), t1)
    elif al_truthy(xa_norm_or_desc_p(t1)):
        return xa_typ_compat_some_p(tail(t1), t2)
    elif (pairp(t2) and al_eq(head(t2), sym("opt"))):
        return (True if al_equal(t1, "nil") else xa_typ_compat_p(t1, tail(t2)))
    elif (pairp(t1) and al_eq(head(t1), sym("opt"))):
        return xa_typ_compat_p(tail(t1), t2)
    elif al_equal(t1, "nil"):
        return (
            True
            if al_equal(t2, "nil")
            else (True if al_equal(t2, "bool") else (True if al_equal(t2, "list") else xa_typ_is_opt_p(t2)))
        )
    elif al_equal(t2, "nil"):
        return None
    elif al_equal(t1, t2):
        return True
    elif (al_truthy(xa_typ_is_opt_p(t1)) or al_truthy(xa_typ_is_opt_p(t2))):
        return xa_typ_compat_core_p((xa_typ_opt_inner(t1) if al_truthy(xa_typ_is_opt_p(t1)) else t1), (xa_typ_opt_inner(t2) if al_truthy(xa_typ_is_opt_p(t2)) else t2))
    else:
        return xa_typ_compat_core_p(t1, t2)

# Tests whether actual type `ta` is mono-compatible with some member of an expected union descriptor,
# keeping the widening direction (`i64` flows into `(or int str)`, `int` does not flow into `(or i64 str)`).
def xa_typ_compat_into_some_p(ms, ta):
    if (ms is None):
        return None
    elif al_truthy(xa_typ_compat_p(ta, head(ms))):
        return True
    else:
        return xa_typ_compat_into_some_p(tail(ms), ta)

# Tests whether any member of a union descriptor is mono-compatible with `tk`.
def xa_typ_compat_some_p(ms, tk):
    if (ms is None):
        return None
    elif al_truthy(xa_typ_compat_p(head(ms), tk)):
        return True
    else:
        return xa_typ_compat_some_p(tail(ms), tk)

# Looks up a struct's `(field-count . field-types)` entry in `stypes`, adding `"struct:"` prefix if bare.
def xa_typ_struct_rec(sname, mod):
    tt = xa_cmod_typtbl(mod)
    if (tt is None):
        return None
    else:
        st = head(tail(tt))
        if (st is None):
            return None
        else:
            hit = xa_sb_get_val(sname, st)
            if (not (hit is None)):
                return hit
            elif ((al_len(sname) >= 7) and al_equal(al_sub(sname, 0, 7), "struct:")):
                return None
            else:
                return xa_sb_get_val(("struct:" + string_downcase(sname)), st)

# Looks up an ADT's metadata entry in `stypes`, normalizing bare or `"struct:"` keys to `"data:<name>"`.
def xa_typ_data_rec(dname, mod):
    tt = xa_cmod_typtbl(mod)
    if (tt is None):
        return None
    else:
        st = head(tail(tt))
        if (st is None):
            return None
        else:
            low = string_downcase(dname)
            key = (low if ((al_len(low) >= 5) and al_equal(al_sub(low, 0, 5), "data:")) else (("data:" + al_sub(low, 7, al_len(low))) if ((al_len(low) >= 7) and al_equal(al_sub(low, 0, 7), "struct:")) else ("data:" + low)))
            return xa_sb_get_val(key, st)

# Returns a struct's field count from `stypes`, or nil for unknown or negative-tagged ADT records.
def xa_typ_struct_nf(sname, mod):
    rec = xa_typ_struct_rec(sname, mod)
    if (rec is None):
        return None
    elif (head(rec) < 0):
        return None
    else:
        return head(rec)

# Verifies a struct has 1–6 fields and all are `f64`, qualifying it for unboxed raw-f64 layout.
def xa_typ_all_f64_fields_loop(ftypes, cnt):
    if (ftypes is None):
        return (al_bool((cnt > 0)) and al_bool((cnt <= 6)))
    elif al_equal(head(ftypes), "f64"):
        if (cnt >= 6):
            return None
        else:
            return xa_typ_all_f64_fields_loop(tail(ftypes), (cnt + 1))
    else:
        return None

# Tests whether a field-type list qualifies for unboxed raw-f64 struct representation (1–6 `f64` fields).
def xa_typ_all_f64_fields_p(ftypes):
    return xa_typ_all_f64_fields_loop(ftypes, 0)

# Checks `" ?typmeta:"` in `stypes` to see if a struct/ADT is generic (generic types stay boxed).
def xa_typ_stypes_generic_p(sname, stypes):
    if ((stringp(sname) is None) or (stypes is None)):
        return None
    else:
        base = (
            al_sub(sname, 7, al_len(sname))
            if ((al_len(sname) >= 7) and al_equal(al_sub(sname, 0, 7), "struct:"))
            else string_downcase(sname)
        )
        hit = xa_sb_get_val((" ?typmeta:" + base), stypes)
        return (al_bool((not (hit is None))) and al_bool((head(hit) > 0)))

# Reports whether a named struct/ADT in the module is parameterized, blocking raw unboxed struct lowering.
def xa_typ_struct_generic_p(sname, mod):
    tt = xa_cmod_typtbl(mod)
    if (tt is None):
        return None
    else:
        return xa_typ_stypes_generic_p(sname, head(tail(tt)))

# Reports whether a non-generic struct uses the unboxed raw-f64 struct representation.
def xa_typ_struct_all_f64_p(st, mod):
    if ((stringp(st) is None) or al_truthy(xa_typ_struct_generic_p(st, mod))):
        return None
    else:
        rec = xa_typ_struct_rec(st, mod)
        if (rec is None):
            return None
        elif (head(rec) < 0):
            return None
        else:
            return xa_typ_all_f64_fields_p(tail(rec))

# Verifies a struct has 1–6 fields and all are `i64`, qualifying it for unboxed raw-i64 layout.
def xa_typ_all_i64_fields_loop(ftypes, cnt):
    if (ftypes is None):
        return (al_bool((cnt > 0)) and al_bool((cnt <= 6)))
    elif (al_equal(head(ftypes), 1) or al_equal(head(ftypes), "i64")):
        if (cnt >= 6):
            return None
        else:
            return xa_typ_all_i64_fields_loop(tail(ftypes), (cnt + 1))
    else:
        return None

# Tests whether a field-type list qualifies for unboxed raw-i64 struct representation (1–6 `i64` fields).
def xa_typ_all_i64_fields_p(ftypes):
    return xa_typ_all_i64_fields_loop(ftypes, 0)

# Reports whether a non-generic struct uses the unboxed raw-i64 struct representation.
def xa_typ_struct_all_i64_p(st, mod):
    if ((stringp(st) is None) or al_truthy(xa_typ_struct_generic_p(st, mod))):
        return None
    else:
        rec = xa_typ_struct_rec(st, mod)
        if (rec is None):
            return None
        elif (head(rec) < 0):
            return None
        else:
            return xa_typ_all_i64_fields_p(tail(rec))

# Builtin gradual-type return table partition for tagged-fixnum (`1`) returning primitives by arity.
def xa_typ_builtin_ret_fix(hname, argc):
    if al_equal(argc, 0):
        if al_equal(hname, "ffi-null-ptr"):
            return 1
        else:
            return 0
    elif al_equal(argc, 1):
        if al_truthy(xa_str_in(hname, "fx-", "string-length", "char-code", "length", "vec-len", "len", "map-len", "pvec-len", "slice-len", "f64-vec-len", "i64-vec-len", "f32-vec-len", "i32-vec-len", "u8-vec-len", "u8-vec-sum", "strbuf-len", "ffi-alloc-buf")):
            return 1
        else:
            return 0
    elif al_equal(argc, 2):
        if al_truthy(xa_str_in(hname, "fx-", "fx+", "fx*", "fx/", "fxmod", "fxand", "fxor", "fxxor", "fxshl", "fxshr", "char-code-at", "byte", "bytes-skip-ws", "bytes-scan-atom", "slice-ref", "i32-vec-ref", "u8-vec-ref", "ffi-ptr-add", "ffi-read-i64", "ffi-read-u8")):
            return 1
        else:
            return 0
    elif al_equal(argc, 3):
        if al_truthy(xa_str_in(hname, "string-find", "bytes-find-byte", "u8-vec-find", "ffi-write-bytes", "bytes-find-json-special", "bytes-skip-json-ws", "ffi-find-json-special", "ffi-skip-json-ws", "sys-fd-read-ptr", "sys-fd-read-exact-ptr", "sys-fd-write-ptr", "ffi-memcpy", "ffi-memset", "ffi-write-f64-vec", "ffi-write-i64-vec")):
            return 1
        else:
            return 0
    elif al_equal(argc, 4):
        if al_truthy(xa_str_in(hname, "bytes-find-byte-in", "sys-fd-write-bytes")):
            return 1
        else:
            return 0
    elif (al_equal(argc, 5) and
        al_truthy(xa_str_in(hname, "ffi-copy-at", "ffi-parse-i64-to", "ffi-parse-f64-to"))):
        return 1
    elif (al_equal(argc, 6) and al_equal(hname, "ffi-scan-copy-json-str")):
        return 1
    else:
        return 0

# Builtin gradual-type return table partition for boolean (`"bool"`) predicates and comparisons by arity.
def xa_typ_builtin_ret_bool(hname, argc):
    if (al_equal(argc, 3) and al_truthy(xa_str_in(hname, "bytes-span-eq", "ffi-span-eq"))):
        return "bool"
    elif al_equal(argc, 1):
        if al_truthy(xa_str_in(hname, "null", "not", "pairp", "numberp", "integerp", "fixnump", "stringp", "symbolp", "vecp", "pvecp", "mapp", "pidp", "slicep", "f64p", "i64-vecp", "f64-vecp", "f32-vecp", "i32-vecp", "u8-vecp", "strbufp", "functionp", "futurep", "unix-close", "ffi-ptr-null?", "shm-ring-close")):
            return "bool"
        else:
            return 0
    elif al_equal(argc, 2):
        if al_truthy(xa_str_in(hname, "eq", "equal", "map-has", "has", "slice-eq", "unix-write", "fx<", "fx>", "fx<=", "fx>=", "fx=", "f64<", "f64>", "f64=", "<", ">", "<=", ">=", "=")):
            return "bool"
        else:
            return 0
    else:
        return 0

# Builtin gradual-type return table partition for string (`"str"`) primitives by arity.
def xa_typ_builtin_ret_str(hname, argc):
    if al_truthy(xa_str_in(hname, "string-append", "cat")):
        return "str"
    elif al_equal(argc, 1):
        if al_truthy(xa_str_in(hname, "string-downcase", "number-to-string", "sha256", "symbol-to-string", "slice-to-string", "f64->str", "bytes-concat", "str", "mmap-file", "strbuf-to-str")):
            return "str"
        else:
            return 0
    elif al_equal(argc, 2):
        if al_truthy(xa_str_in(hname, "hmac-sha256", "string-ref", "ffi-read-str")):
            return "str"
        else:
            return 0
    elif al_equal(argc, 3):
        if al_truthy(xa_str_in(hname, "substring", "sub")):
            return "str"
        else:
            return 0
    else:
        return 0

# Infers the gradual return type of a builtin call at a given arity across scalar, typed-vec, map, slice, and pid ops.
def xa_typ_builtin_ret(hname, argc):
    fx = xa_typ_builtin_ret_fix(hname, argc)
    if (not al_equal(fx, 0)):
        return fx
    else:
        bl = xa_typ_builtin_ret_bool(hname, argc)
        if (not al_equal(bl, 0)):
            return bl
        else:
            sr = xa_typ_builtin_ret_str(hname, argc)
            if (not al_equal(sr, 0)):
                return sr
            elif ((al_equal(argc, 1) and al_truthy(xa_str_in(hname, "strbuf-new", "strbuf-clear!"))) or
                al_truthy(xa_strbuf_update_p(hname, argc))):
                return "strbuf"
            elif ((al_equal(argc, 1) and
                    al_truthy(xa_str_in(hname, "f64", "f64sqrt", "f64-vec-sum", "f32-vec-sum"))) or
                (al_equal(argc, 2) and
                    al_truthy(xa_str_in(hname, "f64+", "f64-", "f64*", "f64/", "f64-vec-ref", "f64-vec-dot", "f32-vec-ref", "f32-vec-dot", "ffi-read-f64"))) or
                (al_equal(argc, 3) and al_equal(hname, "ffi-f64-dot-ptr"))):
                return "f64"
            elif ((al_equal(argc, 1) and al_equal(hname, "f64-vec-from-list")) or
                (al_equal(argc, 2) and
                    al_truthy(xa_str_in(hname, "f64-vec-add", "f64-vec-mul", "f64-vec-scale"))) or
                (al_equal(argc, 2) and al_equal(hname, "ffi-read-f64-vec")) or
                (al_equal(argc, 3) and
                    al_truthy(xa_str_in(hname, "f64-vec-axpy", "f64-vec-set", "ffi-read-f64-vec-into!")))):
                return "f64-vec"
            elif ((al_equal(argc, 1) and al_equal(hname, "f32-vec-from-list")) or
                (al_equal(argc, 2) and
                    al_truthy(xa_str_in(hname, "f32-vec-make", "f32-vec-add", "f32-vec-scale"))) or
                (al_equal(argc, 3) and al_equal(hname, "f32-vec-set"))):
                return "f32-vec"
            elif ((al_equal(argc, 2) and al_equal(hname, "i64-vec-make")) or
                (al_equal(argc, 1) and al_equal(hname, "i64-vec-from-list")) or
                (al_equal(argc, 2) and al_equal(hname, "ffi-read-i64-vec")) or
                (al_equal(argc, 3) and al_equal(hname, "i64-vec-set"))):
                return "i64-vec"
            elif ((al_equal(argc, 1) and al_equal(hname, "i32-vec-from-list")) or
                (al_equal(argc, 2) and al_truthy(xa_str_in(hname, "i32-vec-make", "i32-vec-add"))) or
                (al_equal(argc, 3) and al_equal(hname, "i32-vec-set"))):
                return "i32-vec"
            elif ((al_equal(argc, 1) and al_equal(hname, "u8-vec-from-list")) or
                (al_equal(argc, 2) and
                    al_truthy(xa_str_in(hname, "u8-vec-make", "ffi-read-bytes", "sys-fd-read-bytes"))) or
                (al_equal(argc, 3) and al_equal(hname, "u8-vec-set"))):
                return "u8-vec"
            elif (al_equal(argc, 2) and al_equal(hname, "ffi-read-cstr")):
                return "opt:str"
            elif (al_equal(argc, 1) and
                al_truthy(xa_str_in(hname, "string-to-symbol", "slice-to-symbol", "sym"))):
                return "sym"
            elif (al_equal(argc, 3) and al_equal(hname, "slice")):
                return "slice"
            elif ((al_equal(argc, 0) and al_equal(hname, "make-map")) or
                (al_equal(argc, 1) and al_equal(hname, "map-from-pairs")) or
                (al_equal(argc, 2) and al_truthy(xa_str_in(hname, "map-del", "del", "map-merge"))) or
                (al_equal(argc, 3) and al_equal(hname, "map-put"))):
                return "map"
            elif ((al_equal(argc, 0) and al_equal(hname, "pvec-empty")) or
                (al_equal(argc, 2) and al_equal(hname, "pvec-push")) or
                (al_equal(argc, 3) and al_equal(hname, "pvec-set"))):
                return "pvec"
            elif (al_truthy(xa_str_in(hname, "vec", "__xa_par_vec", "xa-jit-sandbox", "xa-jit-sandbox-stats", "xa-jit-sandbox-isolated")) or
                (al_equal(argc, 1) and al_equal(hname, "try-parse-lisp")) or
                (al_equal(argc, 2) and al_equal(hname, "pmap-vec")) or
                (al_equal(argc, 1) and al_equal(hname, "__xa_par_run")) or
                (al_equal(argc, 3) and al_equal(hname, "vec-set"))):
                return "vec"
            elif ((al_equal(argc, 0) and al_equal(hname, "self")) or
                (al_equal(argc, 2) and al_truthy(xa_str_in(hname, "spawn", "make-pid")))):
                return "pid"
            else:
                return 0

# Scans a string slice for any ASCII uppercase byte (`A`–`Z`) so frontend and macro scanners can skip
# `string-downcase` on already-lowercase identifiers.
def xa_str_has_upper_p(s, i, n):
    if (i >= n):
        return None
    else:
        c = al_at(s, i)
        if ((c >= 65) and (c <= 90)):
            return True
        else:
            return xa_str_has_upper_p(s, al_wrap((i + 1)), n)

# Records any `__xm_`, `__pl_`, or `__th_` symbol (case-insensitively) into the used-name AVL set so
# macro gensyms never collide with user identifiers.
def xa_mac_used_sym(item, names):
    raw = str(item)
    n = al_len(raw)
    if ((n >= 5) and
        al_num_eq(al_at(raw, 0), 95) and
        al_num_eq(al_at(raw, 1), 95) and
        al_num_eq(al_at(raw, 4), 95)):
        name = string_downcase(raw)
        pfx = al_sub(name, 0, 5)
        if (al_equal(pfx, "__xm_") or al_equal(pfx, "__pl_") or al_equal(pfx, "__th_")):
            return xa_avl_put(name, True, names)
        else:
            return names
    else:
        return names

# Inner list-walking step of `xa-mac-used-names` that checks the 5-char `__*_` prefix inline before calling `xa-mac-used-sym`.
def xa_mac_used_list(xs, rest, names):
    if pairp(xs):
        hd = head(xs)
        tl = tail(xs)
        if symbolp(hd):
            raw = str(hd)
            if ((al_len(raw) >= 5) and
                al_num_eq(al_at(raw, 0), 95) and
                al_num_eq(al_at(raw, 1), 95) and
                al_num_eq(al_at(raw, 4), 95)):
                return xa_mac_used_list(tl, rest, xa_mac_used_sym(hd, names))
            else:
                return xa_mac_used_list(tl, rest, names)
        elif pairp(hd):
            return xa_mac_used_list(tl, cons(hd, rest), names)
        else:
            return xa_mac_used_list(tl, rest, names)
    elif symbolp(xs):
        raw = str(xs)
        if ((al_len(raw) >= 5) and
            al_num_eq(al_at(raw, 0), 95) and
            al_num_eq(al_at(raw, 1), 95) and
            al_num_eq(al_at(raw, 4), 95)):
            return xa_mac_used_names(rest, xa_mac_used_sym(xs, names))
        else:
            return xa_mac_used_names(rest, names)
    else:
        return xa_mac_used_names(rest, names)

# Explicit-stack scan recording existing `__xm_`/`__pl_`/`__th_` user symbols so macro gensyms never collide.
def xa_mac_used_names(stk, names):
    if (stk is None):
        return names
    else:
        item = head(stk)
        rest = tail(stk)
        if pairp(item):
            return xa_mac_used_list(item, rest, names)
        elif symbolp(item):
            raw = str(item)
            if ((al_len(raw) >= 5) and
                al_num_eq(al_at(raw, 0), 95) and
                al_num_eq(al_at(raw, 1), 95) and
                al_num_eq(al_at(raw, 4), 95)):
                return xa_mac_used_names(rest, xa_mac_used_sym(item, names))
            else:
                return xa_mac_used_names(rest, names)
        else:
            return xa_mac_used_names(rest, names)

# Generates a hygienic macro symbol with the requested prefix, realizing a lazy used-name set on first gensym.
def xa_mac_gensym_pfx(pfx, gid):
    u0 = tail(gid)
    used = (xa_mac_used_names(tail(u0), None) if (pairp(u0) and al_eq(head(u0), sym("lazy"))) else u0)
    name = (pfx + str(head(gid)))
    next = cons((head(gid) + 1), used)
    if al_truthy(xa_avl_get(name, used)):
        return xa_mac_gensym_pfx(pfx, next)
    else:
        return cons(string_to_symbol(name), next)

# Generates a fresh `__xm_<n>` hygienic macro temporary symbol.
def xa_mac_gensym(gid):
    return xa_mac_gensym_pfx("__xm_", gid)

# Checks whether a `let`/`let*` binding list contains any typed `((x T) init)` binder needing desugaring.
def xa_mac_bnds_typed_p(bnds):
    if (pairp(bnds) is None):
        return None
    elif (pairp(head(bnds)) and pairp(head(head(bnds)))):
        return True
    else:
        return xa_mac_bnds_typed_p(tail(bnds))

# Extracts the variable symbol from a plain `(x init)` or typed `((x T) init)` binding entry.
def xa_mac_bnd_var(b):
    v = head(b)
    if pairp(v):
        return head(v)
    else:
        return v

# Tests even list length to recognize `(map k1 v1 ...)` map-literal sugar.
def xa_mac_even_len_p(xs):
    if (xs is None):
        return True
    elif (pairp(xs) is None):
        return None
    elif (pairp(tail(xs)) is None):
        return None
    else:
        return xa_mac_even_len_p(tail(tail(xs)))

# Reverses elements of `xs` onto `acc`, tolerating improper dotted tails without crashing.
def xa_rev_prepend_safe(xs, acc):
    if (xs is None):
        return acc
    elif pairp(xs):
        return xa_rev_prepend_safe(tail(xs), cons(head(xs), acc))
    else:
        return cons(xs, acc)

# Desugars alternating key/value pairs from `(map ...)` into nested `(map-put ...)` calls.
def xa_mac_build_map_put(kvs, acc):
    if ((kvs is None) or (tail(kvs) is None)):
        return acc
    else:
        return xa_mac_build_map_put(tail(tail(kvs)), [sym("map-put"), acc, head(kvs), head(tail(kvs))])

# Case-normalized fallback for `xa-mac-has-match-loop` that detects macro-expandable forms on mixed-case
# or `_`-prefixed heads and resumes the worklist scan.
def xa_mac_has_match_str(hn, args, rem):
    if (al_equal(hn, "match") or
        al_equal(hn, "bind") or
        al_equal(hn, "recv-match") or
        al_equal(hn, "par-let") or
        al_equal(hn, "future") or
        al_equal(hn, "->>") or
        al_equal(hn, "quasiquote") or
        al_equal(hn, "unquote") or
        al_equal(hn, "unquote-splicing")):
        return True
    elif (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
        return xa_mac_has_match_loop(rem)
    elif (al_equal(hn, "map") and al_truthy(xa_mac_even_len_p(args))):
        return True
    elif (al_equal(hn, "let") or al_equal(hn, "let*")):
        if (pairp(args) is None):
            return xa_mac_has_match_loop(rem)
        elif al_truthy(xa_mac_bnds_typed_p(head(args))):
            return True
        else:
            return xa_mac_has_match_loop(xa_rev_prepend_safe(tail(args), xa_push_mc_rhss_safe(head(args), rem)))
    elif al_equal(hn, "mv-let"):
        if (pairp(args) is None):
            return xa_mac_has_match_loop(rem)
        else:
            return xa_mac_has_match_loop(xa_rev_prepend_safe(tail(args), rem))
    elif al_equal(hn, "lambda"):
        if (pairp(args) is None):
            return xa_mac_has_match_loop(rem)
        else:
            return xa_mac_has_match_loop(xa_rev_prepend_safe(nth(4, xa_parse_lambda_hdr(args)), rem))
    elif al_equal(hn, "case"):
        if (pairp(args) is None):
            return xa_mac_has_match_loop(rem)
        else:
            return xa_mac_has_match_loop(cons(head(args), xa_ref_scan_push_case(tail(args), rem)))
    elif al_equal(hn, "cond"):
        return xa_mac_has_match_loop(xa_leaf_cond_push(args, rem))
    elif al_equal(hn, "__xa_setq"):
        if (pairp(args) and pairp(tail(args))):
            return xa_mac_has_match_loop(cons(nth(1, args), rem))
        else:
            return xa_mac_has_match_loop(rem)
    else:
        return xa_mac_has_match_loop(xa_rev_prepend_safe(args, rem))

# Fast-path scan detecting whether an AST contains sugar forms (`match`, `bind`, `->>`, quasiquote, typed `let`, etc.).
def xa_mac_has_match_loop(stk):
    if (stk is None):
        return None
    else:
        expr = head(stk)
        rem = tail(stk)
        if (pairp(expr) is None):
            return xa_mac_has_match_loop(rem)
        else:
            hd = head(expr)
            args = tail(expr)
            if (symbolp(hd) is None):
                return xa_mac_has_match_loop(xa_rev_prepend_safe(expr, rem))
            else:
                __xar_case_k = hd
                if al_equal(__xar_case_k, sym("match")) or al_equal(__xar_case_k, sym("bind")) or al_equal(__xar_case_k, sym("recv-match")) or al_equal(__xar_case_k, sym("par-let")) or al_equal(__xar_case_k, sym("future")) or al_equal(__xar_case_k, sym("->>")) or al_equal(__xar_case_k, sym("quasiquote")) or al_equal(__xar_case_k, sym("unquote")) or al_equal(__xar_case_k, sym("unquote-splicing")):
                    return True
                elif al_equal(__xar_case_k, sym("quote")):
                    return xa_mac_has_match_loop(rem)
                elif al_equal(__xar_case_k, sym("map")):
                    if al_truthy(xa_mac_even_len_p(args)):
                        return True
                    else:
                        return xa_mac_has_match_loop(xa_rev_prepend_safe(args, rem))
                elif al_equal(__xar_case_k, sym("let")) or al_equal(__xar_case_k, sym("let*")):
                    if (pairp(args) is None):
                        return xa_mac_has_match_loop(rem)
                    elif al_truthy(xa_mac_bnds_typed_p(head(args))):
                        return True
                    else:
                        return xa_mac_has_match_loop(xa_rev_prepend_safe(tail(args), xa_push_mc_rhss_safe(head(args), rem)))
                elif al_equal(__xar_case_k, sym("mv-let")):
                    if (pairp(args) is None):
                        return xa_mac_has_match_loop(rem)
                    else:
                        return xa_mac_has_match_loop(xa_rev_prepend_safe(tail(args), rem))
                elif al_equal(__xar_case_k, sym("lambda")):
                    if (pairp(args) is None):
                        return xa_mac_has_match_loop(rem)
                    else:
                        return xa_mac_has_match_loop(xa_rev_prepend_safe(nth(4, xa_parse_lambda_hdr(args)), rem))
                elif al_equal(__xar_case_k, sym("case")):
                    if (pairp(args) is None):
                        return xa_mac_has_match_loop(rem)
                    else:
                        return xa_mac_has_match_loop(cons(head(args), xa_ref_scan_push_case(tail(args), rem)))
                elif al_equal(__xar_case_k, sym("cond")):
                    return xa_mac_has_match_loop(xa_leaf_cond_push(args, rem))
                else:
                    raw = str(hd)
                    n = al_len(raw)
                    if ((n < 3) or (n > 16)):
                        return xa_mac_has_match_loop(xa_rev_prepend_safe(args, rem))
                    else:
                        __xar_case_k_2 = al_at(raw, 0)
                        if al_equal(__xar_case_k_2, 95) or al_equal(__xar_case_k_2, 66) or al_equal(__xar_case_k_2, 67) or al_equal(__xar_case_k_2, 70) or al_equal(__xar_case_k_2, 76) or al_equal(__xar_case_k_2, 77) or al_equal(__xar_case_k_2, 80) or al_equal(__xar_case_k_2, 81) or al_equal(__xar_case_k_2, 82) or al_equal(__xar_case_k_2, 85):
                            return xa_mac_has_match_str(string_downcase(raw), args, rem)
                        elif al_equal(__xar_case_k_2, 98) or al_equal(__xar_case_k_2, 99) or al_equal(__xar_case_k_2, 102) or al_equal(__xar_case_k_2, 108) or al_equal(__xar_case_k_2, 109) or al_equal(__xar_case_k_2, 112) or al_equal(__xar_case_k_2, 113) or al_equal(__xar_case_k_2, 114) or al_equal(__xar_case_k_2, 117):
                            if al_truthy(xa_str_has_upper_p(raw, 1, n)):
                                return xa_mac_has_match_str(string_downcase(raw), args, rem)
                            else:
                                return xa_mac_has_match_loop(xa_rev_prepend_safe(args, rem))
                        else:
                            return xa_mac_has_match_loop(xa_rev_prepend_safe(args, rem))

# Checks whether a `defun` signature tail begins with `-> <ret-type>` followed by body forms.
def xa_defun_has_ret_p(rest):
    return (
        pairp(rest) and
        (
            symbolp(head(rest)) and
            (al_equal(str(head(rest)), "->") and (pairp(tail(rest)) and pairp(tail(tail(rest)))))
        )
    )

# Parses a `lambda` argument tail `(params [-> RetType] body...)` into `(rawps pnames hasret rawret body)`.
def xa_parse_lambda_hdr(args):
    if (pairp(args) is None):
        return [None, None, None, None, None]
    else:
        rawps = head(args)
        pnames = xa_pure_param_names(rawps, None)
        rest = tail(args)
        hasret = xa_defun_has_ret_p(rest)
        rawret = (nth(1, rest) if al_truthy(hasret) else None)
        body = (tail(tail(rest)) if al_truthy(hasret) else rest)
        return [rawps, pnames, hasret, rawret, body]

# Tests whether a datum is a `!`-prefixed annotation symbol (capability or uniqueness).
def xa_sym_bang_p(x):
    return (
        (lambda s: (al_bool((al_len(s) > 0)) and al_equal(al_at(s, 0), 33)))(str(x))
        if symbolp(x)
        else None
    )

# Separates an optional `!cap` or `(!c1 !c2)` capability annotation from a `defun` body.
def xa_defun_split_cap(rest):
    if (pairp(rest) and pairp(tail(rest))):
        c0 = head(rest)
        if al_truthy(xa_sym_bang_p(c0)):
            return [True, c0, tail(rest)]
        elif (pairp(c0) and al_truthy(xa_sym_bang_p(head(c0)))):
            return [True, c0, tail(rest)]
        else:
            return [None, None, rest]
    else:
        return [None, None, rest]

# Parses a `defun` tail after its parameter list into `(has-ret raw-ret has-cap raw-cap body)`.
def xa_split_defun_sig(rest):
    hasret = xa_defun_has_ret_p(rest)
    rawret = (nth(1, rest) if al_truthy(hasret) else None)
    afterret = (tail(tail(rest)) if al_truthy(hasret) else rest)
    cr = xa_defun_split_cap(afterret)
    return [hasret, rawret, head(cr), nth(1, cr), nth(2, cr)]

# Names a refinement predicate head (`(= result 1)`, `(and ...)`): the vocabulary that tells a refinement
# apart from a nested type argument in a 2-element return spec.
def xa_ret_pred_head_sym_p(hd):
    return (
        (
            xa_str_in(string_downcase(str(hd)), "=", "<", ">", "<=", ">=", "fx=", "fx<", "fx>", "fx<=", "fx>=", "f64=", "f64<", "f64>", "and", "or", "not", "eq", "equal", "null", "pairp", "vecp", "pvecp", "mapp", "numberp", "stringp", "symbolp", "futurep")
            if (not (hd is None))
            else None
        )
        if symbolp(hd)
        else None
    )

# Tests whether `hd` names a declared parameterized user type (a generic struct, ADT, or type alias) in the
# caller's declaration context `ctx`: `(tbl stbl isstypes)` for the scanner's type table, `(env env)` for
# module and template rewriting, `(ta sdmap tamap)` for the alias pass, or `nil` (no user types known).
# The reader folds symbol case, so only the declarations can tell `(Box i64)` from a predicate call.
def xa_ret_user_type_head_p(hd, ctx):
    if ((ctx is None) or (hd is None) or (symbolp(hd) is None)):
        return None
    else:
        nm = string_downcase(str(hd))
        k = head(ctx)
        if al_eq(k, sym("tbl")):
            td = xa_lookup_tdecl_info(nm, nth(1, ctx), nth(2, ctx))
            return (al_bool((not (td is None))) and (numberp(nth(1, td)) and al_bool((nth(1, td) > 0))))
        elif al_eq(k, sym("env")):
            ar = xa_mod_type_arity(hd, nth(1, ctx))
            return (numberp(ar) and al_bool((ar > 0)))
        elif al_eq(k, sym("ta")):
            sh = xa_avl_get(nm, nth(1, ctx))
            ah = xa_avl_get(nm, nth(2, ctx))
            return (
                (al_bool((not (sh is None))) and (numberp(tail(sh)) and al_bool((tail(sh) > 0)))) or
                (
                    al_bool((not (ah is None))) and
                    (pairp(tail(ah)) and (numberp(nth(0, tail(ah))) and al_bool((nth(0, tail(ah)) > 0))))
                )
            )
        else:
            return None

# Recognizes the shape of a closed union form `(or T1 T2 ...)`: a proper list with at least two arguments.
def xa_ret_or_union_shape_p(p0):
    return (
        (
            (
                (
                    (al_bool((xa_list_len(tail(p0)) >= 2)) if al_truthy(xa_proper_list_p(p0)) else None)
                    if al_equal(string_downcase(str(head(p0))), "or")
                    else None
                )
                if (not (head(p0) is None))
                else None
            )
            if symbolp(head(p0))
            else None
        )
        if pairp(p0)
        else None
    )

# Explicit-stack check that every pending `(or ...)` argument reads as a type rather than as a predicate call: a bare
# symbol (`i64`), the nullable `nil` member, a builtin container application, an application of a user type declared
# in `ctx` (see `xa-ret-user-type-head-p`), or a nested closed union, whose own arguments are pushed in turn.
def xa_ret_or_type_args_loop(stk, ctx):
    if (stk is None):
        return True
    else:
        a = head(stk)
        rem = tail(stk)
        if ((a is None) or symbolp(a)):
            return xa_ret_or_type_args_loop(rem, ctx)
        elif (pairp(a) is None):
            return None
        elif (symbolp(head(a)) is None):
            return None
        elif al_truthy(xa_ret_or_union_shape_p(a)):
            return xa_ret_or_type_args_loop(xa_rev_prepend_safe(tail(a), rem), ctx)
        elif al_truthy(xa_ret_pred_head_sym_p(head(a))):
            return None
        elif (al_truthy(xa_ret_user_type_head_p(head(a), ctx)) or
            al_truthy(xa_str_in(string_downcase(str(head(a))), "list", "vec", "pvec", "!vec", "map", "!map", "pair", "tuple", "fn", "?", "pid", "future", "slice", "i64-vec", "f64-vec", "f32-vec", "i32-vec", "u8-vec", "!i64-vec", "!f64-vec", "!f32-vec", "!i32-vec", "!u8-vec"))):
            return xa_ret_or_type_args_loop(rem, ctx)
        else:
            return None

# Recognizes a closed union TYPE argument `(or T1 T2 ...)` (nested unions and `nil` members included), so the `or`
# refinement head never swallows the element type of `-> (<container> (or ...))`.
def xa_ret_or_type_union_p(p0, ctx):
    return (xa_ret_or_type_args_loop(tail(p0), ctx) if al_truthy(xa_ret_or_union_shape_p(p0)) else None)

# Tests whether a 2-element return spec's second item starts with a known refinement predicate head,
# distinguishing `(list (= x 999))` refinements from nested type arguments like `(list (or i64 str))` and
# `(list (or (Box i64) str))` (whose user type `ctx` declares; see `xa-ret-user-type-head-p`).
def xa_ret_pred_head_ctx_p(p0, ctx):
    return (
        (
            al_bool((xa_ret_or_type_union_p(p0, ctx) is None))
            if al_truthy(xa_ret_pred_head_sym_p(head(p0)))
            else None
        )
        if pairp(p0)
        else None
    )

# Context-free `xa-ret-pred-head-ctx-p`, for callers that know no user type declarations.
def xa_ret_pred_head_p(p0):
    return xa_ret_pred_head_ctx_p(p0, None)

# Splits a return refinement `(T (pred result ...))` under optional local `tpset` while leaving generic return types intact.
def xa_split_ret_refinement_tp(rawret, stbl, isstypes, tpset):
    if (pairp(rawret) and
        al_truthy(xa_proper_list_p(rawret)) and
        pairp(tail(rawret)) and
        (tail(tail(rawret)) is None)):
        t0 = head(rawret)
        p0 = nth(1, rawret)
        res_is_tp = (al_bool((not (tpset is None))) and al_bool((not (xa_sb_has_p("result", tpset) is None))))
        ment_res = (xa_ret_mentions_result_p(p0) if (res_is_tp is None) else None)
        if (pairp(p0) is None):
            return cons(rawret, None)
        elif symbolp(t0):
            ts = string_downcase(str(t0))
            if (al_equal(ts, "values") or
                al_equal(ts, "fn") or
                al_equal(ts, "struct") or
                al_equal(ts, "?") or
                al_equal(ts, "tuple")):
                return cons(rawret, None)
            else:
                td = xa_lookup_tdecl_info(ts, stbl, isstypes)
                if ((not (td is None)) and (nth(1, td) > 0)):
                    if (al_equal(nth(1, td), 1) and
                        (ment_res is None) and
                        al_truthy(xa_is_type_expr_loop([cons(p0, True)], stbl, isstypes, tpset, True, True))):
                        return cons(rawret, None)
                    elif al_truthy(ment_res):
                        return cons(t0, p0)
                    else:
                        return cons(rawret, None)
                elif (al_equal(ts, "list") or
                    al_equal(ts, "vec") or
                    al_equal(ts, "pvec") or
                    al_equal(ts, "!vec") or
                    al_equal(ts, "future") or
                    al_equal(ts, "pid")):
                    if (al_truthy(ment_res) or al_truthy(xa_ret_pred_head_ctx_p(p0, [sym("tbl"), stbl, isstypes]))):
                        return cons(t0, p0)
                    else:
                        return cons(rawret, None)
                else:
                    return cons(t0, p0)
        else:
            return cons(t0, p0)
    else:
        return cons(rawret, None)

# Splits a return refinement `(T (pred result ...))` while leaving generic return types like `(list T)` intact.
def xa_split_ret_refinement_in(rawret, stbl, isstypes):
    return xa_split_ret_refinement_tp(rawret, stbl, isstypes, None)

# Whitelist of valid capability annotation names (`io`, `fs-ro`, `fs-rw`, `fs`, `net`, `exec`, `actors`,
# `jit`, `try`, `dyn`, `ffi`).
def xa_cap_name_valid_p(low):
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
                                (
                                    al_equal(low, "jit") or
                                    (al_equal(low, "try") or (al_equal(low, "dyn") or al_equal(low, "ffi")))
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Formats a list of capability symbols into `(!c1 !c2)` syntax for diagnostics and metadata.
def xa_fmt_cap_list_loop(xs, acc):
    if (xs is None):
        return (acc + ")")
    else:
        sep = ("" if al_equal(al_len(acc), 1) else " ")
        return xa_fmt_cap_list_loop(tail(xs), (acc + (sep + str(head(xs)))))

# Validates one `!cap` or declared `!e` effect variable annotation against `effset`, returning `('cap . low)` or `('evar . low)`.
def xa_parse_one_cap_in(sym_2, effset):
    if (symbolp(sym_2) is None):
        raise RuntimeError(("Unknown capability annotation: " + str(sym_2)))
    else:
        raw = str(sym_2)
        if ((al_len(raw) < 2) or (not al_equal(al_at(raw, 0), 33))):
            raise RuntimeError(("Unknown capability annotation: " + raw))
        else:
            low = string_downcase(al_sub(raw, 1, al_len(raw)))
            if al_equal(low, "pure"):
                raise RuntimeError("Capability error: functions are pure by default; !pure is removed")
            elif al_truthy(xa_cap_name_valid_p(low)):
                return cons(sym("cap"), low)
            elif ((not (effset is None)) and al_truthy(xa_sb_has_p(low, effset))):
                return cons(sym("evar"), low)
            else:
                raise RuntimeError(("Unknown capability annotation: " + raw))

# Validates a list of `!cap`/`!e` capability annotations against `effset`, partitioning them into `(caps evars)`.
def xa_parse_cap_list_in(xs, effset, caps, evs):
    if (xs is None):
        return [reverse(caps), reverse(evs)]
    elif (pairp(xs) is None):
        raise RuntimeError("Unknown capability annotation: invalid capability list")
    else:
        pr = xa_parse_one_cap_in(head(xs), effset)
        if al_eq(head(pr), sym("evar")):
            return xa_parse_cap_list_in(tail(xs), effset, caps, cons(tail(pr), evs))
        else:
            return xa_parse_cap_list_in(tail(xs), effset, cons(tail(pr), caps), evs)

# Parses a `defun` capability annotation allowing declared effect variables in `effset`, returning `(list (cons caps rawstr) evars)`.
def xa_parse_fn_cap_spec_in(c0, effset):
    if symbolp(c0):
        pr = xa_parse_one_cap_in(c0, effset)
        if al_eq(head(pr), sym("evar")):
            return [cons(None, str(c0)), [tail(pr)]]
        else:
            return [cons([tail(pr)], str(c0)), None]
    elif pairp(c0):
        res = xa_parse_cap_list_in(c0, effset, None, None)
        caps = nth(0, res)
        evs = nth(1, res)
        if ((caps is None) and (evs is None)):
            raise RuntimeError("Unknown capability annotation: empty capability list")
        else:
            return [cons(caps, xa_fmt_cap_list_loop(c0, "(")), evs]
    else:
        raise RuntimeError("Unknown capability annotation: invalid capability spec")

# Peels leading `requires`, `ensures`, and `decreases` contract clauses off a function body.
def xa_split_defun_contracts(body, reqs, enss, decs):
    if (pairp(body) and pairp(tail(body))):
        form = head(body)
        if (pairp(form) and symbolp(head(form))):
            hn = string_downcase(str(head(form)))
            if al_equal(hn, "requires"):
                return xa_split_defun_contracts(tail(body), xa_append_fast(reqs, tail(form)), enss, decs)
            elif al_equal(hn, "ensures"):
                return xa_split_defun_contracts(tail(body), reqs, xa_append_fast(enss, tail(form)), decs)
            elif al_equal(hn, "decreases"):
                return xa_split_defun_contracts(tail(body), reqs, enss, xa_append_fast(decs, tail(form)))
            else:
                return [reqs, enss, decs, body]
        else:
            return [reqs, enss, decs, body]
    else:
        return [reqs, enss, decs, body]

# Wraps a return expression in runtime `ensures` checks triggering `__xa_contract_fail` on failure.
def xa_wrap_ensures_loop(revs, fname, acc):
    if (revs is None):
        return acc
    else:
        msg = ("Contract violation: ensures in " + fname)
        nacc = [sym("if"), head(revs), acc, [sym("__xa_contract_fail"), msg]]
        return xa_wrap_ensures_loop(tail(revs), fname, nacc)

# Wraps a function body in runtime `requires` precondition checks triggering `__xa_contract_fail`.
def xa_wrap_requires_loop(revs, fname, acc):
    if (revs is None):
        return acc
    else:
        msg = ("Contract violation: requires in " + fname)
        nacc = [sym("if"), head(revs), acc, [sym("__xa_contract_fail"), msg]]
        return xa_wrap_requires_loop(tail(revs), fname, nacc)

# Wraps a function body in runtime non-negativity checks for `decreases` termination measures.
def xa_wrap_decreases_loop(revs, fname, acc):
    if (revs is None):
        return acc
    else:
        msg = ("Contract violation: decreases < 0 in " + fname)
        nacc = [
            sym("if"),
            [sym("__xa_contract_nonnegative"), head(revs), 0],
            acc,
            [sym("__xa_contract_fail"), msg]
        ]
        return xa_wrap_decreases_loop(tail(revs), fname, nacc)

# Generates `(result __xa_cr1 ... __xa_cr<N-1>)` binder names for multi-value `ensures` contract checks.
def xa_contract_result_names(n, idx, acc):
    if (idx >= n):
        return reverse(acc)
    else:
        return xa_contract_result_names(n, al_wrap((idx + 1)), cons((sym("result") if al_num_eq(idx, 0) else string_to_symbol(("__xa_cr" + str(idx)))), acc))

# Emits a persistent vector update through the builtin closure, never the FBIP updater.
# The predicate and nonempty guard make the same-element update total on valid input.
def xa_cc_copy_vec(v, base):
    pred = string_to_symbol(("__xa_b_" + (base + "p")))
    lenop = string_to_symbol(("__xa_b_" + (base + "-len")))
    refop = string_to_symbol(("__xa_b_" + (base + "-ref")))
    setop = string_to_symbol(("__xa_b_" + (base + "-set")))
    idx = ([sym("if"), [sym("__xa_b_fx>"), [lenop, v], 1], 1, 0] if al_equal(base, "vec") else 0)
    return [
        sym("if"),
        [sym("and"), [pred, v], [sym("__xa_b_fx>"), [lenop, v], 0]],
        [sym("__xa_b_funcall"), setop, v, idx, [refop, v, idx]],
        v
    ]

# Copy the body input, leaving the original handle in scope for `ensures`. Persistent insertion and
# deletion of a fresh identity key give the body a new HAMT header; its older shared nodes are not FBIP-owned.
def xa_cc_copy_map(v):
    key = sym("__xa_cc_key")
    return [
        sym("if"),
        [sym("__xa_b_mapp"), v],
        [
            sym("let"),
            [[key, [sym("lambda"), None, None]]],
            [sym("__xa_b_map-del"), [sym("__xa_b_funcall"), sym("__xa_b_map-put"), v, key, None], key]
        ],
        v
    ]

# Recognizes a contract snapshot wrapper tag `(cc-copy <param-sym>)` carrying the original parameter symbol.
def xa_cc_copy_tag_p(tag):
    return (
        pairp(tag) and
        (al_eq(head(tag), sym("cc-copy")) and (pairp(tail(tag)) and symbolp(nth(1, tag))))
    )

# Tests whether parameter name `s` is already in a small provenance list `xs`.
def xa_cc_str_mem_p(s, xs):
    if (xs is None):
        return None
    elif al_equal(s, head(xs)):
        return True
    else:
        return xa_cc_str_mem_p(s, tail(xs))

# Unions two parameter-provenance string lists without duplicates.
def xa_cc_pset_union(a, b):
    if (a is None):
        return b
    elif (b is None):
        return a
    elif al_truthy(xa_cc_str_mem_p(head(a), b)):
        return xa_cc_pset_union(tail(a), b)
    else:
        return xa_cc_pset_union(tail(a), cons(head(a), b))

# Marks every parameter name in provenance list `ps` as potentially mutated in AVL set `mut`.
def xa_cc_mut_mark(ps, mut):
    if (ps is None):
        return mut
    else:
        return xa_cc_mut_mark(tail(ps), xa_avl_put(head(ps), True, mut))

# Initializes provenance env mapping each `!T` parameter name to `(name)` and non-unique params to `nil`.
def xa_cc_mut_init_env(params, pu, env):
    if (params is None):
        return env
    else:
        nm = str(head(params))
        u = (head(pu) if pairp(pu) else None)
        rpu = (tail(pu) if pairp(pu) else None)
        return xa_cc_mut_init_env(tail(params), rpu, xa_avl_put(nm, ([nm] if al_truthy(u) else None), env))

# Shadows a list of local binder symbols in provenance `env` by mapping each to `nil`.
def xa_cc_mut_shadow_syms(syms, env):
    if (syms is None):
        return env
    else:
        return xa_cc_mut_shadow_syms(tail(syms), xa_avl_put(str(head(syms)), None, env))

# Marks parameter provenances for every argument passed to a callee's `!T` parameter slot.
def xa_cc_mut_mark_call(pvals, pu, mut):
    if ((pvals is None) or (pu is None)):
        return mut
    else:
        mut1 = (xa_cc_mut_mark(head(pvals), mut) if al_truthy(head(pu)) else mut)
        return xa_cc_mut_mark_call(tail(pvals), tail(pu), mut1)

# Evaluates a sequence of forms in the contract mutation-provenance scan, forwarding only the final provenance.
def xa_cc_mut_seq(forms, env, mut, kstk, state):
    if (forms is None):
        return xa_cc_mut_cont(None, mut, kstk, state)
    elif (tail(forms) is None):
        return xa_cc_mut_eval(head(forms), env, mut, kstk, state)
    else:
        return xa_cc_mut_eval(head(forms), env, mut, cons([sym("seq"), tail(forms), env], kstk), state)

# Starts parallel `let` provenance evaluation, binding all evaluated RHS provenances before scanning `body`.
def xa_cc_mut_eval_let(bnds, body, oenv, cenv, mut, kstk, state):
    if (bnds is None):
        return xa_cc_mut_seq(body, cenv, mut, kstk, state)
    else:
        b0 = head(bnds)
        if ((pairp(b0) is None) or (pairp(tail(b0)) is None)):
            return xa_cc_mut_eval_let(tail(bnds), body, oenv, cenv, mut, kstk, state)
        else:
            return xa_cc_mut_eval(nth(1, b0), oenv, mut, cons([sym("let-bnd"), str(xa_mac_bnd_var(b0)), tail(bnds), body, oenv, cenv], kstk), state)

# Starts sequential `let*` provenance evaluation, extending `cenv` after each binding RHS.
def xa_cc_mut_eval_letstar(bnds, body, cenv, mut, kstk, state):
    if (bnds is None):
        return xa_cc_mut_seq(body, cenv, mut, kstk, state)
    else:
        b0 = head(bnds)
        if ((pairp(b0) is None) or (pairp(tail(b0)) is None)):
            return xa_cc_mut_eval_letstar(tail(bnds), body, cenv, mut, kstk, state)
        else:
            return xa_cc_mut_eval(nth(1, b0), cenv, mut, cons([sym("letstar-bnd"), str(xa_mac_bnd_var(b0)), tail(bnds), body, cenv], kstk), state)

# Evaluates `cond` clauses in the mutation-provenance scan, unioning all arm provenances.
def xa_cc_mut_eval_cond(cls, env, acc, mut, kstk, state):
    if (cls is None):
        return xa_cc_mut_cont(acc, mut, kstk, state)
    else:
        cl = head(cls)
        if (pairp(cl) is None):
            return xa_cc_mut_eval_cond(tail(cls), env, acc, mut, kstk, state)
        else:
            return xa_cc_mut_eval(head(cl), env, mut, cons([sym("cond-tst"), cl, tail(cls), env, acc], kstk), state)

# Evaluates `case` clauses in the mutation-provenance scan, unioning all arm provenances.
def xa_cc_mut_eval_case(cls, env, acc, mut, kstk, state):
    if (cls is None):
        return xa_cc_mut_cont(acc, mut, kstk, state)
    else:
        cl = head(cls)
        if ((pairp(cl) is None) or (pairp(tail(cl)) is None)):
            return xa_cc_mut_eval_case(tail(cls), env, acc, mut, kstk, state)
        else:
            return xa_cc_mut_seq(tail(cl), env, mut, cons([sym("case-cl"), tail(cls), env, acc], kstk), state)

# Evaluates `or` operands left-to-right in the mutation-provenance scan, unioning their provenances.
def xa_cc_mut_eval_or(args, env, acc, mut, kstk, state):
    if (args is None):
        return xa_cc_mut_cont(acc, mut, kstk, state)
    else:
        return xa_cc_mut_eval(head(args), env, mut, cons([sym("or-arg"), tail(args), env, acc], kstk), state)

# Applies callee `!T` parameter and FBIP updater mutation effects once all call arguments are evaluated.
def xa_cc_mut_finish_call(hn, pvals, env, mut, kstk, state):
    is_bi = xa_bi_alias_p(hn)
    bhn = (xa_bi_name(hn) if al_truthy(is_bi) else hn)
    funs = nth(0, state)
    if ((is_bi is None) and (not (xa_sb_has_p(hn, env) is None))):
        return xa_cc_mut_cont(None, mut, kstk, state)
    else:
        frec = (
            None
            if al_truthy(is_bi)
            else (
                lambda fh0:
                    (xa_sb_get_val(string_downcase(hn), funs) if (fh0 is None) else fh0)
            )(xa_sb_get_val(hn, funs))
        )
        if (not (frec is None)):
            utbl = nth(1, state)
            uhit = xa_uq_utbl_get(hn, utbl)
            pu = (None if ((uhit is None) or (tail(uhit) is None)) else head(tail(uhit)))
            mut1 = xa_cc_mut_mark_call(pvals, pu, mut)
            return xa_cc_mut_cont(None, mut1, kstk, state)
        else:
            tidx = xa_uq_upd_target_idx(bhn, xa_list_len(pvals))
            if (tidx >= 0):
                tp = nth(tidx, pvals)
                return xa_cc_mut_cont(tp, xa_cc_mut_mark(tp, mut), kstk, state)
            elif (al_equal(bhn, "send") and al_equal(xa_list_len(pvals), 2)):
                return xa_cc_mut_cont(None, xa_cc_mut_mark(nth(1, pvals), mut), kstk, state)
            else:
                return xa_cc_mut_cont(None, mut, kstk, state)

# Explicit-stack provenance evaluator tracking which `!T` parameters reach an FBIP updater or `!T` callee slot.
def xa_cc_mut_eval(expr, env, mut, kstk, state):
    if ((expr is None) or numberp(expr) or stringp(expr) or al_eq(expr, True)):
        return xa_cc_mut_cont(None, mut, kstk, state)
    elif symbolp(expr):
        return xa_cc_mut_cont(xa_sb_get_val(str(expr), env), mut, kstk, state)
    elif (pairp(expr) is None):
        return xa_cc_mut_cont(None, mut, kstk, state)
    else:
        hd = head(expr)
        args = tail(expr)
        if (symbolp(hd) is None):
            return xa_cc_mut_seq(expr, env, mut, cons([sym("discard-nil")], kstk), state)
        else:
            hn = str(hd)
            if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit") or al_equal(hn, "function")):
                return xa_cc_mut_cont(None, mut, kstk, state)
            elif al_equal(hn, "__xa_uniq"):
                if pairp(tail(args)):
                    return xa_cc_mut_eval(nth(1, args), env, mut, kstk, state)
                else:
                    return xa_cc_mut_cont(None, mut, kstk, state)
            elif (al_equal(hn, "progn") or al_equal(hn, "with-arena") or al_equal(hn, "and")):
                return xa_cc_mut_seq(args, env, mut, kstk, state)
            elif al_equal(hn, "or"):
                return xa_cc_mut_eval_or(args, env, None, mut, kstk, state)
            elif al_equal(hn, "let"):
                if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                    return xa_cc_mut_cont(None, mut, kstk, state)
                else:
                    return xa_cc_mut_eval_let(head(args), tail(args), env, env, mut, kstk, state)
            elif al_equal(hn, "let*"):
                if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                    return xa_cc_mut_cont(None, mut, kstk, state)
                else:
                    return xa_cc_mut_eval_letstar(head(args), tail(args), env, mut, kstk, state)
            elif al_equal(hn, "mv-let"):
                if ((pairp(args) is None) or (pairp(tail(args)) is None) or (pairp(tail(tail(args))) is None)):
                    return xa_cc_mut_cont(None, mut, kstk, state)
                else:
                    return xa_cc_mut_eval(nth(1, args), env, mut, cons([sym("mvlet"), head(args), tail(tail(args)), env], kstk), state)
            elif al_equal(hn, "lambda"):
                if (pairp(args) is None):
                    return xa_cc_mut_cont(None, mut, kstk, state)
                else:
                    lh = xa_parse_lambda_hdr(args)
                    lenv = xa_cc_mut_shadow_syms(nth(1, lh), env)
                    return xa_cc_mut_seq(nth(4, lh), lenv, mut, cons([sym("discard-nil")], kstk), state)
            elif al_equal(hn, "__xa_while"):
                return xa_cc_mut_seq(args, env, mut, cons([sym("discard-nil")], kstk), state)
            elif al_equal(hn, "__xa_setq"):
                if pairp(tail(args)):
                    return xa_cc_mut_eval(nth(1, args), env, mut, kstk, state)
                else:
                    return xa_cc_mut_cont(None, mut, kstk, state)
            elif al_equal(hn, "if"):
                argc = xa_list_len(args)
                if ((argc < 2) or (argc > 3)):
                    return xa_cc_mut_seq(args, env, mut, cons([sym("discard-nil")], kstk), state)
                else:
                    return xa_cc_mut_eval(head(args), env, mut, cons(
                        [sym("if-thn"), nth(1, args), (nth(2, args) if al_equal(argc, 3) else None), al_equal(argc, 3), env],
                        kstk
                    ), state)
            elif al_equal(hn, "cond"):
                return xa_cc_mut_eval_cond(args, env, None, mut, kstk, state)
            elif al_equal(hn, "case"):
                if (pairp(args) is None):
                    return xa_cc_mut_cont(None, mut, kstk, state)
                else:
                    return xa_cc_mut_eval(head(args), env, mut, cons([sym("case-key"), tail(args), env], kstk), state)
            elif (al_equal(hn, "catch-return") or
                al_equal(hn, "return-val") or
                al_equal(hn, "values") or
                al_equal(hn, "__xa_par_run") or
                al_equal(hn, "__xa_future") or
                al_equal(hn, "__xa_par_vec") or
                al_equal(hn, "__xa_par_ref")):
                return xa_cc_mut_seq(args, env, mut, cons([sym("discard-nil")], kstk), state)
            elif (args is None):
                return xa_cc_mut_finish_call(hn, None, env, mut, kstk, state)
            else:
                return xa_cc_mut_eval(head(args), env, mut, cons([sym("call-arg"), hn, None, tail(args), env], kstk), state)

# Continuation machine for `xa-cc-mut-eval`, returning `(provenance . mutated-param-set)` when `kstk` empties.
def xa_cc_mut_cont(pval, mut, kstk, state):
    if (kstk is None):
        return cons(pval, mut)
    else:
        fr = head(kstk)
        rem = tail(kstk)
        kind = head(fr)
        if al_eq(kind, sym("seq")):
            return xa_cc_mut_seq(nth(1, fr), nth(2, fr), mut, rem, state)
        elif al_eq(kind, sym("discard-nil")):
            return xa_cc_mut_cont(None, mut, rem, state)
        elif al_eq(kind, sym("let-bnd")):
            nenv = xa_avl_put(nth(1, fr), pval, nth(5, fr))
            return xa_cc_mut_eval_let(nth(2, fr), nth(3, fr), nth(4, fr), nenv, mut, rem, state)
        elif al_eq(kind, sym("letstar-bnd")):
            nenv = xa_avl_put(nth(1, fr), pval, nth(4, fr))
            return xa_cc_mut_eval_letstar(nth(2, fr), nth(3, fr), nenv, mut, rem, state)
        elif al_eq(kind, sym("mvlet")):
            nenv = xa_cc_mut_shadow_syms(nth(1, fr), nth(3, fr))
            return xa_cc_mut_seq(nth(2, fr), nenv, mut, rem, state)
        elif al_eq(kind, sym("if-thn")):
            return xa_cc_mut_eval(nth(1, fr), nth(4, fr), mut, cons([sym("if-els"), nth(2, fr), nth(3, fr), nth(4, fr)], rem), state)
        elif al_eq(kind, sym("if-els")):
            if al_truthy(nth(2, fr)):
                return xa_cc_mut_eval(nth(1, fr), nth(3, fr), mut, cons([sym("if-done"), pval], rem), state)
            else:
                return xa_cc_mut_cont(pval, mut, rem, state)
        elif al_eq(kind, sym("if-done")):
            return xa_cc_mut_cont(xa_cc_pset_union(nth(1, fr), pval), mut, rem, state)
        elif al_eq(kind, sym("cond-tst")):
            cl = nth(1, fr)
            if pairp(tail(cl)):
                return xa_cc_mut_seq(tail(cl), nth(3, fr), mut, cons([sym("cond-arm"), nth(2, fr), nth(3, fr), nth(4, fr)], rem), state)
            else:
                return xa_cc_mut_eval_cond(nth(2, fr), nth(3, fr), xa_cc_pset_union(nth(4, fr), pval), mut, rem, state)
        elif al_eq(kind, sym("cond-arm")):
            return xa_cc_mut_eval_cond(nth(1, fr), nth(2, fr), xa_cc_pset_union(nth(3, fr), pval), mut, rem, state)
        elif al_eq(kind, sym("case-key")):
            return xa_cc_mut_eval_case(nth(1, fr), nth(2, fr), None, mut, rem, state)
        elif al_eq(kind, sym("case-cl")):
            return xa_cc_mut_eval_case(nth(1, fr), nth(2, fr), xa_cc_pset_union(nth(3, fr), pval), mut, rem, state)
        elif al_eq(kind, sym("or-arg")):
            return xa_cc_mut_eval_or(nth(1, fr), nth(2, fr), xa_cc_pset_union(nth(3, fr), pval), mut, rem, state)
        else:
            ndone = cons(pval, nth(2, fr))
            todo = nth(3, fr)
            env = nth(4, fr)
            if (todo is None):
                return xa_cc_mut_finish_call(nth(1, fr), reverse(ndone), env, mut, rem, state)
            else:
                return xa_cc_mut_eval(head(todo), env, mut, cons([sym("call-arg"), nth(1, fr), ndone, tail(todo), env], rem), state)

# Checks whether any unique parameter appearing free in `ensures` was consumed in the body.
def xa_cc_any_consumed_free_p(params, pu, dead, free, uid):
    if ((params is None) or (pu is None)):
        return None
    elif (al_truthy(head(pu)) and
        al_truthy(xa_uq_dead_has_p(uid, dead)) and
        al_truthy(xa_sb_has_p(str(head(params)), free))):
        return True
    else:
        return xa_cc_any_consumed_free_p(tail(params), tail(pu), dead, free, al_wrap((uid + 1)))

# Give the body a private input when it may mutate a handle, keeping the original alive for `ensures`.
# Non-mutating moves only rebind ownership so pointer identity `(eq result p)` is preserved.
def xa_cc_copy_bind(p, base, copy_p):
    v = sym("__xa_cc_input")
    borrow = [sym("__xa_uniq"), None, p, sym("cc-borrow")]
    input = (
        [
            sym("let"),
            [[v, borrow]],
            (xa_cc_copy_map(v) if al_equal(base, "map") else xa_cc_copy_vec(v, base))
        ]
        if al_truthy(copy_p)
        else borrow
    )
    return [p, [sym("__xa_uniq"), base, input, [sym("cc-copy"), p]]]

# Rebind postcondition inputs as shared. Even an update in a predicate must not mutate the original
# handle or any HAMT nodes the body retained from it.
def xa_cc_shared_binds(copies, acc):
    if (copies is None):
        return reverse(acc)
    else:
        p = head(head(copies))
        return xa_cc_shared_binds(tail(copies), cons([p, [sym("__xa_uniq"), None, p, sym("cc-borrow")]], acc))

# Copies only array/map values that may be mutated in place; non-mutating moves and direct returns only rebind ownership.
# Postconditions still see the entry value and run after the body, in their original order.
def xa_cc_copy_binds_loop(params, pu, dead, val, free, mut, uid, acc):
    if ((params is None) or (pu is None)):
        return reverse(acc)
    else:
        p = head(params)
        base = head(pu)
        ps = str(p)
        consumed = xa_uq_dead_has_p(uid, dead)
        returned = (pairp(val) and (al_eq(head(val), sym("uvar")) and al_equal(uid, nth(2, val))))
        copy_p = al_bool((not (xa_sb_has_p(ps, mut) is None)))
        next = (
            cons(xa_cc_copy_bind(p, base, copy_p), acc)
            if (al_truthy(base) and
                (al_truthy(consumed) or al_truthy(returned)) and
                al_truthy(xa_sb_has_p(ps, free)))
            else acc
        )
        return xa_cc_copy_binds_loop(tail(params), tail(pu), dead, val, free, mut, al_wrap((uid + 1)), next)

# Reuse the affine checker (including lexical shadowing and callee ownership) to detect moves and
# potential in-place mutations in the body.
def xa_cc_copy_binds(fname, params, pu, enss, body, results, state):
    if (pu is None):
        return None
    else:
        pset = xa_o2_uniq_param_names(params, pu, None)
        bnd = xa_sym_set_add_list(results, None)
        free = head(xa_free_vars_loop(xa_push_exprs_with(bnd, None, enss), pset, None, None))
        if (xa_cc_any_free_p(params, pu, free) is None):
            return None
        else:
            bp = xa_uq_bind_params(params, pu, None, 1)
            env = [head(bp), 0, 0, 0]
            r = xa_uq_eval_seq(
                body,
                env,
                cons(None, None),
                tail(bp),
                None,
                [nth(0, state), nth(1, state), nth(2, state), fname, nth(3, state)]
            )
            dead = nth(1, r)
            mut = (
                tail(xa_cc_mut_seq(body, xa_cc_mut_init_env(params, pu, None), None, None, state))
                if al_truthy(xa_cc_any_consumed_free_p(params, pu, dead, free, 1))
                else None
            )
            return xa_cc_copy_binds_loop(params, pu, dead, head(r), free, mut, 1, None)

# Skip the ownership walk when no unique parameter appears free in a postcondition.
def xa_cc_any_free_p(params, pu, free):
    if ((params is None) or (pu is None)):
        return None
    elif (al_truthy(head(pu)) and al_truthy(xa_sb_has_p(str(head(params)), free))):
        return True
    else:
        return xa_cc_any_free_p(tail(params), tail(pu), free)

# Lower runtime checks without moving postcondition evaluation across the body, guards, or earlier clauses.
def xa_wrap_contracts_mv_uq(fname, reqs, enss, decs, body, retcnt, copies, runiq):
    body1 = (
        body
        if (enss is None)
        else (
            lambda bexpr0:
                (
                    lambda ncap:
                        (
                            lambda results:
                                (
                                    lambda input:
                                        (
                                            lambda bexpr:
                                                (
                                                    lambda ret_expr:
                                                        (
                                                            lambda checks0:
                                                                (
                                                                    lambda checks:
                                                                        (
                                                                            [[sym("let"), [[sym("result"), bexpr]], checks]]
                                                                            if (ncap <= 1)
                                                                            else [[sym("mv-let"), results, bexpr, checks]]
                                                                        )
                                                                )((checks0 if (copies is None) else [sym("let"), xa_cc_shared_binds(copies, None), checks0]))
                                                        )(xa_wrap_ensures_loop(reverse(enss), fname, ret_expr))
                                                )((sym("result") if (ncap <= 1) else cons(sym("values"), results)))
                                        )(([sym("__xa_uniq"), runiq, input] if ((ncap <= 1) and (not (runiq is None))) else input))
                                )((bexpr0 if (copies is None) else [sym("let"), copies, bexpr0]))
                        )((None if (ncap <= 1) else xa_contract_result_names(ncap, 0, None)))
                )((8 if (retcnt > 8) else retcnt))
        )((head(body) if (tail(body) is None) else cons(sym("let"), cons(None, body))))
    )
    body2 = (
        body1
        if (decs is None)
        else (
            lambda inner1:
                [xa_wrap_decreases_loop(reverse(decs), fname, inner1)]
        )((head(body1) if (tail(body1) is None) else cons(sym("let"), cons(None, body1))))
    )
    if (reqs is None):
        return body2
    else:
        inner2 = (head(body2) if (tail(body2) is None) else cons(sym("let"), cons(None, body2)))
        return [xa_wrap_requires_loop(reverse(reqs), fname, inner2)]

# Checks whether any typed parameter default expression contains macro/sugar forms needing expansion.
def xa_mac_params_need_p(ps):
    if (ps is None):
        return None
    else:
        p = head(ps)
        if (pairp(p) and pairp(tail(p)) and pairp(tail(tail(p)))):
            if al_truthy(xa_mac_has_match_loop([nth(2, p)])):
                return True
            else:
                return xa_mac_params_need_p(tail(ps))
        else:
            return xa_mac_params_need_p(tail(ps))

# Checks whether a compound return-type or refinement expression contains sugar forms needing expansion.
def xa_mac_ret_needs_p(hasret, rawret):
    if (hasret is None):
        return None
    elif pairp(rawret):
        return xa_mac_has_match_loop([rawret])
    else:
        return None

# Whole-program fast path deciding whether the struct/data/match/sugar expansion pass can be skipped.
def xa_mac_top_needs_p(forms):
    if (forms is None):
        return None
    else:
        f = head(forms)
        if (pairp(f) and symbolp(head(f))):
            hn = string_downcase(str(head(f)))
            if (al_equal(hn, "defstruct") or
                al_equal(hn, "struct") or
                al_equal(hn, "data") or
                al_equal(hn, "type") or
                al_equal(hn, "trait") or
                al_equal(hn, "impl") or
                al_equal(hn, "def") or
                al_equal(hn, "def-") or
                al_equal(hn, "__xa_mod_priv_meta") or
                al_equal(hn, "__xa_mod_top")):
                return True
            elif (al_equal(hn, "export") or
                al_equal(hn, "extern-c") or
                al_equal(hn, "export-c") or
                al_equal(hn, "__xa_type_meta") or
                al_equal(hn, "__xa_struct_meta") or
                al_equal(hn, "__xa_data_meta")):
                return xa_mac_top_needs_p(tail(forms))
            elif (al_equal(hn, "defun") or al_equal(hn, "defun-local")):
                sig = xa_split_defun_sig(tail(tail(tail(f))))
                if (pairp(nth(1, f)) or
                    al_truthy(xa_mac_has_match_loop(nth(4, sig))) or
                    al_truthy(nth(2, sig)) or
                    al_truthy(xa_mac_params_need_p(nth(2, f))) or
                    al_truthy(xa_mac_ret_needs_p(head(sig), nth(1, sig)))):
                    return True
                else:
                    return xa_mac_top_needs_p(tail(forms))
            elif al_truthy(xa_mac_has_match_loop([f])):
                return True
            else:
                return xa_mac_top_needs_p(tail(forms))
        elif al_truthy(xa_mac_has_match_loop([f])):
            return True
        else:
            return xa_mac_top_needs_p(tail(forms))

# Extracts the field name symbol from a bare `f` or typed `(f T)` struct/variant field specification.
def xa_mac_field_name(spec):
    if pairp(spec):
        return head(spec)
    else:
        return spec

# Extracts and normalizes a field's optional type annotation within the active type and generic scope.
def xa_mac_field_type_in(spec, stbl, tpset):
    if (pairp(spec) and pairp(tail(spec))):
        _vchk = xa_chk_not_values_type(nth(1, spec))
        return xa_norm_type_in(nth(1, spec), stbl, None, tpset, None)
    else:
        return 0

# Rejects a `(values ...)` annotation on a parameter, binder or field: it is only valid as a function return type.
def xa_chk_not_values_type(rawt):
    if (pairp(rawt) and symbolp(head(rawt)) and al_equal(string_downcase(str(head(rawt))), "values")):
        raise RuntimeError(("Type error: (values ...) is only allowed as a return type, got " + format_sexp(rawt)))
    else:
        return True

# Heuristic identifying type expressions in 2-element lists to disambiguate `(defstruct S (x T))` vs
# `(defstruct S (x y))`.
def xa_mac_field_texpr_p_in(texpr, stbl, tpset):
    if al_truthy(xa_is_type_expr_loop([cons(texpr, None)], stbl, None, tpset, None, True)):
        return True
    elif (pairp(texpr) and al_truthy(xa_proper_list_p(texpr)) and symbolp(head(texpr))):
        return True
    elif symbolp(texpr):
        nm = string_downcase(str(texpr))
        if (string_find(nm, "/", 0) >= 0):
            return True
        elif (not (stbl is None)):
            return (
                al_bool((not (xa_sb_has_p(nm, stbl) is None))) or
                (
                    al_bool((not (xa_sb_has_p(("__data_type:" + nm), stbl) is None))) or
                    al_bool((not (xa_sb_has_p(("__typ_decl:" + nm), stbl) is None)))
                )
            )
        else:
            return None
    else:
        return None

# Extracts field specs from either `(defstruct S (f1 f2))` or `(defstruct S (f1 T1) (f2 T2))` syntax.
def xa_mac_struct_fields_in_with(form, stbl, tpset):
    r2 = tail(tail(form))
    if (r2 is None):
        return None
    else:
        f0 = head(r2)
        if (tail(r2) is None):
            if (f0 is None):
                return None
            elif pairp(f0):
                if (symbolp(head(f0)) and
                    pairp(tail(f0)) and
                    (tail(tail(f0)) is None) and
                    al_truthy(xa_mac_field_texpr_p_in(nth(1, f0), stbl, tpset))):
                    return r2
                else:
                    return f0
            else:
                return r2
        else:
            return r2

# Deterministic polynomial hash (mod 100000) seeding an ADT's variant discriminant base tag.
def xa_data_str_hash(s, i, n, acc):
    if (i >= n):
        return acc
    else:
        return xa_data_str_hash(s, (i + 1), n, (((acc * 31) + al_at(s, i)) % 100000))

# Linear-probing allocator assigning each ADT a collision-free 64-tag discriminant range starting at 1000.
def xa_data_alloc_base_loop(h, cnt, stbl):
    if (cnt >= 100000):
        raise RuntimeError("Data error: exhausted ADT tag space")
    else:
        base = (1000 + (h * 64))
        if (xa_sb_has_p(("__data_base:" + str(base)), stbl) is None):
            return base
        else:
            return xa_data_alloc_base_loop(((h + 1) % 100000), (cnt + 1), stbl)

# Allocates a unique base integer tag for an ADT from its lowercased name. Under separate compilation the linker pins
# the base (`__data_base_pin:<name>`, seeded from `__xa_data_base`) to the whole-program allocation, failing closed if
# another type already holds that base in this unit.
def xa_data_alloc_base_tag(tname, stbl):
    low = string_downcase(tname)
    pin = xa_avl_get(("__data_base_pin:" + low), stbl)
    if (pin is None):
        return xa_data_alloc_base_loop(xa_data_str_hash(low, 0, al_len(low), 7), 0, stbl)
    else:
        owner = xa_avl_get(("__data_base:" + str(tail(pin))), stbl)
        if (owner is None):
            return tail(pin)
        else:
            raise RuntimeError(("Data error: pinned ADT tag base " + (str(tail(pin)) + (" of " + (low + (" is taken by " + tail(owner)))))))

# Collects and validates normalized field types for a struct or ADT variant.
def xa_mac_struct_ftypes_in(fields, stbl, tpset, acc):
    if (fields is None):
        return reverse(acc)
    else:
        return xa_mac_struct_ftypes_in(tail(fields), stbl, tpset, cons(xa_mac_field_type_in(head(fields), stbl, tpset), acc))

# Collects raw surface field type expressions for generic instantiation and static typechecking.
def xa_mac_struct_rawftypes(fields, acc):
    if (fields is None):
        return reverse(acc)
    else:
        sp = head(fields)
        rt = (nth(1, sp) if (pairp(sp) and pairp(tail(sp))) else 0)
        return xa_mac_struct_rawftypes(tail(fields), cons(rt, acc))

# Validates that every struct/variant field spec is either a bare symbol or a 2-element
# proper list `(field type)` with a symbol name, rejecting malformed or duplicate fields.
def xa_mac_validate_fields(fields, pfx, ctx, seen):
    if (fields is None):
        return True
    elif (not pairp(fields)):
        raise RuntimeError((pfx + (": malformed field list in " + ctx)))
    else:
        sp = head(fields)
        if (not (symbolp(sp) or
            (pairp(sp) and symbolp(head(sp)) and pairp(tail(sp)) and (tail(tail(sp)) is None)))):
            raise RuntimeError((pfx + (": invalid field specification in " + ctx)))
        else:
            fnm = string_downcase(str((head(sp) if pairp(sp) else sp)))
            if (not (xa_sb_has_p(fnm, seen) is None)):
                raise RuntimeError((pfx + (": duplicate field name " + (fnm + (" in " + ctx)))))
            else:
                return xa_mac_validate_fields(tail(fields), pfx, ctx, xa_sb_put(fnm, True, seen))

# Validates up to 64 ADT variants (forbidding `nil`/`t`/`_`) and constructs variant tag and field metadata.
def xa_mac_data_build_vmeta_in(tname, vars, base, idx, acc, racc, stbl, tpset):
    if (vars is None):
        return cons(reverse(acc), reverse(racc))
    elif (not pairp(vars)):
        raise RuntimeError(("Data error: malformed data declaration in " + tname))
    elif (idx >= 64):
        raise RuntimeError(("Data error: too many variants (max 64) in " + tname))
    else:
        v = head(vars)
        if (not (symbolp(v) or (pairp(v) and al_truthy(xa_proper_list_p(v)) and symbolp(head(v))))):
            raise RuntimeError(("Data error: invalid variant spec in " + tname))
        else:
            vname = (string_downcase(str(v)) if symbolp(v) else string_downcase(str(head(v))))
            if (al_equal(vname, "nil") or al_equal(vname, "t") or al_equal(vname, "_")):
                raise RuntimeError(("Data error: reserved variant name " + vname))
            else:
                fspecs = (tail(v) if pairp(v) else None)
                _fchk = xa_mac_validate_fields(fspecs, "Data error", (tname + ("/" + vname)), None)
                fnames = xa_mac_struct_fnames(fspecs, None)
                ftypes = xa_mac_struct_ftypes_in(fspecs, stbl, tpset, None)
                rawftypes = xa_mac_struct_rawftypes(fspecs, None)
                entry = [vname, (base + idx), fnames, ftypes]
                return xa_mac_data_build_vmeta_in(tname, tail(vars), base, (idx + 1), cons(entry, acc), cons(cons(vname, rawftypes), racc), stbl, tpset)

# Registers every ADT variant in the macro table under `"__data_var:<vname>"`, rejecting duplicate variant names.
def xa_mac_data_put_vars(vmeta, tname, base, allv, stbl):
    if (vmeta is None):
        return stbl
    else:
        ent = head(vmeta)
        vname = head(ent)
        vkey = ("__data_var:" + vname)
        if (not (xa_sb_has_p(vkey, stbl) is None)):
            raise RuntimeError(("Data error: duplicate variant name " + vname))
        else:
            tagk = nth(1, ent)
            fnames = nth(2, ent)
            ftypes = nth(3, ent)
            vrec = [tname, base, tagk, fnames, ftypes, allv]
            return xa_mac_data_put_vars(tail(vmeta), tname, base, allv, xa_avl_put(vkey, vrec, stbl))

# Rejects a user `struct`/`data` name that is empty, starts with `!`, or is a builtin type name, which annotations
# would never resolve to (`i64` stays the builtin) yet generated constructors and guards would silently use.
def xa_chk_user_type_name(nm, pfx):
    if (al_equal(al_len(nm), 0) or al_equal(al_at(nm, 0), 33) or al_truthy(xa_builtin_type_name_p(nm))):
        raise RuntimeError((pfx + (": cannot redefine builtin type " + nm)))
    else:
        return True

# Recognizes builtin names used in compiler-generated struct/ADT helpers that must switch to `__xa_b_*` if shadowed.
def xa_mac_shad_bi_p(nm):
    return xa_str_in(nm, "vec", "vecp", "vec-len", "vec-ref", "vec-set", "eq", "fx=", "numberp", ">=", "<", "error")

# Marks a shadowed builtin name inside `stbl` so generated struct/ADT helpers emit its unshadowable `__xa_b_` alias.
def xa_mac_mark_shad_bi(nm, stbl):
    if ((not (nm is None)) and al_truthy(xa_mac_shad_bi_p(nm))):
        return xa_avl_put(("__shad_bi:" + nm), True, stbl)
    else:
        return stbl

# Records accessor and updater names that can shadow builtins in generated helpers.
def xa_mac_mark_field_shad(owner, fields, isstruct, stbl):
    if (pairp(fields) is None):
        return stbl
    else:
        field = xa_mac_field_name(head(fields))
        name = (string_downcase(str(field)) if symbolp(field) else None)
        s1 = (stbl if (name is None) else xa_mac_mark_shad_bi((owner + ("-" + name)), stbl))
        s2 = (
            xa_mac_mark_shad_bi((owner + ("-with-" + name)), s1)
            if (al_truthy(isstruct) and al_truthy(name))
            else s1
        )
        return xa_mac_mark_field_shad(owner, tail(fields), isstruct, s2)

# Records variant constructor, predicate and accessor names that shadow generated helper builtins.
def xa_mac_mark_data_shad(vars, stbl):
    if (pairp(vars) is None):
        return stbl
    else:
        v = head(vars)
        vs = (string_downcase(str(v)) if symbolp(v) else (string_downcase(str(head(v))) if (pairp(v) and symbolp(head(v))) else None))
        s1 = xa_mac_mark_shad_bi(vs, stbl)
        s2 = (s1 if (vs is None) else xa_mac_mark_shad_bi((vs + "-p"), s1))
        s3 = (xa_mac_mark_field_shad(vs, tail(v), None, s2) if (al_truthy(vs) and pairp(v)) else s2)
        return xa_mac_mark_data_shad(tail(vars), s3)

# Returns the builtin symbol `nm`, or its unshadowable `__xa_b_<nm>` alias whenever user code shadows `nm`.
def xa_mac_bi_sym(nm, stbl):
    if (not (xa_sb_has_p(("__shad_bi:" + nm), stbl) is None)):
        return string_to_symbol(("__xa_b_" + nm))
    else:
        return string_to_symbol(nm)

# Pass 1 of type collection: registers struct/data headers, cross-module metas, and generic type params for
# mutual recursion.
def xa_mac_collect_hdrs(forms, stbl, alltp):
    if (forms is None):
        return xa_avl_put("__all_tparams", alltp, stbl)
    else:
        f = head(forms)
        if (pairp(f) and symbolp(head(f))):
            hn = str(head(f))
            if (al_equal(hn, "defstruct") or al_equal(hn, "struct")):
                if (pairp(tail(f)) is None):
                    raise RuntimeError("Struct error: expected struct name")
                else:
                    hinfo = xa_parse_type_hdr(nth(1, f), "Struct error")
                    nstr = nth(0, hinfo)
                    _bchk = xa_chk_user_type_name(nstr, "Struct error")
                    _dupchk = (raise_err(("Struct error: type " + (nstr + " conflicts with existing data type"))) if (not (xa_sb_has_p(("__data_type:" + nstr), stbl) is None)) else (raise_err(("Struct error: duplicate struct type " + nstr)) if (not (xa_sb_has_p(("__typ_decl:" + nstr), stbl) is None)) else True))
                    ntparams = nth(1, hinfo)
                    tparams = nth(2, hinfo)
                    st1 = xa_avl_put(("__typ_decl:" + nstr), [None, ntparams, tparams], stbl)
                    return xa_mac_collect_hdrs(tail(forms), st1, xa_str_list_to_avl(tparams, alltp))
            elif al_equal(hn, "data"):
                if (pairp(tail(f)) is None):
                    raise RuntimeError("Data error: expected type name")
                else:
                    hinfo = xa_parse_type_hdr(nth(1, f), "Data error")
                    tname = nth(0, hinfo)
                    _bchk = xa_chk_user_type_name(tname, "Data error")
                    ntparams = nth(1, hinfo)
                    tparams = nth(2, hinfo)
                    if (not (xa_sb_has_p(("__data_type:" + tname), stbl) is None)):
                        raise RuntimeError(("Data error: duplicate data type " + tname))
                    elif (not (xa_sb_has_p(("__typ_decl:" + tname), stbl) is None)):
                        raise RuntimeError(("Data error: type " + (tname + " conflicts with existing struct type")))
                    else:
                        base = xa_data_alloc_base_tag(tname, stbl)
                        st0 = xa_avl_put(("__data_base:" + str(base)), tname, stbl)
                        st1 = xa_avl_put(("__data_type:" + tname), [tname, base, None, ntparams, tparams, None], st0)
                        st2 = xa_avl_put(("__typ_decl:" + tname), [True, ntparams, tparams], st1)
                        st3 = xa_mac_mark_data_shad(tail(tail(f)), st2)
                        return xa_mac_collect_hdrs(tail(forms), st3, xa_str_list_to_avl(tparams, alltp))
            elif (al_equal(hn, "def") or
                al_equal(hn, "defun") or
                al_equal(hn, "def-") or
                al_equal(hn, "defun-local")):
                fnm = (xa_def_hdr_name(nth(1, f)) if pairp(tail(f)) else None)
                st1 = (stbl if (fnm is None) else xa_mac_mark_shad_bi(string_downcase(str(fnm)), stbl))
                return xa_mac_collect_hdrs(tail(forms), st1, alltp)
            elif al_equal(hn, "__xa_struct_meta"):
                nstr = nth(1, f)
                ntparams = (nth(4, f) if (pairp(tail(tail(tail(tail(f))))) and numberp(nth(4, f))) else 0)
                tparams = (nth(6, f) if pairp(tail(tail(tail(tail(tail(tail(f))))))) else None)
                st1 = xa_avl_put(("__typ_decl:" + nstr), [None, ntparams, tparams], stbl)
                return xa_mac_collect_hdrs(tail(forms), st1, xa_str_list_to_avl(tparams, alltp))
            elif al_equal(hn, "__xa_data_meta"):
                tname = nth(1, f)
                ntparams = (nth(4, f) if (pairp(tail(tail(tail(tail(f))))) and numberp(nth(4, f))) else 0)
                tparams = (nth(5, f) if pairp(tail(tail(tail(tail(tail(f)))))) else None)
                st1 = xa_avl_put(("__typ_decl:" + tname), [True, ntparams, tparams], stbl)
                return xa_mac_collect_hdrs(tail(forms), st1, xa_str_list_to_avl(tparams, alltp))
            else:
                return xa_mac_collect_hdrs(tail(forms), stbl, alltp)
        else:
            return xa_mac_collect_hdrs(tail(forms), stbl, alltp)

# Pass 2 of type collection: validates struct fields and ADT variants against all headers and fills the macro table.
def xa_mac_collect_bodies(forms, stbl):
    if (forms is None):
        return stbl
    else:
        f = head(forms)
        if (pairp(f) and symbolp(head(f))):
            hn = str(head(f))
            if (al_equal(hn, "defstruct") or al_equal(hn, "struct")):
                _pchk = (
                    True
                    if (al_truthy(xa_proper_list_p(f)) and pairp(tail(f)))
                    else raise_err("Struct error: malformed struct form")
                )
                hinfo = xa_parse_type_hdr(nth(1, f), "Struct error")
                nstr = nth(0, hinfo)
                ntparams = nth(1, hinfo)
                tparams = nth(2, hinfo)
                tpset = xa_str_list_to_avl(tparams, None)
                fields = xa_mac_struct_fields_in_with(f, stbl, tpset)
                _fchk = xa_mac_validate_fields(fields, "Struct error", nstr, None)
                ftypes = xa_mac_struct_ftypes_in(fields, stbl, tpset, None)
                isf64raw = (xa_typ_all_f64_fields_p(ftypes) if al_equal(ntparams, 0) else None)
                isi64raw = (
                    None
                    if al_truthy(isf64raw)
                    else (xa_typ_all_i64_fields_p(ftypes) if al_equal(ntparams, 0) else None)
                )
                rk = (sym("f64") if al_truthy(isf64raw) else (sym("i64") if al_truthy(isi64raw) else None))
                tag = string_to_symbol(("__struct_" + nstr))
                nf = xa_list_len(fields)
                st1 = xa_mac_mark_field_shad(nstr, fields, True, stbl)
                st2 = (st1 if (rk is None) else xa_avl_put(("__struct_raw:" + nstr), rk, st1))
                return xa_mac_collect_bodies(tail(forms), xa_avl_put(nstr, cons(tag, nf), st2))
            elif al_equal(hn, "data"):
                hinfo = xa_parse_type_hdr(nth(1, f), "Data error")
                tname = nth(0, hinfo)
                ntparams = nth(1, hinfo)
                tparams = nth(2, hinfo)
                tpset = xa_str_list_to_avl(tparams, None)
                drec = tail(xa_avl_get(("__data_type:" + tname), stbl))
                base = nth(1, drec)
                vres = xa_mac_data_build_vmeta_in(tname, tail(tail(f)), base, 0, None, None, stbl, tpset)
                vmeta = head(vres)
                rawvars = tail(vres)
                __th_1 = stbl
                __th_2 = xa_avl_put(("__data_type:" + tname), [tname, base, vmeta, ntparams, tparams, rawvars], __th_1)
                __th_3 = xa_mac_data_put_vars(vmeta, tname, base, vmeta, __th_2)
                return xa_mac_collect_bodies(tail(forms), __th_3)
            else:
                return xa_mac_collect_bodies(tail(forms), stbl)
        else:
            return xa_mac_collect_bodies(tail(forms), stbl)

# Two-pass entry point collecting all `defstruct`/`struct`/`data` declarations before macro expansion.
def xa_mac_collect_structs(forms, stbl):
    st1 = xa_mac_collect_hdrs(forms, stbl, None)
    return xa_mac_collect_bodies(forms, st1)

# Extracts the ordered list of field name symbols from a struct or variant field-spec list.
def xa_mac_struct_fnames(fields, acc):
    if (fields is None):
        return reverse(acc)
    else:
        return xa_mac_struct_fnames(tail(fields), cons(xa_mac_field_name(head(fields)), acc))

# Converts struct/variant field specs into typed formal parameters for the generated constructor.
def xa_mac_struct_mk_params(fields, acc):
    if (fields is None):
        return reverse(acc)
    else:
        sp = head(fields)
        item = ([head(sp), nth(1, sp)] if (pairp(sp) and pairp(tail(sp))) else xa_mac_field_name(sp))
        return xa_mac_struct_mk_params(tail(fields), cons(item, acc))

# Rebuilds a raw-i64 struct around one replacement so updaters use the constructor's signed-range checks.
def xa_mac_raw_i64_update_fields(i, count, updated, acc):
    if (i > count):
        return reverse(acc)
    else:
        return xa_mac_raw_i64_update_fields((i + 1), count, updated, cons((sym("nv") if al_equal(i, updated) else [sym("__xa_raw_i64_ref"), sym("v"), i]), acc))

# Wraps a generated struct/ADT function name with generic type parameters when `tpsyms` is non-empty.
def xa_mac_gen_hdr(sym0, tpsyms):
    if (tpsyms is None):
        return sym0
    else:
        return cons(sym0, tpsyms)

# Collects the `!e` effect-parameter symbols of a generated type header, in declaration order.
def xa_mac_gen_eff_syms(tpsyms, acc):
    if (tpsyms is None):
        return reverse(acc)
    else:
        return xa_mac_gen_eff_syms(tail(tpsyms), (cons(head(tpsyms), acc) if stringp(xa_eff_token_name(head(tpsyms))) else acc))

# Capability annotation a generated struct/ADT helper carries: the type's own effect parameters, so an
# effect-carrying field may be constructed, read, or updated without `!dyn`; `nil` when there are none.
def xa_mac_gen_caps(tpsyms):
    es = xa_mac_gen_eff_syms(tpsyms, None)
    if (es is None):
        return None
    elif (tail(es) is None):
        return head(es)
    else:
        return es

# Builds one generated struct/ADT helper `defun` with a return type, inserting the effect-parameter
# capability annotation only when the type declares effect parameters. Used for the helpers that BIND an
# effect-carrying field value (constructors and updaters), whose parameter would otherwise escape into the
# built value without a declared effect variable.
def xa_mac_gen_defun(sym0, tpsyms, params, rett, body):
    caps = xa_mac_gen_caps(tpsyms)
    if (caps is None):
        return [sym("defun"), xa_mac_gen_hdr(sym0, tpsyms), params, sym("->"), rett, body]
    else:
        return [sym("defun"), xa_mac_gen_hdr(sym0, tpsyms), params, sym("->"), rett, caps, body]

# Builds one generated struct/ADT READER `defun` (a field accessor) with a return type and no capability
# annotation: reading a field is pure even when the type carries effect parameters, so
# `(def get-name ((r (Router !io))) -> str (Router-name r))` stays a pure function. The `!e` parameters stay
# in the header so the field type may still name them, which keeps CALLING the extracted callback checked.
def xa_mac_gen_defun_pure(sym0, tpsyms, params, rett, body):
    return [sym("defun"), xa_mac_gen_hdr(sym0, tpsyms), params, sym("->"), rett, body]

# Generates typed `<struct>-<field>` accessor and `<struct>-with-<field>` updater `defun`s using raw or boxed ops.
def xa_mac_struct_field_fns(nstr, ptsym, tpsyms, fields, idx, accop, setop, tag, nf, acc):
    if (fields is None):
        return acc
    else:
        sp = head(fields)
        fstr = string_downcase(str(xa_mac_field_name(sp)))
        accsym = string_to_symbol((nstr + ("-" + fstr)))
        updsym = string_to_symbol((nstr + ("-with-" + fstr)))
        hastyp = (pairp(sp) and pairp(tail(sp)))
        accfn = (
            xa_mac_gen_defun_pure(accsym, tpsyms, [[sym("v"), ptsym]], nth(1, sp), [accop, sym("v"), idx])
            if al_truthy(hastyp)
            else [sym("defun"), xa_mac_gen_hdr(accsym, tpsyms), [[sym("v"), ptsym]], [accop, sym("v"), idx]]
        )
        upd_body = (
            cons(
                sym("__xa_raw_i64_struct"),
                cons([sym("quote"), tag], xa_mac_raw_i64_update_fields(1, nf, idx, None))
            )
            if al_eq(accop, sym("__xa_raw_i64_ref"))
            else [setop, sym("v"), idx, sym("nv")]
        )
        updfn = (
            xa_mac_gen_defun(updsym, tpsyms, [[sym("v"), ptsym], [sym("nv"), nth(1, sp)]], ptsym, upd_body)
            if al_truthy(hastyp)
            else [
                sym("defun"),
                xa_mac_gen_hdr(updsym, tpsyms),
                [[sym("v"), ptsym], sym("nv")],
                sym("->"),
                ptsym,
                upd_body
            ]
        )
        return xa_mac_struct_field_fns(nstr, ptsym, tpsyms, tail(fields), (idx + 1), accop, setop, tag, nf, cons(updfn, cons(accfn, acc)))

# Expands `defstruct`/`struct` into `__xa_struct_meta`, constructor (raw-f64/raw-i64 when eligible),
# predicate, and accessors.
def xa_mac_expand_defstruct(form, stbl, acc):
    hdr = nth(1, form)
    hinfo = xa_parse_type_hdr(hdr, "Struct error")
    nstr = nth(0, hinfo)
    ntparams = nth(1, hinfo)
    tparams = nth(2, hinfo)
    tpsyms = (tail(hdr) if pairp(hdr) else None)
    tpset = xa_str_list_to_avl(tparams, None)
    fields = xa_mac_struct_fields_in_with(form, stbl, tpset)
    tag = string_to_symbol(("__struct_" + nstr))
    nf = xa_list_len(fields)
    fnames = xa_mac_struct_fnames(fields, None)
    ftypes = xa_mac_struct_ftypes_in(fields, stbl, tpset, None)
    rawftypes = xa_mac_struct_rawftypes(fields, None)
    ptsym = hdr
    isf64raw = (xa_typ_all_f64_fields_p(ftypes) if al_equal(ntparams, 0) else None)
    isi64raw = (
        None
        if al_truthy(isf64raw)
        else (xa_typ_all_i64_fields_p(ftypes) if al_equal(ntparams, 0) else None)
    )
    vrefop = xa_mac_bi_sym("vec-ref", stbl)
    vsetop = xa_mac_bi_sym("vec-set", stbl)
    accop = (sym("__xa_raw_f64_ref") if al_truthy(isf64raw) else (sym("__xa_raw_i64_ref") if al_truthy(isi64raw) else vrefop))
    mkop = (sym("__xa_raw_f64_struct") if al_truthy(isf64raw) else (sym("__xa_raw_i64_struct") if al_truthy(isi64raw) else xa_mac_bi_sym("vec", stbl)))
    metafn = [sym("__xa_struct_meta"), nstr, nf, ftypes, ntparams, rawftypes, tparams]
    mp = xa_split_mod_prefix(nstr)
    mksym = string_to_symbol((head(mp) + ("make-" + tail(mp))))
    predsym = string_to_symbol((nstr + "-p"))
    mkparams = xa_mac_struct_mk_params(fields, None)
    mkbody = cons(mkop, cons([sym("quote"), tag], fnames))
    mkfn = xa_mac_gen_defun(mksym, tpsyms, mkparams, ptsym, mkbody)
    predbody = ([sym("__xa_raw_f64_struct_p"), sym("v"), nf, [sym("quote"), tag]] if al_truthy(isf64raw) else ([sym("__xa_raw_i64_struct_p"), sym("v"), nf, [sym("quote"), tag]] if al_truthy(isi64raw) else [
        sym("and"),
        [sym("__xa_plain_vec_p"), sym("v")],
        [
            sym("and"),
            [xa_mac_bi_sym("fx=", stbl), [xa_mac_bi_sym("vec-len", stbl), sym("v")], (nf + 1)],
            [xa_mac_bi_sym("eq", stbl), [vrefop, sym("v"), 0], [sym("quote"), tag]]
        ]
    ]))
    predfn = [sym("defun"), predsym, [sym("v")], sym("->"), sym("bool"), predbody]
    return xa_mac_struct_field_fns(nstr, ptsym, tpsyms, fields, 1, accop, vsetop, tag, nf, cons(predfn, cons(mkfn, cons(metafn, acc))))

# Generates tag-and-length-checked `<variant>-<field>` accessor `defun`s for each field of an ADT variant.
def xa_mac_data_field_fns(vname, tsym, tpsyms, tagk, nf, fspecs, idx, tpset, stbl, acc):
    if (fspecs is None):
        return acc
    else:
        sp = head(fspecs)
        fstr = string_downcase(str(xa_mac_field_name(sp)))
        accsym = string_to_symbol((vname + ("-" + fstr)))
        ftyp = xa_mac_field_type_in(sp, None, tpset)
        rawt = (nth(1, sp) if (pairp(sp) and pairp(tail(sp))) else None)
        istv = (
            al_bool((not (tpset is None))) and
            (symbolp(rawt) and al_bool((not (xa_sb_has_p(string_downcase(str(rawt)), tpset) is None))))
        )
        hastyp = (
            (
                (True if (not al_equal(ftyp, 0)) else (istv if al_truthy(istv) else pairp(rawt)))
                if pairp(tail(sp))
                else None
            )
            if pairp(sp)
            else None
        )
        vrefop = xa_mac_bi_sym("vec-ref", stbl)
        chk = [
            sym("if"),
            [
                sym("and"),
                [xa_mac_bi_sym("vecp", stbl), sym("x")],
                [
                    sym("and"),
                    [xa_mac_bi_sym("fx=", stbl), [xa_mac_bi_sym("vec-len", stbl), sym("x")], (nf + 1)],
                    [xa_mac_bi_sym("eq", stbl), [vrefop, sym("x"), 0], tagk]
                ]
            ],
            [vrefop, sym("x"), idx],
            [sym("__xa_b_error"), ("ADT accessor tag mismatch: " + (vname + ("-" + fstr)))]
        ]
        accfn = (
            xa_mac_gen_defun_pure(accsym, tpsyms, [[sym("x"), tsym]], rawt, chk)
            if al_truthy(hastyp)
            else [sym("defun"), xa_mac_gen_hdr(accsym, tpsyms), [[sym("x"), tsym]], chk]
        )
        return xa_mac_data_field_fns(vname, tsym, tpsyms, tagk, nf, tail(fspecs), (idx + 1), tpset, stbl, cons(accfn, acc))

# Generates variant constructors, `<variant>-p` predicates, and field accessors for all variants of an ADT.
def xa_mac_data_expand_vars(vars, tsym, tpsyms, base, idx, tpset, stbl, acc):
    if (vars is None):
        return acc
    else:
        v = head(vars)
        vname = (string_downcase(str(v)) if symbolp(v) else string_downcase(str(head(v))))
        fspecs = (None if symbolp(v) else tail(v))
        tagk = (base + idx)
        m = xa_list_len(fspecs)
        fnames = xa_mac_struct_fnames(fspecs, None)
        mkparams = xa_mac_struct_mk_params(fspecs, None)
        vsym = string_to_symbol(vname)
        vpredsym = string_to_symbol((vname + "-p"))
        mkbody = (
            [sym("__xa_vec_lit"), tagk]
            if al_num_eq(m, 0)
            else cons(xa_mac_bi_sym("vec", stbl), cons(tagk, fnames))
        )
        mkfn = xa_mac_gen_defun(vsym, tpsyms, mkparams, tsym, mkbody)
        vpredfn = [
            sym("defun"),
            vpredsym,
            [sym("x")],
            sym("->"),
            sym("bool"),
            [
                sym("if"),
                [xa_mac_bi_sym("vecp", stbl), sym("x")],
                [
                    sym("if"),
                    [xa_mac_bi_sym("fx=", stbl), [xa_mac_bi_sym("vec-len", stbl), sym("x")], (m + 1)],
                    [xa_mac_bi_sym("eq", stbl), [xa_mac_bi_sym("vec-ref", stbl), sym("x"), 0], tagk],
                    None
                ],
                None
            ]
        ]
        acc1 = xa_mac_data_field_fns(vname, tsym, tpsyms, tagk, m, fspecs, 1, tpset, stbl, cons(vpredfn, cons(mkfn, acc)))
        return xa_mac_data_expand_vars(tail(vars), tsym, tpsyms, base, (idx + 1), tpset, stbl, acc1)

# Expands a `data` ADT declaration into `__xa_data_meta`, tag-range predicate `<type>-p`, and all variant helpers.
def xa_mac_expand_data(form, stbl, acc):
    hdr = nth(1, form)
    hinfo = xa_parse_type_hdr(hdr, "Data error")
    tname = nth(0, hinfo)
    dhit = xa_avl_get(("__data_type:" + tname), stbl)
    drec = tail(dhit)
    base = nth(1, drec)
    vmeta = nth(2, drec)
    ntparams = nth(3, drec)
    tparams = nth(4, drec)
    tpsyms = (tail(hdr) if pairp(hdr) else None)
    rawvars = nth(5, drec)
    tpset = xa_str_list_to_avl(tparams, None)
    nvars = xa_list_len(vmeta)
    tsym = hdr
    predsym = string_to_symbol((tname + "-p"))
    metafn = [sym("__xa_data_meta"), tname, base, vmeta, ntparams, tparams, rawvars]
    geop = xa_mac_bi_sym(">=", stbl)
    predfn = [
        sym("defun"),
        predsym,
        [sym("x")],
        sym("->"),
        sym("bool"),
        [
            sym("if"),
            [xa_mac_bi_sym("vecp", stbl), sym("x")],
            [
                sym("if"),
                [geop, [xa_mac_bi_sym("vec-len", stbl), sym("x")], 1],
                [
                    sym("let"),
                    [[sym("__dt"), [xa_mac_bi_sym("vec-ref", stbl), sym("x"), 0]]],
                    [
                        sym("if"),
                        [xa_mac_bi_sym("numberp", stbl), sym("__dt")],
                        [
                            sym("if"),
                            [geop, sym("__dt"), base],
                            [xa_mac_bi_sym("<", stbl), sym("__dt"), (base + nvars)],
                            None
                        ],
                        None
                    ]
                ],
                None
            ],
            None
        ]
    ]
    return xa_mac_data_expand_vars(tail(tail(form)), tsym, tpsyms, base, 0, tpset, stbl, cons(predfn, cons(metafn, acc)))

# Wraps multiple forms in `progn`, returning `nil` or the single form directly when no wrapper is needed.
def xa_mac_mk_progn(xs):
    if (xs is None):
        return None
    elif (tail(xs) is None):
        return head(xs)
    else:
        return cons(sym("progn"), xs)

# Right-folds a reversed list of test expressions into nested binary `(and ...)` forms.
def xa_mac_mk_and_loop(rxs, acc):
    if (rxs is None):
        return acc
    else:
        return xa_mac_mk_and_loop(tail(rxs), [sym("and"), head(rxs), acc])

# Conjoins pattern test expressions into nested `and` forms (`t` when empty).
def xa_mac_mk_and(xs):
    if (xs is None):
        return True
    elif (tail(xs) is None):
        return head(xs)
    else:
        rxs = reverse(xs)
        return xa_mac_mk_and_loop(tail(rxs), head(rxs))

# Checks whether any disjunct is constant `t` so `xa-mac-mk-or` can collapse the whole disjunction to `t`.
def xa_mac_has_true_p(xs):
    if (xs is None):
        return None
    elif al_eq(head(xs), True):
        return True
    else:
        return xa_mac_has_true_p(tail(xs))

# Right-folds a reversed list of test expressions into nested binary `(or ...)` forms.
def xa_mac_mk_or_loop(rxs, acc):
    if (rxs is None):
        return acc
    else:
        return xa_mac_mk_or_loop(tail(rxs), [sym("or"), head(rxs), acc])

# Disjoins pattern test expressions into nested `or` forms, collapsing to `t` if any branch is trivially true.
def xa_mac_mk_or(xs):
    if (xs is None):
        return None
    elif al_truthy(xa_mac_has_true_p(xs)):
        return True
    elif (tail(xs) is None):
        return head(xs)
    else:
        rxs = reverse(xs)
        return xa_mac_mk_or_loop(tail(rxs), head(rxs))

# Right-folds reversed `(list ...)` pattern elements into nested `(cons ... nil)` patterns.
def xa_mac_desugar_list_loop(rpats, acc):
    if (rpats is None):
        return acc
    else:
        return xa_mac_desugar_list_loop(tail(rpats), [sym("cons"), head(rpats), acc])

# Lowers a `(list p1 ... pn)` match pattern into nested `cons` patterns.
def xa_mac_desugar_list(pats):
    return xa_mac_desugar_list_loop(reverse(pats), None)

# Tests whether a pattern atom is a binding variable (excluding wildcard `_` and literals `nil`, `t`); `else`
# binds like any name, only a bare top-level `else` clause head is a catch-all (`xa-mac-norm-top-else`).
def xa_mac_pat_is_var_p(pat):
    if (symbolp(pat) is None):
        return None
    else:
        nm = string_downcase(str(pat))
        return (
            al_bool((not al_equal(nm, "_"))) and
            (al_bool((not al_equal(nm, "nil"))) and al_bool((not al_equal(nm, "t"))))
        )

# Explicit-stack walk testing whether a pattern contains any binding variables outside quoted literals.
def xa_mac_pat_has_vars_loop(stk):
    if (stk is None):
        return None
    else:
        p = head(stk)
        rem = tail(stk)
        if al_truthy(xa_mac_pat_is_var_p(p)):
            return True
        elif (pairp(p) is None):
            return xa_mac_pat_has_vars_loop(rem)
        else:
            hd = head(p)
            if (symbolp(hd) and
                (al_equal(string_downcase(str(hd)), "quote") or al_equal(str(hd), "__xa_vec_lit"))):
                return xa_mac_pat_has_vars_loop(rem)
            else:
                return xa_mac_pat_has_vars_loop(xa_rev_prepend(tail(p), rem))

# Predicate reporting whether a match pattern binds at least one variable.
def xa_mac_pat_has_vars_p(pat):
    return xa_mac_pat_has_vars_loop([pat])

# The user-form preflight reserves __xa_ binders before match expansion.
# Generated tests and projections can therefore call __xa_b_ aliases directly.
# Pairs each vector, struct, or ADT subpattern with its `__xa_b_vec-ref` projection expression.
def xa_mac_pt_vec_items(args, vs, idx, acc):
    if (args is None):
        return reverse(acc)
    else:
        return xa_mac_pt_vec_items(tail(args), vs, (idx + 1), cons(cons(head(args), [sym("__xa_b_vec-ref"), vs, idx]), acc))

# Pairs every alternative of an `or`-pattern with the same scrutinee symbol for test compilation.
def xa_mac_pt_or_items(args, vs, acc):
    if (args is None):
        return reverse(acc)
    else:
        return xa_mac_pt_or_items(tail(args), vs, cons(cons(head(args), vs), acc))

# Emits the tightest equality test (`__xa_b_null`, `__xa_b_eq` for symbols/fixnums, else `__xa_b_equal`)
# for a quote pattern.
def xa_mac_pt_quote(pat, qv, vexpr):
    if (qv is None):
        return [sym("__xa_b_null"), vexpr]
    elif (symbolp(qv) or (numberp(qv) and al_truthy(xa_fixnum_fits(qv)))):
        return [sym("__xa_b_eq"), vexpr, pat]
    else:
        return [sym("__xa_b_equal"), vexpr, pat]

# Explicit-stack continuation compiler lowering a `match` pattern to a boolean predicate over a scrutinee.
def xa_mac_pt_eval(pat, vexpr, allow_adt, kstk, stbl, gid):
    if (pat is None):
        return xa_mac_pt_cont([sym("__xa_b_null"), vexpr], allow_adt, kstk, stbl, gid)
    elif al_eq(pat, True):
        return xa_mac_pt_cont([sym("__xa_b_eq"), vexpr, [sym("quote"), True]], allow_adt, kstk, stbl, gid)
    elif numberp(pat):
        if al_truthy(xa_fixnum_fits(pat)):
            return xa_mac_pt_cont([sym("__xa_b_eq"), vexpr, pat], allow_adt, kstk, stbl, gid)
        else:
            return xa_mac_pt_cont([sym("__xa_b_equal"), vexpr, pat], allow_adt, kstk, stbl, gid)
    elif stringp(pat):
        return xa_mac_pt_cont([sym("__xa_b_equal"), vexpr, pat], allow_adt, kstk, stbl, gid)
    elif symbolp(pat):
        nm = string_downcase(str(pat))
        if al_equal(nm, "nil"):
            return xa_mac_pt_cont([sym("__xa_b_null"), vexpr], allow_adt, kstk, stbl, gid)
        elif al_equal(nm, "t"):
            return xa_mac_pt_cont([sym("__xa_b_eq"), vexpr, [sym("quote"), True]], allow_adt, kstk, stbl, gid)
        else:
            vhit = (xa_avl_get(("__data_var:" + nm), stbl) if al_truthy(allow_adt) else None)
            if (vhit is None):
                return xa_mac_pt_cont(True, allow_adt, kstk, stbl, gid)
            else:
                vrec = tail(vhit)
                nf = xa_list_len(nth(3, vrec))
                if (not al_equal(nf, 0)):
                    raise RuntimeError(("Match error: variant " + (nm + (" expects " + (str(nf) + " fields, got 0")))))
                else:
                    tagk = nth(2, vrec)
                    if symbolp(vexpr):
                        return xa_mac_pt_cont([
                            sym("and"),
                            [sym("__xa_b_vecp"), vexpr],
                            [
                                sym("and"),
                                [sym("__xa_b_fx="), [sym("__xa_b_vec-len"), vexpr], 1],
                                [sym("__xa_b_eq"), [sym("__xa_b_vec-ref"), vexpr, 0], tagk]
                            ]
                        ], allow_adt, kstk, stbl, gid)
                    else:
                        gp = xa_mac_gensym(gid)
                        vs = head(gp)
                        gid1 = tail(gp)
                        hdr = [
                            sym("and"),
                            [sym("__xa_b_vecp"), vs],
                            [
                                sym("and"),
                                [sym("__xa_b_fx="), [sym("__xa_b_vec-len"), vs], 1],
                                [sym("__xa_b_eq"), [sym("__xa_b_vec-ref"), vs, 0], tagk]
                            ]
                        ]
                        return xa_mac_pt_cont(hdr, allow_adt, cons([2, vs, vexpr], kstk), stbl, gid1)
    elif (pairp(pat) is None):
        return xa_mac_pt_cont([sym("__xa_b_equal"), vexpr, pat], allow_adt, kstk, stbl, gid)
    else:
        hd = head(pat)
        args = tail(pat)
        if (symbolp(hd) is None):
            raise RuntimeError("match: invalid pattern")
        else:
            hn = string_downcase(str(hd))
            if al_equal(hn, "quote"):
                return xa_mac_pt_cont(xa_mac_pt_quote(pat, head(args), vexpr), allow_adt, kstk, stbl, gid)
            elif al_equal(hn, "__xa_vec_lit"):
                return xa_mac_pt_cont([sym("__xa_b_equal"), vexpr, pat], allow_adt, kstk, stbl, gid)
            elif al_equal(hn, "list"):
                return xa_mac_pt_eval(xa_mac_desugar_list(args), vexpr, allow_adt, kstk, stbl, gid)
            else:
                return xa_mac_pt_compound(hn, args, vexpr, allow_adt, kstk, stbl, gid)

# Hoists a non-symbol scrutinee into a fresh gensym before compiling compound pattern tests so it evaluates once.
def xa_mac_pt_compound(hn, args, vexpr, allow_adt, kstk, stbl, gid):
    if symbolp(vexpr):
        return xa_mac_pt_compound_sym(hn, args, vexpr, allow_adt, kstk, stbl, gid)
    else:
        gp = xa_mac_gensym(gid)
        vs = head(gp)
        gid1 = tail(gp)
        return xa_mac_pt_compound_sym(hn, args, vs, allow_adt, cons([2, vs, vexpr], kstk), stbl, gid1)

# Compiles structural predicates for `cons`, `vec`, `or`, struct, and ADT variant patterns with arity checking.
def xa_mac_pt_compound_sym(hn, args, vs, allow_adt, kstk, stbl, gid):
    if al_equal(hn, "cons"):
        if (not al_equal(xa_list_len(args), 2)):
            raise RuntimeError("match: cons pattern expects 2 args")
        else:
            p1 = head(args)
            p2 = nth(1, args)
            fr = [0, [[sym("__xa_b_pairp"), vs]], [cons(p2, [sym("__xa_b_cdr"), vs])]]
            return xa_mac_pt_eval(p1, [sym("__xa_b_car"), vs], allow_adt, cons(fr, kstk), stbl, gid)
    elif al_equal(hn, "vec"):
        k = xa_list_len(args)
        hdr = [sym("and"), [sym("__xa_b_vecp"), vs], [sym("__xa_b_fx="), [sym("__xa_b_vec-len"), vs], k]]
        if (args is None):
            return xa_mac_pt_cont(hdr, allow_adt, kstk, stbl, gid)
        else:
            items = xa_mac_pt_vec_items(args, vs, 0, None)
            fr = [0, [hdr], tail(items)]
            return xa_mac_pt_eval(head(head(items)), tail(head(items)), allow_adt, cons(fr, kstk), stbl, gid)
    elif al_equal(hn, "or"):
        if (args is None):
            return xa_mac_pt_cont(None, allow_adt, kstk, stbl, gid)
        else:
            items = xa_mac_pt_or_items(args, vs, None)
            fr = [1, None, tail(items)]
            return xa_mac_pt_eval(head(head(items)), tail(head(items)), allow_adt, cons(fr, kstk), stbl, gid)
    else:
        shit = xa_avl_get(string_downcase(hn), stbl)
        if (shit is None):
            vhit = xa_avl_get(("__data_var:" + string_downcase(hn)), stbl)
            if (vhit is None):
                raise RuntimeError(("match: unknown pattern head: " + hn))
            else:
                vrec = tail(vhit)
                tagk = nth(2, vrec)
                nf = xa_list_len(nth(3, vrec))
                if (not al_equal(xa_list_len(args), nf)):
                    raise RuntimeError(("Match error: variant " + (string_downcase(hn) + (" expects " + (str(nf) + (" fields, got " + str(xa_list_len(args))))))))
                else:
                    hdr = [
                        sym("and"),
                        [sym("__xa_plain_vec_p"), vs],
                        [
                            sym("and"),
                            [sym("__xa_b_fx="), [sym("__xa_b_vec-len"), vs], (nf + 1)],
                            [sym("__xa_b_eq"), [sym("__xa_b_vec-ref"), vs, 0], tagk]
                        ]
                    ]
                    if (args is None):
                        return xa_mac_pt_cont(hdr, allow_adt, kstk, stbl, gid)
                    else:
                        items = xa_mac_pt_vec_items(args, vs, 1, None)
                        fr = [0, [hdr], tail(items)]
                        return xa_mac_pt_eval(head(head(items)), tail(head(items)), allow_adt, cons(fr, kstk), stbl, gid)
        else:
            tag = head(tail(shit))
            nf = tail(tail(shit))
            rhit = xa_avl_get(("__struct_raw:" + string_downcase(hn)), stbl)
            rk = (None if (rhit is None) else tail(rhit))
            if (not al_equal(xa_list_len(args), nf)):
                raise RuntimeError(("match: wrong arity for struct " + hn))
            else:
                hdr = ([sym("__xa_raw_f64_struct_p"), vs, nf, [sym("quote"), tag]] if al_eq(rk, sym("f64")) else ([sym("__xa_raw_i64_struct_p"), vs, nf, [sym("quote"), tag]] if al_eq(rk, sym("i64")) else [
                    sym("and"),
                    [sym("__xa_plain_vec_p"), vs],
                    [
                        sym("and"),
                        [sym("__xa_b_fx="), [sym("__xa_b_vec-len"), vs], (nf + 1)],
                        [sym("__xa_b_eq"), [sym("__xa_b_vec-ref"), vs, 0], [sym("quote"), tag]]
                    ]
                ]))
                if (args is None):
                    return xa_mac_pt_cont(hdr, allow_adt, kstk, stbl, gid)
                else:
                    items = xa_mac_pt_vec_items(args, vs, 1, None)
                    fr = [0, [hdr], tail(items)]
                    return xa_mac_pt_eval(head(head(items)), tail(head(items)), allow_adt, cons(fr, kstk), stbl, gid)

# Continuation handler for `xa-mac-pt-eval` combining tests with `and`, `or`, or hoisted scrutinee `let` bindings.
def xa_mac_pt_cont(val, allow_adt, kstk, stbl, gid):
    if (kstk is None):
        return cons(val, gid)
    else:
        fr = head(kstk)
        rem = tail(kstk)
        kind = head(fr)
        if al_equal(kind, 0):
            done = nth(1, fr)
            todo = nth(2, fr)
            ndone = (done if al_eq(val, True) else cons(val, done))
            if (todo is None):
                return xa_mac_pt_cont(xa_mac_mk_and(reverse(ndone)), allow_adt, rem, stbl, gid)
            else:
                nxt = head(todo)
                return xa_mac_pt_eval(head(nxt), tail(nxt), allow_adt, cons([0, ndone, tail(todo)], rem), stbl, gid)
        elif al_equal(kind, 1):
            done = nth(1, fr)
            todo = nth(2, fr)
            ndone = cons(val, done)
            if (todo is None):
                return xa_mac_pt_cont(xa_mac_mk_or(reverse(ndone)), allow_adt, rem, stbl, gid)
            else:
                nxt = head(todo)
                return xa_mac_pt_eval(head(nxt), tail(nxt), allow_adt, cons([1, ndone, tail(todo)], rem), stbl, gid)
        else:
            vs = nth(1, fr)
            vexpr = nth(2, fr)
            wrapped = (True if al_eq(val, True) else [sym("let"), [[vs, vexpr]], val])
            return xa_mac_pt_cont(wrapped, allow_adt, rem, stbl, gid)

# Pushes variable-bearing vector/struct/variant subpatterns onto the binding worklist with `__xa_b_vec-ref`
# projections.
def xa_mac_pb_push_vec(pats, vs, idx, stk):
    if (pats is None):
        return stk
    else:
        p = head(pats)
        nstk = (
            cons(cons(p, [sym("__xa_b_vec-ref"), vs, idx]), stk)
            if al_truthy(xa_mac_pat_has_vars_p(p))
            else stk
        )
        return xa_mac_pb_push_vec(tail(pats), vs, (idx - 1), nstk)

# Explicit-stack extractor producing `let*` variable bindings from a matched pattern without re-testing structure.
def xa_mac_pb_loop(stk, allow_adt, bnds, stbl, gid):
    if (stk is None):
        return cons(reverse(bnds), gid)
    else:
        top = head(stk)
        rem = tail(stk)
        p = head(top)
        ve = tail(top)
        if al_truthy((
            (
                al_bool((allow_adt is None)) or
                al_bool((xa_sb_has_p(("__data_var:" + string_downcase(str(p))), stbl) is None))
            )
            if al_truthy(xa_mac_pat_is_var_p(p))
            else None
        )):
            return xa_mac_pb_loop(rem, allow_adt, cons([p, ve], bnds), stbl, gid)
        elif (pairp(p) is None):
            return xa_mac_pb_loop(rem, allow_adt, bnds, stbl, gid)
        else:
            hd = head(p)
            args = tail(p)
            if (symbolp(hd) is None):
                return xa_mac_pb_loop(rem, allow_adt, bnds, stbl, gid)
            else:
                hn = string_downcase(str(hd))
                if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit") or al_equal(hn, "or")):
                    return xa_mac_pb_loop(rem, allow_adt, bnds, stbl, gid)
                elif al_equal(hn, "list"):
                    return xa_mac_pb_loop(cons(cons(xa_mac_desugar_list(args), ve), rem), allow_adt, bnds, stbl, gid)
                elif (xa_mac_pat_has_vars_p(p) is None):
                    return xa_mac_pb_loop(rem, allow_adt, bnds, stbl, gid)
                else:
                    return xa_mac_pb_compound(hn, args, ve, rem, allow_adt, bnds, stbl, gid)

# Binds a non-symbol projection expression to a gensym before destructuring its subpatterns.
def xa_mac_pb_compound(hn, args, ve, rem, allow_adt, bnds, stbl, gid):
    if symbolp(ve):
        return xa_mac_pb_compound_sym(hn, args, ve, rem, allow_adt, bnds, stbl, gid)
    else:
        gp = xa_mac_gensym(gid)
        vs = head(gp)
        gid1 = tail(gp)
        return xa_mac_pb_compound_sym(hn, args, vs, rem, allow_adt, cons([vs, ve], bnds), stbl, gid1)

# Dispatches subpattern binding extraction for `cons`, `vec`, struct, and ADT variant patterns.
def xa_mac_pb_compound_sym(hn, args, vs, rem, allow_adt, bnds, stbl, gid):
    if al_equal(hn, "cons"):
        p1 = head(args)
        p2 = nth(1, args)
        s1 = (cons(cons(p2, [sym("__xa_b_cdr"), vs]), rem) if al_truthy(xa_mac_pat_has_vars_p(p2)) else rem)
        s2 = (cons(cons(p1, [sym("__xa_b_car"), vs]), s1) if al_truthy(xa_mac_pat_has_vars_p(p1)) else s1)
        return xa_mac_pb_loop(s2, allow_adt, bnds, stbl, gid)
    elif al_equal(hn, "vec"):
        k = xa_list_len(args)
        s1 = xa_mac_pb_push_vec(reverse(args), vs, (k - 1), rem)
        return xa_mac_pb_loop(s1, allow_adt, bnds, stbl, gid)
    else:
        shit = xa_avl_get(string_downcase(hn), stbl)
        if (shit is None):
            vhit = xa_avl_get(("__data_var:" + string_downcase(hn)), stbl)
            if (vhit is None):
                return xa_mac_pb_loop(rem, allow_adt, bnds, stbl, gid)
            else:
                nf = xa_list_len(nth(3, tail(vhit)))
                s1 = xa_mac_pb_push_vec(reverse(args), vs, nf, rem)
                return xa_mac_pb_loop(s1, allow_adt, bnds, stbl, gid)
        else:
            nf = tail(tail(shit))
            s1 = xa_mac_pb_push_vec(reverse(args), vs, nf, rem)
            return xa_mac_pb_loop(s1, allow_adt, bnds, stbl, gid)

# Wraps a match arm body in a `let*` for all bindings of an `or`-free pattern (no-op when no variables are bound).
def xa_mac_bind_simple(pat, vsym, allow_adt, body, stbl, gid):
    if (xa_mac_pat_has_vars_p(pat) is None):
        return cons(body, gid)
    else:
        res = xa_mac_pb_loop([cons(pat, vsym)], allow_adt, None, stbl, gid)
        bnds = head(res)
        gid1 = tail(res)
        if (bnds is None):
            return cons(body, gid1)
        else:
            return cons([sym("let*"), bnds, body], gid1)

# Rewrites a bare top-level `else` clause head to the non-binding wildcard `_` (in every `match` and
# `recv-match`); an `else` nested inside a pattern stays an ordinary binding variable.
def xa_mac_norm_top_else(pat):
    if (symbolp(pat) and (not (pat is None)) and al_equal(string_downcase(str(pat)), "else")):
        return sym("_")
    else:
        return pat

# Splits a `match` clause `(pat [:when guard] body...)` into `(pat has-guard guard body)` and validates its shape.
def xa_mac_split_match_clause(cl):
    if ((pairp(cl) is None) or (xa_mac_proper_list_p(cl) is None)):
        raise RuntimeError("Match error: invalid match clause")
    else:
        pat = xa_mac_norm_top_else(head(cl))
        crest = tail(cl)
        if (pairp(crest) and symbolp(head(crest)) and al_equal(string_downcase(str(head(crest))), ":when")):
            if (pairp(tail(crest)) is None):
                raise RuntimeError("Match error: :when expects guard expression")
            elif (pairp(tail(tail(crest))) is None):
                raise RuntimeError("Match error: missing body after :when guard")
            else:
                return [pat, True, nth(1, crest), tail(tail(crest))]
        else:
            return [pat, None, True, crest]

# Checks whether every key in a list is present in an AVL set for `or`-pattern binder equality verification.
def xa_mac_avl_subset_p(ks, b):
    if (ks is None):
        return True
    elif (xa_sb_has_p(head(ks), b) is None):
        return None
    else:
        return xa_mac_avl_subset_p(tail(ks), b)

# Tests whether two AVL variable sets contain identical keys.
def xa_mac_avl_set_eq_p(a, b):
    la = (0 if (a is None) else al_len(a))
    lb = (0 if (b is None) else al_len(b))
    if (not al_num_eq(la, lb)):
        return None
    elif al_num_eq(la, 0):
        return True
    else:
        return xa_mac_avl_subset_p(map_keys(a), b)

# Distinguishes a pattern binding variable from a nullary ADT variant constructor name.
def xa_mac_pat_var_sym_p(p, allow_adt, stbl):
    if al_truthy(xa_mac_pat_is_var_p(p)):
        if al_truthy(allow_adt):
            return al_bool((xa_sb_has_p(("__data_var:" + string_downcase(str(p))), stbl) is None))
        else:
            return True
    else:
        return None

# Collects the AVL set of variables bound by a pattern (sampling the first alternative of each `or`-pattern).
def xa_mac_pat_flat_vars_loop(stk, allow_adt, stbl, vset):
    if (stk is None):
        return vset
    else:
        p = head(stk)
        rem = tail(stk)
        if al_truthy(xa_mac_pat_var_sym_p(p, allow_adt, stbl)):
            return xa_mac_pat_flat_vars_loop(rem, allow_adt, stbl, xa_avl_put(string_downcase(str(p)), str(p), vset))
        elif (pairp(p) is None):
            return xa_mac_pat_flat_vars_loop(rem, allow_adt, stbl, vset)
        else:
            hd = head(p)
            if (symbolp(hd) is None):
                return xa_mac_pat_flat_vars_loop(rem, allow_adt, stbl, vset)
            else:
                hn = string_downcase(str(hd))
                if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                    return xa_mac_pat_flat_vars_loop(rem, allow_adt, stbl, vset)
                elif al_equal(hn, "or"):
                    if pairp(tail(p)):
                        return xa_mac_pat_flat_vars_loop(cons(head(tail(p)), rem), allow_adt, stbl, vset)
                    else:
                        return xa_mac_pat_flat_vars_loop(rem, allow_adt, stbl, vset)
                else:
                    return xa_mac_pat_flat_vars_loop(xa_rev_prepend(tail(p), rem), allow_adt, stbl, vset)

# Prepends all values for the given key list from a map/tree onto the accumulator for `xa-mac-avl-vals-stk`.
def xa_mac_avl_vals_collect(ks, tr, acc):
    if (ks is None):
        return acc
    else:
        return xa_mac_avl_vals_collect(tail(ks), tr, cons(tr.get(head(ks)), acc))

# Explicit-stack traversal returning all values stored in an AVL tree.
def xa_mac_avl_vals_stk(stk, acc):
    if (stk is None):
        return acc
    else:
        tr = head(stk)
        rem = tail(stk)
        if (tr is None):
            return xa_mac_avl_vals_stk(rem, acc)
        else:
            return xa_mac_avl_vals_stk(rem, xa_mac_avl_vals_collect(map_keys(tr), tr, acc))

# Explicit-stack scan collecting the alternative lists of every `or`-subpattern for binder consistency checks.
def xa_mac_collect_ors_loop(stk, acc):
    if (stk is None):
        return acc
    else:
        p = head(stk)
        rem = tail(stk)
        if ((pairp(p) is None) or (symbolp(head(p)) is None)):
            return xa_mac_collect_ors_loop(rem, acc)
        else:
            hn = string_downcase(str(head(p)))
            if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                return xa_mac_collect_ors_loop(rem, acc)
            else:
                nacc = (cons(tail(p), acc) if al_equal(hn, "or") else acc)
                return xa_mac_collect_ors_loop(xa_rev_prepend(tail(p), rem), nacc)

# Verifies every remaining alternative of an `or`-pattern binds the exact same variable set as the first.
def xa_mac_check_or_alts_loop(alts, ref, allow_adt, stbl):
    if (alts is None):
        return True
    else:
        vi = xa_mac_pat_flat_vars_loop([head(alts)], allow_adt, stbl, None)
        if al_truthy(xa_mac_avl_set_eq_p(ref, vi)):
            return xa_mac_check_or_alts_loop(tail(alts), ref, allow_adt, stbl)
        else:
            raise RuntimeError("Match error: or-pattern alternatives must bind identical variables")

# Validates one `or`-pattern is a non-empty proper list whose alternatives all bind identical variables.
def xa_mac_check_one_or(args, allow_adt, stbl):
    if ((xa_mac_proper_list_p(args) is None) or (args is None)):
        raise RuntimeError("Match error: invalid or-pattern")
    else:
        ref = xa_mac_pat_flat_vars_loop([head(args)], allow_adt, stbl, None)
        return xa_mac_check_or_alts_loop(tail(args), ref, allow_adt, stbl)

# Iteratively validates all `or`-subpatterns collected from a match arm.
def xa_mac_check_or_list_loop(ors, allow_adt, stbl):
    if (ors is None):
        return True
    else:
        _ok = xa_mac_check_one_or(head(ors), allow_adt, stbl)
        return xa_mac_check_or_list_loop(tail(ors), allow_adt, stbl)

# Enforces the invariant that all alternatives of every `or`-pattern in a clause bind the same variables.
def xa_mac_check_or_vars_pat(pat, allow_adt, stbl):
    return xa_mac_check_or_list_loop(xa_mac_collect_ors_loop([pat], None), allow_adt, stbl)

# Explicit-stack scan detecting whether any `or`-subpattern binds variables.
def xa_mac_pat_has_or_vars_loop(stk, allow_adt, stbl):
    if (stk is None):
        return None
    else:
        p = head(stk)
        rem = tail(stk)
        if ((pairp(p) is None) or (symbolp(head(p)) is None)):
            return xa_mac_pat_has_or_vars_loop(rem, allow_adt, stbl)
        else:
            hn = string_downcase(str(head(p)))
            if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                return xa_mac_pat_has_or_vars_loop(rem, allow_adt, stbl)
            elif al_equal(hn, "or"):
                if (not (xa_mac_pat_flat_vars_loop([p], allow_adt, stbl, None) is None)):
                    return True
                else:
                    return xa_mac_pat_has_or_vars_loop(rem, allow_adt, stbl)
            else:
                return xa_mac_pat_has_or_vars_loop(xa_rev_prepend(tail(p), rem), allow_adt, stbl)

# Predicate deciding whether a pattern needs `or`-pattern binding distribution.
def xa_mac_pat_has_or_vars_p(pat, allow_adt, stbl):
    return xa_mac_pat_has_or_vars_loop([pat], allow_adt, stbl)

# Substitutes each alternative of a located `or`-subpattern back into its surrounding zipper context.
def xa_mac_pat_plug_or_alts(alts, ctx, acc):
    if (alts is None):
        return reverse(acc)
    else:
        return xa_mac_pat_plug_or_alts(tail(alts), ctx, cons(xa_mac_pat_plug_ctx(head(alts), ctx), acc))

# Rebuilds a pattern by zipping a replacement subpattern back through its enclosing list frames.
def xa_mac_pat_plug_ctx(val, ctx):
    if (ctx is None):
        return val
    else:
        fr = head(ctx)
        done = nth(0, fr)
        todo = nth(1, fr)
        return xa_mac_pat_plug_ctx(xa_rev_prepend(done, cons(val, todo)), tail(ctx))

# Explicit-zipper search finding the leftmost `or`-subpattern and returning its one-step distributed expansion.
def xa_mac_pat_find_or(cur, ctx, stk):
    if pairp(cur):
        hd = head(cur)
        if (symbolp(hd) and
            (al_equal(string_downcase(str(hd)), "quote") or al_equal(str(hd), "__xa_vec_lit"))):
            return xa_mac_pat_find_or_cont(cur, ctx, stk)
        elif (symbolp(hd) and al_equal(string_downcase(str(hd)), "or")):
            return xa_mac_pat_plug_or_alts(tail(cur), ctx, None)
        else:
            return xa_mac_pat_find_or(head(cur), cons([None, tail(cur)], ctx), stk)
    else:
        return xa_mac_pat_find_or_cont(cur, ctx, stk)

# Continuation step of `xa-mac-pat-find-or` moving across sibling pattern elements and ascending zipper frames.
def xa_mac_pat_find_or_cont(val, ctx, stk):
    if (ctx is None):
        return None
    else:
        fr = head(ctx)
        ndone = cons(val, nth(0, fr))
        todo = nth(1, fr)
        if pairp(todo):
            return xa_mac_pat_find_or(head(todo), cons([ndone, tail(todo)], tail(ctx)), stk)
        else:
            return xa_mac_pat_find_or_cont(reverse(ndone), tail(ctx), stk)

# Distributes nested `or`-patterns into a flat disjunct list, rejecting expansions exceeding 128 branches.
def xa_mac_pat_dist_ors(todo, done, cnt):
    if (todo is None):
        return reverse(done)
    else:
        p = head(todo)
        expanded = xa_mac_pat_find_or(p, None, None)
        if (expanded is None):
            return xa_mac_pat_dist_ors(tail(todo), cons(p, done), cnt)
        else:
            nc = (cnt + xa_list_len(expanded))
            if (nc > 128):
                raise RuntimeError("Match error: or-pattern expansion exceeds 128 branches")
            else:
                return xa_mac_pat_dist_ors(xa_append_fast(expanded, tail(todo)), done, nc)

# Converts a list of variable-name strings into symbols for multi-value `or`-pattern bindings.
def xa_mac_strs_to_syms(xs, acc):
    if (xs is None):
        return reverse(acc)
    else:
        return xa_mac_strs_to_syms(tail(xs), cons(string_to_symbol(head(xs)), acc))

# Constructs a list of `n` `nil` values used as failure defaults in `mv-let` `or`-pattern matching.
def xa_mac_mk_nils(n, acc):
    if (n <= 0):
        return acc
    else:
        return xa_mac_mk_nils((n - 1), cons(None, acc))

# Builds `let` bindings unpacking matched `or`-pattern variables from a boxed vector when > 7 variables are bound.
def xa_mac_vec_pack_bnds(vsyms, pkgsym, idx, acc):
    if (vsyms is None):
        return reverse(acc)
    else:
        return xa_mac_vec_pack_bnds(tail(vsyms), pkgsym, (idx + 1), cons([head(vsyms), [sym("__xa_b_vec-ref"), pkgsym, idx]], acc))

# Generates an `if` cascade testing each `or` disjunct and returning bound variables on the first match.
def xa_mac_or_vals_loop(rdisjs, vsym, allow_adt, succ_vals, stbl, gid, acc):
    if (rdisjs is None):
        return cons(acc, gid)
    else:
        dj = head(rdisjs)
        tr = xa_mac_pt_eval(dj, vsym, allow_adt, None, stbl, gid)
        tst = head(tr)
        gid1 = tail(tr)
        br = xa_mac_bind_simple(dj, vsym, allow_adt, succ_vals, stbl, gid1)
        bexpr = head(br)
        gid2 = tail(br)
        nacc = (bexpr if al_eq(tst, True) else [sym("if"), tst, bexpr, acc])
        return xa_mac_or_vals_loop(tail(rdisjs), vsym, allow_adt, succ_vals, stbl, gid2, nacc)

# Compiles a disjunction of variable-free ADT variant field tests into a single boolean predicate.
def xa_mac_adt_or_tests(disjs, vsym, stbl, gid, acc):
    if (disjs is None):
        return cons(xa_mac_mk_or(reverse(acc)), gid)
    else:
        fr = xa_mac_adt_fields_eval(head(disjs), vsym, 1, stbl, gid, None)
        return xa_mac_adt_or_tests(tail(disjs), vsym, stbl, tail(fr), cons(head(fr), acc))

# Gives each selected pattern value a hidden slot so fallthrough retains the enclosing lexical scope.
def xa_mac_or_mv_slots(vars, gid, slots, bnds):
    if (vars is None):
        return [reverse(slots), reverse(bnds), gid]
    else:
        gp = xa_mac_gensym(gid)
        return xa_mac_or_mv_slots(tail(vars), tail(gp), cons(head(gp), slots), cons([head(vars), head(gp)], bnds))

# Projects the immutable bindings for the guard and accepted body while keeping both continuations in tail position.
def xa_mac_or_selected_arm(ok, bnds, hasg, guard, body, fallback):
    test = ([sym("if"), ok, [sym("let"), bnds, guard], None] if al_truthy(hasg) else ok)
    return [sym("if"), test, [sym("let"), bnds, body], fallback]

# Compiles a variable-bearing `or`-pattern without duplicating the arm body (`mv-let` for <= 7 vars, packed vec above).
def xa_mac_or_bind_once(disjs, vsym, allow_adt, vnames, hasg, guard, body, next_acc, stbl, gid, isadt):
    vsyms = xa_mac_strs_to_syms(vnames, None)
    if (vsyms is None):
        tr = (
            xa_mac_adt_or_tests(disjs, vsym, stbl, gid, None)
            if al_truthy(isadt)
            else xa_mac_pt_eval((head(disjs) if (tail(disjs) is None) else cons(sym("or"), disjs)), vsym, allow_adt, None, stbl, gid)
        )
        tst = head(tr)
        gid1 = tail(tr)
        ft = ((guard if al_eq(tst, True) else [sym("and"), tst, guard]) if al_truthy(hasg) else tst)
        return cons((body if al_eq(ft, True) else [sym("if"), ft, body, next_acc]), gid1)
    elif (xa_list_len(vsyms) <= 7):
        gp = xa_mac_gensym(gid)
        oksym = head(gp)
        gid1 = tail(gp)
        defvals = cons(sym("values"), xa_mac_mk_nils((xa_list_len(vsyms) + 1), None))
        succvals = cons(sym("values"), cons([sym("quote"), True], vsyms))
        mr = (
            xa_mac_adt_sub_or_vals(reverse(disjs), vsym, succvals, stbl, gid1, defvals)
            if al_truthy(isadt)
            else xa_mac_or_vals_loop(reverse(disjs), vsym, allow_adt, succvals, stbl, gid1, defvals)
        )
        slots = xa_mac_or_mv_slots(vsyms, tail(mr), None, None)
        arm = xa_mac_or_selected_arm(oksym, nth(1, slots), hasg, guard, body, next_acc)
        return cons([sym("mv-let"), cons(oksym, head(slots)), head(mr), arm], nth(2, slots))
    else:
        gp = xa_mac_gensym(gid)
        pkgsym = head(gp)
        gid1 = tail(gp)
        succpkg = cons(sym("__xa_b_vec"), cons([sym("quote"), True], vsyms))
        mr = (
            xa_mac_adt_sub_or_vals(reverse(disjs), vsym, succpkg, stbl, gid1, None)
            if al_truthy(isadt)
            else xa_mac_or_vals_loop(reverse(disjs), vsym, allow_adt, succpkg, stbl, gid1, None)
        )
        bnds = xa_mac_vec_pack_bnds(vsyms, pkgsym, 1, None)
        return cons(
            [
                sym("let"),
                [[pkgsym, head(mr)]],
                xa_mac_or_selected_arm(pkgsym, bnds, hasg, guard, body, next_acc)
            ],
            tail(mr)
        )

# Top-level pattern binder for `bind` and match arms, routing variable-bearing `or`-patterns through
# `xa-mac-or-bind-once`.
def xa_mac_pat_bind(pat, vsym, allow_adt, body, stbl, gid):
    if (xa_mac_pat_has_vars_p(pat) is None):
        return cons(body, gid)
    elif al_truthy(xa_mac_pat_has_or_vars_p(pat, allow_adt, stbl)):
        disjs = xa_mac_pat_dist_ors([pat], None, 0)
        vnames = reverse(xa_mac_avl_vals_stk([xa_mac_pat_flat_vars_loop([pat], allow_adt, stbl, None)], None))
        return xa_mac_or_bind_once(disjs, vsym, allow_adt, vnames, None, True, body, None, stbl, gid, None)
    else:
        return xa_mac_bind_simple(pat, vsym, allow_adt, body, stbl, gid)

# Compiles one `match` arm (plain, `:when`-guarded, or variable-bearing `or`-pattern) into an `if`/`let*` branch.
def xa_mac_match_clause_one(pat, hasg, guard, body, vsym, allow_adt, stbl, gid, next_acc):
    if (xa_mac_pat_has_or_vars_p(pat, allow_adt, stbl) is None):
        tr = xa_mac_pt_eval(pat, vsym, allow_adt, None, stbl, gid)
        tst = head(tr)
        gid1 = tail(tr)
        if (hasg is None):
            br = xa_mac_pat_bind(pat, vsym, allow_adt, body, stbl, gid1)
            bexpr = head(br)
            gid2 = tail(br)
            return cons((bexpr if al_eq(tst, True) else [sym("if"), tst, bexpr, next_acc]), gid2)
        else:
            res = xa_mac_pb_loop([cons(pat, vsym)], allow_adt, None, stbl, gid1)
            bnds = head(res)
            gid2 = tail(res)
            if (bnds is None):
                ft = (guard if al_eq(tst, True) else [sym("and"), tst, guard])
                return cons([sym("if"), ft, body, next_acc], gid2)
            else:
                gc = [sym("let*"), bnds, [sym("if"), guard, True, None]]
                ft = (gc if al_eq(tst, True) else [sym("if"), tst, gc, None])
                tb = [sym("let*"), bnds, body]
                return cons([sym("if"), ft, tb, next_acc], gid2)
    else:
        disjs = xa_mac_pat_dist_ors([pat], None, 0)
        vnames = reverse(xa_mac_avl_vals_stk([xa_mac_pat_flat_vars_loop([pat], allow_adt, stbl, None)], None))
        return xa_mac_or_bind_once(disjs, vsym, allow_adt, vnames, hasg, guard, body, next_acc, stbl, gid, None)

# Right-folds reversed split `match` clauses into an `if` chain while enforcing sandbox AST size caps per arm.
def xa_mac_match_scls_loop(rscls, vsym, allow_adt, stbl, gid, acc):
    if (rscls is None):
        return cons(acc, gid)
    else:
        scl = head(rscls)
        pat = nth(0, scl)
        hasg = nth(1, scl)
        guard = nth(2, scl)
        body = xa_mac_mk_progn(nth(3, scl))
        mr = xa_mac_match_clause_one(pat, hasg, guard, body, vsym, allow_adt, stbl, gid, acc)
        _chk = xa_mac_sbx_chk(head(mr), stbl)
        return xa_mac_match_scls_loop(tail(rscls), vsym, allow_adt, stbl, tail(mr), head(mr))

# Pre-parses all raw `match` clauses into `(pat has-guard guard body)` tuples.
def xa_mac_split_all_clauses(clauses, acc):
    if (clauses is None):
        return reverse(acc)
    else:
        return xa_mac_split_all_clauses(tail(clauses), cons(xa_mac_split_match_clause(head(clauses)), acc))

# Tail-recursive proper-list predicate used across `match` and ADT pattern validation.
def xa_mac_proper_list_p(xs):
    if (xs is None):
        return True
    elif pairp(xs):
        return xa_mac_proper_list_p(tail(xs))
    else:
        return None

# Explicit-stack scan finding whether a top-level pattern (including `or` branches) names an ADT variant.
def xa_mac_adt_detect_pat(stk, stbl):
    if (stk is None):
        return None
    else:
        pat = head(stk)
        rem = tail(stk)
        if (pairp(pat) and symbolp(head(pat))):
            hn = string_downcase(str(head(pat)))
            if al_equal(hn, "or"):
                return xa_mac_adt_detect_pat(xa_append_fast((tail(pat) if al_truthy(xa_mac_proper_list_p(tail(pat))) else None), rem), stbl)
            else:
                vhit = xa_avl_get(("__data_var:" + hn), stbl)
                if (vhit is None):
                    return xa_mac_adt_detect_pat(rem, stbl)
                else:
                    vrec = tail(vhit)
                    return [head(vrec), nth(5, vrec)]
        elif symbolp(pat):
            sn = string_downcase(str(pat))
            if (al_equal(sn, "_") or al_equal(sn, "else") or al_equal(sn, "t") or al_equal(sn, "nil")):
                return xa_mac_adt_detect_pat(rem, stbl)
            else:
                vhit = xa_avl_get(("__data_var:" + sn), stbl)
                if (vhit is None):
                    return xa_mac_adt_detect_pat(rem, stbl)
                else:
                    vrec = tail(vhit)
                    return [head(vrec), nth(5, vrec)]
        else:
            return xa_mac_adt_detect_pat(rem, stbl)

# Detects whether a `match` targets an ADT so exhaustiveness checking and `case` jump-table lowering can run.
def xa_mac_adt_detect(clauses, stbl):
    if (clauses is None):
        return None
    else:
        cl = head(clauses)
        hit = (xa_mac_adt_detect_pat([head(cl)], stbl) if pairp(cl) else None)
        if (hit is None):
            return xa_mac_adt_detect(tail(clauses), stbl)
        else:
            return hit

# Explicit-stack scan checking whether an ADT variant appears at any depth inside a pattern.
def xa_mac_has_any_adt_pat(stk, stbl):
    if (stk is None):
        return None
    else:
        pat = head(stk)
        rem = tail(stk)
        if (pairp(pat) and symbolp(head(pat))):
            hn = string_downcase(str(head(pat)))
            if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                return xa_mac_has_any_adt_pat(rem, stbl)
            elif (not (xa_sb_has_p(("__data_var:" + hn), stbl) is None)):
                return True
            else:
                return xa_mac_has_any_adt_pat(xa_append_fast((tail(pat) if al_truthy(xa_mac_proper_list_p(tail(pat))) else None), rem), stbl)
        elif symbolp(pat):
            sn = string_downcase(str(pat))
            if (al_equal(sn, "_") or al_equal(sn, "else") or al_equal(sn, "t") or al_equal(sn, "nil")):
                return xa_mac_has_any_adt_pat(rem, stbl)
            elif (not (xa_sb_has_p(("__data_var:" + sn), stbl) is None)):
                return True
            else:
                return xa_mac_has_any_adt_pat(rem, stbl)
        else:
            return xa_mac_has_any_adt_pat(rem, stbl)

# Reports whether any clause in a `match` mentions an ADT variant anywhere inside its pattern.
def xa_mac_has_any_adt_p(clauses, stbl):
    if (clauses is None):
        return None
    else:
        cl = head(clauses)
        if (pairp(cl) and al_truthy(xa_mac_has_any_adt_pat([head(cl)], stbl))):
            return True
        else:
            return xa_mac_has_any_adt_p(tail(clauses), stbl)

# Reports whether any parsed `recv-match` clause mentions an ADT variant anywhere inside its pattern.
def xa_mac_has_any_adt_recv(pcls, stbl):
    if (pcls is None):
        return None
    else:
        cl = head(pcls)
        if (pairp(cl) and pairp(head(cl)) and al_truthy(xa_mac_has_any_adt_pat([head(head(cl))], stbl))):
            return True
        else:
            return xa_mac_has_any_adt_recv(tail(pcls), stbl)

# Structural equality check detecting duplicate unguarded ADT variant patterns in earlier match arms.
def xa_mac_adt_pat_in_list_p(p, ps):
    if (ps is None):
        return None
    elif al_equal(p, head(ps)):
        return True
    else:
        return xa_mac_adt_pat_in_list_p(p, tail(ps))

# Checks whether an ADT variant pattern's fields are all plain variables/wildcards (no literals or nested
# constructors).
def xa_mac_adt_simple_fields_p(pats, stbl):
    if (pats is None):
        return True
    else:
        p = head(pats)
        if symbolp(p):
            nm = string_downcase(str(p))
            if (al_equal(nm, "nil") or al_equal(nm, "t")):
                return None
            elif (not (xa_sb_has_p(("__data_var:" + nm), stbl) is None)):
                return None
            else:
                return xa_mac_adt_simple_fields_p(tail(pats), stbl)
        else:
            return None

# Normalizes top-level `t`/`else` catch-all patterns in an ADT `match` to `_` before validation and
# exhaustiveness checks.
def xa_mac_adt_norm_scls(scls, acc):
    if (scls is None):
        return reverse(acc)
    else:
        scl = head(scls)
        pat = nth(0, scl)
        npat = (
            sym("_")
            if (symbolp(pat) and
                (al_equal(string_downcase(str(pat)), "t") or al_equal(string_downcase(str(pat)), "else")))
            else pat
        )
        return xa_mac_adt_norm_scls(tail(scls), cons([npat, nth(1, scl), nth(2, scl), nth(3, scl)], acc))

# Generates `let` bindings projecting each non-wildcard field of a simple ADT variant pattern via `__xa_b_vec-ref`.
def xa_mac_adt_build_bnds(pats, vsym, idx, acc):
    if (pats is None):
        return reverse(acc)
    else:
        p = head(pats)
        nacc = (acc if al_equal(str(p), "_") else cons([p, [sym("__xa_b_vec-ref"), vsym, idx]], acc))
        return xa_mac_adt_build_bnds(tail(pats), vsym, (idx + 1), nacc)

# Tests whether a Maranget pattern-matrix cell is a wildcard/binding variable rather than a literal or nullary variant.
def xa_mac_mat_is_wild_p(p, stbl):
    if symbolp(p):
        sn = string_downcase(str(p))
        if al_equal(sn, "_"):
            return True
        elif (al_equal(sn, "nil") or al_equal(sn, "t")):
            return None
        else:
            return al_bool((xa_sb_has_p(("__data_var:" + sn), stbl) is None))
    else:
        return None

# Checks whether every cell in a pattern-matrix row is a wildcard, making that row unconditionally matching.
def xa_mac_mat_row_wild_p(row, stbl):
    if (row is None):
        return True
    elif al_truthy(xa_mac_mat_is_wild_p(head(row), stbl)):
        return xa_mac_mat_row_wild_p(tail(row), stbl)
    else:
        return None

# Reports whether a pattern matrix contains an all-wildcard row that satisfies exhaustiveness.
def xa_mac_mat_any_wild_row_p(rows, stbl):
    if (rows is None):
        return None
    elif al_truthy(xa_mac_mat_row_wild_p(head(rows), stbl)):
        return True
    else:
        return xa_mac_mat_any_wild_row_p(tail(rows), stbl)

# Builds `n` `_` wildcards used when specializing a wildcard cell for an `n`-ary ADT constructor.
def xa_mac_mat_mk_wilds(n, acc):
    if (n <= 0):
        return acc
    else:
        return xa_mac_mat_mk_wilds((n - 1), cons(sym("_"), acc))

# Replaces column `c` in a pattern-matrix row with a subpattern list during specialization or `or` expansion.
def xa_mac_mat_replace_col(row, c, sub, acc):
    if (row is None):
        return reverse(acc)
    elif al_equal(c, 0):
        return xa_mac_mat_replace_col(tail(row), (c - 1), sub, xa_rev_prepend(sub, acc))
    else:
        return xa_mac_mat_replace_col(tail(row), (c - 1), sub, cons(head(row), acc))

# Flattens nested `(or ...)` patterns in a matrix cell into a flat list of alternatives.
def xa_mac_mat_flat_ors(stk, acc):
    if (stk is None):
        return reverse(acc)
    else:
        p = head(stk)
        rem = tail(stk)
        if (pairp(p) and symbolp(head(p)) and al_equal(string_downcase(str(head(p))), "or")):
            return xa_mac_mat_flat_ors(xa_append_fast(tail(p), rem), acc)
        else:
            return xa_mac_mat_flat_ors(rem, cons(p, acc))

# Duplicates a pattern-matrix row once per flattened `or`-alternative at column `c`.
def xa_mac_mat_expand_col_alts(row, c, alts, acc):
    if (alts is None):
        return acc
    else:
        return xa_mac_mat_expand_col_alts(row, c, tail(alts), cons(xa_mac_mat_replace_col(row, c, [head(alts)], None), acc))

# Expands all `or`-patterns in column `c` across a pattern matrix prior to constructor specialization.
def xa_mac_mat_expand_col_rows(rows, c, acc):
    if (rows is None):
        return reverse(acc)
    else:
        row = head(rows)
        pc = nth(c, row)
        if (pairp(pc) and symbolp(head(pc)) and al_equal(string_downcase(str(head(pc))), "or")):
            alts = xa_mac_mat_flat_ors(tail(pc), None)
            return xa_mac_mat_expand_col_rows(tail(rows), c, xa_mac_mat_expand_col_alts(row, c, reverse(alts), acc))
        else:
            return xa_mac_mat_expand_col_rows(tail(rows), c, cons(row, acc))

# Checks whether column `c` of a pattern matrix contains at least one non-wildcard constructor.
def xa_mac_mat_col_has_nonwild_p(rows, c, stbl):
    if (rows is None):
        return None
    elif al_truthy(xa_mac_mat_is_wild_p(nth(c, head(rows)), stbl)):
        return xa_mac_mat_col_has_nonwild_p(tail(rows), c, stbl)
    else:
        return True

# Picks the leftmost column with a non-wildcard pattern for Maranget matrix splitting (or `-1` if all wild).
def xa_mac_mat_find_col(rows, c, ncols, stbl):
    if (c >= ncols):
        return -1
    elif al_truthy(xa_mac_mat_col_has_nonwild_p(rows, c, stbl)):
        return c
    else:
        return xa_mac_mat_find_col(rows, (c + 1), ncols, stbl)

# Tests whether a name is an explicit type parameter of the enclosing function (`(def (name tp ...) ...)`), recorded
# under "__fn_tparams" in the definition-scoped macro table.
def xa_mac_fn_tparam_p(s, stbl):
    h = (None if (stbl is None) else xa_avl_get("__fn_tparams", stbl))
    if (h is None):
        return None
    else:
        return al_bool((not (xa_sb_has_p(s, tail(h)) is None)))

# Resolves an instantiated raw (or normalized "struct:") column type to `(data-record . type-args)` for a declared
# ADT; type variables, builtins, structs and unknown instantiations (0) yield nil, an open domain.
def xa_mac_mat_resolve(rt, stbl):
    if (rt is None):
        return None
    elif symbolp(rt):
        s = string_downcase(str(rt))
        if (al_truthy(xa_all_tparams_has_p(s, stbl, None)) or al_truthy(xa_mac_fn_tparam_p(s, stbl))):
            return None
        else:
            d = xa_sb_get_val(("__data_type:" + s), stbl)
            if (d is None):
                return None
            else:
                return cons(d, None)
    elif (pairp(rt) and
        symbolp(head(rt)) and
        (not (head(rt) is None)) and
        al_truthy(xa_proper_list_p(rt))):
        d = xa_sb_get_val(("__data_type:" + string_downcase(str(head(rt)))), stbl)
        if (d is None):
            return None
        else:
            return cons(d, tail(rt))
    elif al_truthy(xa_typ_is_struct_p(rt)):
        d = xa_sb_get_val(("__data_type:" + al_sub(rt, 7, al_len(rt))), stbl)
        if (d is None):
            return None
        else:
            return cons(d, None)
    else:
        return None

# Returns the type argument bound to the ADT type parameter `s` (0 when the instantiation is unknown), or
# `rt` unchanged when `s` is not one of the ADT's parameters.
def xa_mac_mat_targ_for(s, rt, tps, targs):
    if (tps is None):
        return rt
    elif al_equal(s, head(tps)):
        if pairp(targs):
            return head(targs)
        else:
            return 0
    else:
        return xa_mac_mat_targ_for(s, rt, tail(tps), (tail(targs) if pairp(targs) else None))

# Explicit-stack substitution of an ADT's type parameters inside a raw field type, so nested generic fields
# carry the scrutinee's instantiation (an unknown parameter becomes 0, an open domain).
def xa_mac_mat_subst_eval(rt, tps, targs, kstk):
    if (symbolp(rt) and (not (rt is None))):
        return xa_mac_mat_subst_cont(xa_mac_mat_targ_for(string_downcase(str(rt)), rt, tps, targs), tps, targs, kstk)
    elif (pairp(rt) and pairp(tail(rt)) and al_truthy(xa_proper_list_p(rt))):
        return xa_mac_mat_subst_eval(head(tail(rt)), tps, targs, cons([head(rt), None, tail(tail(rt))], kstk))
    else:
        return xa_mac_mat_subst_cont(rt, tps, targs, kstk)

# Continuation step of `xa-mac-mat-subst-eval` rebuilding substituted `(Head arg...)` type applications.
def xa_mac_mat_subst_cont(val, tps, targs, kstk):
    if (kstk is None):
        return val
    else:
        fr = head(kstk)
        ndone = cons(val, nth(1, fr))
        todo = nth(2, fr)
        if (todo is None):
            return xa_mac_mat_subst_cont(cons(nth(0, fr), reverse(ndone)), tps, targs, tail(kstk))
        else:
            return xa_mac_mat_subst_eval(head(todo), tps, targs, cons([nth(0, fr), ndone, tail(todo)], tail(kstk)))

# Instantiates a variant's field domains for the exhaustiveness matrix from its raw field types under the
# column's type arguments, falling back to the normalized field type when no raw type was recorded.
def xa_mac_mat_field_domains(types, raw, tps, targs, acc):
    if (types is None):
        return reverse(acc)
    else:
        return xa_mac_mat_field_domains(tail(types), (tail(raw) if pairp(raw) else None), tps, targs, cons((xa_mac_mat_subst_eval(head(raw), tps, targs, None) if pairp(raw) else head(types)), acc))

# Specializes a pattern matrix on column `c` for one ADT variant, keeping matching rows and expanding wildcards.
def xa_mac_mat_spec_rows(rows, c, vname, varity, stbl, acc):
    if (rows is None):
        return reverse(acc)
    else:
        row = head(rows)
        pc = nth(c, row)
        if al_truthy(xa_mac_mat_is_wild_p(pc, stbl)):
            nr = xa_mac_mat_replace_col(row, c, xa_mac_mat_mk_wilds(varity, None), None)
            return xa_mac_mat_spec_rows(tail(rows), c, vname, varity, stbl, cons(nr, acc))
        elif (al_truthy(vname) and
            pairp(pc) and
            symbolp(head(pc)) and
            al_equal(string_downcase(str(head(pc))), vname) and
            al_equal(xa_list_len(tail(pc)), varity)):
            nr = xa_mac_mat_replace_col(row, c, tail(pc), None)
            return xa_mac_mat_spec_rows(tail(rows), c, vname, varity, stbl, cons(nr, acc))
        elif (al_truthy(vname) and
            symbolp(pc) and
            al_equal(string_downcase(str(pc)), vname) and
            al_equal(varity, 0)):
            nr = xa_mac_mat_replace_col(row, c, None, None)
            return xa_mac_mat_spec_rows(tail(rows), c, vname, varity, stbl, cons(nr, acc))
        else:
            return xa_mac_mat_spec_rows(tail(rows), c, vname, varity, stbl, acc)

# Pushes each constructor's specialized rows with the corresponding field types.
def xa_mac_mat_push_vmeta(vmeta, drec, targs, rows, types, c, stbl, work):
    if (vmeta is None):
        return work
    else:
        vent = head(vmeta)
        raw = tail(assoc(head(vent), nth(5, drec)))
        fields = xa_mac_mat_field_domains(nth(3, vent), raw, nth(4, drec), targs, None)
        srows = xa_mac_mat_spec_rows(rows, c, head(vent), xa_list_len(fields), stbl, None)
        stypes = xa_mac_mat_replace_col(types, c, fields, None)
        return xa_mac_mat_push_vmeta(tail(vmeta), drec, targs, rows, types, c, stbl, cons(cons(srows, stypes), work))

# Proves nested ADT coverage over declared field domains using a pattern-matrix worklist.
def xa_mac_mat_exhaust_loop(work, stbl):
    if (work is None):
        return True
    else:
        rows = head(head(work))
        types = tail(head(work))
        rem = tail(work)
        if (rows is None):
            return None
        elif al_truthy(xa_mac_mat_any_wild_row_p(rows, stbl)):
            return xa_mac_mat_exhaust_loop(rem, stbl)
        else:
            c = xa_mac_mat_find_col(rows, 0, xa_list_len(types), stbl)
            erows = xa_mac_mat_expand_col_rows(rows, c, None)
            dr = xa_mac_mat_resolve(nth(c, types), stbl)
            if al_truthy(dr):
                return xa_mac_mat_exhaust_loop(xa_mac_mat_push_vmeta(nth(2, head(dr)), head(dr), tail(dr), erows, types, c, stbl, rem), stbl)
            else:
                defaults = xa_mac_mat_spec_rows(erows, c, None, 0, stbl, None)
                stypes = xa_mac_mat_replace_col(types, c, None, None)
                return xa_mac_mat_exhaust_loop(cons(cons(defaults, stypes), rem), stbl)

# Gathers unguarded field-pattern rows for one ADT variant to prove exhaustiveness of nested subpatterns.
def xa_mac_adt_ung_vrows(scls, vn, acc):
    if (scls is None):
        return reverse(acc)
    else:
        scl = head(scls)
        if al_truthy(nth(1, scl)):
            return xa_mac_adt_ung_vrows(tail(scls), vn, acc)
        else:
            subs = xa_mac_adt_collect_subs([scl], vn, None)
            return xa_mac_adt_ung_vrows(tail(scls), vn, xa_mac_adt_ung_subs_rows(subs, acc))

# Extracts field-pattern lists from collected unguarded variant sub-clauses into pattern-matrix rows.
def xa_mac_adt_ung_subs_rows(subs, acc):
    if (subs is None):
        return acc
    else:
        return xa_mac_adt_ung_subs_rows(tail(subs), cons(nth(0, head(subs)), acc))

# Finds the declared type arguments of a scrutinee naming a typed, never-rebound parameter of the enclosing
# definition (see `xa-mac-def-scope-stbl`) whose type is the matched ADT; nil leaves type parameters open.
def xa_mac_scrut_targs(scrut, tname, stbl):
    pm = (xa_sb_get_val(" ?mtparams", stbl) if (symbolp(scrut) and (not (scrut is None))) else None)
    if (pm is None):
        return None
    else:
        rt = xa_sb_get_val(string_downcase(str(scrut)), pm)
        if (pairp(rt) and
            symbolp(head(rt)) and
            (not (head(rt) is None)) and
            al_equal(string_downcase(str(head(rt))), tname)):
            return tail(rt)
        else:
            return None

# Enforces ADT match exhaustiveness across all declared variants via direct hits or Maranget matrix solving.
# `targs` are the scrutinee's declared type arguments (nil when unknown, leaving type-parameter fields open).
def xa_mac_adt_check_exhaust(vmeta, seen, tname, scls, targs, stbl):
    if (vmeta is None):
        return True
    else:
        vn = head(head(vmeta))
        if (not (xa_sb_has_p(vn, seen) is None)):
            return xa_mac_adt_check_exhaust(tail(vmeta), seen, tname, scls, targs, stbl)
        else:
            rows = xa_mac_adt_ung_vrows(scls, vn, None)
            drec = xa_sb_get_val(("__data_type:" + tname), stbl)
            raw = tail(assoc(vn, nth(5, drec)))
            types = xa_mac_mat_field_domains(nth(3, head(vmeta)), raw, nth(4, drec), targs, None)
            if ((not (rows is None)) and al_truthy(xa_mac_mat_exhaust_loop([cons(rows, types)], stbl))):
                return xa_mac_adt_check_exhaust(tail(vmeta), seen, tname, scls, targs, stbl)
            else:
                raise RuntimeError(("Non-exhaustive match on " + (tname + (": missing variant " + vn))))

# Validates ADT `or`-pattern branches for variant membership, field arity, duplicates, and wildcard mixing.
def xa_mac_adt_or_check2(stk, tname, stbl, hasg, preseen, seen, seenpats, owild, ohasvar):
    if (stk is None):
        return [seen, seenpats, owild, ohasvar]
    else:
        p = head(stk)
        rem = tail(stk)
        if ((p is None) or (symbolp(p) and al_equal(string_downcase(str(p)), "nil"))):
            raise RuntimeError("Match error: invalid nil pattern in data match")
        elif (pairp(p) and symbolp(head(p))):
            hn = string_downcase(str(head(p)))
            fargs = tail(p)
            if (xa_mac_proper_list_p(fargs) is None):
                raise RuntimeError("Match error: invalid pattern list in data match")
            elif al_equal(hn, "or"):
                if (fargs is None):
                    raise RuntimeError("Match error: empty or-pattern in data match")
                else:
                    return xa_mac_adt_or_check2(xa_append_fast(fargs, rem), tname, stbl, hasg, preseen, seen, seenpats, owild, ohasvar)
            else:
                vhit = xa_avl_get(("__data_var:" + hn), stbl)
                if (vhit is None):
                    raise RuntimeError(("Match error: unknown variant " + hn))
                else:
                    vrec = tail(vhit)
                    vtname = head(vrec)
                    if (not al_equal(vtname, tname)):
                        raise RuntimeError(("Match error: variant " + (hn + (" does not belong to data type " + tname))))
                    else:
                        exp = xa_list_len(nth(3, vrec))
                        got = xa_list_len(fargs)
                        if (not al_equal(got, exp)):
                            raise RuntimeError(("Match error: variant " + (hn + (" expects " + (str(exp) + (" fields, got " + str(got)))))))
                        elif (not (xa_sb_has_p(hn, preseen) is None)):
                            raise RuntimeError(("Match error: duplicate pattern for variant " + hn))
                        elif ((hasg is None) and al_truthy(xa_mac_adt_pat_in_list_p(p, seenpats))):
                            raise RuntimeError(("Match error: duplicate pattern for variant " + hn))
                        else:
                            nseen = (
                                xa_avl_put(hn, True, seen)
                                if ((hasg is None) and al_truthy(xa_mac_adt_simple_fields_p(fargs, stbl)))
                                else seen
                            )
                            nspats = (seenpats if al_truthy(hasg) else cons(p, seenpats))
                            return xa_mac_adt_or_check2(rem, tname, stbl, hasg, preseen, nseen, nspats, owild, True)
        elif symbolp(p):
            sn = string_downcase(str(p))
            if al_equal(sn, "t"):
                return xa_mac_adt_or_check2(rem, tname, stbl, hasg, preseen, seen, seenpats, owild, ohasvar)
            else:
                vhit = xa_avl_get(("__data_var:" + sn), stbl)
                if (vhit is None):
                    return xa_mac_adt_or_check2(rem, tname, stbl, hasg, preseen, seen, seenpats, True, ohasvar)
                else:
                    vrec = tail(vhit)
                    vtname = head(vrec)
                    if (not al_equal(vtname, tname)):
                        raise RuntimeError(("Match error: variant " + (sn + (" does not belong to data type " + tname))))
                    else:
                        exp = xa_list_len(nth(3, vrec))
                        if (not al_equal(exp, 0)):
                            raise RuntimeError(("Match error: variant " + (sn + (" expects " + (str(exp) + " fields, got 0")))))
                        elif (not (xa_sb_has_p(sn, preseen) is None)):
                            raise RuntimeError(("Match error: duplicate pattern for variant " + sn))
                        elif ((hasg is None) and al_truthy(xa_mac_adt_pat_in_list_p(p, seenpats))):
                            raise RuntimeError(("Match error: duplicate pattern for variant " + sn))
                        else:
                            nseen = (seen if al_truthy(hasg) else xa_avl_put(sn, True, seen))
                            nspats = (seenpats if al_truthy(hasg) else cons(p, seenpats))
                            return xa_mac_adt_or_check2(rem, tname, stbl, hasg, preseen, nseen, nspats, owild, True)
        else:
            raise RuntimeError("Match error: invalid pattern in data match")

# Validates ADT `match` clauses (forbidding `nil`, foreign variants, duplicates, unreachable arms) and
# jump-table eligibility.
def xa_mac_adt_validate_scls(scls, tname, stbl, seen, seenpats, haswild, sawgwild, canjtbl):
    if (scls is None):
        return [seen, haswild, canjtbl]
    elif al_truthy(haswild):
        raise RuntimeError("Match error: unreachable arm after wildcard")
    else:
        scl = head(scls)
        pat = nth(0, scl)
        hasg = nth(1, scl)
        if ((pat is None) or (symbolp(pat) and al_equal(string_downcase(str(pat)), "nil"))):
            raise RuntimeError("Match error: invalid nil pattern in data match")
        elif (pairp(pat) and symbolp(head(pat))):
            hn = string_downcase(str(head(pat)))
            fargs = tail(pat)
            if (xa_mac_proper_list_p(fargs) is None):
                raise RuntimeError("Match error: invalid pattern list in data match")
            elif al_equal(hn, "or"):
                if (fargs is None):
                    raise RuntimeError("Match error: empty or-pattern in data match")
                else:
                    ores = xa_mac_adt_or_check2(fargs, tname, stbl, hasg, seen, seen, seenpats, None, None)
                    nseen = nth(0, ores)
                    nseenpats = nth(1, ores)
                    owild = nth(2, ores)
                    ohasvar = nth(3, ores)
                    nj = (None if (al_truthy(sawgwild) or (al_truthy(owild) and al_truthy(ohasvar))) else canjtbl)
                    nsgw = (sawgwild if al_truthy(sawgwild) else (owild if al_truthy(hasg) else None))
                    nhw = (True if ((hasg is None) and al_truthy(owild)) else haswild)
                    return xa_mac_adt_validate_scls(tail(scls), tname, stbl, nseen, nseenpats, nhw, nsgw, nj)
            else:
                vhit = xa_avl_get(("__data_var:" + hn), stbl)
                if (vhit is None):
                    raise RuntimeError(("Match error: unknown variant " + hn))
                else:
                    vrec = tail(vhit)
                    vtname = head(vrec)
                    if (not al_equal(vtname, tname)):
                        raise RuntimeError(("Match error: variant " + (hn + (" does not belong to data type " + tname))))
                    else:
                        exp = xa_list_len(nth(3, vrec))
                        got = xa_list_len(fargs)
                        if (not al_equal(got, exp)):
                            raise RuntimeError(("Match error: variant " + (hn + (" expects " + (str(exp) + (" fields, got " + str(got)))))))
                        elif (not (xa_sb_has_p(hn, seen) is None)):
                            raise RuntimeError(("Match error: duplicate pattern for variant " + hn))
                        elif ((hasg is None) and al_truthy(xa_mac_adt_pat_in_list_p(pat, seenpats))):
                            raise RuntimeError(("Match error: duplicate pattern for variant " + hn))
                        else:
                            nj = (None if al_truthy(sawgwild) else canjtbl)
                            nseen = (
                                xa_avl_put(hn, True, seen)
                                if ((hasg is None) and al_truthy(xa_mac_adt_simple_fields_p(fargs, stbl)))
                                else seen
                            )
                            nspats = (seenpats if al_truthy(hasg) else cons(pat, seenpats))
                            return xa_mac_adt_validate_scls(tail(scls), tname, stbl, nseen, nspats, haswild, sawgwild, nj)
        elif symbolp(pat):
            sn = string_downcase(str(pat))
            if (al_equal(sn, "_") or al_equal(sn, "else") or al_equal(sn, "t")):
                if al_truthy(hasg):
                    return xa_mac_adt_validate_scls(tail(scls), tname, stbl, seen, seenpats, haswild, True, canjtbl)
                else:
                    return xa_mac_adt_validate_scls(tail(scls), tname, stbl, seen, seenpats, True, sawgwild, canjtbl)
            else:
                vhit = xa_avl_get(("__data_var:" + sn), stbl)
                if (vhit is None):
                    if al_truthy(hasg):
                        return xa_mac_adt_validate_scls(tail(scls), tname, stbl, seen, seenpats, haswild, True, canjtbl)
                    else:
                        return xa_mac_adt_validate_scls(tail(scls), tname, stbl, seen, seenpats, True, sawgwild, canjtbl)
                else:
                    vrec = tail(vhit)
                    vtname = head(vrec)
                    if (not al_equal(vtname, tname)):
                        raise RuntimeError(("Match error: variant " + (sn + (" does not belong to data type " + tname))))
                    else:
                        exp = xa_list_len(nth(3, vrec))
                        if (not al_equal(exp, 0)):
                            raise RuntimeError(("Match error: variant " + (sn + (" expects " + (str(exp) + " fields, got 0")))))
                        elif (not (xa_sb_has_p(sn, seen) is None)):
                            raise RuntimeError(("Match error: duplicate pattern for variant " + sn))
                        elif ((hasg is None) and al_truthy(xa_mac_adt_pat_in_list_p(pat, seenpats))):
                            raise RuntimeError(("Match error: duplicate pattern for variant " + sn))
                        else:
                            nj = (None if al_truthy(sawgwild) else canjtbl)
                            nseen = (seen if al_truthy(hasg) else xa_avl_put(sn, True, seen))
                            nspats = (seenpats if al_truthy(hasg) else cons(pat, seenpats))
                            return xa_mac_adt_validate_scls(tail(scls), tname, stbl, nseen, nspats, haswild, sawgwild, nj)
        else:
            raise RuntimeError("Match error: invalid pattern in data match")

# Checks whether a top-level ADT pattern (or any `or` branch inside it) acts as a wildcard catch-all.
def xa_mac_adt_pat_has_wild_loop(stk, stbl):
    if (stk is None):
        return None
    else:
        p = head(stk)
        rem = tail(stk)
        if symbolp(p):
            sn = string_downcase(str(p))
            if (al_equal(sn, "_") or
                al_equal(sn, "else") or
                al_equal(sn, "t") or
                (xa_sb_has_p(("__data_var:" + sn), stbl) is None)):
                return True
            else:
                return xa_mac_adt_pat_has_wild_loop(rem, stbl)
        elif (pairp(p) and symbolp(head(p)) and al_equal(string_downcase(str(head(p))), "or")):
            return xa_mac_adt_pat_has_wild_loop(xa_append_fast(tail(p), rem), stbl)
        else:
            return xa_mac_adt_pat_has_wild_loop(rem, stbl)

# Splits ADT `match` clauses at the first wildcard into leading variant arms (for `case`) and trailing fallbacks.
def xa_mac_adt_split_wilds(scls, stbl, vacc):
    if (scls is None):
        return cons(reverse(vacc), None)
    else:
        scl = head(scls)
        if al_truthy(xa_mac_adt_pat_has_wild_loop([nth(0, scl)], stbl)):
            return cons(reverse(vacc), scls)
        else:
            return xa_mac_adt_split_wilds(tail(scls), stbl, cons(scl, vacc))

# Flattens an `or`-pattern in an ADT arm and extracts field sub-clauses belonging to one variant.
def xa_mac_adt_collect_sub_or(alts, vname, hasg, guard, body, acc):
    if (alts is None):
        return acc
    else:
        p = head(alts)
        if (pairp(p) and symbolp(head(p)) and al_equal(string_downcase(str(head(p))), "or")):
            return xa_mac_adt_collect_sub_or(xa_append_fast(tail(p), tail(alts)), vname, hasg, guard, body, acc)
        elif (pairp(p) and symbolp(head(p)) and al_equal(string_downcase(str(head(p))), vname)):
            return xa_mac_adt_collect_sub_or(tail(alts), vname, hasg, guard, body, cons([tail(p), hasg, guard, body], acc))
        elif (symbolp(p) and al_equal(string_downcase(str(p)), vname)):
            return xa_mac_adt_collect_sub_or(tail(alts), vname, hasg, guard, body, cons([None, hasg, guard, body], acc))
        else:
            return xa_mac_adt_collect_sub_or(tail(alts), vname, hasg, guard, body, acc)

# Collects all variant-prefix sub-clauses matching a specific ADT variant name.
def xa_mac_adt_collect_subs(vcls, vname, acc):
    if (vcls is None):
        return reverse(acc)
    else:
        scl = head(vcls)
        pat = nth(0, scl)
        hasg = nth(1, scl)
        guard = nth(2, scl)
        body = nth(3, scl)
        if (pairp(pat) and symbolp(head(pat))):
            hn = string_downcase(str(head(pat)))
            if al_equal(hn, "or"):
                return xa_mac_adt_collect_subs(tail(vcls), vname, xa_mac_adt_collect_sub_or(tail(pat), vname, hasg, guard, body, acc))
            elif al_equal(hn, vname):
                return xa_mac_adt_collect_subs(tail(vcls), vname, cons([tail(pat), hasg, guard, body], acc))
            else:
                return xa_mac_adt_collect_subs(tail(vcls), vname, acc)
        elif (symbolp(pat) and al_equal(string_downcase(str(pat)), vname)):
            return xa_mac_adt_collect_subs(tail(vcls), vname, cons([None, hasg, guard, body], acc))
        else:
            return xa_mac_adt_collect_subs(tail(vcls), vname, acc)

# Compiles conjunctive field-pattern predicates for an ADT variant arm over `__xa_b_vec-ref` slots starting at 1.
def xa_mac_adt_fields_eval(fargs, vsym, idx, stbl, gid, tests):
    if (fargs is None):
        return cons(xa_mac_mk_and(reverse(tests)), gid)
    else:
        tr = xa_mac_pt_eval(head(fargs), [sym("__xa_b_vec-ref"), vsym, idx], True, None, stbl, gid)
        ntests = (tests if al_eq(head(tr), True) else cons(head(tr), tests))
        return xa_mac_adt_fields_eval(tail(fargs), vsym, (idx + 1), stbl, tail(tr), ntests)

# Pushes variable-bearing ADT field subpatterns onto the binding worklist paired with `__xa_b_vec-ref` projections.
def xa_mac_adt_fields_push(fargs, vsym, idx, stk):
    if (fargs is None):
        return stk
    else:
        fa = head(fargs)
        nstk = (
            cons(cons(fa, [sym("__xa_b_vec-ref"), vsym, idx]), stk)
            if al_truthy(xa_mac_pat_has_vars_p(fa))
            else stk
        )
        return xa_mac_adt_fields_push(tail(fargs), vsym, (idx + 1), nstk)

# Extracts `let*` variable bindings for all fields of a matched ADT variant.
def xa_mac_adt_fields_bnds(fargs, vsym, stbl, gid):
    stk = reverse(xa_mac_adt_fields_push(fargs, vsym, 1, None))
    if (stk is None):
        return cons(None, gid)
    else:
        return xa_mac_pb_loop(stk, True, None, stbl, gid)

# Checks whether any field pattern of an ADT variant arm contains a variable-bearing `or`-pattern.
def xa_mac_adt_fields_has_or_vars_p(fargs, stbl):
    if (fargs is None):
        return None
    elif al_truthy(xa_mac_pat_has_or_vars_p(head(fargs), True, stbl)):
        return True
    else:
        return xa_mac_adt_fields_has_or_vars_p(tail(fargs), stbl)

# Compiles one `or`-free ADT variant sub-clause (with optional `:when` guard) into a conditional branch.
def xa_mac_adt_sub_one_flat(fargs, hasg, guard, body, vsym, stbl, gid, next_acc):
    fr = xa_mac_adt_fields_eval(fargs, vsym, 1, stbl, gid, None)
    tst = head(fr)
    gid1 = tail(fr)
    br = xa_mac_adt_fields_bnds(fargs, vsym, stbl, gid1)
    bnds = head(br)
    gid2 = tail(br)
    if (hasg is None):
        bexpr = (body if (bnds is None) else [sym("let*"), bnds, body])
        return cons((bexpr if al_eq(tst, True) else [sym("if"), tst, bexpr, next_acc]), gid2)
    elif (bnds is None):
        ft = (guard if al_eq(tst, True) else [sym("and"), tst, guard])
        return cons([sym("if"), ft, body, next_acc], gid2)
    else:
        gc = [sym("let*"), bnds, [sym("if"), guard, True, None]]
        ft = (gc if al_eq(tst, True) else [sym("if"), tst, gc, None])
        tb = [sym("let*"), bnds, body]
        return cons([sym("if"), ft, tb, next_acc], gid2)

# Builds an `if` cascade over distributed ADT field-pattern disjuncts returning matched bindings on first hit.
def xa_mac_adt_sub_or_vals(rfpats, vsym, succ_vals, stbl, gid, acc):
    if (rfpats is None):
        return cons(acc, gid)
    else:
        fa = head(rfpats)
        fr = xa_mac_adt_fields_eval(fa, vsym, 1, stbl, gid, None)
        tst = head(fr)
        gid1 = tail(fr)
        br = xa_mac_adt_fields_bnds(fa, vsym, stbl, gid1)
        bnds = head(br)
        gid2 = tail(br)
        bexpr = (succ_vals if (bnds is None) else [sym("let*"), bnds, succ_vals])
        nacc = (bexpr if al_eq(tst, True) else [sym("if"), tst, bexpr, acc])
        return xa_mac_adt_sub_or_vals(tail(rfpats), vsym, succ_vals, stbl, gid2, nacc)

# Strips the temporary `__xa_flds` wrapper symbol from distributed ADT field-list disjuncts.
def xa_mac_adt_sub_disj_args(fdisjs, acc):
    if (fdisjs is None):
        return reverse(acc)
    else:
        return xa_mac_adt_sub_disj_args(tail(fdisjs), cons(tail(head(fdisjs)), acc))

# Lowers one ADT variant sub-clause, routing variable-bearing field `or`-patterns through `xa-mac-or-bind-once`.
def xa_mac_adt_sub_one(fargs, hasg, guard, body, vsym, stbl, gid, next_acc):
    if (xa_mac_adt_fields_has_or_vars_p(fargs, stbl) is None):
        return xa_mac_adt_sub_one_flat(fargs, hasg, guard, body, vsym, stbl, gid, next_acc)
    else:
        fpat = cons(sym("__xa_flds"), fargs)
        fdisjs = xa_mac_adt_sub_disj_args(xa_mac_pat_dist_ors([fpat], None, 0), None)
        vnames = reverse(xa_mac_avl_vals_stk([xa_mac_pat_flat_vars_loop(fargs, True, stbl, None)], None))
        return xa_mac_or_bind_once(fdisjs, vsym, True, vnames, hasg, guard, body, next_acc, stbl, gid, True)

# Bounded AST node counter. Walk each cdr spine directly and queue only nested pair heads.
def xa_mac_count_nodes_spine(e, stk, cnt, maxcnt):
    if (cnt > maxcnt):
        return cnt
    elif (not pairp(e)):
        return xa_mac_count_nodes_lim(stk, (cnt + 1), maxcnt)
    elif pairp(head(e)):
        return xa_mac_count_nodes_spine(tail(e), cons(head(e), stk), (cnt + 1), maxcnt)
    else:
        return xa_mac_count_nodes_spine(tail(e), stk, (cnt + 2), maxcnt)

# Bounded explicit-stack AST node counter used to short-circuit sandbox size checks.
def xa_mac_count_nodes_lim(stk, cnt, maxcnt):
    if (stk is None):
        return cnt
    elif (cnt > maxcnt):
        return cnt
    else:
        return xa_mac_count_nodes_spine(head(stk), tail(stk), cnt, maxcnt)

# Enforces the sandbox expansion size limit (`__sbx_nodelim`) to block exponential macro-expansion bombs.
def xa_mac_sbx_chk(expr, stbl):
    hit = xa_avl_get("__sbx_nodelim", stbl)
    if (hit is None):
        return True
    else:
        lim = tail(hit)
        if (xa_mac_count_nodes_lim([expr], 0, lim) > lim):
            raise RuntimeError("Sandbox error: expanded expression too large")
        else:
            return True

# Right-folds multiple sub-clauses for the same ADT variant into a fallback chain ending at `elsebody`.
def xa_mac_adt_subchain_loop(rsubs, vsym, stbl, gid, acc):
    if (rsubs is None):
        return cons(acc, gid)
    else:
        sc = head(rsubs)
        fargs = nth(0, sc)
        hasg = nth(1, sc)
        guard = nth(2, sc)
        body = xa_mac_mk_progn(nth(3, sc))
        sr = xa_mac_adt_sub_one(fargs, hasg, guard, body, vsym, stbl, gid, acc)
        _chk = xa_mac_sbx_chk(head(sr), stbl)
        return xa_mac_adt_subchain_loop(tail(rsubs), vsym, stbl, tail(sr), head(sr))

# Emits `case` jump-table arms per ADT variant with runtime arity-corruption guards and fast direct `let` bindings.
def xa_mac_adt_build_arms(vmeta, vcls, vsym, stbl, elsebody, gid, arms):
    if (vmeta is None):
        return cons(reverse(arms), gid)
    else:
        vent = head(vmeta)
        vname = nth(0, vent)
        tagk = nth(1, vent)
        exp = xa_list_len(nth(2, vent))
        subs = xa_mac_adt_collect_subs(vcls, vname, None)
        if (subs is None):
            return xa_mac_adt_build_arms(tail(vmeta), vcls, vsym, stbl, elsebody, gid, arms)
        else:
            s0 = head(subs)
            if ((tail(subs) is None) and
                (nth(1, s0) is None) and
                al_truthy(xa_mac_adt_simple_fields_p(nth(0, s0), stbl))):
                bnds = xa_mac_adt_build_bnds(nth(0, s0), vsym, 1, None)
                bexpr = xa_mac_mk_progn(nth(3, s0))
                armbody0 = (bexpr if (bnds is None) else [sym("let"), bnds, bexpr])
                armbody = [
                    sym("if"),
                    [sym("__xa_b_fx="), [sym("__xa_b_vec-len"), vsym], (exp + 1)],
                    armbody0,
                    [sym("__xa_b_error"), "Match error: corrupted ADT arity"]
                ]
                arm = [[tagk], armbody]
                return xa_mac_adt_build_arms(tail(vmeta), vcls, vsym, stbl, elsebody, gid, cons(arm, arms))
            else:
                cr = xa_mac_adt_subchain_loop(reverse(subs), vsym, stbl, gid, elsebody)
                armbody = [
                    sym("if"),
                    [sym("__xa_b_fx="), [sym("__xa_b_vec-len"), vsym], (exp + 1)],
                    head(cr),
                    [sym("__xa_b_error"), "Match error: corrupted ADT arity"]
                ]
                arm = [[tagk], armbody]
                return xa_mac_adt_build_arms(tail(vmeta), vcls, vsym, stbl, elsebody, tail(cr), cons(arm, arms))

# Pushes `or`-pattern alternatives onto the duplicate-variable checker worklist, capping expansion at 64 branches.
def xa_mac_pat_dup_push_or(args, rem, seen, alts, brcnt):
    if (args is None):
        return cons(alts, brcnt)
    else:
        nb = (brcnt + 1)
        if (nb > 64):
            raise RuntimeError("Match error: pattern or-expansion limit exceeded")
        else:
            return xa_mac_pat_dup_push_or(tail(args), rem, seen, cons(cons(cons(head(args), rem), seen), alts), nb)

# Explicit-stack checker verifying no match pattern binds the same variable twice along any `or` path.
def xa_mac_pat_dup_loop(stk, seen, alts, allow_adt, stbl, brcnt, orsteps, steps):
    if (steps > 65536):
        raise RuntimeError("Match pattern complexity limit exceeded")
    else:
        nsteps = (steps + 1)
        if (stk is None):
            if (alts is None):
                return True
            else:
                nx = head(alts)
                return xa_mac_pat_dup_loop(head(nx), tail(nx), tail(alts), allow_adt, stbl, brcnt, orsteps, nsteps)
        else:
            p = head(stk)
            rem = tail(stk)
            if al_truthy((
                (
                    al_bool((xa_sb_has_p(("__data_var:" + string_downcase(str(p))), stbl) is None))
                    if al_truthy(allow_adt)
                    else True
                )
                if al_truthy(xa_mac_pat_is_var_p(p))
                else None
            )):
                nm = str(p)
                low = string_downcase(nm)
                if (not (xa_sb_has_p(low, seen) is None)):
                    raise RuntimeError(("Match error: duplicate pattern variable " + nm))
                else:
                    return xa_mac_pat_dup_loop(rem, xa_avl_put(low, True, seen), alts, allow_adt, stbl, brcnt, orsteps, nsteps)
            elif (pairp(p) is None):
                return xa_mac_pat_dup_loop(rem, seen, alts, allow_adt, stbl, brcnt, orsteps, nsteps)
            else:
                hd = head(p)
                if (symbolp(hd) is None):
                    return xa_mac_pat_dup_loop(rem, seen, alts, allow_adt, stbl, brcnt, orsteps, nsteps)
                else:
                    hn = string_downcase(str(hd))
                    if (xa_proper_list_p(tail(p)) is None):
                        raise RuntimeError(("match: invalid or pattern" if al_equal(hn, "or") else "match: invalid pattern list"))
                    elif (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                        return xa_mac_pat_dup_loop(rem, seen, alts, allow_adt, stbl, brcnt, orsteps, nsteps)
                    elif al_equal(hn, "or"):
                        nos = (orsteps + 1)
                        if (nos > 512):
                            raise RuntimeError("Match error: pattern or-expansion limit exceeded")
                        elif (tail(p) is None):
                            return xa_mac_pat_dup_loop(rem, seen, alts, allow_adt, stbl, brcnt, nos, nsteps)
                        else:
                            pr = xa_mac_pat_dup_push_or(tail(tail(p)), rem, seen, alts, brcnt)
                            return xa_mac_pat_dup_loop(cons(head(tail(p)), rem), seen, head(pr), allow_adt, stbl, tail(pr), nos, nsteps)
                    else:
                        return xa_mac_pat_dup_loop(xa_rev_prepend(tail(p), rem), seen, alts, allow_adt, stbl, brcnt, orsteps, nsteps)

# Enforces duplicate-variable and `or`-variable-consistency invariants across every clause of a `match`.
def xa_mac_check_clause_dups(scls, allow_adt, stbl):
    if (scls is None):
        return True
    else:
        cl = head(scls)
        _ok = (xa_mac_pat_dup_loop([head(cl)], None, None, allow_adt, stbl, 1, 0, 0) if pairp(cl) else True)
        _orok = (xa_mac_check_or_vars_pat(head(cl), allow_adt, stbl) if pairp(cl) else True)
        return xa_mac_check_clause_dups(tail(scls), allow_adt, stbl)

# Tests whether an ADT `or`-pattern spans more than one variant, disabling single-variant `case` grouping.
def xa_mac_adt_or_multi_p(alts, seen):
    if (alts is None):
        return None
    else:
        p = head(alts)
        if (pairp(p) and symbolp(head(p))):
            hn = string_downcase(str(head(p)))
            if al_equal(hn, "or"):
                return xa_mac_adt_or_multi_p(xa_append_fast(tail(p), tail(alts)), seen)
            elif (seen is None):
                return xa_mac_adt_or_multi_p(tail(alts), hn)
            elif al_equal(hn, seen):
                return xa_mac_adt_or_multi_p(tail(alts), seen)
            else:
                return True
        elif symbolp(p):
            sn = string_downcase(str(p))
            if (seen is None):
                return xa_mac_adt_or_multi_p(tail(alts), sn)
            elif al_equal(sn, seen):
                return xa_mac_adt_or_multi_p(tail(alts), seen)
            else:
                return True
        else:
            return True

# Forces sequential lowering when grouping an OR arm by tag could change its guard or alternative order.
def xa_mac_adt_needs_sequential_or_p(vcls, stbl):
    if (vcls is None):
        return None
    else:
        pat = nth(0, head(vcls))
        if (pairp(pat) and symbolp(head(pat)) and al_equal(string_downcase(str(head(pat))), "or")):
            if (al_truthy(nth(1, head(vcls))) or al_truthy(xa_mac_adt_or_multi_p(tail(pat), None))):
                return True
            else:
                return xa_mac_adt_needs_sequential_or_p(tail(vcls), stbl)
        else:
            return xa_mac_adt_needs_sequential_or_p(tail(vcls), stbl)

# Counts unquoted occurrences of a placeholder symbol to check whether `case` arms fall back to the `else` expression.
def xa_mac_count_sym_loop(stk, target, cnt):
    if (stk is None):
        return cnt
    else:
        e = head(stk)
        rem = tail(stk)
        if al_eq(e, target):
            return xa_mac_count_sym_loop(rem, target, (cnt + 1))
        elif pairp(e):
            hd = head(e)
            if (symbolp(hd) and
                (al_equal(string_downcase(str(hd)), "quote") or al_equal(str(hd), "__xa_vec_lit"))):
                return xa_mac_count_sym_loop(rem, target, cnt)
            else:
                return xa_mac_count_sym_loop(cons(head(e), cons(tail(e), rem)), target, cnt)
        else:
            return xa_mac_count_sym_loop(rem, target, cnt)

# Explicit-stack rewriter substituting the `else` placeholder symbol inside generated ADT `case` arms.
def xa_mac_subst_sym_eval(expr, target, rep, kstk):
    if al_eq(expr, target):
        return xa_mac_subst_sym_cont(rep, target, rep, kstk)
    elif pairp(expr):
        hd = head(expr)
        if (symbolp(hd) and
            (al_equal(string_downcase(str(hd)), "quote") or al_equal(str(hd), "__xa_vec_lit"))):
            return xa_mac_subst_sym_cont(expr, target, rep, kstk)
        else:
            return xa_mac_subst_sym_eval(hd, target, rep, cons([0, tail(expr)], kstk))
    else:
        return xa_mac_subst_sym_cont(expr, target, rep, kstk)

# Continuation step of `xa-mac-subst-sym-eval` rebuilding cons cells bottom-up.
def xa_mac_subst_sym_cont(val, target, rep, kstk):
    if (kstk is None):
        return val
    else:
        fr = head(kstk)
        rem = tail(kstk)
        if al_equal(head(fr), 0):
            return xa_mac_subst_sym_eval(nth(1, fr), target, rep, cons([1, val], rem))
        else:
            return xa_mac_subst_sym_cont(cons(nth(1, fr), val), target, rep, rem)

# Main `match` macro expander: validates patterns, checks ADT exhaustiveness, and emits a tag `case` table
# or `if` chain.
def xa_mac_expand_match(scrut, clauses, stbl, gid):
    scls0 = xa_mac_split_all_clauses(clauses, None)
    adt = xa_mac_adt_detect(clauses, stbl)
    allow_adt = (True if (not (adt is None)) else xa_mac_has_any_adt_p(clauses, stbl))
    _dup = xa_mac_check_clause_dups(scls0, allow_adt, stbl)
    gp = xa_mac_gensym(gid)
    vsym = head(gp)
    gid1 = tail(gp)
    res = (
        (
            lambda cr:
                cons([sym("let"), [[vsym, scrut]], head(cr)], tail(cr))
        )(xa_mac_match_scls_loop(reverse(scls0), vsym, allow_adt, stbl, gid1, None))
        if (adt is None)
        else (
            lambda tname:
                (
                    lambda vmeta:
                        (
                            lambda scls:
                                (
                                    lambda vres:
                                        (
                                            lambda seen:
                                                (
                                                    lambda haswild:
                                                        (
                                                            lambda canjtbl:
                                                                (
                                                                    lambda targs:
                                                                        (
                                                                            lambda _ok:
                                                                                (
                                                                                    lambda sp:
                                                                                        (
                                                                                            (
                                                                                                lambda cr:
                                                                                                    cons([sym("let"), [[vsym, scrut]], head(cr)], tail(cr))
                                                                                            )(xa_mac_match_scls_loop(reverse(scls), vsym, True, stbl, gid1, (None if al_truthy(haswild) else [sym("__xa_b_error"), "Match failure"])))
                                                                                            if ((canjtbl is None) or al_truthy(xa_mac_adt_needs_sequential_or_p(head(sp), stbl)))
                                                                                            else (
                                                                                                lambda vcls:
                                                                                                    (
                                                                                                        lambda wcls:
                                                                                                            (
                                                                                                                lambda egp:
                                                                                                                    (
                                                                                                                        lambda esym:
                                                                                                                            (
                                                                                                                                lambda ar:
                                                                                                                                    (
                                                                                                                                        lambda scnt:
                                                                                                                                            (
                                                                                                                                                (
                                                                                                                                                    lambda cr:
                                                                                                                                                        cons([sym("let"), [[vsym, scrut]], head(cr)], tail(cr))
                                                                                                                                                )(xa_mac_match_scls_loop(reverse(scls), vsym, True, stbl, tail(egp), (None if al_truthy(haswild) else [sym("__xa_b_error"), "Match failure"])))
                                                                                                                                                if ((scnt > 0) and (not (wcls is None)))
                                                                                                                                                else (
                                                                                                                                                    lambda er:
                                                                                                                                                        (
                                                                                                                                                            lambda elsebody:
                                                                                                                                                                (
                                                                                                                                                                    lambda arms2:
                                                                                                                                                                        (
                                                                                                                                                                            lambda tagexpr:
                                                                                                                                                                                (
                                                                                                                                                                                    lambda caseexpr:
                                                                                                                                                                                        cons([sym("let"), [[vsym, scrut]], caseexpr], tail(er))
                                                                                                                                                                                )(cons(sym("case"), cons(tagexpr, xa_append_fast(arms2, [[sym("else"), elsebody]]))))
                                                                                                                                                                        )([
                                                                                                                                                                                sym("if"),
                                                                                                                                                                                [sym("and"), [sym("__xa_b_vecp"), vsym], [sym("__xa_b_fx>="), [sym("__xa_b_vec-len"), vsym], 1]],
                                                                                                                                                                                [sym("__xa_b_vec-ref"), vsym, 0],
                                                                                                                                                                                -1
                                                                                                                                                                            ])
                                                                                                                                                                )((head(ar) if al_equal(scnt, 0) else xa_mac_subst_sym_eval(head(ar), esym, elsebody, None)))
                                                                                                                                                        )(head(er))
                                                                                                                                                )((
                                                                                                                                                        cons([sym("__xa_b_error"), "Match failure"], tail(ar))
                                                                                                                                                        if (wcls is None)
                                                                                                                                                        else xa_mac_match_scls_loop(reverse(wcls), vsym, True, stbl, tail(ar), (None if al_truthy(haswild) else [sym("__xa_b_error"), "Match failure"]))
                                                                                                                                                    ))
                                                                                                                                            )
                                                                                                                                    )(xa_mac_count_sym_loop([head(ar)], esym, 0))
                                                                                                                            )(xa_mac_adt_build_arms(vmeta, vcls, vsym, stbl, esym, tail(egp), None))
                                                                                                                    )(head(egp))
                                                                                                            )(xa_mac_gensym(gid1))
                                                                                                    )(tail(sp))
                                                                                            )(head(sp))
                                                                                        )
                                                                                )((xa_mac_adt_split_wilds(scls, stbl, None) if al_truthy(canjtbl) else None))
                                                                        )((xa_mac_adt_check_exhaust(vmeta, seen, tname, scls, targs, stbl) if (haswild is None) else True))
                                                                )(xa_mac_scrut_targs(scrut, tname, stbl))
                                                        )(nth(2, vres))
                                                )(nth(1, vres))
                                        )(nth(0, vres))
                                )(xa_mac_adt_validate_scls(scls, tname, stbl, None, None, None, None, True))
                        )(xa_mac_adt_norm_scls(scls0, None))
                )(nth(1, adt))
        )(head(adt))
    )
    _chk = xa_mac_sbx_chk(head(res), stbl)
    return res

# Explicit-stack continuation helper recursively macro-expanding every element of a list.
def xa_mac_rw_list(xs, kstk, stbl, gid):
    if (xs is None):
        return xa_mac_rw_cont(None, kstk, stbl, gid)
    else:
        return xa_mac_rw_eval(head(xs), cons([0, None, tail(xs)], kstk), stbl, gid)

# Explicit-stack continuation helper macro-expanding `case` clause bodies while leaving key datums intact.
def xa_mac_rw_clauses(cls, kstk, stbl, gid):
    if (cls is None):
        return xa_mac_rw_cont(None, kstk, stbl, gid)
    else:
        cl0 = head(cls)
        return xa_mac_rw_list(tail(cl0), cons([4, None, tail(cls), head(cl0)], kstk), stbl, gid)

# Validates a typed `let`/`let*` binder `((x T) init)` and returns `(unique-base . raw-type)` so macro
# expansion preserves the declared type for `xa-gtyp-*` checking.
def xa_mac_rw_bnd_type_in(b, stbl):
    if (pairp(b) and pairp(head(b))):
        lhs = head(b)
        if ((symbolp(head(lhs)) is None) or (pairp(tail(lhs)) is None) or (not (tail(tail(lhs)) is None))):
            raise RuntimeError("Invalid typed binding in let/let*")
        else:
            rawt = nth(1, lhs)
            _vchk = xa_chk_not_values_type(rawt)
            fntp = (
                None
                if (stbl is None)
                else (lambda h: (None if (h is None) else tail(h)))(xa_avl_get("__fn_tparams", stbl))
            )
            _chk = xa_norm_type_val_in(rawt, stbl, None, fntp, True)
            utyp = (xa_type_unique_base(rawt) if al_truthy(xa_type_is_unique_p(rawt)) else None)
            return cons(utyp, rawt)
    else:
        return None

# Validates a typed `let`/`let*` binder `((x T) init)` and returns the base container name when `T` is `!T`.
def xa_mac_rw_bnd_unique_in(b, stbl):
    ti = xa_mac_rw_bnd_type_in(b, stbl)
    if (ti is None):
        return None
    else:
        return head(ti)

# Explicit-stack macro rewriter for `let`/`let*` that strips/checks binder types and tags `!T` bindings
# with `__xa_uniq`.
def xa_mac_rw_let(hd, args, kstk, stbl, gid):
    bnds = head(args)
    body = tail(args)
    if (bnds is None):
        return xa_mac_rw_list(body, cons([1, [hd, None]], kstk), stbl, gid)
    else:
        b0 = head(bnds)
        return xa_mac_rw_eval(nth(1, b0), cons([2, hd, None, tail(bnds), body, xa_mac_bnd_var(b0), xa_mac_rw_bnd_type_in(b0, stbl)], kstk), stbl, gid)

# Explicit-stack macro rewriter expanding all test and body expressions of a `cond` form.
def xa_mac_rw_cond(hd, args, kstk, stbl, gid):
    if (args is None):
        return xa_mac_rw_cont([hd], kstk, stbl, gid)
    else:
        k1 = cons([1, [hd]], kstk)
        return xa_mac_rw_list(head(args), cons([3, None, tail(args)], k1), stbl, gid)

# Parses `recv-match` clauses (patterns, `:when` guards, and final `((:after ms) ...)` timeout) with syntax checks.
def xa_mac_parse_recv_raw(clauses, seen_after, pcls, after_spec):
    if (clauses is None):
        if ((pcls is None) and (seen_after is None)):
            raise RuntimeError("recv-match: expected at least one clause")
        else:
            return [reverse(pcls), seen_after, after_spec]
    elif (pairp(clauses) is None):
        raise RuntimeError("Malformed recv-match: improper argument list")
    else:
        cl = head(clauses)
        if ((pairp(cl) is None) or (xa_proper_list_p(cl) is None)):
            raise RuntimeError("recv-match: invalid clause")
        elif al_truthy(seen_after):
            raise RuntimeError("recv-match: :after clause must be last")
        else:
            c0 = head(cl)
            if (symbolp(c0) and al_equal(string_downcase(str(c0)), ":after")):
                raise RuntimeError("recv-match: :after clause must be ((:after timeout-ms) body...)")
            elif (pairp(c0) and symbolp(head(c0)) and al_equal(string_downcase(str(head(c0))), ":after")):
                if ((pairp(tail(c0)) is None) or (not (tail(tail(c0)) is None))):
                    raise RuntimeError("recv-match: :after expects 1 timeout expression")
                else:
                    return xa_mac_parse_recv_raw(tail(clauses), True, pcls, cons(nth(1, c0), tail(cl)))
            else:
                crest = tail(cl)
                if (pairp(crest) and symbolp(head(crest)) and al_equal(string_downcase(str(head(crest))), ":when")):
                    if (pairp(tail(crest)) is None):
                        raise RuntimeError("recv-match: :when expects guard expression")
                    else:
                        item = [xa_mac_norm_top_else(c0), True, nth(1, crest), tail(tail(crest))]
                        return xa_mac_parse_recv_raw(tail(clauses), None, cons(item, pcls), after_spec)
                else:
                    item = [xa_mac_norm_top_else(c0), None, True, crest]
                    return xa_mac_parse_recv_raw(tail(clauses), None, cons(item, pcls), after_spec)

# Encodes parsed `recv-match` clauses as pseudo-clauses so `xa-mac-rw-clauses` expands guards and bodies uniformly.
def xa_mac_recv_to_clauses_loop(pcls, acc):
    if (pcls is None):
        return reverse(acc)
    else:
        cl = head(pcls)
        enc = cons([head(cl), nth(1, cl)], cons(nth(2, cl), nth(3, cl)))
        return xa_mac_recv_to_clauses_loop(tail(pcls), cons(enc, acc))

# Appends any `:after` timeout arm under `__xa_after_tag` onto the encoded `recv-match` clause list.
def xa_mac_recv_to_clauses(parsed):
    base = xa_mac_recv_to_clauses_loop(head(parsed), None)
    if al_truthy(nth(1, parsed)):
        return xa_append_fast(base, [cons([sym("__xa_after_tag")], nth(2, parsed))])
    else:
        return base

# Scans `recv-match` pattern heads for ADT variants to enable ADT pattern matching on mailbox messages.
def xa_mac_adt_detect_recv(pcls, stbl):
    if (pcls is None):
        return None
    else:
        cl = head(pcls)
        hit = xa_mac_adt_detect_pat([head(head(cl))], stbl)
        if (hit is None):
            return xa_mac_adt_detect_recv(tail(pcls), stbl)
        else:
            return hit

# Separates expanded `recv-match` pattern clauses from the optional `__xa_after_tag` timeout arm.
def xa_mac_recv_split_after(rws, pacc):
    if (rws is None):
        return [reverse(pacc), None, None]
    else:
        cl = head(rws)
        if al_equal(head(head(cl)), sym("__xa_after_tag")):
            return [reverse(pacc), True, tail(cl)]
        else:
            return xa_mac_recv_split_after(tail(rws), cons(cl, pacc))

# Emits the AST loop restoring skipped message envelopes to the actor stash in original arrival order.
def xa_mac_recv_stash_expr(qsym, sksym):
    return [
        sym("progn"),
        [
            sym("__xa_while"),
            [sym("__xa_b_pairp"), sksym],
            [
                sym("progn"),
                [sym("__xa_setq"), qsym, [sym("__xa_b_cons"), [sym("__xa_b_car"), sksym], qsym]],
                [sym("__xa_setq"), sksym, [sym("__xa_b_cdr"), sksym]]
            ]
        ],
        [sym("__xa_recv_stash_put"), qsym]
    ]

# Wraps a `recv-match` `:when` guard: installs the skipped, peeked and remaining stash envelopes in `TLS[65480]` FIFO
# order (enveloping an MPSC message once), then reconciles the post-guard stash purely by envelope identity. The
# installed view is cached in the view symbol (rsyms 10) and reused while it stays exact (skipping a message keeps
# its content), so a scan of N messages whose guards all run builds the view once instead of N times.
def xa_mac_recv_guard_wrap(rguard, rsyms, gid):
    mgsym = nth(0, rsyms)
    qsym = nth(1, rsyms)
    sksym = nth(2, rsyms)
    stlsym = nth(5, rsyms)
    q0oksym = nth(7, rsyms)
    mesym = nth(9, rsyms)
    vwsym = nth(10, rsyms)
    g0 = xa_mac_gensym(gid)
    accsym = head(g0)
    g1 = xa_mac_gensym(tail(g0))
    tmpsym = head(g1)
    g2 = xa_mac_gensym(tail(g1))
    savedsym = head(g2)
    g3 = xa_mac_gensym(tail(g2))
    gvsym = head(g3)
    g4 = xa_mac_gensym(tail(g3))
    postsym = head(g4)
    g5 = xa_mac_gensym(tail(g4))
    sfsym = head(g5)
    g6 = xa_mac_gensym(tail(g5))
    cursym = head(g6)
    g7 = xa_mac_gensym(tail(g6))
    nsksym = head(g7)
    build_saved = [
        sym("let"),
        [[accsym, [sym("__xa_b_cons"), mesym, qsym]], [tmpsym, sksym]],
        [
            sym("__xa_while"),
            [sym("__xa_b_pairp"), tmpsym],
            [
                sym("progn"),
                [sym("__xa_setq"), accsym, [sym("__xa_b_cons"), [sym("__xa_b_car"), tmpsym], accsym]],
                [sym("__xa_setq"), tmpsym, [sym("__xa_b_cdr"), tmpsym]]
            ]
        ],
        accsym
    ]
    reconcile = [
        sym("let"),
        [[sfsym, savedsym], [cursym, postsym], [nsksym, None]],
        [sym("__xa_setq"), q0oksym, None],
        [sym("__xa_setq"), vwsym, None],
        [
            sym("__xa_while"),
            [
                sym("and"),
                [sym("__xa_b_pairp"), cursym],
                [sym("__xa_b_not"), [sym("__xa_b_eq"), [sym("__xa_b_car"), sfsym], mesym]]
            ],
            [
                sym("if"),
                [sym("__xa_b_eq"), [sym("__xa_b_car"), cursym], [sym("__xa_b_car"), sfsym]],
                [
                    sym("progn"),
                    [sym("__xa_setq"), nsksym, [sym("__xa_b_cons"), [sym("__xa_b_car"), cursym], nsksym]],
                    [sym("__xa_setq"), cursym, [sym("__xa_b_cdr"), cursym]],
                    [sym("__xa_setq"), sfsym, [sym("__xa_b_cdr"), sfsym]]
                ],
                [sym("__xa_setq"), sfsym, [sym("__xa_b_cdr"), sfsym]]
            ]
        ],
        [sym("__xa_setq"), sksym, nsksym],
        [
            sym("if"),
            [sym("and"), [sym("__xa_b_pairp"), cursym], [sym("__xa_b_eq"), [sym("__xa_b_car"), cursym], mesym]],
            [sym("__xa_setq"), qsym, [sym("__xa_b_cdr"), cursym]],
            [sym("progn"), [sym("__xa_setq"), stlsym, True], [sym("__xa_setq"), qsym, cursym]]
        ]
    ]
    wrapped = [
        sym("progn"),
        [sym("if"), mesym, None, [sym("__xa_setq"), mesym, [sym("__xa_b_cons"), mgsym, None]]],
        [
            sym("let"),
            [[savedsym, [sym("progn"), [sym("if"), vwsym, None, [sym("__xa_setq"), vwsym, build_saved]], vwsym]]],
            [sym("__xa_recv_stash_put"), savedsym],
            [
                sym("let"),
                [[gvsym, rguard]],
                [
                    sym("let"),
                    [[postsym, [sym("__xa_recv_stash_take")]]],
                    [sym("if"), [sym("__xa_b_eq"), postsym, savedsym], None, reconcile]
                ],
                gvsym
            ]
        ]
    ]
    return cons(wrapped, tail(g7))

# Checks whether any parsed `recv-match` pattern clause carries a `:when` guard.
def xa_mac_recv_has_guard_p(pcls):
    if (pcls is None):
        return None
    elif al_truthy(nth(1, head(head(pcls)))):
        return True
    else:
        return xa_mac_recv_has_guard_p(tail(pcls))

# Returns list of pattern variable symbols for a `recv-match` pattern.
def xa_mac_recv_pvars(pat, allow_adt, stbl):
    return xa_mac_strs_to_syms(reverse(xa_mac_avl_vals_stk([xa_mac_pat_flat_vars_loop([pat], allow_adt, stbl, None)], None)), None)

# Generates gensym capture temporaries for each pattern variable.
def xa_mac_recv_gen_caps(pvars, gid, acc):
    if (pvars is None):
        return cons(reverse(acc), gid)
    else:
        g = xa_mac_gensym(gid)
        return xa_mac_recv_gen_caps(tail(pvars), tail(g), cons(head(g), acc))

# Builds `__xa_setq` capture chain copying pattern variables into their capture temps.
def xa_mac_recv_cap_setqs(pvars, caps, acc):
    if (pvars is None):
        return reverse(acc)
    else:
        return xa_mac_recv_cap_setqs(tail(pvars), tail(caps), cons([sym("__xa_setq"), head(caps), head(pvars)], acc))

# Accumulates `(cap nil)` let-bindings for capture temporaries.
def xa_mac_recv_acc_capbnds(caps, acc):
    if (caps is None):
        return acc
    else:
        return xa_mac_recv_acc_capbnds(tail(caps), cons([head(caps), None], acc))

# Zips pattern variable symbols and capture temps into `((v1 cap1) ...)` let-bindings.
def xa_mac_recv_zip_bnds(pvars, caps, acc):
    if (pvars is None):
        return reverse(acc)
    else:
        return xa_mac_recv_zip_bnds(tail(pvars), tail(caps), cons([head(pvars), head(caps)], acc))

# Wraps a clause body in a `let` rebinding pattern variables from their capture temporaries.
def xa_mac_recv_rebind_body(pvars, caps, bexpr):
    if (pvars is None):
        return bexpr
    else:
        return [sym("let"), xa_mac_recv_zip_bnds(pvars, caps, None), bexpr]

# Tail-recursively folds reversed dispatch entries into an `if`-chain dispatching on `armsym`.
def xa_mac_recv_build_dispatch_loop(rdinfo, armsym, acc):
    if (rdinfo is None):
        return acc
    else:
        entry = head(rdinfo)
        aidx = head(entry)
        pvars = nth(1, entry)
        caps = nth(2, entry)
        bexpr = nth(3, entry)
        rbody = xa_mac_recv_rebind_body(pvars, caps, bexpr)
        return xa_mac_recv_build_dispatch_loop(tail(rdinfo), armsym, [sym("if"), [sym("__xa_b_eq"), armsym, aidx], rbody, acc])

# Builds an `if`-chain dispatching on `armsym` to evaluate each clause body in tail position.
# When `has-fb` is nil, the last arm becomes the unconditional else branch (no dead-nil residual).
def xa_mac_recv_build_dispatch(dinfo, armsym, has_fb, fallback):
    if (dinfo is None):
        return fallback
    else:
        rd = reverse(dinfo)
        if al_truthy(has_fb):
            return xa_mac_recv_build_dispatch_loop(rd, armsym, fallback)
        else:
            last_e = head(rd)
            last_body = xa_mac_recv_rebind_body(nth(1, last_e), nth(2, last_e), nth(3, last_e))
            return xa_mac_recv_build_dispatch_loop(tail(rd), armsym, last_body)

# Compiles `recv-match` arms with TCO: pattern tests capture variables and set an arm index inside the loop,
# then clause bodies execute in tail position after the loop via dispatch on the arm index.
def xa_mac_recv_clauses_loop(rcls, rsyms, any_g, allow_adt, stbl, gid, acc, aidx, dacc, capbnds):
    if (rcls is None):
        mexpr = (None if (acc is None) else (head(acc) if (tail(acc) is None) else cons(sym("or"), acc)))
        return [mexpr, gid, reverse(dacc), reverse(capbnds)]
    else:
        mgsym = nth(0, rsyms)
        qsym = nth(1, rsyms)
        sksym = nth(2, rsyms)
        rssym = nth(3, rsyms)
        dnsym = nth(4, rsyms)
        stlsym = nth(5, rsyms)
        q0sym = nth(6, rsyms)
        q0oksym = nth(7, rsyms)
        fromqsym = nth(8, rsyms)
        cl = head(rcls)
        hdr = head(cl)
        pat = head(hdr)
        hasg = nth(1, hdr)
        rguard0 = head(tail(cl))
        rbody = tail(tail(cl))
        _dup = xa_mac_pat_dup_loop([pat], None, None, allow_adt, stbl, 1, 0, 0)
        _orok = xa_mac_check_or_vars_pat(pat, allow_adt, stbl)
        bexpr0 = xa_mac_mk_progn(rbody)
        pvars = xa_mac_recv_pvars(pat, allow_adt, stbl)
        gc = xa_mac_recv_gen_caps(pvars, gid, None)
        caps = head(gc)
        gid1 = tail(gc)
        cap_setqs = xa_mac_recv_cap_setqs(pvars, caps, None)
        act = cons(
            sym("progn"),
            cons(
                [
                    sym("if"),
                    [sym("and"), [sym("__xa_b_not"), fromqsym], q0oksym],
                    [sym("__xa_recv_stash_put"), q0sym],
                    xa_mac_recv_stash_expr(qsym, sksym)
                ],
                xa_append_fast(cap_setqs, [[sym("__xa_setq"), rssym, aidx], [sym("__xa_setq"), dnsym, True], True])
            )
        )
        gw = (xa_mac_recv_guard_wrap(rguard0, rsyms, gid1) if al_truthy(hasg) else cons(rguard0, gid1))
        mr = xa_mac_match_clause_one(pat, hasg, head(gw), act, mgsym, allow_adt, stbl, tail(gw), None)
        cl_expr = ([sym("if"), stlsym, None, head(mr)] if al_truthy(any_g) else head(mr))
        dentry = [aidx, pvars, caps, bexpr0]
        new_capbnds = xa_mac_recv_acc_capbnds(caps, capbnds)
        return xa_mac_recv_clauses_loop(tail(rcls), rsyms, any_g, allow_adt, stbl, tail(mr), cons(cl_expr, acc), (aidx + 1), cons(dentry, dacc), new_capbnds)

# Emits the guarded `recv-match` mailbox drain run after each blocking pull: it invalidates the cached guard view and
# moves up to 64 + (messages drained so far) further already-queued messages into the scan queue as envelopes, so the
# view is rebuilt once per batch rather than once per message. Draining stops at an empty mailbox (never blocks).
def xa_mac_recv_drain_exprs(qsym, q0oksym, vwsym, dtsym, dasym, dcsym, dmsym, dgsym):
    return [
        [sym("__xa_setq"), vwsym, None],
        [
            sym("let"),
            [[dasym, None], [dcsym, 0], [dmsym, True]],
            [
                sym("__xa_while"),
                dmsym,
                [
                    sym("if"),
                    [sym("__xa_b_fx<"), dcsym, [sym("__xa_b_fx+"), dtsym, 64]],
                    [
                        sym("let"),
                        [[dgsym, [sym("__xa_recv_mbox_raw"), 0]]],
                        [
                            sym("if"),
                            [sym("__xa_b_null"), dgsym],
                            [sym("__xa_setq"), dmsym, None],
                            [
                                sym("progn"),
                                [
                                    sym("__xa_setq"),
                                    dasym,
                                    [sym("__xa_b_cons"), [sym("__xa_b_cons"), [sym("__xa_b_cdr"), dgsym], None], dasym]
                                ],
                                [sym("__xa_setq"), dcsym, [sym("__xa_b_fx+"), dcsym, 1]]
                            ]
                        ]
                    ],
                    [sym("__xa_setq"), dmsym, None]
                ]
            ],
            [
                sym("if"),
                [sym("__xa_b_null"), dasym],
                None,
                [
                    sym("progn"),
                    [sym("__xa_setq"), qsym, [sym("__xa_b_reverse"), dasym]],
                    [sym("__xa_setq"), q0oksym, None],
                    [sym("__xa_setq"), dtsym, [sym("__xa_b_fx+"), dtsym, dcsym]]
                ]
            ]
        ]
    ]

# Lowers `recv-match` into an actor mailbox-scanning `__xa_while` loop with TCO: clause bodies execute in tail
# position after the loop via arm-index dispatch, enabling self-recursive actor loops without stack overflow.
def xa_mac_expand_recv_match(rws, stbl, gid):
    sp = xa_mac_recv_split_after(rws, None)
    pcls = head(sp)
    hasafter = nth(1, sp)
    aspec = nth(2, sp)
    any_g = xa_mac_recv_has_guard_p(pcls)
    allow_adt = (
        True
        if (not (xa_mac_adt_detect_recv(pcls, stbl) is None))
        else xa_mac_has_any_adt_recv(pcls, stbl)
    )
    g0 = xa_mac_gensym(gid)
    dlsym = head(g0)
    g1 = xa_mac_gensym(tail(g0))
    q0sym = head(g1)
    g2 = xa_mac_gensym(tail(g1))
    qsym = head(g2)
    g3 = xa_mac_gensym(tail(g2))
    q0oksym = head(g3)
    g4 = xa_mac_gensym(tail(g3))
    fromqsym = head(g4)
    g5 = xa_mac_gensym(tail(g4))
    sksym = head(g5)
    g6 = xa_mac_gensym(tail(g5))
    rssym = head(g6)
    g7 = xa_mac_gensym(tail(g6))
    dnsym = head(g7)
    g8 = xa_mac_gensym(tail(g7))
    hvsym = head(g8)
    g9 = xa_mac_gensym(tail(g8))
    mgsym = head(g9)
    g10 = xa_mac_gensym(tail(g9))
    gotsym = head(g10)
    g11 = xa_mac_gensym(tail(g10))
    stlsym = head(g11)
    g12 = xa_mac_gensym(tail(g11))
    mesym = head(g12)
    g13 = (xa_mac_gensym(tail(g12)) if al_truthy(any_g) else g12)
    vwsym = (head(g13) if al_truthy(any_g) else None)
    rsyms = [mgsym, qsym, sksym, rssym, dnsym, stlsym, q0sym, q0oksym, fromqsym, mesym, vwsym]
    cr = xa_mac_recv_clauses_loop(reverse(pcls), rsyms, any_g, allow_adt, stbl, tail(g13), None, 1, None, None)
    match_expr = head(cr)
    gd0 = (xa_mac_gensym(nth(1, cr)) if al_truthy(any_g) else None)
    dtsym = (head(gd0) if al_truthy(any_g) else None)
    gd1 = (xa_mac_gensym(tail(gd0)) if al_truthy(any_g) else None)
    dasym = (head(gd1) if al_truthy(any_g) else None)
    gd2 = (xa_mac_gensym(tail(gd1)) if al_truthy(any_g) else None)
    dcsym = (head(gd2) if al_truthy(any_g) else None)
    gd3 = (xa_mac_gensym(tail(gd2)) if al_truthy(any_g) else None)
    dmsym = (head(gd3) if al_truthy(any_g) else None)
    gd4 = (xa_mac_gensym(tail(gd3)) if al_truthy(any_g) else None)
    dgsym = (head(gd4) if al_truthy(any_g) else None)
    gid_f = (tail(gd4) if al_truthy(any_g) else nth(1, cr))
    dispatch_info = nth(2, cr)
    capture_bnds = nth(3, cr)
    ams = (head(aspec) if al_truthy(hasafter) else None)
    abody = (xa_mac_mk_progn(tail(aspec)) if al_truthy(hasafter) else None)
    after_fallback = (abody if al_truthy(hasafter) else None)
    dispatch = xa_mac_recv_build_dispatch(dispatch_info, rssym, hasafter, after_fallback)
    to_act = [
        sym("progn"),
        [
            sym("__xa_recv_stash_put"),
            [
                sym("if"),
                q0oksym,
                q0sym,
                [sym("if"), [sym("__xa_b_null"), sksym], None, [sym("__xa_b_reverse"), sksym]]
            ]
        ],
        [sym("__xa_setq"), rssym, 0],
        [sym("__xa_setq"), hvsym, None],
        [sym("__xa_setq"), dnsym, True]
    ]
    pop_or_wait = [
        sym("if"),
        [sym("__xa_b_pairp"), qsym],
        [
            sym("progn"),
            [sym("__xa_setq"), mesym, [sym("__xa_b_car"), qsym]],
            [sym("__xa_setq"), mgsym, [sym("__xa_b_car"), mesym]],
            [sym("__xa_setq"), qsym, [sym("__xa_b_cdr"), qsym]],
            [sym("__xa_setq"), fromqsym, True],
            [sym("__xa_setq"), stlsym, None],
            [sym("__xa_setq"), hvsym, True]
        ],
        [
            sym("let"),
            [[gotsym, [sym("__xa_recv_mbox_raw"), dlsym]]],
            [
                sym("if"),
                [sym("__xa_b_null"), gotsym],
                to_act,
                xa_append_fast(
                    [
                        sym("progn"),
                        [sym("__xa_setq"), mgsym, [sym("__xa_b_cdr"), gotsym]],
                        [sym("__xa_setq"), mesym, None],
                        [sym("__xa_setq"), fromqsym, None],
                        [sym("__xa_setq"), stlsym, None],
                        [sym("__xa_setq"), hvsym, True]
                    ],
                    (
                        xa_mac_recv_drain_exprs(qsym, q0oksym, vwsym, dtsym, dasym, dcsym, dmsym, dgsym)
                        if al_truthy(any_g)
                        else None
                    )
                )
            ]
        ]
    ]
    skip_act = [
        sym("progn"),
        [sym("if"), fromqsym, None, [sym("__xa_setq"), q0oksym, None]],
        [
            sym("__xa_setq"),
            sksym,
            [sym("__xa_b_cons"), [sym("if"), mesym, mesym, [sym("__xa_b_cons"), mgsym, None]], sksym]
        ]
    ]
    disp = (
        skip_act
        if (match_expr is None)
        else [
            sym("if"),
            match_expr,
            None,
            ([sym("if"), stlsym, None, skip_act] if al_truthy(any_g) else skip_act)
        ]
    )
    wloop = [
        sym("__xa_while"),
        [sym("__xa_b_not"), dnsym],
        [sym("progn"), pop_or_wait, [sym("if"), hvsym, disp, None]]
    ]
    form = [
        sym("let"),
        [[dlsym, [sym("__xa_recv_deadline"), ams]], [q0sym, [sym("__xa_recv_stash_take")]]],
        [
            sym("let"),
            xa_append_fast(
                [
                    [qsym, q0sym],
                    [q0oksym, True],
                    [fromqsym, None],
                    [sksym, None],
                    [dnsym, None],
                    [rssym, None],
                    [hvsym, None],
                    [mgsym, None],
                    [mesym, None],
                    [stlsym, None]
                ],
                xa_append_fast(([[vwsym, q0sym], [dtsym, 0]] if al_truthy(any_g) else None), capture_bnds)
            ),
            wloop,
            dispatch
        ]
    ]
    _chk = xa_mac_sbx_chk(form, stbl)
    return cons(form, gid_f)

# Validates `par-let` binding list shapes and any typed/`!T` binder annotations before thunk generation.
def xa_mac_par_validate_bnds(bnds, stbl):
    if (bnds is None):
        return True
    else:
        b = head(bnds)
        if ((pairp(b) is None) or
            (xa_proper_list_p(b) is None) or
            (pairp(tail(b)) is None) or
            (not (tail(tail(b)) is None))):
            raise RuntimeError("par-let: expected bindings and body")
        else:
            lhs = head(b)
            if symbolp(lhs):
                return xa_mac_par_validate_bnds(tail(bnds), stbl)
            elif pairp(lhs):
                _chk = xa_mac_rw_bnd_unique_in(b, stbl)
                return xa_mac_par_validate_bnds(tail(bnds), stbl)
            else:
                raise RuntimeError("par-let: expected bindings and body")

# Wraps each `par-let` initializer in a zero-arg lambda thunk (preserving `__xa_uniq` wrappers) for `__xa_par_run`.
def xa_mac_par_build_thunks(lhss, vals, stbl, acc):
    if (lhss is None):
        return reverse(acc)
    else:
        lhs = head(lhss)
        val0 = head(vals)
        tinfo = xa_mac_rw_bnd_type_in([lhs, None], stbl)
        tbody = (
            val0
            if (tinfo is None)
            else [sym("__xa_uniq"), head(tinfo), val0, [sym("quote"), tail(tinfo)]]
        )
        return xa_mac_par_build_thunks(tail(lhss), tail(vals), stbl, cons([sym("lambda"), None, tbody], acc))

# Builds `let` bindings extracting each `par-let` result via `__xa_par_ref` and re-applying `__xa_uniq` tags.
def xa_mac_par_build_extracts(lhss, gsym, idx, stbl, acc):
    if (lhss is None):
        return reverse(acc)
    else:
        lhs = head(lhss)
        rawrhs = [sym("__xa_par_ref"), gsym, idx]
        tinfo = xa_mac_rw_bnd_type_in([lhs, None], stbl)
        bvar = xa_mac_bnd_var([lhs, None])
        vrhs = (
            rawrhs
            if (tinfo is None)
            else [sym("__xa_uniq"), head(tinfo), rawrhs, [sym("quote"), tail(tinfo)]]
        )
        return xa_mac_par_build_extracts(tail(lhss), gsym, (idx + 1), stbl, cons([bvar, vrhs], acc))

# Explicit-stack macro rewriter lowering `par-let` into parallel thunk execution via `__xa_par_run`.
def xa_mac_rw_par_let(args, kstk, stbl, gid):
    if ((pairp(args) is None) or
        (xa_proper_list_p(args) is None) or
        (pairp(tail(args)) is None) or
        (xa_proper_list_p(head(args)) is None)):
        raise RuntimeError("par-let: expected bindings and body")
    else:
        bnds = head(args)
        body = tail(args)
        _ok = xa_mac_par_validate_bnds(bnds, stbl)
        if (bnds is None):
            return xa_mac_rw_list(body, cons([12, None, None], kstk), stbl, gid)
        else:
            b0 = head(bnds)
            return xa_mac_rw_eval(nth(1, b0), cons([11, None, tail(bnds), [head(b0)], body], kstk), stbl, gid)

# Explicit-stack macro rewriter validating 1-arg `(future e)` and lowering it to `(__xa_future (lambda () e))`.
def xa_mac_rw_future(args, kstk, stbl, gid):
    if ((pairp(args) is None) or (xa_proper_list_p(args) is None) or (not (tail(args) is None))):
        raise RuntimeError("future expects 1 argument")
    else:
        return xa_mac_rw_eval(head(args), cons([10], kstk), stbl, gid)

# Rejects special forms and macro/definition heads as `->>` pipeline steps (preserving One Reader parity).
def xa_mac_thread_bad_head_p(hn):
    return xa_str_in(hn, "quote", "__xa_vec_lit", "if", "cond", "case", "match", "recv-match", "let", "let*", "par-let", "mv-let", "bind", "lambda", "progn", "and", "or", "def", "defun", "def-", "defun-local", "struct", "defstruct", "data", "module", "import", "export", "setq", "defvar", "while", "with-arena", "catch-return", "return-val", "values", "future", "map", "->>", "quasiquote", "unquote", "unquote-splicing", "defmacro")

# Validates every `->>` pipeline step is a callable symbol or proper list with a non-special-form head.
def xa_chk_shape_thread_steps(steps):
    if (steps is None):
        return True
    else:
        st = head(steps)
        if symbolp(st):
            if ((st is None) or al_truthy(xa_mac_thread_bad_head_p(string_downcase(str(st))))):
                raise RuntimeError(("Invalid ->> step: " + format_sexp(st)))
            else:
                return xa_chk_shape_thread_steps(tail(steps))
        elif (pairp(st) and (xa_chk_plen(st, 0) > 0)):
            shd = head(st)
            if (pairp(shd) or (symbolp(shd) and (xa_mac_thread_bad_head_p(string_downcase(str(shd))) is None))):
                return xa_chk_shape_thread_steps(tail(steps))
            else:
                raise RuntimeError(("Invalid ->> step: " + format_sexp(st)))
        else:
            raise RuntimeError(("Invalid ->> step: " + format_sexp(st)))

# Appends the threaded temp after the shape pass has validated every pipeline step.
def xa_mac_thread_apply(step, tsym):
    if symbolp(step):
        return [step, tsym]
    else:
        return xa_append_fast(step, [tsym])

# Builds the `let*` chain threading a single hygienic `__th_` variable left-to-right through `->>` steps.
def xa_mac_thread_build(steps, tsym, acc):
    if (tail(steps) is None):
        return [sym("let*"), reverse(acc), xa_mac_thread_apply(head(steps), tsym)]
    else:
        return xa_mac_thread_build(tail(steps), tsym, cons([tsym, xa_mac_thread_apply(head(steps), tsym)], acc))

# Expands `->>` thread-last pipelines with sandbox size checks and recursively expands the result.
def xa_mac_rw_thread(args, kstk, stbl, gid):
    if ((pairp(args) is None) or (xa_proper_list_p(args) is None)):
        raise RuntimeError("Syntax error: ->> requires at least 1 argument")
    else:
        _chk = xa_chk_shape_thread_steps(tail(args))
        if (tail(args) is None):
            return xa_mac_rw_eval(head(args), kstk, stbl, gid)
        else:
            gs = xa_mac_gensym_pfx("__th_", gid)
            tsym = head(gs)
            gid1 = tail(gs)
            form = xa_mac_thread_build(tail(args), tsym, [[tsym, head(args)]])
            _sbx = xa_mac_sbx_chk(form, stbl)
            return xa_mac_rw_eval(form, kstk, stbl, gid1)

# Tests whether a quasiquote-lowered expression is a compile-time constant eligible for `quote` folding.
def xa_qq_const_p(e):
    return (
        al_bool((e is None)) or
        (
            al_eq(e, True) or
            (
                numberp(e) or
                (
                    stringp(e) or
                    (
                        pairp(e) and
                        (al_eq(head(e), sym("quote")) and (pairp(tail(e)) and al_bool((tail(tail(e)) is None))))
                    )
                )
            )
        )
    )

# Extracts the runtime datum from a `quote` form or self-evaluating literal during quasiquote folding.
def xa_qq_const_val(e):
    if (pairp(e) and al_eq(head(e), sym("quote"))):
        return nth(1, e)
    else:
        return e

# Smart quasiquote list constructor folding constant pairs into `quote` and coalescing into `list` (<=64
# args) or `append`.
def xa_qq_mk_cons(a, b):
    if (al_truthy(xa_qq_const_p(a)) and al_truthy(xa_qq_const_p(b))):
        return [sym("quote"), cons(xa_qq_const_val(a), xa_qq_const_val(b))]
    elif (b is None):
        return [sym("list"), a]
    elif (pairp(b) and al_eq(head(b), sym("list")) and (xa_list_len(tail(b)) < 64)):
        return cons(sym("list"), cons(a, tail(b)))
    elif (pairp(b) and al_eq(head(b), sym("list"))):
        return [sym("append"), [sym("list"), a], b]
    elif (pairp(b) and
        al_eq(head(b), sym("append")) and
        pairp(tail(b)) and
        pairp(tail(tail(b))) and
        (tail(tail(tail(b))) is None) and
        pairp(nth(1, b)) and
        al_eq(head(nth(1, b)), sym("list"))):
        if (xa_list_len(tail(nth(1, b))) < 64):
            return [sym("append"), cons(sym("list"), cons(a, tail(nth(1, b)))), nth(2, b)]
        else:
            return [sym("append"), [sym("list"), a], b]
    elif (pairp(b) and al_eq(head(b), sym("append"))):
        return [sym("append"), [sym("list"), a], b]
    elif (pairp(b) and
        al_eq(head(b), sym("quote")) and
        pairp(tail(b)) and
        (tail(tail(b)) is None) and
        al_truthy(xa_proper_list_p(nth(1, b)))):
        return [sym("append"), [sym("list"), a], b]
    else:
        return [sym("cons"), a, b]

# Checks that `quasiquote`, `unquote`, or `unquote-splicing` carries exactly one operand.
def xa_qq_one_arg_p(tl):
    return (pairp(tl) and al_bool((tail(tl) is None)))

# Converts a raw vector into a list of its elements for quasiquote lowering.
def xa_qq_vec_to_list(v, i, acc):
    if (i < 0):
        return acc
    else:
        return xa_qq_vec_to_list(v, (i - 1), cons(al_vec_ref(v, i), acc))

# Explicit-stack quasiquote element walker for `__xa_vec_lit` templates; handles depth-0 `,@` splicing
# element-by-element without misinterpreting tail sublists as dotted unquote/quasiquote forms.
def xa_qq_vec_eval(elems, depth, kstk):
    if (elems is None):
        return xa_qq_cont(None, kstk)
    else:
        el = head(elems)
        rest = tail(elems)
        if (al_equal(depth, 0) and
            pairp(el) and
            symbolp(head(el)) and
            al_equal(string_downcase(str(head(el))), "unquote-splicing")):
            if (xa_qq_one_arg_p(tail(el)) is None):
                raise RuntimeError("Malformed unquote-splicing: expects 1 argument")
            else:
                return xa_qq_vec_eval(rest, 0, cons([2, nth(1, el)], kstk))
        else:
            return xa_qq_eval(el, depth, cons([5, rest, depth], kstk))

# Explicit-stack quasiquote compiler tracking nesting depth and lowering `,`, `,@`, and `__xa_vec_lit` templates.
def xa_qq_eval(form, depth, kstk):
    if vecp(form):
        return xa_qq_vec_eval(xa_qq_vec_to_list(form, (al_len(form) - 1), None), depth, cons([4, None], kstk))
    elif (pairp(form) is None):
        lit = (
            form
            if ((form is None) or al_eq(form, True) or numberp(form) or stringp(form))
            else [sym("quote"), form]
        )
        return xa_qq_cont(lit, kstk)
    else:
        hd = head(form)
        tl = tail(form)
        if (symbolp(hd) and al_equal(string_downcase(str(hd)), "__xa_vec_lit")):
            if (xa_proper_list_p(tl) is None):
                raise RuntimeError("Malformed vector literal")
            else:
                return xa_qq_vec_eval(tl, depth, cons([4, None], kstk))
        elif (symbolp(hd) and al_equal(string_downcase(str(hd)), "unquote")):
            if (xa_qq_one_arg_p(tl) is None):
                raise RuntimeError("Malformed unquote: expects 1 argument")
            elif al_equal(depth, 0):
                return xa_qq_cont(head(tl), kstk)
            else:
                return xa_qq_eval(head(tl), (depth - 1), cons([3, sym("unquote")], kstk))
        elif (symbolp(hd) and al_equal(string_downcase(str(hd)), "unquote-splicing")):
            if (xa_qq_one_arg_p(tl) is None):
                raise RuntimeError("Malformed unquote-splicing: expects 1 argument")
            elif al_equal(depth, 0):
                raise RuntimeError("unquote-splicing (,@) only valid inside list quasiquote")
            else:
                return xa_qq_eval(head(tl), (depth - 1), cons([3, sym("unquote-splicing")], kstk))
        elif (symbolp(hd) and al_equal(string_downcase(str(hd)), "quasiquote")):
            if (xa_qq_one_arg_p(tl) is None):
                raise RuntimeError("Malformed quasiquote: expects 1 argument")
            else:
                return xa_qq_eval(head(tl), (depth + 1), cons([3, sym("quasiquote")], kstk))
        elif (al_equal(depth, 0) and
            pairp(hd) and
            symbolp(head(hd)) and
            al_equal(string_downcase(str(head(hd))), "unquote-splicing")):
            if (xa_qq_one_arg_p(tail(hd)) is None):
                raise RuntimeError("Malformed unquote-splicing: expects 1 argument")
            else:
                return xa_qq_eval(tl, 0, cons([2, nth(1, hd)], kstk))
        else:
            return xa_qq_eval(hd, depth, cons([0, tl, depth], kstk))

# Continuation handler for `xa-qq-eval` assembling folded cons/list/append trees, splice checks, and vector builds.
def xa_qq_cont(val, kstk):
    if (kstk is None):
        return val
    else:
        fr = head(kstk)
        rem = tail(kstk)
        kind = head(fr)
        if al_equal(kind, 0):
            return xa_qq_eval(nth(1, fr), nth(2, fr), cons([1, val], rem))
        elif al_equal(kind, 1):
            return xa_qq_cont(xa_qq_mk_cons(nth(1, fr), val), rem)
        elif al_equal(kind, 2):
            spl = xa_qq_splice_chk(nth(1, fr))
            return xa_qq_cont((spl if (val is None) else [sym("append"), spl, val]), rem)
        elif al_equal(kind, 4):
            vres = (
                cons(sym("__xa_vec_lit"), xa_qq_const_val(val))
                if al_truthy(xa_qq_const_p(val))
                else [sym("apply"), sym("vec"), val]
            )
            return xa_qq_cont(vres, rem)
        elif al_equal(kind, 5):
            return xa_qq_vec_eval(nth(1, fr), nth(2, fr), cons([1, val], rem))
        else:
            return xa_qq_cont(xa_qq_mk_cons([sym("quote"), nth(1, fr)], xa_qq_mk_cons(val, None)), rem)

# run-time check of a ,@ operand: one non-allocating pass over the list (xa-std-proper-list-p), same error text as alien-eval
def xa_qq_splice_chk(x):
    return [
        sym("let"),
        [[sym("__xa_qs"), x]],
        [
            sym("if"),
            [sym("xa-std-proper-list-p"), sym("__xa_qs")],
            sym("__xa_qs"),
            [
                sym("error"),
                [sym("cat"), "unquote-splicing: expected proper list, got ", [sym("format-sexp"), sym("__xa_qs")]]
            ]
        ]
    ]

# Entry point validating 1-arg `quasiquote` and lowering its template via `xa-qq-eval`.
def xa_qq_expand_args(args):
    if (xa_qq_one_arg_p(args) is None):
        raise RuntimeError("Malformed quasiquote: expects 1 argument")
    else:
        return xa_qq_eval(head(args), 0, None)

# Expands a `quasiquote` form, checks sandbox size limits, and recursively macro-expands the lowered AST.
def xa_mac_rw_qq(args, kstk, stbl, gid):
    form = xa_qq_expand_args(args)
    _sbx = xa_mac_sbx_chk(form, stbl)
    return xa_mac_rw_eval(form, kstk, stbl, gid)

# Main explicit-stack macro-expansion evaluator dispatching special forms, `match`, `recv-match`,
# `par-let`, `->>`, and `map`.
def xa_mac_rw_eval(expr, kstk, stbl, gid):
    if (pairp(expr) is None):
        return xa_mac_rw_cont(expr, kstk, stbl, gid)
    else:
        hd = head(expr)
        args = tail(expr)
        if (symbolp(hd) is None):
            return xa_mac_rw_list(expr, kstk, stbl, gid)
        else:
            hn = string_downcase(str(hd))
            if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                return xa_mac_rw_cont(expr, kstk, stbl, gid)
            elif (al_equal(hn, "let") or al_equal(hn, "let*")):
                return xa_mac_rw_let(hd, args, kstk, stbl, gid)
            elif al_equal(hn, "par-let"):
                return xa_mac_rw_par_let(args, kstk, stbl, gid)
            elif al_equal(hn, "future"):
                return xa_mac_rw_future(args, kstk, stbl, gid)
            elif al_equal(hn, "->>"):
                return xa_mac_rw_thread(args, kstk, stbl, gid)
            elif al_equal(hn, "quasiquote"):
                return xa_mac_rw_qq(args, kstk, stbl, gid)
            elif al_equal(hn, "unquote"):
                raise RuntimeError("Syntax error: unquote outside quasiquote")
            elif al_equal(hn, "unquote-splicing"):
                raise RuntimeError("Syntax error: unquote-splicing outside quasiquote")
            elif al_equal(hn, "cond"):
                return xa_mac_rw_cond(hd, args, kstk, stbl, gid)
            elif al_equal(hn, "lambda"):
                lh = xa_parse_lambda_hdr(args)
                pfx = ([hd, nth(0, lh), sym("->"), nth(3, lh)] if al_truthy(nth(2, lh)) else [hd, nth(0, lh)])
                return xa_mac_rw_list(nth(4, lh), cons([1, pfx], kstk), stbl, gid)
            elif (al_equal(hn, "mv-let") or al_equal(hn, "bind")):
                nhd = (sym("mv-let") if al_equal(hn, "bind") else hd)
                return xa_mac_rw_list(tail(args), cons([1, [nhd, head(args)]], kstk), stbl, gid)
            elif al_equal(hn, "__xa_setq"):
                return xa_mac_rw_list(tail(args), cons([1, [hd, head(args)]], kstk), stbl, gid)
            elif al_equal(hn, "case"):
                return xa_mac_rw_eval(head(args), cons([5, hd, tail(args)], kstk), stbl, gid)
            elif al_equal(hn, "match"):
                return xa_mac_rw_eval(head(args), cons([6, tail(args)], kstk), stbl, gid)
            elif al_equal(hn, "recv-match"):
                parsed = xa_mac_parse_recv_raw(args, None, None, None)
                return xa_mac_rw_clauses(xa_mac_recv_to_clauses(parsed), cons([9], kstk), stbl, gid)
            elif (al_equal(hn, "map") and al_truthy(xa_mac_even_len_p(args))):
                if (args is None):
                    return xa_mac_rw_cont([sym("make-map")], kstk, stbl, gid)
                else:
                    return xa_mac_rw_list(args, cons([8], kstk), stbl, gid)
            else:
                return xa_mac_rw_list(args, cons([1, [hd]], kstk), stbl, gid)

# Continuation machine for `xa-mac-rw-eval` rebuilding rewritten forms, `__xa_uniq` tags, match trees, and
# parallel thunks.
def xa_mac_rw_cont(val, kstk, stbl, gid):
    if (kstk is None):
        return cons(val, gid)
    else:
        fr = head(kstk)
        rem = tail(kstk)
        kind = head(fr)
        if al_equal(kind, 0):
            ndone = cons(val, nth(1, fr))
            todo = nth(2, fr)
            if (todo is None):
                return xa_mac_rw_cont(reverse(ndone), rem, stbl, gid)
            else:
                return xa_mac_rw_eval(head(todo), cons([0, ndone, tail(todo)], rem), stbl, gid)
        elif al_equal(kind, 1):
            return xa_mac_rw_cont(xa_append_fast(nth(1, fr), val), rem, stbl, gid)
        elif al_equal(kind, 2):
            hd = nth(1, fr)
            tinfo = nth(6, fr)
            bval = (val if (tinfo is None) else [sym("__xa_uniq"), head(tinfo), val, [sym("quote"), tail(tinfo)]])
            ndone = cons([nth(5, fr), bval], nth(2, fr))
            btodo = nth(3, fr)
            body = nth(4, fr)
            if (btodo is None):
                return xa_mac_rw_list(body, cons([1, [hd, reverse(ndone)]], rem), stbl, gid)
            else:
                bn = head(btodo)
                return xa_mac_rw_eval(nth(1, bn), cons([2, hd, ndone, tail(btodo), body, xa_mac_bnd_var(bn), xa_mac_rw_bnd_type_in(bn, stbl)], rem), stbl, gid)
        elif al_equal(kind, 3):
            ndone = cons(val, nth(1, fr))
            todo = nth(2, fr)
            if (todo is None):
                return xa_mac_rw_cont(reverse(ndone), rem, stbl, gid)
            else:
                return xa_mac_rw_list(head(todo), cons([3, ndone, tail(todo)], rem), stbl, gid)
        elif al_equal(kind, 4):
            ncl = cons(nth(3, fr), val)
            ndone = cons(ncl, nth(1, fr))
            todo = nth(2, fr)
            if (todo is None):
                return xa_mac_rw_cont(reverse(ndone), rem, stbl, gid)
            else:
                nxt = head(todo)
                return xa_mac_rw_list(tail(nxt), cons([4, ndone, tail(todo), head(nxt)], rem), stbl, gid)
        elif al_equal(kind, 5):
            return xa_mac_rw_clauses(nth(2, fr), cons([1, [nth(1, fr), val]], rem), stbl, gid)
        elif al_equal(kind, 6):
            return xa_mac_rw_clauses(nth(1, fr), cons([7, val], rem), stbl, gid)
        elif al_equal(kind, 7):
            mr = xa_mac_expand_match(nth(1, fr), val, stbl, gid)
            return xa_mac_rw_cont(head(mr), rem, stbl, tail(mr))
        elif al_equal(kind, 8):
            return xa_mac_rw_cont(xa_mac_build_map_put(val, [sym("make-map")]), rem, stbl, gid)
        elif al_equal(kind, 9):
            mr = xa_mac_expand_recv_match(val, stbl, gid)
            return xa_mac_rw_cont(head(mr), rem, stbl, tail(mr))
        elif al_equal(kind, 10):
            form = [sym("__xa_future"), [sym("lambda"), None, val]]
            _chk = xa_mac_sbx_chk(form, stbl)
            return xa_mac_rw_cont(form, rem, stbl, gid)
        elif al_equal(kind, 11):
            ndone = cons(val, nth(1, fr))
            btodo = nth(2, fr)
            lhss = nth(3, fr)
            body = nth(4, fr)
            if (btodo is None):
                return xa_mac_rw_list(body, cons([12, reverse(lhss), reverse(ndone)], rem), stbl, gid)
            else:
                bn = head(btodo)
                return xa_mac_rw_eval(nth(1, bn), cons([11, ndone, tail(btodo), cons(head(bn), lhss), body], rem), stbl, gid)
        else:
            lhss = nth(1, fr)
            vals = nth(2, fr)
            if (lhss is None):
                form = cons(sym("let"), cons(None, val))
                _chk = xa_mac_sbx_chk(form, stbl)
                return xa_mac_rw_cont(form, rem, stbl, gid)
            else:
                gs = xa_mac_gensym_pfx("__pl_", gid)
                gsym = head(gs)
                gid1 = tail(gs)
                thunks = xa_mac_par_build_thunks(lhss, vals, stbl, None)
                extbnds = xa_mac_par_build_extracts(lhss, gsym, 0, stbl, None)
                inner = cons(sym("let"), cons(extbnds, val))
                form = [sym("let"), [[gsym, [sym("__xa_par_run"), cons(sym("__xa_par_vec"), thunks)]]], inner]
                _chk = xa_mac_sbx_chk(form, stbl)
                return xa_mac_rw_cont(form, rem, stbl, gid1)

# Macro-expands any refinement predicate expressions attached to typed `defun` parameters.
def xa_mac_rw_param_preds(ps, stbl, gid, acc):
    if (ps is None):
        return cons(reverse(acc), gid)
    else:
        p = head(ps)
        if (pairp(p) and pairp(tail(p)) and pairp(tail(tail(p)))):
            pred = nth(2, p)
            if al_truthy(xa_mac_has_match_loop([pred])):
                rw = xa_mac_rw_eval(pred, None, stbl, gid)
                return xa_mac_rw_param_preds(tail(ps), stbl, tail(rw), cons([nth(0, p), nth(1, p), head(rw)], acc))
            else:
                return xa_mac_rw_param_preds(tail(ps), stbl, gid, cons(p, acc))
        else:
            return xa_mac_rw_param_preds(tail(ps), stbl, gid, cons(p, acc))

# Macro-expands an optional return-type refinement predicate while leaving plain/generic return types untouched.
def xa_mac_rw_ret_pred(hasret, rawret, stbl, gid):
    if (hasret is None):
        return cons(rawret, gid)
    else:
        fntp = (
            None
            if (stbl is None)
            else (lambda h: (None if (h is None) else tail(h)))(xa_avl_get("__fn_tparams", stbl))
        )
        sp = xa_split_ret_refinement_tp(rawret, stbl, None, fntp)
        if (tail(sp) is None):
            return cons(rawret, gid)
        elif al_truthy(xa_mac_has_match_loop([tail(sp)])):
            rw = xa_mac_rw_eval(tail(sp), None, stbl, gid)
            return cons([head(sp), head(rw)], tail(rw))
        else:
            return cons(rawret, gid)

# Adds the names bound by a parameter list (bare symbols and `(name T ...)` entries) to an AVL set.
def xa_mac_param_names_avl(ps, acc):
    if (pairp(ps) is None):
        if (symbolp(ps) and (not (ps is None))):
            return xa_avl_put(string_downcase(str(ps)), True, acc)
        else:
            return acc
    else:
        p = head(ps)
        return xa_mac_param_names_avl(tail(ps), (xa_avl_put(string_downcase(str(p)), True, acc) if (symbolp(p) and (not (p is None))) else (xa_avl_put(string_downcase(str(head(p))), True, acc) if (pairp(p) and symbolp(head(p)) and (not (head(p) is None))) else acc)))

# Adds the binder names of a `let`/`let*`/`par-let` binding list (plain or typed binders) to an AVL set.
def xa_mac_bnd_names_avl(bnds, acc):
    if (pairp(bnds) is None):
        return acc
    else:
        b = head(bnds)
        v = (b if symbolp(b) else (xa_mac_bnd_var(b) if pairp(b) else None))
        return xa_mac_bnd_names_avl(tail(bnds), (xa_avl_put(string_downcase(str(v)), True, acc) if (symbolp(v) and (not (v is None))) else acc))

# Adds every symbol of a pattern (any of them may be a pattern variable) to an AVL set.
def xa_mac_pat_syms_avl(stk, acc):
    if (stk is None):
        return acc
    else:
        p = head(stk)
        if pairp(p):
            return xa_mac_pat_syms_avl(cons(head(p), cons(tail(p), tail(stk))), acc)
        elif (symbolp(p) and (not (p is None))):
            return xa_mac_pat_syms_avl(tail(stk), xa_avl_put(string_downcase(str(p)), True, acc))
        else:
            return xa_mac_pat_syms_avl(tail(stk), acc)

# Adds the pattern symbols of every `match`/`recv-match` clause to an AVL set.
def xa_mac_cls_pat_syms_avl(cls, acc):
    if (pairp(cls) is None):
        return acc
    elif pairp(head(cls)):
        return xa_mac_cls_pat_syms_avl(tail(cls), xa_mac_pat_syms_avl([head(head(cls))], acc))
    else:
        return xa_mac_cls_pat_syms_avl(tail(cls), acc)

# Explicit-stack scan collecting every name a definition body may rebind or assign: let/lambda/bind binders,
# nested definition names and parameters, match/recv-match pattern symbols, and setq/defvar targets.
def xa_mac_body_binders(stk, acc):
    if (stk is None):
        return acc
    else:
        e = head(stk)
        rem = tail(stk)
        if (pairp(e) is None):
            return xa_mac_body_binders(rem, acc)
        else:
            hd = head(e)
            args = tail(e)
            hn = (string_downcase(str(hd)) if (symbolp(hd) and (not (hd is None))) else "")
            if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                return xa_mac_body_binders(rem, acc)
            else:
                nacc = (acc if (pairp(args) is None) else (xa_mac_bnd_names_avl(head(args), acc) if (al_equal(hn, "let") or al_equal(hn, "let*") or al_equal(hn, "par-let")) else (xa_mac_param_names_avl(head(args), acc) if (al_equal(hn, "lambda") or al_equal(hn, "mv-let") or al_equal(hn, "bind")) else (xa_mac_param_names_avl((nth(1, args) if pairp(tail(args)) else None), xa_mac_param_names_avl([head(args)], acc)) if (al_equal(hn, "def") or
                    al_equal(hn, "defun") or
                    al_equal(hn, "def-") or
                    al_equal(hn, "defun-local") or
                    al_equal(hn, "defmacro")) else (xa_mac_param_names_avl([head(args)], acc) if (al_equal(hn, "setq") or al_equal(hn, "defvar")) else (xa_mac_cls_pat_syms_avl(tail(args), acc) if al_equal(hn, "match") else (xa_mac_cls_pat_syms_avl(args, acc) if al_equal(hn, "recv-match") else acc)))))))
                return xa_mac_body_binders(xa_mod_push_any(e, rem), nacc)

# Collects `name -> raw type` for the typed parameters `(name T ...)` that the body never rebinds.
def xa_mac_typed_params(params, rebound, acc):
    if (pairp(params) is None):
        return acc
    else:
        p = head(params)
        nacc = (
            xa_avl_put(string_downcase(str(head(p))), nth(1, p), acc)
            if (pairp(p) and
                symbolp(head(p)) and
                (not (head(p) is None)) and
                pairp(tail(p)) and
                (xa_sb_has_p(string_downcase(str(head(p))), rebound) is None))
            else acc
        )
        return xa_mac_typed_params(tail(params), rebound, nacc)

# Scopes a definition body's macro table with typed parameters that are never rebound. Untyped definitions
# cannot contribute an ADT type argument, so they do not need a whole-body binder scan.
def xa_mac_def_scope_stbl(params, body, stbl):
    typed = xa_mac_typed_params(params, None, None)
    scoped = (
        None
        if (typed is None)
        else (
            lambda rebound:
                (typed if (rebound is None) else xa_mac_typed_params(params, rebound, None))
        )(xa_mac_body_binders(body, None))
    )
    return xa_avl_put(" ?mtparams", scoped, stbl)

# Count only the new output spine cells and their forms. Its unchanged suffix is already counted.
def xa_mac_top_count_new(acc, prev, cnt, lim):
    if (cnt > lim):
        raise RuntimeError("Sandbox error: expanded expression too large")
    elif al_eq(acc, prev):
        return cnt
    else:
        return xa_mac_top_count_new(tail(acc), prev, xa_mac_count_nodes_spine(head(acc), None, (cnt + 1), lim), lim)

# Check the size of newly emitted forms before expanding the next top-level form.
def xa_mac_top_next(forms, stbl, gid, acc, prev, lim, cnt):
    n = (cnt if (lim is None) else xa_mac_top_count_new(acc, prev, cnt, lim))
    return xa_mac_expand_top_counted(forms, stbl, gid, acc, lim, n)

# Iterate the top-level expansion, retaining the sandbox node count across steps.
def xa_mac_expand_top_counted(forms, stbl, gid, acc, lim, cnt):
    if (forms is None):
        return reverse(acc)
    else:
        f = head(forms)
        rem = tail(forms)
        if (pairp(f) and symbolp(head(f))):
            hn = str(head(f))
            if (al_equal(hn, "defstruct") or al_equal(hn, "struct")):
                return xa_mac_top_next(rem, stbl, gid, xa_mac_expand_defstruct(f, stbl, acc), acc, lim, cnt)
            elif al_equal(hn, "data"):
                return xa_mac_top_next(rem, stbl, gid, xa_mac_expand_data(f, stbl, acc), acc, lim, cnt)
            elif (al_equal(hn, "export") or
                al_equal(hn, "extern-c") or
                al_equal(hn, "export-c") or
                al_equal(hn, "__xa_mod_priv_meta") or
                al_equal(hn, "__xa_struct_meta") or
                al_equal(hn, "__xa_data_meta") or
                al_equal(hn, "__xa_type_meta")):
                return xa_mac_top_next(rem, stbl, gid, cons(f, acc), acc, lim, cnt)
            elif al_equal(hn, "__xa_mod_top"):
                inner = nth(2, f)
                if (xa_mac_has_match_loop([inner]) is None):
                    return xa_mac_top_next(rem, stbl, gid, cons(f, acc), acc, lim, cnt)
                else:
                    rw = xa_mac_rw_eval(inner, None, stbl, gid)
                    return xa_mac_top_next(rem, stbl, tail(rw), cons([sym("__xa_mod_top"), nth(1, f), head(rw)], acc), acc, lim, cnt)
            elif (al_equal(hn, "defun") or
                al_equal(hn, "defun-local") or
                al_equal(hn, "def") or
                al_equal(hn, "def-")):
                normhd = (sym("defun") if (al_equal(hn, "def") or al_equal(hn, "defun")) else sym("defun-local"))
                hdr = nth(1, f)
                fnstbl = (
                    (
                        lambda hi:
                            xa_avl_put("__fn_tparams", xa_str_list_to_avl(nth(2, hi), None), stbl)
                    )(xa_parse_fn_hdr(hdr, "Function error"))
                    if pairp(hdr)
                    else stbl
                )
                sig = xa_split_defun_sig(tail(tail(tail(f))))
                hasret = nth(0, sig)
                rawret = nth(1, sig)
                hascap = nth(2, sig)
                rawcap = nth(3, sig)
                body = nth(4, sig)
                body_needs = xa_mac_has_match_loop(body)
                if ((body_needs is None) and
                    (xa_mac_params_need_p(nth(2, f)) is None) and
                    (xa_mac_ret_needs_p(hasret, rawret) is None)):
                    nf = (cons(normhd, tail(f)) if (al_equal(hn, "def") or al_equal(hn, "def-")) else f)
                    return xa_mac_top_next(rem, stbl, gid, cons(nf, acc), acc, lim, cnt)
                else:
                    rwp = xa_mac_rw_param_preds(nth(2, f), fnstbl, gid, None)
                    rwr = xa_mac_rw_ret_pred(hasret, rawret, fnstbl, tail(rwp))
                    rw = (
                        xa_mac_rw_list(body, None, xa_mac_def_scope_stbl(nth(2, f), body, fnstbl), tail(rwr))
                        if al_truthy(body_needs)
                        else cons(body, tail(rwr))
                    )
                    withcap = (cons(rawcap, head(rw)) if al_truthy(hascap) else head(rw))
                    nrest = (cons(sym("->"), cons(head(rwr), withcap)) if al_truthy(hasret) else withcap)
                    nf = cons(normhd, cons(hdr, cons(head(rwp), nrest)))
                    return xa_mac_top_next(rem, stbl, tail(rw), cons(nf, acc), acc, lim, cnt)
            elif (xa_mac_has_match_loop([f]) is None):
                return xa_mac_top_next(rem, stbl, gid, cons(f, acc), acc, lim, cnt)
            else:
                rw = xa_mac_rw_eval(f, None, stbl, gid)
                return xa_mac_top_next(rem, stbl, tail(rw), cons(head(rw), acc), acc, lim, cnt)
        elif (xa_mac_has_match_loop([f]) is None):
            return xa_mac_top_next(rem, stbl, gid, cons(f, acc), acc, lim, cnt)
        else:
            rw = xa_mac_rw_eval(f, None, stbl, gid)
            return xa_mac_top_next(rem, stbl, tail(rw), cons(head(rw), acc), acc, lim, cnt)

# Lower top-level sugar and enforce the same size bound after each step, without rescanning prior output.
def xa_mac_expand_top_loop(forms, stbl, gid, acc):
    hit = xa_avl_get("__sbx_nodelim", stbl)
    lim = tail(hit)
    cnt = (0 if (hit is None) else xa_mac_count_nodes_spine(acc, None, 0, lim))
    if (al_truthy(hit) and (cnt > lim)):
        raise RuntimeError("Sandbox error: expanded expression too large")
    else:
        return xa_mac_expand_top_counted(forms, stbl, gid, acc, lim, cnt)

# Whitelist of compiler-synthesized `__xa_*` internal ops forbidden in raw user source code.
def xa_internal_op_name_p(hn):
    return xa_str_in(hn, "__xa_raw_f64_struct", "__xa_raw_f64_ref", "__xa_raw_i64_struct", "__xa_raw_i64_ref", "__xa_raw_f64_struct_p", "__xa_raw_i64_struct_p", "__xa_plain_vec_p", "__xa_lam_ret", "__xa_recv_stash_take", "__xa_recv_stash_put", "__xa_recv_deadline", "__xa_recv_mbox_raw", "__xa_uniq", "__xa_while", "__xa_setq", "__xa_str_range_to_sym", "__xa_map_get_str_range", "__xa_mod_priv_meta", "__xa_mod_meta", "__xa_mod_top", "__xa_contract_fail", "__xa_contract_nonnegative", "__xa_str_range_eq", "__xa_str_range_to_str", "__xa_slice_chk", "__xa_struct_meta", "__xa_data_meta", "__xa_type_meta", "__xa_par_run", "__xa_future", "__xa_par_vec", "__xa_par_ref", "__xa_ffi_cb")

# Tests whether an identifier uses the `__xa_licm_` prefix exempted for compiler-hoisted LICM bindings.
def xa_chk_licm_pfx_p(s):
    return (
        al_bool((al_len(s) >= 10)) and
        (
            al_bool(al_num_eq(al_at(s, 0), 95)) and
            (
                al_bool(al_num_eq(al_at(s, 1), 95)) and
                al_equal(al_sub(string_downcase(s), 0, 10), "__xa_licm_")
            )
        )
    )

# Rejects binding `quote`, `__xa_vec_lit`, internal compiler ops, or reserved `__xa_` names (optionally
# allowing `__xa_licm_`).
def xa_chk_bad_bind_p(s, allow_licm):
    n = al_len(s)
    if (n < 5):
        return None
    else:
        c0 = al_at(s, 0)
        if al_num_eq(c0, 95):
            if al_num_eq(al_at(s, 1), 95):
                low = string_downcase(s)
                if al_equal(low, "__xa_vec_lit"):
                    return True
                elif al_truthy(xa_internal_op_name_p(low)):
                    return True
                elif al_equal(al_sub(low, 0, 5), "__xa_"):
                    if al_truthy(allow_licm):
                        return al_bool((xa_chk_licm_pfx_p(low) is None))
                    else:
                        return True
                else:
                    return None
            else:
                return None
        elif (al_num_eq(n, 5) and (al_num_eq(c0, 113) or al_num_eq(c0, 81))):
            return al_equal(string_downcase(s), "quote")
        else:
            return None

# Rejects value-position references to internal compiler ops or reserved `__xa_` symbols outside LICM temps.
def xa_chk_bad_val_sym_p(s):
    if ((al_len(s) >= 5) and al_num_eq(al_at(s, 0), 95) and al_num_eq(al_at(s, 1), 95)):
        low = string_downcase(s)
        if (al_equal(low, "__xa_vec_lit") or al_truthy(xa_internal_op_name_p(low))):
            return True
        else:
            return (al_equal(al_sub(low, 0, 5), "__xa_") and al_bool((xa_chk_licm_pfx_p(low) is None)))
    else:
        return None

# Recognizes unshadowable control/effectful builtins that module macro templates shield via `__xa_b_*`
# aliases (`error` plus every non-internal capability-bearing builtin in `xa-op-required-cap`).
def xa_mtp_shielded_bi_p(nm):
    return (
        al_equal(nm, "error") or
        (
            al_bool((not ((al_len(nm) >= 5) and al_equal(al_sub(nm, 0, 5), "__xa_")))) and
            al_bool((not (xa_op_required_cap(nm) is None)))
        )
    )

# Rejects call-head uses of internal compiler ops or reserved `__xa_` symbols (allowing reader-generated
# `__xa_vec_lit`, shielded hygienic macro builtin aliases, and stash hooks only in trusted evaluator builds).
def xa_chk_bad_op_head_opts(s, allow_stash):
    if ((al_len(s) >= 5) and al_num_eq(al_at(s, 0), 95) and al_num_eq(al_at(s, 1), 95)):
        low = string_downcase(s)
        if (al_truthy(allow_stash) and
            (al_equal(low, "__xa_recv_stash_take") or al_equal(low, "__xa_recv_stash_put"))):
            return None
        elif al_truthy(xa_internal_op_name_p(low)):
            return True
        elif al_equal(low, "__xa_vec_lit"):
            return None
        elif ((al_len(low) > 7) and
            al_equal(al_sub(low, 0, 7), "__xa_b_") and
            al_truthy(xa_mtp_shielded_bi_p(al_sub(low, 7, al_len(low))))):
            return None
        else:
            return al_equal(al_sub(low, 0, 5), "__xa_")
    else:
        return None

# Pushes all elements (including any improper dotted tail) of a list onto an explicit validation worklist.
def xa_chk_push_list(xs, acc):
    if (xs is None):
        return acc
    elif pairp(xs):
        return xa_chk_push_list(tail(xs), cons(head(xs), acc))
    else:
        return cons(xs, acc)

# Pushes expressions tagged with top-level flag onto the internal-op preflight validation stack.
def xa_chk_push_exprs(xs, istop, acc):
    if (xs is None):
        return acc
    elif pairp(xs):
        return xa_chk_push_exprs(tail(xs), istop, cons(cons(head(xs), istop), acc))
    else:
        return cons(cons(xs, istop), acc)

# Pushes all elements of a proper expression list onto the validation worklist, rejecting dotted tails.
def xa_chk_push_proper_list(xs, acc):
    if (xs is None):
        return acc
    elif pairp(xs):
        return xa_chk_push_proper_list(tail(xs), cons(head(xs), acc))
    else:
        raise RuntimeError("Malformed expression: improper argument list")

# Pushes expressions of a proper list tagged with top-level flag onto the validation stack, rejecting dotted tails.
def xa_chk_push_proper_exprs(xs, istop, acc):
    if (xs is None):
        return acc
    elif pairp(xs):
        return xa_chk_push_proper_exprs(tail(xs), istop, cons(cons(head(xs), istop), acc))
    else:
        raise RuntimeError("Malformed expression: improper argument list")

# Explicit-stack check ensuring struct/data/type declarations contain no forbidden internal compiler symbols.
def xa_chk_decl_loop(dstk):
    if (dstk is None):
        return True
    else:
        d = head(dstk)
        rem = tail(dstk)
        if symbolp(d):
            dn = str(d)
            if al_truthy(xa_chk_bad_bind_p(dn, None)):
                raise RuntimeError(("Forbidden internal compiler op in user code: " + dn))
            else:
                return xa_chk_decl_loop(rem)
        elif pairp(d):
            return xa_chk_decl_loop(xa_chk_push_list(d, rem))
        else:
            return xa_chk_decl_loop(rem)

# Validates `let`/`let*`/`par-let` binding names and type specs against reserved internal ops while
# queueing RHS expressions.
def xa_chk_let_bnds(bnds, acc):
    if (bnds is None):
        return acc
    elif (pairp(bnds) is None):
        return cons(cons(bnds, None), acc)
    else:
        b = head(bnds)
        if pairp(b):
            v = head(b)
            _ok = ((
                raise_err(("Forbidden internal compiler op in user code: " + str(v)))
                if al_truthy(xa_chk_bad_bind_p(str(v), True))
                else True
            ) if symbolp(v) else ((
                lambda vn:
                    (
                        (
                            lambda _vok:
                                xa_chk_decl_loop(xa_chk_push_list(tail(v), None))
                        )((
                                raise_err(("Forbidden internal compiler op in user code: " + str(vn)))
                                if al_truthy(xa_chk_bad_bind_p(str(vn), True))
                                else True
                            ))
                        if symbolp(vn)
                        else xa_chk_decl_loop([v])
                    )
            )(head(v)) if pairp(v) else True))
            return xa_chk_let_bnds(tail(bnds), xa_chk_push_exprs(tail(b), None, acc))
        else:
            _ok = (
                raise_err(("Forbidden internal compiler op in user code: " + str(b)))
                if (symbolp(b) and al_truthy(xa_chk_bad_bind_p(str(b), True)))
                else True
            )
            return xa_chk_let_bnds(tail(bnds), acc)

# Queues all test and body subexpressions of `cond` clauses for internal-op and shape validation.
def xa_chk_cond_cls(cls, acc):
    if (cls is None):
        return acc
    elif (pairp(cls) is None):
        return cons(cons(cls, None), acc)
    else:
        cl = head(cls)
        if pairp(cl):
            return xa_chk_cond_cls(tail(cls), xa_chk_push_exprs(cl, None, acc))
        else:
            return xa_chk_cond_cls(tail(cls), cons(cons(cl, None), acc))

# Queues `case` clause bodies for validation while skipping literal datum key lists.
def xa_chk_case_cls(cls, acc):
    if (cls is None):
        return acc
    elif (pairp(cls) is None):
        return cons(cons(cls, None), acc)
    else:
        cl = head(cls)
        if pairp(cl):
            return xa_chk_case_cls(tail(cls), xa_chk_push_exprs(tail(cl), None, acc))
        else:
            return xa_chk_case_cls(tail(cls), cons(cons(cl, None), acc))

# Explicit-stack validator rejecting forbidden `__xa_*` binders or op heads inside `match`/`recv-match` patterns.
def xa_chk_pat_loop(pstk):
    if (pstk is None):
        return True
    else:
        p = head(pstk)
        rem = tail(pstk)
        if symbolp(p):
            pn = str(p)
            if al_truthy(xa_chk_bad_bind_p(pn, None)):
                raise RuntimeError(("Forbidden internal compiler op in user code: " + pn))
            else:
                return xa_chk_pat_loop(rem)
        elif (pairp(p) is None):
            return xa_chk_pat_loop(rem)
        else:
            hd = head(p)
            if symbolp(hd):
                hn = string_downcase(str(hd))
                if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                    return xa_chk_pat_loop(rem)
                elif al_truthy(xa_chk_bad_bind_p(hn, None)):
                    raise RuntimeError(("Forbidden internal compiler op in user code: " + str(hd)))
                else:
                    return xa_chk_pat_loop(xa_chk_push_list(tail(p), rem))
            else:
                return xa_chk_pat_loop(xa_chk_push_list(p, rem))

# Validates patterns and queues guard/body expressions for every clause of a `match` form.
def xa_chk_match_cls(cls, acc):
    if (cls is None):
        return acc
    elif (pairp(cls) is None):
        return cons(cons(cls, None), acc)
    else:
        cl = head(cls)
        if pairp(cl):
            _pok = xa_chk_pat_loop([head(cl)])
            return xa_chk_match_cls(tail(cls), xa_chk_push_exprs(tail(cl), None, acc))
        else:
            return xa_chk_match_cls(tail(cls), cons(cons(cl, None), acc))

# Validates `recv-match` patterns, `:when` guards, bodies, and `:after` timeout clauses against internal compiler ops.
def xa_chk_recv_cls(cls, acc):
    if (cls is None):
        return acc
    elif (pairp(cls) is None):
        return cons(cons(cls, None), acc)
    else:
        cl = head(cls)
        if (pairp(cl) is None):
            return xa_chk_recv_cls(tail(cls), cons(cons(cl, None), acc))
        else:
            pat = head(cl)
            if (pairp(pat) and symbolp(head(pat)) and al_equal(string_downcase(str(head(pat))), ":after")):
                return xa_chk_recv_cls(tail(cls), xa_chk_push_exprs(tail(cl), None, xa_chk_push_exprs(tail(pat), None, acc)))
            else:
                _pok = xa_chk_pat_loop([pat])
                rest = tail(cl)
                exprs = (
                    tail(rest)
                    if (pairp(rest) and symbolp(head(rest)) and al_equal(string_downcase(str(head(rest))), ":when"))
                    else rest
                )
                return xa_chk_recv_cls(tail(cls), xa_chk_push_exprs(exprs, None, acc))

# Validates symbol elements as non-internal binders and queues any compound elements for expression checking.
def xa_chk_syms_or_exprs(xs, allow_licm, rem):
    if (xs is None):
        return rem
    elif (pairp(xs) is None):
        if symbolp(xs):
            if al_truthy(xa_chk_bad_bind_p(str(xs), allow_licm)):
                raise RuntimeError(("Forbidden internal compiler op in user code: " + str(xs)))
            else:
                return rem
        else:
            return cons(cons(xs, None), rem)
    else:
        x = head(xs)
        if symbolp(x):
            if al_truthy(xa_chk_bad_bind_p(str(x), allow_licm)):
                raise RuntimeError(("Forbidden internal compiler op in user code: " + str(x)))
            else:
                return xa_chk_syms_or_exprs(tail(xs), allow_licm, rem)
        else:
            return xa_chk_syms_or_exprs(tail(xs), allow_licm, cons(cons(x, None), rem))

# Checks whether a `defun` parameter list consists exclusively of symbols or `(name type ...)` specs
# (an inline refinement spec `(x i64 (> x 0))` included), so parameter and `&rest` validation still runs
# on a signature whose earlier parameters carry refinements.
def xa_chk_param_list_p(ps):
    if (ps is None):
        return True
    elif (pairp(ps) is None):
        return None
    else:
        p = head(ps)
        if symbolp(p):
            return xa_chk_param_list_p(tail(ps))
        elif (pairp(p) and symbolp(head(p)) and al_truthy(xa_proper_list_p(p)) and pairp(tail(p))):
            return xa_chk_param_list_p(tail(ps))
        else:
            return None

# Recognizes the `&rest` variadic marker in a `defun`/`lambda` parameter list. Every reader and
# `string-to-symbol` fold ASCII case on interning, so `&REST` and `|&Rest|` are this very symbol and one
# identity test replaces the per-symbol string copies the whole-program `&rest` scans used to pay.
def xa_rest_marker_p(p):
    return al_eq(p, sym("&rest"))

# Returns the 0-based position of the `&rest` marker in a parameter list (names or specs), or `-1`.
def xa_rest_marker_idx(ps, i):
    if (pairp(ps) is None):
        return -1
    elif al_truthy(xa_rest_marker_p(head(ps))):
        return i
    else:
        return xa_rest_marker_idx(tail(ps), (i + 1))

# Tests whether a raw `&rest` annotation denotes a list type (`list` or `(list T)`); a missing annotation
# stays gradual and is accepted.
def xa_rest_list_type_p(rawt):
    if (rawt is None):
        return True
    elif symbolp(rawt):
        return al_equal(string_downcase(str(rawt)), "list")
    elif (pairp(rawt) and symbolp(head(rawt))):
        return al_equal(string_downcase(str(head(rawt))), "list")
    else:
        return None

# Validates a `&rest` annotation that has already been through type-alias expansion: a list type is
# required and `!unique` is rejected.
def xa_chk_rest_type(rawt):
    if al_truthy(xa_type_is_unique_p(rawt)):
        raise RuntimeError("Type error: &rest parameter cannot be unique")
    elif al_truthy(xa_rest_list_type_p(rawt)):
        return True
    else:
        raise RuntimeError("Type error: &rest parameter annotation must be a list type")

# Validates the raw annotation of the rest parameter following a `&rest` marker, if any.
def xa_chk_rest_tail_type(rest):
    if (pairp(rest) and pairp(head(rest)) and pairp(tail(head(rest)))):
        return xa_chk_rest_type(nth(1, head(rest)))
    else:
        return True

# Validates the shape of a parameter list after `&rest`: exactly one rest parameter, bare or `(name T)`,
# and never `!unique` (the list-type requirement is enforced after type-alias expansion).
def xa_chk_rest_tail(rest):
    if (pairp(rest) is None):
        raise RuntimeError("Type error: &rest must be followed by a rest parameter")
    elif (not (tail(rest) is None)):
        raise RuntimeError("Type error: no parameters may follow &rest")
    elif symbolp(head(rest)):
        if al_truthy(xa_chk_bad_bind_p(str(head(rest)), None)):
            raise RuntimeError(("Forbidden internal compiler op in user code: " + str(head(rest))))
        else:
            return True
    elif (pairp(head(rest)) and
        al_truthy(xa_proper_list_p(head(rest))) and
        symbolp(head(head(rest))) and
        pairp(tail(head(rest))) and
        (tail(tail(head(rest))) is None)):
        if al_truthy(xa_chk_bad_bind_p(str(head(head(rest))), None)):
            raise RuntimeError(("Forbidden internal compiler op in user code: " + str(head(head(rest)))))
        elif al_truthy(xa_type_is_unique_p(nth(1, head(rest)))):
            raise RuntimeError("Type error: &rest parameter cannot be unique")
        else:
            return xa_chk_decl_loop([head(rest)])
    else:
        raise RuntimeError("Type error: invalid &rest parameter specification")

# Validates typed `defun`/`lambda` parameter specs, rejecting internal compiler ops and malformed `&rest` tails.
def xa_chk_typed_params(ps):
    if (ps is None):
        return True
    elif (pairp(ps) is None):
        if (symbolp(ps) and al_truthy(xa_chk_bad_bind_p(str(ps), None))):
            raise RuntimeError(("Forbidden internal compiler op in user code: " + str(ps)))
        else:
            return True
    else:
        p = head(ps)
        if al_truthy(xa_rest_marker_p(p)):
            return xa_chk_rest_tail(tail(ps))
        elif symbolp(p):
            if al_truthy(xa_chk_bad_bind_p(str(p), None)):
                raise RuntimeError(("Forbidden internal compiler op in user code: " + str(p)))
            else:
                return xa_chk_typed_params(tail(ps))
        elif pairp(p):
            _ok = xa_chk_decl_loop([p])
            return xa_chk_typed_params(tail(ps))
        else:
            return xa_chk_typed_params(tail(ps))

# Duplicate binder / case-key checks (run on the raw user forms before expansion).
# Extracts the bound symbol from a bare binder or typed `(name ...)` binder spec for duplicate checking.
def xa_chk_binder_name(b):
    if symbolp(b):
        return b
    elif (pairp(b) and symbolp(head(b))):
        return head(b)
    else:
        return None

# Rejects case-insensitive duplicate parameter or variable names in `defun`, `lambda`, `bind`, and `mv-let`.
def xa_chk_dup_binders(xs, seen, what, ctx):
    if (pairp(xs) is None):
        return True
    else:
        nm = xa_chk_binder_name(head(xs))
        if (nm is None):
            return xa_chk_dup_binders(tail(xs), seen, what, ctx)
        else:
            key = string_downcase(str(nm))
            if (al_bool((xa_sb_has_p(key, seen) is None)) is None):
                raise RuntimeError(("Duplicate " + (what + (" " + (str(nm) + (" in " + ctx))))))
            else:
                return xa_chk_dup_binders(tail(xs), xa_avl_put(key, True, seen), what, ctx)

# Rejects duplicate variable bindings within parallel `let` and `par-let` binding lists.
def xa_chk_dup_let_bnds(bnds, seen, hn):
    if (pairp(bnds) is None):
        return True
    else:
        b = head(bnds)
        nm = (xa_chk_binder_name(head(b)) if pairp(b) else xa_chk_binder_name(b))
        if (nm is None):
            return xa_chk_dup_let_bnds(tail(bnds), seen, hn)
        else:
            key = string_downcase(str(nm))
            if (al_bool((xa_sb_has_p(key, seen) is None)) is None):
                raise RuntimeError(("Duplicate binding " + (str(nm) + (" in " + hn))))
            else:
                return xa_chk_dup_let_bnds(tail(bnds), xa_avl_put(key, True, seen), hn)

# Encodes a `case` key datum with a type prefix (`y:`, `n:`, `s:`, `o:`) so distinct types never falsely collide.
def xa_chk_case_key_tag(k):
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

# Inserts `case` clause keys into an AVL set and raises on any duplicate key across arms.
def xa_chk_case_keys(ks, seen):
    if (pairp(ks) is None):
        return seen
    else:
        tag = xa_chk_case_key_tag(head(ks))
        if (al_bool((xa_sb_has_p(tag, seen) is None)) is None):
            raise RuntimeError(("Duplicate case key " + ("nil" if (head(ks) is None) else str(head(ks)))))
        else:
            return xa_chk_case_keys(tail(ks), xa_avl_put(tag, True, seen))

# Walks all non-default `case` arms to enforce uniqueness of every match key before lowering.
def xa_chk_case_dups(cls, seen):
    if (pairp(cls) is None):
        return True
    else:
        cl = head(cls)
        if (pairp(cl) and (xa_case_is_def_head_p(head(cl)) is None)):
            hd = head(cl)
            return xa_chk_case_dups(tail(cls), xa_chk_case_keys((hd if pairp(hd) else (None if (hd is None) else [hd])), seen))
        else:
            return xa_chk_case_dups(tail(cls), seen)

# Dispatches pre-expansion duplicate-binder and duplicate-case-key checks by special-form head.
def xa_chk_dup_form(hn, args):
    if (al_equal(hn, "def") or
        al_equal(hn, "defun") or
        al_equal(hn, "def-") or
        al_equal(hn, "defun-local")):
        fn0 = (xa_def_hdr_name(head(args)) if pairp(args) else None)
        if ((not (fn0 is None)) and pairp(tail(args))):
            return xa_chk_dup_binders(nth(1, args), None, "parameter", str(fn0))
        else:
            return True
    elif al_equal(hn, "lambda"):
        if pairp(args):
            return xa_chk_dup_binders(head(args), None, "parameter", "lambda")
        else:
            return True
    elif (al_equal(hn, "bind") or al_equal(hn, "mv-let")):
        if pairp(args):
            return xa_chk_dup_binders(head(args), None, "variable", hn)
        else:
            return True
    elif (al_equal(hn, "let") or al_equal(hn, "par-let")):
        if pairp(args):
            return xa_chk_dup_let_bnds(head(args), None, hn)
        else:
            return True
    elif (al_equal(hn, "case") and pairp(args)):
        return xa_chk_case_dups(tail(args), None)
    else:
        return True

# Special-form shape checks (run on the raw user forms, so every pipeline -- AOT, JIT, sandbox, --eval-fast -- rejects
# malformed special forms with a clear message instead of silently compiling them to nil / the first argument).
# The messages mirror the reference evaluator's.
# Computes the length of a proper list or returns `-1` if the list is improper (dotted).
def xa_chk_plen(xs, n):
    if pairp(xs):
        return xa_chk_plen(tail(xs), (n + 1))
    elif (xs is None):
        return n
    else:
        return -1

# Identifies special forms whose argument list shape and arity are strictly checked before expansion.
def xa_chk_shape_special_p(hn):
    return xa_str_in(hn, "if", "let", "par-let", "let*", "quote", "setq", "while", "lambda", "bind", "mv-let", "case", "cond", "defvar", "match", "recv-match", "def", "defun", "def-", "defun-local", "return-val", "progn", "and", "or", "with-arena", "catch-return", "values", "future", "->>", "quasiquote", "unquote", "unquote-splicing")

# Validates that a `let`/`let*`/`par-let` binding list is a proper list of 2-element `(binder init)` pairs.
def xa_chk_shape_let_bnds(bnds, hn):
    if (bnds is None):
        return True
    elif (pairp(bnds) is None):
        raise RuntimeError(("Malformed " + (hn + " bindings list")))
    else:
        b = head(bnds)
        n = (xa_chk_plen(b, 0) if pairp(b) else -1)
        if (al_equal(n, 2) and
            (al_bool((head(b) is None)) is None) and
            (symbolp(head(b)) or (pairp(head(b)) and symbolp(head(head(b)))))):
            return xa_chk_shape_let_bnds(tail(bnds), hn)
        else:
            raise RuntimeError(("Invalid " + (hn + (" binding: " + format_sexp(b)))))

# Validates that a parameter list is a proper list of non-nil symbols or `(symbol ...)` typed specs.
def xa_chk_shape_params(ps):
    if (ps is None):
        return True
    elif (pairp(ps) is None):
        raise RuntimeError("Malformed argument list")
    else:
        p = head(ps)
        if ((symbolp(p) and (al_bool((p is None)) is None)) or (pairp(p) and symbolp(head(p)))):
            return xa_chk_shape_params(tail(ps))
        else:
            raise RuntimeError("Malformed argument list")

# Validates that a `lambda`/`bind`/`mv-let` parameter list contains only non-nil symbols or 2-element `(sym Type)` pairs without `!` unique types.
def xa_chk_shape_lam_bind_params(ps):
    if (ps is None):
        return True
    elif (pairp(ps) is None):
        raise RuntimeError("Malformed argument list")
    else:
        p = head(ps)
        if (symbolp(p) and (al_bool((p is None)) is None)):
            return xa_chk_shape_lam_bind_params(tail(ps))
        elif (pairp(p) and
            al_equal(xa_chk_plen(p, 0), 2) and
            symbolp(head(p)) and
            (al_bool((head(p) is None)) is None)):
            if al_truthy(xa_type_is_unique_p(nth(1, p))):
                raise RuntimeError("Type error: uniqueness annotation ! is not supported in lambda/bind (unique typed parameters are not supported)")
            else:
                return xa_chk_shape_lam_bind_params(tail(ps))
        else:
            raise RuntimeError("Malformed argument list")

# Validates `case` clause syntax, rejecting improper datum lists and duplicate `else`/`t` default arms.
def xa_chk_shape_case_cls(cls, seen):
    if (cls is None):
        return True
    else:
        cl = head(cls)
        if (pairp(cl) is None):
            raise RuntimeError("Malformed case clauses")
        elif (xa_chk_plen(cl, 0) < 1):
            raise RuntimeError("Malformed case clauses")
        elif (pairp(head(cl)) and (xa_chk_plen(head(cl), 0) < 0)):
            raise RuntimeError("Malformed case datum list")
        elif al_truthy(xa_case_is_def_head_p(head(cl))):
            if al_truthy(seen):
                raise RuntimeError("Duplicate else clause in case")
            else:
                return xa_chk_shape_case_cls(tail(cls), True)
        else:
            return xa_chk_shape_case_cls(tail(cls), seen)

# Validates that every `cond` clause is a non-empty proper list.
def xa_chk_shape_cond_cls(cls):
    if (cls is None):
        return True
    else:
        cl = head(cls)
        if (cl is None):
            raise RuntimeError("Empty cond clause")
        elif (xa_chk_plen(cl, 0) < 1):
            raise RuntimeError("Malformed cond clauses")
        else:
            return xa_chk_shape_cond_cls(tail(cls))

# Validates that every `match` clause is a non-empty proper list.
def xa_chk_shape_match_cls(cls):
    if (cls is None):
        return True
    else:
        cl = head(cls)
        if (xa_chk_plen(cl, 0) < 1):
            raise RuntimeError("Malformed match clauses")
        else:
            return xa_chk_shape_match_cls(tail(cls))

# Second half of special-form shape validation covering `case`, `cond`, `defvar`, `match`, `def*`,
# `return-val`, `future`, and `->>`.
def xa_chk_shape_form_b(hn, args, n):
    if al_equal(hn, "case"):
        if (n < 1):
            raise RuntimeError("case requires a key expression")
        else:
            return xa_chk_shape_case_cls(tail(args), None)
    elif al_equal(hn, "cond"):
        return xa_chk_shape_cond_cls(args)
    elif al_equal(hn, "defvar"):
        if (al_equal(n, 2) and symbolp(head(args)) and (al_bool((head(args) is None)) is None)):
            return True
        else:
            raise RuntimeError("defvar requires name and value")
    elif al_equal(hn, "match"):
        if (n < 1):
            raise RuntimeError("match requires a scrutinee expression")
        else:
            return xa_chk_shape_match_cls(tail(args))
    elif al_equal(hn, "recv-match"):
        if (n < 1):
            raise RuntimeError("recv-match: expected at least one clause")
        else:
            return xa_chk_shape_match_cls(args)
    elif (al_equal(hn, "def") or
        al_equal(hn, "defun") or
        al_equal(hn, "def-") or
        al_equal(hn, "defun-local")):
        if ((n >= 3) and symbolp(head(args)) and (al_bool((head(args) is None)) is None)):
            return xa_chk_shape_params(nth(1, args))
        elif ((n >= 3) and
            pairp(head(args)) and
            al_truthy(xa_proper_list_p(head(args))) and
            symbolp(head(head(args))) and
            (al_bool((head(head(args)) is None)) is None)):
            _hi = xa_parse_fn_hdr(head(args), "Function error")
            return xa_chk_shape_params(nth(1, args))
        else:
            raise RuntimeError("defun requires name, params, and body")
    elif al_equal(hn, "return-val"):
        if (n > 1):
            raise RuntimeError("return-val expects at most 1 arg")
        else:
            return True
    elif al_equal(hn, "future"):
        if al_equal(n, 1):
            return True
        else:
            raise RuntimeError("future expects 1 arg")
    elif al_equal(hn, "->>"):
        if (n < 1):
            raise RuntimeError("Syntax error: ->> requires at least 1 argument")
        else:
            return xa_chk_shape_thread_steps(tail(args))
    else:
        return True

# Reports whether a lambda return type (or any slot of `(values ...)`) contains an unsupported `!` uniqueness annotation;
# a dotted `(values i64 . str)` tail is no slot, so it is left to type validation's clean error.
def xa_lam_ret_has_uniq_list_p(xs):
    if (not pairp(xs)):
        return None
    elif al_truthy(xa_type_is_unique_p(head(xs))):
        return True
    else:
        return xa_lam_ret_has_uniq_list_p(tail(xs))

# Reports whether a lambda `-> RetType` annotation uses `!` uniqueness (including inside `(values ...)`).
def xa_lam_ret_has_uniq_p(rt):
    if al_truthy(xa_type_is_unique_p(rt)):
        return True
    elif (pairp(rt) and
        symbolp(head(rt)) and
        al_equal(string_downcase(str(head(rt))), "values") and
        pairp(tail(rt))):
        return xa_lam_ret_has_uniq_list_p(tail(rt))
    else:
        return None

# First half of special-form shape validation covering `if`, `let*`, quote/quasiquote forms, `setq`,
# `while`, `lambda`, and `mv-let`.
def xa_chk_shape_form_a(hn, args, n):
    if al_equal(hn, "if"):
        if ((n < 2) or (n > 3)):
            raise RuntimeError("Malformed if")
        else:
            return True
    elif (al_equal(hn, "let") or al_equal(hn, "par-let") or al_equal(hn, "let*")):
        if (n < 2):
            raise RuntimeError(("Malformed " + hn))
        else:
            return xa_chk_shape_let_bnds(head(args), hn)
    elif al_equal(hn, "quote"):
        if al_equal(n, 1):
            return True
        else:
            raise RuntimeError("quote expects 1 arg")
    elif al_equal(hn, "quasiquote"):
        if al_equal(n, 1):
            return True
        else:
            raise RuntimeError("quasiquote expects 1 arg")
    elif al_equal(hn, "unquote"):
        if al_equal(n, 1):
            return True
        else:
            raise RuntimeError("unquote expects 1 arg")
    elif al_equal(hn, "unquote-splicing"):
        if al_equal(n, 1):
            return True
        else:
            raise RuntimeError("unquote-splicing expects 1 arg")
    elif al_equal(hn, "setq"):
        if (al_equal(n, 2) is None):
            raise RuntimeError("Malformed setq")
        elif (symbolp(head(args)) and (al_bool((head(args) is None)) is None)):
            return True
        else:
            raise RuntimeError(("setq target must be symbol: " + format_sexp(head(args))))
    elif al_equal(hn, "while"):
        if (n < 1):
            raise RuntimeError("Malformed while")
        else:
            return True
    elif al_equal(hn, "lambda"):
        if (n < 2):
            raise RuntimeError("lambda requires params and body")
        elif (pairp(tail(args)) and symbolp(nth(1, args)) and al_equal(str(nth(1, args)), "->") and (n < 4)):
            raise RuntimeError("Malformed lambda: -> return type requires a body")
        elif (pairp(tail(args)) and
            symbolp(nth(1, args)) and
            al_equal(str(nth(1, args)), "->") and
            al_truthy(xa_lam_ret_has_uniq_p(nth(2, args)))):
            raise RuntimeError("Type error: uniqueness annotation ! is not supported in lambda return type")
        else:
            return xa_chk_shape_lam_bind_params(head(args))
    elif (al_equal(hn, "bind") or al_equal(hn, "mv-let")):
        if (n < 3):
            raise RuntimeError("mv-let requires vars, producer, and body")
        else:
            return xa_chk_shape_lam_bind_params(head(args))
    else:
        return xa_chk_shape_form_b(hn, args, n)

# Enforces proper argument list and arity/shape invariants for all recognized special forms before expansion.
def xa_chk_shape_form(hn, args):
    if al_truthy(xa_chk_shape_special_p(hn)):
        n = xa_chk_plen(args, 0)
        if (n < 0):
            raise RuntimeError(("Malformed " + (hn + ": improper argument list")))
        else:
            return xa_chk_shape_form_a(hn, args, n)
    else:
        return True

# Runs shape, duplicate-binder, and internal-op checks on a compound user form before macro expansion.
def xa_chk_internal_form(hd, hn, args, istop, rem, allow_stash):
    _shape = xa_chk_shape_form(hn, args)
    if al_equal(hn, "quote"):
        return xa_check_internal_loop(rem, allow_stash)
    elif al_equal(hn, "__xa_vec_lit"):
        if (xa_chk_plen(args, 0) < 0):
            raise RuntimeError("Malformed vector literal: improper argument list")
        else:
            return xa_check_internal_loop(rem, allow_stash)
    else:
        _dup = xa_chk_dup_form(hn, args)
        return xa_chk_internal_form_b(hd, hn, args, istop, rem, allow_stash)

# Pushes each element of a quasiquoted vector's element list onto a `(expr . depth)` worklist.
def xa_chk_push_qq_list(xs, d, stk):
    if (xs is None):
        return stk
    elif pairp(xs):
        return xa_chk_push_qq_list(tail(xs), d, cons(cons(head(xs), d), stk))
    else:
        return cons(cons(xs, d), stk)

# Extracts depth-0 `,` and `,@` unquoted expressions from a `quasiquote` template onto the top-level-tagged
# check stack.
def xa_chk_push_qq_unq(stk, out):
    if (stk is None):
        return out
    else:
        it = head(stk)
        rem = tail(stk)
        e = head(it)
        d = tail(it)
        if (pairp(e) is None):
            return xa_chk_push_qq_unq(rem, out)
        else:
            hd = head(e)
            tl = tail(e)
            if (symbolp(hd) and al_equal(string_downcase(str(hd)), "__xa_vec_lit")):
                return xa_chk_push_qq_unq(xa_chk_push_qq_list(tl, d, rem), out)
            elif (symbolp(hd) and
                (al_equal(string_downcase(str(hd)), "unquote") or
                    al_equal(string_downcase(str(hd)), "unquote-splicing")) and
                pairp(tl) and
                (tail(tl) is None)):
                if al_equal(d, 0):
                    return xa_chk_push_qq_unq(rem, cons(cons(head(tl), None), out))
                else:
                    return xa_chk_push_qq_unq(cons(cons(head(tl), (d - 1)), rem), out)
            elif (symbolp(hd) and
                al_equal(string_downcase(str(hd)), "quasiquote") and
                pairp(tl) and
                (tail(tl) is None)):
                return xa_chk_push_qq_unq(cons(cons(head(tl), (d + 1)), rem), out)
            else:
                return xa_chk_push_qq_unq(cons(cons(hd, d), cons(cons(tl, d), rem)), out)

# Extracts depth-0 `,` and `,@` unquoted expressions from a `quasiquote` template onto a flat symbol-check stack.
def xa_chk_push_qq_unq_raw(stk, out):
    if (stk is None):
        return out
    else:
        it = head(stk)
        rem = tail(stk)
        e = head(it)
        d = tail(it)
        if (pairp(e) is None):
            return xa_chk_push_qq_unq_raw(rem, out)
        else:
            hd = head(e)
            tl = tail(e)
            if (symbolp(hd) and al_equal(string_downcase(str(hd)), "__xa_vec_lit")):
                return xa_chk_push_qq_unq_raw(xa_chk_push_qq_list(tl, d, rem), out)
            elif (symbolp(hd) and
                (al_equal(string_downcase(str(hd)), "unquote") or
                    al_equal(string_downcase(str(hd)), "unquote-splicing")) and
                pairp(tl) and
                (tail(tl) is None)):
                if al_equal(d, 0):
                    return xa_chk_push_qq_unq_raw(rem, cons(head(tl), out))
                else:
                    return xa_chk_push_qq_unq_raw(cons(cons(head(tl), (d - 1)), rem), out)
            elif (symbolp(hd) and
                al_equal(string_downcase(str(hd)), "quasiquote") and
                pairp(tl) and
                (tail(tl) is None)):
                return xa_chk_push_qq_unq_raw(cons(cons(head(tl), (d + 1)), rem), out)
            else:
                return xa_chk_push_qq_unq_raw(cons(cons(hd, d), cons(cons(tl, d), rem)), out)

# Validates `defmacro` parameter lists (including dotted rest params) against forbidden internal compiler names.
def xa_chk_defmacro_params_bad(ps):
    if (ps is None):
        return True
    elif symbolp(ps):
        if al_truthy(xa_chk_bad_bind_p(str(ps), None)):
            raise RuntimeError(("Forbidden internal compiler op in user code: " + str(ps)))
        else:
            return True
    elif pairp(ps):
        p = head(ps)
        _ok = (
            raise_err(("Forbidden internal compiler op in user code: " + str(p)))
            if (symbolp(p) and al_truthy(xa_chk_bad_bind_p(str(p), None)))
            else True
        )
        return xa_chk_defmacro_params_bad(tail(ps))
    else:
        return True

# Dispatches per-special-form traversal rules for the pre-expansion internal-op security and hygiene check; a top-level
# `module` body is walked as top-level forms (as in the frontend scan), so its definitions get definition rules.
def xa_chk_internal_form_b(hd, hn, args, istop, rem, allow_stash):
    if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
        return xa_check_internal_loop(rem, allow_stash)
    elif al_equal(hn, "quasiquote"):
        if (pairp(args) and (tail(args) is None)):
            return xa_check_internal_loop(xa_chk_push_qq_unq([cons(head(args), 0)], rem), allow_stash)
        else:
            return xa_check_internal_loop(rem, allow_stash)
    elif (al_truthy(istop) and al_equal(hn, "defmacro")):
        if (pairp(args) and pairp(tail(args)) and pairp(tail(tail(args)))):
            _mok = (
                raise_err(("Forbidden internal compiler op in user code: " + str(head(args))))
                if (symbolp(head(args)) and al_truthy(xa_chk_bad_bind_p(str(head(args)), None)))
                else True
            )
            _pok = xa_chk_defmacro_params_bad(nth(1, args))
            return xa_check_internal_loop(xa_chk_push_exprs(tail(tail(args)), None, rem), allow_stash)
        else:
            return xa_check_internal_loop(rem, allow_stash)
    elif al_truthy(xa_chk_bad_op_head_opts(hn, allow_stash)):
        raise RuntimeError(("Forbidden internal compiler op in user code: " + str(hd)))
    elif (al_truthy(istop) and al_equal(hn, "trait")):
        return xa_check_internal_loop(xa_chk_trait_args(args, rem), allow_stash)
    elif (al_truthy(istop) and al_equal(hn, "impl")):
        if pairp(args):
            _dok = xa_chk_decl_loop([head(args)])
            return xa_check_internal_loop(xa_chk_push_exprs(tail(args), True, rem), allow_stash)
        else:
            return xa_check_internal_loop(rem, allow_stash)
    elif (al_equal(hn, "let") or al_equal(hn, "par-let") or al_equal(hn, "let*")):
        if pairp(args):
            return xa_check_internal_loop(xa_chk_push_exprs(tail(args), None, xa_chk_let_bnds(head(args), rem)), allow_stash)
        else:
            return xa_check_internal_loop(xa_chk_push_exprs(args, None, rem), allow_stash)
    elif al_equal(hn, "cond"):
        return xa_check_internal_loop(xa_chk_cond_cls(args, rem), allow_stash)
    elif al_equal(hn, "case"):
        if pairp(args):
            return xa_check_internal_loop(cons(cons(head(args), None), xa_chk_case_cls(tail(args), rem)), allow_stash)
        else:
            return xa_check_internal_loop(xa_chk_push_exprs(args, None, rem), allow_stash)
    elif al_equal(hn, "match"):
        if pairp(args):
            return xa_check_internal_loop(cons(cons(head(args), None), xa_chk_match_cls(tail(args), rem)), allow_stash)
        else:
            return xa_check_internal_loop(xa_chk_push_exprs(args, None, rem), allow_stash)
    elif al_equal(hn, "recv-match"):
        return xa_check_internal_loop(xa_chk_recv_cls(args, rem), allow_stash)
    elif al_equal(hn, "lambda"):
        if pairp(args):
            _pok = xa_chk_typed_params(head(args))
            lh = xa_parse_lambda_hdr(args)
            _rok = (xa_chk_decl_loop([nth(3, lh)]) if al_truthy(nth(2, lh)) else True)
            return xa_check_internal_loop(xa_chk_push_exprs(nth(4, lh), None, rem), allow_stash)
        else:
            return xa_check_internal_loop(xa_chk_push_exprs(args, None, rem), allow_stash)
    elif (al_equal(hn, "mv-let") or al_equal(hn, "bind")):
        if pairp(args):
            _pok = xa_chk_typed_params(head(args))
            return xa_check_internal_loop(xa_chk_push_exprs(tail(args), None, rem), allow_stash)
        else:
            return xa_check_internal_loop(xa_chk_push_exprs(args, None, rem), allow_stash)
    elif (al_equal(hn, "setq") or al_equal(hn, "defvar")):
        if pairp(args):
            vn = head(args)
            if symbolp(vn):
                if al_truthy(xa_chk_bad_bind_p(str(vn), al_equal(hn, "setq"))):
                    raise RuntimeError(("Forbidden internal compiler op in user code: " + str(vn)))
                else:
                    return xa_check_internal_loop(xa_chk_push_exprs(tail(args), None, rem), allow_stash)
            else:
                return xa_check_internal_loop(xa_chk_push_exprs(args, None, rem), allow_stash)
        else:
            return xa_check_internal_loop(xa_chk_push_exprs(args, None, rem), allow_stash)
    elif (al_truthy(istop) and
        (al_equal(hn, "defun") or
            al_equal(hn, "def") or
            al_equal(hn, "def-") or
            al_equal(hn, "defun-local"))):
        fn = (xa_def_hdr_name(head(args)) if pairp(args) else None)
        if ((not (fn is None)) and pairp(tail(args)) and al_truthy(xa_chk_param_list_p(nth(1, args)))):
            _fnok = (
                raise_err(("Forbidden internal compiler op in user code: " + str(fn)))
                if al_truthy(xa_chk_bad_bind_p(str(fn), None))
                else True
            )
            _hdok = (xa_chk_decl_loop([head(args)]) if pairp(head(args)) else True)
            _pok = xa_chk_typed_params(nth(1, args))
            rest = tail(tail(args))
            if al_truthy(xa_defun_has_ret_p(rest)):
                _rok = xa_chk_decl_loop([nth(1, rest)])
                return xa_check_internal_loop(xa_chk_push_exprs(tail(tail(rest)), None, rem), allow_stash)
            else:
                return xa_check_internal_loop(xa_chk_push_exprs(rest, None, rem), allow_stash)
        else:
            return xa_check_internal_loop(xa_chk_push_exprs(args, None, rem), allow_stash)
    elif (al_truthy(istop) and
        (al_equal(hn, "defstruct") or
            al_equal(hn, "struct") or
            al_equal(hn, "data") or
            al_equal(hn, "type"))):
        _dok = xa_chk_decl_loop(xa_chk_push_list(args, None))
        return xa_check_internal_loop(rem, allow_stash)
    elif (al_truthy(istop) and al_equal(hn, "export")):
        return xa_check_internal_loop(xa_chk_syms_or_exprs(args, None, rem), allow_stash)
    elif (al_truthy(istop) and (al_equal(hn, "extern-c") or al_equal(hn, "export-c"))):
        _dok = xa_chk_decl_loop(xa_chk_push_list(args, None))
        return xa_check_internal_loop(rem, allow_stash)
    elif (al_truthy(istop) and
        al_equal(hn, "module") and
        pairp(args) and
        al_truthy(xa_proper_list_p(args))):
        return xa_check_internal_loop(cons(cons(head(args), None), xa_chk_push_exprs(tail(args), True, rem)), allow_stash)
    else:
        return xa_check_internal_loop(xa_chk_push_proper_exprs(args, None, rem), allow_stash)

# Explicit-stack driver checking all user forms for malformed special forms, duplicate binders, and
# forbidden `__xa_*` ops.
def xa_check_internal_loop(stk, allow_stash):
    if (stk is None):
        return True
    else:
        top = head(stk)
        rem = tail(stk)
        expr = head(top)
        istop = tail(top)
        if symbolp(expr):
            sn = str(expr)
            if al_truthy(xa_chk_bad_val_sym_p(sn)):
                raise RuntimeError(("Forbidden internal compiler op in user code: " + sn))
            else:
                return xa_check_internal_loop(rem, allow_stash)
        elif (pairp(expr) is None):
            return xa_check_internal_loop(rem, allow_stash)
        else:
            hd = head(expr)
            if symbolp(hd):
                return xa_chk_internal_form(hd, string_downcase(str(hd)), tail(expr), istop, rem, allow_stash)
            else:
                return xa_check_internal_loop(xa_chk_push_proper_exprs(expr, None, rem), allow_stash)

# Preflight gate ensuring forms contain no malformed special forms, duplicate binders, or internal ops
# (optionally allowing host stash ops in trusted evaluator builds).
def xa_check_no_internal_ops_opts(forms, allow_stash):
    return xa_check_internal_loop(xa_chk_push_exprs(forms, True, None), allow_stash)

# Preflight gate ensuring raw user code contains no malformed special forms, duplicate binders, or internal
# `__xa_*` ops.
def xa_check_no_internal_ops(forms):
    return xa_check_no_internal_ops_opts(forms, None)

# Lightweight explicit-stack scan rejecting forbidden `__xa_*` symbols without re-running full special-form
# shape checks.
def xa_chk_int_syms_loop(stk, allow_stash):
    if (stk is None):
        return True
    else:
        e = head(stk)
        rem = tail(stk)
        if symbolp(e):
            sn = str(e)
            if al_truthy(xa_chk_bad_val_sym_p(sn)):
                raise RuntimeError(("Forbidden internal compiler op in user code: " + sn))
            else:
                return xa_chk_int_syms_loop(rem, allow_stash)
        elif (pairp(e) is None):
            return xa_chk_int_syms_loop(rem, allow_stash)
        else:
            hd = head(e)
            tl = tail(e)
            if symbolp(hd):
                hn = string_downcase(str(hd))
                if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                    return xa_chk_int_syms_loop(rem, allow_stash)
                elif al_equal(hn, "quasiquote"):
                    if (pairp(tl) and (tail(tl) is None)):
                        return xa_chk_int_syms_loop(xa_chk_push_qq_unq_raw([cons(head(tl), 0)], rem), allow_stash)
                    else:
                        return xa_chk_int_syms_loop(rem, allow_stash)
                elif al_truthy(xa_chk_bad_op_head_opts(hn, allow_stash)):
                    raise RuntimeError(("Forbidden internal compiler op in user code: " + str(hd)))
                else:
                    return xa_chk_int_syms_loop(xa_chk_push_list(tl, rem), allow_stash)
            else:
                return xa_chk_int_syms_loop(xa_chk_push_list(e, rem), allow_stash)

# Post-module/macro guard ensuring expanded code introduces no forbidden `__xa_*` references
# (optionally allowing host stash ops in trusted evaluator builds).
def xa_check_no_internal_syms_only_opts(forms, allow_stash):
    return xa_chk_int_syms_loop(xa_chk_push_list(forms, None), allow_stash)

# Post-module/macro guard ensuring expanded code introduces no forbidden user-facing `__xa_*` symbol references.
def xa_check_no_internal_syms_only(forms):
    return xa_check_no_internal_syms_only_opts(forms, None)

# Recognizes reserved `xa-std-*`, `xa-pvec-*`, and `__xa_*` internal names that sandboxed code may not redefine.
def xa_sb_std_or_int_name_p(s):
    low = string_downcase(s)
    return (
        (al_bool((al_len(low) >= 7)) and al_equal(al_sub(low, 0, 7), "xa-std-")) or
        (
            (al_bool((al_len(low) >= 8)) and al_equal(al_sub(low, 0, 8), "xa-pvec-")) or
            (al_bool((al_len(low) >= 5)) and al_equal(al_sub(low, 0, 5), "__xa_"))
        )
    )

# Sandbox preflight rejecting top-level definitions that attempt to shadow `xa-std-*` or `__xa_*` names.
def xa_sb_check_no_std_redef(forms):
    if (forms is None):
        return True
    else:
        f0 = head(forms)
        f = (
            nth(2, f0)
            if (pairp(f0) and al_equal(head(f0), sym("__xa_mod_top")) and pairp(tail(tail(f0))))
            else f0
        )
        if (pairp(f) and symbolp(head(f))):
            hn = string_downcase(str(head(f)))
            if (al_equal(hn, "defun") or
                al_equal(hn, "defun-local") or
                al_equal(hn, "def") or
                al_equal(hn, "def-") or
                al_equal(hn, "defvar")):
                nm = (xa_def_hdr_name(nth(1, f)) if pairp(tail(f)) else None)
                if ((not (nm is None)) and al_truthy(xa_sb_std_or_int_name_p(str(nm)))):
                    raise RuntimeError("Sandbox forbids redefining stdlib/internal functions")
                else:
                    return xa_sb_check_no_std_redef(tail(forms))
            else:
                return xa_sb_check_no_std_redef(tail(forms))
        else:
            return xa_sb_check_no_std_redef(tail(forms))

# Verifies a list is proper and bounded by `lim` elements under sandbox AST resource limits.
def xa_sb_check_proper_list(xs, lim):
    if (xs is None):
        return True
    elif (lim <= 0):
        raise RuntimeError("Sandbox quoted literal too large")
    elif pairp(xs):
        return xa_sb_check_proper_list(tail(xs), (lim - 1))
    else:
        raise RuntimeError("Sandbox improper list in code position")

# Explicit-stack quota checker bounding quoted-datum size (<=4096 conses) and nesting depth (<=128) in sandbox mode.
def xa_sb_check_quoted_loop(qstk, qcnt):
    if (qcnt > 4096):
        raise RuntimeError("Sandbox quoted literal too large")
    elif (qstk is None):
        return qcnt
    else:
        top = head(qstk)
        rem = tail(qstk)
        val = head(top)
        d = tail(top)
        if (d > 128):
            raise RuntimeError("Sandbox AST depth limit exceeded")
        elif pairp(val):
            s1 = cons(cons(tail(val), d), rem)
            return xa_sb_check_quoted_loop(cons(cons(head(val), (d + 1)), s1), (qcnt + 1))
        else:
            return xa_sb_check_quoted_loop(rem, qcnt)

# Validates a quoted literal against sandbox depth/size caps and charges its nodes to the 32,768 total AST budget.
def xa_sb_check_quoted(datum, depth, nodes):
    qcnt = xa_sb_check_quoted_loop([cons(datum, depth)], 0)
    nn = (nodes + (qcnt + 1))
    if (nn > 32768):
        raise RuntimeError("Sandbox AST node limit exceeded")
    else:
        return nn

# Walks a quasiquoted `__xa_vec_lit` element list under sandbox quotas, queueing depth-0 `,@` splices as code
# and other elements individually without treating tail sublists as dotted unquote/quasiquote forms.
def xa_sb_check_qq_vec(xs, d, qqd, qstk, astk, nodes, qcnt):
    if (qcnt > 4096):
        raise RuntimeError("Sandbox quoted literal too large")
    elif (nodes > 32768):
        raise RuntimeError("Sandbox AST node limit exceeded")
    elif (xs is None):
        return xa_sb_check_qq_loop(qstk, astk, nodes, qcnt)
    elif (pairp(xs) is None):
        raise RuntimeError("Malformed vector literal")
    else:
        el = head(xs)
        rest = tail(xs)
        if (al_equal(qqd, 0) and
            pairp(el) and
            symbolp(head(el)) and
            al_equal(string_downcase(str(head(el))), "unquote-splicing")):
            if (xa_qq_one_arg_p(tail(el)) is None):
                raise RuntimeError("Sandbox improper list in code position")
            else:
                return xa_sb_check_qq_vec(rest, d, qqd, qstk, cons(cons(nth(1, el), (d + 1)), astk), (nodes + 2), (qcnt + 1))
        else:
            return xa_sb_check_qq_vec(rest, d, qqd, cons([el, (d + 1), qqd], qstk), astk, (nodes + 1), (qcnt + 1))

# Sandbox AST quota validator for `quasiquote` templates that bounds literal nodes while queueing depth-0 unquotes.
def xa_sb_check_qq_loop(qstk, astk, nodes, qcnt):
    if (qcnt > 4096):
        raise RuntimeError("Sandbox quoted literal too large")
    elif (nodes > 32768):
        raise RuntimeError("Sandbox AST node limit exceeded")
    elif (qstk is None):
        return cons(astk, nodes)
    else:
        top = head(qstk)
        rem = tail(qstk)
        val = nth(0, top)
        d = nth(1, top)
        qqd = nth(2, top)
        if (d > 128):
            raise RuntimeError("Sandbox AST depth limit exceeded")
        elif (pairp(val) is None):
            return xa_sb_check_qq_loop(rem, astk, (nodes + 1), qcnt)
        else:
            hd = head(val)
            tl = tail(val)
            if (symbolp(hd) and al_equal(string_downcase(str(hd)), "__xa_vec_lit")):
                return xa_sb_check_qq_vec(tl, d, qqd, rem, astk, (nodes + 1), (qcnt + 1))
            elif (symbolp(hd) and al_equal(string_downcase(str(hd)), "unquote")):
                if (xa_qq_one_arg_p(tl) is None):
                    raise RuntimeError("Sandbox improper list in code position")
                elif al_equal(qqd, 0):
                    return xa_sb_check_qq_loop(rem, cons(cons(head(tl), (d + 1)), astk), (nodes + 2), qcnt)
                else:
                    return xa_sb_check_qq_loop(cons([head(tl), (d + 1), (qqd - 1)], rem), astk, (nodes + 1), (qcnt + 1))
            elif (symbolp(hd) and al_equal(string_downcase(str(hd)), "unquote-splicing")):
                if (xa_qq_one_arg_p(tl) is None):
                    raise RuntimeError("Sandbox improper list in code position")
                elif al_equal(qqd, 0):
                    raise RuntimeError("unquote-splicing (,@) only valid inside list quasiquote")
                else:
                    return xa_sb_check_qq_loop(cons([head(tl), (d + 1), (qqd - 1)], rem), astk, (nodes + 1), (qcnt + 1))
            elif (symbolp(hd) and al_equal(string_downcase(str(hd)), "quasiquote")):
                if (xa_qq_one_arg_p(tl) is None):
                    raise RuntimeError("Sandbox improper list in code position")
                else:
                    return xa_sb_check_qq_loop(cons([head(tl), (d + 1), (qqd + 1)], rem), astk, (nodes + 1), (qcnt + 1))
            elif (al_equal(qqd, 0) and
                pairp(hd) and
                symbolp(head(hd)) and
                al_equal(string_downcase(str(head(hd))), "unquote-splicing")):
                if (xa_qq_one_arg_p(tail(hd)) is None):
                    raise RuntimeError("Sandbox improper list in code position")
                else:
                    return xa_sb_check_qq_loop(cons([tl, d, 0], rem), cons(cons(nth(1, hd), (d + 1)), astk), (nodes + 2), (qcnt + 1))
            else:
                s1 = cons([tl, d, qqd], rem)
                return xa_sb_check_qq_loop(cons([hd, (d + 1), qqd], s1), astk, (nodes + 1), (qcnt + 1))

# Pushes a proper list's elements onto the sandbox AST check stack while enforcing the 32,768-node budget.
def xa_sb_push_list_checked(xs, depth, stk, nodes):
    if (nodes > 32768):
        raise RuntimeError("Sandbox AST node limit exceeded")
    elif (xs is None):
        return cons(stk, nodes)
    elif (pairp(xs) is None):
        raise RuntimeError("Sandbox improper list in code position")
    else:
        return xa_sb_push_list_checked(tail(xs), depth, cons(cons(head(xs), depth), stk), (nodes + 1))

# Validates type/struct declaration subtrees against sandbox proper-list, depth (<=128), and total node limits.
def xa_sb_check_decl_loop(dstk, nodes):
    if (nodes > 32768):
        raise RuntimeError("Sandbox AST node limit exceeded")
    elif (dstk is None):
        return nodes
    else:
        top = head(dstk)
        rem = tail(dstk)
        node = head(top)
        d = tail(top)
        if (d > 128):
            raise RuntimeError("Sandbox AST depth limit exceeded")
        elif (pairp(node) is None):
            return xa_sb_check_decl_loop(rem, (nodes + 1))
        else:
            pr = xa_sb_push_list_checked(node, (d + 1), rem, (nodes + 1))
            return xa_sb_check_decl_loop(head(pr), tail(pr))

# Validates `let`/`let*` bindings and optional type annotations under sandbox AST depth and node caps.
def xa_sb_check_let_bnds(bnds, depth, stk, nodes):
    if (nodes > 32768):
        raise RuntimeError("Sandbox AST node limit exceeded")
    elif (bnds is None):
        return cons(stk, nodes)
    elif (pairp(bnds) is None):
        raise RuntimeError("Sandbox improper list in code position")
    else:
        b = head(bnds)
        if ((pairp(b) is None) or (pairp(tail(b)) is None) or (not (tail(tail(b)) is None))):
            raise RuntimeError("Sandbox improper list in code position")
        else:
            lhs = head(b)
            rhs = nth(1, b)
            if symbolp(lhs):
                return xa_sb_check_let_bnds(tail(bnds), depth, cons(cons(rhs, (depth + 2)), stk), (nodes + 2))
            elif (pairp(lhs) and symbolp(head(lhs)) and pairp(tail(lhs)) and (tail(tail(lhs)) is None)):
                nn = xa_sb_check_decl_loop([cons(nth(1, lhs), (depth + 2))], (nodes + 2))
                return xa_sb_check_let_bnds(tail(bnds), depth, cons(cons(rhs, (depth + 2)), stk), nn)
            else:
                raise RuntimeError("Sandbox improper list in code position")

# Validates `cond` clause shapes and charges their subexpressions to the sandbox AST node budget.
def xa_sb_check_cond_cls(cls, depth, stk, nodes):
    if (nodes > 32768):
        raise RuntimeError("Sandbox AST node limit exceeded")
    elif (cls is None):
        return cons(stk, nodes)
    elif (pairp(cls) is None):
        raise RuntimeError("Sandbox improper list in code position")
    else:
        cl = head(cls)
        if (pairp(cl) is None):
            raise RuntimeError("Sandbox improper list in code position")
        else:
            pr = xa_sb_push_list_checked(cl, (depth + 2), stk, (nodes + 1))
            return xa_sb_check_cond_cls(tail(cls), depth, head(pr), tail(pr))

# Validates `case` key datums as quoted literals and queues clause bodies under sandbox AST caps.
def xa_sb_check_case_cls(cls, depth, stk, nodes):
    if (nodes > 32768):
        raise RuntimeError("Sandbox AST node limit exceeded")
    elif (cls is None):
        return cons(stk, nodes)
    elif (pairp(cls) is None):
        raise RuntimeError("Sandbox improper list in code position")
    else:
        cl = head(cls)
        if (pairp(cl) is None):
            raise RuntimeError("Sandbox improper list in code position")
        else:
            nn = xa_sb_check_quoted(head(cl), (depth + 2), (nodes + 1))
            pr = xa_sb_push_list_checked(tail(cl), (depth + 2), stk, nn)
            return xa_sb_check_case_cls(tail(cls), depth, head(pr), tail(pr))

# Pushes pattern constructor arguments onto the sandbox pattern-complexity stack while counting `or` arity.
def xa_sb_push_pat_args(xs, depth, ordepth, pstk, nodes, arms):
    if (nodes > 32768):
        raise RuntimeError("Sandbox AST node limit exceeded")
    elif (xs is None):
        return [pstk, nodes, arms]
    elif (pairp(xs) is None):
        raise RuntimeError("Sandbox improper list in code position")
    else:
        return xa_sb_push_pat_args(tail(xs), depth, ordepth, cons([head(xs), depth, ordepth], pstk), (nodes + 1), (arms + 1))

# Enforces sandbox limits on match patterns: depth <=128, `or` arity <=16, `or` nesting <=4, and Cartesian
# product <=64.
def xa_sb_check_pat_loop(pstk, nodes, orprod):
    if (nodes > 32768):
        raise RuntimeError("Sandbox AST node limit exceeded")
    elif (pstk is None):
        return cons(nodes, orprod)
    else:
        top = head(pstk)
        rem = tail(pstk)
        pat = nth(0, top)
        d = nth(1, top)
        od = nth(2, top)
        if (d > 128):
            raise RuntimeError("Sandbox AST depth limit exceeded")
        elif (pairp(pat) is None):
            return xa_sb_check_pat_loop(rem, (nodes + 1), orprod)
        else:
            hd = head(pat)
            if symbolp(hd):
                hn = string_downcase(str(hd))
                if al_equal(hn, "quote"):
                    if ((pairp(tail(pat)) is None) or (not (tail(tail(pat)) is None))):
                        raise RuntimeError("Sandbox improper list in code position")
                    else:
                        nn = xa_sb_check_quoted(nth(1, pat), (d + 1), (nodes + 1))
                        return xa_sb_check_pat_loop(rem, nn, orprod)
                elif al_equal(hn, "__xa_vec_lit"):
                    _ok = xa_sb_check_proper_list(tail(pat), 4096)
                    nn = xa_sb_check_quoted(tail(pat), (d + 1), (nodes + 1))
                    return xa_sb_check_pat_loop(rem, nn, orprod)
                elif al_equal(hn, "or"):
                    nod = (od + 1)
                    pr = xa_sb_push_pat_args(tail(pat), (d + 1), nod, rem, (nodes + 1), 0)
                    arms = nth(2, pr)
                    mult = (arms if (arms > 1) else 1)
                    nprod = (orprod * mult)
                    if ((arms > 16) or (nod > 4) or (nprod > 64)):
                        raise RuntimeError("Sandbox match complexity limit exceeded: pattern or-expansion limit exceeded")
                    else:
                        return xa_sb_check_pat_loop(head(pr), nth(1, pr), nprod)
                else:
                    pr = xa_sb_push_pat_args(tail(pat), (d + 1), od, rem, (nodes + 1), 0)
                    return xa_sb_check_pat_loop(head(pr), nth(1, pr), orprod)
            else:
                pr = xa_sb_push_pat_args(pat, (d + 1), od, rem, (nodes + 1), 0)
                return xa_sb_check_pat_loop(head(pr), nth(1, pr), orprod)

# Validates all `match` clauses under sandbox pattern-expansion (total product <=256) and AST node caps.
def xa_sb_check_match_cls(cls, depth, stk, nodes, ormult):
    if (nodes > 32768):
        raise RuntimeError("Sandbox AST node limit exceeded")
    elif (cls is None):
        return [stk, nodes, ormult]
    elif (pairp(cls) is None):
        raise RuntimeError("Sandbox improper list in code position")
    else:
        cl = head(cls)
        if (pairp(cl) is None):
            raise RuntimeError("Sandbox improper list in code position")
        else:
            ppr = xa_sb_check_pat_loop([[head(cl), (depth + 2), 0]], (nodes + 1), 1)
            nn = head(ppr)
            nm = ((ormult + tail(ppr)) if (tail(ppr) > 1) else ormult)
            if (nm > 256):
                raise RuntimeError("Sandbox match complexity limit exceeded")
            else:
                pr = xa_sb_push_list_checked(tail(cl), (depth + 2), stk, nn)
                return xa_sb_check_match_cls(tail(cls), depth, head(pr), tail(pr), nm)

# Validates `recv-match` patterns, `:when` guards, bodies, and `:after` arms under sandbox complexity limits.
def xa_sb_check_recv_cls(cls, depth, stk, nodes, ormult):
    if (nodes > 32768):
        raise RuntimeError("Sandbox AST node limit exceeded")
    elif (cls is None):
        return [stk, nodes, ormult]
    elif (pairp(cls) is None):
        raise RuntimeError("Sandbox improper list in code position")
    else:
        cl = head(cls)
        if (pairp(cl) is None):
            raise RuntimeError("Sandbox improper list in code position")
        else:
            pat = head(cl)
            if (pairp(pat) and symbolp(head(pat)) and al_equal(string_downcase(str(head(pat))), ":after")):
                pr1 = xa_sb_push_list_checked(tail(pat), (depth + 2), stk, (nodes + 1))
                pr2 = xa_sb_push_list_checked(tail(cl), (depth + 2), head(pr1), tail(pr1))
                return xa_sb_check_recv_cls(tail(cls), depth, head(pr2), tail(pr2), ormult)
            else:
                ppr = xa_sb_check_pat_loop([[pat, (depth + 2), 0]], (nodes + 1), 1)
                nn = head(ppr)
                nm = ((ormult + tail(ppr)) if (tail(ppr) > 1) else ormult)
                if (nm > 256):
                    raise RuntimeError("Sandbox match complexity limit exceeded")
                else:
                    rest = tail(cl)
                    exprs = (
                        tail(rest)
                        if (pairp(rest) and symbolp(head(rest)) and al_equal(string_downcase(str(head(rest))), ":when"))
                        else rest
                    )
                    pr = xa_sb_push_list_checked(exprs, (depth + 2), stk, nn)
                    return xa_sb_check_recv_cls(tail(cls), depth, head(pr), tail(pr), nm)

# Validates typed `lambda`/`bind`/`mv-let` binders (bare symbols or 2-element `(sym Type)` pairs) under sandbox AST limits.
def xa_sb_check_lam_params(ps, depth, nodes):
    if (nodes > 32768):
        raise RuntimeError("Sandbox AST node limit exceeded")
    elif (ps is None):
        return nodes
    elif (pairp(ps) is None):
        raise RuntimeError("Sandbox improper list in code position")
    else:
        p = head(ps)
        if symbolp(p):
            return xa_sb_check_lam_params(tail(ps), depth, (nodes + 1))
        elif (pairp(p) and symbolp(head(p)) and pairp(tail(p)) and (tail(tail(p)) is None)):
            nn = xa_sb_check_decl_loop([cons(nth(1, p), (depth + 2))], (nodes + 1))
            return xa_sb_check_lam_params(tail(ps), depth, nn)
        else:
            raise RuntimeError("Sandbox improper list in code position")

# Validates typed `defun` parameters (including optional type expressions and refinement predicates) under
# sandbox caps.
def xa_sb_check_typed_params(ps, depth, nodes):
    if (nodes > 32768):
        raise RuntimeError("Sandbox AST node limit exceeded")
    elif (ps is None):
        return nodes
    elif (pairp(ps) is None):
        raise RuntimeError("Sandbox improper list in code position")
    else:
        p = head(ps)
        if symbolp(p):
            return xa_sb_check_typed_params(tail(ps), depth, (nodes + 1))
        elif (pairp(p) and symbolp(head(p)) and pairp(tail(p))):
            if (tail(tail(p)) is None):
                nn = xa_sb_check_decl_loop([cons(nth(1, p), (depth + 2))], (nodes + 1))
                return xa_sb_check_typed_params(tail(ps), depth, nn)
            elif (tail(tail(tail(p))) is None):
                nn = xa_sb_check_decl_loop([cons(nth(1, p), (depth + 2))], (nodes + 1))
                nn2 = xa_sb_ast_loop([cons(nth(2, p), (depth + 2))], nn, 0)
                return xa_sb_check_typed_params(tail(ps), depth, nn2)
            else:
                raise RuntimeError("Sandbox improper list in code position")
        else:
            raise RuntimeError("Sandbox improper list in code position")

# Ensures sandboxed `data` declarations do not define ADT variants shadowing `xa-std-*` or `__xa_*` names.
def xa_sb_check_data_vars(vs):
    if (vs is None):
        return True
    elif (pairp(vs) is None):
        raise RuntimeError("Sandbox improper list in code position")
    else:
        v = head(vs)
        vn = (str(v) if symbolp(v) else (str(head(v)) if (pairp(v) and symbolp(head(v))) else ""))
        if ((al_len(vn) > 0) and al_truthy(xa_sb_std_or_int_name_p(vn))):
            raise RuntimeError("Sandbox forbids redefining stdlib/internal functions")
        else:
            return xa_sb_check_data_vars(tail(vs))

# Per-special-form sandbox AST validator checking proper-list shapes, stdlib redefinition bans, and complexity caps.
def xa_sb_ast_form(hd, hn, args, depth, rem, nodes, ormult):
    if al_equal(hn, "quote"):
        if ((pairp(args) is None) or (not (tail(args) is None))):
            raise RuntimeError("Sandbox improper list in code position")
        else:
            nn = xa_sb_check_quoted(head(args), (depth + 1), nodes)
            return xa_sb_ast_loop(rem, nn, ormult)
    elif al_equal(hn, "quasiquote"):
        if ((pairp(args) is None) or (not (tail(args) is None))):
            raise RuntimeError("Sandbox improper list in code position")
        else:
            qpr = xa_sb_check_qq_loop([[head(args), (depth + 1), 0]], rem, (nodes + 1), 0)
            return xa_sb_ast_loop(head(qpr), tail(qpr), ormult)
    elif al_equal(hn, "__xa_vec_lit"):
        _ok = xa_sb_check_proper_list(args, 4096)
        nn = xa_sb_check_quoted(args, (depth + 1), nodes)
        return xa_sb_ast_loop(rem, nn, ormult)
    elif (al_equal(hn, "let") or al_equal(hn, "let*")):
        if (pairp(args) is None):
            raise RuntimeError("Sandbox improper list in code position")
        else:
            bpr = xa_sb_check_let_bnds(head(args), depth, rem, nodes)
            pr = xa_sb_push_list_checked(tail(args), (depth + 1), head(bpr), tail(bpr))
            return xa_sb_ast_loop(head(pr), tail(pr), ormult)
    elif al_equal(hn, "cond"):
        pr = xa_sb_check_cond_cls(args, depth, rem, nodes)
        return xa_sb_ast_loop(head(pr), tail(pr), ormult)
    elif al_equal(hn, "case"):
        if (pairp(args) is None):
            raise RuntimeError("Sandbox improper list in code position")
        else:
            cpr = xa_sb_check_case_cls(tail(args), depth, cons(cons(head(args), (depth + 1)), rem), (nodes + 1))
            return xa_sb_ast_loop(head(cpr), tail(cpr), ormult)
    elif al_equal(hn, "match"):
        if (pairp(args) is None):
            raise RuntimeError("Sandbox improper list in code position")
        else:
            mpr = xa_sb_check_match_cls(tail(args), depth, cons(cons(head(args), (depth + 1)), rem), (nodes + 1), ormult)
            return xa_sb_ast_loop(nth(0, mpr), nth(1, mpr), nth(2, mpr))
    elif al_equal(hn, "recv-match"):
        rpr = xa_sb_check_recv_cls(args, depth, rem, (nodes + 1), ormult)
        return xa_sb_ast_loop(nth(0, rpr), nth(1, rpr), nth(2, rpr))
    elif al_equal(hn, "lambda"):
        if (pairp(args) is None):
            raise RuntimeError("Sandbox improper list in code position")
        else:
            nn = xa_sb_check_lam_params(head(args), depth, nodes)
            lh = xa_parse_lambda_hdr(args)
            rn = (xa_sb_check_decl_loop([cons(nth(3, lh), (depth + 1))], nn) if al_truthy(nth(2, lh)) else nn)
            pr = xa_sb_push_list_checked(nth(4, lh), (depth + 1), rem, rn)
            return xa_sb_ast_loop(head(pr), tail(pr), ormult)
    elif (al_equal(hn, "mv-let") or al_equal(hn, "bind")):
        if (pairp(args) is None):
            raise RuntimeError("Sandbox improper list in code position")
        else:
            nn = xa_sb_check_lam_params(head(args), depth, nodes)
            pr = xa_sb_push_list_checked(tail(args), (depth + 1), rem, nn)
            return xa_sb_ast_loop(head(pr), tail(pr), ormult)
    elif (al_equal(hn, "defun") or
        al_equal(hn, "def") or
        al_equal(hn, "def-") or
        al_equal(hn, "defun-local")):
        fn0 = (xa_def_hdr_name(head(args)) if pairp(args) else None)
        if ((pairp(args) is None) or (fn0 is None) or (pairp(tail(args)) is None)):
            raise RuntimeError("Sandbox improper list in code position")
        elif al_truthy(xa_sb_std_or_int_name_p(str(fn0))):
            raise RuntimeError("Sandbox forbids redefining stdlib/internal functions")
        else:
            hn0 = (
                xa_sb_check_decl_loop([cons(head(args), (depth + 1))], (nodes + 1))
                if pairp(head(args))
                else (nodes + 1)
            )
            pn = xa_sb_check_typed_params(nth(1, args), depth, hn0)
            rest = tail(tail(args))
            if al_truthy(xa_defun_has_ret_p(rest)):
                rn = xa_sb_check_decl_loop([cons(nth(1, rest), (depth + 1))], pn)
                pr = xa_sb_push_list_checked(tail(tail(rest)), (depth + 1), rem, rn)
                return xa_sb_ast_loop(head(pr), tail(pr), ormult)
            else:
                pr = xa_sb_push_list_checked(rest, (depth + 1), rem, pn)
                return xa_sb_ast_loop(head(pr), tail(pr), ormult)
    elif al_equal(hn, "defvar"):
        if ((pairp(args) is None) or (symbolp(head(args)) is None)):
            raise RuntimeError("Sandbox improper list in code position")
        elif al_truthy(xa_sb_std_or_int_name_p(str(head(args)))):
            raise RuntimeError("Sandbox forbids redefining stdlib/internal functions")
        else:
            pr = xa_sb_push_list_checked(tail(args), (depth + 1), rem, (nodes + 1))
            return xa_sb_ast_loop(head(pr), tail(pr), ormult)
    elif (al_equal(hn, "defstruct") or
        al_equal(hn, "struct") or
        al_equal(hn, "data") or
        al_equal(hn, "type")):
        if ((pairp(args) is None) or
            ((symbolp(head(args)) is None) and (not (pairp(head(args)) and symbolp(head(head(args))))))):
            raise RuntimeError("Sandbox improper list in code position")
        else:
            tn0 = (head(args) if symbolp(head(args)) else head(head(args)))
            if al_truthy(xa_sb_std_or_int_name_p(str(tn0))):
                raise RuntimeError("Sandbox forbids redefining stdlib/internal functions")
            else:
                _dok = (xa_sb_check_data_vars(tail(args)) if al_equal(hn, "data") else True)
                dpr = xa_sb_push_list_checked((args if pairp(head(args)) else tail(args)), (depth + 1), None, (nodes + 1))
                nn = xa_sb_check_decl_loop(head(dpr), tail(dpr))
                return xa_sb_ast_loop(rem, nn, ormult)
    else:
        pr = xa_sb_push_list_checked(args, (depth + 1), rem, nodes)
        return xa_sb_ast_loop(head(pr), tail(pr), ormult)

# Explicit-stack sandbox AST validation driver enforcing max depth (128), max nodes (32,768), and match expansion caps.
def xa_sb_ast_loop(stk, nodes, ormult):
    if (nodes > 32768):
        raise RuntimeError("Sandbox AST node limit exceeded")
    elif (stk is None):
        return nodes
    else:
        top = head(stk)
        rem = tail(stk)
        node = head(top)
        depth = tail(top)
        if (depth > 128):
            raise RuntimeError("Sandbox AST depth limit exceeded")
        elif (pairp(node) is None):
            return xa_sb_ast_loop(rem, nodes, ormult)
        else:
            hd = head(node)
            if symbolp(hd):
                return xa_sb_ast_form(hd, string_downcase(str(hd)), tail(node), depth, rem, nodes, ormult)
            else:
                pr = xa_sb_push_list_checked(node, (depth + 1), rem, nodes)
                return xa_sb_ast_loop(head(pr), tail(pr), ormult)

# Entry point validating raw user forms against all sandbox AST resource and redefinition invariants.
def xa_sb_validate_ast(forms):
    init = xa_sb_push_list_checked(forms, 0, None, 0)
    return xa_sb_ast_loop(head(init), tail(init), 0)

# Pushes expressions tagged with lexical bound-var set and top-level flag onto the `--pure` syntax check stack.
def xa_pure_push_items(xs, bnd, istop, stk):
    if (xs is None):
        return stk
    else:
        return xa_pure_push_items(tail(xs), bnd, istop, cons([head(xs), bnd, istop], stk))

# Extracts parameter symbol names (from bare or typed specs) to extend lexical scope during `--pure` checking.
def xa_pure_param_names(ps, acc):
    if (pairp(ps) is None):
        return reverse(acc)
    else:
        p = head(ps)
        sym0 = (head(p) if pairp(p) else p)
        nacc = (cons(sym0, acc) if symbolp(sym0) else acc)
        return xa_pure_param_names(tail(ps), nacc)

# Queues parameter refinement predicates onto the `--pure` syntax check stack under the function's parameter scope.
def xa_pure_push_param_preds(ps, bnd, stk):
    if (ps is None):
        return stk
    else:
        p = head(ps)
        ns = (
            cons([nth(2, p), bnd, None], stk)
            if (pairp(p) and pairp(tail(p)) and pairp(tail(tail(p))))
            else stk
        )
        return xa_pure_push_param_preds(tail(ps), bnd, ns)

# Queues `let`/`par-let` initializer RHSs under outer scope and body forms under the extended lexical scope.
def xa_pure_push_let(bnds, bnd, body, stk, acc):
    if (bnds is None):
        return xa_pure_push_items(body, xa_sym_set_add_list(acc, bnd), None, stk)
    else:
        b = head(bnds)
        if (pairp(b) and pairp(tail(b))):
            bv = xa_mac_bnd_var(b)
            nacc = (cons(bv, acc) if symbolp(bv) else acc)
            return xa_pure_push_let(tail(bnds), bnd, body, cons([nth(1, b), bnd, None], stk), nacc)
        else:
            return xa_pure_push_let(tail(bnds), bnd, body, stk, acc)

# Queues `let*` initializer RHSs sequentially with incrementally extended lexical scope before checking the body.
def xa_pure_push_letstar(bnds, bnd, body, stk):
    if (bnds is None):
        return xa_pure_push_items(body, bnd, None, stk)
    else:
        b = head(bnds)
        if (pairp(b) and pairp(tail(b))):
            bv = xa_mac_bnd_var(b)
            nbnd = (xa_avl_put(str(bv), True, bnd) if symbolp(bv) else bnd)
            return xa_pure_push_letstar(tail(bnds), nbnd, body, cons([nth(1, b), bnd, None], stk))
        else:
            return xa_pure_push_letstar(tail(bnds), bnd, body, stk)

# Queues all test and body subforms of `cond` clauses onto the `--pure` syntax check stack.
def xa_pure_push_cond(cls, bnd, stk):
    if (cls is None):
        return stk
    else:
        cl = head(cls)
        ns = (xa_pure_push_items(cl, bnd, None, stk) if pairp(cl) else stk)
        return xa_pure_push_cond(tail(cls), bnd, ns)

# Queues `case` clause body expressions for `--pure` syntax checking while skipping datum keys.
def xa_pure_push_case(cls, bnd, stk):
    if (cls is None):
        return stk
    else:
        cl = head(cls)
        ns = (xa_pure_push_items(tail(cl), bnd, None, stk) if pairp(cl) else stk)
        return xa_pure_push_case(tail(cls), bnd, ns)

# Queues `match`/`recv-match` clause guards, bodies, and `:after` timeouts with pattern-bound variables in scope.
def xa_pure_push_match(cls, bnd, isrecv, stk):
    if (cls is None):
        return stk
    else:
        cl = head(cls)
        if (pairp(cl) is None):
            return xa_pure_push_match(tail(cls), bnd, isrecv, stk)
        else:
            pat = head(cl)
            crest = tail(cl)
            if (al_truthy(isrecv) and
                pairp(pat) and
                symbolp(head(pat)) and
                al_equal(string_downcase(str(head(pat))), ":after")):
                s1 = (cons([nth(1, pat), bnd, None], stk) if pairp(tail(pat)) else stk)
                return xa_pure_push_match(tail(cls), bnd, isrecv, xa_pure_push_items(crest, bnd, None, s1))
            else:
                pvs = xa_mac_avl_vals_stk([xa_mac_pat_flat_vars_loop([pat], None, None, None)], None)
                pbnd = xa_sym_set_add_list(pvs, bnd)
                exprs = (
                    tail(crest)
                    if (pairp(crest) and symbolp(head(crest)) and al_equal(string_downcase(str(head(crest))), ":when"))
                    else crest
                )
                return xa_pure_push_match(tail(cls), bnd, isrecv, xa_pure_push_items(exprs, pbnd, None, stk))

# Recognizes declarative top-level forms (`import`, `export`, `struct`, `data`, internal metas) skipped by
# `--pure` checking.
def xa_pure_top_skip_p(hn):
    return (
        al_equal(hn, "import") or
        (
            al_equal(hn, "export") or
            (
                al_equal(hn, "extern-c") or
                (
                    al_equal(hn, "export-c") or
                    (
                        al_equal(hn, "defstruct") or
                        (
                            al_equal(hn, "struct") or
                            (
                                al_equal(hn, "data") or
                                (
                                    al_equal(hn, "type") or
                                    (
                                        al_equal(hn, "__xa_struct_meta") or
                                        (
                                            al_equal(hn, "__xa_data_meta") or
                                            (al_equal(hn, "__xa_type_meta") or al_equal(hn, "__xa_mod_priv_meta"))
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Explicit-stack `--pure` syntax gate rejecting imperative forms (`defvar`, `setq`, `while`) and typed
# `lambda`/`bind` params.
def xa_pure_syntax_loop(stk):
    if (stk is None):
        return True
    else:
        it = head(stk)
        rem = tail(stk)
        expr = nth(0, it)
        bnd = nth(1, it)
        istop = nth(2, it)
        if (pairp(expr) is None):
            return xa_pure_syntax_loop(rem)
        else:
            hd = head(expr)
            args = tail(expr)
            if (symbolp(hd) is None):
                return xa_pure_syntax_loop(xa_pure_push_items(expr, bnd, None, rem))
            else:
                raw = str(hd)
                hn = string_downcase(raw)
                if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                    return xa_pure_syntax_loop(rem)
                elif al_equal(hn, "quasiquote"):
                    if (pairp(args) and (tail(args) is None)):
                        return xa_pure_syntax_loop(cons([xa_qq_expand_args(args), bnd, None], rem))
                    else:
                        return xa_pure_syntax_loop(rem)
                elif (al_truthy(istop) and al_equal(hn, "defmacro")):
                    if ((pairp(args) is None) or (pairp(tail(args)) is None) or (pairp(tail(tail(args))) is None)):
                        return xa_pure_syntax_loop(rem)
                    else:
                        return xa_pure_syntax_loop(xa_pure_push_items(tail(tail(args)), bnd, None, rem))
                elif (al_truthy(istop) and al_equal(hn, "module")):
                    if (pairp(args) and pairp(tail(args))):
                        return xa_pure_syntax_loop(xa_pure_push_items(tail(args), bnd, True, rem))
                    else:
                        return xa_pure_syntax_loop(rem)
                elif (al_truthy(istop) and al_equal(hn, "__xa_mod_top")):
                    if (pairp(args) and pairp(tail(args))):
                        return xa_pure_syntax_loop(cons([nth(1, args), bnd, True], rem))
                    else:
                        return xa_pure_syntax_loop(rem)
                elif (al_truthy(istop) and al_truthy(xa_pure_top_skip_p(hn))):
                    return xa_pure_syntax_loop(rem)
                elif al_equal(hn, "defvar"):
                    raise RuntimeError("Pure error: Alien is strictly pure; defvar is not supported")
                elif al_equal(hn, "setq"):
                    raise RuntimeError("Pure error: Alien is strictly pure; setq is not supported")
                elif al_equal(hn, "while"):
                    raise RuntimeError("Pure error: Alien is strictly pure; while is not supported")
                elif (al_equal(hn, "defun") or
                    al_equal(hn, "defun-local") or
                    al_equal(hn, "def") or
                    al_equal(hn, "def-")):
                    if ((pairp(args) is None) or (pairp(tail(args)) is None) or (pairp(tail(tail(args))) is None)):
                        return xa_pure_syntax_loop(rem)
                    else:
                        ps = nth(1, args)
                        fntps = (
                            xa_str_list_to_avl(nth(2, xa_parse_fn_hdr(head(args), "Function error")), None)
                            if pairp(head(args))
                            else None
                        )
                        nbnd = xa_sym_set_add_list(xa_pure_param_names(ps, None), bnd)
                        sig = xa_split_defun_sig(tail(tail(args)))
                        s1 = xa_pure_push_items(nth(4, sig), nbnd, None, xa_pure_push_param_preds(ps, nbnd, rem))
                        sp = (
                            xa_split_ret_refinement_tp(nth(1, sig), None, None, fntps)
                            if (al_truthy(head(sig)) and pairp(nth(1, sig)))
                            else cons(None, None)
                        )
                        s2 = (s1 if (tail(sp) is None) else cons([tail(sp), xa_avl_put("result", True, nbnd), None], s1))
                        return xa_pure_syntax_loop(s2)
                elif (al_equal(hn, "let") or al_equal(hn, "par-let")):
                    if (pairp(args) is None):
                        return xa_pure_syntax_loop(rem)
                    elif al_truthy(xa_proper_list_p(head(args))):
                        return xa_pure_syntax_loop(xa_pure_push_let(head(args), bnd, tail(args), rem, None))
                    else:
                        return xa_pure_syntax_loop(xa_pure_push_items(args, bnd, None, rem))
                elif al_equal(hn, "let*"):
                    if (pairp(args) is None):
                        return xa_pure_syntax_loop(rem)
                    else:
                        return xa_pure_syntax_loop(xa_pure_push_letstar(head(args), bnd, tail(args), rem))
                elif (al_equal(hn, "mv-let") or al_equal(hn, "bind")):
                    if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                        return xa_pure_syntax_loop(rem)
                    else:
                        nbnd = xa_sym_set_add_list(xa_pure_param_names(xa_pure_id_chk(head(args)), None), bnd)
                        return xa_pure_syntax_loop(cons([nth(1, args), bnd, None], xa_pure_push_items(tail(tail(args)), nbnd, None, rem)))
                elif al_equal(hn, "lambda"):
                    if (pairp(args) is None):
                        return xa_pure_syntax_loop(rem)
                    else:
                        _idok = xa_pure_id_chk(head(args))
                        lh = xa_parse_lambda_hdr(args)
                        _retok = (
                            raise_err("Type error: uniqueness annotation ! is not supported in lambda return type")
                            if (al_truthy(nth(2, lh)) and al_truthy(xa_lam_ret_has_uniq_p(nth(3, lh))))
                            else True
                        )
                        nbnd = xa_sym_set_add_list(nth(1, lh), bnd)
                        return xa_pure_syntax_loop(xa_pure_push_items(nth(4, lh), nbnd, None, rem))
                elif al_equal(hn, "cond"):
                    return xa_pure_syntax_loop(xa_pure_push_cond(args, bnd, rem))
                elif al_equal(hn, "case"):
                    if (pairp(args) is None):
                        return xa_pure_syntax_loop(rem)
                    else:
                        return xa_pure_syntax_loop(cons([head(args), bnd, None], xa_pure_push_case(tail(args), bnd, rem)))
                elif al_equal(hn, "match"):
                    if (pairp(args) is None):
                        return xa_pure_syntax_loop(rem)
                    else:
                        return xa_pure_syntax_loop(cons([head(args), bnd, None], xa_pure_push_match(tail(args), bnd, None, rem)))
                elif al_equal(hn, "recv-match"):
                    return xa_pure_syntax_loop(xa_pure_push_match(args, bnd, True, rem))
                else:
                    return xa_pure_syntax_loop(xa_pure_push_items(args, bnd, None, rem))

# Reports whether any binder in a `lambda`/`bind`/`mv-let` binder list carries a `(var Type)` annotation.
def xa_pure_typed_binder_p(ps):
    if pairp(ps):
        if pairp(head(ps)):
            return True
        else:
            return xa_pure_typed_binder_p(tail(ps))
    else:
        return None

# Tail-recursive validator for `lambda`/`bind`/`mv-let` binder lists accepting bare non-nil symbols or 2-elem `(sym Type)` without `!` unique types.
def xa_pure_id_chk_loop(ps):
    if (ps is None):
        return True
    elif (pairp(ps) is None):
        raise RuntimeError("Malformed lambda/bind parameter specification")
    else:
        p = head(ps)
        if (symbolp(p) and (al_bool((p is None)) is None)):
            return xa_pure_id_chk_loop(tail(ps))
        elif (pairp(p) and
            al_truthy(xa_proper_list_p(p)) and
            symbolp(head(p)) and
            (al_bool((head(p) is None)) is None) and
            pairp(tail(p)) and
            (tail(tail(p)) is None)):
            if al_truthy(xa_type_is_unique_p(nth(1, p))):
                raise RuntimeError("Type error: uniqueness annotation ! is not supported in lambda/bind (unique typed parameters are not supported)")
            else:
                return xa_pure_id_chk_loop(tail(ps))
        else:
            raise RuntimeError("Malformed lambda/bind parameter specification")

# Validates `lambda`/`bind`/`mv-let` binder lists, allowing optional 2-elem `(var Type)` annotations while rejecting `!` unique types and malformed binders.
def xa_pure_id_chk(ps):
    _ok = xa_pure_id_chk_loop(ps)
    return ps

# Post-alias-expansion twin of the `!` check in `xa-pure-id-chk-loop` for `lambda`/`bind`/`mv-let` binders, so a binder
# typed through `(type UV (!vec i64))` is rejected at every optimization level (and on every target) with the same message.
def xa_chk_binder_uniq_loop(ps):
    if (pairp(ps) is None):
        return True
    elif (pairp(head(ps)) and pairp(tail(head(ps))) and al_truthy(xa_type_is_unique_p(nth(1, head(ps))))):
        raise RuntimeError("Type error: uniqueness annotation ! is not supported in lambda/bind (unique typed parameters are not supported)")
    else:
        return xa_chk_binder_uniq_loop(tail(ps))

# Post-alias-expansion check rejecting `(values ...)` annotations on `lambda`/`bind`/`mv-let` binders even under
# `--no-typecheck`.
def xa_chk_binder_not_values_loop(ps):
    if (pairp(ps) is None):
        return True
    elif (pairp(head(ps)) and pairp(tail(head(ps)))):
        _ok = xa_chk_not_values_type(nth(1, head(ps)))
        return xa_chk_binder_not_values_loop(tail(ps))
    else:
        return xa_chk_binder_not_values_loop(tail(ps))

# Post-alias-expansion validation for `lambda` headers: rejects `!` unique parameter or return annotations and
# `(values ...)` parameter annotations uniformly across optimization levels and `--no-typecheck`.
def xa_chk_lam_hdr_types(lh):
    ps = nth(0, lh)
    _uq = xa_chk_binder_uniq_loop(ps)
    _nv = xa_chk_binder_not_values_loop(ps)
    if (al_truthy(nth(2, lh)) and al_truthy(xa_lam_ret_has_uniq_p(nth(3, lh)))):
        raise RuntimeError("Type error: uniqueness annotation ! is not supported in lambda/bind")
    else:
        return True

# Entry point verifying that all user forms obey Alien's pure-functional syntax subset (`--pure`).
def xa_check_pure_syntax(forms):
    return xa_pure_syntax_loop(xa_pure_push_items(forms, None, True, None))

# Tests whether an ASCII byte is a valid leading character for a module name segment (`A-Z`, `a-z`, `_`).
def xa_mod_alpha_p(c):
    return (
        (al_bool((c >= 65)) and al_bool((c <= 90))) or
        ((al_bool((c >= 97)) and al_bool((c <= 122))) or al_equal(c, 95))
    )

# Tests whether an ASCII byte is valid after the first character of a module name segment (alphanumeric, `_`, `-`).
def xa_mod_rest_p(c):
    return al_or(
        xa_mod_alpha_p(c),
        lambda: ((al_bool((c >= 48)) and al_bool((c <= 57))) or al_equal(c, 45))
    )

# Tail-recursive character check over positions `1..n-1` of a single module name or alias segment.
def xa_mod_valid_seg_loop(s, i, n):
    if (i >= n):
        return True
    elif al_truthy(xa_mod_rest_p(al_at(s, i))):
        return xa_mod_valid_seg_loop(s, (i + 1), n)
    else:
        return None

# Validates a single module alias segment (1–64 chars, leading alpha/underscore, rest alphanumeric/`_`/`-`).
def xa_mod_valid_seg_p(s):
    return (
        (
            (
                (xa_mod_valid_seg_loop(s, 1, al_len(s)) if al_truthy(xa_mod_alpha_p(al_at(s, 0))) else None)
                if (al_len(s) <= 64)
                else None
            )
            if (al_len(s) >= 1)
            else None
        )
        if stringp(s)
        else None
    )

# Tail-recursive validator for dotted module names ensuring 1–8 non-empty valid segments separated by `.`.
def xa_mod_valid_name_loop(s, i, n, dotstart, seg_cnt):
    if (i >= n):
        return (al_bool((i > dotstart)) and al_bool((seg_cnt <= 8)))
    else:
        c = al_at(s, i)
        if al_equal(c, 46):
            if (al_equal(i, dotstart) or (seg_cnt >= 8)):
                return None
            else:
                return xa_mod_valid_name_loop(s, (i + 1), n, (i + 1), (seg_cnt + 1))
        elif al_equal(i, dotstart):
            if al_truthy(xa_mod_alpha_p(c)):
                return xa_mod_valid_name_loop(s, (i + 1), n, dotstart, seg_cnt)
            else:
                return None
        elif al_truthy(xa_mod_rest_p(c)):
            return xa_mod_valid_name_loop(s, (i + 1), n, dotstart, seg_cnt)
        else:
            return None

# Validates a module name string (1–64 chars, 1–8 dot-separated identifier segments).
def xa_mod_valid_name_p(s):
    return (
        (
            (xa_mod_valid_name_loop(s, 0, al_len(s), 0, 1) if (al_len(s) <= 64) else None)
            if (al_len(s) >= 1)
            else None
        )
        if stringp(s)
        else None
    )

# Tail-recursively locates the last `/` byte index in a symbol name (or `-1` if unqualified).
def xa_mod_last_slash(s, i, last):
    if (i >= al_len(s)):
        return last
    else:
        return xa_mod_last_slash(s, (i + 1), (i if al_equal(al_at(s, i), 47) else last))

# Fast-path scan checking whether top-level forms contain any `module` or `import` declarations.
def xa_mod_has_forms_p(forms):
    if (forms is None):
        return None
    else:
        f = head(forms)
        if (pairp(f) and symbolp(head(f))):
            hn = string_downcase(str(head(f)))
            if (al_equal(hn, "module") or al_equal(hn, "import")):
                return True
            else:
                return xa_mod_has_forms_p(tail(forms))
        else:
            return xa_mod_has_forms_p(tail(forms))

# Validates that a declared or exported identifier is a symbol without `/` and returns its lowercased name.
def xa_mod_check_no_slash_sym(sym_2, what):
    if (symbolp(sym_2) is None):
        raise RuntimeError(("Module error: expected identifier for " + what))
    else:
        s = str(sym_2)
        if (string_find(s, "/", 0) >= 0):
            raise RuntimeError(("Module error: identifier cannot contain '/': " + s))
        else:
            return string_downcase(s)

# Lowercase name of a `(trait (Name a) ...)` declaration inside a module, rejecting a hand-written `/`.
def xa_mod_trait_decl_name(f, mname):
    hdr = (nth(1, f) if pairp(tail(f)) else None)
    if (pairp(hdr) and symbolp(head(hdr))):
        return xa_mod_check_no_slash_sym(head(hdr), ("trait in module " + mname))
    else:
        raise RuntimeError(("Trait error: expected (trait (Name a) (method ((x a) ...) -> R) ...) in module " + mname))

# Recognizes a Wave-T11 default method entry of a trait body, `(def le ((x a) (y a)) -> bool ...)` (also
# spelled `defun`), whose member name is its second element and not its head. A trait method is always a
# member of the trait, so the private `def-` and `defun-local` heads are not default method entries and
# `xa-tr-chk-trait-entry` rejects a trait that uses one.
def xa_mod_trait_def_entry_p(m):
    return (
        (
            (
                (
                    (pairp(tail(m)) and (symbolp(nth(1, m)) and al_bool((not (nth(1, m) is None)))))
                    if al_truthy(xa_tr_trait_def_head_p(string_downcase(str(head(m)))))
                    else None
                )
                if (not (head(m) is None))
                else None
            )
            if symbolp(head(m))
            else None
        )
        if pairp(m)
        else None
    )

# Lowercase method names a module trait declares, each a member of the module callable as `m/<method>`; a
# default method contributes its own name (`le`), never the `def` head that introduces it, so a defaulted
# method is exported, kept private and imported exactly as a declared one is. The `:super` clause and its
# operand name no method and are skipped; a malformed method is left for the trait validator to report.
def xa_mod_trait_method_names(ms, mname, acc):
    if (pairp(ms) is None):
        return reverse(acc)
    elif al_truthy(xa_tr_super_kw_p(head(ms))):
        return xa_mod_trait_method_names((tail(tail(ms)) if pairp(tail(ms)) else None), mname, acc)
    else:
        m = head(ms)
        _pv = xa_tr_chk_trait_entry(m, ("in module " + mname))
        mh = (nth(1, m) if al_truthy(xa_mod_trait_def_entry_p(m)) else (head(m) if pairp(m) else None))
        return xa_mod_trait_method_names(tail(ms), mname, (
            cons(xa_mod_check_no_slash_sym(mh, ("trait method in module " + mname)), acc)
            if (symbolp(mh) and (not (mh is None)))
            else acc
        ))

# Registers a module trait and its methods in the module definition table, so they are qualified, exported,
# kept private and imported exactly as the module's functions and types are.
def xa_mod_add_trait_defs(names, defmap):
    if (names is None):
        return defmap
    else:
        return xa_mod_add_trait_defs(tail(names), xa_avl_put(head(names), True, defmap))

# Maps each trait a module declares to its method names, so `(export Ord)` exports the trait's methods with it.
def xa_mod_trait_exp_map(body, mname, acc):
    if (body is None):
        return acc
    else:
        f = head(body)
        if (pairp(f) and
            symbolp(head(f)) and
            al_equal(string_downcase(str(head(f))), "trait") and
            pairp(tail(f))):
            return xa_mod_trait_exp_map(tail(body), mname, xa_avl_put(
                xa_mod_trait_decl_name(f, mname),
                xa_mod_trait_method_names(tail(tail(f)), mname, None),
                acc
            ))
        else:
            return xa_mod_trait_exp_map(tail(body), mname, acc)

# Extends an export list with the methods of every exported trait: exporting a trait exports the interface it
# declares, while an unexported trait and its methods stay private to the module.
def xa_mod_add_trait_exports(exps, tmap, acc):
    if (exps is None):
        return reverse(acc)
    else:
        e = head(exps)
        hit = xa_avl_get(e, tmap)
        nacc = (cons(e, acc) if (hit is None) else xa_rev_prepend(tail(hit), cons(e, acc)))
        return xa_mod_add_trait_exports(tail(exps), tmap, nacc)

# Registers generated `<struct>-<field>` and `<struct>-with-<field>` names in a module's definition table, stopping
# at an improper tail so the field validator (not a car of a non-pair) reports a malformed field list.
def xa_mod_add_struct_defs(nstr, fields, defmap):
    if (not pairp(fields)):
        return defmap
    else:
        fnm = string_downcase(str(xa_mac_field_name(head(fields))))
        __th_1 = defmap
        __th_2 = xa_avl_put((nstr + ("-" + fnm)), True, __th_1)
        __th_3 = xa_avl_put((nstr + ("-with-" + fnm)), True, __th_2)
        return xa_mod_add_struct_defs(nstr, tail(fields), __th_3)

# Registers generated `<variant>-<field>` accessor names in a module's definition table, stopping at an improper
# tail so the post-expansion variant validator reports the malformed spec.
def xa_mod_add_data_var_defs(vname, fspecs, defmap):
    if (not pairp(fspecs)):
        return defmap
    else:
        fnm = string_downcase(str(xa_mac_field_name(head(fspecs))))
        return xa_mod_add_data_var_defs(vname, tail(fspecs), xa_avl_put((vname + ("-" + fnm)), True, defmap))

# Registers ADT variant constructors, `<variant>-p` predicates, field accessors, and nullary/ctor tags for a module
# (an improper variant list is left to the post-expansion `data` validator).
def xa_mod_add_data_vars(tname, vars, defmap, adtset, mname):
    if (not pairp(vars)):
        return cons(defmap, adtset)
    else:
        v = head(vars)
        vsym = (v if symbolp(v) else (head(v) if pairp(v) else None))
        vn = xa_mod_check_no_slash_sym(vsym, ("variant of " + tname))
        fspecs = (None if symbolp(v) else tail(v))
        d1 = xa_avl_put(vn, True, xa_avl_put((vn + "-p"), True, defmap))
        d2 = xa_mod_add_data_var_defs(vn, fspecs, d1)
        a1 = xa_avl_put(vn, (sym("nullary") if (fspecs is None) else sym("ctor")), adtset)
        return xa_mod_add_data_vars(tname, tail(vars), d2, a1, mname)

# Collects and validates bare symbol names from an `(export ...)` declaration inside a module.
def xa_mod_add_exports_loop(syms, mname, exps):
    if (syms is None):
        return exps
    else:
        nm = xa_mod_check_no_slash_sym(head(syms), ("export in module " + mname))
        return xa_mod_add_exports_loop(tail(syms), mname, cons(nm, exps))

# Prescans a module body to seed `typmap` with all declared struct, data, and type alias arities so single-field structs resolve forward type references.
def xa_mod_prescan_types(body, acc):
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
                hinfo = xa_parse_type_hdr(nth(1, f), "Type error")
                tn = nth(0, hinfo)
                return xa_mod_prescan_types(tail(body), xa_avl_put(tn, nth(1, hinfo), acc))
            else:
                return xa_mod_prescan_types(tail(body), acc)
        else:
            return xa_mod_prescan_types(tail(body), acc)

# Rejects a module-level `type`/`struct`/`data` name that is empty, starts with `!`, or is a builtin type name
# (`i64`, `str`, `t`, `any`, ...): flattening would rebind it to `<mod>/<name>` in every importer's annotations.
def xa_mod_chk_type_name(tname, mname):
    if (al_equal(al_len(tname), 0) or
        al_equal(al_at(tname, 0), 33) or
        al_truthy(xa_builtin_type_name_p(tname))):
        raise RuntimeError(("Module error: cannot define builtin type name " + (tname + (" in module " + mname))))
    else:
        return True

# Counts elements of a type-parameter list when every element is a symbol, returning -1 otherwise.
def xa_mod_sym_list_len(xs, acc):
    if (xs is None):
        return acc
    elif (pairp(xs) and symbolp(head(xs)) and (not (head(xs) is None)) and (not al_eq(head(xs), True))):
        return xa_mod_sym_list_len(tail(xs), (acc + 1))
    else:
        return -1

# Non-throwing parser for a type header (`Name` or `(Name T ...)`) returning `(name . arity)` or nil.
def xa_mod_try_type_hdr(hdr):
    if (symbolp(hdr) and (not (hdr is None)) and (not al_eq(hdr, True))):
        return cons(string_downcase(str(hdr)), 0)
    elif (pairp(hdr) and
        symbolp(head(hdr)) and
        (not (head(hdr) is None)) and
        (not al_eq(head(hdr), True))):
        n = xa_mod_sym_list_len(tail(hdr), 0)
        if (n >= 0):
            return cons(string_downcase(str(head(hdr))), n)
        else:
            return None
    else:
        return None

# Non-throwing prescan of declared struct/data/type arities in a module body for cross-module import hints.
def xa_mod_prescan_types_safe(body, acc):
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
                hi = xa_mod_try_type_hdr(nth(1, f))
                if (hi is None):
                    return xa_mod_prescan_types_safe(tail(body), acc)
                else:
                    return xa_mod_prescan_types_safe(tail(body), xa_avl_put(head(hi), tail(hi), acc))
            else:
                return xa_mod_prescan_types_safe(tail(body), acc)
        else:
            return xa_mod_prescan_types_safe(tail(body), acc)

# Collects raw exported symbol names from one `(export ...)` clause without throwing on malformed items.
def xa_mod_prescan_exp_syms(syms, acc):
    if (syms is None):
        return acc
    elif (pairp(syms) and symbolp(head(syms))):
        return xa_mod_prescan_exp_syms(tail(syms), xa_avl_put(string_downcase(str(head(syms))), True, acc))
    elif pairp(syms):
        return xa_mod_prescan_exp_syms(tail(syms), acc)
    else:
        return acc

# Walks a module body collecting all declared export names into an AVL set.
def xa_mod_prescan_mod_exports(body, acc):
    if (body is None):
        return acc
    else:
        f = head(body)
        if (pairp(f) and symbolp(head(f)) and al_equal(string_downcase(str(head(f))), "export")):
            return xa_mod_prescan_mod_exports(tail(body), xa_mod_prescan_exp_syms(tail(f), acc))
        else:
            return xa_mod_prescan_mod_exports(tail(body), acc)

# Restricts a module's prescanned type arity map to the type names listed in its `(export ...)` clauses.
def xa_mod_filter_exp_types(ks, typmap, expset, acc):
    if (ks is None):
        return acc
    else:
        k = head(ks)
        if (not (xa_sb_has_p(k, expset) is None)):
            return xa_mod_filter_exp_types(tail(ks), typmap, expset, xa_avl_put(k, tail(xa_avl_get(k, typmap)), acc))
        else:
            return xa_mod_filter_exp_types(tail(ks), typmap, expset, acc)

# Pre-indexes every module's exported type names/arities so sibling `(import ...)` forms disambiguate 1-field structs.
def xa_mod_prescan_mod_exptyps(forms, acc):
    if (forms is None):
        return acc
    else:
        f = head(forms)
        if (pairp(f) and
            symbolp(head(f)) and
            al_equal(string_downcase(str(head(f))), "module") and
            pairp(tail(f)) and
            symbolp(nth(1, f)) and
            al_truthy(xa_proper_list_p(f))):
            mname = string_downcase(str(nth(1, f)))
            if (al_truthy(xa_mod_valid_name_p(mname)) and (xa_avl_get(mname, acc) is None)):
                body = tail(tail(f))
                typs = xa_mod_prescan_types_safe(body, None)
                exps = xa_mod_prescan_mod_exports(body, None)
                exptyps = xa_mod_filter_exp_types(xa_avl_keys_stk([typs], None), typs, exps, None)
                return xa_mod_prescan_mod_exptyps(tail(forms), xa_avl_put(mname, exptyps, acc))
            else:
                return xa_mod_prescan_mod_exptyps(tail(forms), acc)
        else:
            return xa_mod_prescan_mod_exptyps(tail(forms), acc)

# Non-throwing option scan for `(import mod ...)` returning `(has-as has-only onlyset)` for field-type hints.
def xa_mod_scan_imp_opts(opts, hasas, hasonly, onlyset):
    if (pairp(opts) is None):
        return [hasas, hasonly, onlyset]
    else:
        kw = head(opts)
        if (not symbolp(kw)):
            return [True, None, None]
        else:
            ks = string_downcase(str(kw))
            if al_equal(ks, ":as"):
                if pairp(tail(opts)):
                    return xa_mod_scan_imp_opts(tail(tail(opts)), True, hasonly, onlyset)
                else:
                    return [True, None, None]
            elif al_equal(ks, ":only"):
                if (pairp(tail(opts)) and al_truthy(xa_proper_list_p(nth(1, opts)))):
                    return xa_mod_scan_imp_opts(tail(tail(opts)), hasas, True, xa_mod_prescan_exp_syms(nth(1, opts), onlyset))
                else:
                    return [True, None, None]
            else:
                return [True, None, None]

# Copies exported type declarations from an unqualified imported module (optionally filtered by `:only`) into `stbl`.
def xa_mod_put_imp_tdecls(ks, typmap, hasonly, onlyset, stbl):
    if (ks is None):
        return stbl
    else:
        k = head(ks)
        if (al_truthy(hasonly) and (xa_sb_has_p(k, onlyset) is None)):
            return xa_mod_put_imp_tdecls(tail(ks), typmap, hasonly, onlyset, stbl)
        else:
            ar = tail(xa_avl_get(k, typmap))
            return xa_mod_put_imp_tdecls(tail(ks), typmap, hasonly, onlyset, xa_avl_put(("__typ_decl:" + k), [True, ar, None], stbl))

# Updates a module body's field-type declaration table when an unqualified `(import mod ...)` brings types in scope.
def xa_mod_scan_imp_decls(impform, mod_exptyps, decls):
    if (al_truthy(xa_proper_list_p(impform)) and pairp(tail(impform)) and symbolp(nth(1, impform))):
        tname = string_downcase(str(nth(1, impform)))
        mhit = xa_avl_get(tname, mod_exptyps)
        if (mhit is None):
            return decls
        else:
            opts = xa_mod_scan_imp_opts(tail(tail(impform)), None, None, None)
            hasas = nth(0, opts)
            hasonly = nth(1, opts)
            onlyset = nth(2, opts)
            exptyps = tail(mhit)
            if al_truthy(hasas):
                return decls
            else:
                return xa_mod_put_imp_tdecls(xa_avl_keys_stk([exptyps], None), exptyps, hasonly, onlyset, decls)
    else:
        return decls

# Scans a `module` body to collect exports, local defs, type arities, and ADT constructors while forbidding
# nested modules.
def xa_mod_scan_body(body, mname, exps, defmap, typmap, adtset, field_decls, mod_exptyps):
    if (body is None):
        return [reverse(exps), defmap, typmap, adtset]
    else:
        f = head(body)
        if (pairp(f) and symbolp(head(f))):
            hn = string_downcase(str(head(f)))
            if al_equal(hn, "module"):
                raise RuntimeError("Module error: nested modules are not allowed")
            elif al_equal(hn, "import"):
                return xa_mod_scan_body(tail(body), mname, exps, defmap, typmap, adtset, xa_mod_scan_imp_decls(f, mod_exptyps, field_decls), mod_exptyps)
            elif al_equal(hn, "export"):
                if (xa_proper_list_p(f) is None):
                    raise RuntimeError(("Module error: invalid export form in module " + mname))
                else:
                    return xa_mod_scan_body(tail(body), mname, xa_mod_add_exports_loop(tail(f), mname, exps), defmap, typmap, adtset, field_decls, mod_exptyps)
            elif (al_equal(hn, "def") or
                al_equal(hn, "def-") or
                al_equal(hn, "defun") or
                al_equal(hn, "defun-local")):
                hdr = nth(1, f)
                nm = (
                    (
                        lambda hi:
                            xa_mod_check_no_slash_sym(head(hdr), (hn + " in module " + mname))
                    )(xa_parse_fn_hdr(hdr, "Function error"))
                    if pairp(hdr)
                    else xa_mod_check_no_slash_sym(hdr, (hn + " in module " + mname))
                )
                return xa_mod_scan_body(tail(body), mname, exps, xa_avl_put(nm, True, defmap), typmap, adtset, field_decls, mod_exptyps)
            elif al_equal(hn, "defmacro"):
                nm = xa_mod_check_no_slash_sym(nth(1, f), (hn + " in module " + mname))
                return xa_mod_scan_body(tail(body), mname, exps, xa_avl_put(nm, True, defmap), typmap, adtset, field_decls, mod_exptyps)
            elif (al_equal(hn, "struct") or al_equal(hn, "defstruct")):
                if (pairp(tail(f)) is None):
                    raise RuntimeError(("Module error: invalid struct in module " + mname))
                else:
                    hinfo = xa_parse_type_hdr(nth(1, f), "Struct error")
                    sname = nth(0, hinfo)
                    _chk = (
                        raise_err(("Module error: struct name cannot contain '/': " + sname))
                        if (string_find(sname, "/", 0) >= 0)
                        else True
                    )
                    _bchk = xa_mod_chk_type_name(sname, mname)
                    _pchk = (True if al_truthy(xa_proper_list_p(f)) else raise_err("Struct error: malformed struct form"))
                    mp = xa_split_mod_prefix(sname)
                    tpset = xa_str_list_to_avl(nth(2, hinfo), None)
                    stbl = xa_mod_put_tdecls(xa_avl_keys_stk([typmap], None), typmap, field_decls)
                    fields = xa_mac_struct_fields_in_with(f, stbl, tpset)
                    d0 = xa_avl_put(
                        sname,
                        True,
                        xa_avl_put(("make-" + sname), True, xa_avl_put((sname + "-p"), True, defmap))
                    )
                    d1 = xa_mod_add_struct_defs(sname, fields, d0)
                    return xa_mod_scan_body(tail(body), mname, exps, d1, xa_avl_put(sname, nth(1, hinfo), typmap), adtset, field_decls, mod_exptyps)
            elif al_equal(hn, "data"):
                if (pairp(tail(f)) is None):
                    raise RuntimeError(("Module error: invalid data type in module " + mname))
                else:
                    hinfo = xa_parse_type_hdr(nth(1, f), "Data error")
                    tname = nth(0, hinfo)
                    _chk = (
                        raise_err(("Module error: data name cannot contain '/': " + tname))
                        if (string_find(tname, "/", 0) >= 0)
                        else True
                    )
                    _bchk = xa_mod_chk_type_name(tname, mname)
                    d0 = xa_avl_put(tname, True, xa_avl_put((tname + "-p"), True, defmap))
                    res = xa_mod_add_data_vars(tname, tail(tail(f)), d0, adtset, mname)
                    return xa_mod_scan_body(tail(body), mname, exps, head(res), xa_avl_put(tname, nth(1, hinfo), typmap), tail(res), field_decls, mod_exptyps)
            elif al_equal(hn, "type"):
                if ((xa_proper_list_p(f) is None) or (not al_equal(xa_list_len(f), 3))):
                    raise RuntimeError("Type error: expected (type Name Target)")
                else:
                    hinfo = xa_parse_type_hdr(nth(1, f), "Type error")
                    tname = nth(0, hinfo)
                    _chk = (
                        raise_err(("Module error: type alias name cannot contain '/': " + tname))
                        if (string_find(tname, "/", 0) >= 0)
                        else True
                    )
                    _bchk = xa_mod_chk_type_name(tname, mname)
                    return xa_mod_scan_body(tail(body), mname, exps, xa_avl_put(tname, True, defmap), xa_avl_put(tname, nth(1, hinfo), typmap), adtset, field_decls, mod_exptyps)
            elif al_equal(hn, "trait"):
                return xa_mod_scan_body(tail(body), mname, exps, xa_mod_add_trait_defs(cons(xa_mod_trait_decl_name(f, mname), xa_mod_trait_method_names(tail(tail(f)), mname, None)), defmap), typmap, adtset, field_decls, mod_exptyps)
            else:
                return xa_mod_scan_body(tail(body), mname, exps, defmap, typmap, adtset, field_decls, mod_exptyps)
        else:
            return xa_mod_scan_body(tail(body), mname, exps, defmap, typmap, adtset, field_decls, mod_exptyps)

# Verifies every symbol listed in `(export ...)` is actually defined in the module and builds its export AVL set.
def xa_mod_verify_exports(exps, defmap, mname, acc):
    if (exps is None):
        return acc
    else:
        e = head(exps)
        if (xa_sb_has_p(e, defmap) is None):
            raise RuntimeError(("Module error: exported symbol " + (e + (" is not defined in module " + mname))))
        else:
            return xa_mod_verify_exports(tail(exps), defmap, mname, xa_avl_put(e, True, acc))

# Collects the set of `defmacro` names defined inside a module body for import-clash and hygiene checks.
def xa_mod_macro_names(body, acc):
    if (body is None):
        return acc
    else:
        f = head(body)
        if (pairp(f) and
            symbolp(head(f)) and
            al_equal(string_downcase(str(head(f))), "defmacro") and
            pairp(tail(f)) and
            symbolp(nth(1, f))):
            return xa_mod_macro_names(tail(body), xa_avl_put(string_downcase(str(nth(1, f))), True, acc))
        else:
            return xa_mod_macro_names(tail(body), acc)

# Pass 1 of module expansion: registers all module interfaces (exports/defs/types/ADTs/macros) and top-level symbols.
def xa_mod_collect_loop(forms, modmap, topdefs, toptypes, topadt, global_decls, mod_exptyps):
    if (forms is None):
        return [modmap, topdefs, toptypes, topadt]
    else:
        f = head(forms)
        if (pairp(f) and symbolp(head(f))):
            hn = string_downcase(str(head(f)))
            if al_equal(hn, "module"):
                if ((xa_proper_list_p(f) is None) or (pairp(tail(f)) is None) or (symbolp(nth(1, f)) is None)):
                    raise RuntimeError("Module error: expected (module name ...)")
                else:
                    mname = string_downcase(str(nth(1, f)))
                    if (xa_mod_valid_name_p(mname) is None):
                        raise RuntimeError(("Module error: invalid module name " + str(nth(1, f))))
                    elif (not (xa_sb_has_p(mname, modmap) is None)):
                        raise RuntimeError(("Module error: duplicate module " + mname))
                    else:
                        pretyps = xa_mod_prescan_types(tail(tail(f)), None)
                        sc = xa_mod_scan_body(tail(tail(f)), mname, None, None, pretyps, None, global_decls, mod_exptyps)
                        exps = xa_mod_add_trait_exports(nth(0, sc), xa_mod_trait_exp_map(tail(tail(f)), mname, None), None)
                        defmap = nth(1, sc)
                        typmap = nth(2, sc)
                        adtset = nth(3, sc)
                        expmap = xa_mod_verify_exports(exps, defmap, mname, None)
                        mrec = [expmap, defmap, typmap, adtset, xa_mod_macro_names(tail(tail(f)), None)]
                        return xa_mod_collect_loop(tail(forms), xa_avl_put(mname, mrec, modmap), topdefs, toptypes, topadt, global_decls, mod_exptyps)
            elif (al_equal(hn, "def") or
                al_equal(hn, "def-") or
                al_equal(hn, "defun") or
                al_equal(hn, "defun-local")):
                hdr = nth(1, f)
                nm = (
                    (lambda hi: xa_mod_check_no_slash_sym(head(hdr), hn))(xa_parse_fn_hdr(hdr, "Function error"))
                    if pairp(hdr)
                    else xa_mod_check_no_slash_sym(hdr, hn)
                )
                return xa_mod_collect_loop(tail(forms), modmap, xa_avl_put(nm, True, topdefs), toptypes, topadt, global_decls, mod_exptyps)
            elif al_equal(hn, "defmacro"):
                nm = xa_mod_check_no_slash_sym(nth(1, f), hn)
                return xa_mod_collect_loop(tail(forms), modmap, xa_avl_put(nm, True, topdefs), toptypes, topadt, global_decls, mod_exptyps)
            elif (al_equal(hn, "struct") or al_equal(hn, "defstruct")):
                hinfo = xa_parse_type_hdr(nth(1, f), "Struct error")
                sname = nth(0, hinfo)
                _chk = (
                    raise_err(("Module error: identifier cannot contain '/': " + sname))
                    if (string_find(sname, "/", 0) >= 0)
                    else True
                )
                return xa_mod_collect_loop(tail(forms), modmap, topdefs, xa_avl_put(sname, nth(1, hinfo), toptypes), topadt, global_decls, mod_exptyps)
            elif al_equal(hn, "data"):
                hinfo = xa_parse_type_hdr(nth(1, f), "Data error")
                tname = nth(0, hinfo)
                _chk = (
                    raise_err(("Module error: identifier cannot contain '/': " + tname))
                    if (string_find(tname, "/", 0) >= 0)
                    else True
                )
                res = xa_mod_add_data_vars(tname, tail(tail(f)), topdefs, topadt, "")
                return xa_mod_collect_loop(tail(forms), modmap, head(res), xa_avl_put(tname, nth(1, hinfo), toptypes), tail(res), global_decls, mod_exptyps)
            elif al_equal(hn, "type"):
                if ((xa_proper_list_p(f) is None) or (not al_equal(xa_list_len(f), 3))):
                    raise RuntimeError("Type error: expected (type Name Target)")
                else:
                    hinfo = xa_parse_type_hdr(nth(1, f), "Type error")
                    tname = nth(0, hinfo)
                    _chk = (
                        raise_err(("Module error: identifier cannot contain '/': " + tname))
                        if (string_find(tname, "/", 0) >= 0)
                        else True
                    )
                    return xa_mod_collect_loop(tail(forms), modmap, topdefs, xa_avl_put(tname, nth(1, hinfo), toptypes), topadt, global_decls, mod_exptyps)
            else:
                return xa_mod_collect_loop(tail(forms), modmap, topdefs, toptypes, topadt, global_decls, mod_exptyps)
        else:
            return xa_mod_collect_loop(tail(forms), modmap, topdefs, toptypes, topadt, global_decls, mod_exptyps)

# Validates an `:only (...)` import list against the target module's export table.
def xa_mod_parse_only_list(syms, tname, expmap, onlyset):
    if (syms is None):
        return onlyset
    else:
        s = xa_mod_check_no_slash_sym(head(syms), (":only import of " + tname))
        if (xa_sb_has_p(s, expmap) is None):
            raise RuntimeError(("Module error: symbol " + (s + (" is not exported by module " + tname))))
        else:
            return xa_mod_parse_only_list(tail(syms), tname, expmap, xa_avl_put(s, True, onlyset))

# Parses `:as <alias>` and `:only (...)` clauses on an `(import ...)` declaration, rejecting duplicates or
# unknown options.
def xa_mod_parse_imp_opts(opts, tname, expmap, alias, onlyset, hasonly):
    if (opts is None):
        return [alias, onlyset, hasonly]
    else:
        kw = head(opts)
        if (symbolp(kw) is None):
            raise RuntimeError(("Module error: invalid import option in import of " + tname))
        else:
            ks = string_downcase(str(kw))
            if al_equal(ks, ":as"):
                if (not (alias is None)):
                    raise RuntimeError(("Module error: duplicate :as option in import of " + tname))
                elif ((pairp(tail(opts)) is None) or (symbolp(nth(1, opts)) is None)):
                    raise RuntimeError(("Module error: invalid :as option in import of " + tname))
                else:
                    al = string_downcase(str(nth(1, opts)))
                    if (xa_mod_valid_seg_p(al) is None):
                        raise RuntimeError(("Module error: invalid import alias " + str(nth(1, opts))))
                    else:
                        return xa_mod_parse_imp_opts(tail(tail(opts)), tname, expmap, al, onlyset, hasonly)
            elif al_equal(ks, ":only"):
                if (al_truthy(hasonly) or (pairp(tail(opts)) is None) or (xa_proper_list_p(nth(1, opts)) is None)):
                    raise RuntimeError(("Module error: invalid :only option in import of " + tname))
                else:
                    os = xa_mod_parse_only_list(nth(1, opts), tname, expmap, None)
                    return xa_mod_parse_imp_opts(tail(tail(opts)), tname, expmap, alias, os, True)
            else:
                raise RuntimeError(("Module error: unknown import option " + ks))

# Binds unqualified imported names, rejecting conflicts with module-local or top-level definitions (deferred in
# isolated Phase-1 XIF discovery where an unknown sibling type may still be provisional), imported macros, or
# other imports.
def xa_mod_bind_unqual_keys(keys, tname, curmod, localdefs, unqual, macset, partial):
    if (keys is None):
        return unqual
    else:
        k = head(keys)
        if ((partial is None) and (not (curmod is None)) and (not (xa_sb_has_p(k, localdefs) is None))):
            raise RuntimeError(("Module error: ambiguous import of " + (k + (" conflicts with local definition in " + curmod))))
        else:
            _mclash = (True if ((not (partial is None)) or (not (curmod is None)) or (xa_sb_has_p(k, localdefs) is None)) else (raise_err(("Module error: local definition of " + (k + (" conflicts with imported macro " + (tname + ("/" + k)))))) if (not (xa_sb_has_p(k, macset) is None)) else raise_err(("Module error: top-level definition of " + (k + (" conflicts with imported " + (tname + ("/" + k))))))))
            prev = xa_avl_get(k, unqual)
            nq = (tname + ("/" + k))
            if ((not (prev is None)) and (not al_equal(tail(tail(prev)), nq))):
                raise RuntimeError(("Module error: ambiguous unqualified import of " + (k + (" from " + (head(tail(prev)) + (" and " + tname))))))
            else:
                return xa_mod_bind_unqual_keys(tail(keys), tname, curmod, localdefs, xa_avl_put(k, cons(tname, nq), unqual), macset, partial)

# Copies all keys from an AVL set `ks` into `dst` (used to union repeated `:as` `:only` import sets).
def xa_mod_avl_union(ks, dst):
    if (ks is None):
        return dst
    else:
        return xa_mod_avl_union(tail(ks), xa_avl_put(head(ks), True, dst))

# Parses `:as <alias>` and `:only (...)` options on a deferred Phase-1 sibling `(import ...)` without validating export membership yet.
def xa_mod_parse_deferred_imp_opts(opts, tname, alias, hasonly):
    if (opts is None):
        return alias
    else:
        kw = head(opts)
        if (symbolp(kw) is None):
            raise RuntimeError(("Module error: invalid import option in import of " + tname))
        else:
            ks = string_downcase(str(kw))
            if al_equal(ks, ":as"):
                if (not (alias is None)):
                    raise RuntimeError(("Module error: duplicate :as option in import of " + tname))
                elif ((pairp(tail(opts)) is None) or (symbolp(nth(1, opts)) is None)):
                    raise RuntimeError(("Module error: invalid :as option in import of " + tname))
                else:
                    al = string_downcase(str(nth(1, opts)))
                    if (xa_mod_valid_seg_p(al) is None):
                        raise RuntimeError(("Module error: invalid import alias " + str(nth(1, opts))))
                    else:
                        return xa_mod_parse_deferred_imp_opts(tail(tail(opts)), tname, al, hasonly)
            elif al_equal(ks, ":only"):
                if (al_truthy(hasonly) or (pairp(tail(opts)) is None) or (xa_proper_list_p(nth(1, opts)) is None)):
                    raise RuntimeError(("Module error: invalid :only option in import of " + tname))
                else:
                    return xa_mod_parse_deferred_imp_opts(tail(tail(opts)), tname, alias, True)
            else:
                raise RuntimeError(("Module error: unknown import option " + ks))

# Processes one `(import mod [:as alias] [:only ...])` form, validating module existence and updating
# alias/unqualified maps.
def xa_mod_process_import(impform, curmod, localdefs, unqual, aliases, modmap, partial):
    if ((xa_proper_list_p(impform) is None) or
        (pairp(tail(impform)) is None) or
        (symbolp(nth(1, impform)) is None)):
        raise RuntimeError("Module error: invalid import declaration")
    else:
        tname = string_downcase(str(nth(1, impform)))
        if (xa_mod_valid_name_p(tname) is None):
            raise RuntimeError(("Module error: invalid module name " + str(nth(1, impform))))
        elif ((not (curmod is None)) and al_equal(tname, curmod)):
            raise RuntimeError(("Module error: module cannot import itself: " + curmod))
        else:
            mhit = xa_avl_get(tname, modmap)
            if (mhit is None):
                if (partial is None):
                    raise RuntimeError(("Module error: unknown module " + tname))
                else:
                    alias = xa_mod_parse_deferred_imp_opts(tail(tail(impform)), tname, None, None)
                    apfx = (tname if (alias is None) else alias)
                    aprev = xa_avl_get(apfx, aliases)
                    if ((not (aprev is None)) and (not al_equal(head(tail(aprev)), tname))):
                        raise RuntimeError(("Module error: duplicate import alias " + apfx))
                    else:
                        return cons(unqual, xa_avl_put(apfx, [tname, None, None, True], aliases))
            else:
                mrec = tail(mhit)
                expmap = nth(0, mrec)
                opts = xa_mod_parse_imp_opts(tail(tail(impform)), tname, expmap, None, None, None)
                alias = nth(0, opts)
                onlyset = nth(1, opts)
                hasonly = nth(2, opts)
                allowed = (onlyset if al_truthy(hasonly) else expmap)
                qallowed = (expmap if (alias is None) else allowed)
                apfx = (tname if (alias is None) else alias)
                aprev = xa_avl_get(apfx, aliases)
                if ((not (aprev is None)) and (not al_equal(head(tail(aprev)), tname))):
                    raise RuntimeError(("Module error: duplicate import alias " + apfx))
                else:
                    mqallowed = (
                        qallowed
                        if (aprev is None)
                        else xa_mod_avl_union(xa_avl_keys_stk([nth(1, tail(aprev))], None), qallowed)
                    )
                    naliases = xa_avl_put(apfx, [tname, mqallowed, expmap], aliases)
                    if (alias is None):
                        keys = xa_avl_keys_stk([allowed], None)
                        nunqual = xa_mod_bind_unqual_keys(keys, tname, curmod, localdefs, unqual, nth(4, mrec), partial)
                        return cons(nunqual, naliases)
                    else:
                        return cons(unqual, naliases)

# Tests whether a module exports a declared `struct` or `data` type of the given name.
def xa_mod_is_exported_type_p(tmod, nm, modmap):
    mhit = xa_avl_get(tmod, modmap)
    if (mhit is None):
        return None
    else:
        mrec = tail(mhit)
        return (
            al_bool((not (xa_sb_has_p(nm, nth(0, mrec)) is None))) and
            al_bool((not (xa_sb_has_p(nm, nth(2, mrec)) is None)))
        )

# Looks up the generic type-parameter arity of an exported type in another module, or nil if not exported.
def xa_mod_exported_type_arity(tmod, nm, modmap):
    mhit = xa_avl_get(tmod, modmap)
    if (mhit is None):
        return None
    else:
        mrec = tail(mhit)
        if (xa_sb_has_p(nm, nth(0, mrec)) is None):
            return None
        else:
            thit = xa_avl_get(nm, nth(2, mrec))
            if (thit is None):
                return None
            else:
                return tail(thit)

# Tests whether a name is recorded as a nullary ADT variant constructor in an `adtset` table.
def xa_mod_is_nullary_adt_p(nm, adtset):
    hit = xa_avl_get(nm, adtset)
    return (al_bool((not (hit is None))) and al_eq(tail(hit), sym("nullary")))

# Checks whether an unqualified name resolves to a local or imported nullary ADT variant (rather than a
# pattern variable).
def xa_mod_is_adt_ctor_p(nm, unqual, env):
    curmod = nth(0, env)
    adtset = nth(3, env)
    modmap = nth(6, env)
    if ((not (curmod is None)) and al_truthy(xa_mod_is_nullary_adt_p(nm, adtset))):
        return True
    else:
        uhit = xa_avl_get(nm, unqual)
        if (uhit is None):
            return None
        else:
            tmod = head(tail(uhit))
            mhit = xa_avl_get(tmod, modmap)
            if (mhit is None):
                return None
            else:
                mrec = tail(mhit)
                return (
                    xa_mod_is_nullary_adt_p(nm, nth(3, mrec))
                    if (not (xa_sb_has_p(nm, nth(0, mrec)) is None))
                    else None
                )

# Resolves and qualifies a symbol reference (value or type) against lexical scope, aliases, local defs, and imports.
def xa_mod_rw_sym(s, lex, istype, env):
    if (symbolp(s) is None):
        return s
    else:
        nm = string_downcase(str(s))
        if (al_equal(nm, "/") or al_equal(nm, "fx/") or al_equal(nm, "f64/")):
            return s
        elif ((istype is None) and (not (xa_sb_has_p(nm, lex) is None))):
            return s
        elif (al_truthy(istype) and (not (xa_sb_has_p(nm, lex) is None))):
            return s
        else:
            curmod = nth(0, env)
            defmap = nth(1, env)
            typmap = nth(2, env)
            unqual = nth(4, env)
            aliases = nth(5, env)
            modmap = nth(6, env)
            sl = xa_mod_last_slash(nm, 0, -1)
            if (sl >= 0):
                pfx = al_sub(nm, 0, sl)
                mem = al_sub(nm, (sl + 1), al_len(nm))
                if (al_equal(al_len(pfx), 0) or al_equal(al_len(mem), 0)):
                    raise RuntimeError(("Module error: invalid qualified symbol " + nm))
                else:
                    ahit = xa_avl_get(pfx, aliases)
                    if (ahit is None):
                        mhit = xa_avl_get(pfx, modmap)
                        if (mhit is None):
                            raise RuntimeError(("Module error: undefined alias " + (pfx + (" in " + nm))))
                        elif (xa_sb_has_p(mem, nth(0, tail(mhit))) is None):
                            raise RuntimeError(("Module error: symbol " + (mem + (" is not exported by module " + pfx))))
                        else:
                            raise RuntimeError(("Module error: module " + (pfx + (" is not imported for " + nm))))
                    else:
                        rec = tail(ahit)
                        tm = nth(0, rec)
                        if (pairp(tail(tail(tail(rec)))) and al_truthy(nth(3, rec))):
                            return string_to_symbol((tm + ("/" + mem)))
                        elif (xa_sb_has_p(mem, nth(2, rec)) is None):
                            raise RuntimeError(("Module error: symbol " + (mem + (" is not exported by module " + tm))))
                        elif (xa_sb_has_p(mem, nth(1, rec)) is None):
                            raise RuntimeError(("Module error: symbol " + (mem + (" is not imported from module " + tm))))
                        else:
                            return string_to_symbol((tm + ("/" + mem)))
            elif al_truthy(istype):
                if ((not (curmod is None)) and (not (xa_sb_has_p(nm, typmap) is None))):
                    return string_to_symbol((curmod + ("/" + nm)))
                else:
                    uhit = xa_avl_get(nm, unqual)
                    if ((not (uhit is None)) and al_truthy(xa_mod_is_exported_type_p(head(tail(uhit)), nm, modmap))):
                        return string_to_symbol(tail(tail(uhit)))
                    else:
                        return s
            elif ((not (curmod is None)) and (not (xa_sb_has_p(nm, defmap) is None))):
                return string_to_symbol((curmod + ("/" + nm)))
            else:
                uhit = xa_avl_get(nm, unqual)
                if (not (uhit is None)):
                    return string_to_symbol(tail(tail(uhit)))
                else:
                    return s

# Explicit-stack helper qualifying all sub-expressions inside a compound type annotation during module rewriting.
def xa_mod_rw_type_list(xs, tpset, env, kstk):
    if (xs is None):
        return xa_mod_rw_type_cont(None, tpset, env, kstk)
    else:
        return xa_mod_rw_type_eval(head(xs), tpset, env, cons([0, None, tail(xs)], kstk))

# Qualifies user-defined type names inside a type expression while preserving `!T` unique annotations and
# type parameters.
def xa_mod_rw_type_eval(texpr, tpset, env, kstk):
    if symbolp(texpr):
        s = str(texpr)
        if ((al_len(s) > 0) and al_equal(al_at(s, 0), 33)):
            return xa_mod_rw_type_cont(texpr, tpset, env, kstk)
        else:
            return xa_mod_rw_type_cont(xa_mod_rw_sym(texpr, tpset, True, env), tpset, env, kstk)
    elif (pairp(texpr) and al_truthy(xa_proper_list_p(texpr))):
        return xa_mod_rw_type_list(texpr, tpset, env, kstk)
    else:
        return xa_mod_rw_type_cont(texpr, tpset, env, kstk)

# Continuation step of `xa-mod-rw-type-eval` rebuilding rewritten compound type lists.
def xa_mod_rw_type_cont(val, tpset, env, kstk):
    if (kstk is None):
        return val
    else:
        fr = head(kstk)
        rem = tail(kstk)
        ndone = cons(val, nth(1, fr))
        todo = nth(2, fr)
        if (todo is None):
            return xa_mod_rw_type_cont(reverse(ndone), tpset, env, rem)
        else:
            return xa_mod_rw_type_eval(head(todo), tpset, env, cons([0, ndone, tail(todo)], rem))

# Entry point qualifying module-scoped type references in a surface type annotation.
def xa_mod_rw_type(texpr, tpset, env):
    return xa_mod_rw_type_eval(texpr, tpset, env, None)

# Explicit-stack pattern rewriter qualifying struct/ADT heads and nullary variants while collecting bound
# pattern variables (a bare top-level `else` head binds nothing; a nested `else` is a variable).
def xa_mod_pat_eval(pat, headp, env, pvars, kstk):
    if ((pat is None) or al_eq(pat, True) or numberp(pat) or stringp(pat)):
        return xa_mod_pat_cont(pat, pvars, env, kstk)
    elif symbolp(pat):
        sn = string_downcase(str(pat))
        if (al_equal(sn, "_") or
            al_equal(sn, "nil") or
            al_equal(sn, "t") or
            (al_equal(sn, "else") and (kstk is None))):
            return xa_mod_pat_cont(pat, pvars, env, kstk)
        elif al_truthy(headp):
            return xa_mod_pat_cont(xa_mod_rw_sym(pat, None, None, env), pvars, env, kstk)
        elif ((xa_mod_last_slash(sn, 0, -1) >= 0) or al_truthy(xa_mod_is_adt_ctor_p(sn, nth(4, env), env))):
            return xa_mod_pat_cont(xa_mod_rw_sym(pat, None, None, env), pvars, env, kstk)
        elif ((xa_mod_is_nullary_adt_p(sn, nth(3, env)) is None) and
            (xa_avl_get(sn, nth(4, env)) is None) and
            al_truthy(xa_mod_is_nullary_adt_p(sn, xa_nth_safe(13, env)))):
            return xa_mod_pat_cont(pat, pvars, env, kstk)
        else:
            return xa_mod_pat_cont(pat, xa_avl_put(sn, True, pvars), env, kstk)
    elif (pairp(pat) is None):
        return xa_mod_pat_cont(pat, pvars, env, kstk)
    else:
        hd = head(pat)
        if (symbolp(hd) is None):
            return xa_mod_pat_cont(pat, pvars, env, kstk)
        else:
            hn = string_downcase(str(hd))
            if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                return xa_mod_pat_cont(pat, pvars, env, kstk)
            elif (xa_proper_list_p(tail(pat)) is None):
                raise RuntimeError(("match: invalid or pattern" if al_equal(hn, "or") else "match: invalid pattern list"))
            else:
                nhd = (
                    hd
                    if (al_equal(hn, "cons") or al_equal(hn, "vec") or al_equal(hn, "list") or al_equal(hn, "or"))
                    else xa_mod_rw_sym(hd, None, None, env)
                )
                return xa_mod_pat_list(tail(pat), env, pvars, cons([0, [nhd]], kstk))

# Explicit-stack helper rewriting subpattern lists inside compound `match` patterns during module expansion.
def xa_mod_pat_list(xs, env, pvars, kstk):
    if (xs is None):
        return xa_mod_pat_cont(None, pvars, env, kstk)
    else:
        return xa_mod_pat_eval(head(xs), None, env, pvars, cons([1, None, tail(xs)], kstk))

# Continuation step of `xa-mod-pat-eval` reconstructing rewritten patterns and threading collected pattern variables.
def xa_mod_pat_cont(val, pvars, env, kstk):
    if (kstk is None):
        return cons(val, pvars)
    else:
        fr = head(kstk)
        rem = tail(kstk)
        if al_equal(head(fr), 0):
            return xa_mod_pat_cont(xa_append_fast(nth(1, fr), val), pvars, env, rem)
        else:
            ndone = cons(val, nth(1, fr))
            todo = nth(2, fr)
            if (todo is None):
                return xa_mod_pat_cont(reverse(ndone), pvars, env, rem)
            else:
                return xa_mod_pat_eval(head(todo), None, env, pvars, cons([1, ndone, tail(todo)], rem))

# Qualifies the type annotation on a typed `let` binder `((x T) init)` while leaving the bound variable name bare; a
# malformed binder (no type, extra elements, or a dotted tail) keeps its shape so `xa-mac-rw-bnd-type-in` rejects it.
def xa_mod_rw_bnd_pair(b, lex, tpset, env):
    if pairp(b):
        lhs = head(b)
        if (pairp(lhs) and pairp(tail(lhs))):
            tps = (xa_nth_safe(11, env) if (tpset is None) else tpset)
            return cons(head(lhs), cons(xa_mod_rw_type(nth(1, lhs), tps, env), tail(tail(lhs))))
        else:
            return lhs
    else:
        return b

# Explicit-stack helper rewriting a list of module expressions under the same lexical scope.
def xa_mod_rw_expr_list(xs, lex, env, kstk):
    if (xs is None):
        return xa_mod_rw_expr_cont(None, lex, env, kstk)
    else:
        return xa_mod_rw_expr_eval(head(xs), lex, env, cons([0, None, tail(xs), lex], kstk))

# Extends a module-rewriting lexical scope AVL set with all variables bound by a `let`/`let*` binding list.
def xa_mod_lex_add_bnds(bnds, set_2):
    if (bnds is None):
        return set_2
    else:
        b = head(bnds)
        nm = (string_downcase(str(xa_mac_bnd_var(b))) if pairp(b) else string_downcase(str(b)))
        return xa_mod_lex_add_bnds(tail(bnds), xa_avl_put(nm, True, set_2))

# Tests whether a `let` binding list consists strictly of 2-element `(lhs rhs)` pairs before module rewriting.
def xa_mod_bnds_pair_list_p(xs):
    if (xs is None):
        return True
    elif (pairp(xs) is None):
        return None
    else:
        b = head(xs)
        if (pairp(b) and pairp(tail(b)) and (tail(tail(b)) is None)):
            return xa_mod_bnds_pair_list_p(tail(xs))
        else:
            return None

# Tests whether `xs` is a proper (nil-terminated) list before module rewriting.
def xa_mod_proper_list_p(xs):
    if (xs is None):
        return True
    elif (pairp(xs) is None):
        return None
    else:
        return xa_mod_proper_list_p(tail(xs))

# Tests whether `xs` is a proper list whose every element is a non-empty proper list (for cond/case/match clauses).
def xa_mod_all_proper_pairs_p(xs):
    if (xs is None):
        return True
    elif (pairp(xs) is None):
        return None
    elif (pairp(head(xs)) and al_truthy(xa_mod_proper_list_p(tail(head(xs))))):
        return xa_mod_all_proper_pairs_p(tail(xs))
    else:
        return None

# ---- flow analysis: which quasiquote nodes / quoted symbols of a module's macros (and of the helper functions
# whose result reaches a macro result) can become part of an expansion ----
# fl is t when the value of the expression may reach the macro result (the default for anything the analysis does
# not positively know to be consumed as data). The only constructs that stop the flow are listed in
# xa-mfl-consume-p (comparisons, predicates, arithmetic, string builders), conditions of if/cond, case keys and
# the key/probe arguments of lookups (assoc/member/map-get/get). acc collects the nodes (pairs) that are
# templates and, as strings, the names of variables and functions that were seen in a flowing position (fv, the
# set of those names from the previous pass, makes let-bound variables and helper results flow: fixpoint).
# Builtins that consume arguments as data (predicates, comparisons, arithmetic, string builders), stopping
# macro-template flow.
def xa_mfl_consume_p(hn):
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
def xa_mfl_derive_p(hn):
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

# Table-lookup primitives (`assoc`, `member`, `map-get`, `get`) whose quoted key probes do not flow into macro output.
def xa_mfl_lookup_p(hn):
    return (
        al_equal(hn, "assoc") or
        (al_equal(hn, "member") or (al_equal(hn, "map-get") or al_equal(hn, "get")))
    )

# Pointer-identity (`eq`) list membership check matching AST cons nodes collected by macro-hygiene flow analysis.
def xa_mfl_memq(x, xs):
    if (xs is None):
        return None
    elif al_eq(x, head(xs)):
        return True
    else:
        return xa_mfl_memq(x, tail(xs))

# Checks whether a symbol appears in the current flowing-names AVL set `fv` during macro-hygiene fixpoint iteration.
def xa_mfl_name_in_p(v, fv):
    return (
        symbolp(v) and
        (
            al_bool((not (v is None))) and
            al_bool((not (xa_sb_has_p(string_downcase(str(v)), fv) is None)))
        )
    )

# Tests whether any variable in a `bind`/`mv-let` binder list is in the flowing-names set `fv`.
def xa_mfl_names_in_p(vs, fv):
    if (pairp(vs) is None):
        return None
    elif al_truthy(xa_mfl_name_in_p(head(vs), fv)):
        return True
    else:
        return xa_mfl_names_in_p(tail(vs), fv)

# Recognizes `(quote ...)` forms during macro-hygiene flow analysis.
def xa_mfl_quote_form_p(x):
    return (
        pairp(x) and
        (symbolp(head(x)) and (al_equal(string_downcase(str(head(x))), "quote") and pairp(tail(x))))
    )

# Recognizes quoted definition heads (`'def`, `'defun`, `'def-`, `'defun-local`, `'defmacro`) in `(list ...)` builders.
def xa_mfl_definer_quote_p(x):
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
        if al_truthy(xa_mfl_quote_form_p(x))
        else None
    )

# Thin recursive dispatch helper invoking `xa-mfl-expr` on a subexpression during macro-hygiene flow analysis.
def xa_mfl_sub(e, fl, fv, acc):
    return xa_mfl_expr(e, fl, fv, acc)

# Folds `xa-mfl-sub` across an expression list under a uniform flow flag `fl`.
def xa_mfl_list(xs, fl, fv, acc):
    if pairp(xs):
        return xa_mfl_list(tail(xs), fl, fv, xa_mfl_sub(head(xs), fl, fv, acc))
    else:
        return acc

# lookup arguments: quoted probes are only compared, the other arguments (the table) flow with the call
# a table that is itself computed (a call) and probed with a quoted key is data: its quoted keys must keep matching the
# plain probe, so it is not a template and the helpers building it keep their run-time values
# Recognizes non-quote call expressions so computed lookup tables probed by quoted keys stay unrewritten data.
def xa_mfl_call_form_p(x):
    return (pairp(x) and (symbolp(head(x)) and al_bool((not al_truthy(xa_mfl_quote_form_p(x))))))

# Checks whether any argument to a lookup call is a quoted probe literal.
def xa_mfl_any_quote_p(xs):
    if (not pairp(xs)):
        return None
    elif al_truthy(xa_mfl_quote_form_p(head(xs))):
        return True
    else:
        return xa_mfl_any_quote_p(tail(xs))

# Propagates macro-hygiene flow to lookup table arguments while excluding quoted probes and computed tables
# probed by quotes.
def xa_mfl_lookup_args_in(xs, fl, qp, fv, acc):
    if pairp(xs):
        return xa_mfl_lookup_args_in(tail(xs), fl, qp, fv, xa_mfl_sub(head(xs), (
            (
                al_bool((not al_truthy(xa_mfl_quote_form_p(head(xs))))) and
                al_bool((not (al_truthy(qp) and al_truthy(xa_mfl_call_form_p(head(xs))))))
            )
            if al_truthy(fl)
            else None
        ), fv, acc))
    else:
        return acc

# Entry point propagating macro-hygiene flow across `assoc`/`member`/`map-get`/`get` call arguments.
def xa_mfl_lookup_args(xs, fl, fv, acc):
    return xa_mfl_lookup_args_in(xs, fl, xa_mfl_any_quote_p(xs), fv, acc)

# (list 'def 'name ...) builds a definition: the quoted name belongs to the use site
def xa_mfl_list_args(xs, fv, acc):
    if (pairp(xs) and al_truthy(xa_mfl_definer_quote_p(head(xs))) and pairp(tail(xs))):
        return xa_mfl_list(tail(tail(xs)), True, fv, xa_mfl_sub(nth(1, xs), al_bool((not al_truthy(xa_mfl_quote_form_p(nth(1, xs))))), fv, acc))
    else:
        return xa_mfl_list(xs, True, fv, acc)

# Explicit-stack walk over a `quasiquote` body propagating macro-hygiene flow to depth-0 unquotes (except
# quoted `',x` data).
def xa_mfl_qq_loop(stk, fl, fv, acc):
    if (stk is None):
        return acc
    else:
        top = head(stk)
        q = head(top)
        depth = tail(top)
        rem = tail(stk)
        if (pairp(q) is None):
            return xa_mfl_qq_loop(rem, fl, fv, acc)
        else:
            hd = head(q)
            tl = tail(q)
            if (symbolp(hd) and al_equal(string_downcase(str(hd)), "__xa_vec_lit")):
                return xa_mfl_qq_loop(xa_chk_push_qq_list(tl, depth, rem), fl, fv, acc)
            elif (symbolp(hd) and
                (al_equal(string_downcase(str(hd)), "unquote") or
                    al_equal(string_downcase(str(hd)), "unquote-splicing")) and
                pairp(tl) and
                (tail(tl) is None)):
                if al_equal(depth, 0):
                    return xa_mfl_qq_loop(rem, fl, fv, xa_mfl_sub(head(tl), fl, fv, acc))
                else:
                    return xa_mfl_qq_loop(cons(cons(head(tl), (depth - 1)), rem), fl, fv, acc)
            elif (symbolp(hd) and
                al_equal(string_downcase(str(hd)), "quasiquote") and
                pairp(tl) and
                (tail(tl) is None)):
                return xa_mfl_qq_loop(cons(cons(head(tl), (depth + 1)), rem), fl, fv, acc)
            elif (symbolp(hd) and
                al_equal(string_downcase(str(hd)), "quote") and
                al_equal(depth, 0) and
                pairp(tl) and
                (tail(tl) is None) and
                al_truthy(xa_mtp_hole_p(head(tl)))):
                return xa_mfl_qq_loop(rem, fl, fv, xa_mfl_sub(nth(1, head(tl)), None, fv, acc))
            else:
                return xa_mfl_qq_loop(cons(cons(hd, depth), cons(cons(tl, depth), rem)), fl, fv, acc)

# Propagates macro-hygiene flow across `cond` clauses, treating tests as non-flowing data and bodies as flowing.
def xa_mfl_clauses(cls, fl, fv, acc):
    if (pairp(cls) is None):
        return acc
    else:
        cl = head(cls)
        return xa_mfl_clauses(tail(cls), fl, fv, (acc if (pairp(cl) is None) else (xa_mfl_sub(head(cl), fl, fv, acc) if (pairp(tail(cl)) is None) else xa_mfl_list(tail(cl), fl, fv, xa_mfl_sub(head(cl), None, fv, acc)))))

# Propagates macro-hygiene flow across `case`/`match`/`recv-match` clause bodies while skipping keys/patterns.
def xa_mfl_body_clauses(cls, fl, fv, acc):
    if (pairp(cls) is None):
        return acc
    else:
        cl = head(cls)
        return xa_mfl_body_clauses(tail(cls), fl, fv, (xa_mfl_list(tail(cl), fl, fv, acc) if pairp(cl) else acc))

# Propagates macro-hygiene flow into `let`/`let*` initializers only when their bound variable name is in `fv`.
def xa_mfl_let_bnds(bnds, fv, acc):
    if (pairp(bnds) is None):
        return acc
    else:
        b = head(bnds)
        return xa_mfl_let_bnds(tail(bnds), fv, (
            xa_mfl_sub(nth(1, b), xa_mfl_name_in_p((head(head(b)) if pairp(head(b)) else head(b)), fv), fv, acc)
            if (pairp(b) and pairp(tail(b)))
            else acc
        ))

# Records flowing call nodes/callees and dispatches argument flow rules for consumer, derive, lookup,
# `list`, and general calls.
def xa_mfl_call(e, hd, hn, tl, fl, fv, acc):
    acc1 = (cons(e, cons(hn, acc)) if (al_truthy(fl) and (not (hd is None))) else acc)
    if al_truthy(xa_mfl_consume_p(hn)):
        return xa_mfl_list(tl, None, fv, acc1)
    elif al_truthy(xa_mfl_derive_p(hn)):
        return xa_mfl_list(tl, fl, fv, acc1)
    elif al_truthy(xa_mfl_lookup_p(hn)):
        return xa_mfl_lookup_args(tl, fl, fv, acc1)
    elif (al_equal(hn, "map-get-or") or al_equal(hn, "get-or")):
        if (pairp(tl) and pairp(tail(tl))):
            acc2 = xa_mfl_lookup_args([head(tl), nth(1, tl)], fl, fv, acc1)
            return xa_mfl_list(tail(tail(tl)), fl, fv, acc2)
        else:
            return xa_mfl_list(tl, fl, fv, acc1)
    elif al_equal(hn, "list"):
        return xa_mfl_list_args(tl, fv, acc1)
    else:
        return xa_mfl_list(tl, True, fv, acc1)

# Core macro-hygiene flow walker collecting template quasiquotes, flowing quoted symbols, and flowing
# variable/helper names.
def xa_mfl_expr(e, fl, fv, acc):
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
            return xa_mfl_list(e, True, fv, acc)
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
                    return xa_mfl_qq_loop([cons(head(tl), 0)], fl, fv, (cons(e, acc) if al_truthy(fl) else acc))
                else:
                    return acc
            elif al_equal(hn, "if"):
                if pairp(tl):
                    return xa_mfl_list(tail(tl), fl, fv, xa_mfl_sub(head(tl), None, fv, acc))
                else:
                    return acc
            elif al_equal(hn, "cond"):
                return xa_mfl_clauses(tl, fl, fv, acc)
            elif (al_equal(hn, "let") or al_equal(hn, "let*") or al_equal(hn, "par-let")):
                if pairp(tl):
                    return xa_mfl_list(tail(tl), fl, fv, xa_mfl_let_bnds(head(tl), fv, acc))
                else:
                    return acc
            elif (al_equal(hn, "bind") or al_equal(hn, "mv-let")):
                if (pairp(tl) and pairp(tail(tl))):
                    return xa_mfl_list(tail(tail(tl)), fl, fv, xa_mfl_sub(nth(1, tl), xa_mfl_names_in_p(head(tl), fv), fv, acc))
                else:
                    return acc
            elif al_equal(hn, "lambda"):
                if pairp(tl):
                    return xa_mfl_list(tail(tl), fl, fv, acc)
                else:
                    return acc
            elif al_equal(hn, "case"):
                if pairp(tl):
                    return xa_mfl_body_clauses(tail(tl), fl, fv, xa_mfl_sub(head(tl), None, fv, acc))
                else:
                    return acc
            elif al_equal(hn, "match"):
                if pairp(tl):
                    return xa_mfl_body_clauses(tail(tl), fl, fv, xa_mfl_sub(head(tl), True, fv, acc))
                else:
                    return acc
            elif al_equal(hn, "recv-match"):
                return xa_mfl_body_clauses(tl, fl, fv, acc)
            elif (al_equal(hn, "and") or
                al_equal(hn, "or") or
                al_equal(hn, "progn") or
                al_equal(hn, "values") or
                al_equal(hn, "catch-return") or
                al_equal(hn, "return-val") or
                al_equal(hn, "with-arena") or
                al_equal(hn, "future") or
                al_equal(hn, "->>")):
                return xa_mfl_list(tl, fl, fv, acc)
            else:
                return xa_mfl_call(e, hd, hn, tl, fl, fv, acc)

# Walks a function/macro body sequence so only the final tail expression inherits return flow `t`.
def xa_mfl_body_loop(xs, fv, acc):
    if (pairp(xs) is None):
        return acc
    elif (pairp(tail(xs)) is None):
        return xa_mfl_sub(head(xs), True, fv, acc)
    else:
        return xa_mfl_body_loop(tail(xs), fv, xa_mfl_sub(head(xs), None, fv, acc))

# the analysable functions of a module: (macro-p name body-forms); macros always return their body's value,
# helper functions only when some flowing position names them (name in fv)
def xa_mfl_specs(forms, acc):
    if (pairp(forms) is None):
        return reverse(acc)
    else:
        f = head(forms)
        return xa_mfl_specs(tail(forms), (
            (
                lambda hn:
                    (cons([True, "", tail(tail(tail(f)))], acc) if (al_equal(hn, "defmacro") and symbolp(nth(1, f))) else (cons(
                        [
                            None,
                            string_downcase(str(xa_def_hdr_name(nth(1, f)))),
                            nth(4, xa_split_defun_sig(tail(tail(tail(f)))))
                        ],
                        acc
                    ) if ((al_equal(hn, "def") or
                            al_equal(hn, "defun") or
                            al_equal(hn, "def-") or
                            al_equal(hn, "defun-local")) and
                        (not (xa_def_hdr_name(nth(1, f)) is None))) else acc))
            )(string_downcase(str(head(f))))
            if (pairp(f) and symbolp(head(f)) and pairp(tail(f)) and pairp(tail(tail(f))))
            else acc
        ))

# Fast-path check reporting whether a module defines at least one `defmacro` needing hygiene flow analysis.
def xa_mfl_has_macro_p(specs):
    if (specs is None):
        return None
    elif al_truthy(head(head(specs))):
        return True
    else:
        return xa_mfl_has_macro_p(tail(specs))

# Runs one flow-analysis sweep over all module macros plus any helper functions currently in `fv`.
def xa_mfl_pass(specs, fv, acc):
    if (specs is None):
        return acc
    else:
        sp = head(specs)
        return xa_mfl_pass(tail(specs), fv, (
            xa_mfl_body_loop(nth(2, sp), fv, acc)
            if (al_truthy(nth(0, sp)) or (not (xa_sb_has_p(nth(1, sp), fv) is None)))
            else acc
        ))

# Adds newly discovered flowing variable and helper names from a pass accumulator into the `fv` AVL set.
def xa_mfl_grow(acc, fv):
    if (acc is None):
        return fv
    elif (stringp(head(acc)) and (xa_sb_has_p(head(acc), fv) is None)):
        return xa_mfl_grow(tail(acc), xa_avl_put(head(acc), True, fv))
    else:
        return xa_mfl_grow(tail(acc), fv)

# Filters the pass accumulator down to AST pair nodes proven to flow into macro expansions.
def xa_mfl_nodes(acc, out):
    if (acc is None):
        return out
    elif pairp(head(acc)):
        return xa_mfl_nodes(tail(acc), cons(head(acc), out))
    else:
        return xa_mfl_nodes(tail(acc), out)

# Iterates `xa-mfl-pass` to a fixpoint over `fv`, returning `(flowing-names . template-nodes)` for the module.
def xa_mfl_fix(specs, fv):
    acc = xa_mfl_pass(specs, fv, None)
    nf = xa_mfl_grow(acc, fv)
    if al_eq(nf, fv):
        return cons(fv, xa_mfl_nodes(acc, None))
    else:
        return xa_mfl_fix(specs, nf)

# (flowing-names . template-nodes) of a module body (list of forms)
def xa_mfl_module(forms):
    specs = xa_mfl_specs(forms, None)
    if al_truthy(xa_mfl_has_macro_p(specs)):
        return xa_mfl_fix(specs, None)
    else:
        return cons(None, None)

# ---- scope-aware template walker ----
# Recognizes 1-argument `unquote` or `unquote-splicing` template holes inside a quasiquote.
def xa_mtp_hole_p(x):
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

# Rewrites the expression inside a macro-template `,x` or `,@x` hole in the defining macro's lexical environment.
def xa_mtp_hole(x, mlex, env):
    return [head(x), xa_mod_rw_expr(nth(1, x), mlex, env)]

# template data / unsupported shapes: nothing is renamed, only unquote holes are processed
def xa_mtp_opaque(f, mlex, env):
    return xa_mod_rw_qq_eval(f, 0, mlex, env, None)

# Qualifies a free symbol inside a macro template while leaving unrecognized pre-qualified `other/name`
# symbols untouched.
def xa_mtp_sym(s, sc, env):
    nm = string_downcase(str(s))
    sl = xa_mod_last_slash(nm, 0, -1)
    if ((sl >= 0) and ((sl <= 0) or (xa_sb_has_p(al_sub(nm, 0, sl), nth(5, env)) is None))):
        return s
    else:
        return xa_mod_rw_sym(s, sc, None, env)

# Adds a parameter or binder symbol (ignoring `&rest` and holes) to the template walker's local scope set.
def xa_mtp_bind(x, sc):
    s = (head(x) if (pairp(x) and (xa_mtp_hole_p(x) is None)) else x)
    if (symbolp(s) and (not (s is None)) and (not al_equal(string_downcase(str(s)), "&rest"))):
        return xa_avl_put(string_downcase(str(s)), True, sc)
    else:
        return sc

# Reverses accumulated prefix elements onto a dotted or unquoted tail during template list rewriting.
def xa_mtp_rev_onto(acc, tail_2):
    if (acc is None):
        return tail_2
    else:
        return xa_mtp_rev_onto(tail(acc), cons(head(acc), tail_2))

# Thin dispatch helper invoking `xa-mtp-expr-tp` on a template subform with the active type-parameter set.
def xa_mtp_sub(f, sc, mlex, env, tpset):
    return xa_mtp_expr_tp(f, sc, mlex, env, tpset)

# Rewrites a template list element-by-element while preserving improper tails and unquote-tail holes.
def xa_mtp_list_loop(xs, sc, mlex, env, tpset, acc):
    if (xs is None):
        return reverse(acc)
    elif (pairp(xs) is None):
        return xa_mtp_rev_onto(acc, xs)
    elif al_truthy(xa_mtp_hole_p(xs)):
        return xa_mtp_rev_onto(acc, xa_mtp_hole(xs, mlex, env))
    else:
        return xa_mtp_list_loop(tail(xs), sc, mlex, env, tpset, cons(xa_mtp_sub(head(xs), sc, mlex, env, tpset), acc))

# Entry point rewriting all elements of a code list inside a macro quasiquote template.
def xa_mtp_list(xs, sc, mlex, env, tpset):
    return xa_mtp_list_loop(xs, sc, mlex, env, tpset, None)

# names a (proper) parameter / variable list binds; nil when the shape is not a plain list of symbols,
# typed pairs (name type [default]) and unquote holes
def xa_mtp_params_ok(ps):
    if (ps is None):
        return True
    elif (pairp(ps) is None):
        return None
    elif al_truthy(xa_mtp_hole_p(ps)):
        return True
    else:
        p = head(ps)
        if (symbolp(p) or
            al_truthy(xa_mtp_hole_p(p)) or
            (pairp(p) and
                (symbolp(head(p)) or al_truthy(xa_mtp_hole_p(head(p)))) and
                pairp(tail(p)) and
                al_truthy(xa_proper_list_p(p)) and
                (xa_list_len(p) <= 3))):
            return xa_mtp_params_ok(tail(ps))
        else:
            return None

# Qualifies a non-hole type symbol inside a macro template while keeping `!T` unique annotations, `tpset` type
# parameters, and unrecognized pre-qualified `other/T` symbols unprefixed.
def xa_mtp_type_sym(s, tpset, env):
    raw = str(s)
    if ((al_len(raw) > 0) and al_equal(al_at(raw, 0), 33)):
        return s
    else:
        nm = string_downcase(raw)
        sl = xa_mod_last_slash(nm, 0, -1)
        if ((sl >= 0) and ((sl <= 0) or (xa_sb_has_p(al_sub(nm, 0, sl), nth(5, env)) is None))):
            return s
        else:
            return xa_mod_rw_sym(s, tpset, True, env)

# Explicit-stack evaluator qualifying compound template type annotations while routing unquote holes at any depth
# through `xa-mtp-hole` in the macro's lexical environment.
def xa_mtp_type_eval(texpr, tpset, mlex, env, kstk):
    if al_truthy(xa_mtp_hole_p(texpr)):
        return xa_mtp_type_cont(xa_mtp_hole(texpr, mlex, env), tpset, mlex, env, kstk)
    elif (symbolp(texpr) and (not (texpr is None))):
        return xa_mtp_type_cont(xa_mtp_type_sym(texpr, tpset, env), tpset, mlex, env, kstk)
    elif pairp(texpr):
        return xa_mtp_type_eval(head(texpr), tpset, mlex, env, cons([0, None, tail(texpr)], kstk))
    else:
        return xa_mtp_type_cont(texpr, tpset, mlex, env, kstk)

# Continuation step of `xa-mtp-type-eval` rebuilding rewritten compound template type lists and unquote tails.
def xa_mtp_type_cont(val, tpset, mlex, env, kstk):
    if (kstk is None):
        return val
    else:
        fr = head(kstk)
        rem = tail(kstk)
        ndone = cons(val, nth(1, fr))
        todo = nth(2, fr)
        if (todo is None):
            return xa_mtp_type_cont(reverse(ndone), tpset, mlex, env, rem)
        elif al_truthy(xa_mtp_hole_p(todo)):
            return xa_mtp_type_cont(xa_mtp_rev_onto(ndone, xa_mtp_hole(todo, mlex, env)), tpset, mlex, env, rem)
        elif (pairp(todo) is None):
            return xa_mtp_type_cont(xa_mtp_rev_onto(ndone, todo), tpset, mlex, env, rem)
        else:
            return xa_mtp_type_eval(head(todo), tpset, mlex, env, cons([0, ndone, tail(todo)], rem))

# Rewrites a template type annotation recursively so unquote holes at any depth run in the macro's lexical
# environment while non-hole type names are module-qualified with `tpset` left unprefixed.
def xa_mtp_type(texpr, tpset, mlex, env):
    return xa_mtp_type_eval(texpr, tpset, mlex, env, None)

# Collects literal parameter binders before any refinement is rewritten, leaving unquote holes opaque.
def xa_mtp_params_scope(ps, sc):
    if ((pairp(ps) is None) or al_truthy(xa_mtp_hole_p(ps))):
        return sc
    else:
        return xa_mtp_params_scope(tail(ps), xa_mtp_bind(head(ps), sc))

# Rewrites parameter type annotations and refinements using the full parameter scope for predicates.
def xa_mtp_params_loop(ps, sc, mlex, env, tpset, acc):
    if (ps is None):
        return reverse(acc)
    elif (pairp(ps) is None):
        return xa_mtp_rev_onto(acc, ps)
    elif al_truthy(xa_mtp_hole_p(ps)):
        return xa_mtp_rev_onto(acc, xa_mtp_hole(ps, mlex, env))
    else:
        p = head(ps)
        return xa_mtp_params_loop(tail(ps), sc, mlex, env, tpset, cons(
            (xa_mtp_hole(p, mlex, env) if al_truthy(xa_mtp_hole_p(p)) else ((
                lambda pn:
                    (
                        [pn, xa_mtp_type(nth(1, p), tpset, mlex, env), xa_mtp_sub(nth(2, p), sc, mlex, env, tpset)]
                        if pairp(tail(tail(p)))
                        else [pn, xa_mtp_type(nth(1, p), tpset, mlex, env)]
                    )
            )((xa_mtp_hole(head(p), mlex, env) if al_truthy(xa_mtp_hole_p(head(p))) else head(p))) if pairp(p) else p)),
            acc
        ))

# Returns the rewritten binder list and its full lexical scope for the template's body and contracts.
def xa_mtp_params(ps, sc, mlex, env, tpset):
    psc = xa_mtp_params_scope(ps, sc)
    return cons(xa_mtp_params_loop(ps, psc, mlex, env, tpset, None), psc)

# Rewrites a `(lambda params [-> ret] body...)` form inside a macro template with parameter scoping, falling back to
# opaque on exotic shapes.
def xa_mtp_lambda(f, sc, mlex, env, tpset):
    if (pairp(tail(f)) and al_truthy(xa_mtp_params_ok(nth(1, f)))):
        pr = xa_mtp_params(nth(1, f), sc, mlex, env, tpset)
        rest = tail(tail(f))
        if al_truthy(xa_defun_has_ret_p(rest)):
            return cons(
                head(f),
                cons(
                    head(pr),
                    cons(
                        sym("->"),
                        cons(
                            xa_mtp_type(nth(1, rest), tpset, mlex, env),
                            xa_mtp_list(tail(tail(rest)), tail(pr), mlex, env, tpset)
                        )
                    )
                )
            )
        else:
            return cons(head(f), cons(head(pr), xa_mtp_list(rest, tail(pr), mlex, env, tpset)))
    else:
        return xa_mtp_opaque(f, mlex, env)

# Validates a template def header: a symbol, a hole, or a generic `(name tp...)` whose head is a symbol or hole
# and whose type parameters are plain symbols.
def xa_mtp_def_hdr_ok(hdr):
    if symbolp(hdr):
        return al_bool((not (hdr is None)))
    elif al_truthy(xa_mtp_hole_p(hdr)):
        return True
    elif (pairp(hdr) and
        al_truthy(xa_proper_list_p(hdr)) and
        pairp(tail(hdr)) and
        ((symbolp(head(hdr)) and (not (head(hdr) is None))) or al_truthy(xa_mtp_hole_p(head(hdr))))):
        return xa_mtp_syms_p(tail(hdr))
    else:
        return None

# Tests that every element of a proper list is a non-nil symbol (template generic type parameters).
def xa_mtp_syms_p(xs):
    if (xs is None):
        return True
    elif (symbolp(head(xs)) and (not (head(xs) is None))):
        return xa_mtp_syms_p(tail(xs))
    else:
        return None

# Explicit-stack predicate detecting whether a template return-annotation subform mentions `result` outside
# quoted data and unquote holes.
def xa_mtp_mentions_result_p(stk):
    if (stk is None):
        return None
    else:
        expr = head(stk)
        rem = tail(stk)
        if al_truthy(xa_mtp_hole_p(expr)):
            return xa_mtp_mentions_result_p(rem)
        elif symbolp(expr):
            if al_equal(string_downcase(str(expr)), "result"):
                return True
            else:
                return xa_mtp_mentions_result_p(rem)
        elif pairp(expr):
            hd = head(expr)
            if (symbolp(hd) and
                (al_equal(string_downcase(str(hd)), "quote") or al_equal(str(hd), "__xa_vec_lit"))):
                return xa_mtp_mentions_result_p(rem)
            else:
                return xa_mtp_mentions_result_p(cons(head(expr), cons(tail(expr), rem)))
        else:
            return xa_mtp_mentions_result_p(rem)

# Mirrors `xa-mod-rw-ret-sig`: decides whether a 2-element `(T P)` template return spec is a refinement
# `(Type (pred result ...))` rather than a generic type application, handling unquote holes cleanly.
def xa_mtp_ret_refined_p(rawret, env, tpset):
    t0 = head(rawret)
    p0 = nth(1, rawret)
    res_is_tp = (al_bool((not (tpset is None))) and al_bool((not (xa_sb_has_p("result", tpset) is None))))
    ment_res = (xa_mtp_mentions_result_p([p0]) if (res_is_tp is None) else None)
    if ((pairp(p0) is None) or al_truthy(xa_mtp_hole_p(p0))):
        return None
    elif al_truthy(xa_mtp_hole_p(t0)):
        return (ment_res if al_truthy(ment_res) else xa_ret_pred_head_ctx_p(p0, [sym("env"), env]))
    elif symbolp(t0):
        ts = string_downcase(str(t0))
        if (al_equal(ts, "values") or
            al_equal(ts, "fn") or
            al_equal(ts, "struct") or
            al_equal(ts, "?") or
            al_equal(ts, "tuple")):
            return None
        elif (al_equal(xa_mod_type_arity(t0, env), 1) and (ment_res is None)):
            return None
        elif ((al_equal(ts, "list") or
                al_equal(ts, "vec") or
                al_equal(ts, "pvec") or
                al_equal(ts, "!vec") or
                al_equal(ts, "future") or
                al_equal(ts, "pid")) and
            (ment_res is None) and
            (xa_ret_pred_head_ctx_p(p0, [sym("env"), env]) is None)):
            return None
        else:
            return True
    else:
        return True

# Rewrites a template def's `->` return spec: a hole in the macro's lexical environment, a refinement as a
# rewritten type plus a predicate scoped over params and `result`, otherwise a rewritten compound type.
def xa_mtp_ret(rawret, sc, mlex, env, tpset):
    if al_truthy(xa_mtp_hole_p(rawret)):
        return xa_mtp_hole(rawret, mlex, env)
    elif (pairp(rawret) and
        al_truthy(xa_proper_list_p(rawret)) and
        pairp(tail(rawret)) and
        (tail(tail(rawret)) is None) and
        al_truthy(xa_mtp_ret_refined_p(rawret, env, tpset))):
        return [
            xa_mtp_type(head(rawret), tpset, mlex, env),
            xa_mtp_expr_tp(nth(1, rawret), xa_avl_put("result", True, sc), mlex, env, tpset)
        ]
    else:
        return xa_mtp_type(rawret, tpset, mlex, env)

# Rewrites leading `requires`/`ensures`/`decreases` clauses of a template `def` body (putting `result` in scope
# only inside `ensures`), then rewrites the remaining body forms without `result` in scope.
def xa_mtp_contracts_body(xs, sc, mlex, env, tpset, acc):
    if (xs is None):
        return reverse(acc)
    elif (pairp(xs) is None):
        return xa_mtp_rev_onto(acc, xs)
    elif al_truthy(xa_mtp_hole_p(xs)):
        return xa_mtp_rev_onto(acc, xa_mtp_hole(xs, mlex, env))
    else:
        f = head(xs)
        if al_truthy(xa_mtp_hole_p(f)):
            return xa_mtp_contracts_body(tail(xs), sc, mlex, env, tpset, cons(xa_mtp_hole(f, mlex, env), acc))
        elif ((not (tail(xs) is None)) and pairp(f) and symbolp(head(f))):
            hn = string_downcase(str(head(f)))
            if al_equal(hn, "ensures"):
                return xa_mtp_contracts_body(tail(xs), sc, mlex, env, tpset, cons(cons(head(f), xa_mtp_list(tail(f), xa_avl_put("result", True, sc), mlex, env, tpset)), acc))
            elif (al_equal(hn, "requires") or al_equal(hn, "decreases")):
                return xa_mtp_contracts_body(tail(xs), sc, mlex, env, tpset, cons(cons(head(f), xa_mtp_list(tail(f), sc, mlex, env, tpset)), acc))
            else:
                return xa_mtp_list_loop(xs, sc, mlex, env, tpset, acc)
        else:
            return xa_mtp_list_loop(xs, sc, mlex, env, tpset, acc)

# (def name params [-> ret] [caps] body...) emitted by a template, with a plain, hole, or generic `(name tp...)`
# header (a nested `defmacro` keeps its plain body): the name belongs to the use site, params scope contracts and
# body (`result` only in return refinements and `ensures`), and parameter/return/body types thread `tpset`.
def xa_mtp_def(f, sc, mlex, env, tpset):
    hdr = (nth(1, f) if pairp(tail(f)) else None)
    shape_ok = (
        (
            (
                (
                    xa_mtp_params_ok(nth(2, f))
                    if al_truthy((
                        True
                        if symbolp(hdr)
                        else al_or(
                            xa_mtp_hole_p(hdr),
                            lambda: al_bool((al_equal(string_downcase(str(head(f))), "defmacro") is None))
                        )
                    ))
                    else None
                )
                if al_truthy(xa_mtp_def_hdr_ok(hdr))
                else None
            )
            if pairp(tail(tail(f)))
            else None
        )
        if pairp(tail(f))
        else None
    )
    isdm = al_equal(string_downcase(str(head(f))), "defmacro")
    sig = (None if (shape_ok is None) else ([None, None, None, None, tail(tail(tail(f)))] if al_truthy(isdm) else xa_split_defun_sig(tail(tail(tail(f))))))
    if al_truthy(shape_ok):
        genp = (pairp(hdr) and al_bool((xa_mtp_hole_p(hdr) is None)))
        tpset1 = (xa_str_list_to_avl(xa_mtp_tparam_names(tail(hdr), None), tpset) if al_truthy(genp) else tpset)
        pr = xa_mtp_params(nth(2, f), sc, mlex, env, tpset1)
        bsc = tail(pr)
        nhdr = (xa_mtp_hole(hdr, mlex, env) if al_truthy(xa_mtp_hole_p(hdr)) else (cons(xa_mtp_hole(head(hdr), mlex, env), tail(hdr)) if (al_truthy(genp) and al_truthy(xa_mtp_hole_p(head(hdr)))) else hdr))
        nret = (xa_mtp_ret(nth(1, sig), bsc, mlex, env, tpset1) if al_truthy(nth(0, sig)) else None)
        nbody = (
            xa_mtp_list(nth(4, sig), bsc, mlex, env, tpset1)
            if al_truthy(isdm)
            else xa_mtp_contracts_body(nth(4, sig), bsc, mlex, env, tpset1, None)
        )
        withcap = (cons(xa_mtp_opaque(nth(3, sig), mlex, env), nbody) if al_truthy(nth(2, sig)) else nbody)
        return cons(
            head(f),
            cons(
                nhdr,
                cons(head(pr), (cons(sym("->"), cons(nret, withcap)) if al_truthy(nth(0, sig)) else withcap))
            )
        )
    else:
        return xa_mtp_opaque(f, mlex, env)

# Lowercase names of a template def's generic type parameter symbols.
def xa_mtp_tparam_names(tps, acc):
    if (tps is None):
        return reverse(acc)
    else:
        return xa_mtp_tparam_names(tail(tps), cons(string_downcase(str(head(tps))), acc))

# Validates that a template `let`/`let*`/`par-let` binding list has recognizable binder shapes before
# scope-aware rewriting.
def xa_mtp_bnds_ok(bnds):
    if (bnds is None):
        return True
    elif (pairp(bnds) is None):
        return None
    else:
        b = head(bnds)
        if ((symbolp(b) and (not (b is None))) or
            al_truthy(xa_mtp_hole_p(b)) or
            (pairp(b) and
                al_truthy(xa_proper_list_p(b)) and
                pairp(tail(b)) and
                (tail(tail(b)) is None) and
                (symbolp(head(b)) or
                    al_truthy(xa_mtp_hole_p(head(b))) or
                    (pairp(head(b)) and
                        (symbolp(head(head(b))) or al_truthy(xa_mtp_hole_p(head(head(b))))) and
                        pairp(tail(head(b))) and
                        (tail(tail(head(b))) is None))))):
            return xa_mtp_bnds_ok(tail(bnds))
        else:
            return None

# rewrite the inits of a let-style binding list; returns (rewritten-bindings . scope-for-body)
def xa_mtp_bnds_loop(bnds, sc, isstar, nsc, mlex, env, tpset, acc):
    if (pairp(bnds) is None):
        return cons(reverse(acc), nsc)
    else:
        b = head(bnds)
        if al_truthy(xa_mtp_hole_p(b)):
            return xa_mtp_bnds_loop(tail(bnds), sc, isstar, nsc, mlex, env, tpset, cons(xa_mtp_hole(b, mlex, env), acc))
        elif pairp(b):
            lhs = head(b)
            init = xa_mtp_sub(nth(1, b), (nsc if al_truthy(isstar) else sc), mlex, env, tpset)
            nlhs = (xa_mtp_hole(lhs, mlex, env) if al_truthy(xa_mtp_hole_p(lhs)) else ([
                (xa_mtp_hole(head(lhs), mlex, env) if al_truthy(xa_mtp_hole_p(head(lhs))) else head(lhs)),
                xa_mtp_type(nth(1, lhs), tpset, mlex, env)
            ] if pairp(lhs) else lhs))
            return xa_mtp_bnds_loop(tail(bnds), sc, isstar, xa_mtp_bind(lhs, nsc), mlex, env, tpset, cons([nlhs, init], acc))
        else:
            return xa_mtp_bnds_loop(tail(bnds), sc, isstar, xa_mtp_bind(b, nsc), mlex, env, tpset, cons(b, acc))

# Rewrites a template `let`/`let*`/`par-let` with proper parallel/sequential scoping, falling back to
# opaque on exotic shapes.
def xa_mtp_let(f, sc, mlex, env, tpset):
    bnds = nth(1, f)
    if (pairp(tail(f)) is None):
        return xa_mtp_opaque(f, mlex, env)
    elif al_truthy(xa_mtp_hole_p(bnds)):
        return cons(head(f), cons(xa_mtp_hole(bnds, mlex, env), xa_mtp_list(tail(tail(f)), sc, mlex, env, tpset)))
    elif al_truthy(xa_mtp_bnds_ok(bnds)):
        isstar = al_equal(string_downcase(str(head(f))), "let*")
        br = xa_mtp_bnds_loop(bnds, sc, isstar, sc, mlex, env, tpset, None)
        return cons(head(f), cons(head(br), xa_mtp_list(tail(tail(f)), tail(br), mlex, env, tpset)))
    else:
        return xa_mtp_opaque(f, mlex, env)

# Rewrites a template `bind`/`mv-let` form, qualifying the producer in outer scope and body in extended binder scope.
def xa_mtp_bind_form(f, sc, mlex, env, tpset):
    if (pairp(tail(f)) and pairp(tail(tail(f))) and al_truthy(xa_mtp_params_ok(nth(1, f)))):
        pr = xa_mtp_params(nth(1, f), sc, mlex, env, tpset)
        return cons(
            head(f),
            cons(
                head(pr),
                cons(
                    xa_mtp_sub(nth(2, f), sc, mlex, env, tpset),
                    xa_mtp_list(tail(tail(tail(f))), tail(pr), mlex, env, tpset)
                )
            )
        )
    else:
        return xa_mtp_opaque(f, mlex, env)

# Rewrites all `cond` clauses inside a macro template while preserving unquote-hole clauses and dotted tails.
def xa_mtp_cond_cls(cls, sc, mlex, env, tpset, acc):
    if (cls is None):
        return reverse(acc)
    elif (pairp(cls) is None):
        return xa_mtp_rev_onto(acc, cls)
    elif al_truthy(xa_mtp_hole_p(cls)):
        return xa_mtp_rev_onto(acc, xa_mtp_hole(cls, mlex, env))
    else:
        cl = head(cls)
        return xa_mtp_cond_cls(tail(cls), sc, mlex, env, tpset, cons(
            (
                xa_mtp_hole(cl, mlex, env)
                if al_truthy(xa_mtp_hole_p(cl))
                else xa_mtp_list(cl, sc, mlex, env, tpset)
            ),
            acc
        ))

# Rewrites `case` clause bodies inside a macro template while keeping key datums opaque (only expanding unquote holes).
def xa_mtp_case_cls(cls, sc, mlex, env, tpset, acc):
    if (cls is None):
        return reverse(acc)
    elif (pairp(cls) is None):
        return xa_mtp_rev_onto(acc, cls)
    elif al_truthy(xa_mtp_hole_p(cls)):
        return xa_mtp_rev_onto(acc, xa_mtp_hole(cls, mlex, env))
    else:
        cl = head(cls)
        return xa_mtp_case_cls(tail(cls), sc, mlex, env, tpset, cons(
            (xa_mtp_hole(cl, mlex, env) if al_truthy(xa_mtp_hole_p(cl)) else (cons(xa_mtp_opaque(head(cl), mlex, env), xa_mtp_list(tail(cl), sc, mlex, env, tpset)) if pairp(cl) else cl)),
            acc
        ))

# Explicit-stack check detecting whether a template match pattern contains any `,` or `,@` unquote holes.
def xa_mtp_pat_has_hole(stk):
    if (stk is None):
        return None
    elif al_truthy(xa_mtp_hole_p(head(stk))):
        return True
    elif pairp(head(stk)):
        return xa_mtp_pat_has_hole(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))))
    else:
        return xa_mtp_pat_has_hole(tail(stk))

# variables an opaque (hole-carrying) pattern may bind: every symbol except list heads, quoted data, _ and t
def xa_mtp_pat_syms(stk, sc):
    if (stk is None):
        return sc
    elif symbolp(head(stk)):
        s = string_downcase(str(head(stk)))
        if ((head(stk) is None) or al_equal(s, "_") or al_equal(s, "t")):
            return xa_mtp_pat_syms(tail(stk), sc)
        else:
            return xa_mtp_pat_syms(tail(stk), xa_avl_put(s, True, sc))
    elif pairp(head(stk)):
        p = head(stk)
        if (symbolp(head(p)) and
            (al_equal(string_downcase(str(head(p))), "quote") or
                al_equal(string_downcase(str(head(p))), "__xa_vec_lit"))):
            return xa_mtp_pat_syms(tail(stk), sc)
        else:
            return xa_mtp_pat_syms(cons(
                (tail(p) if symbolp(head(p)) else head(p)),
                cons((None if symbolp(head(p)) else tail(p)), tail(stk))
            ), sc)
    else:
        return xa_mtp_pat_syms(tail(stk), sc)

# Rewrites `match`/`recv-match` clauses in a macro template with pattern-bound variables shadowing module bindings.
def xa_mtp_match_cls(cls, isrecv, sc, mlex, env, tpset, acc):
    if (cls is None):
        return reverse(acc)
    elif (pairp(cls) is None):
        return xa_mtp_rev_onto(acc, cls)
    elif al_truthy(xa_mtp_hole_p(cls)):
        return xa_mtp_rev_onto(acc, xa_mtp_hole(cls, mlex, env))
    else:
        cl = head(cls)
        return xa_mtp_match_cls(tail(cls), isrecv, sc, mlex, env, tpset, cons(
            (xa_mtp_hole(cl, mlex, env) if al_truthy(xa_mtp_hole_p(cl)) else (cl if (pairp(cl) is None) else (cons(
                [head(head(cl)), xa_mtp_sub(nth(1, head(cl)), sc, mlex, env, tpset)],
                xa_mtp_list(tail(cl), sc, mlex, env, tpset)
            ) if (al_truthy(isrecv) and
                pairp(head(cl)) and
                symbolp(head(head(cl))) and
                al_equal(string_downcase(str(head(head(cl)))), ":after") and
                pairp(tail(head(cl)))) else (cons(
                xa_mtp_opaque(head(cl), mlex, env),
                xa_mtp_list(tail(cl), xa_mtp_pat_syms([head(cl)], sc), mlex, env, tpset)
            ) if al_truthy(xa_mtp_pat_has_hole([head(cl)])) else (
                lambda pr:
                    cons(head(pr), xa_mtp_list(tail(cl), tail(pr), mlex, env, tpset))
            )(xa_mod_pat_eval(head(cl), None, env, sc, None)))))),
            acc
        ))

# Qualifies a macro-template call head, rewriting unshadowed control/effectful builtins to unshadowable `__xa_b_*` aliases.
def xa_mtp_call_head(s, sc, env):
    r = xa_mtp_sym(s, sc, env)
    if (symbolp(r) and al_eq(r, s) and (not (s is None))):
        nm = string_downcase(str(s))
        if ((xa_sb_has_p(nm, sc) is None) and al_truthy(xa_mtp_shielded_bi_p(nm))):
            return string_to_symbol(("__xa_b_" + nm))
        else:
            return r
    else:
        return r

# Core scope-aware macro-template walker qualifying free module symbols while threading `tpset` into nested
# type annotations and leaving binders, quotes, and decls intact.
def xa_mtp_expr_tp(f, sc, mlex, env, tpset):
    if (pairp(f) is None):
        if (symbolp(f) and (not (f is None))):
            return xa_mtp_sym(f, sc, env)
        else:
            return f
    elif al_truthy(xa_mtp_hole_p(f)):
        return xa_mtp_hole(f, mlex, env)
    elif (xa_proper_list_p(f) is None):
        return xa_mtp_opaque(f, mlex, env)
    elif (symbolp(head(f)) is None):
        return xa_mtp_list(f, sc, mlex, env, tpset)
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
            return xa_mtp_opaque(f, mlex, env)
        elif (al_equal(hn, "let") or al_equal(hn, "let*") or al_equal(hn, "par-let")):
            return xa_mtp_let(f, sc, mlex, env, tpset)
        elif al_equal(hn, "lambda"):
            return xa_mtp_lambda(f, sc, mlex, env, tpset)
        elif (al_equal(hn, "bind") or al_equal(hn, "mv-let")):
            return xa_mtp_bind_form(f, sc, mlex, env, tpset)
        elif (al_equal(hn, "def") or
            al_equal(hn, "defun") or
            al_equal(hn, "def-") or
            al_equal(hn, "defun-local") or
            al_equal(hn, "defmacro")):
            return xa_mtp_def(f, sc, mlex, env, tpset)
        elif al_equal(hn, "cond"):
            return cons(head(f), xa_mtp_cond_cls(tail(f), sc, mlex, env, tpset, None))
        elif al_equal(hn, "case"):
            if pairp(tail(f)):
                return cons(
                    head(f),
                    cons(
                        xa_mtp_sub(nth(1, f), sc, mlex, env, tpset),
                        xa_mtp_case_cls(tail(tail(f)), sc, mlex, env, tpset, None)
                    )
                )
            else:
                return f
        elif al_equal(hn, "match"):
            if pairp(tail(f)):
                return cons(
                    head(f),
                    cons(
                        xa_mtp_sub(nth(1, f), sc, mlex, env, tpset),
                        xa_mtp_match_cls(tail(tail(f)), None, sc, mlex, env, tpset, None)
                    )
                )
            else:
                return f
        elif al_equal(hn, "recv-match"):
            return cons(head(f), xa_mtp_match_cls(tail(f), True, sc, mlex, env, tpset, None))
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
            return cons(head(f), xa_mtp_list(tail(f), sc, mlex, env, tpset))
        else:
            return cons(xa_mtp_call_head(head(f), sc, env), xa_mtp_list(tail(f), sc, mlex, env, tpset))

# Entry point for scope-aware macro-template expression walking with an initially empty type-parameter set.
def xa_mtp_expr(f, sc, mlex, env):
    return xa_mtp_expr_tp(f, sc, mlex, env, None)

# names a template defines itself (def/defun/defmacro heads at any depth): they belong to the use site
def xa_mtp_def_names(stk, sc):
    if (stk is None):
        return sc
    elif (pairp(head(stk)) is None):
        return xa_mtp_def_names(tail(stk), sc)
    else:
        x = head(stk)
        hd = head(x)
        hn = (string_downcase(str(hd)) if symbolp(hd) else "")
        sc2 = (
            xa_avl_put(string_downcase(str(xa_def_hdr_name(nth(1, x)))), True, sc)
            if ((al_equal(hn, "def") or
                    al_equal(hn, "defun") or
                    al_equal(hn, "def-") or
                    al_equal(hn, "defun-local") or
                    al_equal(hn, "defmacro")) and
                pairp(tail(x)) and
                (not (xa_def_hdr_name(nth(1, x)) is None)))
            else sc
        )
        return xa_mtp_def_names(cons(head(x), cons(tail(x), tail(stk))), sc2)

# Entry point for template hygiene rewriting; pre-seeds scope with names defined by the template so they
# stay use-site local.
def xa_mod_tpl_root(form, mlex, env):
    return xa_mtp_expr(form, xa_mtp_def_names([form], None), mlex, env)

# Element-by-element quasiquote rewriter for `__xa_vec_lit` bodies so literal `unquote`/`quasiquote` symbols
# inside vectors never hijack the tail spine.
def xa_mod_rw_qq_vec(xs, depth, lex, env, kstk):
    if (pairp(xs) is None):
        return xa_mod_rw_qq_cont(xs, lex, env, kstk)
    else:
        return xa_mod_rw_qq_eval(head(xs), depth, lex, env, cons([3, tail(xs), depth], kstk))

# Explicit-stack quasiquote rewriter for non-template data: leaves template structure untouched and
# qualifies depth-0 unquotes.
def xa_mod_rw_qq_eval(form, depth, lex, env, kstk):
    if (pairp(form) is None):
        return xa_mod_rw_qq_cont(form, lex, env, kstk)
    else:
        hd = head(form)
        tl = tail(form)
        if (symbolp(hd) and al_equal(string_downcase(str(hd)), "__xa_vec_lit")):
            return xa_mod_rw_qq_vec(tl, depth, lex, env, cons([1, hd], kstk))
        elif (symbolp(hd) and
            (al_equal(string_downcase(str(hd)), "unquote") or
                al_equal(string_downcase(str(hd)), "unquote-splicing")) and
            pairp(tl) and
            (tail(tl) is None)):
            if al_equal(depth, 0):
                return xa_mod_rw_qq_cont([hd, xa_mod_rw_expr(head(tl), lex, env)], lex, env, kstk)
            else:
                return xa_mod_rw_qq_eval(head(tl), (depth - 1), lex, env, cons([2, hd], kstk))
        elif (symbolp(hd) and
            al_equal(string_downcase(str(hd)), "quasiquote") and
            pairp(tl) and
            (tail(tl) is None)):
            return xa_mod_rw_qq_eval(head(tl), (depth + 1), lex, env, cons([2, hd], kstk))
        else:
            return xa_mod_rw_qq_eval(hd, depth, lex, env, cons([0, tl, depth], kstk))

# Continuation step of `xa-mod-rw-qq-eval` rebuilding rewritten quasiquote cons trees and nested unquote wrappers.
def xa_mod_rw_qq_cont(val, lex, env, kstk):
    if (kstk is None):
        return val
    else:
        fr = head(kstk)
        rem = tail(kstk)
        kind = head(fr)
        if al_equal(kind, 0):
            return xa_mod_rw_qq_eval(nth(1, fr), nth(2, fr), lex, env, cons([1, val], rem))
        elif al_equal(kind, 1):
            return xa_mod_rw_qq_cont(cons(nth(1, fr), val), lex, env, rem)
        elif al_equal(kind, 3):
            return xa_mod_rw_qq_vec(nth(1, fr), nth(2, fr), lex, env, cons([1, val], rem))
        else:
            return xa_mod_rw_qq_cont([nth(1, fr), val], lex, env, rem)

# macro-time code (a defmacro body, a macro-time helper copy) calls a flowing module helper through its
# macro-time copy `<mod>/__xa_mh_<name>`; the helper's own run-time definition is never altered
def xa_mod_rw_csym(s, lex, env, callp):
    r = xa_mod_rw_sym(s, lex, None, env)
    if (al_truthy(callp) and
        (not (nth(7, env) is None)) and
        (not (nth(0, env) is None)) and
        symbolp(s) and
        (not (s is None)) and
        (not (nth(10, env) is None))):
        nm = string_downcase(str(s))
        if ((xa_sb_has_p(nm, lex) is None) and
            (not (xa_sb_has_p(nm, nth(10, env)) is None)) and
            al_equal(string_downcase(str(r)), (nth(0, env) + ("/" + nm)))):
            return string_to_symbol((nth(0, env) + ("/__xa_mh_" + nm)))
        else:
            return r
    else:
        return r

# Main explicit-stack module-expression rewriter resolving imports, aliases, local defs, and hygienic
# macro-time templates.
def xa_mod_rw_expr_eval(expr, lex, env, kstk):
    if (pairp(expr) is None):
        if symbolp(expr):
            return xa_mod_rw_expr_cont(xa_mod_rw_csym(expr, lex, env, True), lex, env, kstk)
        else:
            return xa_mod_rw_expr_cont(expr, lex, env, kstk)
    elif (xa_mod_proper_list_p(tail(expr)) is None):
        return xa_mod_rw_expr_cont(expr, lex, env, kstk)
    else:
        hd = head(expr)
        args = tail(expr)
        if (symbolp(hd) is None):
            return xa_mod_rw_expr_list(expr, lex, env, kstk)
        else:
            hn = string_downcase(str(hd))
            if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                return xa_mod_rw_expr_cont((
                    [hd, xa_mtp_sym(head(args), None, env)]
                    if (al_equal(hn, "quote") and
                        (not (nth(7, env) is None)) and
                        pairp(args) and
                        al_truthy(xa_mfl_memq(expr, nth(8, env))))
                    else expr
                ), lex, env, kstk)
            elif al_equal(hn, "quasiquote"):
                if (pairp(args) and (tail(args) is None)):
                    return xa_mod_rw_expr_cont([
                        hd,
                        (
                            xa_mod_tpl_root(head(args), lex, env)
                            if ((not (nth(7, env) is None)) and al_truthy(xa_mfl_memq(expr, nth(8, env))))
                            else xa_mod_rw_qq_eval(head(args), 0, lex, env, None)
                        )
                    ], lex, env, kstk)
                else:
                    raise RuntimeError("Malformed quasiquote: expects 1 argument")
            elif al_equal(hn, "module"):
                raise RuntimeError("Module error: module must be at top level")
            elif al_equal(hn, "import"):
                raise RuntimeError("Module error: (import ...) is only allowed at top level or inside (module ...)")
            elif ((al_equal(hn, "let") or al_equal(hn, "let*") or al_equal(hn, "par-let")) and
                pairp(args) and
                al_truthy(xa_mod_bnds_pair_list_p(head(args)))):
                bnds = head(args)
                body = tail(args)
                if (bnds is None):
                    return xa_mod_rw_expr_list(body, lex, env, cons([1, [hd, None]], kstk))
                else:
                    b0 = head(bnds)
                    nlhs = xa_mod_rw_bnd_pair(b0, lex, None, env)
                    return xa_mod_rw_expr_eval(nth(1, b0), lex, env, cons([2, hd, None, tail(bnds), body, nlhs, lex, al_equal(hn, "let*"), lex], kstk))
            elif ((al_equal(hn, "mv-let") or al_equal(hn, "bind")) and
                pairp(args) and
                pairp(tail(args)) and
                al_truthy(xa_mod_proper_list_p(head(args)))):
                pr = xa_mod_rw_params(head(args), lex, env)
                return xa_mod_rw_expr_eval(nth(1, args), lex, env, cons([3, hd, nth(0, pr), tail(tail(args)), nth(1, pr)], kstk))
            elif (al_equal(hn, "lambda") and pairp(args) and al_truthy(xa_mod_proper_list_p(head(args)))):
                lh = xa_parse_lambda_hdr(args)
                pr = xa_mod_rw_params(nth(0, lh), lex, env)
                pfx = (
                    [hd, nth(0, pr), sym("->"), xa_mod_rw_type(nth(3, lh), xa_nth_safe(11, env), env)]
                    if al_truthy(nth(2, lh))
                    else [hd, nth(0, pr)]
                )
                return xa_mod_rw_expr_list(nth(4, lh), nth(1, pr), env, cons([1, pfx], kstk))
            elif (al_equal(hn, "case") and pairp(args) and al_truthy(xa_mod_all_proper_pairs_p(tail(args)))):
                return xa_mod_rw_expr_eval(head(args), lex, env, cons([4, hd, tail(args), lex], kstk))
            elif (al_equal(hn, "cond") and al_truthy(xa_mod_all_proper_pairs_p(args))):
                return xa_mod_rw_expr_cond(args, lex, env, kstk)
            elif (al_equal(hn, "match") and pairp(args) and al_truthy(xa_mod_all_proper_pairs_p(tail(args)))):
                return xa_mod_rw_expr_eval(head(args), lex, env, cons([6, hd, tail(args), lex], kstk))
            elif (al_equal(hn, "recv-match") and al_truthy(xa_mod_all_proper_pairs_p(args))):
                return xa_mod_rw_expr_matchcls(args, True, lex, env, cons([1, [hd]], kstk))
            elif (al_equal(hn, "if") or
                al_equal(hn, "and") or
                al_equal(hn, "or") or
                al_equal(hn, "progn") or
                al_equal(hn, "__xa_while") or
                al_equal(hn, "catch-return") or
                al_equal(hn, "return-val") or
                al_equal(hn, "values") or
                al_equal(hn, "with-arena") or
                al_equal(hn, "let") or
                al_equal(hn, "let*") or
                al_equal(hn, "par-let") or
                al_equal(hn, "mv-let") or
                al_equal(hn, "bind") or
                al_equal(hn, "lambda") or
                al_equal(hn, "case") or
                al_equal(hn, "cond") or
                al_equal(hn, "match") or
                al_equal(hn, "recv-match") or
                al_equal(hn, "future") or
                al_equal(hn, "->>")):
                return xa_mod_rw_expr_list(args, lex, env, cons([1, [hd]], kstk))
            elif al_equal(hn, "__xa_setq"):
                v = xa_mod_rw_sym(head(args), lex, None, env)
                return xa_mod_rw_expr_list(tail(args), lex, env, cons([1, [hd, v]], kstk))
            else:
                nhd = xa_mod_rw_csym(hd, lex, env, xa_mfl_memq(expr, nth(8, env)))
                return xa_mod_rw_expr_list(args, lex, env, cons([1, [nhd]], kstk))

# Explicit-stack helper rewriting every test and body expression of a `cond` form during module qualification.
def xa_mod_rw_expr_cond(cls, lex, env, kstk):
    if (cls is None):
        return xa_mod_rw_expr_cont([sym("cond")], lex, env, kstk)
    else:
        return xa_mod_rw_expr_list(head(cls), lex, env, cons([5, None, tail(cls), lex], cons([1, [sym("cond")]], kstk)))

# Explicit-stack helper rewriting `case` clause bodies during module qualification while keeping key datums literal.
def xa_mod_rw_expr_casecls(cls, lex, env, kstk):
    if (cls is None):
        return xa_mod_rw_expr_cont(None, lex, env, kstk)
    else:
        cl0 = head(cls)
        return xa_mod_rw_expr_list(tail(cl0), lex, env, cons([7, None, tail(cls), head(cl0), lex], kstk))

# Explicit-stack helper qualifying `match`/`recv-match` patterns, `:after` timeouts, and arm bodies with pattern scope.
def xa_mod_rw_expr_matchcls(cls, isrecv, lex, env, kstk):
    if (cls is None):
        return xa_mod_rw_expr_cont(None, lex, env, kstk)
    else:
        cl0 = head(cls)
        if (al_truthy(isrecv) and
            pairp(head(cl0)) and
            symbolp(head(head(cl0))) and
            al_equal(string_downcase(str(head(head(cl0)))), ":after")):
            a0 = head(cl0)
            return xa_mod_rw_expr_eval(nth(1, a0), lex, env, cons([9, None, tail(cls), tail(cl0), isrecv, lex], kstk))
        else:
            pr = xa_mod_pat_eval(head(cl0), None, env, lex, None)
            npat = head(pr)
            clex = tail(pr)
            return xa_mod_rw_expr_list(tail(cl0), clex, env, cons([8, None, tail(cls), npat, isrecv, lex], kstk))

# Continuation machine for `xa-mod-rw-expr-eval` reconstructing qualified `let*`, `mv-let`, `case`, `cond`,
# and `match` forms.
def xa_mod_rw_expr_cont(val, lex, env, kstk):
    if (kstk is None):
        return val
    else:
        fr = head(kstk)
        rem = tail(kstk)
        kind = head(fr)
        if al_equal(kind, 0):
            ndone = cons(val, nth(1, fr))
            todo = nth(2, fr)
            if (todo is None):
                return xa_mod_rw_expr_cont(reverse(ndone), lex, env, rem)
            else:
                return xa_mod_rw_expr_eval(head(todo), nth(3, fr), env, cons([0, ndone, tail(todo), nth(3, fr)], rem))
        elif al_equal(kind, 1):
            return xa_mod_rw_expr_cont(xa_append_fast(nth(1, fr), val), lex, env, rem)
        elif al_equal(kind, 2):
            hd = nth(1, fr)
            ndone = cons([nth(5, fr), val], nth(2, fr))
            btodo = nth(3, fr)
            body = nth(4, fr)
            curlex = nth(6, fr)
            isstar = nth(7, fr)
            baselex = nth(8, fr)
            vn = string_downcase(str(xa_mac_bnd_var([nth(5, fr), None])))
            nextlex = (xa_avl_put(vn, True, curlex) if al_truthy(isstar) else curlex)
            if (btodo is None):
                rbnds = reverse(ndone)
                f_lex = (nextlex if al_truthy(isstar) else xa_mod_lex_add_bnds(rbnds, baselex))
                return xa_mod_rw_expr_list(body, f_lex, env, cons([1, [hd, rbnds]], rem))
            else:
                bn = head(btodo)
                nlhs = xa_mod_rw_bnd_pair(bn, nextlex, None, env)
                return xa_mod_rw_expr_eval(nth(1, bn), nextlex, env, cons([2, hd, ndone, tail(btodo), body, nlhs, nextlex, isstar, baselex], rem))
        elif al_equal(kind, 3):
            return xa_mod_rw_expr_list(nth(3, fr), nth(4, fr), env, cons([1, [nth(1, fr), nth(2, fr), val]], rem))
        elif al_equal(kind, 4):
            return xa_mod_rw_expr_casecls(nth(2, fr), nth(3, fr), env, cons([1, [nth(1, fr), val]], rem))
        elif al_equal(kind, 5):
            ndone = cons(val, nth(1, fr))
            todo = nth(2, fr)
            if (todo is None):
                return xa_mod_rw_expr_cont(reverse(ndone), lex, env, rem)
            else:
                return xa_mod_rw_expr_list(head(todo), nth(3, fr), env, cons([5, ndone, tail(todo), nth(3, fr)], rem))
        elif al_equal(kind, 6):
            return xa_mod_rw_expr_matchcls(nth(2, fr), None, nth(3, fr), env, cons([1, [nth(1, fr), val]], rem))
        elif al_equal(kind, 7):
            ncl = cons(nth(3, fr), val)
            ndone = cons(ncl, nth(1, fr))
            todo = nth(2, fr)
            if (todo is None):
                return xa_mod_rw_expr_cont(reverse(ndone), lex, env, rem)
            else:
                nxt = head(todo)
                return xa_mod_rw_expr_list(tail(nxt), nth(4, fr), env, cons([7, ndone, tail(todo), head(nxt), nth(4, fr)], rem))
        elif al_equal(kind, 8):
            ncl = cons(nth(3, fr), val)
            ndone = cons(ncl, nth(1, fr))
            todo = nth(2, fr)
            if (todo is None):
                return xa_mod_rw_expr_cont(reverse(ndone), lex, env, rem)
            else:
                nxt = head(todo)
                if (al_truthy(nth(4, fr)) and
                    pairp(head(nxt)) and
                    symbolp(head(head(nxt))) and
                    al_equal(string_downcase(str(head(head(nxt)))), ":after")):
                    return xa_mod_rw_expr_eval(nth(1, head(nxt)), nth(5, fr), env, cons([9, ndone, tail(todo), tail(nxt), True, nth(5, fr)], rem))
                else:
                    pr = xa_mod_pat_eval(head(nxt), None, env, nth(5, fr), None)
                    return xa_mod_rw_expr_list(tail(nxt), tail(pr), env, cons([8, ndone, tail(todo), head(pr), nth(4, fr), nth(5, fr)], rem))
        else:
            abody = xa_mod_rw_exprs(nth(3, fr), nth(5, fr), env)
            ncl = cons([sym(":after"), val], abody)
            ndone = cons(ncl, nth(1, fr))
            todo = nth(2, fr)
            if (todo is None):
                return xa_mod_rw_expr_cont(reverse(ndone), lex, env, rem)
            else:
                nxt = head(todo)
                pr = xa_mod_pat_eval(head(nxt), None, env, nth(5, fr), None)
                return xa_mod_rw_expr_list(tail(nxt), tail(pr), env, cons([8, ndone, tail(todo), head(pr), True, nth(5, fr)], rem))

# Entry point qualifying all module-scoped references in an expression under a given lexical scope.
def xa_mod_rw_expr(expr, lex, env):
    return xa_mod_rw_expr_eval(expr, lex, env, None)

# Qualifies a list of expressions under a shared lexical scope during module expansion.
def xa_mod_rw_exprs(xs, lex, env):
    if (xs is None):
        return None
    else:
        return xa_mod_rw_exprs_loop(xs, lex, env, None)

# Tail-recursive driver applying `xa-mod-rw-expr` across a list of expressions.
def xa_mod_rw_exprs_loop(xs, lex, env, acc):
    if (xs is None):
        return reverse(acc)
    else:
        return xa_mod_rw_exprs_loop(tail(xs), lex, env, cons(xa_mod_rw_expr(head(xs), lex, env), acc))

# Adds all parameter names of a `defun`/`lambda` to the lexical scope AVL set before rewriting predicates and bodies
# (stopping at a bare-symbol or dotted parameter tail, which the post-expansion shape check rejects).
def xa_mod_param_lex_loop(ps, lex):
    if (not pairp(ps)):
        return lex
    else:
        p = head(ps)
        nm = string_downcase((str(head(p)) if pairp(p) else str(p)))
        return xa_mod_param_lex_loop(tail(ps), xa_avl_put(nm, True, lex))

# Qualifies parameter type annotations and optional refinement predicates while building the rewritten parameter list;
# a bare-symbol or dotted parameter tail is kept verbatim so the post-expansion shape check still reports it.
def xa_mod_rw_params_loop(ps, lex, env, acc):
    if (ps is None):
        return [reverse(acc), lex]
    elif (not pairp(ps)):
        return [xa_rev_prepend(acc, ps), lex]
    else:
        return xa_mod_rw_params_loop(tail(ps), lex, env, cons(xa_mod_rw_param_spec(head(ps), lex, env), acc))

# Qualifies one `(x T [pred])` parameter's type and refinement predicate, keeping any other shape verbatim (`(x)`,
# `(x . T)`, extra elements, a dotted tail) so the post-expansion checks reject it exactly as in a module-free program.
def xa_mod_rw_param_spec(p, lex, env):
    if (pairp(p) and pairp(tail(p))):
        nt = xa_mod_rw_type(nth(1, p), xa_nth_safe(11, env), env)
        tl = tail(tail(p))
        if pairp(tl):
            return cons(head(p), cons(nt, cons(xa_mod_rw_expr(head(tl), lex, env), tail(tl))))
        else:
            return cons(head(p), cons(nt, tl))
    else:
        return p

# Qualifies a parameter list and returns `(rewritten-params extended-lex-scope)` with parameters in scope
# for predicates.
def xa_mod_rw_params(ps, lex, env):
    nlex = xa_mod_param_lex_loop(ps, lex)
    return xa_mod_rw_params_loop(ps, nlex, env, None)

# Qualifies leading `requires`/`ensures`/`decreases` clauses (adding `result` to scope for `ensures`) and
# the function body.
def xa_mod_rw_contracts_body(xs, lex, env, acc):
    if (xs is None):
        return reverse(acc)
    else:
        f = head(xs)
        if ((not (tail(xs) is None)) and pairp(f) and symbolp(head(f))):
            hn = string_downcase(str(head(f)))
            if al_equal(hn, "ensures"):
                elex = xa_avl_put("result", True, lex)
                return xa_mod_rw_contracts_body(tail(xs), lex, env, cons(cons(head(f), xa_mod_rw_exprs(tail(f), elex, env)), acc))
            elif (al_equal(hn, "requires") or al_equal(hn, "decreases")):
                return xa_mod_rw_contracts_body(tail(xs), lex, env, cons(cons(head(f), xa_mod_rw_exprs(tail(f), lex, env)), acc))
            else:
                return xa_mod_rw_exprs_rev(xs, lex, env, acc)
        else:
            return xa_mod_rw_exprs_rev(xs, lex, env, acc)

# Tail-recursively qualifies remaining body forms onto an existing reversed accumulator.
def xa_mod_rw_exprs_rev(xs, lex, env, acc):
    if (xs is None):
        return reverse(acc)
    else:
        return xa_mod_rw_exprs_rev(tail(xs), lex, env, cons(xa_mod_rw_expr(head(xs), lex, env), acc))

# Merges local module type arities with unqualified imported exported types into one lookup map.
def xa_mod_all_types_env(env):
    typmap = nth(2, env)
    unqual = nth(4, env)
    modmap = nth(6, env)
    return xa_mod_collect_typs_unqual(xa_avl_keys_stk([unqual], None), unqual, modmap, typmap)

# Populates an AVL map with generic arities of all unqualified imported exported types.
def xa_mod_collect_typs_unqual(ks, unqual, modmap, acc):
    if (ks is None):
        return acc
    else:
        k = head(ks)
        tmod = head(tail(xa_avl_get(k, unqual)))
        ar = xa_mod_exported_type_arity(tmod, k, modmap)
        if (not (ar is None)):
            return xa_mod_collect_typs_unqual(tail(ks), unqual, modmap, xa_avl_put(k, ar, acc))
        else:
            return xa_mod_collect_typs_unqual(tail(ks), unqual, modmap, acc)

# Resolves the declared generic type-parameter arity of a bare or alias-qualified type symbol in the
# current module env.
def xa_mod_type_arity(t0, env):
    if (symbolp(t0) is None):
        return None
    else:
        nm = string_downcase(str(t0))
        sl = xa_mod_last_slash(nm, 0, -1)
        if (sl < 0):
            typmap = xa_mod_all_types_env(env)
            thit = xa_avl_get(nm, typmap)
            if (not (thit is None)):
                return tail(thit)
            else:
                tophit = xa_avl_get(nm, xa_nth_safe(12, env))
                if (tophit is None):
                    return None
                else:
                    return tail(tophit)
        else:
            pfx = al_sub(nm, 0, sl)
            mem = al_sub(nm, (sl + 1), al_len(nm))
            ahit = xa_avl_get(pfx, nth(5, env))
            if (ahit is None):
                return None
            else:
                rec = tail(ahit)
                tm = nth(0, rec)
                if ((xa_sb_has_p(mem, nth(2, rec)) is None) or (xa_sb_has_p(mem, nth(1, rec)) is None)):
                    return None
                else:
                    return xa_mod_exported_type_arity(tm, mem, nth(6, env))

# Qualifies a `->` return annotation, distinguishing generic type args from `(Type (pred result ...))` refinements.
def xa_mod_rw_ret_sig(rawret, lex, env):
    typmap = xa_mod_all_types_env(env)
    fntps = xa_nth_safe(11, env)
    if (pairp(rawret) and
        al_truthy(xa_proper_list_p(rawret)) and
        pairp(tail(rawret)) and
        (tail(tail(rawret)) is None)):
        t0 = head(rawret)
        p0 = nth(1, rawret)
        res_is_tp = (al_bool((not (fntps is None))) and al_bool((not (xa_sb_has_p("result", fntps) is None))))
        ment_res = (xa_ret_mentions_result_p(p0) if (res_is_tp is None) else None)
        if (pairp(p0) is None):
            return xa_mod_rw_type(rawret, fntps, env)
        elif symbolp(t0):
            ts = string_downcase(str(t0))
            if (al_equal(ts, "values") or
                al_equal(ts, "fn") or
                al_equal(ts, "struct") or
                al_equal(ts, "?") or
                al_equal(ts, "tuple")):
                return xa_mod_rw_type(rawret, fntps, env)
            else:
                ar = xa_mod_type_arity(t0, env)
                if (((not (ar is None)) and al_equal(ar, 1) and (ment_res is None)) or
                    ((al_equal(ts, "list") or
                            al_equal(ts, "vec") or
                            al_equal(ts, "pvec") or
                            al_equal(ts, "!vec") or
                            al_equal(ts, "future") or
                            al_equal(ts, "pid")) and
                        (ment_res is None) and
                        (xa_ret_pred_head_ctx_p(p0, [sym("env"), env]) is None))):
                    return xa_mod_rw_type(rawret, fntps, env)
                else:
                    return [xa_mod_rw_type(t0, fntps, env), xa_mod_rw_expr(p0, xa_avl_put("result", True, lex), env)]
        else:
            return [xa_mod_rw_type(t0, fntps, env), xa_mod_rw_expr(p0, xa_avl_put("result", True, lex), env)]
    else:
        return xa_mod_rw_type(rawret, fntps, env)

# Qualifies field type annotations on a `struct`/`defstruct` or ADT variant while preserving generic type parameters.
# Extra spec elements and an improper tail are kept verbatim, so the field validator still rejects them after expansion.
def xa_mod_rw_struct_fields(fields, tpset, env, acc):
    if (fields is None):
        return reverse(acc)
    elif (not pairp(fields)):
        return xa_rev_prepend(acc, fields)
    else:
        sp = head(fields)
        if (pairp(sp) and pairp(tail(sp))):
            return xa_mod_rw_struct_fields(tail(fields), tpset, env, cons(cons(head(sp), cons(xa_mod_rw_type(nth(1, sp), tpset, env), tail(tail(sp)))), acc))
        else:
            return xa_mod_rw_struct_fields(tail(fields), tpset, env, cons(sp, acc))

# Qualifies ADT variant constructor names with the current module prefix and qualifies each variant's field types,
# keeping malformed variants and an improper variant tail verbatim for the post-expansion `data` validator.
def xa_mod_rw_data_vars(vars, curmod, tpset, env, acc):
    if (vars is None):
        return reverse(acc)
    elif (not pairp(vars)):
        return xa_rev_prepend(acc, vars)
    else:
        v = head(vars)
        if symbolp(v):
            vn = string_downcase(str(v))
            nv = (v if (curmod is None) else string_to_symbol((curmod + ("/" + vn))))
            return xa_mod_rw_data_vars(tail(vars), curmod, tpset, env, cons(nv, acc))
        elif pairp(v):
            vn = string_downcase(str(head(v)))
            nv = (head(v) if (curmod is None) else string_to_symbol((curmod + ("/" + vn))))
            rfs = xa_mod_rw_struct_fields(tail(v), tpset, env, None)
            return xa_mod_rw_data_vars(tail(vars), curmod, tpset, env, cons(cons(nv, rfs), acc))
        else:
            return xa_mod_rw_data_vars(tail(vars), curmod, tpset, env, cons(v, acc))

# Qualifies a top-level `struct`/`data` header symbol (or generic `(Name T...)` head) with the current module prefix.
def xa_mod_rw_top_hdr(hdr, curmod):
    if (curmod is None):
        return hdr
    elif symbolp(hdr):
        return string_to_symbol((curmod + ("/" + string_downcase(str(hdr)))))
    else:
        return cons(string_to_symbol((curmod + ("/" + string_downcase(str(head(hdr)))))), tail(hdr))

# Attaches a function-scoped type-parameter set to slot 11 of a module rewrite environment so `tparams` stay unprefixed.
def xa_mod_env_with_tpset(env, tpset):
    return [
        xa_nth_safe(0, env),
        xa_nth_safe(1, env),
        xa_nth_safe(2, env),
        xa_nth_safe(3, env),
        xa_nth_safe(4, env),
        xa_nth_safe(5, env),
        xa_nth_safe(6, env),
        xa_nth_safe(7, env),
        xa_nth_safe(8, env),
        xa_nth_safe(9, env),
        xa_nth_safe(10, env),
        tpset,
        xa_nth_safe(12, env),
        xa_nth_safe(13, env)
    ]

# Resolves the trait names of one `(a Ord ...)` constrained type parameter of a `def` header in the module's
# scope, so a generic constrained by a module trait names the one canonical trait `m/Ord`.
def xa_mod_rw_hdr_tnames(ts, env, acc):
    if (ts is None):
        return reverse(acc)
    elif (not pairp(ts)):
        return xa_rev_prepend(acc, ts)
    else:
        return xa_mod_rw_hdr_tnames(tail(ts), env, cons((xa_mod_rw_sym(head(ts), None, None, env) if symbolp(head(ts)) else head(ts)), acc))

# Resolves the trait constraints of one header type parameter, leaving a plain or malformed one untouched.
def xa_mod_rw_hdr_tcon(p, env):
    if (pairp(p) and al_truthy(xa_proper_list_p(p)) and symbolp(head(p)) and pairp(tail(p))):
        return cons(head(p), xa_mod_rw_hdr_tnames(tail(p), env, None))
    else:
        return p

# Resolves every trait constraint of a `(f (a Ord) !e)` generic header; a plain `f` header has none.
def xa_mod_rw_hdr_tcons(ps, env, acc):
    if (ps is None):
        return reverse(acc)
    elif (not pairp(ps)):
        return xa_rev_prepend(acc, ps)
    else:
        return xa_mod_rw_hdr_tcons(tail(ps), env, cons(xa_mod_rw_hdr_tcon(head(ps), env), acc))

# Resolves the trait constraints of a definition header before it is qualified.
def xa_mod_rw_def_hdr_cons(hdr, env):
    if (pairp(hdr) and al_truthy(xa_proper_list_p(hdr)) and symbolp(head(hdr))):
        return cons(head(hdr), xa_mod_rw_hdr_tcons(tail(hdr), env, None))
    else:
        return hdr

# Rewrites a `def`/`defun` form: qualifies its name, marks non-exported module defs `defun-local`, and
# qualifies signature/body.
def xa_mod_rw_def_form(f, env):
    curmod = nth(0, env)
    hn = string_downcase(str(head(f)))
    hdr = nth(1, f)
    isgen = pairp(hdr)
    hinfo = (xa_parse_fn_hdr(hdr, "Function error") if al_truthy(isgen) else None)
    lowfn = (nth(0, hinfo) if al_truthy(isgen) else string_downcase(str(hdr)))
    nhdr = xa_mod_rw_top_hdr(xa_mod_rw_def_hdr_cons(hdr, env), curmod)
    env1 = (
        xa_mod_env_with_tpset(env, xa_str_list_to_avl(nth(2, hinfo), None))
        if al_truthy(isgen)
        else env
    )
    expmap = (None if (curmod is None) else nth(0, tail(xa_avl_get(curmod, nth(6, env)))))
    isloc = (
        al_equal(hn, "def-") or
        (
            al_equal(hn, "defun-local") or
            (al_bool((not (curmod is None))) and al_bool((xa_sb_has_p(lowfn, expmap) is None)))
        )
    )
    outhd = (sym("defun-local") if al_truthy(isloc) else sym("defun"))
    pr = xa_mod_rw_params(nth(2, f), None, env1)
    nparams = nth(0, pr)
    lex0 = nth(1, pr)
    sig = xa_split_defun_sig(tail(tail(tail(f))))
    hasret = nth(0, sig)
    nret = (xa_mod_rw_ret_sig(nth(1, sig), lex0, env1) if al_truthy(hasret) else None)
    hascap = nth(2, sig)
    rawcap = nth(3, sig)
    nbody = xa_mod_rw_contracts_body(nth(4, sig), lex0, env1, None)
    withcap = (cons(rawcap, nbody) if al_truthy(hascap) else nbody)
    nrest = (cons(sym("->"), cons(nret, withcap)) if al_truthy(hasret) else withcap)
    return cons(outhd, cons(nhdr, cons(nparams, nrest)))

# Copies module type-arity entries into a temporary `__typ_decl:` AVL table for `xa-mac-struct-fields-in-with`.
def xa_mod_put_tdecls(ks, typmap, stbl):
    if (ks is None):
        return stbl
    else:
        k = head(ks)
        thit = xa_avl_get(k, typmap)
        ar = (0 if (thit is None) else tail(thit))
        return xa_mod_put_tdecls(tail(ks), typmap, xa_avl_put(("__typ_decl:" + k), [True, ar, None], stbl))

# Collects `defmacro` parameter names (including dotted rest args, ignoring `&rest`) into the macro's lexical scope.
def xa_mod_mac_param_lex(ps, lex):
    if (ps is None):
        return lex
    elif symbolp(ps):
        return xa_avl_put(string_downcase(str(ps)), True, lex)
    elif pairp(ps):
        p = head(ps)
        if (symbolp(p) and (al_equal(string_downcase(str(p)), "&rest") is None)):
            return xa_mod_mac_param_lex(tail(ps), xa_avl_put(string_downcase(str(p)), True, lex))
        else:
            return xa_mod_mac_param_lex(tail(ps), lex)
    else:
        return lex

# the same environment in macro-time mode: templates are qualified and flowing helpers are called through their copies
def xa_mod_env_mt(env):
    return [
        nth(0, env),
        nth(1, env),
        nth(2, env),
        nth(3, env),
        nth(4, env),
        nth(5, env),
        nth(6, env),
        True,
        nth(8, env),
        nth(9, env),
        nth(10, env),
        xa_nth_safe(11, env),
        xa_nth_safe(12, env),
        xa_nth_safe(13, env)
    ]

# names of the module's function definitions that some flowing position names (they get a macro-time copy)
def xa_mfl_copyset(forms, fv, acc):
    if (pairp(forms) is None):
        return acc
    else:
        f = head(forms)
        fn0 = (xa_def_hdr_name(nth(1, f)) if (pairp(f) and pairp(tail(f))) else None)
        return xa_mfl_copyset(tail(forms), fv, (
            xa_avl_put(string_downcase(str(fn0)), True, acc)
            if (pairp(f) and
                symbolp(head(f)) and
                (not (fn0 is None)) and
                pairp(tail(tail(f))) and
                al_truthy((
                    lambda hn:
                        (
                            al_equal(hn, "def") or
                            (al_equal(hn, "defun") or (al_equal(hn, "def-") or al_equal(hn, "defun-local")))
                        )
                )(string_downcase(str(head(f))))) and
                (not (xa_sb_has_p(string_downcase(str(fn0)), fv) is None)))
            else acc
        ))

# the macro-time copy of a flowing helper definition: same source, qualified templates, copy-calling, fresh name
def xa_mod_rw_def_copy(f, env):
    curmod = nth(0, env)
    hdr = nth(1, f)
    fn0 = xa_def_hdr_name(hdr)
    lowfn = ("" if (fn0 is None) else string_downcase(str(fn0)))
    if ((not (curmod is None)) and
        (not (fn0 is None)) and
        (not (xa_sb_has_p(lowfn, nth(10, env)) is None))):
        mhsym = string_to_symbol(("__xa_mh_" + lowfn))
        mhhdr = (cons(mhsym, tail(hdr)) if pairp(hdr) else mhsym)
        cf = xa_mod_rw_def_form(cons(head(f), cons(mhhdr, tail(tail(f)))), xa_mod_env_mt(env))
        return cons(sym("defun-local"), tail(cf))
    else:
        return None

# Qualifies a `defmacro` name and rewrites its body in macro-time hygiene mode (`xa-mod-env-mt`).
def xa_mod_rw_defmacro_form(f, env):
    if ((xa_proper_list_p(f) is None) or (xa_list_len(f) < 4) or (symbolp(nth(1, f)) is None)):
        raise RuntimeError("Malformed defmacro: expected (defmacro name (params...) body...)")
    else:
        curmod = nth(0, env)
        fnm = nth(1, f)
        lowfn = string_downcase(str(fnm))
        nfnm = (fnm if (curmod is None) else string_to_symbol((curmod + ("/" + lowfn))))
        ps = nth(2, f)
        lex0 = xa_mod_mac_param_lex(ps, None)
        env2 = (
            env
            if ((curmod is None) and (nth(4, env) is None) and (nth(5, env) is None))
            else xa_mod_env_mt(env)
        )
        nbody = xa_mod_rw_exprs_rev(tail(tail(tail(f))), lex0, env2, None)
        return cons(sym("defmacro"), cons(nfnm, cons(ps, nbody)))

# Qualifies the name a `trait` declaration binds inside a module (`Ord` -> `m/Ord`). A declared name is a
# binder, never a reference, so a `/` written by hand is rejected with the trait pass's own diagnostic: a
# qualified binder would otherwise claim a name another module owns.
def xa_mod_rw_trait_name(s, curmod):
    nm = string_downcase(str(s))
    if (string_find(nm, "/", 0) >= 0):
        raise RuntimeError(("Trait error: invalid trait name " + nm))
    elif (curmod is None):
        return string_to_symbol(nm)
    else:
        return string_to_symbol((curmod + ("/" + nm)))

# Qualifies a method name a `trait` or `impl` block declares inside a module (`cmp` -> `m/cmp`). An impl of
# another module's trait defines its methods under the module writing it, which is what keeps each impl body
# with the privacy of its own module; a `/` written by hand is rejected as in a trait declaration.
def xa_mod_rw_method_name(s, curmod, tdisp):
    nm = string_downcase(str(s))
    if (string_find(nm, "/", 0) >= 0):
        raise RuntimeError(("Trait error: invalid method name " + (nm + (" in trait " + tdisp))))
    elif (curmod is None):
        return string_to_symbol(nm)
    else:
        return string_to_symbol((curmod + ("/" + nm)))

# Collects the type-parameter names of a `(Name a)` trait header into a lexical set, so the trait's own type
# parameter stays unqualified in every method signature.
def xa_mod_tp_set(ps, acc):
    if (pairp(ps) is None):
        return acc
    else:
        return xa_mod_tp_set(tail(ps), (xa_avl_put(string_downcase(str(head(ps))), True, acc) if symbolp(head(ps)) else acc))

# Qualifies the `requires` / `ensures` / `decreases` clauses that may follow a trait method's signature (no body
# follows them, so unlike a function's contracts every remaining clause is one).
def xa_mod_rw_trait_ctrs(cs, lex, env, acc):
    if (pairp(cs) is None):
        return reverse(acc)
    else:
        c = head(cs)
        if (pairp(c) and symbolp(head(c)) and al_truthy(xa_proper_list_p(c))):
            elex = (xa_avl_put("result", True, lex) if al_equal(string_downcase(str(head(c))), "ensures") else lex)
            return xa_mod_rw_trait_ctrs(tail(cs), lex, env, cons(cons(head(c), xa_mod_rw_exprs(tail(c), elex, env)), acc))
        else:
            return xa_mod_rw_trait_ctrs(tail(cs), lex, env, cons(c, acc))

# Qualifies the `-> R [!eff] [contracts ...]` tail of one trait method signature, leaving a malformed tail for
# the trait validator to report.
def xa_mod_rw_trait_msig(rest, lex, env):
    if ((
        pairp(rest) and
        (symbolp(head(rest)) and (al_equal(str(head(rest)), "->") and pairp(tail(rest))))
    ) is None):
        return rest
    else:
        nret = xa_mod_rw_type(nth(1, rest), xa_nth_safe(11, env), env)
        tail_2 = tail(tail(rest))
        has = (xa_tr_cap_spec_p(head(tail_2)) if pairp(tail_2) else None)
        ctrs = xa_mod_rw_trait_ctrs((tail(tail_2) if al_truthy(has) else tail_2), lex, env, None)
        wcap = (cons(head(tail_2), ctrs) if al_truthy(has) else ctrs)
        return cons(head(rest), cons(nret, wcap))

# Qualifies one `(m ((x a) ...) -> R ...)` trait method declaration: its name becomes a member of the enclosing
# module and every type and contract expression is resolved in the module's scope. A Wave-T11 default method
# `(def le ((x a) (y a)) -> bool ...)` is qualified like an impl method, so the module prefix lands on the
# method name (`m/le`, a real exported member) and never on the `def` keyword that heads the entry.
def xa_mod_rw_trait_method(m, curmod, tpset, env, tdisp):
    if (xa_tr_chk_trait_entry(m, tdisp) is None):
        return m
    elif al_truthy(xa_mod_trait_def_entry_p(m)):
        return xa_mod_rw_impl_method(m, curmod, xa_mod_env_with_tpset(env, tpset), tdisp)
    elif ((
        (
            (
                (pairp(tail(m)) if al_truthy(xa_proper_list_p(m)) else None)
                if (not (head(m) is None))
                else None
            )
            if symbolp(head(m))
            else None
        )
        if pairp(m)
        else None
    ) is None):
        return m
    else:
        nm = xa_mod_rw_method_name(head(m), curmod, tdisp)
        env1 = xa_mod_env_with_tpset(env, tpset)
        pr = xa_mod_rw_params(nth(1, m), None, env1)
        nsig = xa_mod_rw_trait_msig(tail(tail(m)), nth(1, pr), env1)
        return cons(nm, cons(nth(0, pr), nsig))

# Qualifies every method declaration of one trait, parsing an optional `:super <spec>` clause rather than
# mistaking the keyword's spec for a method declaration. The spec's trait names resolve in the module's own
# scope, so `:super (Eq a)` written inside `(module m ...)` becomes `:super (m/Eq a)` and `:super (m1/Eq a)`
# keeps the one canonical identity of the imported trait; `((Eq a) (Show a))` resolves each entry. Neither the
# `:super` keyword nor any entry of its spec is ever qualified as a trait method.
def xa_mod_rw_trait_methods(ms, curmod, tpset, env, tdisp, acc):
    if (pairp(ms) is None):
        return reverse(acc)
    elif (al_truthy(xa_tr_super_kw_p(head(ms))) and pairp(tail(ms))):
        return xa_mod_rw_trait_methods(tail(tail(ms)), curmod, tpset, env, tdisp, cons(xa_mod_rw_super_spec(nth(1, ms), env), cons(head(ms), acc)))
    else:
        return xa_mod_rw_trait_methods(tail(ms), curmod, tpset, env, tdisp, cons(xa_mod_rw_trait_method(head(ms), curmod, tpset, env, tdisp), acc))

# Resolves the trait names of a `:super` clause spec in the module's scope. A single `(Eq a)` entry and the
# `((Eq a) (Show a))` list of several are told apart exactly as `xa-tr-split-super` tells them apart, by
# whether the spec's first element is the trait name or a nested entry; a malformed spec is left for the
# trait validator to report.
def xa_mod_rw_super_spec(spec, env):
    if ((xa_proper_list_p(spec) if pairp(spec) else None) is None):
        return spec
    elif symbolp(head(spec)):
        return xa_mod_rw_super_entry(spec, env)
    else:
        return xa_mod_rw_super_list(spec, env, None)

# Resolves each entry of a multi-supertrait `:super` spec.
def xa_mod_rw_super_list(es, env, acc):
    if (es is None):
        return reverse(acc)
    elif (not pairp(es)):
        return xa_rev_prepend(acc, es)
    else:
        return xa_mod_rw_super_list(tail(es), env, cons(xa_mod_rw_super_entry(head(es), env), acc))

# Resolves one `(Super a)` entry of a `:super` clause: only the trait name is qualified, the declaring trait's
# own type parameter stays exactly as written.
def xa_mod_rw_super_entry(e, env):
    if (pairp(e) and al_truthy(xa_proper_list_p(e)) and symbolp(head(e)) and (not (head(e) is None))):
        return cons(xa_mod_rw_sym(head(e), None, None, env), tail(e))
    else:
        return e

# Qualifies a `(trait (Name a) ...)` declaration written inside `(module m ...)`: the trait becomes `m/Name` and
# each method `m/<method>`, the names an importer of `m` reaches them by, so a trait is exported, kept private
# and aliased exactly as a struct or a function of the same module is.
def xa_mod_rw_trait_form(f, env):
    curmod = nth(0, env)
    hdr = (nth(1, f) if pairp(tail(f)) else None)
    _sh = (
        True
        if (al_truthy(xa_proper_list_p(f)) and
            pairp(hdr) and
            al_truthy(xa_proper_list_p(hdr)) and
            symbolp(head(hdr)))
        else raise_err("Trait error: expected (trait (Name a) (method ((x a) ...) -> R) ...)")
    )
    tdisp = string_downcase(str(head(hdr)))
    nname = xa_mod_rw_trait_name(head(hdr), curmod)
    tpset = xa_mod_tp_set(tail(hdr), None)
    nms = xa_mod_rw_trait_methods(tail(tail(f)), curmod, tpset, env, tdisp, None)
    return cons(head(f), cons(cons(nname, tail(hdr)), nms))

# Qualifies one `(def method ((x T) ...) -> R body)` of an impl block: the method name is qualified by the
# module writing the impl, and its signature, contracts and body are resolved in that module's scope.
def xa_mod_rw_impl_method(d, curmod, env, tdisp):
    if ((
        (
            (
                (
                    (
                        pairp(tail(d)) and
                        (symbolp(nth(1, d)) and (al_bool((not (nth(1, d) is None))) and pairp(tail(tail(d)))))
                    )
                    if al_truthy(xa_str_in(string_downcase(str(head(d))), "def", "defun"))
                    else None
                )
                if al_truthy(xa_proper_list_p(d))
                else None
            )
            if symbolp(head(d))
            else None
        )
        if pairp(d)
        else None
    ) is None):
        return d
    else:
        nm = xa_mod_rw_method_name(nth(1, d), curmod, tdisp)
        pr = xa_mod_rw_params(nth(2, d), None, env)
        lex = nth(1, pr)
        sig = xa_split_defun_sig(tail(tail(tail(d))))
        hasret = nth(0, sig)
        nret = (xa_mod_rw_ret_sig(nth(1, sig), lex, env) if al_truthy(hasret) else None)
        hascap = nth(2, sig)
        nbody = xa_mod_rw_contracts_body(nth(4, sig), lex, env, None)
        withcap = (cons(nth(3, sig), nbody) if al_truthy(hascap) else nbody)
        nrest = (cons(sym("->"), cons(nret, withcap)) if al_truthy(hasret) else withcap)
        return cons(head(d), cons(nm, cons(nth(0, pr), nrest)))

# Qualifies every method of one impl block.
def xa_mod_rw_impl_methods(ds, curmod, env, tdisp, acc):
    if (pairp(ds) is None):
        return reverse(acc)
    else:
        return xa_mod_rw_impl_methods(tail(ds), curmod, env, tdisp, cons(xa_mod_rw_impl_method(head(ds), curmod, env, tdisp), acc))

# Qualifies an `(impl ...)` declaration, concrete or parameterized. The two spellings are told apart by the
# one shared predicate Pass A uses (`xa-tr-pimpl-form-p`), so module flattening and trait lowering can never
# disagree about which shape a form has.
def xa_mod_rw_impl_form(f, env):
    if al_truthy(xa_tr_pimpl_form_p(f)):
        return xa_mod_rw_pimpl_form(f, env)
    else:
        return xa_mod_rw_cimpl_form(f, env)

# Qualifies a concrete `(impl (Trait Type) ...)` declaration: the trait name resolves through the module's own
# declarations and imports to the one canonical identity `m/Trait` (rejecting a trait module `m` keeps private),
# and the target type through the same type scope every signature uses, so one `(trait, type)` pair names one
# impl across the whole program wherever either side was declared.
def xa_mod_rw_cimpl_form(f, env):
    curmod = nth(0, env)
    hdr = (nth(1, f) if pairp(tail(f)) else None)
    _sh = (
        True
        if (al_truthy(xa_proper_list_p(f)) and
            pairp(hdr) and
            al_truthy(xa_proper_list_p(hdr)) and
            symbolp(head(hdr)) and
            pairp(tail(hdr)) and
            (tail(tail(hdr)) is None))
        else raise_err("Impl error: expected (impl (Trait Type) (def method ((x T) ...) -> R body) ...)")
    )
    tdisp = string_downcase(str(head(hdr)))
    ntr = xa_mod_rw_sym(head(hdr), None, None, env)
    nty = xa_mod_rw_type(nth(1, hdr), None, env)
    nds = xa_mod_rw_impl_methods(tail(tail(f)), curmod, env, tdisp, None)
    return cons(head(f), cons([ntr, nty], nds))

# Qualifies a parameterized `(impl ((a Trait) ...) (Trait (C a ...)) (def method ...) ...)` declaration, the
# bare `(impl (a) ...)` spelling of an unconstrained parameter included. The impl's own type parameters are
# put in scope first, so they stay unqualified in the target type and in every method signature, while each
# constraint trait, the header trait and the target constructor resolve exactly as in a concrete impl. Before
# Wave-T11 this form fell into the concrete shape check and failed any program that declared a module.
def xa_mod_rw_pimpl_form(f, env):
    curmod = nth(0, env)
    tpsraw = nth(1, f)
    hdr = nth(2, f)
    _sh = (
        True
        if (al_truthy(xa_proper_list_p(f)) and
            al_truthy(xa_proper_list_p(tpsraw)) and
            al_truthy(xa_proper_list_p(hdr)) and
            symbolp(head(hdr)) and
            pairp(tail(hdr)) and
            (tail(tail(hdr)) is None))
        else raise_err("Impl error: expected (impl ((a Trait) ...) (Trait (C a ...)) (def method ...) ...)")
    )
    tpset = xa_mod_pimpl_tp_set(tpsraw, xa_nth_safe(11, env))
    env1 = xa_mod_env_with_tpset(env, tpset)
    tdisp = string_downcase(str(head(hdr)))
    ntps = xa_mod_rw_pimpl_tps(tpsraw, env, None)
    ntr = xa_mod_rw_sym(head(hdr), None, None, env)
    nty = xa_mod_rw_type(nth(1, hdr), tpset, env1)
    nds = xa_mod_rw_impl_methods(tail(tail(tail(f))), curmod, env1, tdisp, None)
    return cons(head(f), cons(ntps, cons([ntr, nty], nds)))

# Collects the type-parameter names a parameterized impl declares, the bare `a` and the constrained
# `(a Trait ...)` spellings alike, onto the enclosing type-parameter scope.
def xa_mod_pimpl_tp_set(ps, acc):
    if (pairp(ps) is None):
        return acc
    else:
        return xa_mod_pimpl_tp_set(tail(ps), (
            lambda p:
                (xa_avl_put(string_downcase(str(p)), True, acc) if (symbolp(p) and (not (p is None))) else (xa_avl_put(string_downcase(str(head(p))), True, acc) if (pairp(p) and symbolp(head(p)) and (not (head(p) is None))) else acc))
        )(head(ps)))

# Resolves the trait names constraining each type parameter of a parameterized impl through the module's
# scope, leaving a bare or malformed parameter for the trait validator to report.
def xa_mod_rw_pimpl_tps(ps, env, acc):
    if (ps is None):
        return reverse(acc)
    elif (not pairp(ps)):
        return xa_rev_prepend(acc, ps)
    else:
        return xa_mod_rw_pimpl_tps(tail(ps), env, cons(xa_mod_rw_hdr_tcon(head(ps), env), acc))

# Explicit-stack Pass 2 of module expansion returning `(rewritten-forms . top-unqual)`: flattens `module` bodies,
# processes `import`s, emits helper copies, and qualifies forms while preserving top-level unqualified imports.
def xa_mod_rw_top_list_u(global_decls, partial, forms, env, stk, acc):
    if (forms is None):
        if (stk is None):
            return cons(reverse(acc), nth(4, env))
        else:
            top = head(stk)
            return xa_mod_rw_top_list_u(global_decls, partial, tail(top), head(top), tail(stk), acc)
    else:
        f = head(forms)
        curmod = nth(0, env)
        if (pairp(f) and symbolp(head(f))):
            hn = string_downcase(str(head(f)))
            if al_equal(hn, "module"):
                mname = string_downcase(str(nth(1, f)))
                mrec = tail(xa_avl_get(mname, nth(6, env)))
                mfl = xa_mfl_module(tail(tail(f)))
                menv = [
                    mname,
                    nth(1, mrec),
                    nth(2, mrec),
                    nth(3, mrec),
                    None,
                    None,
                    nth(6, env),
                    None,
                    tail(mfl),
                    head(mfl),
                    (None if (head(mfl) is None) else xa_mfl_copyset(tail(tail(f)), head(mfl), None)),
                    None,
                    xa_nth_safe(12, env),
                    xa_nth_safe(13, env)
                ]
                return xa_mod_rw_top_list_u(global_decls, partial, tail(tail(f)), menv, cons(cons(env, tail(forms)), stk), acc)
            elif al_equal(hn, "import"):
                res = xa_mod_process_import(f, curmod, nth(1, env), nth(4, env), nth(5, env), nth(6, env), partial)
                nenv = [
                    curmod,
                    nth(1, env),
                    nth(2, env),
                    nth(3, env),
                    head(res),
                    tail(res),
                    nth(6, env),
                    None,
                    nth(8, env),
                    nth(9, env),
                    nth(10, env),
                    xa_nth_safe(11, env),
                    xa_nth_safe(12, env),
                    xa_nth_safe(13, env)
                ]
                return xa_mod_rw_top_list_u(global_decls, partial, tail(forms), nenv, stk, acc)
            elif al_equal(hn, "export"):
                if (curmod is None):
                    return xa_mod_rw_top_list_u(global_decls, partial, tail(forms), env, stk, cons(f, acc))
                else:
                    return xa_mod_rw_top_list_u(global_decls, partial, tail(forms), env, stk, acc)
            elif (al_equal(hn, "def") or
                al_equal(hn, "def-") or
                al_equal(hn, "defun") or
                al_equal(hn, "defun-local")):
                cp = xa_mod_rw_def_copy(f, env)
                return xa_mod_rw_top_list_u(global_decls, partial, tail(forms), env, stk, (
                    cons(xa_mod_rw_def_form(f, env), acc)
                    if (cp is None)
                    else cons(cp, cons(xa_mod_rw_def_form(f, env), acc))
                ))
            elif al_equal(hn, "trait"):
                return xa_mod_rw_top_list_u(global_decls, partial, tail(forms), env, stk, cons(xa_mod_rw_trait_form(f, env), acc))
            elif al_equal(hn, "impl"):
                return xa_mod_rw_top_list_u(global_decls, partial, tail(forms), env, stk, cons(xa_mod_rw_impl_form(f, env), acc))
            elif al_equal(hn, "defmacro"):
                return xa_mod_rw_top_list_u(global_decls, partial, tail(forms), env, stk, cons(xa_mod_rw_defmacro_form(f, env), acc))
            elif (al_equal(hn, "struct") or al_equal(hn, "defstruct")):
                hinfo = xa_parse_type_hdr(nth(1, f), "Struct error")
                _pchk = (True if al_truthy(xa_proper_list_p(f)) else raise_err("Struct error: malformed struct form"))
                tpset = xa_str_list_to_avl(nth(2, hinfo), None)
                alltypmap = xa_mod_all_types_env(env)
                alltyps = xa_mod_put_tdecls(xa_avl_keys_stk([alltypmap], None), alltypmap, xa_avl_put("__all_tparams", tpset, global_decls))
                fields = xa_mac_struct_fields_in_with(f, alltyps, tpset)
                qname = (nth(0, hinfo) if (curmod is None) else (curmod + ("/" + nth(0, hinfo))))
                _fchk = xa_mac_validate_fields(fields, "Struct error", qname, None)
                nhdr = xa_mod_rw_top_hdr(nth(1, f), curmod)
                nfs = xa_mod_rw_struct_fields(fields, tpset, env, None)
                return xa_mod_rw_top_list_u(global_decls, partial, tail(forms), env, stk, cons(cons(head(f), cons(nhdr, nfs)), acc))
            elif al_equal(hn, "data"):
                hinfo = xa_parse_type_hdr(nth(1, f), "Data error")
                tpset = xa_str_list_to_avl(nth(2, hinfo), None)
                nhdr = xa_mod_rw_top_hdr(nth(1, f), curmod)
                nvs = xa_mod_rw_data_vars(tail(tail(f)), curmod, tpset, env, None)
                return xa_mod_rw_top_list_u(global_decls, partial, tail(forms), env, stk, cons(cons(sym("data"), cons(nhdr, nvs)), acc))
            elif al_equal(hn, "type"):
                if ((xa_proper_list_p(f) is None) or (not al_equal(xa_list_len(f), 3))):
                    raise RuntimeError("Type error: expected (type Name Target)")
                else:
                    hinfo = xa_parse_type_hdr(nth(1, f), "Type error")
                    tpset = xa_str_list_to_avl(nth(2, hinfo), None)
                    nhdr = xa_mod_rw_top_hdr(nth(1, f), curmod)
                    ntgt = xa_mod_rw_type(nth(2, f), tpset, env)
                    return xa_mod_rw_top_list_u(global_decls, partial, tail(forms), env, stk, cons([sym("type"), nhdr, ntgt], acc))
            else:
                nf = xa_mod_rw_expr(f, None, env)
                outf = (nf if (curmod is None) else [sym("__xa_mod_top"), curmod, nf])
                return xa_mod_rw_top_list_u(global_decls, partial, tail(forms), env, stk, cons(outf, acc))
        else:
            nf = xa_mod_rw_expr(f, None, env)
            outf = (nf if (curmod is None) else [sym("__xa_mod_top"), curmod, nf])
            return xa_mod_rw_top_list_u(global_decls, partial, tail(forms), env, stk, cons(outf, acc))

# Explicit-stack Pass 2 of module expansion returning only the rewritten forms.
def xa_mod_rw_top_list(global_decls, partial, forms, env, stk, acc):
    return head(xa_mod_rw_top_list_u(global_decls, partial, forms, env, stk, acc))

# Records every non-exported `mod/name` symbol of one module into the module-privacy map.
def xa_mod_priv_keys_loop(ks, mname, expmap, acc):
    if (ks is None):
        return acc
    else:
        d = head(ks)
        nacc = (xa_avl_put((mname + ("/" + d)), mname, acc) if (xa_sb_has_p(d, expmap) is None) else acc)
        return xa_mod_priv_keys_loop(tail(ks), mname, expmap, nacc)

# Builds the whole-program privacy map (`mod/name -> owning-mod`) across all declared modules.
def xa_mod_build_privmap_loop(mnames, modmap, acc):
    if (mnames is None):
        return acc
    else:
        mname = head(mnames)
        mrec = tail(xa_avl_get(mname, modmap))
        expmap = nth(0, mrec)
        defmap = nth(1, mrec)
        nacc = xa_mod_priv_keys_loop(xa_avl_keys_stk([defmap], None), mname, expmap, acc)
        return xa_mod_build_privmap_loop(tail(mnames), modmap, nacc)

# Increments the authorized definition count for a module-qualified `fn:`/`mac:`/`typ:` key.
def xa_mod_ac_inc(key, acc):
    hit = xa_avl_get(key, acc)
    return xa_avl_put(key, (1 if (hit is None) else (tail(hit) + 1)), acc)

# Increments authorized definition counts for a list of generated symbol keys.
def xa_mod_ac_inc_list(keys, acc):
    if (keys is None):
        return acc
    else:
        return xa_mod_ac_inc_list(tail(keys), xa_mod_ac_inc(head(keys), acc))

# Consumes one authorized slot for a module-qualified definition, failing if user/macro code forged an
# unauthorized `mod/name` def.
def xa_mod_ac_consume(key, acc):
    hit = xa_avl_get(key, acc)
    if ((hit is None) or (tail(hit) <= 0)):
        return cons(None, acc)
    else:
        return cons(True, xa_avl_put(key, (tail(hit) - 1), acc))

# Generates authorized `fn:` keys for a module-qualified struct's `<name>-<field>` and `<name>-with-<field>` functions
# (an improper tail is skipped: the expanded declaration is rejected later by the field validator).
def xa_mod_struct_field_keys(sname, fields, acc):
    if (not pairp(fields)):
        return acc
    else:
        fnm = string_downcase(str(xa_mac_field_name(head(fields))))
        return xa_mod_struct_field_keys(sname, tail(fields), cons(("fn:" + (sname + ("-" + fnm))), cons(("fn:" + (sname + ("-with-" + fnm))), acc)))

# Generates the complete list of authorized `fn:` keys (`make-*`, `*-p`, accessors/updaters) for a module struct.
def xa_mod_struct_gen_keys(sname, fields):
    mp = xa_split_mod_prefix(sname)
    mk = ("fn:" + (head(mp) + ("make-" + tail(mp))))
    pr = ("fn:" + (sname + "-p"))
    return xa_mod_struct_field_keys(sname, fields, [mk, pr])

# Generates authorized `fn:` keys for an ADT variant's `<variant>-<field>` accessors, skipping an improper tail that the
# expanded `data` validator rejects.
def xa_mod_data_field_keys(vname, fspecs, acc):
    if (not pairp(fspecs)):
        return acc
    else:
        fnm = string_downcase(str(xa_mac_field_name(head(fspecs))))
        return xa_mod_data_field_keys(vname, tail(fspecs), cons(("fn:" + (vname + ("-" + fnm))), acc))

# Generates authorized `fn:` keys for every ADT variant's constructor, `-p` predicate, and field accessors, tolerating
# malformed variants (rejected later by the expanded `data` validator).
def xa_mod_data_var_keys(vars, acc):
    if (not pairp(vars)):
        return acc
    else:
        v = head(vars)
        vname = string_downcase(str((head(v) if pairp(v) else v)))
        fspecs = (None if symbolp(v) else tail(v))
        a1 = cons(("fn:" + vname), cons(("fn:" + (vname + "-p")), acc))
        return xa_mod_data_var_keys(tail(vars), xa_mod_data_field_keys(vname, fspecs, a1))

# Generates the complete list of authorized `fn:` keys for a module-qualified `data` declaration.
def xa_mod_data_gen_keys(tname, vars):
    return xa_mod_data_var_keys(vars, [("fn:" + (tname + "-p"))])

# Associates a module-qualified struct/data type with its expansion-authorized `fn:` keys under `"exp:<tname>"`.
def xa_mod_put_exp_keys(tname, gkeys, acc):
    ehit = xa_avl_get(("exp:" + tname), acc)
    prev = (None if (ehit is None) else tail(ehit))
    return xa_avl_put(("exp:" + tname), xa_append_fast(gkeys, prev), acc)

# Tallies every legitimate module-qualified function, macro, struct, and ADT emitted by `xa-expand-modules`
# to block forged `/` defs.
def xa_mod_build_authcounts(stbl, forms, acc):
    if (forms is None):
        return acc
    else:
        f = head(forms)
        if (pairp(f) and symbolp(head(f)) and pairp(tail(f))):
            hn = string_downcase(str(head(f)))
            if ((al_equal(hn, "defun") or
                    al_equal(hn, "defun-local") or
                    al_equal(hn, "def") or
                    al_equal(hn, "def-")) and
                (not (xa_def_hdr_name(nth(1, f)) is None))):
                low = string_downcase(str(xa_def_hdr_name(nth(1, f))))
                if (string_find(low, "/", 0) >= 0):
                    return xa_mod_build_authcounts(stbl, tail(forms), xa_mod_ac_inc(("fn:" + low), acc))
                else:
                    return xa_mod_build_authcounts(stbl, tail(forms), acc)
            elif (al_equal(hn, "defmacro") and symbolp(nth(1, f))):
                low = string_downcase(str(nth(1, f)))
                if (string_find(low, "/", 0) >= 0):
                    return xa_mod_build_authcounts(stbl, tail(forms), xa_mod_ac_inc(("mac:" + low), acc))
                else:
                    return xa_mod_build_authcounts(stbl, tail(forms), acc)
            elif (al_equal(hn, "struct") or al_equal(hn, "defstruct")):
                hinfo = xa_parse_type_hdr(nth(1, f), "Struct error")
                sname = nth(0, hinfo)
                if (string_find(sname, "/", 0) >= 0):
                    tpset = xa_str_list_to_avl(nth(2, hinfo), None)
                    fields = xa_mac_struct_fields_in_with(f, stbl, tpset)
                    gkeys = xa_mod_struct_gen_keys(sname, fields)
                    __th_1 = acc
                    __th_2 = xa_mod_ac_inc(("typ:" + sname), __th_1)
                    __th_3 = xa_mod_put_exp_keys(sname, gkeys, __th_2)
                    return xa_mod_build_authcounts(stbl, tail(forms), __th_3)
                else:
                    return xa_mod_build_authcounts(stbl, tail(forms), acc)
            elif al_equal(hn, "data"):
                hinfo = xa_parse_type_hdr(nth(1, f), "Data error")
                tname = nth(0, hinfo)
                if (string_find(tname, "/", 0) >= 0):
                    gkeys = xa_mod_data_gen_keys(tname, tail(tail(f)))
                    __th_1 = acc
                    __th_2 = xa_mod_ac_inc(("typ:" + tname), __th_1)
                    __th_3 = xa_mod_put_exp_keys(tname, gkeys, __th_2)
                    return xa_mod_build_authcounts(stbl, tail(forms), __th_3)
                else:
                    return xa_mod_build_authcounts(stbl, tail(forms), acc)
            elif al_equal(hn, "type"):
                hinfo = xa_parse_type_hdr(nth(1, f), "Type error")
                tname = nth(0, hinfo)
                if (string_find(tname, "/", 0) >= 0):
                    return xa_mod_build_authcounts(stbl, tail(forms), xa_mod_ac_inc(("typ:" + tname), acc))
                else:
                    return xa_mod_build_authcounts(stbl, tail(forms), acc)
            else:
                return xa_mod_build_authcounts(stbl, tail(forms), acc)
        else:
            return xa_mod_build_authcounts(stbl, tail(forms), acc)

# Collects lowercase symbol names from a top-level import's `:only` list without throwing on malformed input.
def xa_mod_imp_only_set(syms, acc):
    if (syms is None):
        return cons(True, acc)
    elif (pairp(syms) and symbolp(head(syms)) and (not (head(syms) is None))):
        return xa_mod_imp_only_set(tail(syms), xa_avl_put(string_downcase(str(head(syms))), True, acc))
    else:
        return None

# Parses top-level import options to detect unqualified imports (`:as` absent) and any `:only` filter without throwing.
def xa_mod_imp_unqual_opts(opts, hasonly, onlyset):
    if (opts is None):
        return [True, hasonly, onlyset]
    elif (symbolp(head(opts)) is None):
        return None
    else:
        ks = string_downcase(str(head(opts)))
        if al_equal(ks, ":as"):
            return None
        elif al_equal(ks, ":only"):
            if (al_truthy(hasonly) or (pairp(tail(opts)) is None) or (xa_proper_list_p(nth(1, opts)) is None)):
                return None
            else:
                os = xa_mod_imp_only_set(nth(1, opts), None)
                if (os is None):
                    return None
                else:
                    return xa_mod_imp_unqual_opts(tail(tail(opts)), True, tail(os))
        else:
            return None

# Adds unqualified-imported exported type declarations from one module into `stbl` for top-level struct parsing.
def xa_mod_imp_add_types(ks, expmap, typmap, hasonly, onlyset, stbl):
    if (ks is None):
        return stbl
    else:
        k = head(ks)
        if ((not (xa_sb_has_p(k, expmap) is None)) and
            ((hasonly is None) or (not (xa_sb_has_p(k, onlyset) is None)))):
            thit = xa_avl_get(k, typmap)
            ar = (0 if (thit is None) else tail(thit))
            return xa_mod_imp_add_types(tail(ks), expmap, typmap, hasonly, onlyset, xa_avl_put(("__typ_decl:" + k), [True, ar, None], stbl))
        else:
            return xa_mod_imp_add_types(tail(ks), expmap, typmap, hasonly, onlyset, stbl)

# Extends `stbl` with exported type declarations brought into scope by an unqualified top-level `(import ...)`.
def xa_mod_imp_types_step(impform, modmap, stbl):
    if ((xa_proper_list_p(impform) is None) or
        (pairp(tail(impform)) is None) or
        (symbolp(nth(1, impform)) is None)):
        return stbl
    else:
        mhit = xa_avl_get(string_downcase(str(nth(1, impform))), modmap)
        if (mhit is None):
            return stbl
        else:
            opts = xa_mod_imp_unqual_opts(tail(tail(impform)), None, None)
            if (opts is None):
                return stbl
            else:
                mrec = tail(mhit)
                typmap = nth(2, mrec)
                return xa_mod_imp_add_types(xa_avl_keys_stk([typmap], None), nth(0, mrec), typmap, nth(1, opts), nth(2, opts), stbl)

# Adds the names a top-level `struct`/`data`/`type`/`trait` declaration defines (type or trait name, constructor,
# predicate, field accessors and updaters) to the top-level definition set, tracking unqualified imported types in
# source order so single-field structs referencing imported types parse accurately before collision checks.
def xa_mod_top_decl_defs(forms, modmap, stbl, defs):
    if (forms is None):
        return defs
    else:
        f = head(forms)
        if (pairp(f) and symbolp(head(f)) and pairp(tail(f))):
            hn = string_downcase(str(head(f)))
            if al_equal(hn, "import"):
                return xa_mod_top_decl_defs(tail(forms), modmap, xa_mod_imp_types_step(f, modmap, stbl), defs)
            elif (al_equal(hn, "struct") or al_equal(hn, "defstruct")):
                hinfo = xa_parse_type_hdr(nth(1, f), "Struct error")
                sname = nth(0, hinfo)
                d0 = xa_avl_put(sname, True, xa_avl_put(("make-" + sname), True, xa_avl_put((sname + "-p"), True, defs)))
                d1 = (
                    (
                        lambda fields:
                            (xa_mod_add_struct_defs(sname, fields, d0) if al_truthy(xa_proper_list_p(fields)) else d0)
                    )(xa_mac_struct_fields_in_with(f, stbl, xa_str_list_to_avl(nth(2, hinfo), None)))
                    if al_truthy(xa_proper_list_p(f))
                    else d0
                )
                return xa_mod_top_decl_defs(tail(forms), modmap, stbl, d1)
            elif al_equal(hn, "data"):
                tname = nth(0, xa_parse_type_hdr(nth(1, f), "Data error"))
                return xa_mod_top_decl_defs(tail(forms), modmap, stbl, xa_avl_put(tname, True, xa_avl_put((tname + "-p"), True, defs)))
            elif al_equal(hn, "type"):
                tname = nth(0, xa_parse_type_hdr(nth(1, f), "Type error"))
                return xa_mod_top_decl_defs(tail(forms), modmap, stbl, xa_avl_put(tname, True, defs))
            elif (al_equal(hn, "trait") and
                pairp(nth(1, f)) and
                symbolp(head(nth(1, f))) and
                (not (head(nth(1, f)) is None))):
                return xa_mod_top_decl_defs(tail(forms), modmap, stbl, xa_avl_put(string_downcase(str(head(nth(1, f)))), True, defs))
            else:
                return xa_mod_top_decl_defs(tail(forms), modmap, stbl, defs)
        else:
            return xa_mod_top_decl_defs(tail(forms), modmap, stbl, defs)

# Checks whether `xs` is a proper list of non-empty strings (for validating `__xa_mod_meta` lists).
def xa_mod_valid_str_list_p(xs):
    if (xs is None):
        return True
    elif (pairp(xs) is None):
        return None
    elif (stringp(head(xs)) and (al_len(head(xs)) > 0)):
        return xa_mod_valid_str_list_p(tail(xs))
    else:
        return None

# Checks whether `xs` is a proper list of `(name . arity)` pairs with non-empty string names and non-negative fixnum arities.
def xa_mod_valid_typ_list_p(xs):
    if (xs is None):
        return True
    elif (pairp(xs) is None):
        return None
    else:
        e = head(xs)
        if (pairp(e) and
            stringp(head(e)) and
            (al_len(head(e)) > 0) and
            numberp(tail(e)) and
            al_truthy(xa_fixnum_fits(tail(e))) and
            (tail(e) >= 0)):
            return xa_mod_valid_typ_list_p(tail(xs))
        else:
            return None

# Validates the shape and invariants of an `(__xa_mod_meta name exps typs nullaries macs)` XIF record.
def xa_mod_valid_meta_p(m):
    return (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (xa_mod_valid_str_list_p(nth(5, m)) if al_truthy(xa_mod_valid_str_list_p(nth(4, m))) else None)
                                        if al_truthy(xa_mod_valid_typ_list_p(nth(3, m)))
                                        else None
                                    )
                                    if al_truthy(xa_mod_valid_str_list_p(nth(2, m)))
                                    else None
                                )
                                if al_truthy(xa_mod_valid_name_p(string_downcase(nth(1, m))))
                                else None
                            )
                            if stringp(nth(1, m))
                            else None
                        )
                        if al_equal(string_downcase(str(head(m))), "__xa_mod_meta")
                        else None
                    )
                    if symbolp(head(m))
                    else None
                )
                if al_equal(xa_list_len(m), 6)
                else None
            )
            if al_truthy(xa_proper_list_p(m))
            else None
        )
        if pairp(m)
        else None
    )

# Inserts every lowercased string in `xs` into an AVL map bound to `val`.
def xa_mod_avl_from_strs(xs, val, acc):
    if (xs is None):
        return acc
    else:
        return xa_mod_avl_from_strs(tail(xs), val, xa_avl_put(string_downcase(head(xs)), val, acc))

# Inserts every `(name . arity)` entry in `xs` into a type-arity AVL map.
def xa_mod_avl_from_typs(xs, acc):
    if (xs is None):
        return acc
    else:
        e = head(xs)
        return xa_mod_avl_from_typs(tail(xs), xa_avl_put(string_downcase(head(e)), tail(e), acc))

# Extracts sibling `(__xa_mod_meta ...)` records from XIF metadata into an initial `modmap` for cross-unit imports.
def xa_mod_ifm_mods(ifm, acc):
    if (ifm is None):
        return acc
    else:
        m = head(ifm)
        if (pairp(m) and symbolp(head(m)) and al_equal(string_downcase(str(head(m))), "__xa_mod_meta")):
            if (xa_mod_valid_meta_p(m) is None):
                raise RuntimeError("Module error: malformed __xa_mod_meta record")
            else:
                mnm = string_downcase(nth(1, m))
                expmap = xa_mod_avl_from_strs(nth(2, m), True, None)
                typmap = xa_mod_avl_from_typs(nth(3, m), None)
                adtset = xa_mod_avl_from_strs(nth(4, m), sym("nullary"), None)
                macset = xa_mod_avl_from_strs(nth(5, m), True, None)
                mrec = [expmap, expmap, typmap, adtset, macset]
                return xa_mod_ifm_mods(tail(ifm), xa_avl_put(mnm, mrec, acc))
        else:
            return xa_mod_ifm_mods(tail(ifm), acc)

# Seeds `mod-exptyps` (module -> exported type-arity AVL map) from pre-seeded sibling module interfaces.
def xa_mod_seed_exptyps(ks, modmap, acc):
    if (ks is None):
        return acc
    else:
        k = head(ks)
        mrec = tail(xa_avl_get(k, modmap))
        expmap = nth(0, mrec)
        typmap = nth(2, mrec)
        exptyps = xa_mod_filter_exp_types(xa_avl_keys_stk([typmap], None), typmap, expmap, None)
        return xa_mod_seed_exptyps(tail(ks), modmap, xa_avl_put(k, exptyps, acc))

# Collects exported `(name . arity)` pairs from a module's `typmap` and `expmap`.
def xa_mod_exported_typ_pairs(ks, typmap, expmap, acc):
    if (ks is None):
        return reverse(acc)
    else:
        k = head(ks)
        if (not (xa_sb_has_p(k, expmap) is None)):
            return xa_mod_exported_typ_pairs(tail(ks), typmap, expmap, cons(cons(k, tail(xa_avl_get(k, typmap))), acc))
        else:
            return xa_mod_exported_typ_pairs(tail(ks), typmap, expmap, acc)

# Collects exported nullary ADT variant names from a module's `adtset` and `expmap`.
def xa_mod_exported_nullaries(ks, adtset, expmap, acc):
    if (ks is None):
        return reverse(acc)
    else:
        k = head(ks)
        if ((not (xa_sb_has_p(k, expmap) is None)) and al_truthy(xa_mod_is_nullary_adt_p(k, adtset))):
            return xa_mod_exported_nullaries(tail(ks), adtset, expmap, cons(k, acc))
        else:
            return xa_mod_exported_nullaries(tail(ks), adtset, expmap, acc)

# Collects exported `defmacro` names from a module's `macset` and `expmap`.
def xa_mod_exported_macs(ks, expmap, acc):
    if (ks is None):
        return reverse(acc)
    else:
        k = head(ks)
        if (not (xa_sb_has_p(k, expmap) is None)):
            return xa_mod_exported_macs(tail(ks), expmap, cons(k, acc))
        else:
            return xa_mod_exported_macs(tail(ks), expmap, acc)

# Serializes one module's collected interface `mrec` into an XIF `(__xa_mod_meta ...)` form.
def xa_mod_mrec_to_meta(mname, mrec):
    expmap = nth(0, mrec)
    typmap = nth(2, mrec)
    adtset = nth(3, mrec)
    macset = nth(4, mrec)
    exps = xa_avl_keys_stk([expmap], None)
    typs = xa_mod_exported_typ_pairs(xa_avl_keys_stk([typmap], None), typmap, expmap, None)
    nullaries = xa_mod_exported_nullaries(xa_avl_keys_stk([adtset], None), adtset, expmap, None)
    macs = xa_mod_exported_macs(xa_avl_keys_stk([macset], None), expmap, None)
    return [sym("__xa_mod_meta"), mname, exps, typs, nullaries, macs]

# Extracts `(__xa_mod_meta ...)` forms and local module names for all `(module ...)` blocks declared in `forms`.
def xa_mod_extract_metas_loop(forms, modmap, macc, nacc):
    if (forms is None):
        return cons(reverse(macc), reverse(nacc))
    else:
        f = head(forms)
        if (pairp(f) and
            symbolp(head(f)) and
            al_equal(string_downcase(str(head(f))), "module") and
            pairp(tail(f)) and
            symbolp(nth(1, f))):
            mname = string_downcase(str(nth(1, f)))
            mhit = xa_avl_get(mname, modmap)
            if (mhit is None):
                return xa_mod_extract_metas_loop(tail(forms), modmap, macc, nacc)
            else:
                return xa_mod_extract_metas_loop(tail(forms), modmap, cons(xa_mod_mrec_to_meta(mname, tail(mhit)), macc), cons(mname, nacc))
        else:
            return xa_mod_extract_metas_loop(tail(forms), modmap, macc, nacc)

# Computes `(mod-metas . privmap)` for all `(module ...)` blocks declared in a compilation unit, seeded by sibling `ifm`.
def xa_mod_unit_iface(forms, ifm):
    outer_types = xa_mod_ifm_types(ifm, None)
    seed_mods = xa_mod_ifm_mods(ifm, None)
    global_types = xa_mod_prescan_types(forms, outer_types)
    global_decls = xa_mod_put_tdecls(xa_avl_keys_stk([global_types], None), global_types, None)
    mod_exptyps = xa_mod_prescan_mod_exptyps(forms, xa_mod_seed_exptyps(xa_avl_keys_stk([seed_mods], None), seed_mods, None))
    col = xa_mod_collect_loop(forms, seed_mods, None, None, None, global_decls, mod_exptyps)
    modmap = nth(0, col)
    ex = xa_mod_extract_metas_loop(forms, modmap, None, None)
    privmap = xa_mod_build_privmap_loop(tail(ex), modmap, None)
    return cons(head(ex), privmap)

# Rewrites generated `defun`/`def` forms that `xa-mod-priv-hit` finds private in `privmap` to `defun-local` so private
# module struct/data helpers, impl helpers of private traits and specializations of private generics stay unexported.
def xa_mod_localize_priv_defs(forms, privmap, acc):
    if (privmap is None):
        return forms
    elif (forms is None):
        return reverse(acc)
    else:
        f = head(forms)
        nf = (
            (
                lambda fn0:
                    (
                        cons(sym("defun-local"), tail(f))
                        if ((not (fn0 is None)) and (not (xa_mod_priv_hit(string_downcase(str(fn0)), privmap) is None)))
                        else f
                    )
            )(xa_def_hdr_name(nth(1, f)))
            if (pairp(f) and
                symbolp(head(f)) and
                pairp(tail(f)) and
                al_truthy((lambda hn: (al_equal(hn, "defun") or al_equal(hn, "def")))(string_downcase(str(head(f))))))
            else f
        )
        return xa_mod_localize_priv_defs(tail(forms), privmap, cons(nf, acc))

# Filters a list of generated `defun` forms to only those `xa-mod-priv-hit` does not find module-private in
# `privmap` (impl helpers of private traits and specializations of private generics included), returning
# `(pub-defs . pub-name-set)`.
def xa_mod_filter_pub_defs(defs, privmap, dacc, nset):
    if (defs is None):
        return cons(reverse(dacc), nset)
    else:
        f = head(defs)
        fn0 = (xa_def_hdr_name(nth(1, f)) if (pairp(f) and pairp(tail(f))) else None)
        low = ("" if (fn0 is None) else string_downcase(str(fn0)))
        if ((not (privmap is None)) and
            (not (fn0 is None)) and
            (not (xa_mod_priv_hit(low, privmap) is None))):
            return xa_mod_filter_pub_defs(tail(defs), privmap, dacc, nset)
        else:
            return xa_mod_filter_pub_defs(tail(defs), privmap, cons(f, dacc), (nset if (fn0 is None) else xa_avl_put(low, True, nset)))

# Checks whether any public generated function name in `ks` has prefix `pfx` (`"<struct>-"`).
def xa_mod_any_key_prefix_p(ks, pfx, plen):
    if (ks is None):
        return None
    elif ((al_len(head(ks)) >= plen) and al_equal(al_sub(head(ks), 0, plen), pfx)):
        return True
    else:
        return xa_mod_any_key_prefix_p(tail(ks), pfx, plen)

# Checks whether any variant constructor, predicate, or field accessor of a `data` meta is publicly exported in `pub-set`.
def xa_mod_any_vmeta_pub_p(vmeta, pub_set, pub_keys):
    if (vmeta is None):
        return None
    else:
        vname = string_downcase(head(head(vmeta)))
        vpfx = (vname + "-")
        if ((not (xa_sb_has_p(vname, pub_set) is None)) or
            (not (xa_sb_has_p((vname + "-p"), pub_set) is None)) or
            al_truthy(xa_mod_any_key_prefix_p(pub_keys, vpfx, al_len(vpfx)))):
            return True
        else:
            return xa_mod_any_vmeta_pub_p(tail(vmeta), pub_set, pub_keys)

# Filters XIF1 metas to omit completely private module types unless referenced in an exported function's signature (`sig-types`),
# keeping `(__xa_data_base name base)` reservations for private `data` ADTs so whole-program tag-base allocation never collides.
def xa_mod_filter_pub_metas(metas, privmap, pub_set, pub_keys, sig_types, acc):
    if (privmap is None):
        return metas
    elif (metas is None):
        return reverse(acc)
    else:
        m = head(metas)
        mh = (string_downcase(str(head(m))) if (pairp(m) and symbolp(head(m))) else "")
        nm = (string_downcase(nth(1, m)) if (pairp(m) and pairp(tail(m)) and stringp(nth(1, m))) else "")
        in_sig = (al_bool((not (sig_types is None))) and al_bool((not (xa_sb_has_p(nm, sig_types) is None))))
        keep = ((True if (xa_sb_has_p(nm, privmap) is None) else in_sig) if al_equal(mh, "__xa_type_meta") else ((
            True
            if ((xa_sb_has_p(nm, privmap) is None) or al_truthy(in_sig))
            else (
                lambda mp:
                    (
                        lambda mk:
                            (
                                lambda spfx:
                                    (
                                        True
                                        if (not (xa_sb_has_p(mk, pub_set) is None))
                                        else (
                                            True
                                            if (not (xa_sb_has_p((nm + "-p"), pub_set) is None))
                                            else xa_mod_any_key_prefix_p(pub_keys, spfx, al_len(spfx))
                                        )
                                    )
                            )((nm + "-"))
                    )((head(mp) + ("make-" + tail(mp))))
            )(xa_split_mod_prefix(nm))
        ) if al_equal(mh, "__xa_struct_meta") else ((
            True
            if ((xa_sb_has_p(nm, privmap) is None) or al_truthy(in_sig))
            else (
                True
                if (not (xa_sb_has_p((nm + "-p"), pub_set) is None))
                else (xa_mod_any_vmeta_pub_p(nth(3, m), pub_set, pub_keys) if pairp(tail(tail(tail(m)))) else None)
            )
        ) if al_equal(mh, "__xa_data_meta") else True)))
        acc1 = (cons(m, acc) if al_truthy(keep) else (cons([sym("__xa_data_base"), nm, nth(2, m)], acc) if (al_equal(mh, "__xa_data_meta") and pairp(tail(tail(m)))) else acc))
        return xa_mod_filter_pub_metas(tail(metas), privmap, pub_set, pub_keys, sig_types, acc1)

# Collects XIF type names for field parsing without treating them as local module members.
def xa_mod_ifm_types(ifm, acc):
    if (ifm is None):
        return acc
    else:
        m = head(ifm)
        hn = (head(m) if (pairp(m) and symbolp(head(m))) else None)
        if ((hn is None) or al_equal(hn, sym("__xa_mod_meta")) or al_equal(hn, sym("__xa_data_base"))):
            return xa_mod_ifm_types(tail(ifm), acc)
        else:
            nm = string_downcase(nth(1, m))
            arity = (nth(2, m) if al_equal(hn, sym("__xa_type_meta")) else (nth(4, m) if (pairp(tail(tail(tail(tail(m))))) and numberp(nth(4, m))) else 0))
            return xa_mod_ifm_types(tail(ifm), xa_avl_put(nm, arity, acc))

# Module-system expander returning `(expanded-forms . top-unqual)` with optional sibling metadata and trait checks.
def xa_expand_modules_if_ext(forms, ifm):
    return xa_expand_modules_with_mods_ext(forms, xa_mod_ifm_types(ifm, None), xa_mod_ifm_mods(ifm, None), ifm, None)

# Module-system expander with optional sibling type and module metadata and Phase-1 XIF partial-discovery flag.
def xa_expand_modules_if_opt(forms, ifm, partial):
    return head(xa_expand_modules_with_mods_ext(forms, xa_mod_ifm_types(ifm, None), xa_mod_ifm_mods(ifm, None), ifm, partial))

# Module-system expander with optional sibling type and module metadata for XAO builds.
def xa_expand_modules_if(forms, ifm):
    return xa_expand_modules_if_opt(forms, ifm, None)

# Flatten modules with outer types and pre-seeded sibling interfaces, rejecting unqualified imports (and module-body
# bindings, `xa-mod-chk-scope-traits`) that collide with trait methods in `forms` or `tr-ifm`; returns
# `(expanded-forms . top-unqual)` for macro-wave and XAO checks.
def xa_expand_modules_with_mods_ext(forms, outer_types, seed_mods, tr_ifm, partial):
    global_types = xa_mod_prescan_types(forms, outer_types)
    global_decls = xa_mod_put_tdecls(xa_avl_keys_stk([global_types], None), global_types, None)
    seed_exptyps = (
        None
        if (seed_mods is None)
        else xa_mod_seed_exptyps(xa_avl_keys_stk([seed_mods], None), seed_mods, None)
    )
    mod_exptyps = xa_mod_prescan_mod_exptyps(forms, seed_exptyps)
    col = xa_mod_collect_loop(forms, seed_mods, None, None, None, global_decls, mod_exptyps)
    modmap = nth(0, col)
    toptypes = nth(2, col)
    topadt = nth(3, col)
    topdefs = xa_mod_top_decl_defs(forms, modmap, global_decls, nth(1, col))
    topmfl = (cons(None, None) if (modmap is None) else xa_mfl_module(forms))
    env0 = [
        None,
        topdefs,
        toptypes,
        topadt,
        None,
        None,
        modmap,
        None,
        tail(topmfl),
        head(topmfl),
        None,
        None,
        toptypes,
        topadt
    ]
    rwp = xa_mod_rw_top_list_u(global_decls, partial, forms, env0, None, None)
    rws = head(rwp)
    top_unqual = tail(rwp)
    _tic = xa_tr_chk_unqual_imports(forms, tr_ifm, top_unqual)
    _msc = xa_mod_chk_scope_traits(forms, tr_ifm, modmap)
    out = (
        rws
        if (modmap is None)
        else (
            lambda privmap, authcounts:
                cons([sym("__xa_mod_priv_meta"), privmap, authcounts], rws)
        )(xa_mod_build_privmap_loop(xa_avl_keys_stk([modmap], None), modmap, None), xa_mod_build_authcounts(global_decls, rws, None))
    )
    return cons(out, top_unqual)

# Flatten modules with outer types and pre-seeded sibling module interfaces available; `partial` defers unknown
# sibling imports and local/import collisions only during isolated Phase-1 XIF discovery before sibling metas arrive.
def xa_expand_modules_with_mods_opt(forms, outer_types, seed_mods, partial):
    return head(xa_expand_modules_with_mods_ext(forms, outer_types, seed_mods, None, partial))

# Flatten modules with outer and imported types available for field syntax; `partial` defers local/import
# collisions only during isolated Phase-1 XIF discovery before sibling types arrive.
def xa_expand_modules_with_types_opt(forms, outer_types, partial):
    return xa_expand_modules_with_mods_opt(forms, outer_types, None, partial)

# Flatten modules with the outer type namespace available for field syntax, not member qualification.
def xa_expand_modules_with_types(forms, outer_types):
    return xa_expand_modules_with_types_opt(forms, outer_types, None)

# Standalone module expansion has no sibling XIF metadata.
def xa_expand_modules(forms):
    return xa_expand_modules_if(forms, None)

# Pushes parameter refinement predicates onto a worklist for nested-module or privacy validation (a non-list or dotted
# parameter list stops the walk, leaving its diagnostic to the frontend shape check).
def xa_mod_push_param_preds(ps, stk):
    if (not pairp(ps)):
        return stk
    else:
        p = head(ps)
        ns = (cons(nth(2, p), stk) if (pairp(p) and pairp(tail(p)) and pairp(tail(tail(p)))) else stk)
        return xa_mod_push_param_preds(tail(ps), ns)

# Pushes `case`/`match`/`recv-match` clause bodies onto a validation stack while skipping keys/patterns.
def xa_mod_push_clause_bodies(cls, stk):
    if (cls is None):
        return stk
    else:
        cl = head(cls)
        ns = (xa_rev_prepend(tail(cl), stk) if pairp(cl) else stk)
        return xa_mod_push_clause_bodies(tail(cls), ns)

# Pushes all elements (including improper tails) of a list onto a module-validation stack.
def xa_mod_push_any(xs, stk):
    if (xs is None):
        return stk
    elif pairp(xs):
        return xa_mod_push_any(tail(xs), cons(head(xs), stk))
    else:
        return cons(xs, stk)

# Pushes only compound `pairp` elements of a list onto a module-validation stack, skipping atoms inline.
def xa_mod_push_pairs(xs, stk):
    if pairp(xs):
        el = head(xs)
        return xa_mod_push_pairs(tail(xs), (cons(el, stk) if pairp(el) else stk))
    else:
        return stk

# Case-folded fallback step of `xa-mod-chk-expr-loop` for heads containing uppercase letters or internal `__xa_` prefixes.
def xa_mod_chk_expr_slow(hn, args, rem):
    if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
        return xa_mod_chk_expr_loop(rem)
    elif al_equal(hn, "quasiquote"):
        return xa_mod_chk_expr_loop(xa_chk_push_qq_unq_raw(([cons(head(args), 0)] if pairp(args) else None), rem))
    elif al_equal(hn, "defmacro"):
        mbody = (tail(tail(args)) if (pairp(args) and pairp(tail(args))) else None)
        return xa_mod_chk_expr_loop(xa_mod_push_pairs(mbody, rem))
    elif al_equal(hn, "module"):
        raise RuntimeError("Module error: module must be at top level")
    elif al_equal(hn, "import"):
        raise RuntimeError("Module error: (import ...) is only allowed at top level or inside (module ...)")
    elif (al_equal(hn, "defun") or
        al_equal(hn, "defun-local") or
        al_equal(hn, "def") or
        al_equal(hn, "def-")):
        if (pairp(args) and pairp(tail(args))):
            return xa_mod_chk_expr_loop(xa_mod_push_param_preds(nth(1, args), xa_mod_push_pairs(tail(tail(args)), rem)))
        else:
            return xa_mod_chk_expr_loop(xa_mod_push_pairs(args, rem))
    elif (al_equal(hn, "struct") or
        al_equal(hn, "defstruct") or
        al_equal(hn, "data") or
        al_equal(hn, "type")):
        return xa_mod_chk_expr_loop(rem)
    elif (al_equal(hn, "let") or al_equal(hn, "let*") or al_equal(hn, "par-let")):
        if pairp(args):
            return xa_mod_chk_expr_loop(xa_mod_push_pairs(tail(args), xa_push_mc_rhss_safe(head(args), rem)))
        else:
            return xa_mod_chk_expr_loop(rem)
    elif al_equal(hn, "lambda"):
        if pairp(args):
            return xa_mod_chk_expr_loop(xa_mod_push_pairs(nth(4, xa_parse_lambda_hdr(args)), rem))
        else:
            return xa_mod_chk_expr_loop(rem)
    elif (al_equal(hn, "mv-let") or al_equal(hn, "bind")):
        if (pairp(args) and pairp(tail(args))):
            return xa_mod_chk_expr_loop(cons(nth(1, args), xa_mod_push_pairs(tail(tail(args)), rem)))
        else:
            return xa_mod_chk_expr_loop(xa_mod_push_pairs(args, rem))
    elif al_equal(hn, "__xa_setq"):
        if (pairp(args) and pairp(tail(args))):
            return xa_mod_chk_expr_loop(cons(nth(1, args), rem))
        else:
            return xa_mod_chk_expr_loop(rem)
    elif (al_equal(hn, "match") or al_equal(hn, "case")):
        if pairp(args):
            return xa_mod_chk_expr_loop(cons(head(args), xa_mod_push_clause_bodies(tail(args), rem)))
        else:
            return xa_mod_chk_expr_loop(rem)
    elif al_equal(hn, "recv-match"):
        return xa_mod_chk_expr_loop(xa_mod_push_clause_bodies(args, rem))
    else:
        return xa_mod_chk_expr_loop(xa_mod_push_pairs(args, rem))

# Explicit-stack check ensuring `(module ...)` and `(import ...)` never appear nested inside expressions or
# definitions.
def xa_mod_chk_expr_loop(stk):
    if (stk is None):
        return True
    else:
        e = head(stk)
        rem = tail(stk)
        if (pairp(e) is None):
            return xa_mod_chk_expr_loop(rem)
        else:
            hd = head(e)
            args = tail(e)
            if (symbolp(hd) is None):
                return xa_mod_chk_expr_loop(xa_mod_push_pairs(e, rem))
            else:
                __xar_case_k = hd
                if al_equal(__xar_case_k, sym("quote")):
                    return xa_mod_chk_expr_loop(rem)
                elif al_equal(__xar_case_k, sym("quasiquote")):
                    return xa_mod_chk_expr_loop(xa_chk_push_qq_unq_raw(([cons(head(args), 0)] if pairp(args) else None), rem))
                elif al_equal(__xar_case_k, sym("defmacro")):
                    mbody = (tail(tail(args)) if (pairp(args) and pairp(tail(args))) else None)
                    return xa_mod_chk_expr_loop(xa_mod_push_pairs(mbody, rem))
                elif al_equal(__xar_case_k, sym("module")):
                    raise RuntimeError("Module error: module must be at top level")
                elif al_equal(__xar_case_k, sym("import")):
                    raise RuntimeError("Module error: (import ...) is only allowed at top level or inside (module ...)")
                elif al_equal(__xar_case_k, sym("defun")) or al_equal(__xar_case_k, sym("defun-local")) or al_equal(__xar_case_k, sym("def")) or al_equal(__xar_case_k, sym("def-")):
                    if (pairp(args) and pairp(tail(args))):
                        return xa_mod_chk_expr_loop(xa_mod_push_param_preds(nth(1, args), xa_mod_push_pairs(tail(tail(args)), rem)))
                    else:
                        return xa_mod_chk_expr_loop(xa_mod_push_pairs(args, rem))
                elif al_equal(__xar_case_k, sym("struct")) or al_equal(__xar_case_k, sym("defstruct")) or al_equal(__xar_case_k, sym("data")) or al_equal(__xar_case_k, sym("type")):
                    return xa_mod_chk_expr_loop(rem)
                elif al_equal(__xar_case_k, sym("let")) or al_equal(__xar_case_k, sym("let*")) or al_equal(__xar_case_k, sym("par-let")):
                    if pairp(args):
                        return xa_mod_chk_expr_loop(xa_mod_push_pairs(tail(args), xa_push_mc_rhss_safe(head(args), rem)))
                    else:
                        return xa_mod_chk_expr_loop(rem)
                elif al_equal(__xar_case_k, sym("lambda")):
                    if pairp(args):
                        return xa_mod_chk_expr_loop(xa_mod_push_pairs(nth(4, xa_parse_lambda_hdr(args)), rem))
                    else:
                        return xa_mod_chk_expr_loop(rem)
                elif al_equal(__xar_case_k, sym("mv-let")) or al_equal(__xar_case_k, sym("bind")):
                    if (pairp(args) and pairp(tail(args))):
                        return xa_mod_chk_expr_loop(cons(nth(1, args), xa_mod_push_pairs(tail(tail(args)), rem)))
                    else:
                        return xa_mod_chk_expr_loop(xa_mod_push_pairs(args, rem))
                elif al_equal(__xar_case_k, sym("match")) or al_equal(__xar_case_k, sym("case")):
                    if pairp(args):
                        return xa_mod_chk_expr_loop(cons(head(args), xa_mod_push_clause_bodies(tail(args), rem)))
                    else:
                        return xa_mod_chk_expr_loop(rem)
                elif al_equal(__xar_case_k, sym("recv-match")):
                    return xa_mod_chk_expr_loop(xa_mod_push_clause_bodies(args, rem))
                else:
                    raw = str(hd)
                    n = al_len(raw)
                    if ((n > 0) and (not al_num_eq(al_at(raw, 0), 95)) and (xa_str_has_upper_p(raw, 0, n) is None)):
                        return xa_mod_chk_expr_loop(xa_mod_push_pairs(args, rem))
                    else:
                        return xa_mod_chk_expr_slow(string_downcase(raw), args, rem)

# Pushes non-`import` forms of a top-level `module` body onto the nested-module/import check stack.
def xa_mod_chk_modbody(body, stk):
    if (body is None):
        return stk
    else:
        f = head(body)
        ns = (
            stk
            if (pairp(f) and symbolp(head(f)) and al_equal(string_downcase(str(head(f))), "import"))
            else cons(f, stk)
        )
        return xa_mod_chk_modbody(tail(body), ns)

# Pushes top-level forms (unwrapping top-level `module` bodies and allowing top-level `import`) for nesting validation.
def xa_mod_chk_top_push(forms, stk):
    if (forms is None):
        return stk
    else:
        f = head(forms)
        if (pairp(f) and symbolp(head(f))):
            hn = string_downcase(str(head(f)))
            if al_equal(hn, "module"):
                return xa_mod_chk_top_push(tail(forms), xa_mod_chk_modbody(tail(tail(f)), stk))
            elif al_equal(hn, "import"):
                return xa_mod_chk_top_push(tail(forms), stk)
            else:
                return xa_mod_chk_top_push(tail(forms), cons(f, stk))
        else:
            return xa_mod_chk_top_push(tail(forms), cons(f, stk))

# Preflight gate rejecting misplaced `(module ...)` or `(import ...)` forms anywhere outside top level.
def xa_mod_chk_nested_modimp(forms):
    return xa_mod_chk_expr_loop(xa_mod_chk_top_push(forms, None))

# Extracts the owning module name before the final `/` of a qualified function name (or nil if top-level).
def xa_mod_priv_of_fn(fnm):
    low = string_downcase(fnm)
    sl = xa_mod_last_slash(low, 0, -1)
    if (sl < 0):
        return None
    else:
        return al_sub(low, 0, sl)

# Walks quoted/quasiquoted data to ensure macro expansions cannot smuggle private `mod/sym` references across modules.
def xa_mod_chk_priv_quote(stk, privmap, ownmod):
    if (stk is None):
        return True
    else:
        stk0 = (stk if pairp(stk) else [stk])
        q = head(stk0)
        rem = tail(stk0)
        if symbolp(q):
            _ok = xa_mod_priv_fail(string_downcase(str(q)), privmap, ownmod)
            return xa_mod_chk_priv_quote(rem, privmap, ownmod)
        elif pairp(q):
            return xa_mod_chk_priv_quote(cons(head(q), cons(tail(q), rem)), privmap, ownmod)
        else:
            return xa_mod_chk_priv_quote(rem, privmap, ownmod)

# Collects type expressions from typed `(var Type ...)` parameter or `bind`/`mv-let` binder entries.
def xa_mod_push_param_types(ps, acc):
    if (pairp(ps) is None):
        return acc
    else:
        p = head(ps)
        return xa_mod_push_param_types(tail(ps), (cons(nth(1, p), acc) if (pairp(p) and pairp(tail(p))) else acc))

# Collects type expressions from typed `((var Type) init)` bindings in `let`/`let*`/`par-let`.
def xa_mod_push_let_lhs_types(bnds, acc):
    if (pairp(bnds) is None):
        return acc
    else:
        b = head(bnds)
        return xa_mod_push_let_lhs_types(tail(bnds), (cons(nth(1, head(b)), acc) if (pairp(b) and pairp(head(b)) and pairp(tail(head(b)))) else acc))

# Explicit-stack post-expansion privacy enforcer ensuring no code outside a module references its non-exported symbols
# (checking inline `let`/`lambda`/`bind` type annotations too when `chk-types-p` is non-nil; a dotted tail such as an
# improper field spec is walked as one more element, leaving its diagnostic to the validators).
def xa_mod_chk_priv_loop_ex(stk, privmap, ownmod, chk_types_p):
    if ((privmap is None) or (stk is None)):
        return True
    else:
        stk0 = (stk if pairp(stk) else [stk])
        e = head(stk0)
        rem = tail(stk0)
        if symbolp(e):
            _ok = xa_mod_priv_fail(string_downcase(str(e)), privmap, ownmod)
            return xa_mod_chk_priv_loop_ex(rem, privmap, ownmod, chk_types_p)
        elif (pairp(e) is None):
            return xa_mod_chk_priv_loop_ex(rem, privmap, ownmod, chk_types_p)
        else:
            hd = head(e)
            args = tail(e)
            if symbolp(hd):
                hn = string_downcase(str(hd))
                if (al_equal(hn, "__xa_vec_lit") or al_equal(hn, "quote") or al_equal(hn, "quasiquote")):
                    _qok = xa_mod_chk_priv_quote(args, privmap, ownmod)
                    return xa_mod_chk_priv_loop_ex(rem, privmap, ownmod, chk_types_p)
                elif (al_equal(hn, "let") or al_equal(hn, "let*") or al_equal(hn, "par-let")):
                    _tok = (
                        xa_mod_chk_priv_quote(xa_mod_push_let_lhs_types(head(args), None), privmap, ownmod)
                        if (al_truthy(chk_types_p) and pairp(args))
                        else True
                    )
                    return xa_mod_chk_priv_loop_ex(xa_rev_prepend_safe(tail(args), xa_push_mc_rhss_safe(head(args), rem)), privmap, ownmod, chk_types_p)
                elif al_equal(hn, "lambda"):
                    lh = xa_parse_lambda_hdr(args)
                    _tok = (
                        (
                            lambda ts0:
                                (
                                    lambda ts1:
                                        xa_mod_chk_priv_quote(ts1, privmap, ownmod)
                                )((cons(nth(3, lh), ts0) if al_truthy(nth(2, lh)) else ts0))
                        )(xa_mod_push_param_types(nth(0, lh), None))
                        if al_truthy(chk_types_p)
                        else True
                    )
                    return xa_mod_chk_priv_loop_ex(xa_rev_prepend_safe(nth(4, lh), rem), privmap, ownmod, chk_types_p)
                elif (al_equal(hn, "mv-let") or al_equal(hn, "bind")):
                    _tok = (
                        xa_mod_chk_priv_quote(xa_mod_push_param_types(head(args), None), privmap, ownmod)
                        if (al_truthy(chk_types_p) and pairp(args))
                        else True
                    )
                    return xa_mod_chk_priv_loop_ex(cons(nth(1, args), xa_rev_prepend_safe(tail(tail(args)), rem)), privmap, ownmod, chk_types_p)
                elif al_equal(hn, "case"):
                    return xa_mod_chk_priv_loop_ex(cons(head(args), xa_mod_push_clause_bodies(tail(args), rem)), privmap, ownmod, chk_types_p)
                elif al_equal(hn, "__xa_setq"):
                    return xa_mod_chk_priv_loop_ex(cons(head(args), cons(nth(1, args), rem)), privmap, ownmod, chk_types_p)
                else:
                    return xa_mod_chk_priv_loop_ex(cons(hd, xa_rev_prepend_safe(args, rem)), privmap, ownmod, chk_types_p)
            else:
                return xa_mod_chk_priv_loop_ex(cons(hd, xa_rev_prepend_safe(args, rem)), privmap, ownmod, chk_types_p)

# Wrapper for `xa-mod-chk-priv-loop-ex` with type-annotation privacy enforcement enabled.
def xa_mod_chk_priv_loop(stk, privmap, ownmod):
    return xa_mod_chk_priv_loop_ex(stk, privmap, ownmod, True)

# Rejects top-level `(export ...)` declarations that try to re-export a private module-qualified symbol (impl helpers
# and specializations included, through `xa-mod-priv-hit`).
def xa_mod_chk_export_priv(syms, privmap):
    if (syms is None):
        return True
    else:
        s = head(syms)
        _ok = (
            (
                lambda low:
                    (
                        raise_err(("Module error: cannot export private module symbol " + str(s)))
                        if (not (xa_mod_priv_hit(low, privmap) is None))
                        else True
                    )
            )(string_downcase(str(s)))
            if symbolp(s)
            else True
        )
        return xa_mod_chk_export_priv(tail(syms), privmap)

# Enforces module privacy across a `defun`'s parameter types/predicates, return type/refinement, and body under `ownmod`.
def xa_mod_chk_defun_priv_in_ex(f, privmap, ownmod, chk_types_p):
    fntps = (
        xa_str_list_to_avl(nth(2, xa_parse_fn_hdr(nth(1, f), "Function error")), None)
        if pairp(nth(1, f))
        else None
    )
    s0 = xa_mod_push_param_preds(nth(2, f), None)
    sig = xa_split_defun_sig(tail(tail(tail(f))))
    sp = (
        xa_split_ret_refinement_tp(nth(1, sig), None, None, fntps)
        if al_truthy(head(sig))
        else cons(None, None)
    )
    _tok = (
        (
            lambda ts0:
                (
                    lambda ts1:
                        xa_mod_chk_priv_quote(ts1, privmap, ownmod)
                )((cons(head(sp), ts0) if (al_truthy(head(sig)) and (not (head(sp) is None))) else ts0))
        )(xa_mod_push_param_types(nth(2, f), None))
        if al_truthy(chk_types_p)
        else True
    )
    s1 = (cons(tail(sp), s0) if (not (tail(sp) is None)) else s0)
    s2 = xa_rev_prepend_safe(nth(4, sig), s1)
    return xa_mod_chk_priv_loop_ex(s2, privmap, ownmod, chk_types_p)

# Wrapper for `xa-mod-chk-defun-priv-in-ex` with type-annotation privacy enforcement enabled.
def xa_mod_chk_defun_priv_in(f, privmap, ownmod):
    return xa_mod_chk_defun_priv_in_ex(f, privmap, ownmod, True)

# Scans expanded forms for `__xa_mod_priv_meta` and `__xa_mod_top` markers to recover `privmap` and `authcounts`.
def xa_mod_find_privmeta(forms, hasmeta, privmap, hasauth, authcounts):
    if (forms is None):
        return [hasmeta, privmap, hasauth, authcounts]
    else:
        f = head(forms)
        if (pairp(f) and symbolp(head(f))):
            hn = string_downcase(str(head(f)))
            if al_equal(hn, "__xa_mod_priv_meta"):
                npm = (nth(1, f) if (privmap is None) else privmap)
                nha = (hasauth if al_truthy(hasauth) else pairp(tail(tail(f))))
                nac = (nth(2, f) if ((authcounts is None) and pairp(tail(tail(f)))) else authcounts)
                return xa_mod_find_privmeta(tail(forms), True, npm, nha, nac)
            elif al_equal(hn, "__xa_mod_top"):
                return xa_mod_find_privmeta(tail(forms), True, privmap, hasauth, authcounts)
            else:
                return xa_mod_find_privmeta(tail(forms), hasmeta, privmap, hasauth, authcounts)
        else:
            return xa_mod_find_privmeta(tail(forms), hasmeta, privmap, hasauth, authcounts)

# Rejects definitions emitted inside `__xa_mod_top` whose names contain `/` (forged cross-module definitions).
def xa_mod_chk_mtop_inner_def(inner):
    if (pairp(inner) and symbolp(head(inner)) and pairp(tail(inner))):
        hn = string_downcase(str(head(inner)))
        if (al_equal(hn, "defun") or
            al_equal(hn, "defun-local") or
            al_equal(hn, "def") or
            al_equal(hn, "def-") or
            al_equal(hn, "defmacro")):
            fn0 = xa_def_hdr_name(nth(1, inner))
            if (not (fn0 is None)):
                return xa_mod_check_no_slash_sym(fn0, hn)
            else:
                return True
        elif (al_equal(hn, "struct") or
            al_equal(hn, "defstruct") or
            al_equal(hn, "data") or
            al_equal(hn, "type")):
            hinfo = xa_parse_type_hdr(nth(1, inner), ("Data error" if al_equal(hn, "data") else ("Type error" if al_equal(hn, "type") else "Struct error")))
            tname = nth(0, hinfo)
            if (string_find(tname, "/", 0) >= 0):
                raise RuntimeError(("Module error: identifier cannot contain '/': " + tname))
            else:
                return True
        else:
            return True
    else:
        return True

# Reports whether `nm` is a generated XAO prelude-mangled name `__xam_p<digits>_...`, whose embedded `/` is
# internal mangling rather than a module qualifier.
def xa_mod_xam_mangled_p(nm):
    return (
        (
            (lambda c: (al_bool((c >= 48)) and al_bool((c <= 57))))(al_at(nm, 7))
            if al_equal(al_sub(nm, 0, 7), "__xam_p")
            else None
        )
        if (al_len(nm) >= 8)
        else None
    )

# Owning module of a definition the enforcement pass walks: the module prefix of a `mod/name` definition, or,
# for an impl helper the trait lowering generated under the shared global naming contract, the module whose
# `(impl ...)` wrote it, recorded by Pass B under `__xat_own:<helper>`.
def xa_mod_own_of_def(lowfn, hassl, privmap):
    if al_truthy(hassl):
        return xa_mod_priv_of_fn(lowfn)
    else:
        hit = (xa_avl_get(("__xat_own:" + lowfn), privmap) if al_truthy(xa_tr_impl_helper_p(lowfn)) else None)
        if (hit is None):
            return None
        else:
            return tail(hit)

# Tests whether a name is one of the `__xat_impl_` helpers the trait lowering owns.
def xa_tr_impl_helper_p(nm):
    return (stringp(nm) and (al_bool((al_len(nm) >= 11)) and al_equal(al_sub(nm, 0, 11), "__xat_impl_")))

# Module that wrote one surface `(trait ...)` or `(impl ...)` block, read from the names module flattening
# qualified: a trait declares itself under its module, and an impl defines its methods under the module that
# wrote it, whichever module declared the trait. A top-level declaration is owned by no module.
def xa_mod_decl_own(f):
    hn = string_downcase(str(head(f)))
    if al_equal(hn, "trait"):
        hdr = (nth(1, f) if pairp(tail(f)) else None)
        if (pairp(hdr) and symbolp(head(hdr))):
            return xa_tr_name_mod(string_downcase(str(head(hdr))))
        else:
            return None
    else:
        return xa_tr_impl_owner(f)

# Post-expansion module security pass stripping `__xa_mod_*` wrappers, enforcing privacy, and verifying
# authorized `/` defs (`chk-types-p` enables type-annotation privacy checks before type-alias expansion).
def xa_mod_enforce_loop(forms, privmap, hasauth, authcounts, chk_types_p, acc):
    if (forms is None):
        return reverse(acc)
    else:
        f = head(forms)
        if (pairp(f) and symbolp(head(f))):
            hn = string_downcase(str(head(f)))
            if al_equal(hn, "__xa_mod_priv_meta"):
                return xa_mod_enforce_loop(tail(forms), privmap, hasauth, authcounts, chk_types_p, acc)
            elif al_equal(hn, "__xa_type_meta"):
                return xa_mod_enforce_loop(tail(forms), privmap, hasauth, authcounts, chk_types_p, cons(f, acc))
            elif al_equal(hn, "__xa_mod_top"):
                ownmod = nth(1, f)
                inner = nth(2, f)
                _ns = xa_mod_chk_mtop_inner_def(inner)
                _ok = xa_mod_chk_priv_loop_ex([inner], privmap, ownmod, chk_types_p)
                return xa_mod_enforce_loop(tail(forms), privmap, hasauth, authcounts, chk_types_p, cons(inner, acc))
            elif (al_equal(hn, "defun") or
                al_equal(hn, "defun-local") or
                al_equal(hn, "def") or
                al_equal(hn, "def-")):
                fn0 = (xa_def_hdr_name(nth(1, f)) if pairp(tail(f)) else None)
                if ((not (fn0 is None)) and pairp(tail(tail(f)))):
                    lowfn = string_downcase(str(fn0))
                    is_xamp = xa_mod_xam_mangled_p(lowfn)
                    hassl = (al_bool((not al_truthy(is_xamp))) and al_bool((string_find(lowfn, "/", 0) >= 0)))
                    cr = (
                        xa_mod_ac_consume(("fn:" + lowfn), authcounts)
                        if (al_truthy(hassl) and al_truthy(hasauth))
                        else cons(True, authcounts)
                    )
                    _auth = (
                        raise_err(("Module error: identifier cannot contain '/': " + str(fn0)))
                        if (head(cr) is None)
                        else True
                    )
                    ownmod = xa_mod_own_of_def(lowfn, hassl, privmap)
                    _ok = xa_mod_chk_defun_priv_in_ex(f, privmap, ownmod, chk_types_p)
                    nf = (
                        cons(sym("defun-local"), tail(f))
                        if ((al_equal(hn, "defun") or al_equal(hn, "def")) and
                            (not (xa_mod_priv_hit(lowfn, privmap) is None)))
                        else f
                    )
                    return xa_mod_enforce_loop(tail(forms), privmap, hasauth, tail(cr), chk_types_p, cons(nf, acc))
                else:
                    _ok = xa_mod_chk_priv_loop_ex([f], privmap, None, chk_types_p)
                    return xa_mod_enforce_loop(tail(forms), privmap, hasauth, authcounts, chk_types_p, cons(f, acc))
            elif al_equal(hn, "defmacro"):
                if (pairp(tail(f)) and symbolp(nth(1, f))):
                    lowfn = string_downcase(str(nth(1, f)))
                    is_xamp = xa_mod_xam_mangled_p(lowfn)
                    hassl = (al_bool((not al_truthy(is_xamp))) and al_bool((string_find(lowfn, "/", 0) >= 0)))
                    cr = (
                        xa_mod_ac_consume(("mac:" + lowfn), authcounts)
                        if (al_truthy(hassl) and al_truthy(hasauth))
                        else cons(True, authcounts)
                    )
                    _auth = (
                        raise_err(("Module error: identifier cannot contain '/': " + str(nth(1, f))))
                        if (head(cr) is None)
                        else True
                    )
                    ownmod = (xa_mod_priv_of_fn(lowfn) if al_truthy(hassl) else None)
                    _ok = xa_mod_chk_priv_loop_ex(tail(tail(tail(f))), privmap, ownmod, chk_types_p)
                    return xa_mod_enforce_loop(tail(forms), privmap, hasauth, tail(cr), chk_types_p, cons(f, acc))
                else:
                    _ok = xa_mod_chk_priv_loop_ex([f], privmap, None, chk_types_p)
                    return xa_mod_enforce_loop(tail(forms), privmap, hasauth, authcounts, chk_types_p, cons(f, acc))
            elif (al_equal(hn, "struct") or
                al_equal(hn, "defstruct") or
                al_equal(hn, "data") or
                al_equal(hn, "type")):
                if pairp(tail(f)):
                    hinfo = xa_parse_type_hdr(nth(1, f), ("Data error" if al_equal(hn, "data") else ("Type error" if al_equal(hn, "type") else "Struct error")))
                    tname = nth(0, hinfo)
                    hassl = al_bool((string_find(tname, "/", 0) >= 0))
                    cr = (
                        xa_mod_ac_consume(("typ:" + tname), authcounts)
                        if (al_truthy(hassl) and al_truthy(hasauth))
                        else cons(True, authcounts)
                    )
                    _auth = (
                        raise_err(("Module error: identifier cannot contain '/': " + tname))
                        if (head(cr) is None)
                        else True
                    )
                    ownmod = (xa_mod_priv_of_fn(tname) if al_truthy(hassl) else None)
                    _ok = xa_mod_chk_priv_loop_ex(tail(tail(f)), privmap, ownmod, chk_types_p)
                    return xa_mod_enforce_loop(tail(forms), privmap, hasauth, tail(cr), chk_types_p, cons(f, acc))
                else:
                    _ok = xa_mod_chk_priv_loop_ex([f], privmap, None, chk_types_p)
                    return xa_mod_enforce_loop(tail(forms), privmap, hasauth, authcounts, chk_types_p, cons(f, acc))
            elif al_equal(hn, "export"):
                _ok = xa_mod_chk_export_priv(tail(f), privmap)
                return xa_mod_enforce_loop(tail(forms), privmap, hasauth, authcounts, chk_types_p, cons(f, acc))
            elif (al_equal(hn, "trait") or al_equal(hn, "impl")):
                _ok = xa_mod_chk_priv_loop_ex([f], privmap, xa_mod_decl_own(f), chk_types_p)
                return xa_mod_enforce_loop(tail(forms), privmap, hasauth, authcounts, chk_types_p, cons(f, acc))
            elif (al_equal(hn, "__xa_struct_meta") or al_equal(hn, "__xa_data_meta")):
                if (al_truthy(hasauth) and pairp(tail(f)) and stringp(nth(1, f))):
                    tname = nth(1, f)
                    if (string_find(tname, "/", 0) >= 0):
                        cr = xa_mod_ac_consume(("typ:" + tname), authcounts)
                        _auth = (
                            raise_err(("Module error: identifier cannot contain '/': " + tname))
                            if (head(cr) is None)
                            else True
                        )
                        ehit = xa_avl_get(("exp:" + tname), tail(cr))
                        ac2 = (tail(cr) if (ehit is None) else xa_mod_ac_inc_list(tail(ehit), tail(cr)))
                        return xa_mod_enforce_loop(tail(forms), privmap, hasauth, ac2, chk_types_p, cons(f, acc))
                    else:
                        return xa_mod_enforce_loop(tail(forms), privmap, hasauth, authcounts, chk_types_p, cons(f, acc))
                else:
                    return xa_mod_enforce_loop(tail(forms), privmap, hasauth, authcounts, chk_types_p, cons(f, acc))
            else:
                _ok = xa_mod_chk_priv_loop_ex([f], privmap, None, chk_types_p)
                return xa_mod_enforce_loop(tail(forms), privmap, hasauth, authcounts, chk_types_p, cons(f, acc))
        else:
            _ok = xa_mod_chk_priv_loop_ex([f], privmap, None, chk_types_p)
            return xa_mod_enforce_loop(tail(forms), privmap, hasauth, authcounts, chk_types_p, cons(f, acc))

# Entry point running post-expansion module privacy and authorization enforcement with explicit `chk-types-p`.
def xa_mod_enforce_privs_opts(forms, chk_types_p):
    mr = xa_mod_find_privmeta(forms, None, None, None, None)
    if (nth(0, mr) is None):
        return forms
    else:
        return xa_mod_enforce_loop(forms, nth(1, mr), nth(2, mr), nth(3, mr), chk_types_p, None)

# Non-stripping pre-pass checking module privacy and `authcounts` before alias expansion or between macro waves.
def xa_mod_chk_privs_pre(forms):
    mr = xa_mod_find_privmeta(forms, None, None, None, None)
    if (nth(0, mr) is None):
        return True
    else:
        _ok = xa_mod_enforce_loop(forms, nth(1, mr), nth(2, mr), nth(3, mr), True, None)
        return True

# Entry point running post-expansion module privacy and authorization enforcement whenever module metadata is present.
def xa_mod_enforce_privs(forms):
    return xa_mod_enforce_privs_opts(forms, True)

# Extracts the function name symbol from either a plain symbol or a generic `(name tp1 ...)` header.
def xa_def_hdr_name(hdr):
    if symbolp(hdr):
        return hdr
    elif (pairp(hdr) and symbolp(head(hdr))):
        return head(hdr)
    else:
        return None

# Fast-path scan checking whether top-level forms or XIF metas contain any `(type ...)` alias definitions.
def xa_ta_has_alias_p(forms, ifm):
    if pairp(forms):
        f = head(forms)
        if (pairp(f) and symbolp(head(f)) and al_equal(string_downcase(str(head(f))), "type")):
            return True
        else:
            return xa_ta_has_alias_p(tail(forms), ifm)
    elif pairp(ifm):
        m = head(ifm)
        if (pairp(m) and symbolp(head(m)) and al_equal(string_downcase(str(head(m))), "__xa_type_meta")):
            return True
        else:
            return xa_ta_has_alias_p(None, tail(ifm))
    else:
        return None

# Collects lowercased `struct`/`defstruct`/`data` and XIF meta type names with arities to detect alias collisions.
def xa_ta_collect_sd_loop(forms, acc):
    if (forms is None):
        return acc
    else:
        f = head(forms)
        if (pairp(f) and symbolp(head(f)) and pairp(tail(f))):
            hn = string_downcase(str(head(f)))
            if (al_equal(hn, "struct") or al_equal(hn, "defstruct") or al_equal(hn, "data")):
                hinfo = xa_parse_type_hdr(nth(1, f), ("Data error" if al_equal(hn, "data") else "Struct error"))
                return xa_ta_collect_sd_loop(tail(forms), xa_avl_put(nth(0, hinfo), nth(1, hinfo), acc))
            elif (al_equal(hn, "__xa_struct_meta") or al_equal(hn, "__xa_data_meta")):
                nt = (nth(4, f) if (pairp(tail(tail(tail(tail(f))))) and numberp(nth(4, f))) else 0)
                return xa_ta_collect_sd_loop(tail(forms), xa_avl_put(nth(1, f), nt, acc))
            else:
                return xa_ta_collect_sd_loop(tail(forms), acc)
        else:
            return xa_ta_collect_sd_loop(tail(forms), acc)

# Validates that a `__xa_type_meta` type-parameter list is a proper list of distinct non-reserved strings.
# An `!e` entry is an EFFECT parameter and is accepted under the same rules a `(type (Handler !e) ...)`
# header parses, so a cross-unit effect-parameterized alias survives XIF/XAO interface validation.
def xa_ta_valid_tparams_p(tps, seen):
    if (tps is None):
        return True
    elif (pairp(tps) is None):
        return None
    else:
        p = head(tps)
        if (stringp(p) is None):
            return None
        else:
            low = string_downcase(p)
            if (al_equal(al_len(p), 0) or (string_find(p, "/", 0) >= 0)):
                return None
            elif al_equal(al_at(p, 0), 33):
                en = (al_sub(low, 1, al_len(low)) if (al_len(low) > 1) else "")
                if (al_equal(al_len(en), 0) or
                    al_equal(en, "pure") or
                    al_truthy(xa_cap_name_valid_p(en)) or
                    al_truthy(xa_type_fbip_base_p(en)) or
                    (not (xa_sb_has_p(low, seen) is None))):
                    return None
                else:
                    return xa_ta_valid_tparams_p(tail(tps), xa_avl_put(low, True, seen))
            elif al_truthy(xa_prim_type_name_p(low)):
                return None
            elif (not (xa_sb_has_p(low, seen) is None)):
                return None
            else:
                return xa_ta_valid_tparams_p(tail(tps), xa_avl_put(low, True, seen))

# Validates the shape and invariants of an `(__xa_type_meta name arity tparams target)` XIF record.
def xa_ta_valid_meta_p(m):
    return (
        (
            (
                (
                    (
                        (
                            lambda nm, ar, tps:
                                (
                                    (
                                        (
                                            (
                                                (
                                                    (
                                                        (
                                                            (al_equal(xa_list_len(tps), ar) if al_truthy(xa_ta_valid_tparams_p(tps, None)) else None)
                                                            if (ar >= 0)
                                                            else None
                                                        )
                                                        if al_truthy(xa_fixnum_fits(ar))
                                                        else None
                                                    )
                                                    if numberp(ar)
                                                    else None
                                                )
                                                if (xa_builtin_type_name_p(string_downcase(nm)) is None)
                                                else None
                                            )
                                            if (not al_equal(al_at(nm, 0), 33))
                                            else None
                                        )
                                        if (al_len(nm) > 0)
                                        else None
                                    )
                                    if stringp(nm)
                                    else None
                                )
                        )(nth(1, m), nth(2, m), nth(3, m))
                        if al_equal(string_downcase(str(head(m))), "__xa_type_meta")
                        else None
                    )
                    if symbolp(head(m))
                    else None
                )
                if al_equal(xa_list_len(m), 5)
                else None
            )
            if al_truthy(xa_proper_list_p(m))
            else None
        )
        if pairp(m)
        else None
    )

# Seeds the type-alias table from sibling-module `(__xa_type_meta name arity tparams target)` XIF records,
# rejecting malformed records, builtin hijacks, and struct/data collisions.
def xa_ta_seed_metas(ifm, sdmap, tamap):
    if (ifm is None):
        return tamap
    else:
        m = head(ifm)
        if (pairp(m) and symbolp(head(m)) and al_equal(string_downcase(str(head(m))), "__xa_type_meta")):
            if (xa_ta_valid_meta_p(m) is None):
                raise RuntimeError("Type error: malformed __xa_type_meta record")
            else:
                nm = string_downcase(nth(1, m))
                ent = [nth(2, m), nth(3, m), nth(4, m)]
                prev = xa_avl_get(nm, tamap)
                if (not (xa_sb_has_p(nm, sdmap) is None)):
                    raise RuntimeError(("Type error: type alias " + (nm + " conflicts with struct/data definition")))
                elif ((not (prev is None)) and (not al_equal(tail(prev), ent))):
                    raise RuntimeError(("Type error: duplicate type alias " + nm))
                else:
                    return xa_ta_seed_metas(tail(ifm), sdmap, xa_avl_put(nm, ent, tamap))
        else:
            return xa_ta_seed_metas(tail(ifm), sdmap, tamap)

# Collects and validates top-level `(type hdr target)` definitions, rejecting builtins, duplicates, and struct/data collisions.
def xa_ta_collect_aliases(forms, sdmap, tamap, order):
    if (forms is None):
        return cons(tamap, reverse(order))
    else:
        f = head(forms)
        if (pairp(f) and symbolp(head(f)) and al_equal(string_downcase(str(head(f))), "type")):
            if ((xa_proper_list_p(f) is None) or (not al_equal(xa_list_len(f), 3))):
                raise RuntimeError("Type error: expected (type Name Target)")
            else:
                hinfo = xa_parse_type_hdr(nth(1, f), "Type error")
                tname = nth(0, hinfo)
                ar = nth(1, hinfo)
                tps = nth(2, hinfo)
                tgt = nth(2, f)
                _effok = xa_validate_tdecl_effs([tgt], xa_hdr_effparams_only(tps, None))
                if (al_equal(al_len(tname), 0) or al_equal(al_at(tname, 0), 33)):
                    raise RuntimeError(("Type error: invalid type alias name " + tname))
                elif al_truthy(xa_builtin_type_name_p(tname)):
                    raise RuntimeError(("Type error: cannot redefine builtin type " + tname))
                elif (not (xa_sb_has_p(tname, tamap) is None)):
                    raise RuntimeError(("Type error: duplicate type alias " + tname))
                elif (not (xa_sb_has_p(tname, sdmap) is None)):
                    raise RuntimeError(("Type error: type alias " + (tname + " conflicts with struct/data definition")))
                else:
                    return xa_ta_collect_aliases(tail(forms), sdmap, xa_avl_put(tname, [ar, tps, tgt], tamap), cons(tname, order))
        else:
            return xa_ta_collect_aliases(tail(forms), sdmap, tamap, order)

# Builds an identity substitution map for enclosing generic type parameters so they shadow top-level type aliases.
def xa_ta_tpset_submap(tps, acc):
    if (tps is None):
        return acc
    else:
        return xa_ta_tpset_submap(tail(tps), xa_avl_put(head(tps), string_to_symbol(head(tps)), acc))

# Zips formal type-alias parameters with already-expanded argument types into a fresh capture-avoiding substitution map.
def xa_ta_bind_submap(tps, vals, acc):
    if ((tps is None) or (vals is None)):
        return acc
    else:
        return xa_ta_bind_submap(tail(tps), tail(vals), xa_avl_put(head(tps), head(vals), acc))

# Resolves one `!e` token of an alias body against the substitution map, returning the effect argument the
# instantiation bound to it, or the token unchanged when the alias does not parameterize it.
def xa_ta_sub_eff_tok(x, submap):
    if (symbolp(x) is None):
        return x
    else:
        hit = xa_avl_get(string_downcase(str(x)), submap)
        if (hit is None):
            return x
        else:
            return tail(hit)

# Substitutes effect arguments into every item of an `(!c1 !e ...)` effect list, splicing a list-valued
# argument in place and dropping `!pure` (the empty effect), which may not appear inside an effect list.
def xa_ta_sub_eff_list(xs, submap, acc):
    if (pairp(xs) is None):
        return reverse(acc)
    else:
        v = xa_ta_sub_eff_tok(head(xs), submap)
        if (v is None):
            return xa_ta_sub_eff_list(tail(xs), submap, acc)
        elif (symbolp(v) and al_equal(string_downcase(str(v)), "!pure")):
            return xa_ta_sub_eff_list(tail(xs), submap, acc)
        elif (pairp(v) and al_truthy(xa_proper_list_p(v))):
            return xa_ta_sub_eff_list(tail(xs), submap, xa_rev_prepend(v, acc))
        else:
            return xa_ta_sub_eff_list(tail(xs), submap, cons(v, acc))

# Substitutes the instantiated effect arguments into the `eff` slot of a `(fn (A ...) R eff)` inside a type
# alias body, so `(type (Handler !e) (fn (i64) i64 !e))` expands to `(fn (i64) i64 !pure)` at `(Handler !pure)`
# and to `(fn (i64) i64 !io)` at `(Handler !io)`. Without it the alias leaves an out-of-scope `!e` behind,
# which both rejects legitimate parameters and silently casts an effectful callback to a pure one.
def xa_ta_sub_eff(eff, submap):
    if (submap is None):
        return eff
    else:
        r = (xa_ta_sub_eff_tok(eff, submap) if symbolp(eff) else ((lambda l: (sym("!pure") if (l is None) else l))(xa_ta_sub_eff_list(eff, submap, None)) if (pairp(eff) and al_truthy(xa_proper_list_p(eff))) else eff))
        if al_truthy(xa_fn_eff_syntax_p(r)):
            return r
        else:
            raise RuntimeError("Type error: a type alias effect parameter needs an effect argument")

# Explicit-stack type-alias expander enforcing arity, capture-avoiding substitution (wrapping bare 0-arity
# struct/data names inside alias bodies as `(struct Name)`), cycle detection, and a work bound: `steps0` starts at
# minus the budget and every visited node (plus every alias application) counts one step until it passes 0.
def xa_ta_exp_eval(texpr, submap, vis, sdmap, tamap, kstk, steps0):
    steps = (steps0 + 1)
    return xa_ta_exp_eval_at(texpr, submap, vis, sdmap, tamap, kstk, steps)

# Dispatch body of `xa-ta-exp-eval` for one node once its visit has been charged to `steps`.
def xa_ta_exp_eval_at(texpr, submap, vis, sdmap, tamap, kstk, steps):
    if (steps > 0):
        raise RuntimeError("Type error: type alias expansion limit exceeded")
    elif symbolp(texpr):
        low = string_downcase(str(texpr))
        shit = xa_avl_get(low, submap)
        if (not (shit is None)):
            return xa_ta_exp_cont(tail(shit), sdmap, tamap, kstk, steps)
        else:
            ent = xa_sb_get_val(low, tamap)
            if (ent is None):
                arity = (xa_sb_get_val(low, sdmap) if al_truthy(vis) else None)
                if al_equal(arity, 0):
                    return xa_ta_exp_cont([sym("struct"), texpr], sdmap, tamap, kstk, steps)
                else:
                    return xa_ta_exp_cont(texpr, sdmap, tamap, kstk, steps)
            else:
                ar = head(ent)
                tgt = nth(2, ent)
                if (ar > 0):
                    raise RuntimeError(("Type error: Type alias " + (low + (" expects " + (str(ar) + (" type argument, got 0" if al_equal(ar, 1) else " type arguments, got 0"))))))
                elif (not (xa_sb_has_p(low, vis) is None)):
                    raise RuntimeError(("Type error: cyclic type alias " + low))
                else:
                    return xa_ta_exp_eval(tgt, None, xa_avl_put(low, True, vis), sdmap, tamap, kstk, (steps + 1))
    elif (pairp(texpr) and al_truthy(xa_proper_list_p(texpr)) and symbolp(head(texpr))):
        hd = head(texpr)
        hs = string_downcase(str(hd))
        args = tail(texpr)
        if al_equal(hs, "struct"):
            return xa_ta_exp_cont(texpr, sdmap, tamap, kstk, steps)
        elif al_equal(hs, "fn"):
            alen = xa_list_len(args)
            if ((al_equal(alen, 2) or al_equal(alen, 3)) and al_truthy(xa_proper_list_p(head(args)))):
                fps = head(args)
                fret = nth(1, args)
                haseff = al_equal(alen, 3)
                feff = (xa_ta_sub_eff(nth(2, args), submap) if al_equal(alen, 3) else None)
                if (fps is None):
                    return xa_ta_exp_eval(fret, submap, vis, sdmap, tamap, cons([2, hd, None, haseff, feff], kstk), steps)
                else:
                    return xa_ta_exp_eval(head(fps), submap, vis, sdmap, tamap, cons([1, hd, None, tail(fps), fret, submap, vis, haseff, feff], kstk), steps)
            else:
                return xa_ta_exp_cont(texpr, sdmap, tamap, kstk, steps)
        else:
            ent = xa_sb_get_val(hs, tamap)
            if al_truthy(ent):
                ar = head(ent)
                tps = nth(1, ent)
                tgt = nth(2, ent)
                got = xa_list_len(args)
                if (not al_equal(ar, got)):
                    raise RuntimeError(("Type error: Type alias " + (hs + (" expects " + (str(ar) + ((" type argument, got " if al_equal(ar, 1) else " type arguments, got ") + str(got)))))))
                elif (not (xa_sb_has_p(hs, vis) is None)):
                    raise RuntimeError(("Type error: cyclic type alias " + hs))
                elif (args is None):
                    return xa_ta_exp_eval(tgt, None, xa_avl_put(hs, True, vis), sdmap, tamap, kstk, (steps + 1))
                else:
                    return xa_ta_exp_eval(head(args), submap, vis, sdmap, tamap, cons([3, hs, tps, tgt, None, tail(args), submap, vis], kstk), (steps + 1))
            elif (args is None):
                return xa_ta_exp_cont(texpr, sdmap, tamap, kstk, steps)
            else:
                return xa_ta_exp_eval(head(args), submap, vis, sdmap, tamap, cons([0, hd, None, tail(args), submap, vis], kstk), steps)
    else:
        return xa_ta_exp_cont(texpr, sdmap, tamap, kstk, steps)

# Continuation machine for `xa-ta-exp-eval` rebuilding expanded type constructors, `fn` signatures, and alias instantiations
# (a bottom `(4)` frame returns `(value . steps)` so callers can charge the work to a shared budget).
def xa_ta_exp_cont(val, sdmap, tamap, kstk, steps):
    if (kstk is None):
        return val
    else:
        fr = head(kstk)
        rem = tail(kstk)
        kind = head(fr)
        if al_equal(kind, 0):
            ndone = cons(val, nth(2, fr))
            todo = nth(3, fr)
            if (todo is None):
                return xa_ta_exp_cont(cons(nth(1, fr), reverse(ndone)), sdmap, tamap, rem, steps)
            else:
                return xa_ta_exp_eval(head(todo), nth(4, fr), nth(5, fr), sdmap, tamap, cons([0, nth(1, fr), ndone, tail(todo), nth(4, fr), nth(5, fr)], rem), steps)
        elif al_equal(kind, 1):
            ndone = cons(val, nth(2, fr))
            todo = nth(3, fr)
            if (todo is None):
                return xa_ta_exp_eval(nth(4, fr), nth(5, fr), nth(6, fr), sdmap, tamap, cons([2, nth(1, fr), reverse(ndone), nth(7, fr), nth(8, fr)], rem), steps)
            else:
                return xa_ta_exp_eval(head(todo), nth(5, fr), nth(6, fr), sdmap, tamap, cons(
                    [1, nth(1, fr), ndone, tail(todo), nth(4, fr), nth(5, fr), nth(6, fr), nth(7, fr), nth(8, fr)],
                    rem
                ), steps)
        elif al_equal(kind, 2):
            if al_truthy(nth(3, fr)):
                return xa_ta_exp_cont([nth(1, fr), nth(2, fr), val, nth(4, fr)], sdmap, tamap, rem, steps)
            else:
                return xa_ta_exp_cont([nth(1, fr), nth(2, fr), val], sdmap, tamap, rem, steps)
        elif al_equal(kind, 4):
            return cons(val, steps)
        else:
            ndone = cons(val, nth(4, fr))
            todo = nth(5, fr)
            if (todo is None):
                sub1 = xa_ta_bind_submap(nth(2, fr), reverse(ndone), None)
                return xa_ta_exp_eval(nth(3, fr), sub1, xa_avl_put(nth(1, fr), True, nth(7, fr)), sdmap, tamap, rem, (steps + 1))
            else:
                return xa_ta_exp_eval(head(todo), nth(6, fr), nth(7, fr), sdmap, tamap, cons([3, nth(1, fr), nth(2, fr), nth(3, fr), ndone, tail(todo), nth(6, fr), nth(7, fr)], rem), steps)

# Per-expansion type size/work cap (`tlim`): 2048 nodes in the Tier-1 sandbox (`nodelim` > 0), 100000 otherwise.
def xa_ta_type_lim(nodelim):
    if (nodelim > 0):
        return 2048
    else:
        return 100000

# Total budget for eagerly expanding every declared alias (used or not): the sandbox node limit, else 1000000.
def xa_ta_total_lim(nodelim):
    if (nodelim > 0):
        return nodelim
    else:
        return 1000000

# Rejects an expanded type whose tree size (shared alias arguments counted once per occurrence) exceeds `lim`
# nodes, so every later tree walk over it stays bounded; returns the node count otherwise.
def xa_ta_chk_size(etgt, lim):
    n = (xa_mac_count_nodes_lim([etgt], 0, lim) if pairp(etgt) else 1)
    if (n > lim):
        raise RuntimeError("Type error: type alias expansion exceeds the type size budget")
    else:
        return n

# Expands all type aliases inside a single surface type expression under active type-parameter shadowing `submap`,
# bounding both the expansion work and the expanded tree size by `tlim`.
def xa_ta_rw_type(texpr, submap, sdmap, tamap, tlim):
    et = xa_ta_exp_eval(texpr, submap, None, sdmap, tamap, None, (0 - tlim))
    _n = xa_ta_chk_size(et, tlim)
    return et

# Validates a fully expanded type-alias target expression against declared types and the alias's own `tpset`.
def xa_ta_check_target(etgt, declstbl, tpset):
    _v = xa_norm_type_validate_loop([cons(etgt, None)], declstbl, None, tpset, None)
    if symbolp(etgt):
        s = string_downcase(str(etgt))
        if ((al_len(s) > 0) and al_equal(al_at(s, 0), 33)):
            return True
        elif al_truthy(xa_prim_type_name_in_p(s, declstbl, None)):
            if (al_equal(s, "values") or
                al_equal(s, "struct") or
                al_equal(s, "data") or
                al_equal(s, "type") or
                al_equal(s, "module") or
                al_equal(s, "import") or
                al_equal(s, "t") or
                al_equal(s, "nil") or
                al_equal(s, "_") or
                al_equal(s, "?") or
                al_equal(s, "tuple")):
                raise RuntimeError(("Type error: invalid type alias target " + s))
            else:
                return True
        elif ((not (tpset is None)) and (not (xa_sb_has_p(s, tpset) is None))):
            return True
        elif (not (xa_lookup_tdecl_info(s, declstbl, None) is None)):
            return True
        else:
            raise RuntimeError(("Type error: unknown type " + s))
    elif pairp(etgt):
        return True
    else:
        raise RuntimeError(("Type error: invalid type alias target " + str(etgt)))

# Eagerly expands every declared alias body to catch unused cycles/arity/unknown-type errors and builds `__xa_type_meta`
# records. Expansion work plus expanded size of all aliases share one `budget` (each also capped by `tlim`), so even
# unused declarations (`(type (D1 a) (D0 (D0 a)))` chains) fail fast before any tree walk over their targets.
def xa_ta_validate_all(order, sdmap, declstbl, tamap, strict, tlim, budget, acc):
    if (order is None):
        return reverse(acc)
    else:
        nm = head(order)
        ent = xa_sb_get_val(nm, tamap)
        ar = nth(0, ent)
        tps = nth(1, ent)
        tgt = nth(2, ent)
        tpset = xa_str_list_to_avl(tps, None)
        sub0 = xa_ta_tpset_submap(tps, None)
        vis0 = xa_avl_put(nm, True, None)
        cap = (budget if (budget < tlim) else tlim)
        r = xa_ta_exp_eval(tgt, sub0, vis0, sdmap, tamap, [[4]], (0 - cap))
        etgt = head(r)
        used = (cap + tail(r))
        rest = (budget - used)
        n = xa_ta_chk_size(etgt, (rest if (rest < tlim) else tlim))
        _chk = (xa_ta_check_target(etgt, declstbl, tpset) if al_truthy(strict) else True)
        return xa_ta_validate_all(tail(order), sdmap, declstbl, tamap, strict, tlim, (rest - n), cons([sym("__xa_type_meta"), nm, ar, tps, etgt], acc))

# Explicit-stack helper expanding alias types inside a list of expressions.
def xa_ta_rw_expr_list(xs, submap, sdmap, tamap, tlim, kstk):
    if (xs is None):
        return xa_ta_rw_expr_cont(None, submap, sdmap, tamap, tlim, kstk)
    else:
        return xa_ta_rw_expr_eval(head(xs), submap, sdmap, tamap, tlim, cons([0, None, tail(xs)], kstk))

# Explicit-stack helper expanding alias types inside `case`/`match`/`recv-match` clause bodies while keeping keys/patterns intact.
def xa_ta_rw_expr_clauses(cls, isrecv, submap, sdmap, tamap, tlim, kstk):
    if (cls is None):
        return xa_ta_rw_expr_cont(None, submap, sdmap, tamap, tlim, kstk)
    else:
        cl0 = head(cls)
        if (pairp(cl0) is None):
            return xa_ta_rw_expr_clauses(tail(cls), isrecv, submap, sdmap, tamap, tlim, kstk)
        elif (al_truthy(isrecv) and
            pairp(head(cl0)) and
            symbolp(head(head(cl0))) and
            al_equal(string_downcase(str(head(head(cl0)))), ":after") and
            pairp(tail(head(cl0)))):
            return xa_ta_rw_expr_eval(nth(1, head(cl0)), submap, sdmap, tamap, tlim, cons([5, None, tail(cls), tail(cl0), isrecv], kstk))
        else:
            return xa_ta_rw_expr_list(tail(cl0), submap, sdmap, tamap, tlim, cons([4, None, tail(cls), head(cl0), isrecv], kstk))

# Rewrites a single `let`/`let*`/`par-let` binding LHS to expand any type alias in `((x T) init)`; a malformed typed
# binder keeps its extra elements or dotted tail so `xa-mac-rw-bnd-type-in` still rejects it.
def xa_ta_rw_bnd_lhs(b, submap, sdmap, tamap, tlim):
    if (pairp(b) and pairp(head(b)) and pairp(tail(head(b)))):
        return cons(
            head(head(b)),
            cons(xa_ta_rw_type(nth(1, head(b)), submap, sdmap, tamap, tlim), tail(tail(head(b))))
        )
    elif pairp(b):
        return head(b)
    else:
        return b

# Tests whether a binding list holds only proper untyped `(name init)` pairs, which `xa-ta-rw-expr-eval` rebuilds
# unchanged (a typed `((x T) init)` binder or any other shape may be rewritten or rejected).
def xa_ta_rw_bnds_plain_p(bnds):
    if (bnds is None):
        return True
    elif (pairp(bnds) is None):
        return None
    else:
        b = head(bnds)
        if (pairp(b) and
            pairp(tail(b)) and
            (tail(tail(b)) is None) and
            (not (pairp(head(b)) and pairp(tail(head(b)))))):
            return xa_ta_rw_bnds_plain_p(tail(bnds))
        else:
            return None

# Compound-expression step of `xa-rw-need-loop` mode 1, dispatching on the head exactly as `xa-ta-rw-expr-eval` does
# (symbols are interned case-folded); every form that can carry a type (typed binders, `lambda`, `mv-let`, `bind`,
# `recv-match`) counts as needing the rewrite.
def xa_ta_rw_need_expr(x, kind, rest, stk):
    hd = head(x)
    args = tail(x)
    if (symbolp(hd) is None):
        return xa_rw_need_loop(0, x, xa_rw_need_push(kind, rest, stk), 1)
    else:
        __xar_case_k = hd
        if al_equal(__xar_case_k, sym("quote")) or al_equal(__xar_case_k, sym("quasiquote")):
            return xa_rw_need_loop(kind, rest, stk, 1)
        elif al_equal(__xar_case_k, sym("let")) or al_equal(__xar_case_k, sym("let*")):
            return xa_ta_rw_need_let(args, kind, rest, stk)
        elif al_equal(__xar_case_k, sym("par-let")):
            if (pairp(args) and al_truthy(xa_mod_bnds_pair_list_p(head(args)))):
                return xa_ta_rw_need_let(args, kind, rest, stk)
            else:
                return xa_rw_need_loop(0, args, xa_rw_need_push(kind, rest, stk), 1)
        elif al_equal(__xar_case_k, sym("lambda")) or al_equal(__xar_case_k, sym("mv-let")) or al_equal(__xar_case_k, sym("bind")):
            if pairp(args):
                return True
            else:
                return xa_rw_need_loop(kind, rest, stk, 1)
        elif al_equal(__xar_case_k, sym("cond")):
            if (args is None):
                return xa_rw_need_loop(kind, rest, stk, 1)
            else:
                return xa_rw_need_loop(2, args, xa_rw_need_push(kind, rest, stk), 1)
        elif al_equal(__xar_case_k, sym("case")) or al_equal(__xar_case_k, sym("match")):
            if pairp(args):
                return xa_rw_need_loop(4, args, xa_rw_need_push(kind, rest, stk), 1)
            else:
                return xa_rw_need_loop(kind, rest, stk, 1)
        elif al_equal(__xar_case_k, sym("recv-match")):
            return True
        else:
            hn = str(hd)
            if al_equal(hn, "__xa_vec_lit"):
                return xa_rw_need_loop(kind, rest, stk, 1)
            elif al_equal(hn, "__xa_setq"):
                if pairp(args):
                    return xa_rw_need_loop(0, tail(args), xa_rw_need_push(kind, rest, stk), 1)
                else:
                    return xa_rw_need_loop(kind, rest, stk, 1)
            else:
                return xa_rw_need_loop(0, args, xa_rw_need_push(kind, rest, stk), 1)

# `let`/`let*`/`par-let` step of `xa-ta-rw-need-expr`: plain bindings are scanned (initializers, then the body),
# anything else needs the rewrite.
def xa_ta_rw_need_let(args, kind, rest, stk):
    if (pairp(args) and al_truthy(xa_ta_rw_bnds_plain_p(head(args)))):
        return xa_rw_need_loop(1, head(args), xa_rw_need_push(0, tail(args), xa_rw_need_push(kind, rest, stk)), 1)
    else:
        return True

# Explicit-stack expression walker expanding type aliases in typed `let`/`let*`/`par-let` bindings across function bodies.
def xa_ta_rw_expr_eval(expr, submap, sdmap, tamap, tlim, kstk):
    if (pairp(expr) is None):
        return xa_ta_rw_expr_cont(expr, submap, sdmap, tamap, tlim, kstk)
    else:
        hd = head(expr)
        args = tail(expr)
        if (symbolp(hd) is None):
            return xa_ta_rw_expr_list(expr, submap, sdmap, tamap, tlim, kstk)
        else:
            hn = string_downcase(str(hd))
            if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit") or al_equal(hn, "quasiquote")):
                return xa_ta_rw_expr_cont(expr, submap, sdmap, tamap, tlim, kstk)
            elif (al_equal(hn, "let") or
                al_equal(hn, "let*") or
                (al_equal(hn, "par-let") and pairp(args) and al_truthy(xa_mod_bnds_pair_list_p(head(args))))):
                bnds = head(args)
                body = tail(args)
                if (bnds is None):
                    return xa_ta_rw_expr_list(body, submap, sdmap, tamap, tlim, cons([1, [hd, None]], kstk))
                else:
                    b0 = head(bnds)
                    nlhs = xa_ta_rw_bnd_lhs(b0, submap, sdmap, tamap, tlim)
                    return xa_ta_rw_expr_eval(nth(1, b0), submap, sdmap, tamap, tlim, cons([2, hd, None, tail(bnds), body, nlhs], kstk))
            elif al_equal(hn, "lambda"):
                if pairp(args):
                    lh = xa_parse_lambda_hdr(args)
                    nps = xa_ta_rw_params(nth(0, lh), submap, sdmap, tamap, tlim, None)
                    pfx = (
                        [hd, nps, sym("->"), xa_ta_rw_type(nth(3, lh), submap, sdmap, tamap, tlim)]
                        if al_truthy(nth(2, lh))
                        else [hd, nps]
                    )
                    return xa_ta_rw_expr_list(nth(4, lh), submap, sdmap, tamap, tlim, cons([1, pfx], kstk))
                else:
                    return xa_ta_rw_expr_cont(expr, submap, sdmap, tamap, tlim, kstk)
            elif (al_equal(hn, "mv-let") or al_equal(hn, "bind")):
                if pairp(args):
                    nps = xa_ta_rw_params(head(args), submap, sdmap, tamap, tlim, None)
                    return xa_ta_rw_expr_list(tail(args), submap, sdmap, tamap, tlim, cons([1, [hd, nps]], kstk))
                else:
                    return xa_ta_rw_expr_cont(expr, submap, sdmap, tamap, tlim, kstk)
            elif al_equal(hn, "__xa_setq"):
                if pairp(args):
                    return xa_ta_rw_expr_list(tail(args), submap, sdmap, tamap, tlim, cons([1, [hd, head(args)]], kstk))
                else:
                    return xa_ta_rw_expr_cont(expr, submap, sdmap, tamap, tlim, kstk)
            elif al_equal(hn, "cond"):
                if (args is None):
                    return xa_ta_rw_expr_cont(expr, submap, sdmap, tamap, tlim, kstk)
                else:
                    return xa_ta_rw_expr_list(head(args), submap, sdmap, tamap, tlim, cons([3, None, tail(args)], cons([1, [hd]], kstk)))
            elif (al_equal(hn, "case") or al_equal(hn, "match")):
                if pairp(args):
                    return xa_ta_rw_expr_eval(head(args), submap, sdmap, tamap, tlim, cons([6, hd, tail(args)], kstk))
                else:
                    return xa_ta_rw_expr_cont(expr, submap, sdmap, tamap, tlim, kstk)
            elif al_equal(hn, "recv-match"):
                return xa_ta_rw_expr_clauses(args, True, submap, sdmap, tamap, tlim, cons([1, [hd]], kstk))
            else:
                return xa_ta_rw_expr_list(args, submap, sdmap, tamap, tlim, cons([1, [hd]], kstk))

# Continuation machine for `xa-ta-rw-expr-eval` reconstructing rewritten expression trees.
def xa_ta_rw_expr_cont(val, submap, sdmap, tamap, tlim, kstk):
    if (kstk is None):
        return val
    else:
        fr = head(kstk)
        rem = tail(kstk)
        kind = head(fr)
        if al_equal(kind, 0):
            ndone = cons(val, nth(1, fr))
            todo = nth(2, fr)
            if (todo is None):
                return xa_ta_rw_expr_cont(reverse(ndone), submap, sdmap, tamap, tlim, rem)
            else:
                return xa_ta_rw_expr_eval(head(todo), submap, sdmap, tamap, tlim, cons([0, ndone, tail(todo)], rem))
        elif al_equal(kind, 1):
            return xa_ta_rw_expr_cont(xa_append_fast(nth(1, fr), val), submap, sdmap, tamap, tlim, rem)
        elif al_equal(kind, 2):
            hd = nth(1, fr)
            ndone = cons([nth(5, fr), val], nth(2, fr))
            btodo = nth(3, fr)
            body = nth(4, fr)
            if (btodo is None):
                return xa_ta_rw_expr_list(body, submap, sdmap, tamap, tlim, cons([1, [hd, reverse(ndone)]], rem))
            else:
                bn = head(btodo)
                nlhs = xa_ta_rw_bnd_lhs(bn, submap, sdmap, tamap, tlim)
                return xa_ta_rw_expr_eval(nth(1, bn), submap, sdmap, tamap, tlim, cons([2, hd, ndone, tail(btodo), body, nlhs], rem))
        elif al_equal(kind, 3):
            ndone = cons(val, nth(1, fr))
            todo = nth(2, fr)
            if (todo is None):
                return xa_ta_rw_expr_cont(reverse(ndone), submap, sdmap, tamap, tlim, rem)
            else:
                return xa_ta_rw_expr_list(head(todo), submap, sdmap, tamap, tlim, cons([3, ndone, tail(todo)], rem))
        elif al_equal(kind, 4):
            ndone = cons(cons(nth(3, fr), val), nth(1, fr))
            todo = nth(2, fr)
            isrecv = nth(4, fr)
            if (todo is None):
                return xa_ta_rw_expr_cont(reverse(ndone), submap, sdmap, tamap, tlim, rem)
            else:
                nxt = head(todo)
                if (al_truthy(isrecv) and
                    pairp(head(nxt)) and
                    symbolp(head(head(nxt))) and
                    al_equal(string_downcase(str(head(head(nxt)))), ":after") and
                    pairp(tail(head(nxt)))):
                    return xa_ta_rw_expr_eval(nth(1, head(nxt)), submap, sdmap, tamap, tlim, cons([5, ndone, tail(todo), tail(nxt), isrecv], rem))
                else:
                    return xa_ta_rw_expr_list(tail(nxt), submap, sdmap, tamap, tlim, cons([4, ndone, tail(todo), head(nxt), isrecv], rem))
        elif al_equal(kind, 5):
            return xa_ta_rw_expr_list(nth(3, fr), submap, sdmap, tamap, tlim, cons([4, nth(1, fr), nth(2, fr), [sym(":after"), val], nth(4, fr)], rem))
        else:
            return xa_ta_rw_expr_clauses(nth(2, fr), None, submap, sdmap, tamap, tlim, cons([1, [nth(1, fr), val]], rem))

# Expands type aliases across a function's formal parameter types and any inline refinement predicates; any other
# shape (extra elements, a dotted entry, a bare-symbol or dotted list tail) is kept verbatim for the later checks.
def xa_ta_rw_params(ps, submap, sdmap, tamap, tlim, acc):
    if (ps is None):
        return reverse(acc)
    elif (not pairp(ps)):
        return xa_rev_prepend(acc, ps)
    else:
        p = head(ps)
        if (pairp(p) and pairp(tail(p))):
            nt = xa_ta_rw_type(nth(1, p), submap, sdmap, tamap, tlim)
            tl = tail(tail(p))
            return xa_ta_rw_params(tail(ps), submap, sdmap, tamap, tlim, cons(
                (
                    cons(
                        head(p),
                        cons(nt, cons(xa_ta_rw_expr_eval(head(tl), submap, sdmap, tamap, tlim, None), tail(tl)))
                    )
                    if pairp(tl)
                    else cons(head(p), cons(nt, tl))
                ),
                acc
            ))
        else:
            return xa_ta_rw_params(tail(ps), submap, sdmap, tamap, tlim, cons(p, acc))

# Expands type aliases in a `->` return annotation, separating `(Type (pred result ...))` refinements from parameterized types.
def xa_ta_rw_ret(rawret, submap, sdmap, tamap, tlim):
    if (pairp(rawret) and
        al_truthy(xa_proper_list_p(rawret)) and
        pairp(tail(rawret)) and
        (tail(tail(rawret)) is None) and
        pairp(nth(1, rawret))):
        t0 = head(rawret)
        p0 = nth(1, rawret)
        res_is_tp = (al_bool((not (submap is None))) and al_bool((not (xa_sb_has_p("result", submap) is None))))
        ment_res = (xa_ret_mentions_result_p(p0) if (res_is_tp is None) else None)
        if symbolp(t0):
            ts = string_downcase(str(t0))
            if (al_equal(ts, "values") or
                al_equal(ts, "fn") or
                al_equal(ts, "struct") or
                al_equal(ts, "?") or
                al_equal(ts, "tuple")):
                return xa_ta_rw_type(rawret, submap, sdmap, tamap, tlim)
            elif (not (xa_avl_get(ts, tamap) is None)):
                ar = nth(0, tail(xa_avl_get(ts, tamap)))
                if (al_equal(ar, 1) and (ment_res is None)):
                    return xa_ta_rw_type(rawret, submap, sdmap, tamap, tlim)
                else:
                    return [
                        xa_ta_rw_type(t0, submap, sdmap, tamap, tlim),
                        xa_ta_rw_expr_eval(p0, submap, sdmap, tamap, tlim, None)
                    ]
            elif (not (xa_avl_get(ts, sdmap) is None)):
                ar = tail(xa_avl_get(ts, sdmap))
                if (al_equal(ar, 1) and (ment_res is None)):
                    return xa_ta_rw_type(rawret, submap, sdmap, tamap, tlim)
                else:
                    return [
                        xa_ta_rw_type(t0, submap, sdmap, tamap, tlim),
                        xa_ta_rw_expr_eval(p0, submap, sdmap, tamap, tlim, None)
                    ]
            elif (al_equal(ts, "list") or
                al_equal(ts, "vec") or
                al_equal(ts, "pvec") or
                al_equal(ts, "!vec") or
                al_equal(ts, "future") or
                al_equal(ts, "pid")):
                if (al_truthy(ment_res) or al_truthy(xa_ret_pred_head_ctx_p(p0, [sym("ta"), sdmap, tamap]))):
                    return [
                        xa_ta_rw_type(t0, submap, sdmap, tamap, tlim),
                        xa_ta_rw_expr_eval(p0, submap, sdmap, tamap, tlim, None)
                    ]
                else:
                    return xa_ta_rw_type(rawret, submap, sdmap, tamap, tlim)
            else:
                return [
                    xa_ta_rw_type(t0, submap, sdmap, tamap, tlim),
                    xa_ta_rw_expr_eval(p0, submap, sdmap, tamap, tlim, None)
                ]
        else:
            return [
                xa_ta_rw_type(t0, submap, sdmap, tamap, tlim),
                xa_ta_rw_expr_eval(p0, submap, sdmap, tamap, tlim, None)
            ]
    else:
        return xa_ta_rw_type(rawret, submap, sdmap, tamap, tlim)

# Expands type aliases across `struct`/`defstruct` or ADT variant field type annotations, keeping extra spec elements and
# an improper tail verbatim so `xa-mac-validate-fields` still rejects them after this pass.
def xa_ta_rw_struct_fields(fields, submap, sdmap, tamap, tlim, acc):
    if (fields is None):
        return reverse(acc)
    elif (not pairp(fields)):
        return xa_rev_prepend(acc, fields)
    else:
        sp = head(fields)
        if (pairp(sp) and pairp(tail(sp))):
            return xa_ta_rw_struct_fields(tail(fields), submap, sdmap, tamap, tlim, cons(
                cons(head(sp), cons(xa_ta_rw_type(nth(1, sp), submap, sdmap, tamap, tlim), tail(tail(sp)))),
                acc
            ))
        else:
            return xa_ta_rw_struct_fields(tail(fields), submap, sdmap, tamap, tlim, cons(sp, acc))

# Expands type aliases across all variant field lists of a `data` declaration (an improper variant tail is kept).
def xa_ta_rw_data_vars(vars, submap, sdmap, tamap, tlim, acc):
    if (vars is None):
        return reverse(acc)
    elif (not pairp(vars)):
        return xa_rev_prepend(acc, vars)
    else:
        v = head(vars)
        if pairp(v):
            return xa_ta_rw_data_vars(tail(vars), submap, sdmap, tamap, tlim, cons(cons(head(v), xa_ta_rw_struct_fields(tail(v), submap, sdmap, tamap, tlim, None)), acc))
        else:
            return xa_ta_rw_data_vars(tail(vars), submap, sdmap, tamap, tlim, cons(v, acc))

# Populates a temporary `__typ_decl:` lookup table from struct/data/alias maps for single-field struct parsing.
def xa_ta_put_decls(ks, src, ista, stbl):
    if (ks is None):
        return stbl
    else:
        k = head(ks)
        v = tail(xa_avl_get(k, src))
        ar = (nth(0, v) if al_truthy(ista) else v)
        return xa_ta_put_decls(tail(ks), src, ista, xa_avl_put(("__typ_decl:" + k), [True, ar, None], stbl))

# Top-level type-alias expansion driver: strips `(type ...)` forms and expands aliases in all type positions.
def xa_ta_rw_top_loop(forms, sdmap, declstbl, tamap, tlim, acc):
    if (forms is None):
        return reverse(acc)
    else:
        f = head(forms)
        if (pairp(f) and symbolp(head(f))):
            hn = string_downcase(str(head(f)))
            if al_equal(hn, "type"):
                return xa_ta_rw_top_loop(tail(forms), sdmap, declstbl, tamap, tlim, acc)
            elif (al_equal(hn, "export") or
                al_equal(hn, "extern-c") or
                al_equal(hn, "export-c") or
                al_equal(hn, "__xa_mod_priv_meta") or
                al_equal(hn, "__xa_struct_meta") or
                al_equal(hn, "__xa_data_meta") or
                al_equal(hn, "__xa_type_meta")):
                return xa_ta_rw_top_loop(tail(forms), sdmap, declstbl, tamap, tlim, cons(f, acc))
            elif al_equal(hn, "__xa_mod_top"):
                ni = xa_ta_rw_expr_eval(nth(2, f), None, sdmap, tamap, tlim, None)
                return xa_ta_rw_top_loop(tail(forms), sdmap, declstbl, tamap, tlim, cons([sym("__xa_mod_top"), nth(1, f), ni], acc))
            elif (al_equal(hn, "struct") or al_equal(hn, "defstruct")):
                hdr = nth(1, f)
                hinfo = xa_parse_type_hdr(hdr, "Struct error")
                tps = nth(2, hinfo)
                tpset = xa_str_list_to_avl(tps, None)
                sub0 = xa_ta_tpset_submap(tps, None)
                fields = xa_mac_struct_fields_in_with(f, declstbl, tpset)
                nfields = xa_ta_rw_struct_fields(fields, sub0, sdmap, tamap, tlim, None)
                return xa_ta_rw_top_loop(tail(forms), sdmap, declstbl, tamap, tlim, cons(cons(head(f), cons(hdr, nfields)), acc))
            elif al_equal(hn, "data"):
                hdr = nth(1, f)
                hinfo = xa_parse_type_hdr(hdr, "Data error")
                sub0 = xa_ta_tpset_submap(nth(2, hinfo), None)
                nvs = xa_ta_rw_data_vars(tail(tail(f)), sub0, sdmap, tamap, tlim, None)
                return xa_ta_rw_top_loop(tail(forms), sdmap, declstbl, tamap, tlim, cons(cons(head(f), cons(hdr, nvs)), acc))
            elif (al_equal(hn, "def") or
                al_equal(hn, "def-") or
                al_equal(hn, "defun") or
                al_equal(hn, "defun-local")):
                hdr = nth(1, f)
                tps = (nth(2, xa_parse_fn_hdr(hdr, "Function error")) if pairp(hdr) else None)
                sub0 = xa_ta_tpset_submap(tps, None)
                nps = xa_ta_rw_params(nth(2, f), sub0, sdmap, tamap, tlim, None)
                sig = xa_split_defun_sig(tail(tail(tail(f))))
                hasret = nth(0, sig)
                nret = (xa_ta_rw_ret(nth(1, sig), sub0, sdmap, tamap, tlim) if al_truthy(hasret) else None)
                hascap = nth(2, sig)
                rawcap = nth(3, sig)
                body = nth(4, sig)
                nbody = (
                    xa_ta_rw_expr_list(body, sub0, sdmap, tamap, tlim, None)
                    if al_truthy(xa_rw_need_loop(0, body, None, 1))
                    else body
                )
                withcap = (cons(rawcap, nbody) if al_truthy(hascap) else nbody)
                nrest = (cons(sym("->"), cons(nret, withcap)) if al_truthy(hasret) else withcap)
                return xa_ta_rw_top_loop(tail(forms), sdmap, declstbl, tamap, tlim, cons(cons(head(f), cons(hdr, cons(nps, nrest))), acc))
            else:
                return xa_ta_rw_top_loop(tail(forms), sdmap, declstbl, tamap, tlim, cons(xa_ta_rw_expr_eval(f, None, sdmap, tamap, tlim, None), acc))
        else:
            return xa_ta_rw_top_loop(tail(forms), sdmap, declstbl, tamap, tlim, cons(f, acc))

# Expands all local and XIF-seeded type aliases across `forms` before struct/data collection and macro expansion.
def xa_expand_type_aliases_if(forms, ifm):
    return xa_expand_type_aliases_lim(forms, ifm, 0)

# Alias expansion under the size/work budgets selected by `nodelim` (> 0 in the Tier-1 sandbox, 0 for trusted builds).
def xa_expand_type_aliases_lim(forms, ifm, nodelim):
    if (xa_ta_has_alias_p(forms, ifm) is None):
        return forms
    else:
        sdmap = xa_ta_collect_sd_loop(ifm, xa_ta_collect_sd_loop(forms, None))
        ta0 = xa_ta_seed_metas(ifm, sdmap, None)
        col = xa_ta_collect_aliases(forms, sdmap, ta0, None)
        tamap = head(col)
        order = tail(col)
        tlim = xa_ta_type_lim(nodelim)
        dst0 = xa_ta_put_decls(xa_avl_keys_stk([sdmap], None), sdmap, None, None)
        dst1 = xa_ta_put_decls(xa_avl_keys_stk([tamap], None), tamap, True, dst0)
        tmetas = xa_ta_validate_all(order, sdmap, dst0, tamap, True, tlim, xa_ta_total_lim(nodelim), None)
        return xa_append_fast(tmetas, xa_ta_rw_top_loop(forms, sdmap, dst1, tamap, tlim, None))

# The unit's own `(type ...)` aliases as validated `__xa_type_meta` records (expanded through sibling metas `ifm`),
# or nil, without rewriting the forms: sibling signature stubs that name a caller-defined alias expand with them.
def xa_ta_own_metas(forms, ifm):
    if (xa_ta_has_alias_p(forms, None) is None):
        return None
    else:
        sdmap = xa_ta_collect_sd_loop(ifm, xa_ta_collect_sd_loop(forms, None))
        col = xa_ta_collect_aliases(forms, sdmap, xa_ta_seed_metas(ifm, sdmap, None), None)
        tamap = head(col)
        dst0 = xa_ta_put_decls(xa_avl_keys_stk([sdmap], None), sdmap, None, None)
        return xa_ta_validate_all(tail(col), sdmap, dst0, tamap, None, xa_ta_type_lim(0), xa_ta_total_lim(0), None)

# `xa-ta-xif-expand-if` seeded with sibling XIF metas `ifm` (interface phase 2): foreign aliases and struct/data names
# take part in expansion and single-field struct parsing, while only the unit's own aliases are returned as metas.
def xa_ta_xif_expand_if(forms, ifm):
    if (xa_ta_has_alias_p(forms, ifm) is None):
        return cons(forms, None)
    else:
        sdmap = xa_ta_collect_sd_loop(ifm, xa_ta_collect_sd_loop(forms, None))
        col = xa_ta_collect_aliases(forms, sdmap, xa_ta_seed_metas(ifm, sdmap, None), None)
        tamap = head(col)
        order = tail(col)
        tlim = xa_ta_type_lim(0)
        dst0 = xa_ta_put_decls(xa_avl_keys_stk([sdmap], None), sdmap, None, None)
        dst1 = xa_ta_put_decls(xa_avl_keys_stk([tamap], None), tamap, True, dst0)
        tmetas = xa_ta_validate_all(order, sdmap, dst0, tamap, None, tlim, xa_ta_total_lim(0), None)
        return cons(xa_ta_rw_top_loop(forms, sdmap, dst1, tamap, tlim, None), tmetas)

# Collects structs/ADTs, expands all top-level sugar/match/struct forms under an optional node budget, and
# enforces privacy.
def xa_expand_macros_body(forms0, nodelim):
    _pre = xa_mod_chk_privs_pre(forms0)
    need = xa_tr_needs_p(forms0)
    pa = (xa_tr_pass_a(forms0, None) if al_truthy(need) else None)
    forms = xa_expand_type_aliases_lim((head(pa) if al_truthy(need) else forms0), None, nodelim)
    stbl0 = xa_mac_collect_structs(forms, None)
    stbl = (xa_avl_put("__sbx_nodelim", nodelim, stbl0) if (nodelim > 0) else stbl0)
    res0 = xa_mac_expand_top_loop(forms, stbl, cons(1, cons(sym("lazy"), forms)), None)
    res = (xa_tr_pass_b(res0, tail(pa)) if al_truthy(need) else res0)
    _chk = (xa_mac_sbx_chk(res, stbl) if (nodelim > 0) else True)
    return xa_mod_enforce_privs_opts(res, None)

# Bounded macro-expansion entry point that skips the pass only when `xa-mac-top-needs-p` finds no expandable forms
# and `xa-tr-needs-p` finds neither trait syntax nor a binder taking the reserved `__xat_` namespace: a unit of
# plain `defun` / `defun-local` / `extern-c` forms still reaches Pass A's reserved-name check, so it can never
# define an impl helper or specialization name another unit links against.
def xa_expand_macros_lim(forms, nodelim):
    if ((xa_mac_top_needs_p(forms) is None) and (xa_tr_needs_p(forms) is None)):
        return forms
    else:
        return xa_expand_macros_body(forms, nodelim)

# Unbounded macro-expansion entry point used by whole-program AOT and JIT compilation.
def xa_expand_macros(forms):
    return xa_expand_macros_lim(forms, 0)

# Returns the module's AIR quote-label table (metadata slot 22): `vec` data label -> list of `(payload . quote-id)`.
def xa_cmod_xcmqlbls(item):
    return al_at(tail(tail(tail(item))), 22)

# Finds the quote id recorded for the data entry whose payload object is `payload` (identity, not contents).
def xa_cmod_qlbl_find(ents, payload):
    if (ents is None):
        return None
    elif al_eq(head(head(ents)), payload):
        return tail(head(ents))
    else:
        return xa_cmod_qlbl_find(tail(ents), payload)

# Quote id already registered for `vec` data label `lbl` with this payload, or nil; matching the payload object too
# keeps two data namespaces that reuse one label name inside a module apart.
def xa_cmod_quote_lbl_get(lbl, payload, mod):
    tbl = xa_cmod_xcmqlbls(mod)
    if (tbl is None):
        return None
    else:
        return xa_cmod_qlbl_find(xa_sb_get_val(str(lbl), tbl), payload)

# Registers normalized datum `qval` of `vec` data label `lbl` once per module, returning `(quote-id . mod)`: inlined
# copies, the out-of-line copy and other functions' references to the label share one `xq_` object, so `eq` holds.
def xa_cmod_add_quote_lbl(lbl, payload, qval, mod):
    hit = xa_cmod_quote_lbl_get(lbl, payload, mod)
    if (not (hit is None)):
        return cons(hit, mod)
    else:
        key = str(lbl)
        pr = xa_cmod_add_quote(qval, mod)
        mod2 = tail(pr)
        v = tail(tail(tail(mod2)))
        tbl = al_at(v, 22)
        return cons(
            head(pr),
            xa_cmod_with_v(mod2, map_put(v, 22, xa_sb_put(key, cons(cons(payload, head(pr)), xa_sb_get_val(key, tbl)), tbl)))
        )

# Pre-registers the quote of one `vec` data entry (both backends normalize data identically); other kinds and labels
# already registered leave `mod` unchanged.
def xa_cmod_prereg_quote(lbl, kind, payload, mod):
    if (al_equal(kind, "vec") and (xa_cmod_quote_lbl_get(lbl, payload, mod) is None)):
        return tail(xa_cmod_add_quote_lbl(lbl, payload, xa_be_x64_norm_qval(payload), mod))
    else:
        return mod

# `xa-cmod-prereg-quote` for one AIR module data item `(label kind payload)`, run on the parent module before
# parallel codegen workers fork so every worker resolves the label to the parent's single quote.
def xa_cmod_prereg_quote_item(it, mod):
    return xa_cmod_prereg_quote(nth(0, it), str(nth(1, it)), nth(2, it), mod)

# Pre-registers the `vec` entries among labels `ks` of `data-map` (label -> `(kind payload)`) in list order.
def xa_cmod_prereg_quote_keys(ks, data_map, mod):
    if (ks is None):
        return mod
    else:
        e = data_map.get(head(ks))
        return xa_cmod_prereg_quote_keys(tail(ks), data_map, (xa_cmod_prereg_quote(head(ks), str(nth(0, e)), nth(1, e), mod) if pairp(e) else mod))

# Data-map form of `xa-cmod-prereg-quote-item` (canonical `map-keys` order) for parallel codegen paths whose caller
# holds no module data list.
def xa_cmod_prereg_quote_dm(data_map, mod):
    if (data_map is None):
        return mod
    else:
        return xa_cmod_prereg_quote_keys(map_keys(data_map), data_map, mod)

