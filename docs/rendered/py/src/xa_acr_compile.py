# [Alien pure view (python) | 38 fns, 0 structs | 10 effectful]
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
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Verify lowered SSA argument types match the exact expected native ABI parameter types.
# local
def xa_acr_c_asm_args_match(args, types, table):
    if (args is None):
        return al_bool((types is None))
    elif (types is None):
        return None
    elif al_equal(xa_air_v_op_type(head(args), table), head(types)):
        return xa_acr_c_asm_args_match(tail(args), tail(types), table)
    else:
        return None

# Check a lowered call or tailcall against the indexed handwritten ASM root signature map.
# local
def xa_acr_c_asm_sig_ok(args, rets, table, roots_m):
    root = xa_sb_get_val(xa_air_v_callee_name(args), roots_m)
    return (
        True
        if (root is None)
        else (
            xa_acr_c_asm_args_match(tail(args), nth(1, root), table)
            if al_equal(nth(2, root), rets)
            else None
        )
    )

# Walk all instructions in one AIR-L block and fail closed on any ASM root signature mismatch.
# local
def xa_acr_c_check_asm_insts(is_, i, n, table, roots_m):
    if (i >= n):
        return True
    else:
        ins = xa_air_v_inst_at(is_, i)
        op = xa_air_inst_op(ins)
        if (al_truthy(xa_air_v_any_call_op_p(op)) and
            (not al_truthy(xa_acr_c_asm_sig_ok(xa_air_inst_args(ins), xa_acr_param_types(xa_air_inst_dsts(ins), None), table, roots_m)))):
            raise RuntimeError(("acr-compile: ASM call signature mismatch: " + xa_air_v_callee_name(xa_air_inst_args(ins))))
        else:
            return xa_acr_c_check_asm_insts(is_, al_wrap((i + 1)), n, table, roots_m)

# Walk all blocks and tailcall terminators of one AIR-L function to verify ASM root signatures.
# local
def xa_acr_c_check_asm_blocks(bs, i, n, table, rets, roots_m):
    if (i >= n):
        return True
    else:
        b = xa_air_v_blk_at(bs, i)
        is_ = xa_air_blk_insts(b)
        term = xa_air_blk_term(b)
        op = xa_air_term_op(term)
        xa_acr_c_check_asm_insts(is_, 0, xa_air_v_ninsts(is_), table, roots_m)
        if ((al_equal(op, "tailcall.rt") or al_equal(op, "tailcall") or al_equal(op, "tailcall.u")) and
            (not al_truthy(xa_acr_c_asm_sig_ok(xa_air_term_args(term), rets, table, roots_m)))):
            raise RuntimeError(("acr-compile: ASM tailcall signature mismatch: " + xa_air_v_callee_name(xa_air_term_args(term))))
        else:
            return xa_acr_c_check_asm_blocks(bs, al_wrap((i + 1)), n, table, rets, roots_m)

# Walk every lowered optional runtime routine against the indexed handwritten ASM root map.
# local
def xa_acr_c_check_asm_calls_m(fs, roots_m):
    if (fs is None):
        return True
    else:
        f = head(fs)
        bs = xa_air_fn_blocks(f)
        xa_acr_c_check_asm_blocks(bs, 0, xa_air_v_nblks(bs), xa_air_fn_valtbl(f), xa_air_fn_rets(f), roots_m)
        return xa_acr_c_check_asm_calls_m(tail(fs), roots_m)

# Check every lowered optional runtime routine against declared handwritten ASM root signatures.
# local
def xa_acr_c_check_asm_calls(fs, roots):
    return xa_acr_c_check_asm_calls_m(fs, xa_acr_index_asm_roots(roots, {}))

# Optimize one compiled x86-64 user function IR list, matching stock non-sandbox -O2 peephole quality.
# local
def xa_acr_c_peephole(ir_list, cmod, o2_p):
    if (al_truthy(o2_p) or (xa_cmod_sandbox_p(cmod) is None)):
        return xa_peephole_o2(ir_list)
    else:
        return xa_peephole_for_mod(ir_list, cmod)

# Verify post-RA CFG directly on the numeric peephole output; the public entry still normalizes symbolic fixtures.
# local
def xa_acr_c_verify_user_ir(fname, ir_list, jtbl_map, preempt_p):
    if (preempt_p is None):
        return True
    else:
        vr = xa_acr_verify_post_ra_cfg_norm(fname, ir_list, jtbl_map)
        if (pairp(vr) and al_truthy(head(vr))):
            return True
        else:
            raise RuntimeError(("acr-compile: post-RA CFG verification failed in " + fname))

# Conservative upper bound on the stack bytes one compiled x86-64 function claims below its entry rsp: the return
# address plus every push / push-i, `sub rsp, +k`, `add rsp, -k`, `lea rsp, [rsp - k]`, and 16 bytes for `and rsp`.
# Sizes the green-stack guard margin so no guarded entry can step a frame over the guard page (rt_acr_ensure_sched).
# local
def xa_acr_c_frame_bytes(ir_list, acc):
    if (ir_list is None):
        return acc
    else:
        ins = head(ir_list)
        op = (head(ins) if pairp(ins) else -1)
        add = (lambda __xar_k: (8 if al_equal(__xar_k, 18) or al_equal(__xar_k, 20) else ((lambda k: (k if (al_equal(nth(1, ins), 4) and numberp(k) and (k > 0)) else 0))(nth(2, ins)) if al_equal(__xar_k, 12) else ((
            lambda k:
                ((0 - k) if (al_equal(nth(1, ins), 4) and numberp(k) and (k < 0)) else 0)
        )(nth(2, ins)) if al_equal(__xar_k, 11) else ((
            lambda k:
                (
                    (0 - k)
                    if (al_equal(nth(1, ins), 4) and al_equal(nth(2, ins), 4) and numberp(k) and (k < 0))
                    else 0
                )
        )(nth(3, ins)) if al_equal(__xar_k, 14) else ((16 if al_equal(nth(1, ins), 4) else 0) if al_equal(__xar_k, 31) else 0))))))(op)
        return xa_acr_c_frame_bytes(tail(ir_list), (acc + add))

# Larger of the running maximum frame claim `mf` and the claim of one compiled function IR list.
# local
def xa_acr_c_max_frame(mf, ir_list):
    fb = xa_acr_c_frame_bytes(ir_list, 8)
    if (fb > mf):
        return fb
    else:
        return mf

