# [Alien pure view (python) | 72 fns, 0 structs | 8 effectful]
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
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Compile each AIR-L function through the x86-64 backend as the shipped build does (peephole, normalize), returning
# the reversed list of per-function instruction chunks.
def xa_air_lean_code_loop(funcs, fn_lbl_map, data_map, cmod, acc):
    if (funcs is None):
        return acc
    else:
        afn = head(funcs)
        res = xa_be_x64_compile_fn_opts(afn, fn_lbl_map, data_map, cmod, None, True)
        if al_truthy(xa_air_err_p(res)):
            raise RuntimeError(tail(res))
        else:
            payload = tail(res)
            new_cmod = nth(1, payload)
            opt = xa_peephole_for_mod(nth(0, payload), new_cmod)
            return xa_air_lean_code_loop(tail(funcs), fn_lbl_map, data_map, new_cmod, cons(xa_norm_insts(opt), acc))

# Concatenate reversed per-function chunks into one forward instruction stream.
def xa_air_lean_concat_rev(chunks, acc):
    if (chunks is None):
        return acc
    else:
        return xa_air_lean_concat_rev(tail(chunks), xa_append_fast(head(chunks), acc))

# Record every string operand of insts as a referenced name and every `(0 lbl)` as a defined label, returning
# `(refs . defs)` sets (non-label strings such as condition codes are harmless extra references).
def xa_air_lean_label_sets(insts, refs, defs):
    if (insts is None):
        return cons(refs, defs)
    else:
        ins = head(insts)
        if (al_num_eq(head(ins), 0) and stringp(nth(1, ins))):
            return xa_air_lean_label_sets(tail(insts), refs, xa_sb_put(nth(1, ins), True, defs))
        else:
            return xa_air_lean_label_sets(tail(insts), xa_air_lean_str_ops(tail(ins), refs), defs)

# Add the string operands of one instruction to the reference set.
def xa_air_lean_str_ops(ops, refs):
    if (ops is None):
        return refs
    elif stringp(head(ops)):
        return xa_air_lean_str_ops(tail(ops), xa_sb_put(head(ops), True, refs))
    else:
        return xa_air_lean_str_ops(tail(ops), refs)

# Seed the label table with a distinct 16-byte-spaced address past the code region for every referenced name the
# stream does not define (runtime routines, data and runtime-template labels), so external branches stay rel32.
def xa_air_lean_seed_ext(names, defs, va, tbl):
    if (names is None):
        return tbl
    elif al_truthy(xa_sb_has_p(head(names), defs)):
        return xa_air_lean_seed_ext(tail(names), defs, va, tbl)
    else:
        return xa_air_lean_seed_ext(tail(names), defs, al_wrap((va + 16)), xa_lbl_put(head(names), va, tbl))

# Lower forms through the shaken `air-m4b` x86-64 pipeline (`-O1` or `-O2`), relax the user code exactly like the
# ELF writer, and render every MIR instruction as a Lean 4 `RawEncCheck` obligation (`.invalidOp` fails closed for
# any opcode the model does not cover).
# !caps: (!jit !io !try)
def xa_dump_air_lean_core(forms, o2):
    cmod0 = xa_air_prep_cmod_opts(forms, "all", True, None, True, o2, None, None, True)
    top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod0), 0)
    fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn)
    lr = xa_air_l_lower_mod_cmod_opts(cmod0, top_fn, ["module", True, None])
    hmod = (raise_err(tail(lr)) if al_truthy(xa_air_err_p(lr)) else tail(lr))
    data_map = xa_air_build_data_map_loop(xa_air_mod_data(hmod), {})
    lmod = xa_air_opt_compile_hmod(None, hmod)
    lfuncs = xa_air_mod_funcs(lmod)
    fn_lbl_map = xa_air_reg_lifted_lams_loop(lfuncs, fn_lbl_map0, 0)
    cmod0b = xa_air_emit_lam_clos(lfuncs, fn_lbl_map, top_fn, cmod0)
    code = xa_air_lean_concat_rev(xa_air_lean_code_loop(lfuncs, fn_lbl_map, data_map, cmod0b, None), None)
    sets = xa_air_lean_label_sets(code, {}, {})
    seed = xa_air_lean_seed_ext(map_keys(head(sets)), tail(sets), 71303168, None)
    rel = xa_relax_code_chunk(code, xa_elf_code_off(), 4194304, seed)
    tbl = nth(1, rel)
    __th_1 = None
    __th_2 = xa_lean_collect_ir_raw(nth(2, rel), xa_elf_code_off(), 4194304, tbl, __th_1)
    __th_3 = reverse(__th_2)
    return xa_lean_format_live_ir(__th_3)

# Compile forms through AIR at `-O1` and write the generated Lean 4 live-IR verification module to `out-path`.
# !caps: (!fs-rw !jit !io !try)
def xa_dump_air_lean_to(forms, out_path):
    src = xa_dump_air_lean_core(forms, None)
    _ = write_file(out_path, src)
    return "OK"

# Compile forms through AIR at `-O2` and write the generated Lean 4 live-IR verification module to `out-path`.
# !caps: (!fs-rw !jit !io !try)
def xa_dump_air_lean_o2_to(forms, out_path):
    src = xa_dump_air_lean_core(forms, True)
    _ = write_file(out_path, src)
    return "OK"

# Sequentially compile AIR-L functions with hoisted GC and no-heap-regs facts, peephole-optimize, and stream into `sst`.
# local
def xa_air_compile_fns_tgt_facts_loop(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, sst, target, nogc_fns, nhr_ctx):
    if (funcs is None):
        return cons(cmod, sst)
    else:
        afn = head(funcs)
        res = xa_be_x64_compile_fn_with_facts_nhr(
            afn,
            fn_lbl_map,
            data_map,
            cmod,
            fast_ra_p,
            al_bool((not (xa_cmod_sandbox_p(cmod) is None))),
            target,
            None,
            nogc_fns,
            nhr_ctx
        )
        if al_truthy(xa_air_err_p(res)):
            raise RuntimeError(tail(res))
        else:
            payload = tail(res)
            ir_list = nth(0, payload)
            new_cmod = nth(1, payload)
            opt = xa_peephole_for_mod(ir_list, new_cmod)
            nsst = xa_stream_add_fn_ir(opt, 4194304, sst)
            return xa_air_compile_fns_tgt_facts_loop(tail(funcs), fn_lbl_map, data_map, new_cmod, fast_ra_p, nsst, target, nogc_fns, nhr_ctx)

# Sequentially compile AIR-L functions through the x86-64 AIR backend, peephole-optimize, and stream into `sst`.
def xa_air_compile_fns_tgt_loop(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, sst, target):
    return xa_air_compile_fns_tgt_facts_loop(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, sst, target, xa_be_x64_compute_nogc_fns(funcs), xa_be_x64_mk_nhr_ctx(funcs, target))

# Sequentially compile AIR-L functions using the default x86-64 RA target.
def xa_air_compile_fns_loop(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, sst):
    return xa_air_compile_fns_tgt_loop(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, sst, xa_air_ra_target_x64())

# Worker inner loop compiling one slice of AIR-L functions into a chunk-relative x86-64 byte stream and label list.
def xa_air_par_compile_chunk_loop(funcs, fn_lbl_map, data_map, mod, fast_ra_p, sst, sdefs, target, nogc_fns, nhr_ctx):
    if (funcs is None):
        return [mod, sst, sdefs]
    else:
        afn = head(funcs)
        res = xa_be_x64_compile_fn_with_facts_nhr(
            afn,
            fn_lbl_map,
            data_map,
            mod,
            fast_ra_p,
            al_bool((not (xa_cmod_sandbox_p(mod) is None))),
            target,
            None,
            nogc_fns,
            nhr_ctx
        )
        if al_truthy(xa_air_err_p(res)):
            raise RuntimeError(tail(res))
        else:
            payload = tail(res)
            ir_list = nth(0, payload)
            new_mod = nth(1, payload)
            opt = (
                xa_peephole_for_mod(ir_list, new_mod)
                if al_truthy(xa_cmod_sandbox_p(new_mod))
                else xa_peephole_o2(ir_list)
            )
            streamed = xa_par_stream_fn(opt, sst, sdefs)
            nsst = head(streamed)
            nsdefs = tail(streamed)
            return xa_air_par_compile_chunk_loop(tail(funcs), fn_lbl_map, data_map, xa_par_reset_code(new_mod), fast_ra_p, nsst, nsdefs, target, nogc_fns, nhr_ctx)

# Parallel x86-64 AIR codegen worker producing a 16-byte-aligned packed `i64-vec` chunk, relocations, and interned literals.
def xa_air_par_compile_chunk(task):
    base_id = nth(0, task)
    chunk_funcs = nth(1, task)
    mod1b = nth(2, task)
    fn_lbl_map = nth(3, task)
    data_map = nth(4, task)
    fast_ra_p = nth(5, task)
    facts = nth(6, task)
    nogc_fns = (head(facts) if pairp(facts) else None)
    nhr_ctx = (tail(facts) if pairp(facts) else sym("local"))
    m0 = xa_cmod_upd(
        mod1b,
        _code,
        None,
        _cold,
        None,
        _id,
        base_id,
        _lams,
        None,
        _symord,
        None,
        _strord,
        None,
        _bigord,
        None,
        _quos,
        None,
        _data,
        None
    )
    target = xa_air_ra_target_x64()
    res = xa_air_par_compile_chunk_loop(chunk_funcs, fn_lbl_map, data_map, m0, fast_ra_p, xa_stream_new(0, None), None, target, nogc_fns, nhr_ctx)
    mf = head(res)
    csst = nth(1, res)
    sdefs = nth(2, res)
    cpos0 = head(csst)
    cpad = xa_align16_pad(cpos0)
    cpos = al_wrap((cpos0 + cpad))
    cacc = xa_push_nops(cpad, nth(2, csst))
    packed = xa_par_pack_cacc(cacc, 0, None, None)
    return [
        cpos,
        nth(0, packed),
        nth(1, packed),
        nth(2, packed),
        sdefs,
        xa_cmod_xcmcold(mf),
        xa_cmod_xcmsymord(mf),
        xa_cmod_xcmstrord(mf),
        xa_cmod_xcmbigord(mf),
        xa_cmod_xcmquos(mf),
        xa_cmod_xcmdata(mf)
    ]

