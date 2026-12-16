# [Alien pure view (python) | 152 fns, 0 structs | 11 effectful]
from __future__ import annotations
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
class AlienError(RuntimeError): pass
def raise_err(message): raise AlienError(message)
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

# Split a raw byte-string chunk in reverse code accumulator `cacc` into 1..6 byte packed fixnum chunks for `i64-vec`.
# local
def xa_par_pack_str(s, pos, cacc, rev_idx, pk_fwd, rels_fwd):
    if (pos <= 0):
        return xa_par_pack_cacc(cacc, rev_idx, pk_fwd, rels_fwd)
    else:
        k = (6 if (pos >= 6) else pos)
        lo = al_wrap((pos - k))
        w = xa_par_pack_str_word(s, lo, pos, 0, al_wrap((k << 56)))
        return xa_par_pack_str(s, lo, cacc, al_wrap((rev_idx + 1)), cons(w, pk_fwd), rels_fwd)

# Pack a chunk's code accumulator into an `i64-vec` and indexed relocations (`!i64-vec` native, list fallback on Stage-0 VM).
def xa_par_pack_cacc(cacc, rev_idx, pk_fwd, rels_fwd):
    if (al_num_eq(rev_idx, 0) and
        (pk_fwd is None) and
        (rels_fwd is None) and
        (not al_eq(([0] * 0), ([0] * 0)))):
        total = xa_par_count_cacc(cacc, 0)
        if al_num_eq(total, 0):
            return [0, ([0] * 0), None]
        else:
            return xa_par_fill_cacc(cacc, 0, al_wrap((total - 1)), ([0] * total), None)
    elif (cacc is None):
        return [rev_idx, list(pk_fwd), rels_fwd]
    else:
        el = head(cacc)
        if pairp(el):
            return xa_par_pack_cacc(tail(cacc), al_wrap((rev_idx + 1)), cons(0, pk_fwd), cons(cons(rev_idx, el), rels_fwd))
        elif stringp(el):
            return xa_par_pack_str(el, al_len(el), tail(cacc), rev_idx, pk_fwd, rels_fwd)
        else:
            return xa_par_pack_cacc(tail(cacc), al_wrap((rev_idx + 1)), cons(el, pk_fwd), rels_fwd)

# Prepend `n` single-byte `nop` (0x90) instructions to 16-byte-align a parallel code chunk.
def xa_push_nops(n, acc):
    if (n <= 0):
        return acc
    else:
        return xa_push_nops(al_wrap((n - 1)), cons(xa_pk1(144), acc))

# Unpack a worker's packed `i64-vec` and shift its relocations by `chunk-vbase` back into the master code accumulator.
def xa_par_unpack_pvec(pvec, idx, plen, last, rels, chunk_vbase, acc):
    if (idx >= plen):
        return acc
    elif ((not (rels is None)) and al_num_eq(idx, al_wrap((last - head(head(rels)))))):
        el = tail(head(rels))
        ref = cons(head(el), al_wrap((chunk_vbase + tail(el))))
        return xa_par_unpack_pvec(pvec, al_wrap((idx + 1)), plen, last, tail(rels), chunk_vbase, cons(ref, acc))
    else:
        return xa_par_unpack_pvec(pvec, al_wrap((idx + 1)), plen, last, rels, chunk_vbase, cons(al_vec_ref(pvec, idx), acc))

# Merge a worker's newly interned symbol/string/bignum entries into the master module intern table.
def xa_par_merge_intern_map(ord, tbl):
    if (ord is None):
        return tbl
    else:
        it = head(ord)
        if (xa_sb_get(tail(it), tbl) is None):
            return xa_par_merge_intern_map(tail(ord), xa_sb_put(tail(it), head(it), tbl))
        else:
            return xa_par_merge_intern_map(tail(ord), tbl)

# Push all elements of a vector onto the pre-interning traversal stack.
def xa_par_push_vec(v, idx, acc):
    if (idx < 0):
        return acc
    else:
        return xa_par_push_vec(v, (idx - 1), cons(al_at(v, idx), acc))

# Pre-intern a `case` datum (string, bignum, or non-keyword symbol) into the master module before forking parallel workers.
def xa_par_preintern_case_key(k, mod):
    if (k is None):
        return mod
    elif stringp(k):
        return tail(xa_cmod_intern_str(k, mod))
    elif numberp(k):
        if al_truthy(xa_fixnum_fits(k)):
            return mod
        else:
            return tail(xa_cmod_intern_big(str(k), mod))
    elif symbolp(k):
        low = string_downcase(str(k))
        if (al_eq(k, True) or
            al_equal(low, "else") or
            al_equal(low, "otherwise") or
            al_equal(low, "default")):
            return mod
        else:
            return tail(xa_cmod_intern_sym(low, mod))
    else:
        return mod

# Pre-intern a list of `case` datums before parallel compilation.
def xa_par_preintern_case_keys(ks, mod):
    if (pairp(ks) is None):
        return mod
    else:
        return xa_par_preintern_case_keys(tail(ks), xa_par_preintern_case_key(head(ks), mod))

# Pre-intern all datum keys of `case` clauses and push their clause bodies onto the pre-intern traversal stack.
def xa_par_preintern_case_cls(cls, mod, stk):
    if (pairp(cls) is None):
        return cons(mod, stk)
    else:
        cl = head(cls)
        if pairp(cl):
            kh = head(cl)
            m1 = (xa_par_preintern_case_keys(kh, mod) if pairp(kh) else xa_par_preintern_case_key(kh, mod))
            return xa_par_preintern_case_cls(tail(cls), m1, cons(tail(cl), stk))
        else:
            return xa_par_preintern_case_cls(tail(cls), mod, stk)

# Pre-intern one node directly along list spines, skipping symbol/fixnum heads with zero stack consing while
# preserving exact left-to-right literal intern order.
def xa_par_preintern_node(cur, rem, mod):
    if pairp(cur):
        hd = head(cur)
        tl = tail(cur)
        if al_eq(hd, sym("quote")):
            m1 = (
                (
                    lambda qv:
                        (tail(xa_cmod_intern_str(qv, mod)) if stringp(qv) else ((mod if al_truthy(xa_fixnum_fits(qv)) else tail(xa_cmod_intern_big(str(qv), mod))) if numberp(qv) else (tail(xa_cmod_intern_sym(str(qv), mod)) if (symbolp(qv) and (not (qv is None)) and (not al_eq(qv, True))) else mod)))
                )(head(tl))
                if pairp(tl)
                else mod
            )
            if (rem is None):
                return m1
            else:
                return xa_par_preintern_node(head(rem), tail(rem), m1)
        elif (al_eq(hd, sym("case")) and pairp(tl)):
            pr = xa_par_preintern_case_cls(tail(tl), mod, cons(head(tl), rem))
            return xa_par_preintern_loop(tail(pr), head(pr))
        elif pairp(hd):
            return xa_par_preintern_node(hd, (rem if (tl is None) else cons(tl, rem)), mod)
        elif (symbolp(hd) or (hd is None)):
            if (not (tl is None)):
                return xa_par_preintern_node(tl, rem, mod)
            elif (rem is None):
                return mod
            else:
                return xa_par_preintern_node(head(rem), tail(rem), mod)
        elif stringp(hd):
            m1 = tail(xa_cmod_intern_str(hd, mod))
            if (not (tl is None)):
                return xa_par_preintern_node(tl, rem, m1)
            elif (rem is None):
                return m1
            else:
                return xa_par_preintern_node(head(rem), tail(rem), m1)
        elif numberp(hd):
            m1 = (mod if al_truthy(xa_fixnum_fits(hd)) else tail(xa_cmod_intern_big(str(hd), mod)))
            if (not (tl is None)):
                return xa_par_preintern_node(tl, rem, m1)
            elif (rem is None):
                return m1
            else:
                return xa_par_preintern_node(head(rem), tail(rem), m1)
        elif vecp(hd):
            return xa_par_preintern_loop(xa_par_push_vec(hd, (al_len(hd) - 1), (rem if (tl is None) else cons(tl, rem))), mod)
        elif (not (tl is None)):
            return xa_par_preintern_node(tl, rem, mod)
        elif (rem is None):
            return mod
        else:
            return xa_par_preintern_node(head(rem), tail(rem), mod)
    elif stringp(cur):
        m1 = tail(xa_cmod_intern_str(cur, mod))
        if (rem is None):
            return m1
        else:
            return xa_par_preintern_node(head(rem), tail(rem), m1)
    elif numberp(cur):
        m1 = (mod if al_truthy(xa_fixnum_fits(cur)) else tail(xa_cmod_intern_big(str(cur), mod)))
        if (rem is None):
            return m1
        else:
            return xa_par_preintern_node(head(rem), tail(rem), m1)
    elif vecp(cur):
        return xa_par_preintern_loop(xa_par_push_vec(cur, (al_len(cur) - 1), rem), mod)
    elif (rem is None):
        return mod
    else:
        return xa_par_preintern_node(head(rem), tail(rem), mod)

# Visit literals in source order so parallel workers share the same pre-assigned IDs.
def xa_par_preintern_loop(stk, mod):
    if (stk is None):
        return mod
    else:
        return xa_par_preintern_node(head(stk), tail(stk), mod)

# Pre-intern literals across all module functions (including `--trace` wrappers) prior to 4-way parallel codegen.
def xa_par_preintern_defuns(names, mod):
    if (names is None):
        return mod
    else:
        fname = head(names)
        frec = tail(xa_sb_get(fname, xa_cmod_xcmfuns(mod)))
        tr = xa_maybe_trace_fn(fname, nth(2, frec), nth(3, frec), mod)
        return xa_par_preintern_defuns(tail(names), xa_par_preintern_loop([tail(tr)], mod))

# Merge parallel worker chunk outputs in `[idx, end-idx)` (relocated code/vecs, labels, cold IR, interned literals, data) into the master module.
def xa_par_merge_chunks_range(res_vec, idx, end_idx, mod1b, vbase, pos, gtbl, acc, cold, syms, symord, strs, strord, bigs, bigord, quos, data, keep_vec_p):
    if (idx >= end_idx):
        mod2 = xa_cmod_upd(
            mod1b,
            _code,
            None,
            _cold,
            cold,
            _id,
            (xa_cmod_xcmid(mod1b) + ((end_idx + 1) * 10000000)),
            _lams,
            None,
            _syms,
            syms,
            _symord,
            symord,
            _strs,
            strs,
            _strord,
            strord,
            _bigs,
            bigs,
            _bigord,
            bigord,
            _quos,
            quos,
            _data,
            data
        )
        return cons(mod2, [pos, gtbl, acc])
    else:
        cres = al_at(res_vec, idx)
        cpos = nth(0, cres)
        plen = nth(1, cres)
        pvec = nth(2, cres)
        rels = nth(3, cres)
        sdefs = nth(4, cres)
        cvbase = al_wrap((vbase + pos))
        gtbl1 = xa_rt_bss_bind_labels(sdefs, cvbase, gtbl)
        acc1 = (
            (acc if al_num_eq(plen, 0) else cons([pvec, plen, rels, cvbase], acc))
            if al_truthy(keep_vec_p)
            else xa_par_unpack_pvec(pvec, 0, plen, al_wrap((plen - 1)), rels, cvbase, acc)
        )
        cold1 = xa_append_fast(nth(5, cres), cold)
        csyms = nth(6, cres)
        cstrs = nth(7, cres)
        cbigs = nth(8, cres)
        syms1 = xa_par_merge_intern_map(csyms, syms)
        symord1 = xa_append_fast(csyms, symord)
        strs1 = xa_par_merge_intern_map(cstrs, strs)
        strord1 = xa_append_fast(cstrs, strord)
        bigs1 = xa_par_merge_intern_map(cbigs, bigs)
        bigord1 = xa_append_fast(cbigs, bigord)
        quos1 = xa_append_fast(nth(9, cres), quos)
        data1 = xa_append_fast(nth(10, cres), data)
        return xa_par_merge_chunks_range(res_vec, al_wrap((idx + 1)), end_idx, xa_dws_merge_dbg_cmod(mod1b, cres, 11), vbase, al_wrap((pos + cpos)), gtbl1, acc1, cold1, syms1, symord1, strs1, strord1, bigs1, bigord1, quos1, data1, keep_vec_p)

# Merge all parallel worker chunk outputs in `res-vec` into the master module.
def xa_par_merge_chunks_opts(res_vec, idx, mod1b, vbase, pos, gtbl, acc, cold, syms, symord, strs, strord, bigs, bigord, quos, data, keep_vec_p):
    return xa_par_merge_chunks_range(res_vec, idx, al_len(res_vec), mod1b, vbase, pos, gtbl, acc, cold, syms, symord, strs, strord, bigs, bigord, quos, data, keep_vec_p)

# Whether `xa-o2-precheck-types-with` checks anything (it returns non-nil exactly then).
def xa_o2_precheck_applies_p(mod):
    return al_bool((not (al_truthy(xa_cmod_no_typecheck_p(mod)) or al_truthy(xa_typ_table_empty_p(xa_cmod_typtbl(mod))))))

# Run a deferred frontend type check: `(o2pre mod mres)` (the `-O2` declared-type precheck) or `(gtyp names funs tops
# ft2 st0 msets wlim)` (the generic checker over the pre-strip bodies). Both only validate, raising on a type error, so
# this returns `t`.
def xa_air_run_deferred_chk(chk):
    if (chk is None):
        return True
    elif al_eq(head(chk), sym("o2pre")):
        _m = xa_o2_precheck_types_with(nth(1, chk), nth(2, chk))
        return True
    else:
        _g = xa_gtyp_check_mod_lim(
            nth(1, chk),
            nth(2, chk),
            nth(3, chk),
            nth(4, chk),
            nth(5, chk),
            nth(6, chk),
            nth(7, chk)
        )
        return True

# Type-check declared annotations on the un-rewritten module before `-O2` transforms can simplify expressions away,
# reusing precomputed `mres-tbl` entries during fixparam inference.
def xa_o2_precheck_types_with(mod, mres_tbl):
    if (al_truthy(xa_cmod_no_typecheck_p(mod)) or al_truthy(xa_typ_table_empty_p(xa_cmod_typtbl(mod)))):
        return None
    else:
        return xa_infer_types_mod_opts(xa_infer_fixparams_with(mod, mres_tbl), True, None)

# Dispatch AArch64 W^X JIT compilation to the AIR AArch64 backend.
# !caps: (!jit !io !try)
def xa_compile_air_a64_to_jit(forms, symalist, jitvbase):
    return xa_be_a64_compile_jit(forms, symalist, jitvbase)

# Dispatch sandboxed AArch64 W^X JIT compilation to the AIR AArch64 backend.
# !caps: !io
def xa_compile_air_a64_to_jit_sandbox(forms0, symalist, jitvbase, caps):
    return xa_be_a64_compile_jit_sandbox(forms0, symalist, jitvbase, caps)

# Dispatch x86-64 W^X JIT compilation to the AIR x86-64 backend.
# !caps: (!jit !io !try)
def xa_compile_air_x64_to_jit(forms, symalist, jitvbase):
    return xa_be_x64_compile_jit(forms, symalist, jitvbase)

# Dispatch sandboxed x86-64 W^X JIT compilation to the AIR x86-64 backend.
# !caps: !io
def xa_compile_air_x64_to_jit_sandbox(forms0, symalist, jitvbase, caps):
    return xa_be_x64_compile_jit_sandbox(forms0, symalist, jitvbase, caps)

# Find the JIT host's runtime architecture marker in its `rt_jit_symtab` alist: `air-a64` (AArch64 takes precedence
# if both markers are present), `air-x64`, or nil when the table carries neither marker. `xa-jit-sym-skip` with the
# marker lengths 13 and 17 (mask 139264) jumps between the only entries a marker name could match.
def xa_jit_host_kind(symalist, air_x64_p):
    c = xa_jit_sym_skip(symalist, 139264)
    if (c is None):
        if al_truthy(air_x64_p):
            return sym("air-x64")
        else:
            return None
    elif al_equal(head(head(c)), "__xa_arch_a64"):
        return sym("air-a64")
    elif al_equal(head(head(c)), "__xa_arch_x64_air"):
        return xa_jit_host_kind(tail(c), True)
    else:
        return xa_jit_host_kind(tail(c), air_x64_p)

# Embedded-stdlib functions a demand-compiled `--jit-aln` unit keeps as roots: every hook the whole-program JIT
# shake keeps (`xa-shake-mod`), the variadic `apply` proper-list guard, and the AIR builds' hook-mask roots
# (`xa-air-std-roots`), since lowering may call them by label; a root the program does not define is ignored.
def xa_jit_aln_std_roots(mod, uforms):
    aot = xa_air_std_roots(None, xa_air_needed_hook_mask(uforms, None, None), xa_cmod_trace_fn(mod))
    return cons(
        "xa-std-proper-list-p",
        cons(
            "xa-std-parse-lisp",
            cons(
                "xa-std-format-sexp",
                cons("xa-std-format-program", cons("xa-std-sort-keys", cons("xa-std-f64-parse", aot)))
            )
        )
    )

# Restrict a fully checked JIT module to the functions reachable from `entry`, the top-level forms and the stdlib
# roots (BFS over the call graph, as AIR builds shake); lowering and codegen then see only the kept functions.
def xa_jit_aln_demand_shake(mod, uforms, entry):
    r0 = xa_shake_seed_names(xa_jit_aln_std_roots(mod, uforms), xa_cmod_xcmfuns(mod), None, None)
    return xa_shake_mod_finish(mod, [entry], r0)

# True when the module declares an `extern-c` or `export-c` binding. The x86-64 JIT host links no FFI runtime, so such
# a unit keeps the whole-program compile and fails exactly as it does, unreachable FFI calls included.
def xa_jit_aln_ffi_p(mod):
    ffi = xa_cmod_ffi(mod)
    return (pairp(ffi) and (al_bool((not (head(ffi) is None))) or al_bool((not (tail(ffi) is None)))))

# Scan instructions `i..n-1` of one AIR block: nil on a `call.ext`/`call.ext.raw` (an FFI call the JIT cannot link),
# else `need` extended with the name of every `call.rt` runtime target.
def xa_jit_aln_scan_insts(insts, i, n, need):
    if (i >= n):
        return need
    else:
        ins = xa_air_v_inst_at(insts, i)
        op = xa_air_inst_op(ins)
        if (al_equal(op, "call.ext") or al_equal(op, "call.ext.raw")):
            return None
        elif al_equal(op, "call.rt"):
            a0 = head(xa_air_inst_args(ins))
            nm = (nth(1, a0) if (pairp(a0) and al_eq(head(a0), sym("imm-sym"))) else None)
            return xa_jit_aln_scan_insts(insts, al_wrap((i + 1)), n, (map_put(need, nm, True) if (stringp(nm) and (not (nm in need))) else need))
        else:
            return xa_jit_aln_scan_insts(insts, al_wrap((i + 1)), n, need)

# Scan blocks `i..n-1` of one AIR function with `xa-jit-aln-scan-insts` (nil stays nil).
def xa_jit_aln_scan_blks(blks, i, n, need):
    if (need is None):
        return None
    elif (i >= n):
        return need
    else:
        insts = xa_air_blk_insts(xa_air_v_blk_at(blks, i))
        return xa_jit_aln_scan_blks(blks, al_wrap((i + 1)), n, xa_jit_aln_scan_insts(insts, 0, xa_air_v_ninsts(insts), need))

# Scan every function of a lowered AIR module: the set of `call.rt` target names, or nil on an FFI call.
def xa_jit_aln_scan_fns(fns, need):
    if (need is None):
        return None
    elif (fns is None):
        return need
    else:
        blks = xa_air_fn_blocks(head(fns))
        return xa_jit_aln_scan_fns(tail(fns), xa_jit_aln_scan_blks(blks, 0, xa_air_v_nblks(blks), need))

# `vec` or `map` when quoted datum `qv` is a cons headed by the `__xa_vec_lit` / `__xa_map_lit` literal tag that
# `xa-init-build-qval` decodes, else nil.
def xa_jit_aln_qtag(qv):
    if (pairp(qv) and symbolp(head(qv))):
        s = str(head(qv))
        if al_equal(s, "__xa_vec_lit"):
            return sym("vec")
        elif al_equal(s, "__xa_map_lit"):
            return sym("map")
        else:
            return None
    else:
        return None

