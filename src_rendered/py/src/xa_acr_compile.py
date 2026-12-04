# [Alien pure view (python) | 25 fns, 0 structs | 7 effectful]
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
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
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Look up a statically named handwritten ASM root entry (name ptypes rtypes) in roots, or nil.
# local
def xa_acr_c_asm_root(roots, name):
    if (roots is None):
        return None
    elif al_equal(name, head(head(roots))):
        return head(roots)
    else:
        return xa_acr_c_asm_root(tail(roots), name)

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

# Check a lowered call or tailcall against declared handwritten ASM root signatures.
# local
def xa_acr_c_asm_sig_ok(args, rets, table, roots):
    root = xa_acr_c_asm_root(roots, xa_air_v_callee_name(args))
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
def xa_acr_c_check_asm_insts(is_, i, n, table, roots):
    if (i >= n):
        return True
    else:
        ins = xa_air_v_inst_at(is_, i)
        op = xa_air_inst_op(ins)
        if (al_truthy(xa_air_v_any_call_op_p(op)) and
            (not al_truthy(xa_acr_c_asm_sig_ok(xa_air_inst_args(ins), xa_acr_param_types(xa_air_inst_dsts(ins), None), table, roots)))):
            raise RuntimeError(("acr-compile: ASM call signature mismatch: " + xa_air_v_callee_name(xa_air_inst_args(ins))))
        else:
            return xa_acr_c_check_asm_insts(is_, al_wrap((i + 1)), n, table, roots)

# Walk all blocks and tailcall terminators of one AIR-L function to verify ASM root signatures.
# local
def xa_acr_c_check_asm_blocks(bs, i, n, table, rets, roots):
    if (i >= n):
        return True
    else:
        b = xa_air_v_blk_at(bs, i)
        is_ = xa_air_blk_insts(b)
        term = xa_air_blk_term(b)
        op = xa_air_term_op(term)
        xa_acr_c_check_asm_insts(is_, 0, xa_air_v_ninsts(is_), table, roots)
        if ((al_equal(op, "tailcall.rt") or al_equal(op, "tailcall") or al_equal(op, "tailcall.u")) and
            (not al_truthy(xa_acr_c_asm_sig_ok(xa_air_term_args(term), rets, table, roots)))):
            raise RuntimeError(("acr-compile: ASM tailcall signature mismatch: " + xa_air_v_callee_name(xa_air_term_args(term))))
        else:
            return xa_acr_c_check_asm_blocks(bs, al_wrap((i + 1)), n, table, rets, roots)

# Check every lowered optional runtime routine against declared handwritten ASM root signatures.
# local
def xa_acr_c_check_asm_calls(fs, roots):
    if (fs is None):
        return True
    else:
        f = head(fs)
        bs = xa_air_fn_blocks(f)
        xa_acr_c_check_asm_blocks(bs, 0, xa_air_v_nblks(bs), xa_air_fn_valtbl(f), xa_air_fn_rets(f), roots)
        return xa_acr_c_check_asm_calls(tail(fs), roots)

# Optimize one compiled x86-64 user function IR list using -O2 or module-configured peephole rules.
# local
def xa_acr_c_peephole(ir_list, cmod, o2_p):
    if al_truthy(o2_p):
        return xa_peephole_o2(ir_list)
    else:
        return xa_peephole_for_mod(ir_list, cmod)

# Run post-RA preemption CFG verification on one user function IR list when preempt-p is truthy.
# local
def xa_acr_c_verify_user_ir(fname, ir_list, jtbl_map, preempt_p):
    if (preempt_p is None):
        return True
    else:
        vr = xa_acr_verify_post_ra_cfg_opts(fname, ir_list, jtbl_map)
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
        add = (8 if (al_equal(op, 18) or al_equal(op, 20)) else (nth(2, ins) if (al_equal(op, 12) and al_equal(nth(1, ins), 4) and numberp(nth(2, ins)) and (nth(2, ins) > 0)) else ((0 - nth(2, ins)) if (al_equal(op, 11) and al_equal(nth(1, ins), 4) and numberp(nth(2, ins)) and (nth(2, ins) < 0)) else ((0 - nth(3, ins)) if (al_equal(op, 14) and
            al_equal(nth(1, ins), 4) and
            al_equal(nth(2, ins), 4) and
            numberp(nth(3, ins)) and
            (nth(3, ins) < 0)) else (16 if (al_equal(op, 31) and al_equal(nth(1, ins), 4)) else 0)))))
        return xa_acr_c_frame_bytes(tail(ir_list), (acc + add))

# Larger of the running maximum frame claim `mf` and the claim of one compiled function IR list.
# local
def xa_acr_c_max_frame(mf, ir_list):
    fb = xa_acr_c_frame_bytes(ir_list, 8)
    if (fb > mf):
        return fb
    else:
        return mf