# Deterministic round-robin bucket distributor for balanced parallel compilation chunks
def xa_air_rr_deal_loop(items, k, nworkers, bmap):
    if (items is None):
        return bmap
    else:
        cur = xa_sb_get_val(k, bmap)
        nbmap = xa_sb_put(k, cons(head(items), cur), bmap)
        nk = al_wrap((k + 1))
        nk2 = (0 if (nk >= nworkers) else nk)
        return xa_air_rr_deal_loop(tail(items), nk2, nworkers, nbmap)

# Pack round-robin dealt worker buckets into a vector of parallel compile tasks with disjoint label-ID ranges.
def xa_air_rr_build_chunks_loop(bmap, k, nworkers, id0, id_step, a1, a2, a3, a4, a5, acc):
    if (k >= nworkers):
        return xa_air_list_to_vec(reverse(acc))
    else:
        task = [(id0 + ((k + 1) * id_step)), reverse(xa_sb_get_val(k, bmap)), a1, a2, a3, a4, a5]
        return xa_air_rr_build_chunks_loop(bmap, al_wrap((k + 1)), nworkers, id0, id_step, a1, a2, a3, a4, a5, cons(task, acc))

# Split a worklist round-robin across `nworkers` parallel compile tasks with non-overlapping label-ID blocks.
def xa_air_split_chunks_rr(items, nworkers, id0, id_step, a1, a2, a3, a4, a5):
    bmap = xa_air_rr_deal_loop(items, 0, nworkers, {})
    return xa_air_rr_build_chunks_loop(bmap, 0, nworkers, id0, id_step, a1, a2, a3, a4, a5, None)

# Drop bulky `funs`, `tops`, and `typtbl` payloads from `cmod` before cloning it to parallel workers (when profiling is off).
def xa_air_strip_cmod_worker(cmodp, prof):
    if (prof is None):
        m1 = xa_cmod_upd(cmodp, _funs, None, _tops, None)
        if (xa_cmod_typtbl(m1) is None):
            return m1
        else:
            return xa_cmod_set_typtbl(m1, None)
    else:
        return cmodp

# Compile AIR-L functions via 8-way `pmap-vec` parallelism when `>= 48` non-sandbox functions exist, else sequentially.
def xa_air_par_compile_fns(funcs, mod_data, fn_lbl_map, data_map, cmod, fast_ra_p, sst0):
    n_air_fns = xa_list_len(funcs)
    if ((n_air_fns >= 48) and (xa_cmod_sandbox_p(cmod) is None)):
        cmodp = xa_cmod_prereg_quote_dm(data_map, xa_air_preintern_data_loop(mod_data, cmod))
        cmodw = xa_air_strip_cmod_worker(cmodp, xa_cmod_xcmprof(cmodp))
        nworkers = 8
        id0 = xa_cmod_xcmid(cmodp)
        tgt0 = xa_air_ra_target_x64()
        facts = cons(xa_be_x64_compute_nogc_fns(funcs), xa_be_x64_mk_nhr_ctx(funcs, tgt0))
        tasks = xa_air_split_chunks_rr(funcs, nworkers, id0, 10000000, cmodw, fn_lbl_map, data_map, fast_ra_p, facts)
        res_vec = pmap_vec(xa_air_par_compile_chunk, tasks)
        pos0 = head(sst0)
        pad0 = xa_align16_pad(pos0)
        pos0a = al_wrap((pos0 + pad0))
        acc0a = xa_push_nops(pad0, nth(2, sst0))
        return xa_par_merge_chunks_opts(
            res_vec,
            0,
            cmodp,
            4194304,
            pos0a,
            nth(1, sst0),
            acc0a,
            xa_cmod_xcmcold(cmodp),
            xa_cmod_xcmsyms(cmodp),
            xa_cmod_xcmsymord(cmodp),
            xa_cmod_xcmstrs(cmodp),
            xa_cmod_xcmstrord(cmodp),
            xa_cmod_xcmbigs(cmodp),
            xa_cmod_xcmbigord(cmodp),
            xa_cmod_xcmquos(cmodp),
            xa_cmod_xcmdata(cmodp),
            True
        )
    else:
        return xa_air_compile_fns_loop(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, sst0)

# Compile one native runtime routine on the live path, keeping the module data it emits. It compiles against an empty
# data list, then stacks its items on `mod`'s, so FP pool reuse stays routine-local and matches its runtime template.
def xa_air_par_rt_compile_one(form, target_s, sigs, fn_lbl_map, data_map, mod, target):
    afn = xa_air_rt_lower_routine_sigs(form, target_s, sigs)
    old_data = xa_cmod_xcmdata(mod)
    res = xa_be_x64_compile_fn_with_tgt(
        afn,
        fn_lbl_map,
        data_map,
        xa_cmod_upd(mod, _data, None),
        None,
        al_bool((not (xa_cmod_sandbox_p(mod) is None))),
        target
    )
    if al_truthy(xa_air_err_p(res)):
        raise RuntimeError(tail(res))
    else:
        payload = tail(res)
        fn_mod = nth(1, payload)
        new_mod = xa_cmod_upd(fn_mod, _data, xa_append_fast(xa_cmod_xcmdata(fn_mod), old_data))
        ir = head(payload)
        opt = (
            xa_peephole_for_mod(ir, new_mod)
            if al_truthy(xa_cmod_sandbox_p(new_mod))
            else xa_peephole_o2(ir)
        )
        return [opt, xa_par_reset_code(new_mod), afn]

# Emit one runtime chunk in the original round-robin order, linking the preassembled template of each routine that
# has one (index from `xa-air-m4b-tmpl-index`). Both paths start routines with alignment directives on a 16-byte
# boundary, so a single template layout reproduces the live bytes at any chunk position.
def xa_air_par_rt_lower_compile_loop(rforms, target_s, sigs, bclo_tbl, fn_lbl_map, data_map, mod, sst, sdefs, target, bacc, tmpl):
    if (rforms is None):
        return [mod, sst, sdefs, reverse(bacc)]
    else:
        form = head(rforms)
        start = xa_air_m4b_tmpl_find(tmpl, xa_air_rt_routine_name(form), mod)
        if (start is None):
            res = xa_air_par_rt_compile_one(form, target_s, sigs, fn_lbl_map, data_map, mod, target)
            opt = head(res)
            sst1 = (xa_air_m4b_tmpl_align(sst) if al_truthy(xa_air_m4b_tmpl_align_p(opt)) else sst)
            nsst = xa_stream_add_fn_ir(opt, 0, sst1)
            nsdefs = xa_par_collect_str_defs(opt, nth(1, nsst), sdefs)
            nbacc = (bacc if (bclo_tbl is None) else cons(xa_air_rt_fn_bclo_list(nth(2, res), bclo_tbl), bacc))
            return xa_air_par_rt_lower_compile_loop(tail(rforms), target_s, sigs, bclo_tbl, fn_lbl_map, data_map, nth(1, res), nsst, nsdefs, target, nbacc, tmpl)
        else:
            res = xa_air_m4b_tmpl_link(tmpl, start, mod, sst, sdefs)
            return xa_air_par_rt_lower_compile_loop(tail(rforms), target_s, sigs, bclo_tbl, fn_lbl_map, data_map, head(res), nth(1, res), nth(2, res), target, (bacc if (bclo_tbl is None) else cons(nth(3, res), bacc)), tmpl)

# Parallel worker fusing runtime routine lowering with x86-64 codegen; returns the `xa-air-par-compile-chunk`
# record plus a 12th element: the chunk's per-routine builtin-closure label lists (nil when not collected).
def xa_air_par_rt_lower_compile_chunk(task):
    base_id = nth(0, task)
    chunk_rforms = nth(1, task)
    mod1b = nth(2, task)
    fn_lbl_map = nth(3, task)
    data_map = nth(4, task)
    sigs = nth(5, task)
    opts = nth(6, task)
    m0 = xa_cmod_upd(
        mod1b,
        _code,
        None,
        _cold,
        None,
        _id,
        base_id,
        _lams,
        None,
        _symord,
        None,
        _strord,
        None,
        _bigord,
        None,
        _quos,
        None,
        _data,
        None
    )
    target = xa_air_ra_target_x64()
    res = xa_air_par_rt_lower_compile_loop(chunk_rforms, nth(0, opts), sigs, nth(1, opts), fn_lbl_map, data_map, m0, xa_stream_new(0, None), None, target, None, nth(2, opts))
    mf = nth(0, res)
    csst = nth(1, res)
    cpos0 = head(csst)
    cpad = xa_align16_pad(cpos0)
    cpos = al_wrap((cpos0 + cpad))
    cacc = xa_push_nops(cpad, nth(2, csst))
    packed = xa_par_pack_cacc(cacc, 0, None, None)
    return [
        cpos,
        nth(0, packed),
        nth(1, packed),
        nth(2, packed),
        nth(2, res),
        xa_cmod_xcmcold(mf),
        xa_cmod_xcmsymord(mf),
        xa_cmod_xcmstrord(mf),
        xa_cmod_xcmbigord(mf),
        xa_cmod_xcmquos(mf),
        xa_cmod_xcmdata(mf),
        nth(3, res)
    ]

