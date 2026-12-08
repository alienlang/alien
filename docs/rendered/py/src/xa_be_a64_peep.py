# [Alien pure view (python) | 56 fns, 0 structs | 0 effectful]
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
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Encode an f64 bit pattern as the 8-bit VFP immediate of `fmov Dd, #imm`, or return -1 when it is not representable
# (the low 48 bits must be zero and the exponent must be `!b:bbbbbbbb:cd`).
def xa_be_a64_fmov_imm8(bits):
    cs = xa_be_a64_u64_chunks(bits)
    w3 = nth(3, cs)
    if (not (al_num_eq(nth(0, cs), 0) and al_num_eq(nth(1, cs), 0) and al_num_eq(nth(2, cs), 0))):
        return -1
    else:
        b = ((w3 >> 13) & 1)
        mid = ((w3 >> 6) & 255)
        nb = ((w3 >> 14) & 1)
        if (al_num_eq(mid, (255 if al_num_eq(b, 1) else 0)) and al_num_eq(nb, al_wrap((1 - b)))):
            return (al_wrap(((w3 >> 15) << 7)) | (al_wrap((b << 6)) | (al_wrap((((w3 >> 4) & 3) << 4)) | (w3 & 15))))
        else:
            return -1

# Decode the raw IEEE-754 bit pattern of an `imm-f` AIR operand payload (special names, `#x` hex, or decimal).
def xa_be_a64_imm_f_bits(a1):
    spbits = xa_be_a64_float_special_bits(a1)
    if (not (spbits is None)):
        return spbits
    elif al_truthy(xa_air_hex_imm_p(a1)):
        return xa_be_a64_parse_hex_i64(a1)
    else:
        return xa_be_a64_f64_to_bits(f64(a1))

# Scan reversed cmod data list `xs` (up to `lim` items) for an immutable 8B `xba_dfk_` pool entry matching `bits`.
# local
def xa_be_a64_find_f64_pool_lbl(xs, bits, lim):
    if ((xs is None) or (lim <= 0)):
        return None
    else:
        d0 = head(xs)
        r1 = tail(xs)
        if (pairp(d0) and
            al_eq(head(d0), 46) and
            al_equal(head(tail(d0)), bits) and
            pairp(r1) and
            pairp(head(r1)) and
            al_eq(head(head(r1)), 0) and
            stringp(head(tail(head(r1)))) and
            al_truthy((lambda p: (numberp(p) and al_bool((p >= 0))))(string_find(head(tail(head(r1))), "xba_dfk_", 0))) and
            pairp(tail(r1)) and
            al_equal(head(tail(r1)), [50])):
            return head(tail(head(r1)))
        else:
            return xa_be_a64_find_f64_pool_lbl(r1, bits, al_wrap((lim - 1)))

# Materialize f64 bits into FPR `freg` with the shortest sequence: `movi` for +0.0, one `fmov #imm8`, a deduplicated
# data-pool `adrp`+`add`+`ldr d` through GPR `tmp` when move-wide needs >= 3 insns, else move-wide + `fmov`.
def xa_be_a64_emit_f64_bits_fpr(bits, freg, tmp, st):
    imm8 = xa_be_a64_fmov_imm8(bits)
    if al_equal(bits, 0):
        return xa_be_a64_emit([sym("v-movi0"), freg], st)
    elif (imm8 >= 0):
        return xa_be_a64_emit([sym("fmov-di"), freg, imm8], st)
    elif (xa_list_len(xa_be_a64_emit_imm64_onto(tmp, bits, None)) >= 3):
        hit = xa_be_a64_find_f64_pool_lbl(xa_cmod_xcmdata(nth(2, st)), bits, 512)
        if (not (hit is None)):
            __th_1 = st
            __th_2 = xa_be_a64_emit([sym("adr-lbl"), tmp, hit], __th_1)
            return xa_be_a64_emit_load_off(sym("d"), freg, tmp, 0, 17, __th_2)
        else:
            lp = xa_be_a64_new_data_lbl("xba_dfk_", st)
            lbl = head(lp)
            st1 = tail(lp)
            cm1 = (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (lambda __th_3: xa_cmod_emit_data([46, bits], __th_3))(xa_cmod_emit_data([0, lbl], __th_2))
                    )(xa_cmod_emit_data([50], __th_1))
            )(nth(2, st1))
            __th_1 = [nth(0, st1), nth(1, st1), cm1]
            __th_2 = xa_be_a64_emit([sym("adr-lbl"), tmp, lbl], __th_1)
            return xa_be_a64_emit_load_off(sym("d"), freg, tmp, 0, 17, __th_2)
    else:
        __th_1 = st
        __th_2 = xa_be_a64_emit_imm64(tmp, bits, __th_1)
        return xa_be_a64_emit([sym("fmov-dx"), freg, tmp], __th_2)

# Load a constant AIR operand into FPR `freg`: `imm-f` payloads use `xa-be-a64-emit-f64-bits-fpr`, every other constant
# keeps the GPR staging through `tmp` + `fmov`.
def xa_be_a64_load_const_fpr(op, freg, tmp, data_map, st):
    if al_eq(xa_air_v_op_tag(op), sym("imm-f")):
        return xa_be_a64_emit_f64_bits_fpr(xa_be_a64_imm_f_bits(xa_air_v_op_arg1(op)), freg, tmp, st)
    else:
        __th_1 = st
        __th_2 = xa_be_a64_load_const_reg(op, tmp, None, data_map, __th_1)
        return xa_be_a64_emit([sym("fmov-dx"), freg, tmp], __th_2)

# True when `l.bitcast` of constant `op` into f64 location `xloc` can use the FPR constant forms: the destination is an
# FPR and the operand is raw integer bits (`imm-i`) or an `imm-f` literal.
def xa_be_a64_f64_imm_to_fpr_p(xloc, op):
    tag = xa_air_v_op_tag(op)
    a1 = xa_air_v_op_arg1(op)
    return (
        al_bool((xa_be_a64_op_fpr_id(xloc) >= 0)) and
        (
            (al_eq(tag, sym("imm-i")) and (numberp(a1) and al_bool((not f64p(a1))))) or
            al_eq(tag, sym("imm-f"))
        )
    )

# Materialize the constant f64 operand `op` straight into the FPR named by `xloc` (staging through `x16` if needed).
def xa_be_a64_emit_f64_imm_to_fpr(xloc, op, st):
    a1 = xa_air_v_op_arg1(op)
    bits = (xa_be_a64_imm_f_bits(a1) if al_eq(xa_air_v_op_tag(op), sym("imm-f")) else a1)
    return xa_be_a64_emit_f64_bits_fpr(bits, xa_be_a64_op_fpr_id(xloc), 16, st)