# Compile non-top user AIR-L functions through stock xa-be-x64-compile-fn, verify post-RA CFG,
# peephole-optimize, and stream into sst; returns (cmod sst max-frame-bytes).
# local
def xa_acr_c_compile_user_fns(funcs, fn_lbl_map, data_map, cmod, o2_p, preempt_p, sst, mf):
    if (funcs is None):
        return [cmod, sst, mf]
    else:
        afn = head(funcs)
        fname = xa_air_fn_name(afn)
        old_data = xa_cmod_xcmdata(cmod)
        res = xa_be_x64_compile_fn(afn, fn_lbl_map, data_map, cmod, None)
        if al_truthy(xa_air_err_p(res)):
            raise RuntimeError(tail(res))
        else:
            payload = tail(res)
            ir_list = nth(0, payload)
            new_cmod = nth(1, payload)
            opt = xa_acr_c_peephole(ir_list, new_cmod, o2_p)
            jtbl_map = (
                xa_acr_extract_jtbls(xa_cmod_xcmdata(new_cmod), old_data, None, {})
                if al_truthy(preempt_p)
                else None
            )
            xa_acr_c_verify_user_ir(fname, opt, jtbl_map, preempt_p)
            return xa_acr_c_compile_user_fns(tail(funcs), fn_lbl_map, data_map, xa_cmod_upd(new_cmod, _code, None), o2_p, preempt_p, xa_stream_add_fn_ir(opt, 4194304, sst), xa_acr_c_max_frame(mf, opt))