# Re-interleaves the per-chunk lists (element 11 of each round-robin worker result) back into module order.
def xa_air_rr_unchunk_loop(cvecs, j, n, nworkers, acc):
    if (j >= n):
        return reverse(acc)
    else:
        return xa_air_rr_unchunk_loop(cvecs, al_wrap((j + 1)), n, nworkers, cons(al_at(al_at(cvecs, (j % nworkers)), al_div(j, nworkers)), acc))

# Collects element 11 of every worker result as a vector per chunk (index = round-robin position).
def xa_air_rr_chunk_vecs_loop(res_vec, idx, acc):
    if (idx >= al_len(res_vec)):
        return xa_air_list_to_vec(reverse(acc))
    else:
        return xa_air_rr_chunk_vecs_loop(res_vec, al_wrap((idx + 1)), cons(xa_air_list_to_vec(nth(11, al_at(res_vec, idx))), acc))

# Scan forward to the next space delimiter (byte 32) or `end` without calling `string-find`.
def xa_comp_tmpl_skip_to_sp(s, i, end):
    if ((i >= end) or al_num_eq(al_at(s, i), 32)):
        return i
    else:
        return xa_comp_tmpl_skip_to_sp(s, al_wrap((i + 1)), end)

# Split line 0 of the template table into a label dictionary vector using inline byte scanning.
def xa_comp_tmpl_words(s, i, end, acc):
    if (i >= end):
        return xa_air_list_to_vec(reverse(acc))
    else:
        j = xa_comp_tmpl_skip_to_sp(s, i, end)
        return xa_comp_tmpl_words(s, al_wrap((j + 1)), end, cons(al_sub(s, i, j), acc))

# Decode the final 0..7 bytes `[i, j)` of a template base64 code run, enforcing identical corruption checks.
def xa_comp_tmpl_run_tail(lut, s, i, j, acc):
    nc = al_wrap((j - i))
    if al_num_eq(nc, 0):
        return cons(0, acc)
    else:
        nb = (al_wrap((nc * 3)) >> 2)
        w = xa_air_m4b_tmpl_wpart(lut, s, i, j, 0, 0)
        if (al_num_eq(nb, (al_wrap((al_wrap((nc - 1)) * 3)) >> 2)) or
            (w >= al_wrap((1 << (al_wrap((nb * 8)) & 63))))):
            return xa_air_m4b_tmpl_corrupt()
        else:
            return cons(nb, cons((al_wrap((nb << 56)) | w), acc))

# Single-pass base64 code-run decoder consuming 8 chars per step directly from `s` without pre-scanning for space.
def xa_comp_tmpl_run_direct(lut, s, i, end, pos, acc):
    if (al_wrap((i + 8)) <= end):
        v0 = al_at(lut, al_at(s, i))
        v1 = al_at(lut, al_at(s, al_wrap((i + 1))))
        v2 = al_at(lut, al_at(s, al_wrap((i + 2))))
        v3 = al_at(lut, al_at(s, al_wrap((i + 3))))
        v4 = al_at(lut, al_at(s, al_wrap((i + 4))))
        v5 = al_at(lut, al_at(s, al_wrap((i + 5))))
        v6 = al_at(lut, al_at(s, al_wrap((i + 6))))
        v7 = al_at(lut, al_at(s, al_wrap((i + 7))))
        if ((v0 | (v1 | (v2 | (v3 | (v4 | (v5 | (v6 | v7))))))) <= 63):
            w = (432345564227567616 | (v0 | (al_wrap((v1 << 6)) | (al_wrap((v2 << 12)) | (al_wrap((v3 << 18)) | (al_wrap((v4 << 24)) | (al_wrap((v5 << 30)) | (al_wrap((v6 << 36)) | al_wrap((v7 << 42))))))))))
            return xa_comp_tmpl_run_direct(lut, s, al_wrap((i + 8)), end, al_wrap((pos + 6)), cons(w, acc))
        else:
            j = xa_comp_tmpl_skip_to_sp(s, i, al_wrap((i + 8)))
            rt = xa_comp_tmpl_run_tail(lut, s, i, j, acc)
            return [al_wrap((j + 1)), al_wrap((pos + head(rt))), tail(rt)]
    else:
        j = xa_comp_tmpl_skip_to_sp(s, i, end)
        rt = xa_comp_tmpl_run_tail(lut, s, i, j, acc)
        return [al_wrap((j + 1)), al_wrap((pos + head(rt))), tail(rt)]

# Decode line 1 reusable pool pieces in a single pass per piece into `(byte-len . fwd-words-list)` entries.
def xa_comp_tmpl_pieces(lut, s, i, end, acc):
    if (i >= end):
        return xa_air_list_to_vec(reverse(acc))
    else:
        r = xa_comp_tmpl_run_direct(lut, s, i, end, 0, None)
        return xa_comp_tmpl_pieces(lut, s, nth(0, r), end, cons(cons(nth(1, r), reverse(nth(2, r))), acc))

# Fast drop-in replacement for `xa-air-m4b-tmpl-shard` returning the identical 4-element shard sub-index.
def xa_comp_tmpl_shard(lut, text, shard, o1, o2):
    n = al_len(text)
    if al_num_eq(n, 0):
        return [[text, [], [], -1], o1, o2]
    else:
        e1 = string_find(text, "\n", 0)
        e2 = (-1 if (e1 < 0) else string_find(text, "\n", al_wrap((e1 + 1))))
        if ((e2 < 0) or (not al_num_eq(al_at(text, al_wrap((n - 1))), 10))):
            return xa_air_m4b_tmpl_corrupt()
        else:
            lk = xa_air_m4b_tmpl_link_at(text, al_wrap((e2 + 1)), n)
            r0 = (al_wrap((e2 + 1)) if (lk < 0) else al_wrap((string_find(text, "\n", lk) + 1)))
            dict_2 = xa_comp_tmpl_words(text, 0, e1, None)
            recs = xa_air_m4b_tmpl_records(lut, text, r0, n, dict_2, shard, o1, o2)
            return [
                [text, dict_2, xa_comp_tmpl_pieces(lut, text, al_wrap((e1 + 1)), e2, None), lk],
                head(recs),
                tail(recs)
            ]

# Parse the shard tables in order with the single-pass decoders, numbering them as the record starts encode them.
def xa_comp_tmpl_index_loop(lut, texts, shard, subs, o1, o2):
    if (texts is None):
        return [xa_air_list_to_vec(reverse(subs)), None, None, o1, lut, o2]
    elif (shard >= xa_air_m4b_tmpl_max_shards()):
        return xa_air_m4b_tmpl_corrupt()
    else:
        r = xa_comp_tmpl_shard(lut, head(texts), shard, o1, o2)
        return xa_comp_tmpl_index_loop(lut, tail(texts), al_wrap((shard + 1)), cons(head(r), subs), nth(1, r), nth(2, r))

# Fast drop-in replacement for `xa-air-m4b-tmpl-index` returning the identical 6-element template index vector.
def xa_comp_tmpl_index(texts):
    return xa_comp_tmpl_index_loop(xa_air_m4b_tmpl_lut(255, None), texts, 0, None, {}, {})

# Fast template string-label definition decoder appending `(label . addr)` directly to `sdefs` (workers do not use `gtbl`).
def xa_comp_tmpl_defs(lut, s, i, end, dict_2, labels, pos, sdefs):
    if ((i >= end) or (not al_num_eq(al_at(s, i), 33))):
        return cons(i, sdefs)
    elif (al_wrap((i + 3)) > end):
        return xa_air_m4b_tmpl_corrupt()
    else:
        j = xa_comp_tmpl_skip_to_sp(s, al_wrap((i + 3)), end)
        g = al_at(dict_2, xa_air_m4b_tmpl_idx(lut, s, al_wrap((i + 1))))
        label = (g if (labels is None) else (lambda h: (g if (h is None) else h))(xa_sb_get_val(g, labels)))
        addr = al_wrap((pos + xa_air_m4b_tmpl_num(s, al_wrap((i + 3)), j)))
        return xa_comp_tmpl_defs(lut, s, al_wrap((j + 1)), end, dict_2, labels, pos, cons(cons(label, addr), sdefs))