# Audited runtime leaves allowed inside NHR code: GC-free per `xa-be-a64-rt-nogc-p`, never arena entry/exit, never the
# variadic argv-staging ABI, and none of the helpers that read `hp`/`hl` or touch GC metadata.
def xa_be_a64_rt_nhr_p(callee):
    return (
        (
            (
                al_bool((not al_truthy(string_eq_at(callee, 0, "rt_arena_")))) and
                (
                    al_bool((not al_truthy(xa_be_a64_rt_variadic_p(callee)))) and
                    (
                        al_bool((not al_equal(callee, "rt_rem_slot"))) and
                        (
                            al_bool((not al_equal(callee, "rt_b_recv_stash_put"))) and
                            (
                                al_bool((not al_equal(callee, "rt_ffi_memset"))) and
                                (
                                    al_bool((not al_equal(callee, "rt_fatal_str"))) and
                                    (
                                        al_bool((not al_equal(callee, "rt_w1d_in_nursery"))) and
                                        (
                                            al_bool((not al_equal(callee, "rt_w1d_vec_writable"))) and
                                            (
                                                al_bool((not al_equal(callee, "rt_w1d_strbuf_writable"))) and
                                                (
                                                    al_bool((not al_equal(callee, "rt_b_fx_add"))) and
                                                    (
                                                        al_bool((not al_equal(callee, "rt_b_fx_sub"))) and
                                                        (
                                                            al_bool((not al_equal(callee, "rt_b_fx_mul"))) and
                                                            (
                                                                al_bool((not al_equal(callee, "rt_b_fx_div"))) and
                                                                al_bool((not al_equal(callee, "rt_b_fx_mod")))
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
            if al_truthy(xa_be_a64_rt_nogc_p(callee))
            else None
        )
        if stringp(callee)
        else None
    )

# True for AIR-L `l.*` opcodes that may appear in NHR code (rejects allocation, GC polls, write barriers, syscalls,
# frame/heap/limit register access, thread-context slots and any `l.arena*` op).
def xa_be_a64_nhr_l_op_ok_p(op):
    return al_bool((not (al_equal(op, "l.alloc") or
        al_equal(op, "l.alloc.fill") or
        al_equal(op, "l.gc.poll") or
        al_equal(op, "l.sys") or
        al_equal(op, "l.store.wb") or
        al_equal(op, "l.fp.get") or
        al_equal(op, "l.hp.get") or
        al_equal(op, "l.hp.set") or
        al_equal(op, "l.hl.get") or
        al_equal(op, "l.hl.set") or
        al_equal(op, "l.tc.load") or
        al_equal(op, "l.tc.store") or
        al_truthy(string_eq_at(op, 0, "l.arena")))))

# Classify one call for NHR analysis: `deps` (t = none yet, list = module callees) or nil when the call is not provable.
def xa_be_a64_nhr_call_deps(op, args, attrs, deps):
    callee = xa_air_v_callee_name(args)
    if ((callee is None) or (pairp(attrs) and al_truthy(xa_air_v_has_attr_p(attrs, "safepoint")))):
        return None
    elif al_truthy(xa_air_v_call_op_p(op)):
        return cons(callee, (None if al_eq(deps, True) else deps))
    elif al_truthy(xa_be_a64_rt_nhr_p(callee)):
        return deps
    else:
        return None

# Scan one block's instructions for NHR eligibility, threading the dependency state (nil stops the scan).
def xa_be_a64_nhr_inst_deps(insts, i, n, deps):
    if ((deps is None) or (i >= n)):
        return deps
    else:
        ins = xa_air_v_inst_at(insts, i)
        op = str(xa_air_inst_op(ins))
        d1 = (xa_be_a64_nhr_call_deps(op, xa_air_inst_args(ins), xa_air_inst_attrs(ins), deps) if (al_truthy(xa_air_v_call_op_p(op)) or al_equal(op, "call.rt")) else (deps if (al_equal(op, "h.const") or al_equal(op, "h.refine")) else (deps if al_truthy(string_eq_at(op, 0, "v.")) else (deps if (al_truthy(string_eq_at(op, 0, "l.")) and al_truthy(xa_be_a64_nhr_l_op_ok_p(op))) else None))))
        return xa_be_a64_nhr_inst_deps(insts, al_wrap((i + 1)), n, d1)

# Scan every block (handler blocks and user traps disqualify; tail calls count as call-graph edges).
def xa_be_a64_nhr_blk_deps(blocks, i, n, deps):
    if ((deps is None) or (i >= n)):
        return deps
    else:
        blk = xa_air_v_blk_at(blocks, i)
        tm = xa_air_blk_term(blk)
        op = str(xa_air_term_op(tm))
        args = xa_air_term_args(tm)
        d1 = (None if al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler")) else (xa_be_a64_nhr_call_deps(op, args, xa_air_term_attrs(tm), deps) if (al_truthy(xa_air_v_call_op_p(op)) or al_equal(op, "tailcall.rt")) else (deps if (al_equal(op, "ret") or
            al_equal(op, "jump") or
            al_equal(op, "br") or
            al_equal(op, "switch") or
            al_equal(op, "unreachable")) else (deps if (al_equal(op, "trap") and
            pairp(args) and
            (not al_equal(str(xa_air_v_op_arg1(head(args))), "user"))) else None))))
        return xa_be_a64_nhr_blk_deps(blocks, al_wrap((i + 1)), n, xa_be_a64_nhr_inst_deps(xa_air_blk_insts(blk), 0, xa_air_v_ninsts(xa_air_blk_insts(blk)), d1))

# Dependency state of one AIR-L function: t (leaf-like), a callee name list, or nil (not NHR).
def xa_be_a64_nhr_fn_deps(fn):
    blocks = xa_air_fn_blocks(fn)
    return xa_be_a64_nhr_blk_deps(blocks, 0, xa_air_v_nblks(blocks), True)

# Collect optimistic NHR candidates and their call-graph edges for greatest-fixpoint pruning.
def xa_be_a64_nhr_init(funcs, candidates, edges):
    if (funcs is None):
        return cons(candidates, edges)
    else:
        fn = head(funcs)
        nm = xa_air_fn_name(fn)
        deps = xa_be_a64_nhr_fn_deps(fn)
        return xa_be_a64_nhr_init(tail(funcs), (map_put(candidates, nm, True) if al_truthy(deps) else candidates), (cons(cons(nm, deps), edges) if pairp(deps) else edges))

# Prove transitive NHR over `funcs` (closed recursive cycles survive, calls leaving the set are pruned); returns the
# name map or nil when no function qualifies.
def xa_be_a64_compute_nhr_fns(funcs):
    init = xa_be_a64_nhr_init(funcs, {}, None)
    m = xa_be_a64_sv_fixpoint(tail(init), head(init))
    if al_num_eq(al_len(m), 0):
        return None
    else:
        return m

# True when every callee in `deps` is `self-nm` (self-recursion is the only call-graph edge a local check can close).
def xa_be_a64_nhr_all_self_p(deps, self_nm):
    if (deps is None):
        return True
    elif al_equal(head(deps), self_nm):
        return xa_be_a64_nhr_all_self_p(tail(deps), self_nm)
    else:
        return None

# Single-function NHR check used without module facts: leaf, NHR-runtime-only, or purely self-recursive functions.
def xa_be_a64_fn_local_nhr_p(air_fn):
    deps = xa_be_a64_nhr_fn_deps(air_fn)
    if (deps is None):
        return None
    elif al_eq(deps, True):
        return True
    else:
        return xa_be_a64_nhr_all_self_p(deps, xa_air_fn_name(air_fn))

# Resolve the NHR callee map for compiling `air-fn`: nil when disabled (fast RA, sandbox), a module map as given, or for
# `'local` the singleton self map when the function passes the local check.
def xa_be_a64_nhr_resolve(nhr, air_fn, cmod, fast_ra_p):
    if ((nhr is None) or al_truthy(fast_ra_p) or al_truthy(xa_cmod_sandbox_p(cmod))):
        return None
    elif al_eq(nhr, sym("local")):
        if al_truthy(xa_be_a64_fn_local_nhr_p(air_fn)):
            return map_put({}, xa_air_fn_name(air_fn), True)
        else:
            return None
    else:
        return nhr

# Module NHR map for user code compiled into `cmod` (nil for sandboxed modules, which keep every call a safepoint).
def xa_be_a64_user_nhr_fns(funcs, cmod):
    if al_truthy(xa_cmod_sandbox_p(cmod)):
        return None
    else:
        return xa_be_a64_compute_nhr_fns(funcs)

# Append no-heap-regs facts `nhr` as element 8 of each packed worker task list in vector `tasks` (unchanged when nil).
def xa_be_a64_par_tasks_add_nhr(tasks, i, n, nhr):
    if ((nhr is None) or (i >= n)):
        return tasks
    else:
        return xa_be_a64_par_tasks_add_nhr(map_put(tasks, i, xa_append_fast(al_vec_ref(tasks, i), [nhr])), al_wrap((i + 1)), n, nhr)

# Clear the safepoint bit of a direct `call`/`call.u` MIR instruction whose callee is in `nhr-m` (no GC can run in the
# callee, so live roots need no GC-visible home across it); every other instruction is returned unchanged.
def xa_be_a64_nhr_demote_call(mi, ins, op, c0, nhr_m):
    if ((nhr_m is None) or
        (not al_num_eq(c0, 99)) or
        al_num_eq((xa_air_ra_minst_flags(mi) & 1), 0) or
        (not (al_equal(op, "call") or al_equal(op, "call.u")))):
        return mi
    else:
        attrs = xa_air_inst_attrs(ins)
        callee = xa_air_v_callee_name(xa_air_inst_args(ins))
        if ((not (callee is None)) and
            (callee in nhr_m) and
            (not (pairp(attrs) and al_truthy(xa_air_v_has_attr_p(attrs, "safepoint"))))):
            return map_put(mi, 4, al_wrap((xa_air_ra_minst_flags(mi) - 1)))
        else:
            return mi

# True when `ins` neither reads nor writes NZCV nor touches GPR `r`, so a `cset r` may move across it.
def xa_be_a64_peep_cset_neutral_p(ins, r):
    __xar_case_k = head(ins)
    if al_equal(__xar_case_k, sym("movz")) or al_equal(__xar_case_k, sym("movn")) or al_equal(__xar_case_k, sym("movk")) or al_equal(__xar_case_k, sym("adr-ldr-x")) or al_equal(__xar_case_k, sym("adr-lbl")) or al_equal(__xar_case_k, sym("adr-lbl-add")):
        return al_bool((not al_equal(nth(1, ins), r)))
    elif al_equal(__xar_case_k, sym("mov-rr")) or al_equal(__xar_case_k, sym("add-i")) or al_equal(__xar_case_k, sym("sub-i")) or al_equal(__xar_case_k, sym("neg-r")) or al_equal(__xar_case_k, sym("mvn-r")):
        return (al_bool((not al_equal(nth(1, ins), r))) and al_bool((not al_equal(nth(2, ins), r))))
    else:
        return None

# Scan up to `fuel` neutral insns after `cset r`; returns `(mids-rev . rest)` when `rest` starts with `cmp-i r 0`.
def xa_be_a64_peep_cset_sink_scan(xs, r, fuel, mids_rev):
    if (xs is None):
        return None
    elif al_truthy((
        lambda ins:
            (al_eq(head(ins), sym("cmp-i")) and (al_equal(nth(1, ins), r) and al_equal(nth(2, ins), 0)))
    )(head(xs))):
        if (mids_rev is None):
            return None
        else:
            return cons(mids_rev, xs)
    elif (fuel <= 0):
        return None
    elif al_truthy(xa_be_a64_peep_cset_neutral_p(head(xs), r)):
        return xa_be_a64_peep_cset_sink_scan(tail(xs), r, al_wrap((fuel - 1)), cons(head(xs), mids_rev))
    else:
        return None

# Forward loop sinking each `cset r cc` past flag/`r`-neutral moves so it lands next to its `cmp-i r 0` test.
def xa_be_a64_peep_pre_loop(xs, acc):
    if (xs is None):
        return reverse(acc)
    else:
        ins = head(xs)
        if (al_eq(head(ins), sym("cset")) and pairp(tail(xs))):
            m = xa_be_a64_peep_cset_sink_scan(tail(xs), nth(1, ins), 4, None)
            if (m is None):
                return xa_be_a64_peep_pre_loop(tail(xs), cons(ins, acc))
            else:
                return xa_be_a64_peep_pre_loop(tail(m), cons(ins, xa_append_fast(head(m), acc)))
        else:
            return xa_be_a64_peep_pre_loop(tail(xs), cons(ins, acc))

# True when `xs` contains an instruction with opcode `op` (zero-alloc prescan).
def xa_be_a64_peep_has_op_p(xs, op):
    if (xs is None):
        return None
    elif al_eq(head(head(xs)), op):
        return True
    else:
        return xa_be_a64_peep_has_op_p(tail(xs), op)

# Pre-peephole pass: sinks `cset` next to its `cmp-i #0` so the backward fusion folds `cset; cmp; csel/b.cc` (bool
# boxing of `fcmp` results). Returns `ir` itself when it contains no `cset`.
def xa_be_a64_peep_pre(ir):
    if al_truthy(xa_be_a64_peep_has_op_p(ir, sym("cset"))):
        return xa_be_a64_peep_pre_loop(ir, None)
    else:
        return ir

# True for the frame base registers whose slots are thread-private and never device memory (`x29`, `sp`).
def xa_be_a64_peep_frame_base_p(b):
    return (al_equal(b, 29) or al_equal(b, 31))

# Rewrite for `str/stur xR, [fb, off]; ldr/ldur xR2, [fb, off]`: `'drop` (R2 = R), a `mov-rr R2 R`, or nil (no match).
def xa_be_a64_peep_st_ld_rep(ins, ins1):
    op = head(ins)
    op1 = head(ins1)
    if ((al_eq(op, sym("str-x")) or al_eq(op, sym("stur-x"))) and
        (al_eq(op1, sym("ldr-x")) or al_eq(op1, sym("ldur-x"))) and
        al_truthy(xa_be_a64_peep_frame_base_p(nth(2, ins))) and
        al_equal(nth(2, ins), nth(2, ins1)) and
        al_equal(nth(3, ins), nth(3, ins1)) and
        numberp(nth(1, ins)) and
        numberp(nth(1, ins1)) and
        (nth(1, ins) < 29) and
        (nth(1, ins1) < 29)):
        if al_num_eq(nth(1, ins), nth(1, ins1)):
            return sym("drop")
        else:
            return [sym("mov-rr"), nth(1, ins1), nth(1, ins)]
    else:
        return None

# True when `mov-rr d s` is dead because the very next instruction overwrites all of `d` without reading it.
def xa_be_a64_peep_dead_mov_p(ins, ins1):
    d = nth(1, ins)
    s = nth(2, ins)
    return (
        (
            ((xa_be_a64_peep_kills_gpr_p(ins1, d) if (s < 31) else None) if (d < 29) else None)
            if numberp(s)
            else None
        )
        if numberp(d)
        else None
    )

# Rewrite `cmp-i r 0; b.eq/b.ne L` to `cbz/cbnz r L` (flags must be dead on fallthrough and at `L`), or return nil.
def xa_be_a64_peep_cmp0_br(ins, ins1, rest, flag_m):
    if (al_eq(head(ins), sym("cmp-i")) and
        al_equal(nth(2, ins), 0) and
        numberp(nth(1, ins)) and
        (nth(1, ins) < 31) and
        al_eq(head(ins1), sym("bcond")) and
        (al_equal(nth(1, ins1), "eq") or al_equal(nth(1, ins1), "ne")) and
        al_truthy(xa_be_a64_peep_flags_dead_both_p(rest, nth(2, ins1), flag_m))):
        return [(sym("cbz") if al_equal(nth(1, ins1), "eq") else sym("cbnz")), nth(1, ins), nth(2, ins1)]
    else:
        return None

# Forward post-RA rewrite loop over the final IR (self/dead moves, frame reload forwarding, cbz/cbnz fusion).
def xa_be_a64_peep_post_loop(xs, flag_m, acc):
    if (xs is None):
        return reverse(acc)
    else:
        ins = head(xs)
        op = head(ins)
        rest = tail(xs)
        ins1 = (head(rest) if pairp(rest) else None)
        if (al_eq(op, sym("mov-rr")) and al_equal(nth(1, ins), nth(2, ins))):
            return xa_be_a64_peep_post_loop(rest, flag_m, acc)
        elif (al_eq(op, sym("mov-rr")) and pairp(ins1) and al_truthy(xa_be_a64_peep_dead_mov_p(ins, ins1))):
            return xa_be_a64_peep_post_loop(rest, flag_m, acc)
        elif (ins1 is None):
            return xa_be_a64_peep_post_loop(rest, flag_m, cons(ins, acc))
        elif (al_eq(op, sym("str-x")) or al_eq(op, sym("stur-x"))):
            rep = xa_be_a64_peep_st_ld_rep(ins, ins1)
            if (rep is None):
                return xa_be_a64_peep_post_loop(rest, flag_m, cons(ins, acc))
            elif al_eq(rep, sym("drop")):
                return xa_be_a64_peep_post_loop(tail(rest), flag_m, cons(ins, acc))
            else:
                return xa_be_a64_peep_post_loop(tail(rest), flag_m, cons(rep, cons(ins, acc)))
        elif (al_eq(op, sym("cmp-i")) and (not (flag_m is None))):
            fz = xa_be_a64_peep_cmp0_br(ins, ins1, tail(rest), flag_m)
            if (fz is None):
                return xa_be_a64_peep_post_loop(rest, flag_m, cons(ins, acc))
            else:
                return xa_be_a64_peep_post_loop(tail(rest), flag_m, cons(fz, acc))
        else:
            return xa_be_a64_peep_post_loop(rest, flag_m, cons(ins, acc))

# True when `xs` holds any `cmp-i r 0` immediately followed by `b.eq`/`b.ne` (gates the label-info pass).
def xa_be_a64_peep_has_cmp0_br_p(xs):
    if ((xs is None) or (tail(xs) is None)):
        return None
    elif al_truthy((
        lambda ins, ins1:
            (
                al_eq(head(ins), sym("cmp-i")) and
                (
                    al_equal(nth(2, ins), 0) and
                    (
                        al_eq(head(ins1), sym("bcond")) and
                        (al_equal(nth(1, ins1), "eq") or al_equal(nth(1, ins1), "ne"))
                    )
                )
            )
    )(head(xs), head(tail(xs)))):
        return True
    else:
        return xa_be_a64_peep_has_cmp0_br_p(tail(xs))

# True when `xs` holds a self move, a dead move, or an adjacent frame store/reload pair (zero-alloc prescan).
def xa_be_a64_peep_has_mov_st_p(xs):
    if ((xs is None) or (tail(xs) is None)):
        return None
    elif al_truthy((
        lambda ins:
            (
                lambda ins1:
                    (
                        lambda op:
                            ((True if al_equal(nth(1, ins), nth(2, ins)) else xa_be_a64_peep_dead_mov_p(ins, ins1)) if al_eq(op, sym("mov-rr")) else (al_bool((not (xa_be_a64_peep_st_ld_rep(ins, ins1) is None))) if (al_eq(op, sym("str-x")) or al_eq(op, sym("stur-x"))) else None))
                    )(head(ins))
            )(head(tail(xs)))
    )(head(xs))):
        return True
    else:
        return xa_be_a64_peep_has_mov_st_p(tail(xs))

# Post-RA AArch64 peephole on a finished function IR list, run before LDP/STP pairing so new adjacencies pair:
# drops `mov xA, xA` and dead moves, forwards `str xR,[fp/sp,#o]; ldr xR2,[fp/sp,#o]` and fuses flag-dead
# `cmp xR, #0; b.eq/b.ne` into `cbz`/`cbnz`. Returns `ir` itself when nothing applies.
def xa_be_a64_peep_post(ir):
    br_p = xa_be_a64_peep_has_cmp0_br_p(ir)
    if ((not al_truthy(br_p)) and (not al_truthy(xa_be_a64_peep_has_mov_st_p(ir)))):
        return ir
    else:
        flag_m = (nth(1, xa_be_a64_peep_label_info(ir, {}, {}, {})) if al_truthy(br_p) else None)
        return xa_be_a64_peep_post_loop(ir, flag_m, None)

# True when any integer operand in `args` equals `29` (x29) or `30` (x30), conservatively guarding leaf frame elision.
# local
def xa_be_a64_peep_args_has_fp_lr_p(args):
    if (args is None):
        return None
    elif (al_equal(head(args), 29) or al_equal(head(args), 30)):
        return True
    else:
        return xa_be_a64_peep_args_has_fp_lr_p(tail(args))

# True when `ins` reads or writes `x29`, `x30`, or `sp` (register `31` in SP-bearing operand positions), or is a call/indirect jump.
# local
def xa_be_a64_peep_leaf_unsafe_p(ins):
    op = head(ins)
    if al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("lbl")) or al_equal(__xar_k, sym("b")) or al_equal(__xar_k, sym("bcond")) or al_equal(__xar_k, sym("bcond-far")) or al_equal(__xar_k, sym("ret")) or al_equal(__xar_k, sym("brk")) or al_equal(__xar_k, sym("nop")) or al_equal(__xar_k, sym("dmb-ish")) else None))(op)):
        return None
    elif al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("bl")) or al_equal(__xar_k, sym("blr")) or al_equal(__xar_k, sym("svc")) or al_equal(__xar_k, sym("br")) else None))(op)):
        return True
    elif al_truthy(xa_be_a64_chk_neg_fp_p(ins)):
        return True
    elif al_truthy((lambda __xar_k: ((al_equal(nth(1, ins), 31) or al_equal(nth(2, ins), 31)) if al_equal(__xar_k, sym("sub-i")) or al_equal(__xar_k, sym("add-i")) or al_equal(__xar_k, sym("sub-i12")) or al_equal(__xar_k, sym("add-i12")) else (al_equal(nth(2, ins), 31) if al_equal(__xar_k, sym("ldr-x")) or al_equal(__xar_k, sym("ldur-x")) or al_equal(__xar_k, sym("str-x")) or al_equal(__xar_k, sym("stur-x")) or al_equal(__xar_k, sym("ldr-w")) or al_equal(__xar_k, sym("ldur-w")) or al_equal(__xar_k, sym("str-w")) or al_equal(__xar_k, sym("stur-w")) or al_equal(__xar_k, sym("ldr-h")) or al_equal(__xar_k, sym("ldur-h")) or al_equal(__xar_k, sym("str-h")) or al_equal(__xar_k, sym("stur-h")) or al_equal(__xar_k, sym("ldr-b")) or al_equal(__xar_k, sym("ldur-b")) or al_equal(__xar_k, sym("str-b")) or al_equal(__xar_k, sym("stur-b")) or al_equal(__xar_k, sym("ldr-d")) or al_equal(__xar_k, sym("ldur-d")) or al_equal(__xar_k, sym("str-d")) or al_equal(__xar_k, sym("stur-d")) or al_equal(__xar_k, sym("ldr-s")) or al_equal(__xar_k, sym("ldur-s")) or al_equal(__xar_k, sym("str-s")) or al_equal(__xar_k, sym("stur-s")) or al_equal(__xar_k, sym("ldr-q")) or al_equal(__xar_k, sym("ldur-q")) or al_equal(__xar_k, sym("str-q")) or al_equal(__xar_k, sym("stur-q")) else (al_equal(nth(3, ins), 31) if al_equal(__xar_k, sym("stp-off")) or al_equal(__xar_k, sym("ldp-off")) or al_equal(__xar_k, sym("stp-pre")) or al_equal(__xar_k, sym("ldp-post")) or al_equal(__xar_k, sym("stp-d-off")) or al_equal(__xar_k, sym("ldp-d-off")) or al_equal(__xar_k, sym("stp-q-off")) or al_equal(__xar_k, sym("ldp-q-off")) else ((al_equal(nth(1, ins), 31) or al_equal(nth(2, ins), 31)) if al_equal(__xar_k, sym("mov-rr")) else None)))))(op)):
        return True
    else:
        __xar_case_k = op
        if al_equal(__xar_case_k, sym("movz")) or al_equal(__xar_case_k, sym("movn")) or al_equal(__xar_case_k, sym("movk")) or al_equal(__xar_case_k, sym("add-i")) or al_equal(__xar_case_k, sym("sub-i")) or al_equal(__xar_case_k, sym("add-i12")) or al_equal(__xar_case_k, sym("sub-i12")) or al_equal(__xar_case_k, sym("adds-i")) or al_equal(__xar_case_k, sym("subs-i")) or al_equal(__xar_case_k, sym("adds-i12")) or al_equal(__xar_case_k, sym("subs-i12")) or al_equal(__xar_case_k, sym("cmp-i")) or al_equal(__xar_case_k, sym("cmn-i")) or al_equal(__xar_case_k, sym("cmp-i12")) or al_equal(__xar_case_k, sym("cmn-i12")) or al_equal(__xar_case_k, sym("ubfm")) or al_equal(__xar_case_k, sym("sbfm")) or al_equal(__xar_case_k, sym("and-bm")) or al_equal(__xar_case_k, sym("and-bm0")) or al_equal(__xar_case_k, sym("orr-bm")) or al_equal(__xar_case_k, sym("orr-bm0")) or al_equal(__xar_case_k, sym("eor-bm")) or al_equal(__xar_case_k, sym("eor-bm0")) or al_equal(__xar_case_k, sym("tst-bm")) or al_equal(__xar_case_k, sym("tst-bm0")) or al_equal(__xar_case_k, sym("ror-i32")) or al_equal(__xar_case_k, sym("ror-i64")) or al_equal(__xar_case_k, sym("add-r-lsl")) or al_equal(__xar_case_k, sym("add-r-lsr")) or al_equal(__xar_case_k, sym("add-r-asr")) or al_equal(__xar_case_k, sym("sub-r-lsl")) or al_equal(__xar_case_k, sym("sub-r-lsr")) or al_equal(__xar_case_k, sym("sub-r-asr")) or al_equal(__xar_case_k, sym("and-r-lsl")) or al_equal(__xar_case_k, sym("and-r-lsr")) or al_equal(__xar_case_k, sym("and-r-asr")) or al_equal(__xar_case_k, sym("orr-r-lsl")) or al_equal(__xar_case_k, sym("orr-r-lsr")) or al_equal(__xar_case_k, sym("orr-r-asr")) or al_equal(__xar_case_k, sym("eor-r-lsl")) or al_equal(__xar_case_k, sym("eor-r-lsr")) or al_equal(__xar_case_k, sym("eor-r-asr")) or al_equal(__xar_case_k, sym("cmp-r-lsl")) or al_equal(__xar_case_k, sym("cmp-r-lsr")) or al_equal(__xar_case_k, sym("cmp-r-asr")) or al_equal(__xar_case_k, sym("tst-r-lsl")) or al_equal(__xar_case_k, sym("tst-r-lsr")) or al_equal(__xar_case_k, sym("tst-r-asr")) or al_equal(__xar_case_k, sym("tbz")) or al_equal(__xar_case_k, sym("tbnz")) or al_equal(__xar_case_k, sym("ldr-x")) or al_equal(__xar_case_k, sym("ldur-x")) or al_equal(__xar_case_k, sym("str-x")) or al_equal(__xar_case_k, sym("stur-x")) or al_equal(__xar_case_k, sym("ldr-w")) or al_equal(__xar_case_k, sym("ldur-w")) or al_equal(__xar_case_k, sym("str-w")) or al_equal(__xar_case_k, sym("stur-w")) or al_equal(__xar_case_k, sym("ldr-h")) or al_equal(__xar_case_k, sym("ldur-h")) or al_equal(__xar_case_k, sym("str-h")) or al_equal(__xar_case_k, sym("stur-h")) or al_equal(__xar_case_k, sym("ldr-b")) or al_equal(__xar_case_k, sym("ldur-b")) or al_equal(__xar_case_k, sym("str-b")) or al_equal(__xar_case_k, sym("stur-b")) or al_equal(__xar_case_k, sym("ldrsw-x")) or al_equal(__xar_case_k, sym("ldursw-x")) or al_equal(__xar_case_k, sym("ldrsh-x")) or al_equal(__xar_case_k, sym("ldursh-x")) or al_equal(__xar_case_k, sym("ldrsb-x")) or al_equal(__xar_case_k, sym("ldursb-x")) or al_equal(__xar_case_k, sym("ldr-rx")) or al_equal(__xar_case_k, sym("ldr-rw")) or al_equal(__xar_case_k, sym("ldrsw-rx")) or al_equal(__xar_case_k, sym("ldr-rh")) or al_equal(__xar_case_k, sym("ldrsh-rx")) or al_equal(__xar_case_k, sym("ldr-rb")) or al_equal(__xar_case_k, sym("ldrsb-rx")) or al_equal(__xar_case_k, sym("str-rx")) or al_equal(__xar_case_k, sym("str-rw")) or al_equal(__xar_case_k, sym("str-rh")) or al_equal(__xar_case_k, sym("str-rb")) or al_equal(__xar_case_k, sym("ldr-rd")) or al_equal(__xar_case_k, sym("ldr-rs")) or al_equal(__xar_case_k, sym("ldr-rq")) or al_equal(__xar_case_k, sym("str-rd")) or al_equal(__xar_case_k, sym("str-rs")) or al_equal(__xar_case_k, sym("str-rq")):
            r1 = nth(1, ins)
            r2 = (nth(2, ins) if pairp(tail(tail(ins))) else None)
            r3 = (nth(3, ins) if pairp(tail(tail(tail(ins)))) else None)
            return (
                True
                if ((not al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("ldr-rd")) or al_equal(__xar_k, sym("ldr-rs")) or al_equal(__xar_k, sym("ldr-rq")) or al_equal(__xar_k, sym("str-rd")) or al_equal(__xar_k, sym("str-rs")) or al_equal(__xar_k, sym("str-rq")) else None))(op))) and
                    (al_equal(r1, 29) or al_equal(r1, 30)))
                else (
                    True
                    if ((not al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("movz")) or al_equal(__xar_k, sym("movn")) or al_equal(__xar_k, sym("movk")) or al_equal(__xar_k, sym("tbz")) or al_equal(__xar_k, sym("tbnz")) or al_equal(__xar_k, sym("cmp-i")) or al_equal(__xar_k, sym("cmn-i")) or al_equal(__xar_k, sym("cmp-i12")) or al_equal(__xar_k, sym("cmn-i12")) else None))(op))) and
                        (al_equal(r2, 29) or al_equal(r2, 30)))
                    else (
                        (al_equal(r3, 29) or al_equal(r3, 30))
                        if al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("add-r-lsl")) or al_equal(__xar_k, sym("add-r-lsr")) or al_equal(__xar_k, sym("add-r-asr")) or al_equal(__xar_k, sym("sub-r-lsl")) or al_equal(__xar_k, sym("sub-r-lsr")) or al_equal(__xar_k, sym("sub-r-asr")) or al_equal(__xar_k, sym("and-r-lsl")) or al_equal(__xar_k, sym("and-r-lsr")) or al_equal(__xar_k, sym("and-r-asr")) or al_equal(__xar_k, sym("orr-r-lsl")) or al_equal(__xar_k, sym("orr-r-lsr")) or al_equal(__xar_k, sym("orr-r-asr")) or al_equal(__xar_k, sym("eor-r-lsl")) or al_equal(__xar_k, sym("eor-r-lsr")) or al_equal(__xar_k, sym("eor-r-asr")) or al_equal(__xar_k, sym("ldr-rx")) or al_equal(__xar_k, sym("ldr-rw")) or al_equal(__xar_k, sym("ldrsw-rx")) or al_equal(__xar_k, sym("ldr-rh")) or al_equal(__xar_k, sym("ldrsh-rx")) or al_equal(__xar_k, sym("ldr-rb")) or al_equal(__xar_k, sym("ldrsb-rx")) or al_equal(__xar_k, sym("str-rx")) or al_equal(__xar_k, sym("str-rw")) or al_equal(__xar_k, sym("str-rh")) or al_equal(__xar_k, sym("str-rb")) or al_equal(__xar_k, sym("ldr-rd")) or al_equal(__xar_k, sym("ldr-rs")) or al_equal(__xar_k, sym("ldr-rq")) or al_equal(__xar_k, sym("str-rd")) or al_equal(__xar_k, sym("str-rs")) or al_equal(__xar_k, sym("str-rq")) else None))(op))
                        else None
                    )
                )
            )
        elif al_equal(__xar_case_k, sym("fmov-di")) or al_equal(__xar_case_k, sym("v-movi0")) or al_equal(__xar_case_k, sym("fadd-d")) or al_equal(__xar_case_k, sym("fsub-d")) or al_equal(__xar_case_k, sym("fmul-d")) or al_equal(__xar_case_k, sym("fdiv-d")) or al_equal(__xar_case_k, sym("fsqrt-d")) or al_equal(__xar_case_k, sym("fmadd-d")) or al_equal(__xar_case_k, sym("fmsub-d")) or al_equal(__xar_case_k, sym("fcmp-d")) or al_equal(__xar_case_k, sym("fcsel-d")) or al_equal(__xar_case_k, sym("fmov-dd")) or al_equal(__xar_case_k, sym("fadd-s")) or al_equal(__xar_case_k, sym("fsub-s")) or al_equal(__xar_case_k, sym("fmul-s")) or al_equal(__xar_case_k, sym("fdiv-s")) or al_equal(__xar_case_k, sym("fsqrt-s")) or al_equal(__xar_case_k, sym("fmadd-s")) or al_equal(__xar_case_k, sym("fmsub-s")) or al_equal(__xar_case_k, sym("fcmp-s")) or al_equal(__xar_case_k, sym("fmov-ss")) or al_equal(__xar_case_k, sym("fcvt-ds")) or al_equal(__xar_case_k, sym("fcvt-sd")) or al_equal(__xar_case_k, sym("fcvt-sh")) or al_equal(__xar_case_k, sym("fcvt-hs")):
            return None
        elif al_equal(__xar_case_k, sym("ldr-d")) or al_equal(__xar_case_k, sym("ldur-d")) or al_equal(__xar_case_k, sym("str-d")) or al_equal(__xar_case_k, sym("stur-d")) or al_equal(__xar_case_k, sym("ldr-s")) or al_equal(__xar_case_k, sym("ldur-s")) or al_equal(__xar_case_k, sym("str-s")) or al_equal(__xar_case_k, sym("stur-s")) or al_equal(__xar_case_k, sym("ldr-q")) or al_equal(__xar_case_k, sym("ldur-q")) or al_equal(__xar_case_k, sym("str-q")) or al_equal(__xar_case_k, sym("stur-q")):
            return (al_equal(nth(2, ins), 29) or al_equal(nth(2, ins), 30))
        elif al_equal(__xar_case_k, sym("fmov-dx")) or al_equal(__xar_case_k, sym("fmov-sx")) or al_equal(__xar_case_k, sym("scvtf-dx")):
            return (al_equal(nth(2, ins), 29) or al_equal(nth(2, ins), 30))
        elif al_equal(__xar_case_k, sym("fmov-xd")) or al_equal(__xar_case_k, sym("fmov-xs")) or al_equal(__xar_case_k, sym("fcvtzs-xd")):
            return (al_equal(nth(1, ins), 29) or al_equal(nth(1, ins), 30))
        else:
            return xa_be_a64_peep_args_has_fp_lr_p(tail(ins))