# Push the elements of a quoted list spine and its tail onto `stk`, stopping like `xa-be-a64-q-list-split` at a cell headed
# by a literal tag (the init builder decodes that tail as a vector or map literal).
def xa_jit_aln_qspine(xs, stk):
    if (not pairp(xs)):
        return cons(xs, stk)
    elif (not (xa_jit_aln_qtag(xs) is None)):
        return cons(xs, stk)
    else:
        return xa_jit_aln_qspine(tail(xs), cons(head(xs), stk))

# Push the entries of a quoted map literal's pair list onto `stk`, or `bad` unless it is a proper list whose every
# entry builds a cons (`rt_b_map_from_pairs` raises "Expected pair" at JIT init on anything else; conservative).
def xa_jit_aln_qmap_entries(pairs, stk):
    if (pairs is None):
        return stk
    elif (not pairp(pairs)):
        return sym("bad")
    elif ((not pairp(head(pairs))) or (not (xa_jit_aln_qtag(head(pairs)) is None))):
        return sym("bad")
    else:
        return xa_jit_aln_qmap_entries(tail(pairs), cons(head(pairs), stk))

# True when every quoted datum on `stk` (normalized as `xa-cmod-add-quote` receives it) builds at JIT init without
# error: the atoms `xa-init-build-qval` accepts, proper `__xa_vec_lit` element lists, list spines and map literals
# whose entries are conses. Anything else is reported unsafe.
def xa_jit_aln_qv_ok_p(stk):
    if (stk is None):
        return True
    else:
        qv = head(stk)
        rest = tail(stk)
        if ((qv is None) or numberp(qv) or stringp(qv) or symbolp(qv) or f64p(qv)):
            return xa_jit_aln_qv_ok_p(rest)
        elif (not pairp(qv)):
            return None
        else:
            __xar_case_k = xa_jit_aln_qtag(qv)
            if al_equal(__xar_case_k, sym("vec")):
                if (xa_chk_plen(tail(qv), 0) < 0):
                    return None
                else:
                    return xa_jit_aln_qv_ok_p(xa_append_fast(tail(qv), rest))
            elif al_equal(__xar_case_k, sym("map")):
                s2 = xa_jit_aln_qmap_entries(tail(qv), rest)
                if al_eq(s2, sym("bad")):
                    return None
                else:
                    return xa_jit_aln_qv_ok_p(s2)
            else:
                return xa_jit_aln_qv_ok_p(xa_jit_aln_qspine(qv, rest))

# True when elements `i..n-1` of a typed-vector data payload are all fixnums.
def xa_jit_aln_tvec_loop(v, i, n):
    if (i >= n):
        return True
    elif al_truthy((lambda x: (xa_fixnum_fits(x) if numberp(x) else None))(al_vec_ref(v, i))):
        return xa_jit_aln_tvec_loop(v, al_wrap((i + 1)), n)
    else:
        return None

# True when every data item of a lowered module (`(label kind payload)`) is one the x86-64 backend emits and the JIT
# init builds without error: quoted pair/vector/map literals pass `xa-jit-aln-qv-ok-p`, typed-vector payloads are nil
# or vectors of fixnums, and other kinds never fail.
def xa_jit_aln_data_ok_p(items):
    if (items is None):
        return True
    else:
        it = head(items)
        kind = nth(1, it)
        payload = nth(2, it)
        ok = (xa_jit_aln_qv_ok_p([xa_be_x64_norm_qval(payload)]) if (al_equal(kind, "pair") or al_equal(kind, "vec") or al_equal(kind, "map")) else ((
            True
            if (payload is None)
            else (xa_jit_aln_tvec_loop(payload, 0, al_len(payload)) if vecp(payload) else None)
        ) if (al_equal(kind, "u8-vec") or al_equal(kind, "i32-vec") or al_equal(kind, "i64-vec")) else True))
        if al_truthy(ok):
            return xa_jit_aln_data_ok_p(tail(items))
        else:
            return None

# True when the whole module, lowered for diagnostics, holds something whose codegen, linking or init could fail:
# an FFI call, a `call.rt` target missing from the host JIT symbol table, or quoted/typed-vector data the init could
# reject. Such a unit keeps the whole-program compile, so unreachable code fails exactly as it does there.
def xa_jit_aln_whole_p(hmod, symalist):
    need = xa_jit_aln_scan_fns(xa_air_mod_funcs(hmod), {})
    if (need is None):
        return True
    elif (not al_truthy(xa_jit_aln_data_ok_p(xa_air_mod_data(hmod)))):
        return True
    elif al_num_eq(al_len(need), 0):
        return None
    else:
        return al_bool((not al_num_eq(al_len(xa_jit_ext_table(symalist, need)), al_len(need))))

# Demand-driven x86-64 compile of the top-level `--jit-aln <file> --call <entry>` unit: every front-end, lowering,
# codegen, link and init diagnostic of the whole program fires as in the whole-program compile (`xa-jit-aln-canon`).
# After user macro expansion the overlapped pipeline (`xa-jit-aln-overlap`) runs; if it raises anything, the
# backend's whole-program JIT front end and the canonical demand compile run instead, outside the trap, so every
# error (and which error wins) is exactly the canonical one. User macros are pure (sandboxed expanders), so the
# fallback may expand them again.
# !caps: (!jit !io !try)
def xa_jit_aln_compile_x64(forms, symalist, jitvbase, entry):
    upm = xa_expand_user_macros_pm(forms, None, None)
    uforms = head(upm)
    pm = tail(upm)
    embed = al_or(xa_forms_use_std_p([uforms]), lambda: xa_air_rest_apply_plp_p(uforms))
    r = xa_try((lambda : xa_jit_aln_overlap(uforms, embed, symalist, jitvbase, entry, pm)))
    if al_equal(al_at(r, 0), sym("ok")):
        return al_at(r, 1)
    else:
        fr = xa_be_x64_jit_frontend(forms)
        return xa_jit_aln_canon(head(fr), tail(fr), symalist, jitvbase, entry)

# Function count from which `xa-jit-x64-from-cmod` fans its optimizer and codegen out over the worker pool
# (`xa-air-opt-hl-fns`, `xa-be-x64-jit-compile-irs`). A parallel map nested in a pool task runs inline, so a module
# this large compiles on the calling thread after the overlapped checks rather than inside one of their tasks (the
# checks themselves, and the diagnostics lowering, are single-threaded).
def xa_jit_aln_par_min():
    return 24

# W^X JIT entry the runtime looks up by name: compile user forms into a relocatable code/data payload at `jitvbase`
# with the AIR backend matching the host runtime's architecture marker; raises when the host carries no marker.
# !caps: (!jit !io !try)
def xa_jit_compile(forms, symalist, jitvbase):
    __xar_case_k = xa_jit_host_kind(symalist, None)
    if al_equal(__xar_case_k, sym("air-a64")):
        return xa_be_a64_compile_jit(forms, symalist, jitvbase)
    elif al_equal(__xar_case_k, sym("air-x64")):
        return xa_jit_x64_compile(forms, symalist, jitvbase)
    else:
        raise RuntimeError("xa-jit-compile: the JIT host runtime carries no architecture marker")

# W^X JIT entry `rt_w2s_jit_cli_exec` alone calls (out of band, by export name) for the top-level
# `--jit-aln <file> --call <entry>` unit; nested `xa-jit-call` compiles and source forms cannot reach it. The x86-64
# backend compiles only what `entry` and the top-level forms reach (`xa-jit-aln-compile-x64`); AArch64 compiles the
# whole program.
# !caps: (!jit !io !try)
def xa_jit_compile_demand(forms, symalist, jitvbase, entry):
    __xar_case_k = xa_jit_host_kind(symalist, None)
    if al_equal(__xar_case_k, sym("air-a64")):
        return xa_be_a64_compile_jit(forms, symalist, jitvbase)
    elif al_equal(__xar_case_k, sym("air-x64")):
        if (stringp(entry) and (al_len(entry) > 0)):
            return xa_jit_aln_compile_x64(forms, symalist, jitvbase, entry)
        else:
            return xa_jit_x64_compile(forms, symalist, jitvbase)
    else:
        raise RuntimeError("xa-jit-compile: the JIT host runtime carries no architecture marker")

# Sandbox source shape/cost guard. Compilation runs before fuel applies and the compiler recurses over the
# source shape, so hostile sources could (a) overflow the native stack of the host/daemon (nested ~10^5
# deep, one list ~10^5 wide, or a few hundred wide levels whose pending cdr frames add up) or (b) burn
# minutes of compile CPU in super-linear paths: n-ary + - * (quadratic desugaring, ~0.6 s at 1024 args),
# nested lambdas (closure conversion ~cubic in the nesting depth, ~20 s at depth 250) and lambdas that
# capture many variables (~0.14 ms per captured reference per enclosing lambda, ~10 s at 2000 x 24).
# Iterative walk (explicit stack of (form depth lambda-ctx)); every list element sits one level below its
# list (quoted data counts too). Limits: nesting depth 256, 2048 elements per list, 10000 list elements in
# total, lambda nesting depth 24, sum over (+ - *) forms of (argument count)^2 <= 131072 (one 362-argument
# form), and a lambda-capture budget of 1500 (every symbol element inside a lambda, call heads included --
# captured variables can be called, `(v0) (v1) ...` --, counts once per enclosing lambda: an upper bound on
# the captured references). Worst-case compile time at the limits is
# ~0.5 s (many distinct quoted symbols dominate). The loop returns t or the error text.
def xa_sbx_push_kids(x, d, ld, inq, wlim, n, syms, stk):
    if pairp(x):
        if (n >= wlim):
            return "wide"
        else:
            stk1 = (cons([head(x), d, ld, inq], stk) if pairp(head(x)) else stk)
            syms1 = ((syms + 1) if symbolp(head(x)) else syms)
            return xa_sbx_push_kids(tail(x), d, ld, inq, wlim, (n + 1), syms1, stk1)
    else:
        return [stk, n, syms]

# Check whether a list form's head is a symbol matching `nm` for sandbox source shape/cost guards.
def xa_sbx_head_is(form, nm):
    if pairp(form):
        hd = head(form)
        if symbolp(hd):
            return al_equal(str(hd), nm)
        else:
            return None
    else:
        return None

# Check whether a form is an n-ary `+`, `-`, or `*` expression subject to the quadratic argument budget.
def xa_sbx_arith_head_p(form):
    if al_truthy(xa_sbx_head_is(form, "+")):
        return True
    elif al_truthy(xa_sbx_head_is(form, "-")):
        return True
    else:
        return xa_sbx_head_is(form, "*")

# Return the canonical error message for sandbox sources exceeding nesting depth or list-element size limits.
def xa_sbx_msg_shape():
    return "Sandbox source too large (list nesting > 256, > 2048 elements per list or > 10000 in total)"

# Return the canonical error message for sandbox sources exceeding arithmetic, lambda-depth, or capture-budget limits.
def xa_sbx_msg_cost():
    return "Sandbox source too expensive to compile (n-ary + - * argument budget, lambda nesting > 24 or lambda capture budget exceeded)"

# Update total element count, quadratic arithmetic weight, and lambda-capture budget after expanding one list node.
def xa_sbx_step(r, form, ld, tot, wtot, lw, maxd):
    tot2 = (tot + nth(1, r))
    if (tot2 > 10000):
        return xa_sbx_msg_shape()
    else:
        argc = (nth(1, r) - 1)
        w2 = ((wtot + (argc * argc)) if al_truthy(xa_sbx_arith_head_p(form)) else wtot)
        lw2 = (lw + (ld * nth(2, r)))
        if (w2 > 131072):
            return xa_sbx_msg_cost()
        elif (lw2 > 1500):
            return xa_sbx_msg_cost()
        else:
            return xa_sbx_depth_loop(head(r), maxd, tot2, w2, lw2)

# Iterative worklist checker enforcing nesting depth, list width, total size, lambda depth, and compile-cost budgets on sandbox input.
def xa_sbx_depth_loop(stk, maxd, tot, wtot, lw):
    if (stk is None):
        return True
    else:
        top = head(stk)
        form = head(top)
        d = nth(1, top)
        ld = (nth(2, top) + (1 if al_truthy(xa_sbx_head_is(form, "lambda")) else 0))
        inq = al_or(nth(3, top), lambda: xa_sbx_head_is(form, "quote"))
        if (d > maxd):
            return xa_sbx_msg_shape()
        elif (ld > 24):
            return xa_sbx_msg_cost()
        else:
            r = xa_sbx_push_kids(form, (d + 1), ld, inq, (4096 if al_truthy(inq) else 2048), 0, 0, tail(stk))
            if stringp(r):
                return xa_sbx_msg_shape()
            else:
                return xa_sbx_step(r, form, ld, tot, wtot, lw, maxd)

# Validate sandbox source shape and compile-cost limits before running macro expansion or codegen.
def xa_sbx_check_depth(forms):
    r = xa_sbx_depth_loop([[forms, 0, 0, None]], 256, 0, 0, 0)
    if stringp(r):
        raise RuntimeError(r)
    else:
        return True

# Sandbox JIT entry the runtime looks up by name: the hardened AIR sandbox compile (AST shape/cost limits, purity,
# capability isolation, fuel checks, no defmacro) for the host runtime's architecture, routed like `xa-jit-compile`.
# !caps: !io
def xa_jit_compile_sandbox(forms0, symalist, jitvbase, caps):
    __xar_case_k = xa_jit_host_kind(symalist, None)
    if al_equal(__xar_case_k, sym("air-a64")):
        return xa_be_a64_compile_jit_sandbox(forms0, symalist, jitvbase, caps)
    elif al_equal(__xar_case_k, sym("air-x64")):
        return xa_be_x64_compile_jit_sandbox(forms0, symalist, jitvbase, caps)
    else:
        raise RuntimeError("xa-jit-compile-sandbox: the JIT host runtime carries no architecture marker")

# The first cell of `symalist` (or nil) whose entry name is a string with length bit set in `lmask` (lengths of 60
# and more always pass), see `xa-jit-sym-len-mask`. A call-free loop (one tag and one length test per entry, no string
# comparison or hashing) that walks the ~1,170-entry runtime alist in registers; it takes `(car (car cell))` of every
# cell it passes, so a malformed alist raises exactly where a name-comparing walk would.
# local
def xa_jit_sym_skip(symalist, lmask):
    if (symalist is None):
        return None
    else:
        nm = head(head(symalist))
        if (stringp(nm) and
            al_truthy((
                lambda n:
                    (al_bool((n >= 60)) or al_bool((not al_num_eq((lmask & al_wrap((1 << (n & 63)))), 0))))
            )(al_len(nm)))):
            return symalist
        else:
            return xa_jit_sym_skip(tail(symalist), lmask)

# Bit `n` of the result is set for every name length `n` < 60 in `names`; -1 (every bit) once a name is 60 bytes or
# longer, so `xa-jit-sym-skip` can rule out an alist entry by its length alone without missing a needed name.
# local
def xa_jit_sym_len_mask(names, mask):
    if (names is None):
        return mask
    elif (mask < 0):
        return mask
    else:
        n = al_len(head(names))
        return xa_jit_sym_len_mask(tail(names), ((mask | al_wrap((1 << (n & 63)))) if (n < 60) else -1))

# Bind the host symbols in `need` to their `rt_jit_symtab` addresses in one walk over `symalist`, inserting exactly
# what `xa-be-x64-jit-ext-need` inserts in the same order (only names in `need`; a later duplicate wins), so the
# external table and the linked bytes are identical. `xa-jit-sym-skip` passes over every entry whose name length bit
# is clear in `lmask` (`xa-jit-sym-len-mask` of the needed names) without hashing its name: a unit typically needs a
# handful of the ~1,170 host symbols, so only the few same-length names reach the string-keyed `need` probe.
# local
def xa_jit_ext_bind(symalist, need, lmask, tbl):
    c = xa_jit_sym_skip(symalist, lmask)
    if (c is None):
        return tbl
    else:
        ent = head(c)
        nm = head(ent)
        return xa_jit_ext_bind(tail(c), need, lmask, (map_put(tbl, nm, tail(ent)) if (nm in need) else tbl))

# The external table of a unit needing the host symbols in `need` (empty when it needs none).
def xa_jit_ext_table(symalist, need):
    if al_num_eq(al_len(need), 0):
        return {}
    else:
        return xa_jit_ext_bind(symalist, need, xa_jit_sym_len_mask(map_keys(need), 0), {})

# `xa-be-x64-emit-jit` (keep the two in step) with the host-symbol table bound by `xa-jit-ext-table`: links user, init
# and top-level IR plus data into a W^X JIT package at `jitvbase` (user functions precede `xa_init_program`, top-level
# code and far veneers follow it). The table holds only the externals the unit references (per call, nothing shared
# or stale across threads or units) and doubles as the assembler seed, so the package is byte-identical to the
# backend entry's (`xa-compile-air-x64-to-jit`).
def xa_jit_x64_emit(u_irs, init_ir, top_irs, udata, symalist, jitvbase):
    u_n = xa_be_x64_jit_norm_irs(u_irs, None)
    init_n = xa_norm_insts(init_ir)
    top_n = xa_be_x64_jit_norm_irs(top_irs, None)
    udata_n = xa_norm_insts(udata)
    local_lbls = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    xa_be_x64_jit_collect_lbls(udata_n, __th_4)
                            )(xa_be_x64_jit_collect_irs_lbls(top_n, __th_3))
                    )(xa_be_x64_jit_collect_lbls(init_n, __th_2))
            )(xa_be_x64_jit_collect_irs_lbls(u_n, __th_1))
    )({})
    need = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    xa_be_x64_jit_need_lbls(udata_n, local_lbls, __th_4)
                            )(xa_be_x64_jit_need_irs(top_n, local_lbls, __th_3))
                    )(xa_be_x64_jit_need_lbls(init_n, local_lbls, __th_2))
            )(xa_be_x64_jit_need_irs(u_n, local_lbls, __th_1))
    )({})
    ext_tbl = xa_jit_ext_table(symalist, need)
    jc = [local_lbls, ext_tbl, jitvbase]
    sst0 = xa_stream_new(0, ext_tbl)
    r1 = xa_be_x64_jit_stream_irs(u_n, jc, 0, {}, None, sst0)
    r2 = xa_be_x64_jit_stream_irs([init_n], jc, nth(1, r1), nth(2, r1), nth(3, r1), nth(0, r1))
    r3 = xa_be_x64_jit_stream_irs(top_n, jc, nth(1, r2), nth(2, r2), nth(3, r2), nth(0, r2))
    ven_rev = nth(3, r3)
    sst4 = (nth(0, r3) if (ven_rev is None) else xa_stream_add_ir(reverse(ven_rev), jitvbase, nth(0, r3)))
    return xa_stream_finish_jit(sst4, xa_be_x64_jit_rewrite_data(udata_n, local_lbls, ext_tbl, None), jitvbase)

# `xa-be-x64-compile-jit-from-cmod` (keep the two in step) linked by `xa-jit-x64-emit`: lowers a prepared cmod through
# AIR (full H/L optimization, or verify-only with fast RA and post-RA checks for sandboxes) to x86-64 and links a W^X
# JIT package; the top-level function and its lifted lambdas are split past `xa_init_program` like the AOT layout.
def xa_jit_x64_from_cmod(cmod0, symalist, jitvbase):
    top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod0), 0)
    fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn)
    lr = xa_air_l_lower_mod_cmod_opts(cmod0, top_fn, ["jit", True, None])
    hmod = (raise_err(tail(lr)) if al_truthy(xa_air_err_p(lr)) else tail(lr))
    data_map = xa_air_build_data_map_loop(xa_air_mod_data(hmod), {})
    sb = al_bool((not (xa_cmod_sandbox_p(cmod0) is None)))
    lmod = (xa_air_opt_verify_hmod(True, hmod) if al_truthy(sb) else xa_air_opt_compile_hmod(None, hmod))
    lfuncs = xa_air_mod_funcs(lmod)
    fn_lbl_map = xa_air_reg_lifted_lams_loop(lfuncs, fn_lbl_map0, 0)
    cmod0b = xa_air_emit_lam_clos(lfuncs, fn_lbl_map, top_fn, cmod0)
    target = xa_air_ra_target_x64()
    f_sp = xa_air_split_top_fn(lfuncs, top_fn, xa_cmod_xcmfuns(cmod0b), None, None)
    upr = xa_be_x64_jit_compile_irs(
        head(f_sp),
        fn_lbl_map,
        data_map,
        cmod0b,
        sb,
        sb,
        al_bool((not al_truthy(sb))),
        target,
        None
    )
    tpr = xa_be_x64_jit_compile_irs(tail(f_sp), fn_lbl_map, data_map, tail(upr), sb, sb, None, target, None)
    ipr = xa_be_x64_jit_init_program_ir(tail(tpr), top_fn, fn_lbl_map)
    return xa_jit_x64_emit(head(upr), tail(ipr), head(tpr), xa_build_user_data(head(ipr)), symalist, jitvbase)