# Fast template code decoder handling fixed-width `@XX`/`#XX` tokens and single-pass base64 runs with zero `string-find` calls.
def xa_comp_tmpl_code(lut, s, i, end, sdict, pieces, pos, labels, acc):
    if (i >= end):
        return cons(pos, acc)
    else:
        c = al_at(s, i)
        if al_num_eq(c, 64):
            j = al_wrap((i + 3))
            if ((j <= end) and (al_num_eq(j, end) or al_num_eq(al_at(s, j), 32))):
                g = al_at(sdict, xa_air_m4b_tmpl_idx(lut, s, al_wrap((i + 1))))
                label = (g if (labels is None) else (lambda h: (g if (h is None) else h))(xa_sb_get_val(g, labels)))
                next = al_wrap((pos + 4))
                return xa_comp_tmpl_code(lut, s, al_wrap((j + 1)), end, sdict, pieces, next, labels, cons(cons(label, next), acc))
            else:
                return xa_air_m4b_tmpl_corrupt()
        elif al_num_eq(c, 35):
            j = al_wrap((i + 3))
            if ((j <= end) and (al_num_eq(j, end) or al_num_eq(al_at(s, j), 32))):
                piece = al_at(pieces, xa_air_m4b_tmpl_idx(lut, s, al_wrap((i + 1))))
                return xa_comp_tmpl_code(lut, s, al_wrap((j + 1)), end, sdict, pieces, al_wrap((pos + head(piece))), labels, xa_rev_prepend(tail(piece), acc))
            else:
                return xa_air_m4b_tmpl_corrupt()
        else:
            r = xa_comp_tmpl_run_direct(lut, s, i, end, pos, acc)
            return xa_comp_tmpl_code(lut, s, nth(0, r), end, sdict, pieces, nth(1, r), labels, nth(2, r))

# Fast bit-identical template linker for RT chunks, threading `cur-id`, `pos`, and `acc` directly without dead `gtbl` updates.
def xa_comp_tmpl_link_fast(index, start, cur_id, mod, pos, acc, sdefs):
    sub = al_at(al_at(index, 0), (start & 15))
    s = al_at(sub, 0)
    dict_2 = al_at(sub, 1)
    pieces = al_at(sub, 2)
    lut = al_at(index, 4)
    off = (start >> 4)
    end = string_find(s, "\n", off)
    h = al_wrap((off + 3))
    hend = xa_comp_tmpl_skip_to_sp(s, h, end)
    kind = al_at(s, h)
    i0 = xa_air_m4b_tmpl_skip_deps(s, al_wrap((hend + 1)), end)
    c0 = (al_at(s, i0) if (i0 < end) else 0)
    has_ev = (al_bool(al_num_eq(c0, 36)) or (al_bool(al_num_eq(c0, 39)) or al_bool(al_num_eq(c0, 38))))
    ev = (
        xa_air_m4b_tmpl_events(lut, s, i0, end, dict_2, 1, xa_air_m4b_cmod_set_id(mod, cur_id), None)
        if al_truthy(has_ev)
        else None
    )
    i1 = (head(ev) if al_truthy(has_ev) else i0)
    m0 = (nth(1, ev) if al_truthy(has_ev) else mod)
    id1 = (xa_cmod_xcmid(m0) if al_truthy(has_ev) else cur_id)
    labels = (nth(2, ev) if al_truthy(has_ev) else None)
    next_id = (nth(3, ev) if al_truthy(has_ev) else 1)
    has_bc = (al_bool((i1 < end)) and al_bool(al_num_eq(al_at(s, i1), 37)))
    bc = (xa_air_m4b_tmpl_bclos(lut, s, i1, end, dict_2, None) if al_truthy(has_bc) else None)
    i2 = (head(bc) if al_truthy(has_bc) else i1)
    bclos = (tail(bc) if al_truthy(has_bc) else None)
    pad = (xa_align16_pad(pos) if al_num_eq(kind, 65) else (0 if al_num_eq(kind, 85) else xa_air_m4b_tmpl_corrupt()))
    pos1 = al_wrap((pos + pad))
    acc1 = (acc if al_num_eq(pad, 0) else xa_push_nops_raw(pad, acc))
    df = xa_comp_tmpl_defs(lut, s, i2, end, dict_2, labels, pos1, sdefs)
    i3 = head(df)
    has_dt = (al_bool((i3 < end)) and al_bool(al_num_eq(al_at(s, i3), 46)))
    dt = (xa_air_m4b_tmpl_data(lut, s, i3, end, dict_2, labels, m0) if al_truthy(has_dt) else None)
    i4 = (head(dt) if al_truthy(has_dt) else i3)
    m1 = (tail(dt) if al_truthy(has_dt) else m0)
    code = xa_comp_tmpl_code(lut, s, i4, end, dict_2, pieces, pos1, labels, acc1)
    gap = al_wrap((xa_air_m4b_tmpl_num(s, al_wrap((h + 1)), hend) - next_id))
    if (gap < 0):
        return xa_air_m4b_tmpl_corrupt()
    else:
        return [al_wrap((id1 + gap)), m1, head(code), tail(code), tail(df), bclos]

# Insert every alternate entry-point symbol from an `(entry name ...)` attribute into `acc`.
def xa_comp_rt_reg_entry_key_names(names, acc):
    if (names is None):
        return acc
    else:
        return xa_comp_rt_reg_entry_key_names(tail(names), xa_sb_put(str(head(names)), True, acc))

# Record alternate `(entry name ...)` labels from routine attributes as `name -> t` keys without allocating descriptor tuples.
def xa_comp_rt_reg_alias_keys(attrs, acc):
    if (attrs is None):
        return acc
    else:
        it = head(attrs)
        if (pairp(it) and al_equal(str(head(it)), "entry")):
            return xa_comp_rt_reg_alias_keys(tail(attrs), xa_comp_rt_reg_entry_key_names(tail(it), acc))
        else:
            return xa_comp_rt_reg_alias_keys(tail(attrs), acc)

# Single-pass walk over `xa-air-rt-full-merged-forms` extracting `(data rforms key-map)` without scanning `sigs` or arities.
def xa_comp_rt_full_fast_loop(forms, data_rev, rforms_rev, key_m):
    if (forms is None):
        return [reverse(data_rev), reverse(rforms_rev), xa_air_rt_add_tramp_lbls(key_m)]
    else:
        f = head(forms)
        if (pairp(f) and al_equal(xa_air_rt_kw_str(head(f)), "data")):
            dr = xa_air_parse_data(f)
            if al_truthy(xa_air_err_p(dr)):
                raise RuntimeError(tail(dr))
            else:
                return xa_comp_rt_full_fast_loop(tail(forms), cons(tail(dr), data_rev), rforms_rev, key_m)
        elif (pairp(f) and al_equal(xa_air_rt_kw_str(head(f)), "routine")):
            hdr = xa_air_rt_parse_routine_hdr(f)
            nm = nth(0, hdr)
            km1 = xa_comp_rt_reg_alias_keys(nth(3, hdr), xa_sb_put(nm, True, key_m))
            return xa_comp_rt_full_fast_loop(tail(forms), data_rev, cons(f, rforms_rev), km1)
        else:
            raise RuntimeError("xa-air-rt: unknown module form")

# Fast replacement for `xa-air-rt-full-raw-and-lbl-map` returning `(data rforms nil key-map)` in one pass (sigs lazy).
def xa_comp_rt_full_fast():
    r = xa_comp_rt_full_fast_loop(xa_air_rt_full_merged_forms(), None, None, {})
    return [nth(0, r), nth(1, r), None, nth(2, r)]

# Resolve every routine (a raw form, or the name a template-selected runtime carries) to its template byte offset;
# returns nil if any routine lacks a template.
def xa_comp_rt_tmpl_starts(rforms, tmpl, mod, acc):
    if (rforms is None):
        return reverse(acc)
    else:
        f = head(rforms)
        st = xa_air_m4b_tmpl_find(tmpl, (f if stringp(f) else xa_air_rt_routine_name(f)), mod)
        if (st is None):
            return None
        else:
            return xa_comp_rt_tmpl_starts(tail(rforms), tmpl, mod, cons(st, acc))

# Link one slice of pre-resolved template start offsets into `(mod (pos nil acc) sdefs bclos)` without dead `gtbl` work.
def xa_comp_rt_tmpl_chunk_loop(starts, cur_id, mod, pos, acc, sdefs, collect_bc_p, bacc, tmpl):
    if (starts is None):
        return [
            xa_air_m4b_cmod_set_id(mod, cur_id),
            [pos, None, acc],
            sdefs,
            (reverse(bacc) if al_truthy(collect_bc_p) else None)
        ]
    else:
        res = xa_comp_tmpl_link_fast(tmpl, head(starts), cur_id, mod, pos, acc, sdefs)
        return xa_comp_rt_tmpl_chunk_loop(tail(starts), nth(0, res), nth(1, res), nth(2, res), nth(3, res), nth(4, res), collect_bc_p, (cons(nth(5, res), bacc) if al_truthy(collect_bc_p) else bacc), tmpl)

# Lean parallel worker linking a chunk of pre-resolved runtime template offsets into a packed 12-element chunk record.
def xa_comp_rt_par_tmpl_chunk(task):
    base_id = nth(0, task)
    chunk_starts = nth(1, task)
    mod1b = nth(2, task)
    tmpl = nth(3, task)
    collect_bc_p = nth(4, task)
    m0 = xa_cmod_upd(
        mod1b,
        _code,
        None,
        _cold,
        None,
        _id,
        base_id,
        _lams,
        None,
        _symord,
        None,
        _strord,
        None,
        _bigord,
        None,
        _quos,
        None,
        _data,
        None
    )
    res = xa_comp_rt_tmpl_chunk_loop(chunk_starts, base_id, m0, 0, None, None, collect_bc_p, None, tmpl)
    mf = nth(0, res)
    csst = nth(1, res)
    cpos0 = head(csst)
    cpad = xa_align16_pad(cpos0)
    cpos = al_wrap((cpos0 + cpad))
    cacc = xa_push_nops(cpad, nth(2, csst))
    packed = xa_par_pack_cacc(cacc, 0, None, None)
    return [
        cpos,
        nth(0, packed),
        nth(1, packed),
        nth(2, packed),
        nth(2, res),
        xa_cmod_xcmcold(mf),
        xa_cmod_xcmsymord(mf),
        xa_cmod_xcmstrord(mf),
        xa_cmod_xcmbigord(mf),
        xa_cmod_xcmquos(mf),
        xa_cmod_xcmdata(mf),
        nth(3, res)
    ]