# Scan `xs` for pure zero-call leaf frame elision: exactly one `stp x29,x30; mov x29,sp` prologue (with optional
# empty 16B `sub sp,#16; stur xzr,[x29,#-8]`), matching `ldp x29,x30` epilogue(s), and zero calls or fp/lr/sp uses.
# local
def xa_be_a64_pure_leaf_scan(xs, pro_cnt):
    if (xs is None):
        return al_bool(al_num_eq(pro_cnt, 1))
    else:
        ins = head(xs)
        r1 = tail(xs)
        if (al_equal(ins, [sym("stp-pre"), 29, 30, 31, -2]) and
            pairp(r1) and
            al_equal(head(r1), [sym("mov-rr"), 29, 31])):
            if al_num_eq(pro_cnt, 0):
                r2 = tail(r1)
                if (pairp(r2) and
                    al_equal(head(r2), [sym("sub-i"), 31, 31, 16]) and
                    pairp(tail(r2)) and
                    al_equal(head(tail(r2)), [sym("stur-x"), 31, 29, -8])):
                    return xa_be_a64_pure_leaf_scan(tail(tail(r2)), 1)
                else:
                    return xa_be_a64_pure_leaf_scan(r2, 1)
            else:
                return None
        elif (al_equal(ins, [sym("mov-rr"), 31, 29]) and
            pairp(r1) and
            al_equal(head(r1), [sym("ldp-post"), 29, 30, 31, 2])):
            if al_num_eq(pro_cnt, 1):
                return xa_be_a64_pure_leaf_scan(tail(r1), pro_cnt)
            else:
                return None
        elif al_equal(ins, [sym("ldp-post"), 29, 30, 31, 2]):
            if al_num_eq(pro_cnt, 1):
                return xa_be_a64_pure_leaf_scan(r1, pro_cnt)
            else:
                return None
        elif al_truthy(xa_be_a64_peep_leaf_unsafe_p(ins)):
            return None
        else:
            return xa_be_a64_pure_leaf_scan(r1, pro_cnt)