# x86-64 W^X JIT compile of raw forms (the backend's whole-program JIT front end, then `xa-jit-x64-from-cmod`).
# !caps: (!jit !io !try)
def xa_jit_x64_compile(forms, symalist, jitvbase):
    return xa_jit_x64_from_cmod(head(xa_be_x64_jit_frontend(forms)), symalist, jitvbase)

# Front end of the overlapped demand compile from the prepared forms `mforms` through the function-caps check: scan,
# `&rest` lowering, export uniqueness and function caps, the steps `xa-be-x64-jit-frontend` runs between its stdlib
# prelude and its uniqueness check (keep the two in step; the canonical fallback calls that front end itself).
# !caps: (!jit !io !try)
def xa_jit_aln_fe_mod(mforms):
    no_tc = xa_cli_no_typecheck_p()
    strict_tc = xa_cli_strict_types_p()
    mod0a = xa_cmod_new()
    mod0 = (
        xa_cmod_set_o2(mod0a, [None, None, None, xa_cflags_with_tc(None, no_tc, strict_tc)])
        if (al_truthy(no_tc) or al_truthy(strict_tc))
        else mod0a
    )
    mod1 = xa_rstl_lower_cmod(xa_scan_top_loop_pre(mforms, mod0))
    return xa_check_fn_caps_mod(xa_check_jit_export_uniq(mod1), None)

# `xa-prep-forms-with` of the user-macro-expanded forms for the overlapped compile, returning `(forms . rchk)`. With
# the stdlib embedded it runs unchanged (`rchk` nil). Otherwise the passes of `xa-prep-forms-opts` run (keep the two
# in step) without its final reserved-name check, which parses the embedded stdlib; `rchk` (`(uforms . forms)`)
# hands that check to the overlapped wave, where `xa-jit-aln-chk-prep` reruns the canonical prelude.
def xa_jit_aln_prep_fast(uforms, embed, pm):
    if al_truthy(embed):
        return cons(xa_mod_localize_gen_privs(xa_prep_forms_with(uforms, True), pm), None)
    else:
        flags = xa_fe_scan_forms_opts(uforms, None)
        forms = (xa_nvl_forms(uforms) if (not al_equal((flags & 1), 0)) else uforms)
        hasmod = al_bool((not al_equal((flags & 2), 0)))
        modded = (xa_expand_modules(forms) if al_truthy(hasmod) else forms)
        expanded0 = (xa_expand_macros(modded) if al_truthy(hasmod) else (xa_expand_macros_body(modded, 0) if (not al_equal((flags & 4), 0)) else (xa_expand_macros_body(modded, 0) if al_truthy(xa_tr_needs_p(modded)) else (xa_expand_macros_body(modded, 0) if al_truthy(xa_ref_needs_p(modded)) else modded))))
        expanded = xa_mod_localize_gen_privs(expanded0, pm)
        return cons(expanded, [uforms, expanded, pm])

# Deferred half of `xa-jit-aln-prep-fast` (nil: nothing pending): the canonical `xa-prep-forms-with`, reserved-name
# check included, must reproduce the fast prelude's forms. A reserved name, or any drift between the two preludes,
# raises and sends the compile down the canonical order; returns t.
def xa_jit_aln_chk_prep(rchk):
    if (rchk is None):
        return True
    elif al_equal(xa_mod_localize_gen_privs(xa_prep_forms_with(nth(0, rchk), None), nth(2, rchk)), nth(1, rchk)):
        return True
    else:
        raise RuntimeError("xa-jit-aln: the fast stdlib prelude differs from xa-prep-forms-with")

# Canonical demand compile of a checked module: the whole program `full` goes through the same AIR lowering call the
# whole-program compile makes when the shake drops anything, so every lowering diagnostic fires in code that never
# runs. A unit with FFI declarations, or whose lowered module `xa-jit-aln-whole-p` flags (codegen, link or init
# failures the shaken compile would skip), takes the whole-program compile; otherwise only the functions that `entry`
# and the top-level forms reach are lowered for codegen, optimized, register-allocated and JIT-compiled.
def xa_jit_aln_canon(full, uforms, symalist, jitvbase, entry):
    kept = xa_jit_aln_demand_shake(full, uforms, entry)
    if al_num_eq(xa_list_len(xa_cmod_xcmfunord(kept)), xa_list_len(xa_cmod_xcmfunord(full))):
        return xa_jit_x64_from_cmod(kept, symalist, jitvbase)
    elif al_truthy(xa_jit_aln_ffi_p(full)):
        return xa_jit_x64_from_cmod(full, symalist, jitvbase)
    elif al_eq(xa_jit_aln_diag(full, symalist), sym("whole")):
        return xa_jit_x64_from_cmod(full, symalist, jitvbase)
    else:
        return xa_jit_x64_from_cmod(kept, symalist, jitvbase)

# Diagnostics half of a demand compile: lower the whole checked module with the whole-program compile's AIR lowering
# call (raising the same lowering diagnostics) and report `whole` when `xa-jit-aln-whole-p` finds a codegen, link or
# init failure the shaken compile would skip, else `kept`.
def xa_jit_aln_diag(full, symalist):
    lr = xa_air_l_lower_mod_cmod_opts(
        full,
        xa_air_pick_top_fn(xa_cmod_xcmfuns(full), 0),
        ["jit", True, None]
    )
    hmod = (raise_err(tail(lr)) if al_truthy(xa_air_err_p(lr)) else tail(lr))
    if al_truthy(xa_jit_aln_whole_p(hmod, symalist)):
        return sym("whole")
    else:
        return sym("kept")

# `xa-jit-aln-whole-p` evidence of one slice of a module's scanned definitions, lowered exactly as
# `xa-air-l-lower-mod-cmod-opts` lowers them (the module's resolved signatures `fn-sigs`, FFI callback table `cbt`
# and options, fresh lowering state) and raising its first lowering error: the slice's `call.rt` target set (nil on
# an FFI call) consed with whether every data item it produced builds at JIT init.
def xa_jit_aln_diag_chunk(defs, fn_sigs, cbt, pure_clo, top_fn):
    if (defs is None):
        return cons({}, True)
    else:
        st0 = xa_air_l_mk_st(fn_sigs, cbt, None, 0)
        st0a = xa_air_l_st_set_opts(st0, pure_clo, None, None, top_fn)
        lr = xa_air_l_lower_defs_loop(defs, st0a, None)
        if al_truthy(xa_air_err_p(lr)):
            raise RuntimeError(tail(lr))
        else:
            return cons(xa_jit_aln_scan_fns(head(tail(lr)), {}), xa_jit_aln_data_ok_p(tail(tail(lr))))

# `xa-jit-aln-whole-p` over the per-slice evidence `rs` of `xa-jit-aln-diag-chunk`: t on an FFI call, on data the init
# could reject, or when the slices' `call.rt` targets are not all bound in `symalist`.
def xa_jit_aln_diag_whole_p(rs, symalist, need):
    if (rs is None):
        if al_num_eq(al_len(need), 0):
            return None
        else:
            return al_bool((not al_num_eq(al_len(xa_jit_ext_table(symalist, need)), al_len(need))))
    elif (head(head(rs)) is None):
        return True
    elif (not al_truthy(tail(head(rs)))):
        return True
    else:
        return xa_jit_aln_diag_whole_p(tail(rs), symalist, xa_be_wasm_vlh_merge_skip(map_keys(head(head(rs))), head(head(rs)), need))

# Parallel `xa-jit-aln-diag` of the overlapped demand compile: the whole-program AIR scan of `full` (closed-world
# analysis and resolved signatures, raising its diagnostics), then its definitions lowered as four LPT-balanced slices
# in one nested `par-let`, each returning only the small `xa-jit-aln-whole-p` evidence (no lowered CFG crosses
# threads). Lowering a definition depends only on the scan result, so a slice raises exactly the errors the
# sequential lowering raises for its definitions (the AOT build lowers whole programs the same way); the effect
# fixpoint that follows lowering only rewrites effect masks, which no part of the verdict reads.
def xa_jit_aln_diag_par(full, symalist):
    op = xa_air_l_cmod_parse_opts(["jit", True, None])
    pure_clo = xa_air_l_cmod_pure_clo_p(full, nth(1, op))
    top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(full), 0)
    sr = xa_air_l_scan_cmod(full, top_fn, nth(2, op))
    if al_truthy(xa_air_err_p(sr)):
        raise RuntimeError(tail(sr))
    else:
        fn_sigs = nth(0, tail(sr))
        cbt = xa_air_l_cb_data_tbl(xa_ffi_collect_callback_map(full))
        ch = xa_air_lpt_partition(xa_air_weight_defs_loop(nth(1, tail(sr)), None), 4)
        rs = (
            lambda r0, r1, r2, r3:
                [r0, r1, r2, r3]
        )(xa_jit_aln_diag_chunk(nth(0, ch), fn_sigs, cbt, pure_clo, top_fn), xa_jit_aln_diag_chunk(nth(1, ch), fn_sigs, cbt, pure_clo, top_fn), xa_jit_aln_diag_chunk(nth(2, ch), fn_sigs, cbt, pure_clo, top_fn), xa_jit_aln_diag_chunk(nth(3, ch), fn_sigs, cbt, pure_clo, top_fn))
        if al_truthy(xa_jit_aln_diag_whole_p(rs, symalist, {})):
            return sym("whole")
        else:
            return sym("kept")

# Deferred uniqueness check of the overlapped demand compile: `xa-check-unique-mod` validates and hands back its
# module unchanged, which this re-verifies (a check that rewrote its module raises here, so the compile falls back
# to the canonical order); returns t.
def xa_jit_aln_chk_unique(mod):
    if al_eq(xa_check_unique_mod(mod), mod):
        return True
    else:
        raise RuntimeError("xa-jit-aln: the uniqueness check changed its module")

# `xa-jit-x64-from-cmod` of `mod` overlapped with the deferred prelude, uniqueness and generic type checks:
# inside one `par-let` when `mod` compiles sequentially anyway, else after them on the calling thread (see
# `xa-jit-aln-par-min`).
def xa_jit_aln_checked_compile(rchk, mod1c, gchk, mod, symalist, jitvbase):
    if (xa_list_len(xa_cmod_xcmfunord(mod)) >= xa_jit_aln_par_min()):
        _c = (
            lambda cr, cu, cg:
                ((cg if al_truthy(cu) else None) if al_truthy(cr) else None)
        )(xa_jit_aln_chk_prep(rchk), xa_jit_aln_chk_unique(mod1c), xa_air_run_deferred_chk(gchk))
        return xa_jit_x64_from_cmod(mod, symalist, jitvbase)
    else:
        # par-let
        cr = xa_jit_aln_chk_prep(rchk)
        cu = xa_jit_aln_chk_unique(mod1c)
        cg = xa_air_run_deferred_chk(gchk)
        p = xa_jit_x64_from_cmod(mod, symalist, jitvbase)
        return p

# Unquoted AST weight of the functions `names` of a module (`funs` records, see `xa-air-expr-weight-loop`), added to
# `acc` and capped near `lim`.
def xa_jit_aln_mod_weight(names, funs, acc, lim):
    if ((names is None) or (acc >= lim)):
        return acc
    else:
        hit = xa_sb_get(head(names), funs)
        return xa_jit_aln_mod_weight(tail(names), funs, (acc if (hit is None) else xa_air_expr_weight_loop([nth(3, tail(hit))], acc, lim)), lim)

# True when a checked demand module is large enough for the overlapped wave to pay for entering the worker pool
# (thread start-up, the shared-heap publication GC): 8192 weight units of whole-program diagnostics lowering, or 2048
# when the generic type checker (`gchk`, typically the embedded stdlib's typed helpers) rides along. Smaller units
# stay single-threaded.
def xa_jit_aln_overlap_worth_p(full, gchk):
    w = xa_jit_aln_mod_weight(xa_cmod_xcmfunord(full), xa_cmod_xcmfuns(full), 0, 8192)
    return (al_bool((w >= 8192)) or (al_bool((not (gchk is None))) and al_bool((w >= 2048))))

# Overlapped demand compile from the user-macro-expanded forms: the same front end and decisions as the canonical
# order (`xa-be-x64-jit-frontend`, `xa-jit-aln-canon`) on the same module, with the validation-only checks (the
# prelude's reserved-name check, uniqueness, and the generic type checker handed back by
# `xa-infer-types-mod-core`) deferred into one `par-let` wave together with the parallel whole-program diagnostics
# lowering and the speculative compile of the kept functions; a compile that turns out to need the whole program
# recompiles it afterwards. Every check runs before a package is returned and deferring changes no module, so the
# package equals the canonical one; any raise sends `xa-jit-aln-compile-x64` down the canonical order instead.
# !caps: (!jit !io !try)
def xa_jit_aln_overlap(uforms, embed, symalist, jitvbase, entry, pm):
    pr = xa_jit_aln_prep_fast(uforms, embed, pm)
    rchk = tail(pr)
    mod1c = xa_jit_aln_fe_mod(head(pr))
    tr = xa_infer_types_mod_core(xa_infer_fixparams(xa_shake_mod(mod1c, None)), True, True, True)
    full = head(tr)
    gchk = tail(tr)
    kept = xa_jit_aln_demand_shake(full, uforms, entry)
    nk = xa_list_len(xa_cmod_xcmfunord(kept))
    if (not al_truthy(xa_jit_aln_overlap_worth_p(full, gchk))):
        _r = xa_jit_aln_chk_prep(rchk)
        _u = xa_jit_aln_chk_unique(mod1c)
        _g = xa_air_run_deferred_chk(gchk)
        return xa_jit_aln_canon(full, uforms, symalist, jitvbase, entry)
    elif al_num_eq(nk, xa_list_len(xa_cmod_xcmfunord(full))):
        return xa_jit_aln_checked_compile(rchk, mod1c, gchk, kept, symalist, jitvbase)
    elif al_truthy(xa_jit_aln_ffi_p(full)):
        return xa_jit_aln_checked_compile(rchk, mod1c, gchk, full, symalist, jitvbase)
    elif (nk >= xa_jit_aln_par_min()):
        d = (
            lambda cr, cu, cg, w:
                w
        )(xa_jit_aln_chk_prep(rchk), xa_jit_aln_chk_unique(mod1c), xa_air_run_deferred_chk(gchk), xa_jit_aln_diag_par(full, symalist))
        return xa_jit_x64_from_cmod((full if al_eq(d, sym("whole")) else kept), symalist, jitvbase)
    else:
        r = (
            lambda cr, cu, cg, w, p:
                cons(w, p)
        )(xa_jit_aln_chk_prep(rchk), xa_jit_aln_chk_unique(mod1c), xa_air_run_deferred_chk(gchk), xa_jit_aln_diag_par(full, symalist), xa_jit_x64_from_cmod(kept, symalist, jitvbase))
        if al_eq(head(r), sym("whole")):
            return xa_jit_x64_from_cmod(full, symalist, jitvbase)
        else:
            return tail(r)

# Bind one parameter spec `p` into lexical map `lex` (mirror of `__xam_bind_one`).
def xa_umac_fw_bind_one(p, lex):
    s = (head(p) if pairp(p) else p)
    if (symbolp(s) and (not (s is None))):
        sn = string_downcase(str(s))
        if al_equal(sn, "&rest"):
            return lex
        else:
            return map_put(lex, sn, True)
    else:
        return lex

# Bind all parameter specs `ps` into lexical map `lex`.
def xa_umac_fw_bind_ps(ps, lex):
    if (ps is None):
        return lex
    elif pairp(ps):
        return xa_umac_fw_bind_ps(tail(ps), xa_umac_fw_bind_one(head(ps), lex))
    else:
        return xa_umac_fw_bind_one(ps, lex)

# Collect pattern-bound variable names into `lex` (returns `nil` on `record` pattern to fall back to sandbox JIT).
# local
def xa_umac_fw_pat_lex_l(stk, lex):
    if (stk is None):
        return lex
    else:
        p = head(stk)
        rem = tail(stk)
        if ((p is None) or al_eq(p, True) or numberp(p) or stringp(p)):
            return xa_umac_fw_pat_lex_l(rem, lex)
        elif symbolp(p):
            s = string_downcase(str(p))
            return xa_umac_fw_pat_lex_l(rem, (lex if al_equal(s, "_") else map_put(lex, s, True)))
        elif pairp(p):
            hd = head(p)
            if (symbolp(hd) and
                (al_equal(string_downcase(str(hd)), "quote") or
                    al_equal(string_downcase(str(hd)), "__xa_vec_lit"))):
                return xa_umac_fw_pat_lex_l(rem, lex)
            elif (symbolp(hd) and al_equal(string_downcase(str(hd)), "record")):
                return None
            elif (symbolp(hd) and al_equal(str(hd), ":") and al_num_eq(xa_ffi_list_len_loop(p, 0), 3)):
                return xa_umac_fw_pat_lex_l(cons(nth(1, p), rem), lex)
            else:
                return xa_umac_fw_pat_lex_l(xa_ffi_push_any(tail(p), rem), lex)
        else:
            return xa_umac_fw_pat_lex_l(rem, lex)

# Pattern lexical binder honoring `else` wildcard arm.
def xa_umac_fw_pat_lex(pat, lex):
    if (symbolp(pat) and al_equal(string_downcase(str(pat)), "else")):
        return lex
    else:
        return xa_umac_fw_pat_lex_l([pat], lex)

# Fast zero-alloc scan checking whether `x` contains any symbol in module resolution map `mm`.
# local
def xa_umac_fmrq(x, stk, mm):
    if pairp(x):
        a = head(x)
        if pairp(a):
            return xa_umac_fmrq(a, cons(tail(x), stk), mm)
        elif (symbolp(a) and (not (a is None)) and (string_downcase(str(a)) in mm)):
            return True
        else:
            return xa_umac_fmrq(tail(x), stk, mm)
    elif (symbolp(x) and (not (x is None)) and (string_downcase(str(x)) in mm)):
        return True
    elif (stk is None):
        return None
    else:
        return xa_umac_fmrq(head(stk), tail(stk), mm)

# Pop `n` values from `vs` onto `acc` and push the resulting list onto the remaining stack (mirror of `__xam_mr_pop`).
# local
def xa_umac_fmr_pop(n, vs, acc):
    if (n <= 0):
        return cons(acc, vs)
    else:
        return xa_umac_fmr_pop(al_wrap((n - 1)), tail(vs), cons(head(vs), acc))

# Queue reversed expressions `rxs` under scope `sc` onto module-resolution worklist `wk`.
def xa_umac_fmr_xr(rxs, sc, wk):
    if (rxs is None):
        return wk
    else:
        return xa_umac_fmr_xr(tail(rxs), sc, cons([0, head(rxs), sc], wk))

# Queue forward expressions `xs` under scope `sc` onto `wk`.
# local
def xa_umac_fmr_xs(xs, sc, wk):
    return xa_umac_fmr_xr(reverse(xs), sc, wk)

# Queue reversed parameter specs `rps` (resolving 3-element refinement predicates) onto `wk`.
# local
def xa_umac_fmr_pr(rps, psc, wk):
    if (rps is None):
        return wk
    else:
        p = head(rps)
        return xa_umac_fmr_pr(tail(rps), psc, (
            cons(
                [1, head(p)],
                cons(
                    [1, nth(1, p)],
                    cons([0, nth(2, p), psc], cons([1, tail(tail(tail(p)))], cons([4], cons([4], cons([4], wk)))))
                )
            )
            if (pairp(p) and pairp(tail(p)) and pairp(tail(tail(p))))
            else cons([1, p], wk)
        ))