# Build a vector of lean template-only RT worker tasks from round-robin buckets of start offsets.
def xa_comp_rt_build_tmpl_tasks(bmap, k, nworkers, id0, id_step, cmodw, tmpl, collect_bc_p, acc):
    if (k >= nworkers):
        return xa_air_list_to_vec(reverse(acc))
    else:
        task = [(id0 + ((k + 1) * id_step)), reverse(xa_sb_get_val(k, bmap)), cmodw, tmpl, collect_bc_p]
        return xa_comp_rt_build_tmpl_tasks(bmap, al_wrap((k + 1)), nworkers, id0, id_step, cmodw, tmpl, collect_bc_p, cons(task, acc))

# Lower raw runtime routines and compile them like `xa-air-par-compile-fns` (identical code, IDs and chunking),
# preferring fast template-only workers when every routine hits the template table and falling back lazily otherwise.
# `rforms` holds raw forms or, from the template-only selection, routine names (mapped back to forms before lowering).
# Returns (cmod sst per-routine-bclo-lists-in-module-order); the lists are nil when `bclo-tbl` is nil.
def xa_air_par_lower_compile_rt(rforms, target_s, sigs, bclo_tbl, mod_data, fn_lbl_map, data_map, cmod, sst0, tmpl):
    n = xa_list_len(rforms)
    if ((n >= 48) and (xa_cmod_sandbox_p(cmod) is None)):
        cmodp = xa_air_preintern_data_loop(mod_data, cmod)
        cmodw = xa_air_strip_cmod_worker(cmodp, xa_cmod_xcmprof(cmodp))
        nworkers = 8
        id0 = xa_cmod_xcmid(cmodp)
        starts = xa_comp_rt_tmpl_starts(rforms, tmpl, cmodp, None)
        res_vec = (
            (
                lambda bmap:
                    (
                        lambda tasks:
                            pmap_vec(xa_comp_rt_par_tmpl_chunk, tasks)
                    )(xa_comp_rt_build_tmpl_tasks(bmap, 0, nworkers, id0, 10000000, cmodw, tmpl, al_bool((not (bclo_tbl is None))), None))
            )(xa_air_rr_deal_loop(starts, 0, nworkers, {}))
            if (not (starts is None))
            else (
                lambda full_forms:
                    (
                        lambda sigs1:
                            (
                                lambda flm1:
                                    (
                                        lambda dm1:
                                            (
                                                lambda tasks:
                                                    pmap_vec(xa_air_par_rt_lower_compile_chunk, tasks)
                                            )(xa_air_split_chunks_rr(xa_air_rt_named_forms(rforms), nworkers, id0, 10000000, cmodw, flm1, dm1, sigs1, [target_s, bclo_tbl, tmpl]))
                                    )((xa_be_x64_build_data_map_loop(mod_data, {}) if (data_map is None) else data_map))
                            )((
                                    xa_air_rt_add_tramp_lbls(xa_air_rt_hdr_lbl_loop(full_forms, {}))
                                    if (sigs is None)
                                    else fn_lbl_map
                                ))
                    )((xa_air_rt_scan_mod_sigs(full_forms, xa_air_rt_default_sigs()) if (sigs is None) else sigs))
            )(xa_air_rt_full_merged_forms())
        )
        pos0 = head(sst0)
        pad0 = xa_align16_pad(pos0)
        pos0a = al_wrap((pos0 + pad0))
        acc0a = xa_push_nops(pad0, nth(2, sst0))
        mpr = xa_par_merge_chunks_opts(
            res_vec,
            0,
            cmodp,
            4194304,
            pos0a,
            nth(1, sst0),
            acc0a,
            xa_cmod_xcmcold(cmodp),
            xa_cmod_xcmsyms(cmodp),
            xa_cmod_xcmsymord(cmodp),
            xa_cmod_xcmstrs(cmodp),
            xa_cmod_xcmstrord(cmodp),
            xa_cmod_xcmbigs(cmodp),
            xa_cmod_xcmbigord(cmodp),
            xa_cmod_xcmquos(cmodp),
            xa_cmod_xcmdata(cmodp),
            True
        )
        return [
            head(mpr),
            tail(mpr),
            (
                None
                if (bclo_tbl is None)
                else xa_air_rr_unchunk_loop(xa_air_rr_chunk_vecs_loop(res_vec, 0, None), 0, n, nworkers, None)
            )
        ]
    else:
        full_forms = (xa_air_rt_full_merged_forms() if (sigs is None) else None)
        sigs1 = (xa_air_rt_scan_mod_sigs(full_forms, xa_air_rt_default_sigs()) if (sigs is None) else sigs)
        flm1 = (
            xa_air_rt_add_tramp_lbls(xa_air_rt_hdr_lbl_loop(full_forms, {}))
            if (sigs is None)
            else fn_lbl_map
        )
        dm1 = (xa_be_x64_build_data_map_loop(mod_data, {}) if (data_map is None) else data_map)
        fns = xa_air_rt_lower_routines(xa_air_rt_named_forms(rforms), target_s, sigs1)
        cpr = xa_air_compile_fns_loop(fns, flm1, dm1, cmod, None, sst0)
        return [
            head(cpr),
            tail(cpr),
            (None if (bclo_tbl is None) else xa_air_rt_fns_bclo_lists(fns, bclo_tbl, None))
        ]

# Run AIR-H opt, optional AIR-H verification, H-to-L lowering, and AIR-L opt over one chunk of functions.
def xa_air_par_vhl_list(fns, data_kinds, vctx, acc):
    if (fns is None):
        return reverse(acc)
    else:
        afn1 = xa_air_opt_h_fn_dk(head(fns), data_kinds)
        _vr1 = (
            None
            if (vctx is None)
            else (
                lambda vr:
                    (raise_err(xa_air_drv_join_errs(nth(1, vr), "")) if (head(vr) is None) else None)
            )(xa_air_v_verify_fn_opts(afn1, nth(0, vctx), nth(1, vctx), nth(2, vctx), None))
        )
        afn2 = xa_air_h2l_fn_with_data(afn1, data_kinds)
        afn3 = xa_air_opt_l_fn(afn2)
        return xa_air_par_vhl_list(tail(fns), data_kinds, vctx, cons(afn3, acc))

# Partition `items` evenly across `nworkers` tasks with disjoint base IDs for `pmap-vec` execution.
def xa_air_split_chunks_loop(items, k, nworkers, q, r, id0, id_step, a1, a2, a3, a4, a5, acc):
    if (k >= nworkers):
        return xa_air_list_to_vec(reverse(acc))
    else:
        ck = (q + (1 if (k < r) else 0))
        pr = xa_take_drop(items, ck, None)
        task = [(id0 + ((k + 1) * id_step)), head(pr), a1, a2, a3, a4, a5]
        return xa_air_split_chunks_loop(tail(pr), (k + 1), nworkers, q, r, id0, id_step, a1, a2, a3, a4, a5, cons(task, acc))

# Parallel worker lowering one slice of scanned top-level definitions into AIR-H functions and module data.
def xa_air_par_lower_chunk(task):
    base_did = nth(0, task)
    chunk_defs = nth(1, task)
    fn_sigs = nth(2, task)
    top_fn = nth(3, task)
    pure_clo_p = nth(4, task)
    st0 = xa_air_l_mk_st(fn_sigs, {}, None, base_did)
    st0a = xa_air_l_st_set_opts(st0, pure_clo_p, None, None, top_fn)
    return xa_air_l_lower_defs_loop(chunk_defs, st0a, None)

# Merge parallel lowering worker results into flat `(funcs . data)` lists, propagating any worker error.
def xa_air_merge_lower_chunks(res_vec, idx, facc_rev, dacc_rev):
    if (idx >= al_len(res_vec)):
        return cons(reverse(facc_rev), reverse(dacc_rev))
    else:
        cr = al_at(res_vec, idx)
        if al_truthy(xa_air_err_p(cr)):
            raise RuntimeError(tail(cr))
        else:
            payload = tail(cr)
            return xa_air_merge_lower_chunks(res_vec, al_wrap((idx + 1)), xa_rev_prepend(head(payload), facc_rev), xa_rev_prepend(tail(payload), dacc_rev))

# Predicate recognizing the synthetic `top-fn` or its non-user-defined lifted lambdas so they emit after `xa_init_program`.
def xa_air_top_fn_p(fname, top_fn, funs):
    return (
        True
        if al_equal(fname, top_fn)
        else (
            (
                lambda pfx:
                    (
                        lambda pl:
                            (al_bool((al_len(fname) >= pl)) and al_equal(al_sub(fname, 0, pl), pfx))
                    )(al_len(pfx))
            )(("__air_lam_" + (top_fn + "_")))
            if (xa_sb_get(fname, funs) is None)
            else None
        )
    )

# Partition lowered AIR functions into `(non-top . top)` lists so top-level init code sits past `xa_init_program`.
def xa_air_split_top_fn(funcs, top_fn, funs, non_acc, top_acc):
    if (funcs is None):
        return cons(reverse(non_acc), reverse(top_acc))
    else:
        afn = head(funcs)
        if (al_truthy(xa_air_top_fn_p(xa_air_fn_name(afn), top_fn, funs)) or
            al_equal(xa_air_fn_bt_owner(afn, funs), top_fn)):
            return xa_air_split_top_fn(tail(funcs), top_fn, funs, non_acc, cons(afn, top_acc))
        else:
            return xa_air_split_top_fn(tail(funcs), top_fn, funs, cons(afn, non_acc), top_acc)