# Strip the validated pure zero-call leaf frame (`stp-pre`/`mov-rr 29 31`/optional empty 16B slot and `ldp-post`).
# local
def xa_be_a64_pure_leaf_strip(xs, acc):
    if (xs is None):
        return reverse(acc)
    else:
        ins = head(xs)
        r1 = tail(xs)
        if (al_equal(ins, [sym("stp-pre"), 29, 30, 31, -2]) and
            pairp(r1) and
            al_equal(head(r1), [sym("mov-rr"), 29, 31])):
            r2 = tail(r1)
            if (pairp(r2) and
                al_equal(head(r2), [sym("sub-i"), 31, 31, 16]) and
                pairp(tail(r2)) and
                al_equal(head(tail(r2)), [sym("stur-x"), 31, 29, -8])):
                return xa_be_a64_pure_leaf_strip(tail(tail(r2)), acc)
            else:
                return xa_be_a64_pure_leaf_strip(r2, acc)
        elif (al_equal(ins, [sym("mov-rr"), 31, 29]) and
            pairp(r1) and
            al_equal(head(r1), [sym("ldp-post"), 29, 30, 31, 2])):
            return xa_be_a64_pure_leaf_strip(tail(r1), acc)
        elif al_equal(ins, [sym("ldp-post"), 29, 30, 31, 2]):
            return xa_be_a64_pure_leaf_strip(r1, acc)
        else:
            return xa_be_a64_pure_leaf_strip(r1, cons(ins, acc))