# Queue `let`/`let*`/`par-let` bindings and body for module-output resolution.
# local
def xa_umac_fmr_bn(bs, osc, isstar, nsc, racc, nb, x, wk):
    if (bs is None):
        return xa_rev_prepend(
            racc,
            cons(
                [2, nb, None],
                xa_umac_fmr_xs(tail(tail(x)), nsc, cons([2, xa_ffi_list_len_loop(x, 0), None], wk))
            )
        )
    else:
        b = head(bs)
        if (pairp(b) and al_num_eq(xa_ffi_list_len_loop(b, 0), 2)):
            return xa_umac_fmr_bn(tail(bs), osc, isstar, xa_umac_fw_bind_one(head(b), nsc), cons(
                [2, 2, None],
                cons([0, nth(1, b), (nsc if al_truthy(isstar) else osc)], cons([1, head(b)], racc))
            ), al_wrap((nb + 1)), x, wk)
        else:
            return xa_umac_fmr_bn(tail(bs), osc, isstar, xa_umac_fw_bind_one(b, nsc), cons([1, b], racc), al_wrap((nb + 1)), x, wk)

# Queue reversed `cond`/`case`/`match`/`recv-match` clauses for module-output resolution; returns `nil` on `record` pat.
# local
def xa_umac_fmr_clr(rcls, sc, mode, wk):
    if (rcls is None):
        return wk
    else:
        cl = head(rcls)
        if (xa_ffi_list_len_loop(cl, 0) < 1):
            return xa_umac_fmr_clr(tail(rcls), sc, mode, cons([1, cl], wk))
        elif al_num_eq(mode, 0):
            return xa_umac_fmr_clr(tail(rcls), sc, mode, cons([5, cl, sc], wk))
        elif al_num_eq(mode, 1):
            return xa_umac_fmr_clr(tail(rcls), sc, mode, cons([1, head(cl)], xa_umac_fmr_xs(tail(cl), sc, cons([2, xa_ffi_list_len_loop(cl, 0), None], wk))))
        elif (al_num_eq(mode, 3) and
            pairp(head(cl)) and
            symbolp(head(head(cl))) and
            (not (head(head(cl)) is None)) and
            al_equal(string_downcase(str(head(head(cl)))), ":after") and
            pairp(tail(head(cl)))):
            return xa_umac_fmr_clr(tail(rcls), sc, mode, cons(
                [1, head(head(cl))],
                cons(
                    [0, nth(1, head(cl)), sc],
                    cons(
                        [1, tail(tail(head(cl)))],
                        cons([4], cons([4], xa_umac_fmr_xs(tail(cl), sc, cons([2, xa_ffi_list_len_loop(cl, 0), None], wk))))
                    )
                )
            ))
        else:
            nsc = xa_umac_fw_pat_lex(head(cl), sc)
            if (nsc is None):
                return None
            else:
                return xa_umac_fmr_clr(tail(rcls), sc, mode, cons([1, head(cl)], xa_umac_fmr_xs(tail(cl), nsc, cons([2, xa_ffi_list_len_loop(cl, 0), None], wk))))

# Queue `if-some`/`when-some` sequential bindings and branches for module-output resolution.
# local
def xa_umac_fmr_sbn(bs, osc, nsc, racc, nb, rest, isif, lenx, wk):
    if (bs is None):
        return xa_rev_prepend(
            racc,
            cons(
                [2, nb, None],
                (
                    cons([0, head(rest), nsc], xa_umac_fmr_xs(tail(rest), osc, cons([2, lenx, None], wk)))
                    if (al_truthy(isif) and pairp(rest))
                    else xa_umac_fmr_xs(rest, nsc, cons([2, lenx, None], wk))
                )
            )
        )
    else:
        b = head(bs)
        if (pairp(b) and al_num_eq(xa_ffi_list_len_loop(b, 0), 2)):
            return xa_umac_fmr_sbn(tail(bs), osc, xa_umac_fw_bind_one(head(b), nsc), cons([2, 2, None], cons([0, nth(1, b), nsc], cons([1, head(b)], racc))), al_wrap((nb + 1)), rest, isif, lenx, wk)
        else:
            return xa_umac_fmr_sbn(tail(bs), osc, xa_umac_fw_bind_one(b, nsc), cons([1, b], racc), al_wrap((nb + 1)), rest, isif, lenx, wk)

# Queue `if-some`/`when-some` onto the module-output resolution stack.
# local
def xa_umac_fmr_some(x, isif, sc, wk):
    lx = xa_ffi_list_len_loop(x, 0)
    if ((lx < 3) or (pairp(nth(1, x)) is None)):
        return cons([1, x], wk)
    else:
        sp = nth(1, x)
        rest = tail(tail(x))
        if (symbolp(head(sp)) and al_num_eq(xa_ffi_list_len_loop(sp, 0), 2)):
            bsc = xa_umac_fw_bind_one(head(sp), sc)
            return cons(
                [1, head(x)],
                cons(
                    [1, head(sp)],
                    cons(
                        [0, nth(1, sp), sc],
                        cons(
                            [2, 2, None],
                            (
                                cons([0, head(rest), bsc], xa_umac_fmr_xs(tail(rest), sc, cons([2, lx, None], wk)))
                                if (al_truthy(isif) and pairp(rest))
                                else xa_umac_fmr_xs(rest, bsc, cons([2, lx, None], wk))
                            )
                        )
                    )
                )
            )
        elif (xa_ffi_list_len_loop(sp, 0) >= 0):
            return xa_umac_fmr_sbn(sp, sc, sc, [[1, head(x)]], 0, rest, isif, lx, wk)
        else:
            return cons([1, x], wk)

# Queue `if-match`/`when-match` onto the module-output resolution stack; returns `nil` on `record` patterns.
# local
def xa_umac_fmr_ifm(x, isif, sc, wk):
    lx = xa_ffi_list_len_loop(x, 0)
    if (lx < 4):
        return cons([1, x], wk)
    else:
        pat = nth(1, x)
        psc = xa_umac_fw_pat_lex(nth(1, x), sc)
        rest = tail(tail(tail(x)))
        if (psc is None):
            return None
        else:
            return cons(
                [1, head(x)],
                cons(
                    [1, pat],
                    cons(
                        [0, nth(2, x), sc],
                        (
                            cons([0, head(rest), psc], xa_umac_fmr_xs(tail(rest), sc, cons([2, lx, None], wk)))
                            if (al_truthy(isif) and pairp(rest))
                            else xa_umac_fmr_xs(rest, psc, cons([2, lx, None], wk))
                        )
                    )
                )
            )

# Queue one form `x` with head `hn` onto module-output resolution stack `wk`; returns `nil` on unsupported construct.
# local
def xa_umac_fmr_form(x, hn, sc, wk):
    if (al_truthy(xa_str_in(
            hn,
            "quote",
            "__xa_vec_lit",
            "unquote",
            "unquote-splicing",
            "struct",
            "defstruct",
            "data",
            "type",
            "trait",
            "impl",
            "defmacro",
            "module",
            "import",
            "export",
            "export-c",
            "extern-c",
            "law",
            "bidi-law",
            "verify-theorem"
        )) or
        (al_num_eq(string_find(hn, "__xa_", 0), 0) and (string_find(hn, "meta", 0) >= 0))):
        return cons([1, x], wk)
    elif al_equal(hn, "quasiquote"):
        if al_num_eq(xa_ffi_list_len_loop(x, 0), 2):
            return cons([1, head(x)], cons([3, nth(1, x), 0, sc], cons([2, 2, None], wk)))
        else:
            return cons([1, x], wk)
    elif (al_equal(hn, "let") or al_equal(hn, "let*") or al_equal(hn, "par-let")):
        if ((xa_ffi_list_len_loop(x, 0) < 2) or (xa_ffi_list_len_loop(nth(1, x), 0) < 0)):
            return cons([1, x], wk)
        else:
            return xa_umac_fmr_bn(nth(1, x), sc, al_equal(hn, "let*"), sc, [[1, head(x)]], 0, x, wk)
    elif al_equal(hn, "lambda"):
        if (xa_ffi_list_len_loop(x, 0) < 2):
            return cons([1, x], wk)
        else:
            ps = nth(1, x)
            psc = xa_umac_fw_bind_ps(ps, sc)
            aft = tail(tail(x))
            hasr = (pairp(aft) and (symbolp(head(aft)) and (al_equal(str(head(aft)), "->") and pairp(tail(aft)))))
            tl = xa_umac_fmr_xs((tail(tail(aft)) if al_truthy(hasr) else aft), psc, cons([2, xa_ffi_list_len_loop(x, 0), None], wk))
            tl2 = (cons([1, head(aft)], cons([1, nth(1, aft)], tl)) if al_truthy(hasr) else tl)
            return cons(
                [1, head(x)],
                (
                    cons([1, ps], tl2)
                    if (xa_ffi_list_len_loop(ps, 0) < 0)
                    else xa_umac_fmr_pr(reverse(ps), psc, cons([2, xa_ffi_list_len_loop(ps, 0), None], tl2))
                )
            )
    elif (al_equal(hn, "bind") or al_equal(hn, "mv-let")):
        if (xa_ffi_list_len_loop(x, 0) >= 3):
            return cons(
                [1, head(x)],
                cons(
                    [1, nth(1, x)],
                    cons(
                        [0, nth(2, x), sc],
                        xa_umac_fmr_xs(tail(tail(tail(x))), xa_umac_fw_bind_ps(nth(1, x), sc), cons([2, xa_ffi_list_len_loop(x, 0), None], wk))
                    )
                )
            )
        else:
            return cons([1, x], wk)
    elif (al_equal(hn, "if-some") or al_equal(hn, "when-some")):
        return xa_umac_fmr_some(x, al_equal(hn, "if-some"), sc, wk)
    elif (al_equal(hn, "if-match") or al_equal(hn, "when-match")):
        return xa_umac_fmr_ifm(x, al_equal(hn, "if-match"), sc, wk)
    elif (al_equal(hn, "def") or
        al_equal(hn, "defun") or
        al_equal(hn, "def-") or
        al_equal(hn, "defun-local")):
        return None
    elif al_equal(hn, "cond"):
        w1 = xa_umac_fmr_clr(reverse(tail(x)), sc, 0, cons([2, xa_ffi_list_len_loop(x, 0), None], wk))
        if (w1 is None):
            return None
        else:
            return cons([1, head(x)], w1)
    elif (al_equal(hn, "case") or al_equal(hn, "match")):
        if (xa_ffi_list_len_loop(x, 0) >= 2):
            w1 = xa_umac_fmr_clr(reverse(tail(tail(x))), sc, (1 if al_equal(hn, "case") else 2), cons([2, xa_ffi_list_len_loop(x, 0), None], wk))
            if (w1 is None):
                return None
            else:
                return cons([1, head(x)], cons([0, nth(1, x), sc], w1))
        else:
            return cons([1, x], wk)
    elif al_equal(hn, "recv-match"):
        w1 = xa_umac_fmr_clr(reverse(tail(x)), sc, 3, cons([2, xa_ffi_list_len_loop(x, 0), None], wk))
        if (w1 is None):
            return None
        else:
            return cons([1, head(x)], w1)
    elif al_truthy(xa_str_in(
        hn,
        "if",
        "and",
        "or",
        "progn",
        "values",
        "with-arena",
        "catch-return",
        "return-val",
        "future",
        "->>",
        "__xa_while",
        "__xa_setq"
    )):
        return cons([6, x, sc], wk)
    else:
        return cons([5, x, sc], wk)

# Explicit-stack module-output resolver (mirror of `__xam_mr_run`); returns `(t . resolved)` or `nil` on fallback.
# local
def xa_umac_fmr_run(wk, vs, mm):
    if (wk is None):
        return cons(True, head(vs))
    else:
        it = head(wk)
        rem = tail(wk)
        k = head(it)
        if al_num_eq(k, 0):
            x = nth(1, it)
            sc = nth(2, it)
            if symbolp(x):
                res = (
                    x
                    if (x is None)
                    else (
                        lambda nm:
                            (x if (nm in sc) else (lambda q: (x if (q is None) else q))(mm.get(nm)))
                    )(string_downcase(str(x)))
                )
                return xa_umac_fmr_run(rem, cons(res, vs), mm)
            elif ((pairp(x) is None) or (xa_ffi_list_len_loop(x, 0) < 0)):
                return xa_umac_fmr_run(rem, cons(x, vs), mm)
            elif ((head(x) is None) or (symbolp(head(x)) is None)):
                return xa_umac_fmr_run(cons([5, x, sc], rem), vs, mm)
            else:
                nw = xa_umac_fmr_form(x, string_downcase(str(head(x))), sc, rem)
                if (nw is None):
                    return None
                else:
                    return xa_umac_fmr_run(nw, vs, mm)
        elif al_num_eq(k, 1):
            return xa_umac_fmr_run(rem, cons(nth(1, it), vs), mm)
        elif al_num_eq(k, 2):
            return xa_umac_fmr_run(rem, xa_umac_fmr_pop(nth(1, it), vs, nth(2, it)), mm)
        elif al_num_eq(k, 3):
            q = nth(1, it)
            d = nth(2, it)
            sc = nth(3, it)
            if (pairp(q) is None):
                return xa_umac_fmr_run(rem, cons(q, vs), mm)
            else:
                hd = head(q)
                hn = (string_downcase(str(hd)) if (symbolp(hd) and (not (hd is None))) else "")
                one = (pairp(tail(q)) and al_bool((tail(tail(q)) is None)))
                if (al_truthy(one) and (al_equal(hn, "unquote") or al_equal(hn, "unquote-splicing"))):
                    return xa_umac_fmr_run(cons(
                        [1, hd],
                        cons(
                            ([0, nth(1, q), sc] if al_num_eq(d, 0) else [3, nth(1, q), al_wrap((d - 1)), sc]),
                            cons([2, 2, None], rem)
                        )
                    ), vs, mm)
                elif (al_truthy(one) and al_equal(hn, "quasiquote")):
                    return xa_umac_fmr_run(cons([1, hd], cons([3, nth(1, q), al_wrap((d + 1)), sc], cons([2, 2, None], rem))), vs, mm)
                else:
                    return xa_umac_fmr_run(cons([3, hd, d, sc], cons([3, tail(q), d, sc], cons([4], rem))), vs, mm)
        elif al_num_eq(k, 4):
            return xa_umac_fmr_run(rem, cons(cons(head(tail(vs)), head(vs)), tail(tail(vs))), mm)
        elif al_num_eq(k, 5):
            return xa_umac_fmr_run(xa_umac_fmr_xs(nth(1, it), nth(2, it), cons([2, xa_ffi_list_len_loop(nth(1, it), 0), None], rem)), vs, mm)
        else:
            return xa_umac_fmr_run(cons(
                [1, head(nth(1, it))],
                xa_umac_fmr_xs(tail(nth(1, it)), nth(2, it), cons([2, xa_ffi_list_len_loop(nth(1, it), 0), None], rem))
            ), vs, mm)

# Resolve free module-local names in macro output `ex` when a module macro expands inside its own module;
# returns `(t . ex2)` or `nil` on fallback.
def xa_umac_fmr_out(ex, hn, lex, ctx):
    m = lex.get(0)
    if ((not (m is None)) and al_equal(m, (al_at(ctx, 3)).get(hn))):
        mm = (al_at(ctx, 5)).get(m)
        if ((not (mm is None)) and al_truthy(xa_umac_fmrq(ex, None, mm))):
            return xa_umac_fmr_run([[0, ex, lex]], None, mm)
        else:
            return cons(True, ex)
    else:
        return cons(True, ex)

# Return proper-list length of `xs` (>= 0), -1 if improper, or -2 if exceeding step budget `lim`.
def xa_fev_plen_lim(xs, acc, lim):
    if (xs is None):
        return acc
    elif (lim <= 0):
        return -2
    elif (not pairp(xs)):
        return -1
    else:
        return xa_fev_plen_lim(tail(xs), al_wrap((acc + 1)), al_wrap((lim - 1)))

# Return proper-list length of `xs` (>= 0), or -1 if improper.
def xa_fev_plen(xs, acc):
    return xa_fev_plen_lim(xs, acc, 200000)

# Safe `nth` charging fuel per step; returns `(list t val rem-fuel rem-mem)` or `nil`.
# local
def xa_fev_safe_nth(i, xs, fuel, mem):
    if ((fuel <= 0) or (i < 0) or (not pairp(xs))):
        return None
    elif al_num_eq(i, 0):
        return [True, head(xs), al_wrap((fuel - 1)), mem]
    else:
        return xa_fev_safe_nth(al_wrap((i - 1)), tail(xs), al_wrap((fuel - 1)), mem)

# Untyped tail-recursive reverse-list concatenation for `xa-fev-safe-append-loop` so non-list final `acc` values
# (e.g. `(append '(1) 2)` -> `(1 . 2)`) match `rt_variadic_append` without hitting `xa-append-fast`'s `(ys list)` guard.
# local
def xa_fev_concat_rev(rparts, acc):
    if (rparts is None):
        return acc
    else:
        return xa_fev_concat_rev(tail(rparts), append(head(rparts), acc))

# Tail-recursive safe `append` charging fuel and allocation bytes per copied element of proper prefix lists (falling
# back to sandbox JIT on dotted/non-list prefixes) and attaching the final argument in O(1) without scanning it
# (matching `rt_variadic_append` in `src/xa_air_rt_core.aln`); returns `(list t val rem-fuel rem-mem)` or `nil`.
# local
def xa_fev_safe_append_loop(args, rev_lists, fuel, mem):
    if (args is None):
        return [True, xa_fev_concat_rev(rev_lists, None), fuel, mem]
    elif (tail(args) is None):
        if (fuel <= 1):
            return None
        else:
            return [True, xa_fev_concat_rev(rev_lists, head(args)), al_wrap((fuel - 1)), mem]
    else:
        pl = xa_fev_plen_lim(head(args), 0, fuel)
        if (pl < 0):
            return None
        else:
            f1 = al_wrap((fuel - al_wrap((pl + 1))))
            m1 = al_wrap((mem - al_wrap((pl * 32))))
            if ((f1 <= 0) or (m1 <= 0)):
                return None
            else:
                return xa_fev_safe_append_loop(tail(args), (cons(head(args), rev_lists) if (pl > 0) else rev_lists), f1, m1)

# Safe `cat`/`string-append` over string arguments capped at 262,144 bytes and charged against both `fuel` and `mem`.
# local
def xa_fev_safe_cat(args, tot, rev_acc, fuel, mem):
    if (args is None):
        f1 = al_wrap((fuel - al_wrap((1 + (tot >> 4)))))
        m1 = al_wrap((mem - al_wrap((tot + 32))))
        if ((f1 <= 0) or (m1 <= 0)):
            return None
        else:
            return [True, xa_join_rev(rev_acc), f1, m1]
    elif (not stringp(head(args))):
        return None
    else:
        nt = al_wrap((tot + al_len(head(args))))
        if (nt > 262144):
            return None
        else:
            return xa_fev_safe_cat(tail(args), nt, cons(head(args), rev_acc), fuel, mem)

# Fuel-bounded structural equality over `(a . b)` pairs on `stk` (short-circuiting on `eq`), returning `(list t bool rem-fuel)` or `nil`.
def xa_fev_safe_equal(stk, fuel):
    if (fuel <= 0):
        return None
    elif (stk is None):
        return [True, True, fuel]
    else:
        a = head(head(stk))
        b = tail(head(stk))
        rem = tail(stk)
        f1 = al_wrap((fuel - 1))
        if (al_truthy(xa_fev_clo_p(a)) or al_truthy(xa_fev_clo_p(b))):
            return None
        elif al_eq(a, b):
            return xa_fev_safe_equal(rem, f1)
        elif (pairp(a) and pairp(b)):
            return xa_fev_safe_equal(cons(cons(head(a), head(b)), cons(cons(tail(a), tail(b)), rem)), f1)
        elif (pairp(a) or pairp(b) or vecp(a) or vecp(b)):
            if (vecp(a) and vecp(b)):
                return None
            else:
                return [True, None, f1]
        elif al_equal(a, b):
            return xa_fev_safe_equal(rem, f1)
        else:
            return [True, None, f1]