# Compile and check one function with a pre-allocated RA target before handing IR to either assembler path.
# local
def xa_acr_c_compile_one(afn, fn_lbl_map, data_map, cmod, o2_p, preempt_p, target):
    old_data = xa_cmod_xcmdata(cmod)
    res = xa_be_x64_compile_fn_with_tgt(
        afn,
        fn_lbl_map,
        data_map,
        cmod,
        None,
        al_bool((not (xa_cmod_sandbox_p(cmod) is None))),
        target
    )
    if al_truthy(xa_air_err_p(res)):
        raise RuntimeError(tail(res))
    else:
        payload = tail(res)
        new_cmod = nth(1, payload)
        opt = xa_acr_c_peephole(head(payload), new_cmod, o2_p)
        jtbl_map = (
            xa_acr_extract_jtbls(xa_cmod_xcmdata(new_cmod), old_data, None, {})
            if al_truthy(preempt_p)
            else None
        )
        xa_acr_c_verify_user_ir(xa_air_fn_name(afn), opt, jtbl_map, preempt_p)
        return cons(opt, xa_par_reset_code(new_cmod))

# Stream checked non-top user definitions sequentially, retaining their maximum frame claim.
# local
def xa_acr_c_compile_user_fns_seq(funcs, fn_lbl_map, data_map, cmod, o2_p, preempt_p, target, sst, mf):
    if (funcs is None):
        return [cmod, sst, mf]
    else:
        r = xa_acr_c_compile_one(head(funcs), fn_lbl_map, data_map, cmod, o2_p, preempt_p, target)
        ir = head(r)
        return xa_acr_c_compile_user_fns_seq(tail(funcs), fn_lbl_map, data_map, tail(r), o2_p, preempt_p, target, xa_stream_add_fn_ir(ir, 4194304, sst), xa_acr_c_max_frame(mf, ir))

# Compile, verify post-RA CFG, and stream one parallel worker's chunk of ACR user functions.
# local
def xa_acr_c_par_compile_user_loop(funcs, fn_lbl_map, data_map, mod, o2_p, preempt_p, target, sst, sdefs, mf):
    if (funcs is None):
        return [mod, sst, sdefs, mf]
    else:
        r = xa_acr_c_compile_one(head(funcs), fn_lbl_map, data_map, mod, o2_p, preempt_p, target)
        opt = head(r)
        nmod = tail(r)
        streamed = xa_par_stream_fn(opt, sst, sdefs)
        return xa_acr_c_par_compile_user_loop(tail(funcs), fn_lbl_map, data_map, nmod, o2_p, preempt_p, target, head(streamed), tail(streamed), xa_acr_c_max_frame(mf, opt))

# Parallel x86-64 ACR user codegen worker returning a 16-byte-aligned packed chunk plus its max frame claim.
def xa_acr_c_par_compile_user_chunk(task):
    base_id = nth(0, task)
    chunk_funcs = nth(1, task)
    mod1b = nth(2, task)
    fn_lbl_map = nth(3, task)
    data_map = nth(4, task)
    o2_p = nth(5, task)
    preempt_p = nth(6, task)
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
    res = xa_acr_c_par_compile_user_loop(chunk_funcs, fn_lbl_map, data_map, m0, o2_p, preempt_p, target, xa_stream_new(0, None), None, 0)
    mf_mod = nth(0, res)
    csst = nth(1, res)
    sdefs = nth(2, res)
    chunk_mf = nth(3, res)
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
        xa_cmod_xcmcold(mf_mod),
        xa_cmod_xcmsymord(mf_mod),
        xa_cmod_xcmstrord(mf_mod),
        xa_cmod_xcmbigord(mf_mod),
        xa_cmod_xcmquos(mf_mod),
        xa_cmod_xcmdata(mf_mod),
        chunk_mf
    ]

# Fold the maximum frame byte claim across all parallel x86-64 worker chunk results.
# local
def xa_acr_c_fold_chunk_mf(res_vec, i, n, mf):
    if (i >= n):
        return mf
    else:
        cmf = nth(11, al_at(res_vec, i))
        return xa_acr_c_fold_chunk_mf(res_vec, al_wrap((i + 1)), n, (cmf if (cmf > mf) else mf))