# Fold `(add-i d s 1)` / `(neg-r d s)` / `(mvn-r d s)` + `(csel dst a b cc)` into one `csinc`/`csneg`/`csinv`
# (caller verifies `d == dst` or `d` is dead after `csel`). Returns the fused instruction or nil.
def xa_be_a64_peep_fold_csel_op(ins, ins1):
    op = head(ins)
    if (not (al_eq(head(ins1), sym("csel")) and (xa_be_a64_cc_code(nth(4, ins1)) < 14))):
        return None
    else:
        cop = (sym("csinc") if (al_eq(op, sym("add-i")) and al_equal(nth(3, ins), 1)) else (sym("csneg") if al_eq(op, sym("neg-r")) else (sym("csinv") if al_eq(op, sym("mvn-r")) else None)))
        if ((cop is None) or (not (nth(2, ins) < 31))):
            return None
        else:
            d = nth(1, ins)
            s = nth(2, ins)
            dst = nth(1, ins1)
            a = nth(2, ins1)
            b = nth(3, ins1)
            cc = nth(4, ins1)
            if (al_equal(a, d) and (not al_equal(b, d)) and (b < 31)):
                return [cop, dst, b, s, xa_be_a64_invert_cc(cc)]
            elif (al_equal(b, d) and (not al_equal(a, d)) and (a < 31)):
                return [cop, dst, a, s, cc]
            else:
                return None

# Elide unused `x29`/`x30` prologue/epilogue in pure zero-call `no-tc`+`noguard`+non-counted+non-fp-get leaves;
# returns `ir` unchanged whenever any call, trap, or `x29`/`x30`/`sp` use exists (preserving all user backtraces).
def xa_be_a64_elide_pure_leaf_frame(ir, no_tc_p, noguard_p, counted_p, has_fp):
    if (al_truthy(no_tc_p) and
        al_truthy(noguard_p) and
        (not al_truthy(counted_p)) and
        (not al_truthy(has_fp)) and
        (not al_truthy(xa_be_a64_tier2_in_p(ir))) and
        al_truthy(xa_be_a64_pure_leaf_scan(ir, 0))):
        return xa_be_a64_pure_leaf_strip(ir, None)
    else:
        return ir

# AIR-L fixture for the NHR analysis: a leaf, a self-recursive fn, a caller of the leaf, an `hp` reader and its caller.
def xa_be_a64_nhr_st_src():
    return "(air-module nhr_st (attrs privileged)\n    (func leaf ((a i64)) -> (i64) (attrs (effects) (caps))\n      (block entry ((a i64)) (= (r i64) (l.add a (i 1))) (ret r)))\n    (func rec ((a i64)) -> (i64) (attrs (effects trap) (caps))\n      (block entry ((a i64)) (= (r i64) (call (sym rec) a)) (ret r)))\n    (func mid ((a i64)) -> (i64) (attrs (effects trap) (caps))\n      (block entry ((a i64)) (= (r i64) (call (sym leaf) a)) (ret r)))\n    (func hpr ((a i64)) -> (i64) (attrs (effects hp) (caps) noguard)\n      (block entry ((a i64)) (= (h i64) (l.hp.get)) (ret h)))\n    (func up ((a i64)) -> (i64) (attrs (effects trap hp) (caps))\n      (block entry ((a i64)) (= (r i64) (call (sym hpr) a)) (ret r))))"