# Partition scanned user def records into `(non-top . top)` for fused parallel AIR compilation.
def xa_air_split_top_defs(defs, top_fn, non_acc, top_acc):
    if (defs is None):
        return cons(reverse(non_acc), reverse(top_acc))
    else:
        d = head(defs)
        if al_equal(nth(0, d), top_fn):
            return xa_air_split_top_defs(tail(defs), top_fn, non_acc, cons(d, top_acc))
        else:
            return xa_air_split_top_defs(tail(defs), top_fn, cons(d, non_acc), top_acc)

# Compile separated top-init AIR functions to peepholed x86-64 IR while accumulating their interned constants in `cmod`.
def xa_air_compile_top_irs(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, acc):
    if (funcs is None):
        return cons(cmod, reverse(acc))
    else:
        res = xa_be_x64_compile_fn_opts(
            head(funcs),
            fn_lbl_map,
            data_map,
            cmod,
            fast_ra_p,
            al_bool((not (xa_cmod_sandbox_p(cmod) is None)))
        )
        if al_truthy(xa_air_err_p(res)):
            raise RuntimeError(tail(res))
        else:
            payload = tail(res)
            ir_list = nth(0, payload)
            new_cmod = nth(1, payload)
            return xa_air_compile_top_irs(tail(funcs), fn_lbl_map, data_map, xa_cmod_upd(new_cmod, _code, None), fast_ra_p, cons(xa_peephole_for_mod(ir_list, new_cmod), acc))

# Stream a list of compiled x86-64 IR functions into the ELF stream state `sst`.
def xa_air_stream_irs(irs, sst):
    if (irs is None):
        return sst
    else:
        return xa_air_stream_irs(tail(irs), xa_stream_add_fn_ir(head(irs), 4194304, sst))

# Merge a fused worker chunk's interned symbols, strings, bigints, quotes, and cold/data items into `mod`.
def xa_air_merge_chunk_cmod(cres, mod):
    csyms = nth(6, cres)
    cstrs = nth(7, cres)
    cbigs = nth(8, cres)
    return xa_cmod_upd(
        mod,
        _code,
        None,
        _cold,
        xa_append_fast(nth(5, cres), xa_cmod_xcmcold(mod)),
        _id,
        (xa_cmod_xcmid(mod) + 10000000),
        _syms,
        xa_par_merge_intern_map(csyms, xa_cmod_xcmsyms(mod)),
        _symord,
        xa_append_fast(csyms, xa_cmod_xcmsymord(mod)),
        _strs,
        xa_par_merge_intern_map(cstrs, xa_cmod_xcmstrs(mod)),
        _strord,
        xa_append_fast(cstrs, xa_cmod_xcmstrord(mod)),
        _bigs,
        xa_par_merge_intern_map(cbigs, xa_cmod_xcmbigs(mod)),
        _bigord,
        xa_append_fast(cbigs, xa_cmod_xcmbigord(mod)),
        _quos,
        xa_append_fast(nth(9, cres), xa_cmod_xcmquos(mod)),
        _data,
        xa_append_fast(nth(10, cres), xa_cmod_xcmdata(mod))
    )

# Append a compiled worker chunk's aligned machine bytes and shifted symbol definitions onto `sst`.
def xa_air_append_chunk_code(cres, vbase, sst):
    pos0 = head(sst)
    pad0 = xa_align16_pad(pos0)
    pos0a = al_wrap((pos0 + pad0))
    acc0a = xa_push_nops(pad0, nth(2, sst))
    cpos = nth(0, cres)
    plen = nth(1, cres)
    pvec = nth(2, cres)
    rels = nth(3, cres)
    sdefs = nth(4, cres)
    cvbase = al_wrap((vbase + pos0a))
    gtbl1 = xa_par_shift_defs(sdefs, cvbase, nth(1, sst))
    acc1 = (acc0a if al_num_eq(plen, 0) else cons([pvec, plen, rels, cvbase], acc0a))
    return [al_wrap((pos0a + cpos)), gtbl1, acc1]

# Compile forms through the AIR AArch64 backend with full flags plus `--profile`, `--check-contracts`, and `--trace`.
# !caps: (!jit !io !try)
def xa_compile_air_a64_to_elf_full_prof(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn):
    return xa_be_a64_build_elf_from_air_opts(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn)

# Compile forms through the AIR AArch64 backend into an AArch64 ELF64 binary with full option flags.
# !caps: (!jit !io !try)
def xa_compile_air_a64_to_elf_full(forms, caps_str, shk, pure, o2):
    return xa_be_a64_build_elf_from_air(forms, caps_str, shk, pure, o2)

# Compile forms through the AIR AArch64 backend into a packed AArch64 ELF64 binary.
# !caps: (!jit !io !try)
def xa_compile_air_a64_to_elf_packed(forms):
    return xa_be_a64_compile_elf_packed(forms)

# Compile forms at `-O2` through the AIR AArch64 backend into a packed shaken AArch64 ELF64 binary.
# !caps: (!jit !io !try)
def xa_compile_air_a64_to_elf_o2(forms):
    return xa_compile_air_a64_to_elf_full(forms, "all", True, True, True)

# Compile forms through the AIR AArch64 backend and serialize the ELF64 binary to hex (string or chunk list).
# !caps: (!jit !io !try)
def xa_compile_air_a64_to_elf(forms):
    packed = xa_compile_air_a64_to_elf_packed(forms)
    return xa_chunks_to_hex_safe(tail(packed))

# Emit an 8-byte-aligned tagged static heap string object (header tag 16) for M4b runtime diagnostic messages.
def xa_air_m4b_data_tstr(lbl, sval, acc):
    slen = al_len(sval)
    rawlen = (17 + slen)
    pad8 = xa_align8_pad(rawlen)
    aligned = (rawlen + pad8)
    hdr = ((aligned * 256) + 16)
    zpad = (1 + pad8)
    return xa_asm(acc, align8(), label(lbl), quad_data(hdr), quad_data(slen), ascii(sval), zero_bytes(zpad))

# Emit static builtin closure objects (`rt_clo_*`) referenced by the program or runtime in M4b `.data`.
def xa_air_m4b_data_bclos(refs, tbl, acc):
    if (refs is None):
        return acc
    else:
        clbl = head(refs)
        hit = xa_sb_get(clbl, tbl)
        if (hit is None):
            return xa_air_m4b_data_bclos(tail(refs), tbl, acc)
        else:
            spec = tail(hit)
            flbl = nth(0, spec)
            arity = nth(1, spec)
            return xa_air_m4b_data_bclos(tail(refs), tbl, xa_rt_data_bclo(clbl, flbl, arity, acc))

# Emit a labeled zero-initialized byte block of size `n` in M4b `.data`.
def xa_air_m4b_data_z(lbl, n, acc):
    return xa_asm(acc, label(lbl), zero_bytes(n))