# Compile and post-RA verify non-top user functions using parallel pmap-vec workers when >= 16 functions exist.
# local
def xa_acr_c_compile_user_fns(funcs, mod_data, fn_lbl_map, data_map, cmod, o2_p, preempt_p, sst, mf):
    n_fns = xa_list_len(funcs)
    if ((n_fns >= 16) and (xa_cmod_sandbox_p(cmod) is None)):
        cmodp = xa_air_preintern_data_loop(mod_data, cmod)
        cmodw = xa_air_strip_cmod_worker(cmodp, xa_cmod_xcmprof(cmodp))
        nworkers = (8 if (n_fns >= 32) else 4)
        id0 = xa_cmod_xcmid(cmodp)
        tasks = xa_air_split_chunks_rr(funcs, nworkers, id0, 10000000, cmodw, fn_lbl_map, data_map, o2_p, preempt_p)
        res_vec = pmap_vec(xa_acr_c_par_compile_user_chunk, tasks)
        mf1 = xa_acr_c_fold_chunk_mf(res_vec, 0, al_len(res_vec), mf)
        pos0 = head(sst)
        pad0 = xa_align16_pad(pos0)
        pos0a = al_wrap((pos0 + pad0))
        acc0a = xa_push_nops(pad0, nth(2, sst))
        merged = xa_par_merge_chunks_opts(
            res_vec,
            0,
            cmodp,
            4194304,
            pos0a,
            nth(1, sst),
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
        return [head(merged), tail(merged), mf1]
    else:
        return xa_acr_c_compile_user_fns_seq(funcs, fn_lbl_map, data_map, cmod, o2_p, preempt_p, xa_air_ra_target_x64(), sst, mf)

# Compile shaken optional ACR runtime routines in parallel via pmap-vec when >= 16 routines survive.
# local
def xa_acr_c_compile_opt_fns(opt_fns, opt_data, merged_lbls, opt_dm, cmod0d, sst2):
    n_opt = xa_list_len(opt_fns)
    if ((n_opt >= 16) and (xa_cmod_sandbox_p(cmod0d) is None)):
        cmodp = xa_air_preintern_data_loop(opt_data, cmod0d)
        cmodw = xa_air_strip_cmod_worker(cmodp, xa_cmod_xcmprof(cmodp))
        nworkers = (8 if (n_opt >= 32) else 4)
        id0 = xa_cmod_xcmid(cmodp)
        tasks = xa_air_split_chunks_rr(opt_fns, nworkers, id0, 10000000, cmodw, merged_lbls, opt_dm, None, None)
        res_vec = pmap_vec(xa_air_par_compile_chunk, tasks)
        pos0 = head(sst2)
        pad0 = xa_align16_pad(pos0)
        pos0a = al_wrap((pos0 + pad0))
        acc0a = xa_push_nops(pad0, nth(2, sst2))
        return xa_par_merge_chunks_opts(
            res_vec,
            0,
            cmodp,
            4194304,
            pos0a,
            nth(1, sst2),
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
        return xa_air_compile_fns_loop(opt_fns, merged_lbls, opt_dm, cmod0d, None, sst2)

# Collect sequential top-init IR while retaining its contribution to the frame guard.
# local
def xa_acr_c_compile_top_fns(funcs, fn_lbl_map, data_map, cmod, o2_p, preempt_p, target, acc, mf):
    if (funcs is None):
        return [cmod, reverse(acc), mf]
    else:
        r = xa_acr_c_compile_one(head(funcs), fn_lbl_map, data_map, cmod, o2_p, preempt_p, target)
        ir = head(r)
        return xa_acr_c_compile_top_fns(tail(funcs), fn_lbl_map, data_map, tail(r), o2_p, preempt_p, target, cons(ir, acc), xa_acr_c_max_frame(mf, ir))

# Rewrite the normalized ACR .data so the quad after (label "acr_max_frame") holds `mf`; fails closed when the
# label or its quad is missing (the runtime would otherwise size the guard margin for a zero-byte frame).
# local
def xa_acr_c_patch_max_frame(xs, mf, acc):
    if (xs is None):
        raise RuntimeError("acr-compile: acr_max_frame missing from the ACR runtime .data")
    elif (pairp(head(xs)) and
        al_equal(head(head(xs)), 0) and
        al_equal(nth(1, head(xs)), "acr_max_frame")):
        if (pairp(tail(xs)) and pairp(head(tail(xs))) and al_equal(head(head(tail(xs))), 46)):
            return xa_append_fast(reverse(acc), cons(head(xs), cons([46, mf], tail(tail(xs)))))
        else:
            raise RuntimeError("acr-compile: acr_max_frame is not followed by a quad")
    else:
        return xa_acr_c_patch_max_frame(tail(xs), mf, cons(head(xs), acc))

# Filter out legacy rt_acr_epoll_wait_fd from dirty-io forms (replaced by acr-reactor.aln).
def xa_acr_c_drop_dio_epoll_forms(forms, acc):
    if (forms is None):
        return reverse(acc)
    else:
        f = head(forms)
        is_ep = (
            pairp(f) and
            (
                al_equal(xa_air_rt_kw_str(head(f)), "routine") and
                (pairp(tail(f)) and al_equal(nth(1, f), "rt_acr_epoll_wait_fd"))
            )
        )
        return xa_acr_c_drop_dio_epoll_forms(tail(forms), (acc if al_truthy(is_ep) else cons(f, acc)))

# Filter out legacy rt_acr_epoll_wait_fd from dirty-io expected-sigs (replaced by acr-reactor.aln).
def xa_acr_c_drop_dio_epoll_sigs(sigs, acc):
    if (sigs is None):
        return reverse(acc)
    else:
        s = head(sigs)
        return xa_acr_c_drop_dio_epoll_sigs(tail(sigs), (acc if al_equal(head(s), "rt_acr_epoll_wait_fd") else cons(s, acc)))

# Emit legacy x86-64 rt_acr_sys_epoll_wait stub solely to satisfy dead op 9 in untouched acr-dirty-io.aln.
# local
def xa_acr_c_legacy_epoll_wait_asm():
    return reverse(xa_asm(None, label("rt_acr_sys_epoll_wait"), mov_rr(10, 1), mov_ri(0, 232), syscall(), ret()))

# Construct the combined ACR runtime + dirty I/O + epoll reactor + par manifest for x86-64 compilation.
# local
def xa_acr_c_full_manifest():
    return xa_acr_c_full_manifest_r15(None)

# Build the x86-64 ACR manifest; r15-p selects the tc-r15 (x86-64 Android) context switch and poll, which never
# touch %gs, FSGSBASE or arch_prctl, in place of the GS-based Linux ones, and the Android reactor stubs (io_uring and
# epoll_pwait2 return -ENOSYS without a syscall).
# local
def xa_acr_c_full_manifest_r15(r15_p):
    dio_forms = xa_acr_c_drop_dio_epoll_forms(xa_acr_dio_forms(), None)
    dio_sigs = xa_acr_c_drop_dio_epoll_sigs(xa_acr_dio_expected_sigs(), None)
    all_forms = xa_append_fast(
        xa_acr_rt_forms(),
        xa_append_fast(dio_forms, xa_append_fast(xa_acr_reactor_forms(), xa_acr_par_forms()))
    )
    all_sigs = xa_append_fast(
        xa_acr_rt_expected_sigs(),
        xa_append_fast(dio_sigs, xa_append_fast(xa_acr_reactor_expected_sigs(), xa_acr_par_expected_sigs()))
    )
    all_asm = xa_append_fast(
        (xa_acr_rt_asm_ir_r15() if al_truthy(r15_p) else xa_acr_rt_asm_ir()),
        xa_append_fast(
            (xa_acr_reactor_x64_asm_ir_android() if al_truthy(r15_p) else xa_acr_reactor_x64_asm_ir()),
            xa_acr_c_legacy_epoll_wait_asm()
        )
    )
    all_roots = xa_append_fast(
        xa_acr_rt_asm_roots(),
        xa_append_fast(
            xa_acr_reactor_asm_roots(),
            [["rt_acr_sys_epoll_wait", ["i64", "i64", "i64", "i64"], ["i64"]]]
        )
    )
    all_data = xa_append_fast(
        xa_acr_rt_data_ir(),
        xa_append_fast(
            xa_acr_dio_data_ir(),
            xa_append_fast(
                xa_acr_reactor_data_ir(),
                xa_append_fast(xa_acr_par_data_ir(), xa_acr_uring_data_ir())
            )
        )
    )
    all_dlbls = xa_append_fast(
        xa_acr_rt_data_labels(),
        xa_append_fast(
            xa_acr_dio_data_labels(),
            xa_append_fast(
                xa_acr_reactor_data_labels(),
                xa_append_fast(xa_acr_par_data_labels(), xa_acr_uring_data_labels())
            )
        )
    )
    all_relocs = xa_append_fast(
        xa_acr_rt_reloc_targets(),
        xa_append_fast(
            xa_acr_dio_reloc_targets(),
            xa_append_fast(xa_acr_reactor_reloc_targets(), xa_acr_par_reloc_targets())
        )
    )
    return xa_acr_mk_manifest(
        "xa_acr_runtime_dio_reactor_par",
        all_forms,
        all_sigs,
        None,
        all_asm,
        all_roots,
        all_data,
        all_dlbls,
        all_relocs
    )

# Compile user forms with the bundled ACR green-actor runtime into a packed static ELF64 binary.
# Runs the shared ACR front half (stage 1, fail-closed JIT-host rejection, audit/rewrite + preemption poll pass),
# live-lowers only the reachable routines of the validated ACR runtime manifest, tree-shakes stock runtime via
# merged refs, verifies every user function post-RA CFG when preempt-p is truthy, and emits extended static .data.
# local
# !caps: (!jit !io !try)
def xa_acr_compile_user_forms(forms, o2_p, preempt_p):
    fr = xa_acr_front(
        forms,
        o2_p,
        preempt_p,
        "acr-compile: JIT-host compilation is not supported by the ACR runtime"
    )
    top_fn = nth(0, fr)
    fn_lbl_map0 = nth(1, fr)
    cmod0b = nth(2, fr)
    data_map = nth(3, fr)
    lmod1 = nth(4, fr)
    bclo_refs1 = nth(5, fr)
    fn_lbl_map = xa_acr_par_bclo_fn_lbls(xa_acr_reactor_bclo_fn_lbls(xa_acr_dio_bclo_fn_lbls(xa_acr_rt_bclo_fn_lbls(fn_lbl_map0))))
    man = xa_acr_c_full_manifest()
    manifest = xa_acr_prepare_manifest(man)
    stock_raw = tail(manifest)
    vr = head(manifest)
    if (not al_truthy(xa_acr_ok_p(vr))):
        raise RuntimeError(tail(vr))
    elif (not (xa_acr_man_bridge_map(man) is None)):
        raise RuntimeError("acr-compile: unexpected bridge-map in bundled ACR runtime manifest")
    else:
        vv = tail(vr)
        opt_data = nth(0, vv)
        opt_rforms0 = nth(1, vv)
        opt_sigs = nth(2, vv)
        opt_lbls = nth(3, vv)
        asm_norm = nth(4, vv)
        data_norm0 = nth(5, vv)
        user_lfuncs = xa_air_mod_funcs(lmod1)
        u_refs0 = xa_air_rt_shake_scan_mod_fns(user_lfuncs, None)
        opt_user_refs = (u_refs0 if (bclo_refs1 is None) else xa_rev_prepend(bclo_refs1, u_refs0))
        asm_opt_refs = xa_acr_scan_x64_asm_refs(asm_norm, None)
        shaken = xa_acr_shake_opt_bundle(opt_rforms0, data_norm0, asm_opt_refs, opt_user_refs, fn_lbl_map, "x86-64")
        opt_rforms = nth(0, shaken)
        data_norm = nth(1, shaken)
        merged_sigs = xa_acr_merge_map(opt_sigs, nth(2, stock_raw))
        merged_lbls = xa_acr_merge_map(opt_lbls, nth(3, stock_raw))
        opt_fns0 = xa_air_rt_lower_routines(opt_rforms, "x86-64", merged_sigs)
        opt_fns = xa_air_l_fix_effects_opts(opt_fns0, True)
        _asm_ok = xa_acr_c_check_asm_calls(opt_fns, xa_acr_man_asm_roots(man))
        opt_lmod = xa_air_mk_mod(xa_acr_man_name(man), opt_data, opt_fns, ["privileged"])
        ver = xa_acr_verify_mod_par(opt_lmod, True)
        if (nth(0, ver) is None):
            raise RuntimeError(("acr-compile: optional AIR verification failed: " + xa_be_x64_join_errs(nth(1, ver))))
        else:
            u_refs1 = xa_air_rt_shake_scan_mod_fns(opt_fns, u_refs0)
            asm_refs = xa_acr_rt_stock_asm_refs()
            u_refs = (u_refs1 if (asm_refs is None) else xa_append_fast(asm_refs, u_refs1))
            s2 = xa_air_m4b_stage2_rt_from_refs(u_refs, cmod0b, None, bclo_refs1, None, None)
            cmod0d = nth(0, s2)
            sst2 = nth(1, s2)
            bclo_refs = nth(2, s2)
            opt_dm = xa_be_x64_build_data_map_loop(opt_data, {})
            opr = xa_acr_c_compile_opt_fns(opt_fns, opt_data, merged_lbls, opt_dm, cmod0d, sst2)
            cmod_opt = xa_cmod_upd(head(opr), _code, None)
            sst_opt0 = tail(opr)
            sst_opt = (sst_opt0 if (asm_norm is None) else xa_stream_add_ir(asm_norm, 4194304, sst_opt0))
            f_sp = xa_air_split_top_fn(user_lfuncs, top_fn, xa_cmod_xcmfuns(cmod_opt), None, None)
            fpr = xa_acr_c_compile_user_fns(head(f_sp), xa_air_mod_data(lmod1), fn_lbl_map, data_map, cmod_opt, o2_p, preempt_p, sst_opt, 0)
            cmod1 = xa_cmod_upd(nth(0, fpr), _code, None)
            sst3 = nth(1, fpr)
            tpr = xa_acr_c_compile_top_fns(tail(f_sp), fn_lbl_map, data_map, cmod1, o2_p, preempt_p, xa_air_ra_target_x64(), None, nth(2, fpr))
            ipr = xa_air_m4b_compile_init_program(nth(0, tpr), top_fn, sst3)
            modf = head(ipr)
            sstf = xa_air_stream_irs(nth(1, tpr), tail(ipr))
            bclo_refs_f = xa_air_m4b_merge_bclos(bclo_refs, xa_air_rt_collect_bclo_refs(None, modf))
            rtdata0 = xa_air_m4b_rt_data_opts(bclo_refs_f, None)
            mf = nth(2, tpr)
            data_split = xa_acr_uring_split_data(data_norm)
            rtdata = xa_append_fast(
                rtdata0,
                cons([xa_op_id("align8")], xa_acr_c_patch_max_frame(head(data_split), mf, None))
            )
            udata = xa_append_fast(xa_build_user_data(modf), tail(data_split))
            return xa_stream_finish_elf_opts(sstf, rtdata, udata, 0, None)

# Compile user AIR-L functions to peepholed x86-64 IR lists for target td (tc-r15 register target), verifying the
# post-RA preemption CFG when preempt-p is set. Returns (list cmod irs-rev max-frame-bytes).
# local
def xa_acr_x64_obj_compile_user(funcs, fn_lbl_map, data_map, cmod, preempt_p, ra_tgt, td, irs, mf):
    if (funcs is None):
        return [cmod, irs, mf]
    else:
        afn = head(funcs)
        old_data = xa_cmod_xcmdata(cmod)
        res = xa_be_x64_compile_fn_td(afn, fn_lbl_map, data_map, cmod, None, None, ra_tgt, td)
        if al_truthy(xa_air_err_p(res)):
            raise RuntimeError(tail(res))
        else:
            payload = tail(res)
            new_cmod = nth(1, payload)
            ir = xa_peephole_for_mod(nth(0, payload), new_cmod)
            jtbl_map = (
                xa_acr_extract_jtbls(xa_cmod_xcmdata(new_cmod), old_data, None, {})
                if al_truthy(preempt_p)
                else None
            )
            xa_acr_c_verify_user_ir(xa_air_fn_name(afn), ir, jtbl_map, preempt_p)
            return xa_acr_x64_obj_compile_user(tail(funcs), fn_lbl_map, data_map, xa_cmod_upd(new_cmod, _code, None), preempt_p, ra_tgt, td, cons(ir, irs), xa_acr_c_max_frame(mf, ir))

# Point the tc-r15 x86-64 `<pfx>alien_lib_shutdown` lifecycle wrapper (jmp, op 7) at rt_acr_lib_shutdown, which fails
# closed with -1 once detached ACR threads started.
def xa_acr_lib_shutdown_gate_x64(ir, acc):
    if (ir is None):
        return reverse(acc)
    elif al_equal(head(ir), [7, "rt_lib_shutdown"]):
        return xa_acr_lib_shutdown_gate_x64(tail(ir), cons([7, "rt_acr_lib_shutdown"], acc))
    else:
        return xa_acr_lib_shutdown_gate_x64(tail(ir), cons(head(ir), acc))

# Compile user Alien forms with the x86-64 ACR runtime into a relocatable ELF64 .o for x86-64-linux-android: tc-r15
# TC register (zero %gs / FSGSBASE / arch_prctl), the Linux epoll reactor over raw syscalls, every scheduler,
# reactor, dirty-I/O and node thread started by Bionic pthread_create through the machine-level tc-r15 trampoline.
# Mirrors xa-acr-compile-a64-obj-td (optional routine shaking, post-RA CFG checks, acr_max_frame patch) and
# xa-obj-finish-x64 (object layout, .bss split); nursery-bytes sizes the main TC nursery of an executable.
# !caps: (!jit !io !try)
def xa_acr_compile_x64_obj_td(forms, td, o2_p, preempt_p, lib_p, lib_pfx, nursery_bytes):
    td1 = (xa_tgt_lookup(td) if stringp(td) else td)
    _tchk = (raise_err(("acr-compile-x64-obj: unknown target: " + str(td))) if (td1 is None) else True)
    _achk = (
        True
        if (al_truthy(xa_tgt_x64_p(td1)) and al_truthy(xa_tgt_android_p(td1)))
        else raise_err(("acr-compile-x64-obj: not an x86-64 Android target: " + str(td)))
    )
    pfx = (lib_pfx if stringp(lib_pfx) else "")
    s1 = xa_air_m4b_stage1_user_mt(
        forms,
        "all",
        True,
        True,
        o2_p,
        xa_mt_opts_mk(td1, True, lib_p, pfx, None, None)
    )
    top_fn = nth(0, s1)
    fn_lbl_map0 = nth(1, s1)
    cmod0b = nth(2, s1)
    data_map = nth(3, s1)
    lmod0 = nth(4, s1)
    uses_jit_p = nth(5, s1)
    bclo_refs0 = nth(6, s1)
    if al_truthy(uses_jit_p):
        raise RuntimeError("acr-compile-x64-obj: JIT-host compilation is not supported by the ACR runtime")
    else:
        pass_res = xa_acr_audit_and_rewrite_mod(lmod0, cmod0b, bclo_refs0, preempt_p)
        lmod1 = nth(0, pass_res)
        bclo_refs1 = nth(1, pass_res)
        fn_lbl_map = xa_acr_par_bclo_fn_lbls(xa_acr_reactor_bclo_fn_lbls(xa_acr_dio_bclo_fn_lbls(xa_acr_rt_bclo_fn_lbls(fn_lbl_map0))))
        man = xa_acr_c_full_manifest_r15(True)
        manifest = xa_acr_prepare_manifest(man)
        stock_raw = tail(manifest)
        vr = head(manifest)
        if (not al_truthy(xa_acr_ok_p(vr))):
            raise RuntimeError(tail(vr))
        elif (not (xa_acr_man_bridge_map(man) is None)):
            raise RuntimeError("acr-compile-x64-obj: unexpected bridge-map in bundled ACR runtime manifest")
        else:
            vv = tail(vr)
            opt_data = nth(0, vv)
            opt_rforms0 = nth(1, vv)
            opt_sigs = nth(2, vv)
            opt_lbls = nth(3, vv)
            asm_norm = nth(4, vv)
            data_norm0 = nth(5, vv)
            user_lfuncs = xa_air_mod_funcs(lmod1)
            u_refs0 = xa_air_rt_shake_scan_mod_fns(user_lfuncs, None)
            opt_user_refs0 = (u_refs0 if (bclo_refs1 is None) else xa_rev_prepend(bclo_refs1, u_refs0))
            opt_user_refs = (cons("rt_acr_lib_shutdown", opt_user_refs0) if al_truthy(lib_p) else opt_user_refs0)
            asm_opt_refs = xa_acr_scan_x64_asm_refs(asm_norm, None)
            shaken = xa_acr_shake_opt_bundle(opt_rforms0, data_norm0, asm_opt_refs, opt_user_refs, fn_lbl_map, td1)
            opt_rforms = nth(0, shaken)
            data_norm = nth(1, shaken)
            merged_sigs = xa_acr_merge_map(opt_sigs, nth(2, stock_raw))
            merged_lbls = xa_acr_merge_map(opt_lbls, nth(3, stock_raw))
            opt_fns0 = xa_air_rt_lower_routines(opt_rforms, td1, merged_sigs)
            opt_fns = xa_air_l_fix_effects_opts(opt_fns0, True)
            _asm_ok = xa_acr_c_check_asm_calls(opt_fns, xa_acr_man_asm_roots(man))
            opt_lmod = xa_air_mk_mod(xa_acr_man_name(man), opt_data, opt_fns, ["privileged"])
            ver = xa_acr_verify_mod_par(opt_lmod, True)
            _ver = (
                raise_err(("acr-compile-x64-obj: optional AIR verification failed: " + xa_be_x64_join_errs(nth(1, ver))))
                if (nth(0, ver) is None)
                else True
            )
            ra_tgt = xa_air_ra_target_for_x64_td(td1)
            cmod0p = xa_air_preintern_data_loop(xa_air_mod_data(lmod1), cmod0b)
            ur = xa_acr_x64_obj_compile_user(user_lfuncs, fn_lbl_map, data_map, cmod0p, preempt_p, ra_tgt, td1, None, 0)
            cmod0c = nth(0, ur)
            u_irs = reverse(nth(1, ur))
            mf = nth(2, ur)
            bclo_tbl = xa_air_rt_bclo_table()
            bclo_refs2 = xa_air_m4b_merge_bclos(bclo_refs1, xa_air_rt_collect_bclo_refs(opt_lmod, cmod0c))
            bclo_flbls = xa_be_a64_collect_bclo_flbls(bclo_refs2, bclo_tbl, None)
            u_refs1 = xa_air_rt_shake_scan_mod_fns(opt_fns, u_refs0)
            asm_refs = xa_acr_rt_stock_asm_refs()
            u_refs = (u_refs1 if (asm_refs is None) else xa_append_fast(asm_refs, u_refs1))
            ffi = xa_cmod_ffi(cmod0b)
            exts = (head(ffi) if pairp(ffi) else None)
            exps = (tail(ffi) if pairp(ffi) else None)
            cbs = xa_ffi_collect_callbacks(cmod0b)
            has_ffi = (
                al_bool((not (exps is None))) or
                (al_bool((not (exts is None))) or al_bool((not (cbs is None))))
            )
            extra_roots = xa_append_fast(u_refs, xa_obj_rt_roots_for(cmod0c, lib_p, has_ffi, bclo_flbls))
            rt_pr = xa_air_rt_shaken_mod_and_lbl_map_opts(td1, None, extra_roots, None)
            rt_mod = head(rt_pr)
            rt_lbl_map = tail(rt_pr)
            bclo_refs3 = xa_air_m4b_merge_bclos(bclo_refs2, xa_air_rt_collect_bclo_refs(rt_mod, cmod0c))
            rt_mod_data = xa_air_mod_data(rt_mod)
            rt_dm = xa_air_build_data_map_loop(rt_mod_data, {})
            cmod0r = xa_air_preintern_data_loop(rt_mod_data, cmod0c)
            pswap = xa_obj_x64_android_pthread_swap(True, xa_air_mod_funcs(rt_mod))
            rr = xa_obj_x64_compile_fns_td(head(pswap), rt_lbl_map, rt_dm, cmod0r, ra_tgt, td1, None)
            cmod1 = head(rr)
            rt_irs = tail(rr)
            opt_dm = xa_air_build_data_map_loop(opt_data, {})
            cmod1p = xa_air_preintern_data_loop(opt_data, cmod1)
            or1 = xa_obj_x64_compile_fns_td(opt_fns, merged_lbls, opt_dm, cmod1p, ra_tgt, td1, None)
            cmod2 = head(or1)
            opt_irs = tail(or1)
            ipr = xa_obj_x64_init_program_ir_opts(cmod2, top_fn, True)
            modf = head(ipr)
            init_ir = tail(ipr)
            bclo_refs = xa_air_m4b_merge_bclos(bclo_refs3, xa_air_rt_collect_bclo_refs(None, modf))
            t0 = xa_air_m4b_tramp_clo_ir_opts(None, True)
            t1 = xa_air_m4b_tramp_try_unwind_ir_td(t0, True, (lib_p if al_truthy(lib_p) else has_ffi))
            t2 = xa_air_m4b_tramp_par_sb_ir_td(t1, True, True)
            tramp_ir = xa_append_fast(reverse(xa_air_m4b_tramp_shani_ir(t2)), tail(pswap))
            exp_ir = xa_be_x64_emit_export_c_tramps_td(exps, pfx, td1, fn_lbl_map, lib_p, user_lfuncs, u_irs)
            cb_ir = xa_be_x64_emit_callback_tramps(xa_obj_norm_cbs_for_x64_loop(cbs, None), td1, fn_lbl_map)
            sa_p = xa_obj_sa_anchor_p(lib_p, exps, cbs)
            cb_enter_ir = (xa_obj_x64_standalone_cb_enter_ir(True) if al_truthy(sa_p) else None)
            main_ir0 = (
                None
                if al_truthy(lib_p)
                else xa_be_x64_emit_x64_c_main_td(xa_obj_pick_entry_lbl(fn_lbl_map), td1, nursery_bytes)
            )
            entry_ir = (xa_acr_lib_shutdown_gate_x64(xa_be_x64_emit_lib_lifecycle_wrappers_td(pfx, td1), None) if al_truthy(lib_p) else (xa_obj_x64_sa_anchor_main(main_ir0) if al_truthy(sa_p) else main_ir0))
            code_all = xa_obj_flatten_irs_rev(
                [
                    entry_ir,
                    cb_enter_ir,
                    exp_ir,
                    cb_ir,
                    tramp_ir,
                    asm_norm,
                    xa_obj_flatten_irs_rev(rt_irs, None),
                    xa_obj_flatten_irs_rev(opt_irs, None),
                    xa_obj_flatten_irs_rev(u_irs, None),
                    init_ir
                ],
                None
            )
            rt_split = xa_rt_bss_split(
                xa_append_fast(xa_air_m4b_rt_data_opts(bclo_refs, None), xa_air_m4b_rt_data_pal_for(td1)),
                0,
                49
            )
            rt_bss_labels = tail(tail(rt_split))
            data_split = xa_acr_uring_split_data(data_norm)
            acr_data = cons(
                [xa_op_id("align8")],
                xa_acr_c_patch_max_frame(head(data_split), (mf if (mf > 4096) else 4096), None)
            )
            udata0 = xa_build_user_data(modf)
            udata = xa_append_fast(
                (xa_append_fast(udata0, xa_obj_x64_sa_anchor_data()) if al_truthy(sa_p) else udata0),
                tail(data_split)
            )
            ncode = xa_norm_insts(code_all)
            ndata = xa_norm_insts(xa_append_fast(head(rt_split), xa_append_fast(acr_data, udata)))
            watch = xa_obj_str_set_loop(
                (xa_ffi_lifecycle_names(pfx) if al_truthy(lib_p) else ["main"]),
                xa_obj_str_set_loop(xa_obj_export_c_syms(exps, None), {})
            )
            _dup = xa_obj_x64_check_dup_labels(ndata, watch, xa_obj_x64_check_dup_labels(ncode, watch, {}))
            def_m = (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (lambda __th_3: xa_obj_x64_collect_defs(ndata, __th_3))(xa_obj_x64_collect_defs(ncode, __th_2))
                    )(xa_rt_bss_bind_labels(rt_bss_labels, 0, __th_1))
            )(map_put({}, "xa_bss_base", True))
            _xcol = xa_obj_check_extern_collisions(exts, def_m)
            ext_syms = xa_obj_x64_collect_exts(ncode, def_m, {}, None)
            acr_exts = xa_air_rt_pal_ext_names_loop(opt_rforms0, None)
            _xchk = xa_obj_check_exts(ext_syms, xa_obj_str_set_loop(acr_exts, xa_obj_allowed_exts_td(exts, td1)))
            exp_csyms = xa_obj_export_c_syms(exps, None)
            gdefs = (
                xa_append_fast(xa_ffi_lifecycle_names(pfx), exp_csyms)
                if al_truthy(lib_p)
                else cons("main", exp_csyms)
            )
            return xa_obj_elf_emit(
                xa_emit_x64_obj_bundle_opts(
                    ncode,
                    ndata,
                    head(tail(rt_split)),
                    gdefs,
                    ext_syms,
                    [
                        cons(sym("lib-p"), lib_p),
                        cons(sym("lib-pfx"), pfx),
                        cons(sym("rt-bss-labels"), rt_bss_labels),
                        cons(sym("tc-r15"), True),
                        cons(sym("win64"), None),
                        cons(sym("target"), td1)
                    ]
                )
            )

# CLI entrypoint compiling an x86-64 Android ACR source file to a relocatable ELF64 .o (tc-r15, epoll reactor,
# Bionic pthreads); --gc-size sets the executable's main nursery.
# !caps: (!io !fs !try !jit)
def xa_acr_compile_x64_obj_cli():
    av = xa_obj_cli_after_dd(sys_argv())
    defaults = map_put(map_put({}, "target", "x86-64-linux-android"), "lib-prefix", "")
    opts = xa_obj_cli_parse(av, defaults)
    tgt = opts.get("target")
    out_obj = opts.get("out-obj")
    file_path = opts.get("file")
    lib_p = al_bool((not (opts.get("lib") is None)))
    lib_pfx = opts.get("lib-prefix")
    o2 = al_bool((not (opts.get("o2") is None)))
    _chk1 = (
        True
        if (stringp(out_obj) and (al_len(out_obj) > 0))
        else raise_err("xa-acr-compile-x64-obj-cli: missing --out-obj <path.o>")
    )
    _chk2 = (
        True
        if (stringp(file_path) and (al_len(file_path) > 0))
        else raise_err("xa-acr-compile-x64-obj-cli: missing --file <path.aln>")
    )
    forms = xa_obj_read_forms_loop([file_path], None)
    nursery_bytes = xa_obj_main_nursery_bytes_td(opts.get("gc-size"), xa_tgt_lookup(tgt))
    bytes = xa_acr_compile_x64_obj_td(forms, tgt, o2, True, lib_p, lib_pfx, nursery_bytes)
    xa_obj_write_file(out_obj, bytes)
    return out_obj

# Compile user Alien forms with the preemptive ACR green-actor runtime at -O1 into a packed ELF64.
# !caps: (!jit !io !try)
def xa_acr_compile_elf_packed(forms):
    return xa_acr_compile_user_forms(forms, None, True)

# Compile user Alien forms with the preemptive ACR green-actor runtime at -O2 into a packed ELF64.
# !caps: (!jit !io !try)
def xa_acr_compile_elf_o2_packed(forms):
    return xa_acr_compile_user_forms(forms, True, True)

# Compile user Alien forms with the cooperative (no-preempt ablation) ACR runtime at -O1 into a packed ELF64.
# !caps: (!jit !io !try)
def xa_acr_compile_elf_coop_packed(forms):
    return xa_acr_compile_user_forms(forms, None, None)

# Print one self-test result line cleanly regardless of whether the check returned a string or value.
# local
# !caps: !io
def xa_acr_c_show_selftest(res):
    return print((res if stringp(res) else str(res)))

# True when the quad right after (label lbl) in normalized .data xs holds exactly v.
def xa_acr_c_quad_after_p(xs, lbl, v):
    if ((xs is None) or (tail(xs) is None)):
        return None
    elif (al_equal(head(head(xs)), 0) and al_equal(nth(1, head(xs)), lbl)):
        return (al_equal(head(head(tail(xs))), 46) and al_equal(nth(1, head(tail(xs))), v))
    else:
        return xa_acr_c_quad_after_p(tail(xs), lbl, v)

# Self-test the green-stack frame accounting behind the guard margin: pushes, `sub rsp, +k`, `add rsp, -k`,
# `lea rsp, [rsp - k]`, `and rsp`, ignoring positive stack restores, running max, and fail-closed .data patching.
# !caps: (!try)
def xa_acr_selftest_frame_guard():
    ir = [
        [0, "xfn_fg"],
        [70, 11, 504],
        [22, 4, 11],
        [5, "be", "rt_sb_stack_err"],
        [18, 5],
        [1, 5, 4],
        [20, 3],
        [18, 3],
        [20, 7],
        [12, 4, 4096],
        [11, 4, -64],
        [11, 4, 64],
        [14, 4, 4, -128],
        [14, 4, 4, 128],
        [31, 4, -16],
        [9, "rt_acr_poll"],
        [1, 4, 5],
        [19, 5],
        [21]
    ]
    fb = xa_acr_c_frame_bytes(ir, 8)
    mf = xa_acr_c_max_frame(xa_acr_c_max_frame(0, ir), [[21]])
    dn = xa_norm_insts(xa_acr_rt_data_ir())
    pd = xa_acr_c_patch_max_frame(dn, 12345, None)
    miss = xa_try((lambda : xa_acr_c_patch_max_frame([[0, "acr_other"], [46, 0]], 1, None)))
    if (not al_equal(fb, 4344)):
        raise RuntimeError(("acr-frame-guard-selftest: frame bytes " + str(fb) + " != 4344"))
    elif (not al_equal(mf, 4344)):
        raise RuntimeError(("acr-frame-guard-selftest: max frame " + str(mf) + " != 4344"))
    elif (not al_truthy(xa_acr_c_quad_after_p(pd, "acr_max_frame", 12345))):
        raise RuntimeError("acr-frame-guard-selftest: acr_max_frame was not patched")
    elif (not al_equal(xa_list_len(pd), xa_list_len(dn))):
        raise RuntimeError("acr-frame-guard-selftest: patch changed the .data length")
    elif (vecp(miss) and al_eq(al_at(miss, 0), sym("ok"))):
        raise RuntimeError("acr-frame-guard-selftest: missing acr_max_frame label accepted")
    else:
        return "acr-frame-guard-selftest ok (frame=4344, patch + fail-closed)"

# True when normalized x86-64 IR contains a raw byte run starting with the GS segment prefix (0x65, the GS poll) or
# FSGSBASE, or a `syscall` right after `mov eax, n` for n in nums.
# local
def xa_acr_x64_ir_bad_android_p(ir, nums, prev):
    if (ir is None):
        return None
    elif al_truthy((
        lambda ins:
            (
                al_bool(al_num_eq(head(ins), xa_op_id("ascii"))) and
                (
                    stringp(nth(1, ins)) and
                    (
                        al_bool((al_len(nth(1, ins)) > 0)) and
                        (
                            al_bool(al_num_eq(al_at(nth(1, ins), 0), 101)) or
                            (
                                al_bool((al_len(nth(1, ins)) > 3)) and
                                (
                                    al_bool(al_num_eq(al_at(nth(1, ins), 0), 243)) and
                                    (
                                        al_bool(al_num_eq(al_at(nth(1, ins), 2), 15)) and
                                        al_bool(al_num_eq(al_at(nth(1, ins), 3), 174))
                                    )
                                )
                            )
                        )
                    )
                )
            )
    )(head(ir))):
        return True
    elif (al_num_eq(head(head(ir)), xa_op_id("syscall")) and
        pairp(prev) and
        al_num_eq(head(prev), xa_op_id("mov-ri")) and
        al_equal(nth(1, prev), 0) and
        (not (member(nth(2, prev), nums) is None))):
        return True
    else:
        return xa_acr_x64_ir_bad_android_p(tail(ir), nums, head(ir))

# Self-test the x86-64 Android (tc-r15) ACR manifest: it validates, its handwritten IR has zero %gs / FSGSBASE bytes
# and zero arch_prctl / clone / clone3 / io_uring / epoll_pwait2 syscalls, and the Linux manifest keeps the GS poll.
# !caps: (!jit !io !try)
def xa_acr_selftest_x64_android():
    man = xa_acr_c_full_manifest_r15(True)
    vr = xa_acr_validate_manifest(man)
    asm_r15 = xa_norm_insts(xa_acr_man_extra_asm_ir(man))
    asm_lnx = xa_norm_insts(xa_acr_man_extra_asm_ir(xa_acr_c_full_manifest()))
    if (not al_truthy(xa_acr_ok_p(vr))):
        raise RuntimeError(("acr-x64-android-selftest: manifest failed: " + tail(vr)))
    elif al_truthy(xa_acr_x64_ir_bad_android_p(asm_r15, [158, 56, 435, 425, 426, 427, 441], None)):
        raise RuntimeError("acr-x64-android-selftest: tc-r15 ACR IR touches %gs/FSGSBASE or issues a seccomp-blocked syscall")
    elif (not al_truthy(xa_acr_x64_ir_bad_android_p(asm_lnx, [158], None))):
        raise RuntimeError("acr-x64-android-selftest: Linux ACR IR lost its GS poll / ARCH_SET_GS fallback (detector broken)")
    else:
        return "acr-x64-android-selftest ok (tc-r15 switch + poll, zero %gs / arch_prctl / blocked syscalls)"

# Run all ACR compiler self-tests (manifest validation, ASM signatures, runtime, dirty-io, reactor, pass,
# par, green-stack frame-guard accounting, opt-in soft-real-time QoS, and the x86-64 Android tc-r15 manifest).
# !caps: (!jit !io !try)
def xa_acr_selftest_all():
    r1 = xa_acr_selftest_manifest()
    _1 = xa_acr_c_show_selftest(r1)
    r2 = xa_acr_selftest_asm_signature()
    _2 = xa_acr_c_show_selftest(r2)
    r3 = xa_acr_selftest_runtime()
    _3 = xa_acr_c_show_selftest(r3)
    r4 = xa_acr_selftest_dirty_io()
    _4 = xa_acr_c_show_selftest(r4)
    r5 = xa_acr_selftest_reactor()
    _5 = xa_acr_c_show_selftest(r5)
    r6 = xa_acr_selftest_pass()
    _6 = xa_acr_c_show_selftest(r6)
    r7 = xa_acr_selftest_par()
    _7 = xa_acr_c_show_selftest(r7)
    r8 = xa_acr_selftest_frame_guard()
    _8 = xa_acr_c_show_selftest(r8)
    r9 = xa_acr_selftest_rt_qos()
    _9 = xa_acr_c_show_selftest(r9)
    r10 = xa_acr_selftest_x64_android()
    _10 = xa_acr_c_show_selftest(r10)
    return "acr-selftest-all ok (10/10)"