# NHR analysis checks: transitive membership, pruning through an `hp` reader, and the local self-recursion check.
def xa_be_a64_nhr_selftest():
    pr = xa_air_parse_str(xa_be_a64_nhr_st_src())
    funcs = (xa_air_mod_funcs(tail(pr)) if al_truthy(head(pr)) else None)
    m = xa_be_a64_compute_nhr_fns(funcs)
    by_name = xa_be_a64_nhr_st_find(funcs, "rec")
    mid_fn = xa_be_a64_nhr_st_find(funcs, "mid")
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
                                            al_bool((not al_truthy(xa_be_a64_rt_nhr_p("rt_arena_enter")))) and
                                            (
                                                al_bool((not al_truthy(xa_be_a64_rt_nhr_p("rt_w1d_in_nursery")))) and
                                                al_bool((not al_truthy(xa_be_a64_rt_nhr_p("rt_alloc"))))
                                            )
                                        )
                                        if al_truthy(xa_be_a64_rt_nhr_p("rt_b_len"))
                                        else None
                                    )
                                    if (not al_truthy(xa_be_a64_fn_local_nhr_p(mid_fn)))
                                    else None
                                )
                                if al_truthy(xa_be_a64_fn_local_nhr_p(by_name))
                                else None
                            )
                            if (not ("up" in m))
                            else None
                        )
                        if (not ("hpr" in m))
                        else None
                    )
                    if ("mid" in m)
                    else None
                )
                if ("rec" in m)
                else None
            )
            if ("leaf" in m)
            else None
        )
        if (not (m is None))
        else None
    )

# Find the AIR function named `nm` in `funcs` (nil when absent).
def xa_be_a64_nhr_st_find(funcs, nm):
    if (funcs is None):
        return None
    elif al_equal(str(xa_air_fn_name(head(funcs))), nm):
        return head(funcs)
    else:
        return xa_be_a64_nhr_st_find(tail(funcs), nm)