# Verify an AST value fits within `lim` tree nodes before calling host `format-sexp`, returning remaining budget or -1.
# local
def xa_fev_tree_ok(stk, lim):
    if (lim <= 0):
        return -1
    elif (stk is None):
        return lim
    else:
        x = head(stk)
        rem = tail(stk)
        if pairp(x):
            return xa_fev_tree_ok(cons(head(x), cons(tail(x), rem)), al_wrap((lim - 1)))
        elif vecp(x):
            return -1
        else:
            return xa_fev_tree_ok(rem, al_wrap((lim - 1)))

# Safe `member` using fuel-bounded equality over a proper list; returns `(list t sublist-or-nil rem-fuel)` or `nil`.
def xa_fev_safe_member(x, xs, fuel):
    if (fuel <= 0):
        return None
    elif (xs is None):
        return [True, None, fuel]
    elif (not pairp(xs)):
        return None
    else:
        eqr = xa_fev_safe_equal([cons(x, head(xs))], fuel)
        if (eqr is None):
            return None
        elif al_truthy(nth(1, eqr)):
            return [True, xs, nth(2, eqr)]
        else:
            return xa_fev_safe_member(x, tail(xs), nth(2, eqr))

# Safe `assoc` using fuel-bounded equality over an alist of pairs; returns `(list t pair-or-nil rem-fuel rem-mem)` or `nil`.
# local
def xa_fev_safe_assoc(k, xs, fuel, mem):
    if (fuel <= 0):
        return None
    elif (xs is None):
        return [True, None, fuel, mem]
    elif ((not pairp(xs)) or (not pairp(head(xs)))):
        return None
    else:
        eqr = xa_fev_safe_equal([cons(k, head(head(xs)))], fuel)
        if (eqr is None):
            return None
        elif al_truthy(nth(1, eqr)):
            return [True, head(xs), nth(2, eqr), mem]
        else:
            return xa_fev_safe_assoc(k, tail(xs), nth(2, eqr), mem)

# Drop `n` leading pairs from `xs` for `__xam_drop`.
# local
def xa_fev_drop(n, xs):
    if ((n <= 0) or (xs is None) or (not pairp(xs))):
        return xs
    else:
        return xa_fev_drop(al_wrap((n - 1)), tail(xs))

# True when `x` is a host fixnum (non-f64 number fitting in signed 61-bit fixnum range).
# local
def xa_fev_fixp(x):
    return ((xa_fixnum_fits(x) if (not f64p(x)) else None) if numberp(x) else None)

# Variadic fixnum sum loop for `+` with 2+ arguments; returns `(list t sum fuel mem)` or `nil` on overflow/non-fixnum.
# local
def xa_fev_sum_loop(xs, acc, fuel, mem):
    if (xs is None):
        return [True, acc, fuel, mem]
    elif (not al_truthy(xa_fev_fixp(head(xs)))):
        return None
    else:
        r = (acc + head(xs))
        if al_truthy(xa_fixnum_fits(r)):
            return xa_fev_sum_loop(tail(xs), r, fuel, mem)
        else:
            return None

# Variadic fixnum product loop for `*` with 2+ arguments; returns `(list t prod fuel mem)` or `nil` on overflow/non-fixnum.
# local
def xa_fev_mul_loop(xs, acc, fuel, mem):
    if (xs is None):
        return [True, acc, fuel, mem]
    elif (not al_truthy(xa_fev_fixp(head(xs)))):
        return None
    else:
        b = head(xs)
        if ((acc >= -100000000) and (acc <= 100000000) and (b >= -100000000) and (b <= 100000000)):
            return xa_fev_mul_loop(tail(xs), al_wrap((acc * b)), fuel, mem)
        else:
            return None