# Emit all mutable runtime global scalars, spinlocks, actor/pool/networking state, and CLI option slots for M4b.
def xa_air_m4b_rt_data_scalars(acc):
    __th_1 = acc
    __th_2 = xa_rt_data_q("rt_cli_argc", 0, __th_1)
    __th_3 = xa_rt_data_q("rt_cli_argv", 0, __th_2)
    __th_4 = xa_rt_data_q("rt_cli_envp", 0, __th_3)
    __th_5 = xa_rt_data_q("rt_main_stk_limit", 0, __th_4)
    __th_6 = xa_rt_data_q("rt_const_frozen", 0, __th_5)
    __th_7 = xa_rt_data_q("rt_perm_lock", 0, __th_6)
    __th_8 = xa_rt_data_q("rt_perm_ptr", 0, __th_7)
    __th_9 = xa_rt_data_q("rt_perm_end", 0, __th_8)
    __th_10 = xa_rt_data_q("rt_sym_lock", 0, __th_9)
    __th_11 = xa_rt_data_q("rt_hash_seed", 0, __th_10)
    __th_12 = xa_rt_data_q("rt_semi_size", 33554432, __th_11)
    __th_13 = xa_rt_data_q("rt_multicore_active", 0, __th_12)
    __th_14 = xa_rt_data_q("rt_weak_swept", 0, __th_13)
    __th_15 = xa_rt_data_q("rt_node_id", 0, __th_14)
    __th_16 = xa_rt_data_q("rt_next_local_id", 2, __th_15)
    __th_17 = xa_rt_data_q("rt_actor_lock", 0, __th_16)
    __th_18 = xa_rt_data_q("rt_mon_fl_lock", 0, __th_17)
    __th_19 = xa_rt_data_q("rt_mon_freelist", 0, __th_18)
    __th_20 = xa_rt_data_q("rt_msg_slab_lock", 0, __th_19)
    __th_21 = xa_rt_data_q("rt_msg_slab_head", 0, __th_20)
    __th_22 = xa_rt_data_q("rt_msg_slab_cnt", 0, __th_21)
    __th_23 = xa_rt_data_q("rt_xf_blk_lock", 0, __th_22)
    __th_24 = xa_air_m4b_data_z("rt_xf_blk_head", 40, __th_23)
    __th_25 = xa_air_m4b_data_z("rt_xf_blk_cnt", 40, __th_24)
    __th_26 = xa_rt_data_q("rt_dead_thr_lock", 0, __th_25)
    __th_27 = xa_rt_data_q("rt_dead_thr_head", 0, __th_26)
    __th_28 = xa_rt_data_q("rt_pool_lock", 0, __th_27)
    __th_29 = xa_rt_data_q("rt_pool_inited", 0, __th_28)
    __th_30 = xa_rt_data_q("rt_pool_nworkers", 0, __th_29)
    __th_31 = xa_rt_data_q("rt_pool_wake_seq", 0, __th_30)
    __th_32 = xa_rt_data_q("rt_pool_l0_lock", 0, __th_31)
    __th_33 = xa_rt_data_q("rt_pool_l0_job", 0, __th_32)
    __th_34 = xa_rt_data_q("rt_pool_l0_gen", 0, __th_33)
    __th_35 = xa_rt_data_q("rt_pool_l0_done", 0, __th_34)
    __th_36 = xa_rt_data_q("rt_pool_l0_scratch", 0, __th_35)
    __th_37 = xa_rt_data_q("rt_pool_l1_lock", 0, __th_36)
    __th_38 = xa_rt_data_q("rt_pool_l1_job", 0, __th_37)
    __th_39 = xa_rt_data_q("rt_pool_l1_done", 0, __th_38)
    __th_40 = xa_rt_data_q("rt_pool_l1_helpers", 0, __th_39)
    __th_41 = xa_rt_data_q("rt_pool_fut_lock", 0, __th_40)
    __th_42 = xa_rt_data_q("rt_pool_fut_ring", 0, __th_41)
    __th_43 = xa_rt_data_q("rt_pool_fut_head", 0, __th_42)
    __th_44 = xa_rt_data_q("rt_pool_fut_tail", 0, __th_43)
    __th_45 = xa_rt_data_q("rt_peer_lock", 0, __th_44)
    __th_46 = xa_rt_data_q("rt_listen_fd", -1, __th_45)
    __th_47 = xa_rt_data_q("rt_listen_port", 0, __th_46)
    __th_48 = xa_rt_data_q("rt_tcp_conn_cnt", 0, __th_47)
    __th_49 = xa_rt_data_q("rt_remote_pend", 0, __th_48)
    __th_50 = xa_rt_data_q("rt_cpend_next", 0, __th_49)
    __th_51 = xa_rt_data_q("rt_hs_next", 0, __th_50)
    __th_52 = xa_rt_data_q("rt_ux_fd_lock", 0, __th_51)
    __th_53 = xa_rt_data_q("rt_ux_fd_generation", 0, __th_52)
    __th_54 = xa_rt_data_q("rt_shm_generation", 0, __th_53)
    __th_55 = xa_rt_data_q("rt_proc_lock", 0, __th_54)
    __th_56 = xa_rt_data_q("rt_proc_generation", 0, __th_55)
    __th_57 = xa_rt_data_q("rt_rl_stdin_poison", 0, __th_56)
    __th_58 = xa_rt_data_q("rt_opt_sbworker", 0, __th_57)
    __th_59 = xa_rt_data_q("m4b_opt_call_cstr", 0, __th_58)
    __th_60 = xa_rt_data_q("m4b_opt_out_cstr", 0, __th_59)
    __th_61 = xa_rt_data_q("m4b_opt_outelf_cstr", 0, __th_60)
    __th_62 = xa_rt_data_q("m4b_opt_outelfhex_cstr", 0, __th_61)
    __th_63 = xa_rt_data_q("m4b_opt_jit_cstr", 0, __th_62)
    __th_64 = xa_rt_data_q("m4b_opt_bench", 0, __th_63)
    __th_65 = xa_rt_data_q("m4b_opt_gcstats", 0, __th_64)
    __th_66 = xa_rt_data_q("m4b_opt_raw", 0, __th_65)
    __th_67 = xa_rt_data_q("m4b_opt_fmtprog", 0, __th_66)
    __th_68 = xa_rt_data_q("m4b_opt_profile", 0, __th_67)
    __th_69 = xa_rt_data_q("m4b_opt_profjson", 0, __th_68)
    __th_70 = xa_rt_data_q("m4b_opt_compd", 0, __th_69)
    __th_71 = xa_rt_data_q("m4b_opt_rinit", 0, __th_70)
    __th_72 = xa_rt_data_q("m4b_opt_rstep", 0, __th_71)
    __th_73 = xa_rt_data_q("m4b_opt_rreply", 0, __th_72)
    __th_74 = xa_rt_data_q("m4b_opt_tsep", 0, __th_73)
    __th_75 = xa_rt_data_q("m4b_opt_sfile", 0, __th_74)
    __th_76 = xa_rt_data_q("rt_has_avx2_fma", 0, __th_75)
    __th_77 = xa_rt_data_q("rt_has_sha_ni", 0, __th_76)
    __th_78 = xa_rt_data_q("rt_has_sse42", 0, __th_77)
    __th_79 = xa_rt_data_q("rt_nur_rsv_base", 0, __th_78)
    return xa_rt_data_q("rt_nur_rsv_end", 0, __th_79)

# Pack byte-addressed CLI C strings without inter-string padding; tagged diagnostics still self-align.
def xa_air_m4b_rt_data_cstrs(acc):
    __th_1 = acc
    __th_2 = xa_rt_data_packed_cstr("m4b_str_t_raw", "t", __th_1)
    __th_3 = xa_rt_data_packed_cstr("m4b_str_ok_raw", "ok", __th_2)
    __th_4 = xa_rt_data_packed_cstr("m4b_str_err_raw", "err", __th_3)
    __th_5 = xa_rt_data_packed_cstr("m4b_cstr_xa_cli_main", "xa-cli-main", __th_4)
    __th_6 = xa_rt_data_packed_cstr(
        "m4b_msg_init_oom",
        "Out of memory: cannot map the GC heap (try a smaller --gc-size)\n",
        __th_5
    )
    __th_7 = xa_rt_data_packed_cstr("m4b_fl_dashdash", "--", __th_6)
    __th_8 = xa_rt_data_packed_cstr("m4b_fl_gcsize", "--gc-size", __th_7)
    __th_9 = xa_rt_data_packed_cstr("m4b_fl_gcthresh", "--gc-thresh", __th_8)
    __th_10 = xa_rt_data_packed_cstr("m4b_fl_gcs", "-s", __th_9)
    __th_11 = xa_rt_data_packed_cstr("m4b_fl_sbworker", "--sandbox-worker", __th_10)
    __th_12 = xa_rt_data_packed_cstr("m4b_fl_call", "--call", __th_11)
    __th_13 = xa_rt_data_packed_cstr("m4b_fl_arg", "--arg", __th_12)
    __th_14 = xa_rt_data_packed_cstr("m4b_fl_intarg", "--int-arg", __th_13)
    __th_15 = xa_rt_data_packed_cstr("m4b_fl_args", "--args", __th_14)
    __th_16 = xa_rt_data_packed_cstr("m4b_fl_filearg", "--file-arg", __th_15)
    __th_17 = xa_rt_data_packed_cstr("m4b_fl_filearg2", "--file-arg2", __th_16)
    __th_18 = xa_rt_data_packed_cstr("m4b_fl_alnfilearg", "--aln-file-arg", __th_17)
    __th_19 = xa_rt_data_packed_cstr("m4b_fl_alnmanifest", "--aln-manifest", __th_18)
    __th_20 = xa_rt_data_packed_cstr("m4b_fl_out", "--out", __th_19)
    __th_21 = xa_rt_data_packed_cstr("m4b_fl_outelf", "--out-elf", __th_20)
    __th_22 = xa_rt_data_packed_cstr("m4b_fl_outelfhex", "--out-elf-hex", __th_21)
    __th_23 = xa_rt_data_packed_cstr("m4b_fl_jitaln", "--jit-aln", __th_22)
    __th_24 = xa_rt_data_packed_cstr("m4b_fl_bench", "--bench", __th_23)
    __th_25 = xa_rt_data_packed_cstr("m4b_fl_gcstats", "--gc-stats", __th_24)
    __th_26 = xa_rt_data_packed_cstr("m4b_fl_raw", "--raw", __th_25)
    __th_27 = xa_rt_data_packed_cstr("m4b_fl_fmtprog", "--format-program", __th_26)
    __th_28 = xa_rt_data_packed_cstr("m4b_fl_profile", "--profile", __th_27)
    __th_29 = xa_rt_data_packed_cstr("m4b_fl_profjson", "--profile-json", __th_28)
    __th_30 = xa_rt_data_packed_cstr("m4b_fl_compd", "--compile-daemon", __th_29)
    __th_31 = xa_rt_data_packed_cstr("m4b_fl_rinit", "--repl-init", __th_30)
    __th_32 = xa_rt_data_packed_cstr("m4b_fl_rstep", "--repl-step", __th_31)
    __th_33 = xa_rt_data_packed_cstr("m4b_fl_rreply", "--repl-reply", __th_32)
    __th_34 = xa_rt_data_packed_cstr("m4b_fl_tsep", "--turn-sep", __th_33)
    __th_35 = xa_rt_data_packed_cstr("m4b_fl_sfile", "--script-file", __th_34)
    __th_36 = xa_rt_data_packed_cstr("m4b_env_no_shani", "ALIEN_NO_SHA_NI=", __th_35)
    __th_37 = xa_air_m4b_data_tstr("m4b_msg_bad_try", "xa-try expects a 0-arg function\n", __th_36)
    __th_38 = xa_air_m4b_data_tstr("m4b_msg_sb_try", "xa-try is not available inside a sandbox", __th_37)
    __th_39 = xa_air_m4b_data_tstr("m4b_msg_bad_ret", "return-val outside catch-return\n", __th_38)
    __th_40 = xa_air_m4b_data_tstr("m4b_msg_bad_call", "Unknown exported function\n", __th_39)
    __th_41 = xa_air_m4b_data_tstr("m4b_msg_bad_cli", "Invalid CLI option\n", __th_40)
    __th_42 = xa_air_m4b_data_tstr("m4b_msg_nl", "\n", __th_41)
    __th_43 = xa_air_m4b_data_tstr("m4b_msg_dot", ".", __th_42)
    __th_44 = xa_air_m4b_data_tstr("m4b_msg_bench_pfx", "BENCH_MS=", __th_43)
    __th_45 = xa_air_m4b_data_tstr("m4b_msg_gc_pfx", "GC_COLLECTIONS=", __th_44)
    __th_46 = xa_air_m4b_data_tstr("m4b_msg_gc_peak", " PEAK_LIVE=", __th_45)
    __th_47 = xa_air_m4b_data_tstr("m4b_msg_gc_alloc", " ALLOC_BYTES=", __th_46)
    __th_48 = xa_air_m4b_data_tstr("m4b_msg_gc_minor", " MINOR=", __th_47)
    __th_49 = xa_air_m4b_data_tstr("m4b_msg_gc_major", " MAJOR=", __th_48)
    return xa_air_m4b_data_tstr("m4b_msg_gc_wswept", " WEAK_SWEPT=", __th_49)