# f64 constant checks: VFP imm8 encodability (incl. the 2^-3..31 range edges) and the exact `fmov-di` encoding.
def xa_be_a64_fconst_selftest():
    return (
        al_bool(al_num_eq(xa_be_a64_fmov_imm8(xa_be_a64_f64_to_bits(f64(1))), 112)) and
        (
            al_bool(al_num_eq(xa_be_a64_fmov_imm8(xa_be_a64_f64_to_bits(f64(3))), 8)) and
            (
                al_bool(al_num_eq(xa_be_a64_fmov_imm8(xa_be_a64_f64_to_bits(f64(-2.5))), 132)) and
                (
                    al_bool(al_num_eq(xa_be_a64_fmov_imm8(xa_be_a64_f64_to_bits(f64(0.125))), 64)) and
                    (
                        al_bool(al_num_eq(xa_be_a64_fmov_imm8(xa_be_a64_f64_to_bits(f64(31))), 63)) and
                        (
                            al_bool(al_num_eq(xa_be_a64_fmov_imm8(xa_be_a64_f64_to_bits(f64(32))), -1)) and
                            (
                                al_bool(al_num_eq(xa_be_a64_fmov_imm8(xa_be_a64_f64_to_bits(f64(0.0625))), -1)) and
                                (
                                    al_bool(al_num_eq(xa_be_a64_fmov_imm8(0), -1)) and
                                    (
                                        al_bool(al_num_eq(xa_be_a64_fmov_imm8(xa_be_a64_f64_to_bits(f64(0.1))), -1)) and
                                        (
                                            al_bool(al_num_eq(xa_be_a64_fmov_imm8(xa_be_a64_f64_to_bits(f64("inf"))), -1)) and
                                            (
                                                al_bool(al_num_eq(xa_be_a64_fmov_imm8(xa_be_a64_u64_to_i64(9223372036854775808)), -1)) and
                                                (
                                                    al_equal(xa_be_a64_inst_word([sym("fmov-di"), 1, 112], 0, None), 510529537) and
                                                    al_equal(xa_be_a64_inst_word([sym("fmov-di"), 31, 132], 0, None), 510693407)
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Post-RA peephole checks: self/dead moves, frame reload forwarding (and non-frame refusal), cbz/cbnz fusion only with
# dead flags on both paths, and `cset` sinking that stops at labels and `r` writers.
def xa_be_a64_post_peep_selftest():
    return (
        al_equal(xa_be_a64_peep_post([[sym("mov-rr"), 3, 3], [sym("ret")]]), [[sym("ret")]]) and
        (
            al_equal(xa_be_a64_peep_post([[sym("mov-rr"), 4, 5], [sym("movz"), 4, 1, 0], [sym("ret")]]), [[sym("movz"), 4, 1, 0], [sym("ret")]]) and
            (
                al_equal(xa_be_a64_peep_post([[sym("mov-rr"), 4, 5], [sym("add-i"), 4, 4, 1], [sym("ret")]]), [[sym("mov-rr"), 4, 5], [sym("add-i"), 4, 4, 1], [sym("ret")]]) and
                (
                    al_equal(xa_be_a64_peep_post([[sym("stur-x"), 5, 29, -24], [sym("ldur-x"), 5, 29, -24], [sym("ret")]]), [[sym("stur-x"), 5, 29, -24], [sym("ret")]]) and
                    (
                        al_equal(xa_be_a64_peep_post([[sym("str-x"), 5, 31, 16], [sym("ldr-x"), 6, 31, 16], [sym("ret")]]), [[sym("str-x"), 5, 31, 16], [sym("mov-rr"), 6, 5], [sym("ret")]]) and
                        (
                            al_equal(xa_be_a64_peep_post([[sym("stur-x"), 5, 0, 8], [sym("ldur-x"), 6, 0, 8], [sym("ret")]]), [[sym("stur-x"), 5, 0, 8], [sym("ldur-x"), 6, 0, 8], [sym("ret")]]) and
                            (
                                al_equal(xa_be_a64_peep_post([[sym("stur-x"), 5, 29, -8], [sym("ldur-x"), 6, 29, -16], [sym("ret")]]), [[sym("stur-x"), 5, 29, -8], [sym("ldur-x"), 6, 29, -16], [sym("ret")]]) and
                                (
                                    al_equal(xa_be_a64_peep_post([
                                        [sym("cmp-i"), 3, 0],
                                        [sym("bcond"), "eq", 7],
                                        [sym("movz"), 0, 1, 0],
                                        [sym("ret")],
                                        [sym("lbl"), 7],
                                        [sym("movz"), 0, 2, 0],
                                        [sym("ret")]
                                    ]), [
                                        [sym("cbz"), 3, 7],
                                        [sym("movz"), 0, 1, 0],
                                        [sym("ret")],
                                        [sym("lbl"), 7],
                                        [sym("movz"), 0, 2, 0],
                                        [sym("ret")]
                                    ]) and
                                    (
                                        al_equal(xa_be_a64_peep_post([
                                            [sym("cmp-i"), 3, 0],
                                            [sym("bcond"), "ne", 7],
                                            [sym("ret")],
                                            [sym("lbl"), 7],
                                            [sym("movz"), 0, 2, 0],
                                            [sym("ret")]
                                        ]), [[sym("cbnz"), 3, 7], [sym("ret")], [sym("lbl"), 7], [sym("movz"), 0, 2, 0], [sym("ret")]]) and
                                        (
                                            al_equal(xa_be_a64_peep_post([
                                                [sym("cmp-i"), 3, 0],
                                                [sym("bcond"), "eq", 7],
                                                [sym("ret")],
                                                [sym("lbl"), 7],
                                                [sym("cset"), 0, "eq"],
                                                [sym("ret")]
                                            ]), [
                                                [sym("cmp-i"), 3, 0],
                                                [sym("bcond"), "eq", 7],
                                                [sym("ret")],
                                                [sym("lbl"), 7],
                                                [sym("cset"), 0, "eq"],
                                                [sym("ret")]
                                            ]) and
                                            (
                                                al_equal(xa_be_a64_peep_post([
                                                    [sym("cmp-i"), 3, 0],
                                                    [sym("bcond"), "ne", 7],
                                                    [sym("cset"), 0, "eq"],
                                                    [sym("ret")],
                                                    [sym("lbl"), 7],
                                                    [sym("ret")]
                                                ]), [
                                                    [sym("cmp-i"), 3, 0],
                                                    [sym("bcond"), "ne", 7],
                                                    [sym("cset"), 0, "eq"],
                                                    [sym("ret")],
                                                    [sym("lbl"), 7],
                                                    [sym("ret")]
                                                ]) and
                                                (
                                                    al_equal(xa_be_a64_peep_post([[sym("cmp-i"), 3, 0], [sym("bcond"), "lt", 7], [sym("ret")], [sym("lbl"), 7], [sym("ret")]]), [[sym("cmp-i"), 3, 0], [sym("bcond"), "lt", 7], [sym("ret")], [sym("lbl"), 7], [sym("ret")]]) and
                                                    (
                                                        al_equal(xa_be_a64_peep_pre([
                                                            [sym("fcmp-d"), 0, 1],
                                                            [sym("cset"), 0, "mi"],
                                                            [sym("adr-ldr-x"), 1, "rt_val_t"],
                                                            [sym("movz"), 2, 7, 0],
                                                            [sym("cmp-i"), 0, 0],
                                                            [sym("csel"), 0, 1, 2, "ne"]
                                                        ]), [
                                                            [sym("fcmp-d"), 0, 1],
                                                            [sym("adr-ldr-x"), 1, "rt_val_t"],
                                                            [sym("movz"), 2, 7, 0],
                                                            [sym("cset"), 0, "mi"],
                                                            [sym("cmp-i"), 0, 0],
                                                            [sym("csel"), 0, 1, 2, "ne"]
                                                        ]) and
                                                        (
                                                            al_equal(xa_be_a64_peep_pre([[sym("cset"), 0, "mi"], [sym("lbl"), 9], [sym("movz"), 2, 7, 0], [sym("cmp-i"), 0, 0]]), [[sym("cset"), 0, "mi"], [sym("lbl"), 9], [sym("movz"), 2, 7, 0], [sym("cmp-i"), 0, 0]]) and
                                                            (
                                                                al_equal(xa_be_a64_peep_pre([[sym("cset"), 0, "mi"], [sym("movz"), 0, 7, 0], [sym("cmp-i"), 0, 0]]), [[sym("cset"), 0, "mi"], [sym("movz"), 0, 7, 0], [sym("cmp-i"), 0, 0]]) and
                                                                (
                                                                    al_equal(xa_be_a64_peep_pre([
                                                                        [sym("cset"), 0, "eq"],
                                                                        [sym("add-i"), 2, 1, 1],
                                                                        [sym("cmp-i"), 0, 0],
                                                                        [sym("csel"), 0, 2, 1, "ne"]
                                                                    ]), [
                                                                        [sym("add-i"), 2, 1, 1],
                                                                        [sym("cset"), 0, "eq"],
                                                                        [sym("cmp-i"), 0, 0],
                                                                        [sym("csel"), 0, 2, 1, "ne"]
                                                                    ]) and
                                                                    (
                                                                        al_equal(xa_be_a64_peep_pre([[sym("cset"), 0, "eq"], [sym("neg-r"), 2, 1], [sym("cmp-i"), 0, 0], [sym("csel"), 0, 2, 1, "ne"]]), [[sym("neg-r"), 2, 1], [sym("cset"), 0, "eq"], [sym("cmp-i"), 0, 0], [sym("csel"), 0, 2, 1, "ne"]]) and
                                                                        (
                                                                            al_equal(xa_be_a64_elide_pure_leaf_frame([
                                                                                [sym("lbl"), "f"],
                                                                                [sym("stp-pre"), 29, 30, 31, -2],
                                                                                [sym("mov-rr"), 29, 31],
                                                                                [sym("sub-i"), 31, 31, 16],
                                                                                [sym("stur-x"), 31, 29, -8],
                                                                                [sym("add-i"), 0, 0, 1],
                                                                                [sym("mov-rr"), 31, 29],
                                                                                [sym("ldp-post"), 29, 30, 31, 2],
                                                                                [sym("ret")]
                                                                            ], True, True, None, None), [[sym("lbl"), "f"], [sym("add-i"), 0, 0, 1], [sym("ret")]]) and
                                                                            (
                                                                                al_equal(xa_be_a64_elide_pure_leaf_frame([
                                                                                    [sym("lbl"), "f"],
                                                                                    [sym("stp-pre"), 29, 30, 31, -2],
                                                                                    [sym("mov-rr"), 29, 31],
                                                                                    [sym("bl"), "g"],
                                                                                    [sym("ldp-post"), 29, 30, 31, 2],
                                                                                    [sym("ret")]
                                                                                ], True, True, None, None), [
                                                                                    [sym("lbl"), "f"],
                                                                                    [sym("stp-pre"), 29, 30, 31, -2],
                                                                                    [sym("mov-rr"), 29, 31],
                                                                                    [sym("bl"), "g"],
                                                                                    [sym("ldp-post"), 29, 30, 31, 2],
                                                                                    [sym("ret")]
                                                                                ]) and
                                                                                (
                                                                                    al_equal(xa_be_a64_elide_pure_leaf_frame([
                                                                                        [sym("lbl"), "f"],
                                                                                        [sym("stp-pre"), 29, 30, 31, -2],
                                                                                        [sym("mov-rr"), 29, 31],
                                                                                        [sym("add-i"), 0, 0, 1],
                                                                                        [sym("ldp-post"), 29, 30, 31, 2],
                                                                                        [sym("ret")]
                                                                                    ], None, True, None, None), [
                                                                                        [sym("lbl"), "f"],
                                                                                        [sym("stp-pre"), 29, 30, 31, -2],
                                                                                        [sym("mov-rr"), 29, 31],
                                                                                        [sym("add-i"), 0, 0, 1],
                                                                                        [sym("ldp-post"), 29, 30, 31, 2],
                                                                                        [sym("ret")]
                                                                                    ]) and
                                                                                    (
                                                                                        al_equal(xa_be_a64_peep_pair_ldst(
                                                                                            [[sym("ldur-x"), 1, 29, -16], [sym("ldur-x"), 2, 29, -8], [sym("ret")]],
                                                                                            None
                                                                                        ), [[sym("ldp-off"), 1, 2, 29, -2], [sym("ret")]]) and
                                                                                        (
                                                                                            al_equal(xa_be_a64_peep_pair_ldst([[sym("str-d"), 0, 31, 16], [sym("str-d"), 1, 31, 24], [sym("ret")]], None), [[sym("stp-d-off"), 0, 1, 31, 2], [sym("ret")]]) and
                                                                                            (
                                                                                                al_equal(xa_be_a64_peep_pair_ldst([[sym("ldr-x"), 0, 0, 0], [sym("ldr-x"), 1, 0, 8], [sym("ret")]], None), [[sym("ldr-x"), 0, 0, 0], [sym("ldr-x"), 1, 0, 8], [sym("ret")]]) and
                                                                                                (
                                                                                                    al_equal(xa_be_a64_peep_pair_ldst([[sym("ldr-x"), 1, 0, 0], [sym("ldr-x"), 1, 0, 8], [sym("ret")]], None), [[sym("ldr-x"), 1, 0, 0], [sym("ldr-x"), 1, 0, 8], [sym("ret")]]) and
                                                                                                    al_equal(xa_be_a64_peep_pair_ldst([[sym("ldr-x"), 1, 0, 512], [sym("ldr-x"), 2, 0, 520], [sym("ret")]], None), [[sym("ldr-x"), 1, 0, 512], [sym("ldr-x"), 2, 0, 520], [sym("ret")]])
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Combined P9 AArch64 peephole/NHR/f64-constant selftest returning t, or raising with the failing group's name.
def xa_be_a64_p9_peep_selftest():
    if (not al_truthy(xa_be_a64_fconst_selftest())):
        raise RuntimeError("a64 P9 f64 constant selftest failed")
    elif (not al_truthy(xa_be_a64_post_peep_selftest())):
        raise RuntimeError("a64 P9 post-RA peephole selftest failed")
    elif (not al_truthy(xa_be_a64_nhr_selftest())):
        raise RuntimeError("a64 P9 NHR selftest failed")
    else:
        return True

# local
def xa_be_a64_hc_imm_weight(op, idx, c) -> int:
    if ((not numberp(c)) or f64p(c)):
        return 0
    elif ((al_equal(op, "l.mul") or al_equal(op, "l.umulh") or al_equal(op, "l.mulh")) and
        al_num_eq(idx, 1)):
        if ((c < 0) or (c > 65535)):
            return 8
        elif (c > 1):
            return 3
        else:
            return 0
    elif ((al_equal(op, "l.udiv") or al_equal(op, "l.sdiv")) and al_num_eq(idx, 0)):
        if ((c < 0) or (c > 65535)):
            return 6
        else:
            return 0
    elif (al_equal(op, "l.add") or
        al_equal(op, "l.sub") or
        al_equal(op, "l.lt") or
        al_equal(op, "l.le") or
        al_equal(op, "l.gt") or
        al_equal(op, "l.ge") or
        al_equal(op, "l.eq") or
        al_equal(op, "l.ne")):
        if ((c >= 0) and (c <= 4095)):
            return 0
        elif ((c < 0) or (c > 65535)):
            return 6
        else:
            return 2
    else:
        return 0

# local
def xa_be_a64_hc_add_cnt(c, w: int, cnt_m, ks):
    if (w <= 0):
        return cons(cnt_m, ks)
    else:
        prev = (cnt_m.get(c) if (c in cnt_m) else 0)
        nks = (cons(c, ks) if al_num_eq(prev, 0) else ks)
        return cons(map_put(cnt_m, c, al_wrap((prev + w))), nks)

# local
def xa_be_a64_hc_count_insts(insts: list[Any], i: int, n: int, valtbl, cnt_m, ks):
    if (i >= n):
        return cons(cnt_m, ks)
    else:
        ins = al_vec_ref(insts, i)
        op = str(xa_air_inst_op(ins))
        args = xa_air_inst_args(ins)
        dsts = xa_air_inst_dsts(ins)
        i64_ok = (
            pairp(dsts) and
            (
                al_equal(str(xa_air_v_dst_type(head(dsts))), "i64") or
                (
                    al_equal(str(xa_air_v_dst_type(head(dsts))), "b1") and
                    (
                        pairp(args) and
                        (
                            pairp(tail(args)) and
                            (
                                al_equal(str(xa_air_v_op_type(nth(0, args), valtbl)), "i64") and
                                al_equal(str(xa_air_v_op_type(nth(1, args), valtbl)), "i64")
                            )
                        )
                    )
                )
            )
        )
        if ((not al_truthy(i64_ok)) or
            (not pairp(args)) or
            (not pairp(tail(args))) or
            (al_equal(op, "l.add") and al_equal(nth(1, args), [sym("imm-i"), 0]))):
            return xa_be_a64_hc_count_insts(insts, al_wrap((i + 1)), n, valtbl, cnt_m, ks)
        else:
            a0 = nth(0, args)
            a1 = nth(1, args)
            r0 = (
                xa_be_a64_hc_add_cnt(xa_air_v_op_arg1(a0), xa_be_a64_hc_imm_weight(op, 0, xa_air_v_op_arg1(a0)), cnt_m, ks)
                if al_eq(xa_air_v_op_tag(a0), sym("imm-i"))
                else cons(cnt_m, ks)
            )
            r1 = (
                xa_be_a64_hc_add_cnt(xa_air_v_op_arg1(a1), xa_be_a64_hc_imm_weight(op, 1, xa_air_v_op_arg1(a1)), head(r0), tail(r0))
                if al_eq(xa_air_v_op_tag(a1), sym("imm-i"))
                else r0
            )
            return xa_be_a64_hc_count_insts(insts, al_wrap((i + 1)), n, valtbl, head(r1), tail(r1))

# local
def xa_be_a64_hc_count_blks(bids, bm, valtbl, cnt_m, ks):
    if (bids is None):
        return cons(cnt_m, ks)
    else:
        iv = bm.get(head(bids))
        r = xa_be_a64_hc_count_insts(iv, 0, al_len(iv), valtbl, cnt_m, ks)
        return xa_be_a64_hc_count_blks(tail(bids), bm, valtbl, head(r), tail(r))

# local
def xa_be_a64_hc_pick_best(ks, cnt_m, taken, best_k, best_w: int):
    if (ks is None):
        return best_k
    else:
        k = head(ks)
        w = cnt_m.get(k)
        if ((not (k in taken)) and (w > best_w)):
            return xa_be_a64_hc_pick_best(tail(ks), cnt_m, taken, k, w)
        else:
            return xa_be_a64_hc_pick_best(tail(ks), cnt_m, taken, best_k, best_w)

# local
def xa_be_a64_hc_pick_n(ks, cnt_m, valtbl, rem: int, id: int, km, ins_acc):
    if (rem <= 0):
        return [km, reverse(ins_acc), id]
    else:
        bk = xa_be_a64_hc_pick_best(ks, cnt_m, km, None, 3)
        if (bk is None):
            return [km, reverse(ins_acc), id]
        else:
            fr = xa_air_opt_fresh_var("_a64k_", id, valtbl)
            vn = head(fr)
            mi = xa_air_mk_inst([[vn, "i64"]], "l.add", [[sym("imm-i"), bk], [sym("imm-i"), 0]], None, None, None)
            return xa_be_a64_hc_pick_n(ks, cnt_m, valtbl, al_wrap((rem - 1)), tail(fr), map_put(km, bk, vn), cons(mi, ins_acc))

# local
def xa_be_a64_hc_rw_insts(insts: list[Any], i: int, n: int, valtbl, km, acc, chg):
    if (i >= n):
        if al_truthy(chg):
            return xa_air_list_to_vec(reverse(acc))
        else:
            return None
    else:
        ins = al_vec_ref(insts, i)
        op = str(xa_air_inst_op(ins))
        args = xa_air_inst_args(ins)
        dsts = xa_air_inst_dsts(ins)
        i64_ok = (
            pairp(dsts) and
            (
                al_equal(str(xa_air_v_dst_type(head(dsts))), "i64") or
                (
                    al_equal(str(xa_air_v_dst_type(head(dsts))), "b1") and
                    (
                        pairp(args) and
                        (
                            pairp(tail(args)) and
                            (
                                al_equal(str(xa_air_v_op_type(nth(0, args), valtbl)), "i64") and
                                al_equal(str(xa_air_v_op_type(nth(1, args), valtbl)), "i64")
                            )
                        )
                    )
                )
            )
        )
        if ((not al_truthy(i64_ok)) or
            (not pairp(args)) or
            (not pairp(tail(args))) or
            (al_equal(op, "l.add") and al_equal(nth(1, args), [sym("imm-i"), 0]))):
            return xa_be_a64_hc_rw_insts(insts, al_wrap((i + 1)), n, valtbl, km, cons(ins, acc), chg)
        else:
            a0 = nth(0, args)
            a1 = nth(1, args)
            h0 = (
                al_eq(xa_air_v_op_tag(a0), sym("imm-i")) and
                (
                    al_bool((xa_be_a64_hc_imm_weight(op, 0, xa_air_v_op_arg1(a0)) > 0)) and
                    al_bool((xa_air_v_op_arg1(a0) in km))
                )
            )
            h1 = (
                al_eq(xa_air_v_op_tag(a1), sym("imm-i")) and
                (
                    al_bool((xa_be_a64_hc_imm_weight(op, 1, xa_air_v_op_arg1(a1)) > 0)) and
                    al_bool((xa_air_v_op_arg1(a1) in km))
                )
            )
            if (al_truthy(h0) or al_truthy(h1)):
                na0 = ([sym("var"), km.get(xa_air_v_op_arg1(a0))] if al_truthy(h0) else a0)
                na1 = ([sym("var"), km.get(xa_air_v_op_arg1(a1))] if al_truthy(h1) else a1)
                nins = xa_air_mk_inst(
                    dsts,
                    xa_air_inst_op(ins),
                    cons(na0, cons(na1, tail(tail(args)))),
                    xa_air_inst_facts(ins),
                    xa_air_inst_src(ins),
                    xa_air_inst_attrs(ins)
                )
                return xa_be_a64_hc_rw_insts(insts, al_wrap((i + 1)), n, valtbl, km, cons(nins, acc), True)
            else:
                return xa_be_a64_hc_rw_insts(insts, al_wrap((i + 1)), n, valtbl, km, cons(ins, acc), chg)

# local
def xa_be_a64_hc_rw_blks(bids, bm, valtbl, km):
    if (bids is None):
        return bm
    else:
        b = head(bids)
        iv = bm.get(b)
        nv = xa_be_a64_hc_rw_insts(iv, 0, al_len(iv), valtbl, km, None, None)
        return xa_be_a64_hc_rw_blks(tail(bids), (bm if (nv is None) else map_put(bm, b, nv)), valtbl, km)

# local
def xa_be_a64_hc_loops(hdrs, hm, preds_m, rn, rpo, blocks, blkidx, valtbl, bm, entry_ins, id: int, chg):
    if (hdrs is None):
        return [bm, entry_ins, id, chg]
    else:
        h = head(hdrs)
        li = xa_air_opt_licm_loop_info(h, hm, preds_m, rn, rpo, bm, blocks, blkidx, valtbl)
        bids = nth(1, li)
        pre = nth(2, li)
        if ((pre is None) or (not al_truthy(xa_air_opt_lh_loop_safe_p(bids, bm)))):
            return xa_be_a64_hc_loops(tail(hdrs), hm, preds_m, rn, rpo, blocks, blkidx, valtbl, bm, entry_ins, id, chg)
        else:
            cr = xa_be_a64_hc_count_blks(bids, bm, valtbl, {}, None)
            pr = xa_be_a64_hc_pick_n(tail(cr), head(cr), valtbl, 6, id, {}, None)
            km = nth(0, pr)
            pins = nth(1, pr)
            if (pins is None):
                return xa_be_a64_hc_loops(tail(hdrs), hm, preds_m, rn, rpo, blocks, blkidx, valtbl, bm, entry_ins, nth(2, pr), chg)
            else:
                bm1 = xa_be_a64_hc_rw_blks(bids, bm, valtbl, km)
                if al_eq(pre, sym("entry")):
                    return xa_be_a64_hc_loops(tail(hdrs), hm, preds_m, rn, rpo, blocks, blkidx, valtbl, bm1, xa_append_fast(entry_ins, pins), nth(2, pr), True)
                else:
                    pv = bm1.get(pre)
                    npv = xa_air_opt_licm_vec_append(pv, 0, al_len(pv), pins, None)
                    return xa_be_a64_hc_loops(tail(hdrs), hm, preds_m, rn, rpo, blocks, blkidx, valtbl, map_put(bm1, pre, npv), entry_ins, nth(2, pr), True)

# Hoist up to 6 multi-instruction / >12-bit immediates out of call-free natural loops on AArch64.
def xa_be_a64_hoist_loop_consts(fn):
    blocks = xa_air_fn_blocks(fn)
    nb = (al_len(blocks) if vecp(blocks) else 0)
    blkidx = xa_air_fn_blkidx(fn)
    if ((nb <= 1) or
        (blkidx is None) or
        al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(fn), "isr")) or
        (not al_truthy(xa_air_opt_licm_has_retreat_p(blocks, 0, nb, blkidx))) or
        al_truthy(xa_air_opt_has_handler_p(blocks, 0, nb)) or
        al_truthy(xa_air_opt_rpo_has_hcase_p(xa_air_opt_licm_iota(0, nb, None), blocks))):
        return fn
    else:
        valtbl = xa_air_fn_valtbl(fn)
        pri = xa_air_opt_blks_pri(blocks, blkidx)
        preds_m = nth(0, pri)
        rpo = nth(1, pri)
        idom = nth(2, pri)
        hm = xa_air_opt_licm_backedges(rpo, blocks, blkidx, idom, {})
        if al_num_eq(al_len(hm), 0):
            return fn
        else:
            rn = xa_air_opt_build_rpo_num(rpo, 0, {})
            bm0 = xa_air_opt_licm_bm_init(blocks, 0, nb, {})
            hdrs = xa_air_opt_licm_headers(rpo, hm, None)
            res = xa_be_a64_hc_loops(hdrs, hm, preds_m, rn, rpo, blocks, blkidx, valtbl, bm0, None, 0, None)
            if (not al_truthy(nth(3, res))):
                return fn
            else:
                blks = xa_air_opt_licm_blks_from_bm(blocks, 0, nb, nth(0, res), None)
                blks2 = (
                    blks
                    if (nth(1, res) is None)
                    else xa_air_opt_licm_entry_pre(blks, nth(1, res), blkidx, valtbl)
                )
                return xa_air_opt_rebuild_fn(fn, xa_air_list_to_vec(blks2))