# Safe fixnum arithmetic & comparisons; returns `(list t val fuel mem)` or `nil` on overflow/bignum/div0.
# local
def xa_fev_bi_num(hn, args, fuel, mem):
    if (al_equal(hn, "+") and pairp(args) and pairp(tail(args))):
        return xa_fev_sum_loop(args, 0, fuel, mem)
    elif (al_equal(hn, "*") and pairp(args) and pairp(tail(args))):
        return xa_fev_mul_loop(args, 1, fuel, mem)
    elif (pairp(args) and pairp(tail(args)) and (tail(tail(args)) is None)):
        a = head(args)
        b = nth(1, args)
        if (al_truthy(xa_fev_fixp(a)) and al_truthy(xa_fev_fixp(b))):
            if al_equal(hn, "fx+"):
                r = (a + b)
                if al_truthy(xa_fixnum_fits(r)):
                    return [True, r, fuel, mem]
                else:
                    return None
            elif (al_equal(hn, "fx-") or al_equal(hn, "-")):
                r = (a - b)
                if al_truthy(xa_fixnum_fits(r)):
                    return [True, r, fuel, mem]
                else:
                    return None
            elif al_equal(hn, "fx*"):
                if ((a >= -100000000) and (a <= 100000000) and (b >= -100000000) and (b <= 100000000)):
                    return [True, al_wrap((a * b)), fuel, mem]
                else:
                    return None
            elif al_equal(hn, "fx/"):
                if al_num_eq(b, 0):
                    return None
                else:
                    return [True, al_wrap((a // b)), fuel, mem]
            elif al_equal(hn, "/"):
                if al_num_eq(b, 0):
                    return None
                else:
                    r = al_div(a, b)
                    if al_truthy(xa_fixnum_fits(r)):
                        return [True, r, fuel, mem]
                    else:
                        return None
            elif (al_equal(hn, "fxmod") or al_equal(hn, "mod")):
                if al_num_eq(b, 0):
                    return None
                else:
                    return [True, (a % b), fuel, mem]
            elif (al_equal(hn, "fx=") or al_equal(hn, "=")):
                return [True, al_bool(al_num_eq(a, b)), fuel, mem]
            elif (al_equal(hn, "fx<") or al_equal(hn, "<")):
                return [True, al_bool((a < b)), fuel, mem]
            elif (al_equal(hn, "fx>") or al_equal(hn, ">")):
                return [True, al_bool((a > b)), fuel, mem]
            elif (al_equal(hn, "fx<=") or al_equal(hn, "<=")):
                return [True, al_bool((a <= b)), fuel, mem]
            elif (al_equal(hn, "fx>=") or al_equal(hn, ">=")):
                return [True, al_bool((a >= b)), fuel, mem]
            else:
                return None
        else:
            return None
    else:
        return None

# True when `v` is an internal direct-host evaluator closure object (must never leak as a vector or AST datum).
def xa_fev_clo_p(v):
    return (vecp(v) and (al_bool(al_num_eq(al_len(v), 4)) and al_eq(v[0], sym("__fev_clo"))))

# True when any node in bounded worklist `stk` is an internal direct-host closure object.
def xa_fev_has_clo_p(stk):
    if (stk is None):
        return None
    else:
        x = head(stk)
        rem = tail(stk)
        if al_truthy(xa_fev_clo_p(x)):
            return True
        elif pairp(x):
            return xa_fev_has_clo_p(cons(head(x), cons(tail(x), rem)))
        else:
            return xa_fev_has_clo_p(rem)

# Validate a proper list of strings for `bytes-concat` while charging fuel and summing byte lengths.
# local
def xa_fev_safe_bcat_scan(xs, tot, fuel, mem):
    if ((fuel <= 0) or (mem <= 0)):
        return None
    elif (xs is None):
        return cons(tot, fuel)
    elif (pairp(xs) and stringp(head(xs))):
        nt = al_wrap((tot + al_len(head(xs))))
        if (al_wrap((mem - al_wrap((nt + 32)))) <= 0):
            return None
        else:
            return xa_fev_safe_bcat_scan(tail(xs), nt, al_wrap((fuel - 1)), mem)
    else:
        return None

# Safe string/symbol/index builtins charging fuel & allocation bytes and rejecting bignum indices cleanly.
# local
def xa_fev_bi_str(hn, args, n, fuel, mem):
    if al_equal(hn, "str"):
        if (al_num_eq(n, 1) and
            al_truthy((
                lambda a:
                    (al_bool((a is None)) or (al_eq(a, True) or (symbolp(a) or (stringp(a) or numberp(a)))))
            )(head(args)))):
            s = str(head(args))
            m1 = al_wrap((mem - al_wrap((al_len(s) + 32))))
            if (m1 <= 0):
                return None
            else:
                return [True, s, fuel, m1]
        else:
            return None
    elif al_equal(hn, "symbol-to-string"):
        if (al_num_eq(n, 1) and symbolp(head(args))):
            s = symbol_to_string(head(args))
            m1 = al_wrap((mem - al_wrap((al_len(s) + 32))))
            if (m1 <= 0):
                return None
            else:
                return [True, s, fuel, m1]
        else:
            return None
    elif al_equal(hn, "bytes-byte"):
        if (al_num_eq(n, 1) and
            al_truthy(xa_fev_fixp(head(args))) and
            (head(args) >= 0) and
            (head(args) <= 255) and
            (mem > 32)):
            return [True, bytes_byte(head(args)), fuel, al_wrap((mem - 32))]
        else:
            return None
    elif al_equal(hn, "bytes-u32"):
        if (al_num_eq(n, 1) and
            al_truthy(xa_fev_fixp(head(args))) and
            (head(args) >= 0) and
            (head(args) <= 4294967295) and
            (mem > 32)):
            return [True, bytes_u32(head(args)), fuel, al_wrap((mem - 32))]
        else:
            return None
    elif al_equal(hn, "bytes-concat"):
        if al_num_eq(n, 1):
            sc = xa_fev_safe_bcat_scan(head(args), 0, fuel, mem)
            if (sc is None):
                return None
            else:
                m1 = al_wrap((mem - al_wrap((head(sc) + 32))))
                if (m1 <= 0):
                    return None
                else:
                    return [True, bytes_concat(head(args)), tail(sc), m1]
        else:
            return None
    elif (al_equal(hn, "sym") or al_equal(hn, "string-to-symbol")):
        if (al_num_eq(n, 1) and
            stringp(head(args)) and
            (al_len(head(args)) > 0) and
            (al_len(head(args)) <= 4096)):
            m1 = al_wrap((mem - al_wrap((al_len(head(args)) + 32))))
            if (m1 <= 0):
                return None
            else:
                return [True, string_to_symbol(head(args)), fuel, m1]
        elif (al_equal(hn, "sym") and al_num_eq(n, 1) and symbolp(head(args))):
            return [True, head(args), fuel, mem]
        else:
            return None
    elif al_equal(hn, "string-downcase"):
        if (al_num_eq(n, 1) and stringp(head(args))):
            ln = al_len(head(args))
            f1 = al_wrap((fuel - al_wrap((1 + (ln >> 4)))))
            m1 = al_wrap((mem - al_wrap((ln + 32))))
            if ((f1 <= 0) or (m1 <= 0)):
                return None
            else:
                return [True, string_downcase(head(args)), f1, m1]
        else:
            return None
    elif (al_equal(hn, "cat") or al_equal(hn, "string-append")):
        return xa_fev_safe_cat(args, 0, None, fuel, mem)
    elif (al_equal(hn, "len") or al_equal(hn, "length") or al_equal(hn, "string-length")):
        if al_num_eq(n, 1):
            a = head(args)
            if stringp(a):
                return [True, al_len(a), fuel, mem]
            elif ((not al_equal(hn, "string-length")) and vecp(a) and (not al_truthy(xa_fev_clo_p(a)))):
                return [True, al_len(a), fuel, mem]
            elif ((not al_equal(hn, "string-length")) and ((a is None) or pairp(a))):
                pl = xa_fev_plen_lim(a, 0, fuel)
                if (pl >= 0):
                    return [True, pl, al_wrap((fuel - al_wrap((pl + 1)))), mem]
                else:
                    return None
            else:
                return None
        else:
            return None
    elif (al_equal(hn, "sub") or al_equal(hn, "substring")):
        if (al_num_eq(n, 3) and
            stringp(head(args)) and
            al_truthy(xa_fev_fixp(nth(1, args))) and
            al_truthy(xa_fev_fixp(nth(2, args)))):
            s = head(args)
            i = nth(1, args)
            j = nth(2, args)
            if ((i >= 0) and (i <= j) and (j <= al_len(s))):
                m1 = al_wrap((mem - al_wrap((al_wrap((j - i)) + 32))))
                if (m1 <= 0):
                    return None
                else:
                    return [True, al_sub(s, i, j), fuel, m1]
            else:
                return None
        else:
            return None
    elif al_equal(hn, "string-find"):
        if (al_num_eq(n, 3) and
            stringp(head(args)) and
            stringp(nth(1, args)) and
            al_truthy(xa_fev_fixp(nth(2, args)))):
            s = head(args)
            i = nth(2, args)
            if ((i >= 0) and (i <= al_len(s))):
                return [True, string_find(s, nth(1, args), i), fuel, mem]
            else:
                return None
        else:
            return None
    elif al_equal(hn, "string-eq-at"):
        if (al_num_eq(n, 3) and
            stringp(head(args)) and
            al_truthy(xa_fev_fixp(nth(1, args))) and
            stringp(nth(2, args)) and
            (nth(1, args) >= 0)):
            return [True, string_eq_at(head(args), nth(1, args), nth(2, args)), fuel, mem]
        else:
            return None
    elif (al_equal(hn, "char-code-at") or al_equal(hn, "byte") or al_equal(hn, "at")):
        if (al_num_eq(n, 2) and al_truthy(xa_fev_fixp(nth(1, args)))):
            a = head(args)
            i = nth(1, args)
            if (stringp(a) and (i >= 0) and (i < al_len(a))):
                return [True, al_at(a, i), fuel, mem]
            elif (al_equal(hn, "at") and
                vecp(a) and
                (not al_truthy(xa_fev_clo_p(a))) and
                (i >= 0) and
                (i < al_len(a))):
                return [True, al_vec_ref(a, i), fuel, mem]
            elif (al_equal(hn, "at") and pairp(a)):
                return xa_fev_safe_nth(i, a, fuel, mem)
            else:
                return None
        else:
            return None
    elif al_equal(hn, "format-sexp"):
        if al_num_eq(n, 1):
            cap = (fuel if (fuel < 8192) else 8192)
            rem = xa_fev_tree_ok([head(args)], cap)
            if (rem < 0):
                return None
            else:
                fs = format_sexp(head(args))
                m1 = al_wrap((mem - al_wrap((al_len(fs) + 32))))
                if (m1 <= 0):
                    return None
                else:
                    return [True, fs, al_wrap((fuel - al_wrap((cap - rem)))), m1]
        else:
            return None
    else:
        return xa_fev_bi_num(hn, args, fuel, mem)

# Fast symbol-keyed dispatch for hot pure builtins in `xa-fev-apply-call`, falling back to string-keyed `xa-fev-apply-bi`.
def xa_fev_apply_bi_sym(hd, args, fuel, mem):
    if ((fuel <= 1) or (mem <= 0)):
        return None
    elif (al_eq(hd, sym("cons")) or al_eq(hd, sym("__xa_b_cons"))):
        if (pairp(args) and pairp(tail(args)) and (tail(tail(args)) is None) and (mem > 32)):
            return [True, cons(head(args), head(tail(args))), al_wrap((fuel - 3)), al_wrap((mem - 32))]
        else:
            return None
    elif al_eq(hd, sym("car")):
        if (pairp(args) and (tail(args) is None) and pairp(head(args))):
            return [True, head(head(args)), al_wrap((fuel - 2)), mem]
        else:
            return None
    elif al_eq(hd, sym("cdr")):
        if (pairp(args) and (tail(args) is None) and pairp(head(args))):
            return [True, tail(head(args)), al_wrap((fuel - 2)), mem]
        else:
            return None
    elif (al_eq(hd, sym("null")) or al_eq(hd, sym("not"))):
        if (pairp(args) and (tail(args) is None)):
            return [True, al_bool((head(args) is None)), al_wrap((fuel - 2)), mem]
        else:
            return None
    elif al_eq(hd, sym("byte")):
        if (pairp(args) and
            pairp(tail(args)) and
            (tail(tail(args)) is None) and
            stringp(head(args)) and
            al_truthy(xa_fev_fixp(head(tail(args))))):
            s = head(args)
            i = head(tail(args))
            if ((i >= 0) and (i < al_len(s))):
                return [True, al_at(s, i), al_wrap((fuel - 3)), mem]
            else:
                return None
        else:
            return None
    elif (al_eq(hd, sym("=")) or al_eq(hd, sym("fx="))):
        if (pairp(args) and
            pairp(tail(args)) and
            (tail(tail(args)) is None) and
            al_truthy(xa_fev_fixp(head(args))) and
            al_truthy(xa_fev_fixp(head(tail(args))))):
            return [True, al_bool(al_num_eq(head(args), head(tail(args)))), al_wrap((fuel - 3)), mem]
        else:
            return None
    elif (al_eq(hd, sym("<")) or al_eq(hd, sym("fx<"))):
        if (pairp(args) and
            pairp(tail(args)) and
            (tail(tail(args)) is None) and
            al_truthy(xa_fev_fixp(head(args))) and
            al_truthy(xa_fev_fixp(head(tail(args))))):
            return [True, al_bool((head(args) < head(tail(args)))), al_wrap((fuel - 3)), mem]
        else:
            return None
    elif (al_eq(hd, sym(">=")) or al_eq(hd, sym("fx>="))):
        if (pairp(args) and
            pairp(tail(args)) and
            (tail(tail(args)) is None) and
            al_truthy(xa_fev_fixp(head(args))) and
            al_truthy(xa_fev_fixp(head(tail(args))))):
            return [True, al_bool((head(args) >= head(tail(args)))), al_wrap((fuel - 3)), mem]
        else:
            return None
    elif (al_eq(hd, sym("<=")) or al_eq(hd, sym("fx<="))):
        if (pairp(args) and
            pairp(tail(args)) and
            (tail(tail(args)) is None) and
            al_truthy(xa_fev_fixp(head(args))) and
            al_truthy(xa_fev_fixp(head(tail(args))))):
            return [True, al_bool((head(args) <= head(tail(args)))), al_wrap((fuel - 3)), mem]
        else:
            return None
    elif (al_eq(hd, sym("+")) or al_eq(hd, sym("fx+"))):
        if (pairp(args) and
            pairp(tail(args)) and
            (tail(tail(args)) is None) and
            al_truthy(xa_fev_fixp(head(args))) and
            al_truthy(xa_fev_fixp(head(tail(args))))):
            r = (head(args) + head(tail(args)))
            if al_truthy(xa_fixnum_fits(r)):
                return [True, r, al_wrap((fuel - 3)), mem]
            else:
                return None
        else:
            return xa_fev_apply_bi(str(hd), args, fuel, mem)
    elif (al_eq(hd, sym("-")) or al_eq(hd, sym("fx-"))):
        if (pairp(args) and
            pairp(tail(args)) and
            (tail(tail(args)) is None) and
            al_truthy(xa_fev_fixp(head(args))) and
            al_truthy(xa_fev_fixp(head(tail(args))))):
            r = (head(args) - head(tail(args)))
            if al_truthy(xa_fixnum_fits(r)):
                return [True, r, al_wrap((fuel - 3)), mem]
            else:
                return None
        else:
            return None
    elif al_eq(hd, sym("bytes-byte")):
        if (pairp(args) and
            (tail(args) is None) and
            al_truthy(xa_fev_fixp(head(args))) and
            (head(args) >= 0) and
            (head(args) <= 255) and
            (mem > 32)):
            return [True, bytes_byte(head(args)), al_wrap((fuel - 2)), al_wrap((mem - 32))]
        else:
            return None
    else:
        return xa_fev_apply_bi(str(hd), args, fuel, mem)

# Apply a pure builtin `hn` to evaluated argument list `args` charging fuel & allocation bytes; returns
# `(list t val rem-fuel rem-mem)` or `nil` to fall back cleanly to the sandbox JIT.
def xa_fev_apply_bi(hn0, args, fuel, mem):
    hn = (
        al_sub(hn0, 7, al_len(hn0))
        if ((al_len(hn0) > 7) and al_truthy(string_eq_at(hn0, 0, "__xa_b_")))
        else hn0
    )
    n = xa_fev_plen_lim(args, 0, fuel)
    if (n < 0):
        return None
    else:
        f1 = al_wrap((fuel - al_wrap((n + 1))))
        if ((f1 <= 0) or (mem <= 0)):
            return None
        elif al_equal(hn, "cons"):
            if (al_num_eq(n, 2) and (mem > 32)):
                return [True, cons(head(args), nth(1, args)), f1, al_wrap((mem - 32))]
            else:
                return None
        elif al_equal(hn, "car"):
            if (al_num_eq(n, 1) and pairp(head(args))):
                return [True, head(head(args)), f1, mem]
            else:
                return None
        elif al_equal(hn, "cdr"):
            if (al_num_eq(n, 1) and pairp(head(args))):
                return [True, tail(head(args)), f1, mem]
            else:
                return None
        elif al_equal(hn, "caar"):
            if (al_num_eq(n, 1) and pairp(head(args)) and pairp(head(head(args)))):
                return [True, head(head(head(args))), f1, mem]
            else:
                return None
        elif al_equal(hn, "cadr"):
            if (al_num_eq(n, 1) and pairp(head(args)) and pairp(tail(head(args)))):
                return [True, head(tail(head(args))), f1, mem]
            else:
                return None
        elif al_equal(hn, "cdar"):
            if (al_num_eq(n, 1) and pairp(head(args)) and pairp(head(head(args)))):
                return [True, tail(head(head(args))), f1, mem]
            else:
                return None
        elif al_equal(hn, "cddr"):
            if (al_num_eq(n, 1) and pairp(head(args)) and pairp(tail(head(args)))):
                return [True, tail(tail(head(args))), f1, mem]
            else:
                return None
        elif al_equal(hn, "list"):
            m1 = al_wrap((mem - al_wrap((n * 32))))
            if (m1 <= 0):
                return None
            else:
                return [True, args, f1, m1]
        elif al_equal(hn, "append"):
            return xa_fev_safe_append_loop(args, None, f1, mem)
        elif al_equal(hn, "reverse"):
            if al_num_eq(n, 1):
                pl = xa_fev_plen_lim(head(args), 0, f1)
                if (pl < 0):
                    return None
                else:
                    m1 = al_wrap((mem - al_wrap((pl * 32))))
                    if (m1 <= 0):
                        return None
                    else:
                        return [True, reverse(head(args)), al_wrap((f1 - al_wrap((pl + 1)))), m1]
            else:
                return None
        elif al_equal(hn, "nth"):
            if (al_num_eq(n, 2) and al_truthy(xa_fev_fixp(head(args)))):
                return xa_fev_safe_nth(head(args), nth(1, args), f1, mem)
            else:
                return None
        elif (al_equal(hn, "null") or al_equal(hn, "not")):
            if al_num_eq(n, 1):
                return [True, al_bool((head(args) is None)), f1, mem]
            else:
                return None
        elif al_equal(hn, "pairp"):
            if al_num_eq(n, 1):
                return [True, pairp(head(args)), f1, mem]
            else:
                return None
        elif al_equal(hn, "symbolp"):
            if al_num_eq(n, 1):
                return [True, symbolp(head(args)), f1, mem]
            else:
                return None
        elif al_equal(hn, "stringp"):
            if al_num_eq(n, 1):
                return [True, stringp(head(args)), f1, mem]
            else:
                return None
        elif al_equal(hn, "numberp"):
            if al_num_eq(n, 1):
                return [True, numberp(head(args)), f1, mem]
            else:
                return None
        elif al_equal(hn, "f64p"):
            if al_num_eq(n, 1):
                return [True, f64p(head(args)), f1, mem]
            else:
                return None
        elif al_equal(hn, "vecp"):
            if (al_num_eq(n, 1) and (not al_truthy(xa_fev_clo_p(head(args))))):
                return [True, vecp(head(args)), f1, mem]
            else:
                return None
        elif al_equal(hn, "eq"):
            if al_num_eq(n, 2):
                a = head(args)
                b = nth(1, args)
                if (al_truthy(xa_fev_clo_p(a)) or al_truthy(xa_fev_clo_p(b))):
                    return None
                elif al_eq(a, b):
                    return [True, True, f1, mem]
                elif ((stringp(a) and stringp(b)) or
                    (f64p(a) and f64p(b)) or
                    (numberp(a) and
                        numberp(b) and
                        (not al_truthy(xa_fev_fixp(a))) and
                        (not al_truthy(xa_fev_fixp(b))))):
                    return None
                else:
                    return [True, None, f1, mem]
            else:
                return None
        elif al_equal(hn, "equal"):
            if (al_num_eq(n, 2) and
                (not al_truthy(xa_fev_clo_p(head(args)))) and
                (not al_truthy(xa_fev_clo_p(nth(1, args))))):
                r = xa_fev_safe_equal([cons(head(args), nth(1, args))], f1)
                if (r is None):
                    return None
                else:
                    return [True, nth(1, r), nth(2, r), mem]
            else:
                return None
        elif al_equal(hn, "member"):
            if al_num_eq(n, 2):
                r = xa_fev_safe_member(head(args), nth(1, args), f1)
                if (r is None):
                    return None
                else:
                    return [True, nth(1, r), nth(2, r), mem]
            else:
                return None
        elif al_equal(hn, "assoc"):
            if al_num_eq(n, 2):
                return xa_fev_safe_assoc(head(args), nth(1, args), f1, mem)
            else:
                return None
        elif al_equal(hn, "__xam_mg"):
            if (al_num_eq(n, 2) and
                numberp(head(args)) and
                (not f64p(head(args))) and
                stringp(nth(1, args)) and
                (al_len(nth(1, args)) <= 1024)):
                res = string_to_symbol(("__mg_" + (str(head(args)) + ("_" + nth(1, args)))))
                m1 = al_wrap((mem - 64))
                if (m1 <= 0):
                    return None
                else:
                    return [True, res, f1, m1]
            else:
                return None
        elif al_equal(hn, "__xam_spl"):
            if al_num_eq(n, 1):
                pl = xa_fev_plen_lim(head(args), 0, f1)
                if (pl >= 0):
                    return [True, head(args), al_wrap((f1 - al_wrap((pl + 1)))), mem]
                else:
                    return None
            else:
                return None
        elif al_equal(hn, "xa-std-proper-list-p"):
            if al_num_eq(n, 1):
                pl = xa_fev_plen_lim(head(args), 0, f1)
                if (pl >= 0):
                    return [True, True, al_wrap((f1 - al_wrap((pl + 1)))), mem]
                elif al_num_eq(pl, -1):
                    return [True, None, f1, mem]
                else:
                    return None
            else:
                return None
        elif al_equal(hn, "__xam_len"):
            if (al_num_eq(n, 2) and al_truthy(xa_fev_fixp(nth(1, args)))):
                pl = xa_fev_plen_lim(head(args), 0, f1)
                if (pl >= 0):
                    return [True, al_wrap((nth(1, args) + pl)), al_wrap((f1 - al_wrap((pl + 1)))), mem]
                elif al_num_eq(pl, -1):
                    return [True, -1, f1, mem]
                else:
                    return None
            else:
                return None
        elif al_equal(hn, "__xam_drop"):
            if (al_num_eq(n, 2) and
                al_truthy(xa_fev_fixp(head(args))) and
                (head(args) >= 0) and
                (head(args) < f1)):
                return [True, xa_fev_drop(head(args), nth(1, args)), al_wrap((f1 - head(args))), mem]
            else:
                return None
        elif al_equal(hn, "error"):
            return None
        else:
            return xa_fev_bi_str(hn, args, n, f1, mem)

# Add `__mg_<id>_*` symbol `x` to `am` when valid (generic `>=` handles bignum ids safely).
# local
def xa_umac_fw_mg_add(x, am):
    if symbolp(x):
        s = string_downcase(str(x))
        if ((al_len(s) >= 7) and
            al_truthy(string_eq_at(s, 0, "__mg_")) and
            (xa_umac_parse_mg_id_loop(s, 5, al_len(s), 0) >= 0)):
            return map_put(am, s, True)
        else:
            return am
    else:
        return am

# Collect all `__mg_<id>_*` symbols across AST worklist into map `am`.
def xa_umac_fw_mgc(x, rem, am):
    if pairp(x):
        a = head(x)
        if (pairp(a) or vecp(a)):
            return xa_umac_fw_mgc(a, cons(tail(x), rem), am)
        else:
            return xa_umac_fw_mgc(tail(x), rem, xa_umac_fw_mg_add(a, am))
    elif vecp(x):
        r2 = xa_umac_push_vec(x, 0, al_len(x), rem)
        if (r2 is None):
            return am
        else:
            return xa_umac_fw_mgc(head(r2), tail(r2), am)
    elif (rem is None):
        return xa_umac_fw_mg_add(x, am)
    else:
        return xa_umac_fw_mgc(head(rem), tail(rem), xa_umac_fw_mg_add(x, am))

# Budget-charged check whether `s` is derived from a gensym prefix in `am` (`__mg_<id>_<pfx><non-alnum>...`);
# returns `(cons matched-bool rem-bud)` or `nil` when `bud` is exhausted (sealing O(N^2) long-symbol CPU DoS).
# local
def xa_umac_fw_derived_bud(s, am, i, n, bud):
    if (bud <= 0):
        return None
    elif (i >= n):
        return cons(None, bud)
    elif al_truthy((
        lambda c:
            al_bool((not (((c >= 48) and (c <= 57)) or ((c >= 97) and (c <= 122)) or ((c >= 65) and (c <= 90)))))
    )(al_at(s, i))):
        b1 = al_wrap((bud - al_wrap((i + 1))))
        if (b1 <= 0):
            return None
        elif (al_sub(s, 0, i) in am):
            return cons(True, b1)
        else:
            return xa_umac_fw_derived_bud(s, am, al_wrap((i + 1)), n, b1)
    else:
        return xa_umac_fw_derived_bud(s, am, al_wrap((i + 1)), n, al_wrap((bud - 1)))

# True when `sh` is one of the allowed `__xa_b_<builtin>` alias heads in macro output.
# local
def xa_umac_fw_ok_bi_p(sh):
    return (
        (
            (
                lambda bn:
                    (
                        al_bool((string_find(bn, "|", 0) < 0)) and
                        al_bool((string_find(
                            "|error|xa-try|read-file|mmap-file|write-file|append-file|bytes-write-file|sys-exec|proc-spawn|proc-write|proc-read-line|proc-wait|print|print-err|write-stdout|read-line|cli-args|sys-argv|sys-time-ns|sys-wall-seconds|sys-stat|sys-readdir|sys-lstat|sys-readlink|sys-getcwd|sys-mkdir|sys-rename|sys-unlink|make-pid|node-listen|node-connect|unix-listen|unix-accept|unix-connect|unix-read-line|unix-read-line-bounded|unix-write|unix-write-bounded|unix-close|shm-ring-attach|shm-ring-call|shm-ring-close|spawn|self|send|recv|recv-timeout|monitor|pmap|xa-write-elf-raw|xa-jit-call|xa-jit-sandbox|xa-jit-sandbox-stats|xa-jit-sandbox-isolated|",
                            ("|" + (bn + "|")),
                            0
                        ) >= 0))
                    )
            )(al_sub(sh, 7, al_len(sh)))
            if al_truthy(string_eq_at(sh, 0, "__xa_b_"))
            else None
        )
        if (al_len(sh) > 7)
        else None
    )

# Check whether lowercase symbol `target` appears anywhere in bounded AST worklist `stk`.
# local
def xa_umac_fw_sym_in_p(stk, target):
    if (stk is None):
        return None
    else:
        x = head(stk)
        rem = tail(stk)
        if symbolp(x):
            if al_equal(string_downcase(str(x)), target):
                return True
            else:
                return xa_umac_fw_sym_in_p(rem, target)
        elif pairp(x):
            return xa_umac_fw_sym_in_p(cons(head(x), cons(tail(x), rem)), target)
        elif vecp(x):
            return xa_umac_fw_sym_in_p(xa_umac_push_vec(x, 0, al_len(x), rem), target)
        else:
            return xa_umac_fw_sym_in_p(rem, target)

# Bounded check that macro input `args` stays within `rem-nodes` (16,384) and nesting `max-d` (256), matching
# sandbox pre-checks so oversized inputs fall back immediately to the real OS sandbox.
def xa_umac_fw_arg_ok_p(stk, rem_n, max_d):
    if (rem_n <= 0):
        return None
    elif (stk is None):
        return True
    else:
        it = head(stk)
        x = head(it)
        d = tail(it)
        rem = tail(stk)
        if (d > max_d):
            return None
        elif pairp(x):
            return xa_umac_fw_arg_ok_p(cons(cons(head(x), al_wrap((d + 1))), cons(cons(tail(x), d), rem)), al_wrap((rem_n - 1)), max_d)
        elif vecp(x):
            return None
        elif (symbolp(x) and (al_len(str(x)) > 4096)):
            return None
        elif (stringp(x) and (al_len(x) > 4096)):
            return None
        else:
            return xa_umac_fw_arg_ok_p(rem, al_wrap((rem_n - 1)), max_d)

# Compiled host mirror of `__xam_chk_out_l`: validates hygiene, privacy, gensyms (bignum-safe and budget-charged),
# serializability, tree node budget `bud`, and nesting depth `<= 256`; returns `(cons gm rem-bud)` or `nil` on fallback.
def xa_umac_fchk_out_l(stk, args, mid, am, hn, ctx, gm, bud):
    if (bud <= 0):
        return None
    elif (stk is None):
        return cons(gm, bud)
    else:
        it = head(stk)
        x = head(it)
        d = tail(it)
        rem = tail(stk)
        b1 = al_wrap((bud - 1))
        if (d > 256):
            return None
        elif symbolp(x):
            s = string_downcase(str(x))
            sn = al_len(s)
            if (sn > 4096):
                return None
            elif ((sn >= 5) and
                (al_truthy(string_eq_at(s, 0, "__xa_")) or
                    ((sn >= 6) and al_truthy(string_eq_at(s, 0, "__xam_"))))):
                return None
            elif al_truthy((
                lambda pm:
                    (
                        al_bool((not (pm is None))) and
                        (
                            al_bool((not al_equal(pm, (al_at(ctx, 3)).get(hn)))) and
                            al_bool((xa_umac_fw_sym_in_p([args], s) is None))
                        )
                    )
            )((al_at(ctx, 2)).get(s))):
                return None
            elif ((sn >= 7) and al_truthy(string_eq_at(s, 0, "__mg_"))):
                id = xa_umac_parse_mg_id_loop(s, 5, sn, 0)
                if (id < 0):
                    return xa_umac_fchk_out_l(rem, args, mid, am, hn, ctx, gm, b1)
                elif al_equal(id, mid):
                    return xa_umac_fchk_out_l(rem, args, mid, am, hn, ctx, map_put(gm, s, mid), b1)
                else:
                    am2 = (
                        xa_obj_x64_str_set((al_at(ctx, 4)).get(hn), xa_umac_fw_mgc(args, None, {}))
                        if numberp(am)
                        else am
                    )
                    if (s in am2):
                        return xa_umac_fchk_out_l(rem, args, mid, am2, hn, ctx, gm, b1)
                    else:
                        dr = xa_umac_fw_derived_bud(s, am2, 7, sn, al_wrap((b1 - sn)))
                        if ((not (dr is None)) and
                            al_truthy(head(dr)) and
                            al_truthy((lambda ow: (al_bool((ow is None)) or al_equal(ow, mid)))(gm.get(s)))):
                            return xa_umac_fchk_out_l(rem, args, mid, am2, hn, ctx, map_put(gm, s, mid), tail(dr))
                        else:
                            return None
            else:
                return xa_umac_fchk_out_l(rem, args, mid, am, hn, ctx, gm, b1)
        elif pairp(x):
            if (symbolp(head(x)) and
                al_truthy((
                    lambda sh:
                        (True if al_equal(sh, "__xa_vec_lit") else xa_umac_fw_ok_bi_p(sh))
                )(string_downcase(str(head(x)))))):
                return xa_umac_fchk_out_l(cons(cons(tail(x), al_wrap((d + 1))), rem), args, mid, am, hn, ctx, gm, b1)
            else:
                return xa_umac_fchk_out_l(cons(cons(head(x), al_wrap((d + 1))), cons(cons(tail(x), d), rem)), args, mid, am, hn, ctx, gm, b1)
        elif vecp(x):
            return None
        elif ((x is None) or numberp(x) or f64p(x) or stringp(x)):
            return xa_umac_fchk_out_l(rem, args, mid, am, hn, ctx, gm, b1)
        else:
            return None

# True when symbol string `s` (length `n`) spells `module`, `import`, `newtype`, or `<alias>/newtype` (case-insensitive).
# local
def xa_umac_decl_cand_p(s, n: int) -> bool:
    if al_num_eq(n, 6):
        c0 = al_at(s, 0)
        c1 = al_at(s, 1)
        if ((al_num_eq(c0, 109) or al_num_eq(c0, 77)) and (al_num_eq(c1, 111) or al_num_eq(c1, 79))):
            return al_equal(string_downcase(s), "module")
        elif ((al_num_eq(c0, 105) or al_num_eq(c0, 73)) and (al_num_eq(c1, 109) or al_num_eq(c1, 77))):
            return al_equal(string_downcase(s), "import")
        else:
            return None
    elif al_num_eq(n, 7):
        c0 = al_at(s, 0)
        c1 = al_at(s, 1)
        return (
            (al_bool(al_num_eq(c0, 110)) or al_bool(al_num_eq(c0, 78))) and
            (
                (al_bool(al_num_eq(c1, 101)) or al_bool(al_num_eq(c1, 69))) and
                al_equal(string_downcase(s), "newtype")
            )
        )
    elif ((n > 8) and al_num_eq(al_at(s, al_wrap((n - 8))), 47)):
        c1 = al_at(s, al_wrap((n - 7)))
        c2 = al_at(s, al_wrap((n - 6)))
        return (
            (
                string_eq_at(string_downcase(s), al_wrap((n - 8)), "/newtype")
                if (al_num_eq(c2, 101) or al_num_eq(c2, 69))
                else None
            )
            if (al_num_eq(c1, 110) or al_num_eq(c1, 78))
            else None
        )
    else:
        return None

# Inspect symbol `x` and update fused prescan flags (bit 2: `__*`, bit 32: `__mg_*`).
# local
def xa_umac_ps_sym(x, fl: int) -> int:
    s = str(x)
    n = al_len(s)
    if ((n >= 2) and al_num_eq(al_at(s, 0), 95) and al_num_eq(al_at(s, 1), 95)):
        fl1 = (fl | 2)
        if ((n >= 7) and
            al_num_eq(al_at(s, 4), 95) and
            al_truthy((
                lambda c2, c3:
                    (
                        (al_bool(al_num_eq(c2, 109)) or al_bool(al_num_eq(c2, 77))) and
                        (al_bool(al_num_eq(c3, 103)) or al_bool(al_num_eq(c3, 71)))
                    )
            )(al_at(s, 2), al_at(s, 3)))):
            return (fl1 | 32)
        else:
            return fl1
    else:
        return fl

# Fast zero-alloc cdr-spine prescan inside a single form body (below declaration level), updating `fl`
# (bit 1: vecp or f64p, bit 2: `__*`, bit 4: nested decl head, bit 32: `__mg_*`). Over-approximates across `quote`
# heads so `case`/`match`/`let` clauses headed by `quote` never bypass `xa-nt-desugar-forms` or `xa-mod-chk-nested-modimp`.
# local
def xa_umac_ps_walk(x, is_hd, stk, fl: int) -> int:
    if pairp(x):
        hd = head(x)
        tl = tail(x)
        if pairp(hd):
            hd0 = head(hd)
            fl1 = (
                (
                    lambda s:
                        (
                            lambda n:
                                (
                                    lambda fl0:
                                        ((fl0 | 4) if al_truthy(xa_umac_decl_cand_p(s, n)) else fl0)
                                )(xa_umac_ps_sym(hd0, fl))
                        )(al_len(s))
                )(str(hd0))
                if (symbolp(hd0) and (not (hd0 is None)))
                else fl
            )
            return xa_umac_ps_walk((tail(hd) if symbolp(hd0) else hd), al_bool((not symbolp(hd0))), (stk if (tl is None) else cons(cons(tl, None), stk)), fl1)
        elif (symbolp(hd) and (not (hd is None))):
            fl0 = xa_umac_ps_sym(hd, fl)
            fl1 = (
                (fl0 | 4)
                if (al_truthy(is_hd) and al_truthy(xa_umac_decl_cand_p(str(hd), al_len(str(hd)))))
                else fl0
            )
            return xa_umac_ps_walk(tl, None, stk, fl1)
        elif vecp(hd):
            return xa_umac_ps_walk(tl, None, xa_umac_push_vec_q(hd, 0, al_len(hd), stk), (fl | 1))
        elif f64p(hd):
            return xa_umac_ps_walk(tl, None, stk, (fl | 1))
        else:
            return xa_umac_ps_walk(tl, None, stk, fl)
    elif (symbolp(x) and (not (x is None))):
        fl1 = xa_umac_ps_sym(x, fl)
        if (stk is None):
            return fl1
        else:
            it = head(stk)
            return xa_umac_ps_walk(head(it), tail(it), tail(stk), fl1)
    elif vecp(x):
        s1 = xa_umac_push_vec_q(x, 0, al_len(x), stk)
        fl1 = (fl | 1)
        if (s1 is None):
            return fl1
        else:
            it = head(s1)
            return xa_umac_ps_walk(head(it), tail(it), tail(s1), fl1)
    elif f64p(x):
        fl1 = (fl | 1)
        if (stk is None):
            return fl1
        else:
            it = head(stk)
            return xa_umac_ps_walk(head(it), tail(it), tail(stk), fl1)
    elif (stk is None):
        return fl
    else:
        it = head(stk)
        return xa_umac_ps_walk(head(it), tail(it), tail(stk), fl)

# Push elements of vector `v[i..n)` (`is-hd` true per element) onto prescan stack `stk`.
# local
def xa_umac_push_vec_q(v, i: int, n: int, stk):
    if (i >= n):
        return stk
    else:
        return xa_umac_push_vec_q(v, al_wrap((i + 1)), n, cons(cons(al_at(v, i), True), stk))

# Tail-recursive worker for `xa-umac-prescan-top` using explicit continuation stack `stk` for top-level `(module ...)` bodies.
# local
def xa_umac_prescan_top_stk(forms, in_mod, stk, fl: int) -> int:
    if (not pairp(forms)):
        fl1 = (fl if (forms is None) else xa_umac_ps_walk(forms, True, None, fl))
        if (stk is None):
            return fl1
        else:
            return xa_umac_prescan_top_stk(head(head(stk)), tail(head(stk)), tail(stk), fl1)
    else:
        f = head(forms)
        rem = tail(forms)
        if (pairp(f) and symbolp(head(f)) and (not (head(f) is None))):
            hd = head(f)
            s = str(hd)
            n = al_len(s)
            fl0 = xa_umac_ps_sym(hd, fl)
            if (al_num_eq(n, 6) and
                al_truthy((lambda c0: (al_bool(al_num_eq(c0, 109)) or al_bool(al_num_eq(c0, 77))))(al_at(s, 0))) and
                al_equal(string_downcase(s), "module")):
                fl1 = ((fl0 | 12) if al_truthy(in_mod) else (fl0 | 8))
                if ((not al_truthy(in_mod)) and pairp(tail(f))):
                    return xa_umac_prescan_top_stk(tail(tail(f)), True, cons(cons(rem, None), stk), xa_umac_ps_walk(head(tail(f)), True, None, fl1))
                else:
                    return xa_umac_prescan_top_stk(rem, in_mod, stk, xa_umac_ps_walk(tail(f), None, None, fl1))
            elif (al_num_eq(n, 6) and
                al_truthy((lambda c0: (al_bool(al_num_eq(c0, 105)) or al_bool(al_num_eq(c0, 73))))(al_at(s, 0))) and
                al_equal(string_downcase(s), "import")):
                return xa_umac_prescan_top_stk(rem, in_mod, stk, xa_umac_ps_walk(tail(f), None, None, (fl0 | 8)))
            elif al_truthy(xa_umac_decl_cand_p(s, n)):
                low = string_downcase(s)
                fl1 = ((fl0 | 16) if al_truthy(xa_nt_head_any_p(low)) else fl0)
                return xa_umac_prescan_top_stk(rem, in_mod, stk, xa_umac_ps_walk(tail(f), None, None, fl1))
            else:
                return xa_umac_prescan_top_stk(rem, in_mod, stk, xa_umac_ps_walk(tail(f), None, None, fl0))
        else:
            return xa_umac_prescan_top_stk(rem, in_mod, stk, xa_umac_ps_walk(f, True, None, fl))

# Scan one top-level or direct module-body form list `forms` for the fused `xa-expand-user-macros-pm` prescan:
# bit 1 `vecp`, bit 2 non-quoted `__*`, bit 4 nested decl, bit 8 top `module`/`import`, bit 16 top/mod `newtype`, bit 32 `__mg_*`.
def xa_umac_prescan_top(forms, in_mod, fl: int) -> int:
    return xa_umac_prescan_top_stk(forms, in_mod, None, fl)

# Fast post-expansion `xa-nt-desugar-forms` skipping `xa-nt-chk-nested` when no `newtype` candidate appears anywhere.
def xa_umac_nt_desugar_fast(forms):
    pf = xa_umac_prescan_top(forms, None, 0)
    if al_num_eq((pf & 20), 0):
        return forms
    else:
        return xa_nt_desugar_forms(forms)

# Build symbol-keyed `!map` `csym` from candidate map key list `ks` (lowercase symbol -> lowercase name string).
# !unique: acc: !map, -> !map
def xa_umac_cmap_syms(ks, acc: dict[Any, Any]) -> dict[Any, Any]:
    if (ks is None):
        return acc
    else:
        return xa_umac_cmap_syms(tail(ks), map_put(acc, string_to_symbol(head(ks)), head(ks)))

# Direct-spine candidate symbol collector caching lowercase non-candidate symbols as `0` in `!map` `csym`.
# local
# !unique: csym: !map
def xa_umac_syms_in_walk(forms, cmap, dups, x, stk, csym: dict[Any, Any], out):
    if pairp(x):
        hd = head(x)
        tl = tail(x)
        if pairp(hd):
            return xa_umac_syms_in_walk(forms, cmap, dups, hd, (stk if (tl is None) else cons(tl, stk)), csym, out)
        elif (symbolp(hd) and (not (hd is None))):
            r0 = csym.get(hd)
            if al_eq(r0, 0):
                if (not (tl is None)):
                    return xa_umac_syms_in_walk(forms, cmap, dups, tl, stk, csym, out)
                elif pairp(stk):
                    return xa_umac_syms_in_walk(forms, cmap, dups, head(stk), tail(stk), csym, out)
                else:
                    return xa_umac_syms_in_next(forms, cmap, dups, csym, out)
            elif (not (r0 is None)):
                o1 = cons(r0, out)
                if (not (tl is None)):
                    return xa_umac_syms_in_walk(forms, cmap, dups, tl, stk, csym, o1)
                elif pairp(stk):
                    return xa_umac_syms_in_walk(forms, cmap, dups, head(stk), tail(stk), csym, o1)
                else:
                    return xa_umac_syms_in_next(forms, cmap, dups, csym, o1)
            else:
                s = str(hd)
                up = xa_str_has_upper_p(s, 0, al_len(s))
                low = (string_downcase(s) if al_truthy(up) else s)
                hit = (xa_sb_has_p(low, cmap) if al_truthy(up) else None)
                o1 = (cons(low, out) if al_truthy(hit) else out)
                c1: dict[Any, Any] = map_put(csym, hd, (low if al_truthy(hit) else 0))  # !unique
                if (not (tl is None)):
                    return xa_umac_syms_in_walk(forms, cmap, dups, tl, stk, c1, o1)
                elif pairp(stk):
                    return xa_umac_syms_in_walk(forms, cmap, dups, head(stk), tail(stk), c1, o1)
                else:
                    return xa_umac_syms_in_next(forms, cmap, dups, c1, o1)
        elif vecp(hd):
            return xa_umac_syms_in_walk(forms, cmap, dups, (None if (tl is None) else tl), xa_umac_push_vec(hd, 0, al_len(hd), stk), csym, out)
        elif (not (tl is None)):
            return xa_umac_syms_in_walk(forms, cmap, dups, tl, stk, csym, out)
        elif pairp(stk):
            return xa_umac_syms_in_walk(forms, cmap, dups, head(stk), tail(stk), csym, out)
        else:
            return xa_umac_syms_in_next(forms, cmap, dups, csym, out)
    elif (symbolp(x) and (not (x is None))):
        r0 = csym.get(x)
        if al_eq(r0, 0):
            if pairp(stk):
                return xa_umac_syms_in_walk(forms, cmap, dups, head(stk), tail(stk), csym, out)
            else:
                return xa_umac_syms_in_next(forms, cmap, dups, csym, out)
        elif (not (r0 is None)):
            if pairp(stk):
                return xa_umac_syms_in_walk(forms, cmap, dups, head(stk), tail(stk), csym, cons(r0, out))
            else:
                return xa_umac_syms_in_next(forms, cmap, dups, csym, cons(r0, out))
        else:
            s = str(x)
            up = xa_str_has_upper_p(s, 0, al_len(s))
            low = (string_downcase(s) if al_truthy(up) else s)
            hit = (xa_sb_has_p(low, cmap) if al_truthy(up) else None)
            o1 = (cons(low, out) if al_truthy(hit) else out)
            c1: dict[Any, Any] = map_put(csym, x, (low if al_truthy(hit) else 0))  # !unique
            if pairp(stk):
                return xa_umac_syms_in_walk(forms, cmap, dups, head(stk), tail(stk), c1, o1)
            else:
                return xa_umac_syms_in_next(forms, cmap, dups, c1, o1)
    elif vecp(x):
        s1 = xa_umac_push_vec(x, 0, al_len(x), stk)
        if pairp(s1):
            return xa_umac_syms_in_walk(forms, cmap, dups, head(s1), tail(s1), csym, out)
        else:
            return xa_umac_syms_in_next(forms, cmap, dups, csym, out)
    elif pairp(stk):
        return xa_umac_syms_in_walk(forms, cmap, dups, head(stk), tail(stk), csym, out)
    else:
        return xa_umac_syms_in_next(forms, cmap, dups, csym, out)

# Advance fused non-candidate symbol scan to the next non-prunable top-level form.
# !unique: csym: !map
def xa_umac_syms_in_next(forms, cmap, dups, csym: dict[Any, Any], out):
    if (forms is None):
        return out
    else:
        f = head(forms)
        if al_truthy(xa_umac_is_prunable_cand_p(f, cmap, dups)):
            return xa_umac_syms_in_next(tail(forms), cmap, dups, csym, out)
        else:
            return xa_umac_syms_in_walk(tail(forms), cmap, dups, f, None, csym, out)

# Pure unsigned `(rem quot st)` for `rd / c` (`c > 1`, non-power-of-two) via Granlund-Montgomery `l.umulh`+shifts.
def xa_air_opt_loop_semit_udivrem(st, rd, c: int, fx):
    lp = xa_air_opt_ceil_log2_pair(c, 2, 1)
    l = head(lp)
    p_l = tail(lp)
    s = al_wrap((l - 1))
    p_s = al_div(p_l, 2)
    w64 = 18446744073709551616
    p64s = (w64 * p_s)
    r2 = (c - (p64s % c))
    nworst = ((w64 - 1) - (w64 % c))
    q = (
        (
            lambda t1:
                xa_air_opt_loop_semit(tail(t1), "lv_uq", "i64", "l.shr", [head(t1), [sym("imm-i"), s]], fx)
        )(xa_air_opt_loop_semit(
                st,
                "lv_um",
                "i64",
                "l.umulh",
                [rd, [sym("imm-i"), (al_div(p64s, c) + 1)]],
                fx
            ))
        if ((nworst * r2) < p64s)
        else (
            lambda m1:
                (
                    lambda t1:
                        (
                            lambda t2:
                                (
                                    lambda t3:
                                        (
                                            lambda t4:
                                                xa_air_opt_loop_semit(tail(t4), "lv_uq", "i64", "l.shr", [head(t4), [sym("imm-i"), s]], fx)
                                        )(xa_air_opt_loop_semit(tail(t3), "lv_ua", "i64", "l.add", [head(t1), head(t3)], fx))
                                )(xa_air_opt_loop_semit(tail(t2), "lv_uh", "i64", "l.shr", [head(t2), [sym("imm-i"), 1]], fx))
                        )(xa_air_opt_loop_semit(tail(t1), "lv_ud", "i64", "l.sub", [rd, head(t1)], fx))
                )(xa_air_opt_loop_semit(st, "lv_um", "i64", "l.umulh", [rd, [sym("imm-i"), m1]], fx))
        )((al_div((w64 * (p_l - c)), c) + 1))
    )
    qd = xa_air_opt_loop_semit(tail(q), "lv_qd", "i64", "l.mul", [head(q), [sym("imm-i"), c]], fx)
    rm = xa_air_opt_loop_semit(tail(qd), "lv_rm", "i64", "l.sub", [rd, head(qd)], fx)
    return [head(rm), head(q), tail(rm)]

# Collect secondary affine IVs `(j pname pval dj slow-rs)` among non-primary header params of `lp` in strict `O(P)`.
# local
def xa_air_opt_loop_sivs_loop(hps, j: int, pidx, largs, lp, fx, acc):
    if ((hps is None) or (largs is None)):
        return reverse(acc)
    else:
        p = head(hps)
        pn = nth(0, p)
        pty = nth(1, p)
        pval = al_equal(pty, "val")
        ok = (
            (
                True
                if al_equal(pty, "i64")
                else (xa_air_opt_licm_tag_p(nth(2, p), "fix") if al_truthy(pval) else None)
            )
            if (not al_num_eq(j, pidx))
            else None
        )
        u = (head(largs) if al_truthy(ok) else None)
        c1 = (xa_air_opt_loop_plain_step(u, pn, pval, fx) if al_truthy(ok) else None)
        c2 = (
            None
            if ((not al_truthy(ok)) or numberp(c1))
            else xa_air_opt_loop_down_plain_step(u, pn, pval, fx)
        )
        o1 = (
            None
            if ((not al_truthy(ok)) or (not al_truthy(pval)) or numberp(c1) or numberp(c2))
            else xa_air_opt_loop_ovf_step(u, lp, pn, fx)
        )
        o2 = (
            None
            if ((not al_truthy(ok)) or (not al_truthy(pval)) or numberp(c1) or numberp(c2) or pairp(o1))
            else xa_air_opt_loop_down_ovf_step(u, lp, pn, fx)
        )
        dj = (c1 if numberp(c1) else (c2 if numberp(c2) else (nth(0, o1) if pairp(o1) else (nth(0, o2) if pairp(o2) else None))))
        rs = (nth(1, o1) if pairp(o1) else (nth(1, o2) if pairp(o2) else None))
        return xa_air_opt_loop_sivs_loop(tail(hps), al_wrap((j + 1)), pidx, tail(largs), lp, fx, (cons([j, pn, pval, dj, rs], acc) if numberp(dj) else acc))

# Precompute secondary affine IVs of `lp` once per `(lp, iv)` (`O(P)`).
def xa_air_opt_loop_sivs_of(lp, iv, fx):
    hps = xa_air_blk_params(al_vec_ref(fx[0], lp[0]))
    return xa_air_opt_loop_sivs_loop(hps, 0, iv[0], lp[6], lp, fx, None)

# Try matching bounds/FFI index `i` over precomputed secondary IVs `sivs` (returns `(lin base sar)` or nil).
def xa_air_opt_loop_idx_siv_list(i, lp, sivs, fx):
    if (sivs is None):
        return None
    else:
        return xa_air_opt_loop_idx_siv_try(i, lp, sivs, fx)

# True when any non-header block of `lp` branches to a non-cold exit block outside `bset` (skip downward BCE on early-exit loops).
def xa_air_opt_loop_down_early_exit_p(bids, h, bset, fx):
    if (bids is None):
        return None
    elif al_num_eq(head(bids), h):
        return xa_air_opt_loop_down_early_exit_p(tail(bids), h, bset, fx)
    else:
        refs = xa_air_opt_loop_blk_refs(al_vec_ref(fx[0], head(bids)))
        if al_truthy(xa_air_opt_loop_succ_out_p(refs, bset, fx[1], fx[0])):
            return True
        else:
            return xa_air_opt_loop_down_early_exit_p(tail(bids), h, bset, fx)

# True when any `blk-ref` in `refs` targets a non-cold block outside `bset`.
# local
def xa_air_opt_loop_succ_out_p(refs, bset, blkidx, blocks):
    if (refs is None):
        return None
    elif al_truthy((
        lambda sid:
            (
                numberp(sid) and
                (
                    al_bool((not (sid in bset))) and
                    al_bool((not al_truthy(xa_air_opt_licm_tag_p(xa_air_blk_attrs(al_vec_ref(blocks, sid)), "cold"))))
                )
            )
    )(blkidx.get(nth(1, head(refs))))):
        return True
    else:
        return xa_air_opt_loop_succ_out_p(tail(refs), bset, blkidx, blocks)

# Try each candidate secondary IV `(j pn pval dj rs)` in `sivs` via `xa-air-opt-loop-idx-one`.
# local
def xa_air_opt_loop_idx_siv_try(i, lp, sivs, fx):
    if (sivs is None):
        return None
    else:
        sv = head(sivs)
        miv = [nth(0, sv), nth(1, sv), nth(2, sv)]
        r = xa_air_opt_loop_idx_one(i, lp, miv, fx)
        if (not (r is None)):
            return [
                nth(0, r),
                [sym("siv"), nth(1, sv), nth(1, r), nth(0, sv), nth(2, sv), nth(3, sv), nth(4, sv)],
                nth(2, r)
            ]
        else:
            return xa_air_opt_loop_idx_siv_try(i, lp, tail(sivs), fx)

# Endpoint lo/hi lookup supporting both primary (`'x`/`'u`) and secondary (`('siv pname base-ux ...)`) IV bases.
def xa_air_opt_loop_ep_lo(base, ep):
    if pairp(base):
        return al_vec_ref(ep[4].get(nth(1, base)), (0 if al_eq(nth(2, base), sym("x")) else 2))
    else:
        return al_vec_ref(ep, (0 if al_eq(base, sym("x")) else 2))

# Upper endpoint lookup paired with `xa-air-opt-loop-ep-lo`.
def xa_air_opt_loop_ep_hi(base, ep):
    if pairp(base):
        return al_vec_ref(ep[4].get(nth(1, base)), (1 if al_eq(nth(2, base), sym("x")) else 3))
    else:
        return al_vec_ref(ep, (1 if al_eq(base, sym("x")) else 3))

# Integer base-2 logarithm of a positive power of two `n`.
# local
def xa_air_opt_loop_log2(n: int, acc: int) -> int:
    if (n <= 1):
        return acc
    else:
        return xa_air_opt_loop_log2((n >> 1), al_wrap((acc + 1)))

# Collect unique secondary IV specs `('siv pname base-ux j pval dj rs)` referenced by bounds/FFI checks.
# local
def xa_air_opt_loop_siv_add(base, seen, acc):
    if (pairp(base) and (not (nth(1, base) in seen))):
        return cons(map_put(seen, nth(1, base), True), cons(base, acc))
    else:
        return cons(seen, acc)

# Walk bounds checks `cks` collecting referenced secondary IV specs.
# local
def xa_air_opt_loop_siv_cks(cks, seen, acc):
    if (cks is None):
        return cons(seen, acc)
    else:
        r = xa_air_opt_loop_siv_add(nth(1, nth(3, head(cks))), seen, acc)
        return xa_air_opt_loop_siv_cks(tail(cks), head(r), tail(r))

# Walk FFI checks `fcks` collecting referenced secondary IV specs.
# local
def xa_air_opt_loop_siv_fcks(fcks, seen, acc):
    if (fcks is None):
        return reverse(acc)
    else:
        fc = head(fcks)
        r = (
            xa_air_opt_loop_siv_add(nth(1, nth(0, nth(4, fc))), seen, acc)
            if al_eq(nth(0, fc), sym("sum"))
            else cons(seen, acc)
        )
        return xa_air_opt_loop_siv_fcks(tail(fcks), head(r), tail(r))

# Collect all unique secondary IVs referenced in `cks` and `fcks`.
def xa_air_opt_loop_siv_collect(cks, fcks):
    r = xa_air_opt_loop_siv_cks(cks, {}, None)
    return xa_air_opt_loop_siv_fcks(fcks, head(r), tail(r))

# Collect all overflow-slow block ids of secondary IVs referenced in `cks` and `fcks`.
def xa_air_opt_loop_siv_slow_rs(cks, fcks):
    return xa_air_opt_loop_siv_srs_loop(xa_air_opt_loop_siv_collect(cks, fcks), None)

# Worker of `xa-air-opt-loop-siv-slow-rs` over collected secondary IV records.
# local
def xa_air_opt_loop_siv_srs_loop(sivs, acc):
    if (sivs is None):
        return acc
    else:
        rs = nth(6, head(sivs))
        return xa_air_opt_loop_siv_srs_loop(tail(sivs), (acc if (rs is None) else append(rs, acc)))

# Emit overflow-checked endpoint `[ylo, yhi, ulo, uhi]` for each secondary IV in `sivs` given exact `tm1 = T - 1`.
def xa_air_opt_loop_siv_build(sivs, lp, dk, tm1, st, fx, sm):
    if (sivs is None):
        return cons(sm, st)
    else:
        sv = head(sivs)
        pn = nth(1, sv)
        j = nth(3, sv)
        pval = nth(4, sv)
        dj = nth(5, sv)
        rs = nth(6, sv)
        y0r = xa_air_opt_loop_b0_lp(lp, [j, pn, pval], dk, st[2], fx)
        st0 = [st[0], st[1], tail(y0r)]
        y0 = head(y0r)
        dl = xa_air_opt_loop_ovf("l.mul.ovf", tm1, [sym("imm-i"), dj], st0, fx)
        y1 = xa_air_opt_loop_ovf("l.add.ovf", y0, head(dl), tail(dl), fx)
        st1 = (
            tail(y1)
            if (rs is None)
            else tail(xa_air_opt_loop_ovf("l.add.ovf", head(y1), [sym("imm-i"), dj], tail(y1), fx))
        )
        ylo = (y0 if (dj > 0) else head(y1))
        yhi = (head(y1) if (dj > 0) else y0)
        if al_truthy(pval):
            ul = xa_air_opt_loop_semit(st1, "lv_sul", "i64", "l.sar", [ylo, [sym("imm-i"), 3]], fx)
            uh = xa_air_opt_loop_semit(tail(ul), "lv_suh", "i64", "l.sar", [yhi, [sym("imm-i"), 3]], fx)
            return xa_air_opt_loop_siv_build(tail(sivs), lp, dk, tm1, tail(uh), fx, map_put(sm, pn, [ylo, yhi, head(ul), head(uh)]))
        else:
            return xa_air_opt_loop_siv_build(tail(sivs), lp, dk, tm1, st1, fx, map_put(sm, pn, [ylo, yhi, ylo, yhi]))

# Build secondary-IV endpoint map for an upward loop (no-op with zero instructions when no secondary IV is used).
def xa_air_opt_loop_siv_eps_up(cks, fcks, lp, dk, b0, xhi, lm1, uq, c: int, p2, np2, st, fx):
    sivs = xa_air_opt_loop_siv_collect(cks, fcks)
    if (sivs is None):
        return cons({}, st)
    else:
        sp = xa_air_opt_loop_ovf("l.sub.ovf", xhi, b0, st, fx)
        tm1r = (sp if al_num_eq(c, 1) else (xa_air_opt_loop_semit(
            tail(sp),
            "lv_tm1",
            "i64",
            "l.shr",
            [head(sp), [sym("imm-i"), xa_air_opt_loop_log2(c, 0)]],
            fx
        ) if (al_truthy(p2) or al_num_eq(c, 8)) else (cons(uq, tail(xa_air_opt_loop_ovf("l.sub.ovf", lm1, b0, tail(sp), fx))) if (al_truthy(np2) and (not (uq is None)) and (not (lm1 is None))) else None)))
        if (tm1r is None):
            return None
        else:
            return xa_air_opt_loop_siv_build(sivs, lp, dk, head(tm1r), tail(tm1r), fx, {})

# Downward-counting loop BCE dispatch builder (`c < 0`, continue while `X > L` or `X >= L`, `step = c = -d`).
def xa_air_opt_loop_bce_down(cks, fcks, wf, lp, iv, fx, dk, b0, ml_op, ml_ms, mt: int):
    am = dk[2]
    pval = iv[2]
    d = al_wrap((0 - iv[5]))
    incl = iv[13]
    lv = xa_air_opt_loop_imm(ml_op)
    st_init = [None, None, ml_ms]
    l0 = (cons(ml_op, st_init) if (not al_truthy(incl)) else ((None if (lv <= -1152921504606846976) else cons([sym("imm-i"), al_wrap((lv - 1))], st_init)) if numberp(lv) else (xa_air_opt_loop_semit(st_init, "lv_dl", "i64", "l.sub", [ml_op, [sym("imm-i"), 1]], fx) if al_truthy(xa_air_opt_licm_var_p(ml_op)) else None)))
    if (l0 is None):
        return None
    else:
        tc = xa_air_opt_loop_semit(tail(l0), "lv_tc", "i64", "l.sub", [head(b0), head(l0)], fx)
        sm = xa_air_opt_loop_semit(
            tail(tc),
            "lv_sm",
            "b1",
            "l.lt",
            [head(tc), [sym("imm-i"), al_wrap((mt * d))]],
            fx
        )
        k = xa_list_len(tail(sm)[2][0])
        lck = (
            xa_air_opt_loop_ovf("l.sub.ovf", ml_op, [sym("imm-i"), 1], tail(sm), fx)
            if (al_truthy(incl) and (not numberp(lv)))
            else cons(head(l0), tail(sm))
        )
        lim = head(lck)
        limv = xa_air_opt_loop_imm(lim)
        s0 = xa_air_opt_loop_good("l.gt", head(b0), lim, tail(lck), fx)
        s1 = (
            (s0 if (limv >= al_wrap((-1152921504606846976 + d))) else None)
            if numberp(limv)
            else tail(xa_air_opt_loop_ovf("l.sub.ovf", lim, [sym("imm-i"), d], s0, fx))
        )
        lp1 = (None if (s1 is None) else (cons(ml_op, s1) if al_truthy(incl) else (cons([sym("imm-i"), al_wrap((limv + 1))], s1) if (numberp(limv) and (limv < 1152921504606846975)) else xa_air_opt_loop_ovf("l.add.ovf", lim, [sym("imm-i"), 1], s1, fx))))
        sp = (
            None
            if (lp1 is None)
            else xa_air_opt_loop_ovf("l.sub.ovf", head(b0), head(lp1), tail(lp1), fx)
        )
        lim_t0 = (al_bool(al_num_eq((lv % 8), 0)) if numberp(lv) else xa_air_opt_tag0_lim_p(iv[4], iv[12], fx))
        b0_t0 = (
            True
            if al_equal(head(b0), [sym("imm-i"), 0])
            else xa_air_opt_tags_has_p(xa_air_opt_licm_facts_of(iv[1], fx[2]), "fix")
        )
        t0_s8 = (
            (
                ((lim_t0 if al_truthy(b0_t0) else None) if (not al_truthy(incl)) else None)
                if al_num_eq(d, 8)
                else None
            )
            if al_truthy(pval)
            else None
        )
        p2 = (
            al_bool((not al_truthy(t0_s8))) and
            (al_bool((d > 1)) and al_bool(al_num_eq((d & al_wrap((d - 1))), 0)))
        )
        xr = (None if (sp is None) else ((
            lambda xl:
                (
                    lambda xd:
                        (
                            lambda tq:
                                [head(xl), head(tq), tail(tq)]
                        )(xa_air_opt_loop_semit(tail(xd), "lv_tm1", "i64", "l.shr", [head(xd), [sym("imm-i"), 3]], fx))
                )(xa_air_opt_loop_ovf("l.sub.ovf", head(b0), head(xl), tail(xl), fx))
        )((
                cons([sym("imm-i"), al_wrap((limv + 8))], tail(sp))
                if (numberp(limv) and (limv <= 1152921504606846967))
                else xa_air_opt_loop_ovf("l.add.ovf", lim, [sym("imm-i"), 8], tail(sp), fx)
            )) if al_truthy(t0_s8) else ([head(lp1), head(sp), tail(sp)] if al_num_eq(d, 1) else ((
            lambda rm:
                (
                    lambda xl:
                        (
                            lambda xd:
                                (
                                    lambda tq:
                                        [head(xl), head(tq), tail(tq)]
                                )(xa_air_opt_loop_semit(
                                        tail(xd),
                                        "lv_tm1",
                                        "i64",
                                        "l.shr",
                                        [head(xd), [sym("imm-i"), xa_air_opt_loop_log2(d, 0)]],
                                        fx
                                    ))
                        )(xa_air_opt_loop_semit(tail(xl), "lv_xd", "i64", "l.sub", [head(sp), head(rm)], fx))
                )(xa_air_opt_loop_ovf("l.add.ovf", head(lp1), head(rm), tail(rm), fx))
        )(xa_air_opt_loop_semit(
                tail(sp),
                "lv_rm",
                "i64",
                "l.and",
                [head(sp), [sym("imm-i"), al_wrap((d - 1))]],
                fx
            )) if al_truthy(p2) else (
            lambda qr:
                (
                    lambda xl:
                        [head(xl), nth(1, qr), tail(xl)]
                )(xa_air_opt_loop_ovf("l.add.ovf", head(lp1), nth(0, qr), nth(2, qr), fx))
        )(xa_air_opt_loop_semit_udivrem(tail(sp), head(sp), d, fx))))))
        xlo = (None if (xr is None) else nth(0, xr))
        tm1 = (None if (xr is None) else nth(1, xr))
        stx = (None if (xr is None) else nth(2, xr))
        ulo = (None if (xr is None) else (xa_air_opt_loop_semit(stx, "lv_ul", "i64", "l.sar", [xlo, [sym("imm-i"), 3]], fx) if al_truthy(pval) else cons(xlo, stx)))
        uhi = (None if (ulo is None) else (xa_air_opt_loop_semit(tail(ulo), "lv_uh", "i64", "l.sar", [head(b0), [sym("imm-i"), 3]], fx) if al_truthy(pval) else cons(head(b0), tail(ulo))))
        sivs = (None if (uhi is None) else xa_air_opt_loop_siv_collect(cks, fcks))
        sr = (None if (uhi is None) else (cons({}, tail(uhi)) if (sivs is None) else xa_air_opt_loop_siv_build(sivs, lp, dk, tm1, tail(uhi), fx, {})))
        ep = (None if (sr is None) else [xlo, head(b0), head(ulo), head(uhi), head(sr)])
        gs = (None if (ep is None) else xa_air_opt_loop_groups(cks, lp, fx, am, tail(sr)[2], None))
        st0 = (
            None
            if (gs is None)
            else xa_air_opt_loop_gconds(head(gs), ep, [tail(sr)[0], tail(sr)[1], tail(gs)], fx)
        )
        st1 = (None if (st0 is None) else xa_air_opt_loop_ffi_conds(fcks, lp, iv, fx, am, ep, st0, {}))
        st = (None if (st1 is None) else xa_air_opt_loop_nobad(st1, fx))
        wc = (None if (st is None) else (cons(st[0], st[2]) if (wf is None) else xa_air_opt_loop_wf_conds(wf, am, st[2], st[0], fx)))
        ok = (None if (wc is None) else xa_air_opt_loop_all(head(wc), tail(wc), fx))
        if (ok is None):
            return None
        else:
            return [head(ok), head(sm), k, tail(ok)]

# Build `(cons psyms pmap)` from parameter name strings `names` (`O(N)`).
# local
def xa_air_l_s1_build_pmap(names, psyms, pmap):
    if (names is None):
        return cons(reverse(psyms), pmap)
    else:
        s = string_to_symbol(head(names))
        return xa_air_l_s1_build_pmap(tail(names), cons(s, psyms), map_put(pmap, s, True))

# Push pair elements of `xs` paired with shadow map `sh` onto `stk` (`O(|xs|)`).
# local
def xa_air_l_s1_push_sh(xs, sh, stk):
    if (not pairp(xs)):
        return stk
    else:
        return xa_air_l_s1_push_sh(tail(xs), sh, (cons(cons(head(xs), sh), stk) if pairp(head(xs)) else stk))

# Push all pair expressions in `cond` clauses `cls` paired with `sh` onto `stk`.
# local
def xa_air_l_s1_push_cond(cls, sh, stk):
    if (not pairp(cls)):
        return stk
    else:
        return xa_air_l_s1_push_cond(tail(cls), sh, (xa_air_l_s1_push_sh(head(cls), sh, stk) if pairp(head(cls)) else stk))

# Add any parameter symbols from `pmap` bound by binder list/sym `syms` (`x` or `(x T)`) into `sh`.
# local
def xa_air_l_s1_add_sh(syms, pmap, sh):
    if (syms is None):
        return sh
    elif symbolp(syms):
        if (syms in pmap):
            return map_put(sh, syms, True)
        else:
            return sh
    elif (not pairp(syms)):
        return sh
    else:
        v = (head(head(syms)) if pairp(head(syms)) else head(syms))
        return xa_air_l_s1_add_sh(tail(syms), pmap, (map_put(sh, v, True) if (symbolp(v) and (not (v is None)) and (v in pmap)) else sh))

# Walk `let`/`let*` bindings `bnds`, pushing RHSs with `rsh` and accumulating shadowed params in `bsh`.
# local
def xa_air_l_s1_push_bnds(bnds, pmap, rsh, bsh, seq, stk):
    if (bnds is None):
        return cons(stk, bsh)
    elif (not pairp(bnds)):
        return sym("all")
    else:
        b = head(bnds)
        bv = (xa_mac_bnd_var(b) if pairp(b) else None)
        s1 = (xa_air_l_s1_push_sh(tail(b), rsh, stk) if (pairp(b) and pairp(tail(b))) else stk)
        b1 = (map_put(bsh, bv, True) if (symbolp(bv) and (not (bv is None)) and (bv in pmap)) else bsh)
        return xa_air_l_s1_push_bnds(tail(bnds), pmap, (b1 if al_truthy(seq) else rsh), b1, seq, s1)

# Check `(fsym args...)` against `psyms` under `sh`, marking varying params in `vmap` and pushing pair args.
# local
def xa_air_l_s1_call_args(as_, psyms, sh, vmap, stk):
    if ((as_ is None) and (psyms is None)):
        return cons(vmap, stk)
    elif ((as_ is None) or (psyms is None)):
        return sym("all")
    else:
        a = head(as_)
        ps = head(psyms)
        vm1 = (vmap if (al_eq(a, ps) and (not (ps in sh))) else map_put(vmap, ps, True))
        return xa_air_l_s1_call_args(tail(as_), tail(psyms), sh, vm1, (cons(cons(a, sh), stk) if pairp(a) else stk))

# Single-pass AST walk collecting all varying parameter symbols into a map (`'all` on improper/arity-mismatch forms).
# local
def xa_air_l_s1_var_walk(stk, fsym, psyms, pmap, vmap, seen):
    if (stk is None):
        if al_truthy(seen):
            return vmap
        else:
            return sym("all")
    else:
        it = head(stk)
        e = head(it)
        sh = tail(it)
        rem = tail(stk)
        if (not pairp(e)):
            return xa_air_l_s1_var_walk(rem, fsym, psyms, pmap, vmap, seen)
        elif (not al_truthy(xa_air_proper_list_p(e))):
            return sym("all")
        else:
            hd = head(e)
            as_ = tail(e)
            if al_eq(hd, sym("quote")):
                return xa_air_l_s1_var_walk(rem, fsym, psyms, pmap, vmap, seen)
            elif al_eq(hd, fsym):
                cr = xa_air_l_s1_call_args(as_, psyms, sh, vmap, rem)
                if al_eq(cr, sym("all")):
                    return sym("all")
                else:
                    return xa_air_l_s1_var_walk(tail(cr), fsym, psyms, pmap, head(cr), True)
            elif (al_eq(hd, sym("let")) or al_eq(hd, sym("let*"))):
                if (not pairp(as_)):
                    return xa_air_l_s1_var_walk(rem, fsym, psyms, pmap, vmap, seen)
                else:
                    br = xa_air_l_s1_push_bnds(head(as_), pmap, sh, sh, al_eq(hd, sym("let*")), rem)
                    if al_eq(br, sym("all")):
                        return sym("all")
                    else:
                        return xa_air_l_s1_var_walk(xa_air_l_s1_push_sh(tail(as_), tail(br), head(br)), fsym, psyms, pmap, vmap, seen)
            elif al_eq(hd, sym("lambda")):
                s1 = (
                    xa_air_l_s1_push_sh(tail(as_), xa_air_l_s1_add_sh(head(as_), pmap, sh), rem)
                    if pairp(as_)
                    else rem
                )
                return xa_air_l_s1_var_walk(s1, fsym, psyms, pmap, vmap, seen)
            elif al_eq(hd, sym("mv-let")):
                sh1 = (xa_air_l_s1_add_sh(head(as_), pmap, sh) if pairp(as_) else sh)
                s1 = (
                    cons(cons(head(tail(as_)), sh), rem)
                    if (pairp(as_) and pairp(tail(as_)) and pairp(head(tail(as_))))
                    else rem
                )
                s2 = (xa_air_l_s1_push_sh(tail(tail(as_)), sh1, s1) if (pairp(as_) and pairp(tail(as_))) else s1)
                return xa_air_l_s1_var_walk(s2, fsym, psyms, pmap, vmap, seen)
            elif al_eq(hd, sym("cond")):
                return xa_air_l_s1_var_walk(xa_air_l_s1_push_cond(as_, sh, rem), fsym, psyms, pmap, vmap, seen)
            else:
                return xa_air_l_s1_var_walk(xa_air_l_s1_push_sh(e, sh, rem), fsym, psyms, pmap, vmap, seen)

# True when any symbol in `vmap` occurs anywhere in the trees of worklist `stk` (`O(|stk|)` via `O(1)` lookup).
# local
def xa_air_l_s1_mentions_set_p(stk, vmap):
    if (stk is None):
        return None
    elif (symbolp(head(stk)) and (not (head(stk) is None)) and (head(stk) in vmap)):
        return True
    elif pairp(head(stk)):
        return xa_air_l_s1_mentions_set_p(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))), vmap)
    else:
        return xa_air_l_s1_mentions_set_p(tail(stk), vmap)

# Partition parameter guards `gs` into `(cons inv-gs var-gs)` in single-pass `O(AST + N + G)`.
def xa_air_l_s1_part_guards(fname, names, gs, core):
    pm = xa_air_l_s1_build_pmap(names, None, {})
    vr = xa_air_l_s1_var_walk([cons(core, {})], string_to_symbol(fname), head(pm), tail(pm), {}, None)
    vmap = (tail(pm) if al_eq(vr, sym("all")) else vr)
    if al_num_eq(al_len(vmap), 0):
        return cons(gs, None)
    else:
        return xa_air_l_s1_part_loop(gs, vmap, None, None)

# Worker of `xa-air-l-s1-part-guards` preserving guard order inside both partitions.
# local
def xa_air_l_s1_part_loop(gs, vmap, inv, var):
    if (gs is None):
        return cons(reverse(inv), reverse(var))
    elif al_truthy(xa_air_l_s1_mentions_set_p([head(gs)], vmap)):
        return xa_air_l_s1_part_loop(tail(gs), vmap, inv, cons(head(gs), var))
    else:
        return xa_air_l_s1_part_loop(tail(gs), vmap, cons(head(gs), inv), var)