# Emit NUL-terminated symbol-name C-strings (`rt_js_<idx>`) for the M4b W^X JIT symbol table.
def xa_air_m4b_rt_jsym_strs(syms, idx, acc):
    if (syms is None):
        return acc
    else:
        return xa_air_m4b_rt_jsym_strs(tail(syms), (idx + 1), xa_rt_data_cstr(("rt_js_" + str(idx)), head(syms), acc))

# Emit `(name-ptr, symbol-addr)` entries terminated by `(0, 0)` for `rt_jit_symtab`.
def xa_air_m4b_rt_jsym_ents(syms, idx, acc):
    if (syms is None):
        return xa_asm(acc, quad_data(0), quad_data(0))
    else:
        lbl = ("rt_js_" + str(idx))
        return xa_asm(acc, quad_label(lbl), quad_label(head(syms)), xa_air_m4b_rt_jsym_ents(tail(syms), (idx + 1)))

# Emit the `rt_jit_symtab` lookup table: an `__xa_arch_x64_air` sentinel entry (routing `xa-jit-compile` to the
# AIR x86-64 JIT) then `(name-ptr, addr)` entries for every linkable M4b runtime symbol.
def xa_air_m4b_rt_symtab_onto(jit_syms, acc):
    if (jit_syms is None):
        return xa_asm(acc, label("rt_jit_symtab"), quad_data(0), quad_data(0))
    else:
        acc1 = xa_asm(acc, label("rt_js_arch"), ascii("__xa_arch_x64_air"), zero_bytes(1), align8())
        __th_1 = acc1
        __th_2 = xa_air_m4b_rt_jsym_strs(jit_syms, 0, __th_1)
        __th_3 = xa_asm_lbl("rt_jit_symtab", __th_2)
        __th_4 = xa_op1("quad-label", "rt_js_arch", __th_3)
        __th_5 = xa_op1("quad-data", 1, __th_4)
        return xa_air_m4b_rt_jsym_ents(jit_syms, 0, __th_5)

# Emit a bare label pseudo-instruction `(0 nm)` onto an IR accumulator (pipeline helper).
def xa_asm_lbl(nm, acc):
    return cons([0, nm], acc)

# Record all string-named label definitions from an IR data list into an assembler label table.
def xa_air_m4b_collect_data_lbls(xs, tbl):
    if (xs is None):
        return tbl
    else:
        f = head(xs)
        if (pairp(f) and al_equal(head(f), 0) and stringp(nth(1, f))):
            return xa_air_m4b_collect_data_lbls(tail(xs), xa_lbl_put(nth(1, f), True, tbl))
        else:
            return xa_air_m4b_collect_data_lbls(tail(xs), tbl)

# Assemble the complete M4b runtime `.data` section: GC root ranges, hash buckets, scalars, strings, builtin closures, and JIT symtab.
def xa_air_m4b_rt_data_opts(bclo_refs, jit_syms):
    __th_1 = xa_asm(
        None,
        align8(),
        label("rt_static_roots_start"),
        label("rt_val_t"),
        quad_data(7),
        label("rt_val_empty_str"),
        quad_data(7),
        label("rt_user_cli_list"),
        quad_data(7),
        label("rt_cli_call_args"),
        quad_data(7),
        label("rt_ffi_state_root"),
        quad_data(7),
        label("rt_static_roots_end"),
        label("rt_str_empty"),
        quad_data(6160),
        quad_data(0),
        quad_data(0),
        label("m4b_bench_ts0"),
        zero_bytes(16),
        label("m4b_bench_ts1"),
        zero_bytes(16),
        label("rt_sym_buckets"),
        zero_bytes(8),
        label("rt_actor_buckets"),
        zero_bytes(8192),
        label("rt_pool_l0_inline_job"),
        zero_bytes(2112),
        label("rt_pool_l1_inline_job"),
        zero_bytes(320),
        label("rt_peer_buckets"),
        zero_bytes(2048),
        label("rt_conn_pend"),
        zero_bytes(2048),
        label("rt_hs_slots"),
        zero_bytes(256),
        label("rt_unix_fd_tab"),
        zero_bytes(32768),
        label("rt_shm_tab"),
        zero_bytes(2048),
        label("rt_proc_tab"),
        zero_bytes(2048),
        label("rt_mmap_tab"),
        zero_bytes(8208),
        label("rt_uring_tab"),
        zero_bytes(8208),
        align8(),
        label("m4b_shani_shuf"),
        xa_rt_act_emit_u32s_onto([66051, 67438087, 134810123, 202182159]),
        label("m4b_shani_k32"),
        xa_rt_act_emit_u32s_onto(xa_rt_act_sha_k_list()),
        align8()
    )
    __th_2 = xa_air_m4b_rt_data_scalars(__th_1)
    __th_3 = xa_air_m4b_rt_data_cstrs(__th_2)
    __th_4 = xa_air_m4b_data_bclos(bclo_refs, xa_air_rt_bclo_table(), __th_3)
    __th_5 = xa_air_m4b_rt_symtab_onto(jit_syms, __th_4)
    return reverse(__th_5)

# Emit the PAL-only `.data` globals (tracked perm slabs, --lib lifecycle and library-thread state, pool worker
# handle table, init error buffer) appended only to relocatable x86-64-linux objects: static zero-libc ELF binaries
# never reference them, and the 8 KiB Darwin futex table is never needed on Linux.
def xa_air_m4b_rt_data_pal():
    return reverse(
        (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        (
                                            lambda __th_5:
                                                (
                                                    lambda __th_6:
                                                        (
                                                            lambda __th_7:
                                                                (
                                                                    lambda __th_8:
                                                                        (
                                                                            lambda __th_9:
                                                                                (
                                                                                    lambda __th_10:
                                                                                        (
                                                                                            lambda __th_11:
                                                                                                (
                                                                                                    lambda __th_12:
                                                                                                        (
                                                                                                            lambda __th_13:
                                                                                                                (
                                                                                                                    lambda __th_14:
                                                                                                                        xa_air_m4b_data_z("rt_lib_init_errbuf", 256, __th_14)
                                                                                                                )(xa_air_m4b_data_z("rt_lib_pool_thr", 128, __th_13))
                                                                                                        )(xa_rt_data_q("rt_has_fsgsbase", 0, __th_12))
                                                                                                )(xa_rt_data_q("rt_lib_orphan_msgs", 0, __th_11))
                                                                                        )(xa_rt_data_q("rt_pool_stop", 0, __th_10))
                                                                                )(xa_rt_data_q("rt_lib_stopping", 0, __th_9))
                                                                        )(xa_rt_data_q("rt_lib_thr_live", 0, __th_8))
                                                                )(xa_rt_data_q("rt_lib_tc_key", 0, __th_7))
                                                        )(xa_rt_data_q("rt_lib_tc_count", 0, __th_6))
                                                )(xa_rt_data_q("rt_lib_init_owner", 0, __th_5))
                                        )(xa_rt_data_q("rt_lib_err_active", 0, __th_4))
                                )(xa_rt_data_q("rt_lib_init_state", 0, __th_3))
                        )(xa_rt_data_q("rt_lib_lifecycle_lock", 0, __th_2))
                )(xa_rt_data_q("rt_perm_chunk_head", 0, __th_1))
        )(xa_asm(None, align8()))
    )

# PAL-only `.data` globals of a relocatable x86-64 object for target descriptor td: xa-air-m4b-rt-data-pal plus, on
# Windows, the 8 KiB rt_pal_futex_table that holds all Win32 PAL state (SRW locks, condition variables, fd table).
def xa_air_m4b_rt_data_pal_for(td):
    if ((not (td is None)) and al_truthy(xa_air_rt_target_windows_p(td))):
        return xa_append_fast(
            xa_air_m4b_rt_data_pal(),
            reverse(xa_air_m4b_data_z("rt_pal_futex_table", 8192, xa_asm(None, align8())))
        )
    else:
        return xa_air_m4b_rt_data_pal()