# Compile separated top-init user AIR-L functions through stock xa-be-x64-compile-fn, verify post-RA CFG,
# and collect peepholed IR lists while accumulating interned literals in cmod; returns (cmod irs max-frame-bytes).
# local
def xa_acr_c_compile_top_fns(funcs, fn_lbl_map, data_map, cmod, o2_p, preempt_p, acc, mf):
    if (funcs is None):
        return [cmod, reverse(acc), mf]
    else:
        afn = head(funcs)
        fname = xa_air_fn_name(afn)
        old_data = xa_cmod_xcmdata(cmod)
        res = xa_be_x64_compile_fn(afn, fn_lbl_map, data_map, cmod, None)
        if al_truthy(xa_air_err_p(res)):
            raise RuntimeError(tail(res))
        else:
            payload = tail(res)
            ir_list = nth(0, payload)
            new_cmod = nth(1, payload)
            opt = xa_acr_c_peephole(ir_list, new_cmod, o2_p)
            jtbl_map = (
                xa_acr_extract_jtbls(xa_cmod_xcmdata(new_cmod), old_data, None, {})
                if al_truthy(preempt_p)
                else None
            )
            xa_acr_c_verify_user_ir(fname, opt, jtbl_map, preempt_p)
            return xa_acr_c_compile_top_fns(tail(funcs), fn_lbl_map, data_map, xa_cmod_upd(new_cmod, _code, None), o2_p, preempt_p, cons(opt, acc), xa_acr_c_max_frame(mf, opt))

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
        xa_acr_rt_asm_ir(),
        xa_append_fast(xa_acr_reactor_x64_asm_ir(), xa_acr_c_legacy_epoll_wait_asm())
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
        xa_append_fast(xa_acr_dio_data_ir(), xa_append_fast(xa_acr_reactor_data_ir(), xa_acr_par_data_ir()))
    )
    all_dlbls = xa_append_fast(
        xa_acr_rt_data_labels(),
        xa_append_fast(
            xa_acr_dio_data_labels(),
            xa_append_fast(xa_acr_reactor_data_labels(), xa_acr_par_data_labels())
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
# Rejects JIT-host programs fail-closed, runs audit/rewrite + preemption poll pass, live-lowers the
# validated ACR runtime manifest, tree-shakes stock runtime via merged refs, verifies every user
# function post-RA CFG when preempt-p is truthy, and emits extended static .data.
# local
# !caps: (!jit !io !try)
def xa_acr_compile_user_forms(forms, o2_p, preempt_p):
    s1 = xa_air_m4b_stage1_user(forms, "all", True, True, o2_p)
    top_fn = nth(0, s1)
    fn_lbl_map0 = nth(1, s1)
    cmod0b = nth(2, s1)
    data_map = nth(3, s1)
    lmod0 = nth(4, s1)
    uses_jit_p = nth(5, s1)
    bclo_refs0 = nth(6, s1)
    if al_truthy(uses_jit_p):
        raise RuntimeError("acr-compile: JIT-host compilation is not supported by the ACR runtime")
    else:
        pass_res = xa_acr_audit_and_rewrite_mod(lmod0, cmod0b, bclo_refs0, preempt_p)
        lmod1 = nth(0, pass_res)
        bclo_refs1 = nth(1, pass_res)
        fn_lbl_map = xa_acr_par_bclo_fn_lbls(xa_acr_reactor_bclo_fn_lbls(xa_acr_dio_bclo_fn_lbls(xa_acr_rt_bclo_fn_lbls(fn_lbl_map0))))
        man = xa_acr_c_full_manifest()
        vr = xa_acr_validate_manifest(man)
        if (not al_truthy(xa_acr_ok_p(vr))):
            raise RuntimeError(tail(vr))
        elif (not (xa_acr_man_bridge_map(man) is None)):
            raise RuntimeError("acr-compile: unexpected bridge-map in bundled ACR runtime manifest")
        else:
            vv = tail(vr)
            opt_data = nth(0, vv)
            opt_rforms = nth(1, vv)
            opt_sigs = nth(2, vv)
            opt_lbls = nth(3, vv)
            asm_norm = nth(4, vv)
            data_norm = nth(5, vv)
            stock_raw = xa_air_rt_full_raw_and_lbl_map()
            merged_sigs = xa_acr_merge_map(opt_sigs, nth(2, stock_raw))
            merged_lbls = xa_acr_merge_map(opt_lbls, nth(3, stock_raw))
            opt_fns0 = xa_air_rt_lower_routines(opt_rforms, "x86-64", merged_sigs)
            opt_fns = xa_air_l_fix_effects_opts(opt_fns0, True)
            _asm_ok = xa_acr_c_check_asm_calls(opt_fns, xa_acr_man_asm_roots(man))
            opt_lmod = xa_air_mk_mod(xa_acr_man_name(man), opt_data, opt_fns, ["privileged"])
            ver = xa_air_verify_mod_opts(opt_lmod, True)
            if (nth(0, ver) is None):
                raise RuntimeError(("acr-compile: optional AIR verification failed: " + xa_be_x64_join_errs(nth(1, ver))))
            else:
                user_lfuncs = xa_air_mod_funcs(lmod1)
                u_refs0 = xa_air_rt_shake_scan_mod_fns(user_lfuncs, None)
                u_refs1 = xa_air_rt_shake_scan_mod_fns(opt_fns, u_refs0)
                asm_refs = xa_acr_rt_stock_asm_refs()
                u_refs = (u_refs1 if (asm_refs is None) else xa_append_fast(asm_refs, u_refs1))
                s2 = xa_air_m4b_stage2_rt_from_refs(u_refs, cmod0b, None, bclo_refs1, None, None)
                cmod0d = nth(0, s2)
                sst2 = nth(1, s2)
                bclo_refs = nth(2, s2)
                opt_dm = xa_be_x64_build_data_map_loop(opt_data, {})
                opr = xa_air_compile_fns_loop(opt_fns, merged_lbls, opt_dm, cmod0d, None, sst2)
                cmod_opt = xa_cmod_upd(head(opr), _code, None)
                sst_opt0 = tail(opr)
                sst_opt = (sst_opt0 if (asm_norm is None) else xa_stream_add_ir(asm_norm, 4194304, sst_opt0))
                f_sp = xa_air_split_top_fn(user_lfuncs, top_fn, xa_cmod_xcmfuns(cmod_opt), None, None)
                fpr = xa_acr_c_compile_user_fns(head(f_sp), fn_lbl_map, data_map, cmod_opt, o2_p, preempt_p, sst_opt, 0)
                cmod1 = xa_cmod_upd(nth(0, fpr), _code, None)
                sst3 = nth(1, fpr)
                tpr = xa_acr_c_compile_top_fns(tail(f_sp), fn_lbl_map, data_map, cmod1, o2_p, preempt_p, None, nth(2, fpr))
                ipr = xa_air_m4b_compile_init_program(nth(0, tpr), top_fn, sst3)
                modf = head(ipr)
                sstf = xa_air_stream_irs(nth(1, tpr), tail(ipr))
                bclo_refs_f = xa_air_m4b_merge_bclos(bclo_refs, xa_air_rt_collect_bclo_refs(None, modf))
                rtdata0 = xa_air_m4b_rt_data_opts(bclo_refs_f, None)
                mf = nth(2, tpr)
                rtdata = (
                    rtdata0
                    if (data_norm is None)
                    else xa_append_fast(rtdata0, cons([xa_op_id("align8")], xa_acr_c_patch_max_frame(data_norm, mf, None)))
                )
                udata = xa_build_user_data(modf)
                return xa_stream_finish_elf_opts(sstf, rtdata, udata, 0, None)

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
# local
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

# Run all ACR compiler self-tests (manifest validation, ASM signatures, runtime, dirty-io, reactor, pass,
# par, and the green-stack frame-guard accounting).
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
    return "acr-selftest-all ok (8/8)"

