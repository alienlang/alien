# [Alien pure view (python) | 127 fns, 0 structs | 0 effectful]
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
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Emit prologue + entry parameter setup
# Push `cnt` tagged-nil (7) qwords in a counted prologue to zero-initialize GC spill/staging slots.
def xa_be_x64_push_nil_slots(cnt, st):
    if (cnt <= 0):
        return st
    else:
        return xa_be_x64_push_nil_slots(al_wrap((cnt - 1)), xa_be_x64_emit([20, 7], st))

# Push callee-saved root GPRs directly into the counted GC frame area so GC scans and updates them.
def xa_be_x64_push_roots(regs, st):
    if (regs is None):
        return st
    else:
        return xa_be_x64_push_roots(tail(regs), xa_be_x64_emit([18, xa_be_x64_gpr_id(head(regs))], st))

# Save callee-saved GPRs to their raw rbp-relative slots in uncounted (non-GC) frames.
def xa_be_x64_save_raw_roots(pairs, st):
    if (pairs is None):
        return st
    else:
        p = head(pairs)
        rid = xa_be_x64_gpr_id(head(p))
        off = tail(p)
        return xa_be_x64_save_raw_roots(tail(pairs), xa_be_x64_emit([3, 5, off, rid], st))

# Reload callee-saved root GPRs from the counted GC slots [rbp - 16 - 8*idx] during epilogue or catch entry.
def xa_be_x64_restore_roots_counted(regs, idx, st):
    if (regs is None):
        return st
    else:
        rid = xa_be_x64_gpr_id(head(regs))
        off = xa_be_x64_gc_slot_off(idx)
        return xa_be_x64_restore_roots_counted(tail(regs), al_wrap((idx + 1)), xa_be_x64_emit([2, rid, 5, off], st))

# Reload callee-saved GPRs from their raw rbp-relative save slots in uncounted epilogues.
def xa_be_x64_restore_roots_raw(pairs, st):
    if (pairs is None):
        return st
    else:
        p = head(pairs)
        rid = xa_be_x64_gpr_id(head(p))
        off = tail(p)
        return xa_be_x64_restore_roots_raw(tail(pairs), xa_be_x64_emit([2, rid, 5, off], st))

# When (prof-fid N) is set, increment call counter xpc_N_c and record entry RDTSC into the frame.
def xa_be_x64_emit_prof_entry(fr, st):
    fid = xa_be_x64_fr_prof_fid(fr)
    if (fid is None):
        return st
    else:
        clbl = ("xpc_" + str(fid) + "_c")
        poff = xa_be_x64_fr_prof_off(fr)
        __th_1 = st
        __th_2 = xa_be_x64_emit([16, 11, clbl], __th_1)
        __th_3 = xa_be_x64_emit([11, 11, 1], __th_2)
        __th_4 = xa_be_x64_emit([17, clbl, 11], __th_3)
        __th_5 = xa_be_x64_emit([18, 2], __th_4)
        __th_6 = xa_be_x64_emit([18, 0], __th_5)
        __th_7 = xa_be_x64_emit([68], __th_6)
        __th_8 = xa_be_x64_emit([34, 2, 32], __th_7)
        __th_9 = xa_be_x64_emit([25, 0, 2], __th_8)
        __th_10 = xa_be_x64_emit([3, 5, poff, 0], __th_9)
        __th_11 = xa_be_x64_emit([19, 0], __th_10)
        return xa_be_x64_emit([19, 2], __th_11)

# When (prof-fid N) is set, add elapsed RDTSC cycles since entry into accumulator xpc_N_t.
def xa_be_x64_emit_prof_exit(fr, st):
    fid = xa_be_x64_fr_prof_fid(fr)
    if (fid is None):
        return st
    else:
        tlbl = ("xpc_" + str(fid) + "_t")
        poff = xa_be_x64_fr_prof_off(fr)
        __th_1 = st
        __th_2 = xa_be_x64_emit([18, 2], __th_1)
        __th_3 = xa_be_x64_emit([18, 0], __th_2)
        __th_4 = xa_be_x64_emit([68], __th_3)
        __th_5 = xa_be_x64_emit([34, 2, 32], __th_4)
        __th_6 = xa_be_x64_emit([25, 0, 2], __th_5)
        __th_7 = xa_be_x64_emit([2, 11, 5, poff], __th_6)
        __th_8 = xa_be_x64_emit([24, 0, 11], __th_7)
        __th_9 = xa_be_x64_emit([16, 11, tlbl], __th_8)
        __th_10 = xa_be_x64_emit([23, 11, 0], __th_9)
        __th_11 = xa_be_x64_emit([17, tlbl, 11], __th_10)
        __th_12 = xa_be_x64_emit([19, 0], __th_11)
        return xa_be_x64_emit([19, 2], __th_12)

# Flatten string/symbol/list entry alias specifications into a list of assembly label names.
def xa_be_x64_collect_entry_names(xs, acc):
    if (xs is None):
        return acc
    else:
        x = head(xs)
        if stringp(x):
            return xa_be_x64_collect_entry_names(tail(xs), cons(x, acc))
        elif symbolp(x):
            return xa_be_x64_collect_entry_names(tail(xs), cons(symbol_to_string(x), acc))
        elif pairp(x):
            if al_truthy(xa_air_proper_list_p(x)):
                return xa_be_x64_collect_entry_names(xa_append_fast(x, tail(xs)), acc)
            else:
                return xa_be_x64_collect_entry_names(tail(xs), acc)
        else:
            return xa_be_x64_collect_entry_names(tail(xs), acc)

# Extract additional public entry labels declared via (entry ...) function attributes.
def xa_be_x64_fn_entry_aliases(attrs, acc):
    if (attrs is None):
        return reverse(acc)
    else:
        it = head(attrs)
        if (pairp(it) and al_equal(str(head(it)), "entry") and pairp(tail(it))):
            return xa_be_x64_fn_entry_aliases(tail(attrs), xa_be_x64_collect_entry_names(tail(it), acc))
        else:
            return xa_be_x64_fn_entry_aliases(tail(attrs), acc)

# Emit label definitions for all extra function entry aliases at the function's start address.
def xa_be_x64_emit_entry_aliases(aliases, st):
    if (aliases is None):
        return st
    else:
        return xa_be_x64_emit_entry_aliases(tail(aliases), xa_be_x64_emit([0, head(aliases)], st))

# Emit the sandbox fuel tick: decrement the gs:[328] budget through r11 and `jl rt_sandbox_fuel_err` once it goes
# negative (direct jump: only valid where rsp == 8 mod 16, i.e. a function entry or a frameless body).
def xa_be_x64_emit_sb_fuel(st):
    __th_1 = st
    __th_2 = xa_be_x64_emit([70, 11, 328], __th_1)
    __th_3 = xa_be_x64_emit([12, 11, 1], __th_2)
    __th_4 = xa_be_x64_emit([71, 328, 11], __th_3)
    return xa_be_x64_emit([5, "l", "rt_sandbox_fuel_err"], __th_4)

# Loop-header sandbox fuel tick: frameless functions keep rsp == 8 (mod 16) so the direct `jl` matches the callee
# ABI; framed bodies sit at rsp == 0 (mod 16), so branch to a cold stub that CALLs rt_sandbox_fuel_err instead.
def xa_be_x64_emit_sb_fuel_loop(frameless_p, st):
    if al_truthy(frameless_p):
        return xa_be_x64_emit_sb_fuel(st)
    else:
        lr = xa_be_x64_new_lbl(".Lsbf_", st)
        lsbf = head(lr)
        __th_1 = tail(lr)
        __th_2 = xa_be_x64_emit([70, 11, 328], __th_1)
        __th_3 = xa_be_x64_emit([12, 11, 1], __th_2)
        __th_4 = xa_be_x64_emit([71, 328, 11], __th_3)
        __th_5 = xa_be_x64_emit([5, "l", lsbf], __th_4)
        __th_6 = xa_be_x64_emit_cold([0, lsbf], __th_5)
        __th_7 = xa_be_x64_emit_cold([9, "rt_sandbox_fuel_err"], __th_6)
        return xa_be_x64_emit_cold([75], __th_7)

# Emit the `gs:[504]` entry stack guard; frames larger than 4 KiB add `frame-bytes` to the limit
# with unsigned-wrap trapping so a large `sub rsp` cannot jump into or past a guard page.
def xa_be_x64_emit_stack_guard(frame_bytes, st):
    if (frame_bytes <= 4096):
        __th_1 = st
        __th_2 = xa_be_x64_emit([70, 11, 504], __th_1)
        __th_3 = xa_be_x64_emit([22, 4, 11], __th_2)
        return xa_be_x64_emit([5, "be", "rt_sb_stack_err"], __th_3)
    elif al_truthy(xa_be_x64_i32_fits(frame_bytes)):
        lr = xa_be_x64_new_lbl(".Lsg_", st)
        lok = head(lr)
        __th_1 = tail(lr)
        __th_2 = xa_be_x64_emit([70, 11, 504], __th_1)
        __th_3 = xa_be_x64_emit([28, 11, 11], __th_2)
        __th_4 = xa_be_x64_emit([5, "e", lok], __th_3)
        __th_5 = xa_be_x64_emit([11, 11, frame_bytes], __th_4)
        __th_6 = xa_be_x64_emit([5, "b", "rt_sb_stack_err"], __th_5)
        __th_7 = xa_be_x64_emit([22, 4, 11], __th_6)
        __th_8 = xa_be_x64_emit([5, "be", "rt_sb_stack_err"], __th_7)
        return xa_be_x64_emit([0, lok], __th_8)
    else:
        lr = xa_be_x64_new_lbl(".Lsg_", st)
        lok = head(lr)
        __th_1 = tail(lr)
        __th_2 = xa_be_x64_emit([70, 11, 504], __th_1)
        __th_3 = xa_be_x64_emit([28, 11, 11], __th_2)
        __th_4 = xa_be_x64_emit([5, "e", lok], __th_3)
        __th_5 = xa_be_x64_emit([7, "rt_sb_stack_err"], __th_4)
        return xa_be_x64_emit([0, lok], __th_5)

# Emit the function entry label(s), gs:[504] stack overflow guard (unless noguard), the sandbox frame-size cap and
# fuel tick (sandbox JIT units), counted/uncounted/frameless frame setup, callee-root saves, and optional profiler hook.
# A counted frame whose GC slot count the GC walkers could not scan fails the compile (`xa-frame-slots-check`).
def xa_be_x64_emit_prologue_opts(fn_lbl, aliases, noguard_p, fr, st):
    counted_p = xa_be_x64_fr_counted_p(fr)
    frameless_p = xa_be_x64_fr_frameless_p(fr)
    n_tot = xa_be_x64_fr_n_tot(fr)
    saved_roots = xa_be_x64_fr_saved_roots(fr)
    k_roots = xa_list_len(saved_roots)
    raw_sub = xa_be_x64_fr_raw_sub(fr)
    tot_bytes = xa_be_x64_fr_tot_bytes(fr)
    sb_p = (xa_cmod_sandbox_p(nth(2, st)) if (not al_truthy(noguard_p)) else None)
    _sb_fchk = (
        raise_err("Sandbox frame size limit exceeded")
        if (al_truthy(sb_p) and (tot_bytes > 32768))
        else True
    )
    _gc_fchk = (xa_frame_slots_check(n_tot) if al_truthy(counted_p) else 0)
    st0 = xa_be_x64_emit_entry_aliases(aliases, xa_be_x64_emit([0, fn_lbl], st))
    st1a = (
        st0
        if al_truthy(noguard_p)
        else xa_be_x64_emit_stack_guard((0 if al_truthy(frameless_p) else al_wrap((tot_bytes + 16))), st0)
    )
    st1 = (xa_be_x64_emit_sb_fuel(st1a) if al_truthy(sb_p) else st1a)
    if al_truthy(frameless_p):
        return st1
    elif al_truthy(counted_p):
        st2 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (lambda __th_3: xa_be_x64_emit([20, n_tot], __th_3))(xa_be_x64_emit([1, 5, 4], __th_2))
                )(xa_be_x64_emit([18, 5], __th_1))
        )(st1)
        st3 = xa_be_x64_push_roots(saved_roots, st2)
        st4 = xa_be_x64_push_nil_slots(al_wrap((n_tot - k_roots)), st3)
        st5 = (xa_be_x64_emit([12, 4, raw_sub], st4) if (raw_sub > 0) else st4)
        return xa_be_x64_emit_prof_entry(fr, st5)
    else:
        sraw = xa_be_x64_fr_saved_raw_offs(fr)
        st2 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                xa_be_x64_emit([20, xa_be_x64_nhr_hdr_tag(sraw)], __th_3)
                        )(xa_be_x64_emit([1, 5, 4], __th_2))
                )(xa_be_x64_emit([18, 5], __th_1))
        )(st1)
        __th_1 = (xa_be_x64_emit([12, 4, raw_sub], st2) if (raw_sub > 0) else st2)
        __th_2 = xa_be_x64_save_raw_roots(sraw, __th_1)
        return xa_be_x64_emit_prof_entry(fr, __th_2)

# Emit the standard guarded prologue with no extra entry aliases.
def xa_be_x64_emit_prologue(fn_lbl, fr, st):
    return xa_be_x64_emit_prologue_opts(fn_lbl, None, None, fr, st)

# Restore callee-saved roots and tear down the rbp/rsp stack frame (no-op for frameless leaves).
def xa_be_x64_emit_epilogue(fr, st):
    if al_truthy(xa_be_x64_fr_frameless_p(fr)):
        return st
    elif al_truthy(xa_be_x64_fr_counted_p(fr)):
        __th_1 = st
        __th_2 = xa_be_x64_restore_roots_counted(xa_be_x64_fr_saved_roots(fr), 0, __th_1)
        __th_3 = xa_be_x64_emit([1, 4, 5], __th_2)
        return xa_be_x64_emit([19, 5], __th_3)
    else:
        __th_1 = st
        __th_2 = xa_be_x64_restore_roots_raw(xa_be_x64_fr_saved_raw_offs(fr), __th_1)
        __th_3 = xa_be_x64_emit([1, 4, 5], __th_2)
        return xa_be_x64_emit([19, 5], __th_3)

# Build a fast lookup set of vreg ids whose RA live interval has a valid start position.
def xa_be_x64_live_vids_map(ivs, m):
    if (ivs is None):
        return m
    else:
        iv = head(ivs)
        s = xa_air_ra_iv_start(iv)
        return xa_be_x64_live_vids_map(tail(ivs), (map_put(m, xa_air_ra_iv_vid(iv), True) if (s >= 0) else m))

# Largest vreg id a dense live-set bit table covers: 4000 slots (32000 bytes) stay below the 32 KiB young-generation
# object limit and bound the whole-vector copy each `i64-vec-set` makes in the Stage-0 VM.
def xa_be_x64_live_vids_cap() -> int:
    return 4000

# Sets slot `vid` of an `nv`-slot dense live-set bit table for every interval with a valid start position, or nil
# for an interval whose vreg id falls outside the table (RA leaves ids equal to their vreg index except on its
# restart path), which sends the caller back to the hash set.
# local
# !unique: v: !i64-vec
def xa_be_x64_live_vids_fill(ivs, v: list[int], nv: int):
    if (ivs is None):
        return v
    else:
        iv = head(ivs)
        s = xa_air_ra_iv_start(iv)
        vid = xa_air_ra_iv_vid(iv)
        if (s < 0):
            return xa_be_x64_live_vids_fill(tail(ivs), v, nv)
        elif (numberp(vid) and (vid >= 0) and (vid < nv)):
            return xa_be_x64_live_vids_fill(tail(ivs), i64_vec_set(v, vid, 1), nv)
        else:
            return None

# Live-vreg set of an RA interval list over `nv` vregs as a dense bit table, falling back to the hash set past the
# dense cap or for an out-of-range id. Read it only through xa-be-x64-live-vid-p: a function's hundreds of live
# vreg ids cost one vector slot each here instead of a hashed map insertion.
def xa_be_x64_live_vids(ivs, nv: int):
    if ((nv <= 0) or (nv > xa_be_x64_live_vids_cap())):
        return xa_be_x64_live_vids_map(ivs, {})
    else:
        v = xa_be_x64_live_vids_fill(ivs, ([0] * nv), nv)
        if (v is None):
            return xa_be_x64_live_vids_map(ivs, {})
        else:
            return v

# True when vreg id `vid` has a live RA interval in either live-set representation (a nil id is never live).
def xa_be_x64_live_vid_p(live_m, vid):
    if isinstance(live_m, list):
        return (
            numberp(vid) and
            (
                al_bool((vid >= 0)) and
                (al_bool((vid < al_len(live_m))) and al_bool(al_num_eq(al_vec_ref(live_m, vid), 1)))
            )
        )
    else:
        return al_bool((vid in live_m))

# Bounds-check an overflow argument slot against the 1024-qword gs:[512..] thread-context buffer.
def xa_be_x64_extra_arg_slot_ok_p(eidx, rk):
    nq = (2 if al_eq(rk, sym("simd")) else 1)
    return al_bool((al_wrap((eidx + nq)) <= 1024))

# Split incoming parameters into SysV register parcopy pairs (6 GPR, 8 XMM), gs:[512..]
# overflow loads (skipping dead parameters), and `has-extra-p` so stale gs:[200] is always cleared.
def xa_be_x64_entry_param_split(params, gidx, fidx, eidx, loc_map, vmap, live_m, target, reg_pairs, extras):
    if (params is None):
        if (eidx > 1024):
            raise RuntimeError(("x64 entry extra-args overflow: max 1024 qwords, got " + str(eidx)))
        else:
            return [reverse(reg_pairs), reverse(extras), al_bool((eidx > 0))]
    else:
        p = head(params)
        pname = xa_air_v_param_name(p)
        pty = xa_air_v_param_type(p)
        rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(pty))
        fp_or_simd = (al_eq(rk, sym("fp")) or al_eq(rk, sym("simd")))
        simd_p = al_eq(rk, sym("simd"))
        vid0 = xa_air_ra_vmap_get(vmap, pname)
        vid = (-1 if (vid0 is None) else vid0)
        live_p = (xa_be_x64_live_vid_p(live_m, vid) if (vid >= 0) else None)
        loc_raw = (None if (not al_truthy(live_p)) else loc_map.get(vid))
        loc = (
            [sym("simd-slot"), nth(1, loc_raw)]
            if ((not (loc_raw is None)) and al_truthy(simd_p) and al_truthy(xa_air_ra_raw_slot_p(loc_raw)))
            else loc_raw
        )
        targs = xa_air_ra_tgt_args(target)
        tfp = xa_air_ra_tgt_fp(target)
        if al_truthy(fp_or_simd):
            if (fidx < 8):
                return xa_be_x64_entry_param_split(tail(params), gidx, al_wrap((fidx + 1)), eidx, loc_map, vmap, live_m, target, (reg_pairs if (loc is None) else cons(cons(loc, nth(fidx, tfp)), reg_pairs)), extras)
            else:
                next_eidx = al_wrap((eidx + (2 if al_truthy(simd_p) else 1)))
                if (not al_truthy(xa_be_x64_extra_arg_slot_ok_p(eidx, rk))):
                    raise RuntimeError(("x64 entry extra-args overflow at slot " + str(eidx)))
                else:
                    return xa_be_x64_entry_param_split(tail(params), gidx, al_wrap((fidx + 1)), next_eidx, loc_map, vmap, live_m, target, reg_pairs, (extras if (loc is None) else cons([eidx, rk, loc], extras)))
        elif (gidx < 6):
            return xa_be_x64_entry_param_split(tail(params), al_wrap((gidx + 1)), fidx, eidx, loc_map, vmap, live_m, target, (reg_pairs if (loc is None) else cons(cons(loc, nth(gidx, targs)), reg_pairs)), extras)
        else:
            if (not al_truthy(xa_be_x64_extra_arg_slot_ok_p(eidx, sym("gpr")))):
                raise RuntimeError(("x64 entry extra-args overflow at slot " + str(eidx)))
            else:
                return xa_be_x64_entry_param_split(tail(params), al_wrap((gidx + 1)), fidx, al_wrap((eidx + 1)), loc_map, vmap, live_m, target, reg_pairs, (extras if (loc is None) else cons([eidx, rk, loc], extras)))

# Load overflow parameters (>6 GPR / >8 XMM) from gs:[512..] and clear gs:[200] extra-argc whenever
# any overflow slot exists, even if all overflow parameters are dead.
def xa_be_x64_load_extra_params(has_extra_p, extras, fr, st):
    if (not al_truthy(has_extra_p)):
        return st
    else:
        __th_1 = st
        __th_2 = xa_be_x64_load_extra_params_loop(extras, fr, __th_1)
        return xa_be_x64_emit([150, 200, 0], __th_2)

# Emit per-slot loads from the thread-context extra-args buffer into allocated GPR/XMM/stack locations.
def xa_be_x64_load_extra_params_loop(extras, fr, st):
    if (extras is None):
        return st
    else:
        it = head(extras)
        eidx = nth(0, it)
        rk = nth(1, it)
        _chk = (
            None
            if al_truthy(xa_be_x64_extra_arg_slot_ok_p(eidx, rk))
            else raise_err(("x64 callee extra-args overflow at slot " + str(eidx)))
        )
        xloc = xa_be_x64_resolve_loc_typed(nth(2, it), al_eq(rk, sym("simd")), fr)
        off = al_wrap((512 + al_wrap((8 * eidx))))
        st1 = ((
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            xa_be_x64_emit([97, tail(xloc), 11, off], __th_2)
                    )(xa_be_x64_emit([70, 11, 0], __th_1))
            )(st)
            if al_eq(head(xloc), sym("xmm"))
            else (
                lambda tx, tmp0:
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
                                                            xa_be_x64_emit([97, tx, 5, tmp0], __th_5)
                                                    )(xa_be_x64_store_xmm(xloc, tx, fr, __th_4))
                                            )(xa_be_x64_emit([97, tx, 11, off], __th_3))
                                    )(xa_be_x64_emit([70, 11, 0], __th_2))
                            )(xa_be_x64_emit([98, 5, tmp0, tx], __th_1))
                    )(st)
            )(xa_be_x64_pick_xmm_temp(None), xa_be_x64_fr_tmp0(fr))
        ) if al_eq(rk, sym("simd")) else ((
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            xa_be_x64_emit([79, tail(xloc), 11], __th_2)
                    )(xa_be_x64_emit([70, 11, off], __th_1))
            )(st)
            if al_eq(head(xloc), sym("xmm"))
            else (
                lambda __th_1:
                    (lambda __th_2: xa_be_x64_store_gpr(xloc, 11, __th_2))(xa_be_x64_emit([70, 11, off], __th_1))
            )(st)
        ) if al_eq(rk, sym("fp")) else (xa_be_x64_emit([70, tail(xloc), off], st) if al_eq(head(xloc), sym("gpr")) else (
            lambda __th_1:
                (lambda __th_2: xa_be_x64_store_gpr(xloc, 11, __th_2))(xa_be_x64_emit([70, 11, off], __th_1))
        )(st))))
        return xa_be_x64_load_extra_params_loop(tail(extras), fr, st1)

# Build entry parallel-copy pairs capturing closure-self from r10 for live l.clo.self vregs.
def xa_be_x64_clo_self_pairs(vids, loc_map, live_m, acc):
    if (vids is None):
        return reverse(acc)
    else:
        vid = head(vids)
        live_p = xa_be_x64_live_vid_p(live_m, vid)
        loc = (loc_map.get(vid) if al_truthy(live_p) else None)
        return xa_be_x64_clo_self_pairs(tail(vids), loc_map, live_m, (acc if (loc is None) else cons(cons(loc, "r10"), acc)))

# Resolve and emit cycle-free entry parameter and r10 closure-self copies plus overflow arg loads.
def xa_be_x64_emit_entry_params(air_fn, ra_res, loc_map, vmap, fr, target, clo_self_vids, st):
    params = xa_air_fn_params(air_fn)
    live_m = xa_be_x64_fr_live_m(fr)
    sp = xa_be_x64_entry_param_split(params, 0, 0, 0, loc_map, vmap, live_m, target, None, None)
    clo_pairs = xa_be_x64_clo_self_pairs(clo_self_vids, loc_map, live_m, None)
    reg_pairs = xa_append_fast(nth(0, sp), clo_pairs)
    extras = nth(1, sp)
    has_extra_p = nth(2, sp)
    movs = (None if (reg_pairs is None) else xa_be_x64_resolve_parcopy_fr(reg_pairs, fr))
    if (pairp(movs) and al_eq(head(movs), sym("err"))):
        raise RuntimeError(("Entry parcopy error: " + nth(1, movs)))
    else:
        st1 = xa_be_x64_emit_parcopy_movs(movs, fr, st)
        return xa_be_x64_load_extra_params(has_extra_p, extras, fr, st1)

# Map immediate multipliers 3, 5, and 9 to LEA SIB scale shifts (1, 2, 3) for single-cycle multiply.
def xa_be_x64_mul_lea_sc(imm):
    if al_num_eq(imm, 3):
        return 1
    elif al_num_eq(imm, 5):
        return 2
    elif al_num_eq(imm, 9):
        return 3
    else:
        return 0

# Count trailing zero bits of a positive integer to compute log2 for power-of-two shift lowering, or -1 if non-power-of-two.
def xa_be_x64_pow2_shift_loop(n, sh):
    if al_num_eq(n, 1):
        return sh
    elif al_num_eq((n & 1), 1):
        return -1
    else:
        return xa_be_x64_pow2_shift_loop((n >> 1), al_wrap((sh + 1)))

# Return log2(imm) when `imm >= 2` is an exact power of two for shift strength reduction, or -1 otherwise.
def xa_be_x64_pow2_shift(imm):
    if ((imm >= 2) and al_num_eq((imm & al_wrap((imm - 1))), 0)):
        return xa_be_x64_pow2_shift_loop(imm, 0)
    else:
        return -1

# Return true if an AIR type string is a 64-bit GPR-wide value (`i64`, `val`, or `ptr`).
def xa_be_x64_w64_p(dty):
    return (al_equal(dty, "i64") or (al_equal(dty, "val") or al_equal(dty, "ptr")))

# Helper for 2-operand ALU on GPRs (handles any combination of reg/mem/imm)
def xa_be_x64_emit_alu_gpr(rr_op, ri_op, dst_xloc, op_a0, op_b0, dty, loc_map, vmap, fr, data_map, st):
    comm_p = (
        al_bool(al_num_eq(rr_op, 23)) or
        (
            al_bool(al_num_eq(rr_op, 37)) or
            (
                al_bool(al_num_eq(rr_op, 26)) or
                (al_bool(al_num_eq(rr_op, 25)) or al_bool(al_num_eq(rr_op, 27)))
            )
        )
    )
    swap_ab = (
        (
            al_eq(xa_air_v_op_tag(op_a0), sym("imm-i")) and
            al_bool((not al_eq(xa_air_v_op_tag(op_b0), sym("imm-i"))))
        )
        if al_truthy(comm_p)
        else None
    )
    op_a = (op_b0 if al_truthy(swap_ab) else op_a0)
    op_b = (op_a0 if al_truthy(swap_ab) else op_b0)
    a_var_p = al_eq(xa_air_v_op_tag(op_a), sym("var"))
    b_var_p = al_eq(xa_air_v_op_tag(op_b), sym("var"))
    a_xloc = (xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr) if al_truthy(a_var_p) else None)
    b_xloc = (xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr) if al_truthy(b_var_p) else None)
    dg = xa_be_x64_op_gpr_id(dst_xloc)
    ag = (xa_be_x64_op_gpr_id(a_xloc) if al_truthy(a_var_p) else -1)
    bg = (xa_be_x64_op_gpr_id(b_xloc) if al_truthy(b_var_p) else -1)
    b_imm_ok = (
        (
            xa_be_x64_i32_fits(xa_air_v_op_arg1(op_b))
            if al_eq(xa_air_v_op_tag(op_b), sym("imm-i"))
            else None
        )
        if (not (ri_op is None))
        else None
    )
    if (al_num_eq(rr_op, 26) and
        al_truthy(xa_be_x64_w64_p(dty)) and
        al_eq(xa_air_v_op_tag(op_b), sym("imm-i")) and
        al_equal(xa_air_v_op_arg1(op_b), 4294967295)):
        r_d = (dg if (dg >= 0) else 11)
        if (ag >= 0):
            __th_1 = st
            __th_2 = xa_be_x64_emit([56, r_d, ag], __th_1)
            return xa_be_x64_store_gpr(dst_xloc, r_d, __th_2)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, None, data_map, __th_1)
            __th_3 = xa_be_x64_emit([56, r_d, r_d], __th_2)
            return xa_be_x64_store_gpr(dst_xloc, r_d, __th_3)
    elif (al_num_eq(rr_op, 24) and
        al_eq(xa_air_v_op_tag(op_a), sym("imm-i")) and
        al_equal(xa_air_v_op_arg1(op_a), 0) and
        al_truthy(b_var_p)):
        r_d = (dg if (dg >= 0) else 11)
        __th_1 = st
        __th_2 = xa_be_x64_load_op_gpr(op_b, r_d, loc_map, vmap, fr, None, data_map, __th_1)
        __th_3 = xa_be_x64_emit([61, r_d], __th_2)
        __th_4 = xa_be_x64_wrap_reg_width(r_d, dty, True, __th_3)
        return xa_be_x64_store_gpr(dst_xloc, r_d, __th_4)
    elif al_truthy(b_imm_ok):
        r_d = (dg if (dg >= 0) else 11)
        imm = xa_air_v_op_arg1(op_b)
        w64_p = xa_be_x64_w64_p(dty)
        mul_sc = (
            xa_be_x64_mul_lea_sc(imm)
            if (al_num_eq(ri_op, 77) and (ag >= 0) and (not al_num_eq((ag & 7), 4)))
            else 0
        )
        mul_sh = (xa_be_x64_pow2_shift(imm) if al_num_eq(ri_op, 77) else -1)
        st1 = (xa_be_x64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, None, data_map, st) if (al_truthy(w64_p) and
            al_num_eq(imm, 0) and
            (al_num_eq(ri_op, 11) or al_num_eq(ri_op, 12) or al_num_eq(ri_op, 32) or al_num_eq(ri_op, 33))) else (xa_be_x64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, None, data_map, st) if (al_truthy(w64_p) and
            ((al_num_eq(ri_op, 31) and al_num_eq(imm, -1)) or (al_num_eq(ri_op, 77) and al_num_eq(imm, 1)))) else (xa_be_x64_emit([4, r_d, 0], st) if (al_num_eq(imm, 0) and (al_num_eq(ri_op, 77) or al_num_eq(ri_op, 31))) else (xa_be_x64_emit([148, r_d, ag, ag, 0, 0], st) if (al_num_eq(ri_op, 77) and
            al_num_eq(imm, 2) and
            (ag >= 0) and
            (not al_num_eq(r_d, ag)) and
            (not al_num_eq((ag & 7), 4))) else ((
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_be_x64_emit([34, r_d, mul_sh], __th_2)
                )(xa_be_x64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, None, data_map, __th_1))
        )(st) if (al_num_eq(ri_op, 77) and (mul_sh > 0) and (mul_sh < 64)) else (xa_be_x64_emit([148, r_d, ag, ag, mul_sc, 0], st) if (mul_sc > 0) else (xa_be_x64_emit([14, r_d, ag, imm], st) if (al_num_eq(ri_op, 11) and (ag >= 0) and (not al_num_eq(r_d, ag))) else (xa_be_x64_emit([14, r_d, ag, (0 - imm)], st) if (al_num_eq(ri_op, 12) and
            (ag >= 0) and
            (not al_num_eq(r_d, ag)) and
            al_truthy(xa_be_x64_i32_fits((0 - imm)))) else (
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_be_x64_emit(([77, r_d, r_d, imm] if al_num_eq(ri_op, 77) else [ri_op, r_d, imm]), __th_2)
                )(xa_be_x64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, None, data_map, __th_1))
        )(st)))))))))
        __th_1 = st1
        __th_2 = xa_be_x64_wrap_reg_width(r_d, dty, True, __th_1)
        return xa_be_x64_store_gpr(dst_xloc, r_d, __th_2)
    elif (dg >= 0):
        add_swap = al_bool(al_num_eq((bg & 7), 4))
        add_base = (bg if al_truthy(add_swap) else ag)
        add_idx = (ag if al_truthy(add_swap) else bg)
        can_lea3 = (
            al_bool(al_num_eq(rr_op, 23)) and
            (
                al_bool((ag >= 0)) and
                (
                    al_bool((bg >= 0)) and
                    (al_bool((not al_num_eq(dg, ag))) and al_bool((not al_num_eq((add_idx & 7), 4))))
                )
            )
        )
        if al_truthy(can_lea3):
            __th_1 = st
            __th_2 = xa_be_x64_emit([148, dg, add_base, add_idx, 0, 0], __th_1)
            return xa_be_x64_wrap_reg_width(dg, dty, True, __th_2)
        elif (al_truthy(comm_p) and al_num_eq(bg, dg) and (not al_num_eq(ag, dg))):
            st1 = (st if (ag >= 0) else xa_be_x64_load_op_gpr(op_a, 11, loc_map, vmap, fr, None, data_map, st))
            __th_1 = st1
            __th_2 = xa_be_x64_emit([rr_op, dg, (ag if (ag >= 0) else 11)], __th_1)
            return xa_be_x64_wrap_reg_width(dg, dty, True, __th_2)
        elif (al_truthy(comm_p) and (ag >= 0) and (bg < 0) and (not al_num_eq(ag, dg))):
            __th_1 = st
            __th_2 = xa_be_x64_load_op_gpr(op_b, dg, loc_map, vmap, fr, None, data_map, __th_1)
            __th_3 = xa_be_x64_emit([rr_op, dg, ag], __th_2)
            return xa_be_x64_wrap_reg_width(dg, dty, True, __th_3)
        elif (al_num_eq(bg, dg) and (not al_equal(a_xloc, b_xloc))):
            __th_1 = st
            __th_2 = xa_be_x64_emit([1, 11, bg], __th_1)
            __th_3 = xa_be_x64_load_op_gpr(op_a, dg, loc_map, vmap, fr, None, data_map, __th_2)
            __th_4 = xa_be_x64_emit([rr_op, dg, 11], __th_3)
            return xa_be_x64_wrap_reg_width(dg, dty, True, __th_4)
        else:
            st1 = xa_be_x64_load_op_gpr(op_a, dg, loc_map, vmap, fr, None, data_map, st)
            if (bg >= 0):
                __th_1 = st1
                __th_2 = xa_be_x64_emit([rr_op, dg, bg], __th_1)
                return xa_be_x64_wrap_reg_width(dg, dty, True, __th_2)
            else:
                __th_1 = st1
                __th_2 = xa_be_x64_load_op_gpr(op_b, 11, loc_map, vmap, fr, None, data_map, __th_1)
                __th_3 = xa_be_x64_emit([rr_op, dg, 11], __th_2)
                return xa_be_x64_wrap_reg_width(dg, dty, True, __th_3)
    elif (bg >= 0):
        add_swap = al_bool(al_num_eq((bg & 7), 4))
        add_base = (bg if al_truthy(add_swap) else ag)
        add_idx = (ag if al_truthy(add_swap) else bg)
        can_lea3 = (
            al_bool(al_num_eq(rr_op, 23)) and
            (al_bool((ag >= 0)) and al_bool((not al_num_eq((add_idx & 7), 4))))
        )
        st1 = (
            xa_be_x64_emit([148, 11, add_base, add_idx, 0, 0], st)
            if al_truthy(can_lea3)
            else (
                lambda __th_1:
                    (
                        lambda __th_2:
                            xa_be_x64_emit([rr_op, 11, bg], __th_2)
                    )(xa_be_x64_load_op_gpr(op_a, 11, loc_map, vmap, fr, None, data_map, __th_1))
            )(st)
        )
        __th_1 = st1
        __th_2 = xa_be_x64_wrap_reg_width(11, dty, True, __th_1)
        return xa_be_x64_store_gpr(dst_xloc, 11, __th_2)
    else:
        t0 = xa_be_x64_pick_gpr_temp(([ag] if (ag >= 0) else None))
        tmp0 = xa_be_x64_fr_tmp0(fr)
        __th_1 = st
        __th_2 = xa_be_x64_emit([3, 5, tmp0, t0], __th_1)
        __th_3 = xa_be_x64_load_op_gpr(op_a, t0, loc_map, vmap, fr, None, data_map, __th_2)
        __th_4 = xa_be_x64_load_op_gpr(op_b, 11, loc_map, vmap, fr, None, data_map, __th_3)
        __th_5 = xa_be_x64_emit([rr_op, t0, 11], __th_4)
        __th_6 = xa_be_x64_wrap_reg_width(t0, dty, True, __th_5)
        __th_7 = xa_be_x64_store_gpr(dst_xloc, t0, __th_6)
        return xa_be_x64_emit([2, t0, 5, tmp0], __th_7)

# Emit ovf/carry arithmetic: sets res_dst and RFLAGS; optionally materializes flag_dst
def xa_be_x64_emit_alu_ovf_core(rr_op, cc, d_res, d_flag, mat_flag_p, op_a, op_b, loc_map, vmap, fr, data_map, st):
    dg = xa_be_x64_op_gpr_id(d_res)
    fg = (xa_be_x64_op_gpr_id(d_flag) if al_truthy(mat_flag_p) else 0)
    a_var_p = al_eq(xa_air_v_op_tag(op_a), sym("var"))
    b_var_p = al_eq(xa_air_v_op_tag(op_b), sym("var"))
    a_xloc = (xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr) if al_truthy(a_var_p) else None)
    b_xloc = (xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr) if al_truthy(b_var_p) else None)
    ag = (xa_be_x64_op_gpr_id(a_xloc) if al_truthy(a_var_p) else -1)
    bg = (xa_be_x64_op_gpr_id(b_xloc) if al_truthy(b_var_p) else -1)
    need_t0 = (True if (dg < 0) else (al_bool((fg < 0)) if al_truthy(mat_flag_p) else None))
    forb = (
        lambda f1:
            (
                lambda f2:
                    (lambda f3: (cons(bg, f3) if (bg >= 0) else f3))((cons(ag, f2) if (ag >= 0) else f2))
            )((cons(fg, f1) if (al_truthy(mat_flag_p) and (fg >= 0)) else f1))
    )(([dg] if (dg >= 0) else None))
    t0 = (xa_be_x64_pick_gpr_temp(forb) if al_truthy(need_t0) else -1)
    tmp0 = xa_be_x64_fr_tmp0(fr)
    r_res = (dg if (dg >= 0) else t0)
    r_flg = (fg if (al_truthy(mat_flag_p) and (fg >= 0)) else t0)
    st0 = (xa_be_x64_emit([3, 5, tmp0, t0], st) if al_truthy(need_t0) else st)
    b_imm = (
        xa_air_v_op_arg1(op_b)
        if (al_num_eq(rr_op, 37) and
            al_eq(xa_air_v_op_tag(op_b), sym("imm-i")) and
            al_truthy(xa_be_x64_i32_fits(xa_air_v_op_arg1(op_b))))
        else None
    )
    st1 = ((
        xa_be_x64_emit([77, r_res, ag, b_imm], st0)
        if (ag >= 0)
        else (
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_be_x64_emit([77, r_res, r_res, b_imm], __th_2)
                )(xa_be_x64_load_op_gpr(op_a, r_res, loc_map, vmap, fr, None, data_map, __th_1))
        )(st0)
    ) if (not (b_imm is None)) else ((
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            xa_be_x64_emit([rr_op, r_res, 11], __th_3)
                    )(xa_be_x64_load_op_gpr(op_a, r_res, loc_map, vmap, fr, None, data_map, __th_2))
            )(xa_be_x64_emit([1, 11, bg], __th_1))
    )(st0) if (al_num_eq(bg, r_res) and (not al_equal(a_xloc, b_xloc))) else (
        lambda s1:
            (
                xa_be_x64_emit([rr_op, r_res, bg], s1)
                if (bg >= 0)
                else (
                    lambda __th_1:
                        (
                            lambda __th_2:
                                xa_be_x64_emit([rr_op, r_res, 11], __th_2)
                        )(xa_be_x64_load_op_gpr(op_b, 11, loc_map, vmap, fr, None, data_map, __th_1))
                )(s1)
            )
    )(xa_be_x64_load_op_gpr(op_a, r_res, loc_map, vmap, fr, None, data_map, st0))))
    st2 = (xa_be_x64_store_gpr(d_res, r_res, st1) if (dg < 0) else st1)
    st4 = (
        st2
        if (not al_truthy(mat_flag_p))
        else (
            lambda st3:
                (xa_be_x64_store_gpr(d_flag, r_flg, st3) if (fg < 0) else st3)
        )((
                lambda __th_1:
                    (lambda __th_2: xa_be_x64_emit([141, r_flg], __th_2))(xa_be_x64_emit([140, cc, r_flg], __th_1))
            )(st2))
    )
    if al_truthy(need_t0):
        return xa_be_x64_emit([2, t0, 5, tmp0], st4)
    else:
        return st4

# Emit overflow- or carry-checked arithmetic that materializes both result and b1 flag.
def xa_be_x64_emit_alu_ovf(rr_op, cc, d_res, d_flag, op_a, op_b, loc_map, vmap, fr, data_map, st):
    return xa_be_x64_emit_alu_ovf_core(rr_op, cc, d_res, d_flag, True, op_a, op_b, loc_map, vmap, fr, data_map, st)

# Map zero-comparison condition codes to flag predicates valid after `test r, r` (identical ZF/SF/OF=0/CF=0 to `cmp r, 0`).
def xa_be_x64_test0_cc(cc):
    if (al_equal(cc, "e") or al_equal(cc, "ne") or al_equal(cc, "le") or al_equal(cc, "g")):
        return cc
    elif al_equal(cc, "l"):
        return "s"
    elif al_equal(cc, "ge"):
        return "ns"
    elif al_equal(cc, "a"):
        return "ne"
    elif al_equal(cc, "be"):
        return "e"
    else:
        return None

# Reverse an x86-64 condition code for swapped comparison operands (`a < b` -> `b > a`), or nil if unknown.
def xa_be_x64_swap_cc(cc):
    if al_equal(cc, "e"):
        return "e"
    elif al_equal(cc, "ne"):
        return "ne"
    elif al_equal(cc, "l"):
        return "g"
    elif al_equal(cc, "g"):
        return "l"
    elif al_equal(cc, "le"):
        return "ge"
    elif al_equal(cc, "ge"):
        return "le"
    elif al_equal(cc, "b"):
        return "a"
    elif al_equal(cc, "a"):
        return "b"
    elif al_equal(cc, "be"):
        return "ae"
    elif al_equal(cc, "ae"):
        return "be"
    else:
        return None

# Emit integer comparison into RFLAGS without clobbering any vreg; returns (cons eff-cc st1)
def xa_be_x64_emit_cmp_flags_cc(cc0, forbid, op_a0, op_b0, loc_map, vmap, fr, data_map, st):
    swap_cc = (
        xa_be_x64_swap_cc(cc0)
        if ((not (cc0 is None)) and
            al_eq(xa_air_v_op_tag(op_a0), sym("imm-i")) and
            al_truthy(xa_be_x64_i32_fits(xa_air_v_op_arg1(op_a0))) and
            al_eq(xa_air_v_op_tag(op_b0), sym("var")))
        else None
    )
    cc = (cc0 if (swap_cc is None) else swap_cc)
    op_a = (op_a0 if (swap_cc is None) else op_b0)
    op_b = (op_b0 if (swap_cc is None) else op_a0)
    a_var_p = al_eq(xa_air_v_op_tag(op_a), sym("var"))
    b_var_p = al_eq(xa_air_v_op_tag(op_b), sym("var"))
    a_xloc = (xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr) if al_truthy(a_var_p) else None)
    b_xloc = (xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr) if al_truthy(b_var_p) else None)
    ag = (xa_be_x64_op_gpr_id(a_xloc) if al_truthy(a_var_p) else -1)
    bg = (xa_be_x64_op_gpr_id(b_xloc) if al_truthy(b_var_p) else -1)
    b_imm_ok = (
        xa_be_x64_i32_fits(xa_air_v_op_arg1(op_b))
        if al_eq(xa_air_v_op_tag(op_b), sym("imm-i"))
        else None
    )
    t0cc = (
        xa_be_x64_test0_cc(cc)
        if (al_truthy(b_imm_ok) and al_num_eq(xa_air_v_op_arg1(op_b), 0))
        else None
    )
    if ((ag >= 0) and (not (t0cc is None))):
        return cons(t0cc, xa_be_x64_emit([28, ag, ag], st))
    elif ((ag >= 0) and al_truthy(b_imm_ok)):
        return cons(cc, xa_be_x64_emit([10, ag, xa_air_v_op_arg1(op_b)], st))
    elif ((ag >= 0) and (bg >= 0)):
        return cons(cc, xa_be_x64_emit([22, ag, bg], st))
    elif (ag >= 0):
        return cons(
            cc,
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            xa_be_x64_emit([22, ag, 11], __th_2)
                    )(xa_be_x64_load_op_gpr(op_b, 11, loc_map, vmap, fr, None, data_map, __th_1))
            )(st)
        )
    elif (not (t0cc is None)):
        return cons(
            t0cc,
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            xa_be_x64_emit([28, 11, 11], __th_2)
                    )(xa_be_x64_load_op_gpr(op_a, 11, loc_map, vmap, fr, None, data_map, __th_1))
            )(st)
        )
    elif al_truthy(b_imm_ok):
        return cons(
            cc,
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            xa_be_x64_emit([10, 11, xa_air_v_op_arg1(op_b)], __th_2)
                    )(xa_be_x64_load_op_gpr(op_a, 11, loc_map, vmap, fr, None, data_map, __th_1))
            )(st)
        )
    elif (bg >= 0):
        return cons(
            cc,
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            xa_be_x64_emit([22, 11, bg], __th_2)
                    )(xa_be_x64_load_op_gpr(op_a, 11, loc_map, vmap, fr, None, data_map, __th_1))
            )(st)
        )
    else:
        t0 = xa_be_x64_pick_gpr_temp(forbid)
        tmp0 = xa_be_x64_fr_tmp0(fr)
        return cons(
            cc,
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (
                                        lambda __th_4:
                                            (lambda __th_5: xa_be_x64_emit([2, t0, 5, tmp0], __th_5))(xa_be_x64_emit([22, t0, 11], __th_4))
                                    )(xa_be_x64_load_op_gpr(op_b, 11, loc_map, vmap, fr, None, data_map, __th_3))
                            )(xa_be_x64_load_op_gpr(op_a, t0, loc_map, vmap, fr, None, data_map, __th_2))
                    )(xa_be_x64_emit([3, 5, tmp0, t0], __th_1))
            )(st)
        )

# Emit an integer comparison into RFLAGS discarding any `test r, r` condition-code remapping.
def xa_be_x64_emit_cmp_flags(forbid, op_a, op_b, loc_map, vmap, fr, data_map, st):
    return tail(xa_be_x64_emit_cmp_flags_cc(None, forbid, op_a, op_b, loc_map, vmap, fr, data_map, st))

# Emit integer comparison -> 0/1 in d-xloc
def xa_be_x64_emit_cmp_b1(cc, d_xloc, op_a, op_b, loc_map, vmap, fr, data_map, st):
    dg = xa_be_x64_op_gpr_id(d_xloc)
    cres = xa_be_x64_emit_cmp_flags_cc(cc, ([dg] if (dg >= 0) else None), op_a, op_b, loc_map, vmap, fr, data_map, st)
    eff_cc = head(cres)
    st1 = tail(cres)
    if (dg >= 0):
        __th_1 = st1
        __th_2 = xa_be_x64_emit([140, eff_cc, dg], __th_1)
        return xa_be_x64_emit([141, dg], __th_2)
    else:
        __th_1 = st1
        __th_2 = xa_be_x64_emit([140, eff_cc, 11], __th_1)
        __th_3 = xa_be_x64_emit([141, 11], __th_2)
        return xa_be_x64_store_gpr(d_xloc, 11, __th_3)

# Emit shifts (l.shl=34/57, l.shr=35/58, l.sar=36/67)
def xa_be_x64_emit_shift(ri_op, rcl_op, skind, dty, dst_xloc, op_a, op_b, loc_map, vmap, fr, data_map, st):
    dg = xa_be_x64_op_gpr_id(dst_xloc)
    is_shr = al_equal(skind, "shr")
    is_sar = al_equal(skind, "sar")
    if al_eq(xa_air_v_op_tag(op_b), sym("imm-i")):
        cnt = (xa_air_v_op_arg1(op_b) % 64)
        r_d = (dg if (dg >= 0) else 11)
        w64_p = xa_be_x64_w64_p(dty)
        ag = (
            xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr))
            if al_eq(xa_air_v_op_tag(op_a), sym("var"))
            else -1
        )
        if (al_truthy(w64_p) and al_num_eq(cnt, 0)):
            __th_1 = st
            __th_2 = xa_be_x64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, None, data_map, __th_1)
            return xa_be_x64_store_gpr(dst_xloc, r_d, __th_2)
        elif (al_truthy(w64_p) and
            al_num_eq(ri_op, 34) and
            al_num_eq(cnt, 1) and
            (ag >= 0) and
            (not al_num_eq(r_d, ag)) and
            (not al_num_eq((ag & 7), 4))):
            __th_1 = st
            __th_2 = xa_be_x64_emit([148, r_d, ag, ag, 0, 0], __th_1)
            return xa_be_x64_store_gpr(dst_xloc, r_d, __th_2)
        else:
            s0 = xa_be_x64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, None, data_map, st)
            s1 = (xa_be_x64_wrap_reg_width(r_d, dty, None, s0) if al_truthy(is_shr) else (xa_be_x64_wrap_reg_width(r_d, dty, True, s0) if al_truthy(is_sar) else s0))
            __th_1 = s1
            __th_2 = xa_be_x64_emit([ri_op, r_d, cnt], __th_1)
            __th_3 = xa_be_x64_wrap_reg_width(r_d, dty, True, __th_2)
            return xa_be_x64_store_gpr(dst_xloc, r_d, __th_3)
    else:
        a_var_p = al_eq(xa_air_v_op_tag(op_a), sym("var"))
        a_xloc = (xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr) if al_truthy(a_var_p) else None)
        b_xloc = xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr)
        ag = (xa_be_x64_op_gpr_id(a_xloc) if al_truthy(a_var_p) else -1)
        bg = xa_be_x64_op_gpr_id(b_xloc)
        if ((dg >= 0) and (not al_num_eq(dg, 1))):
            st1 = ((
                lambda __th_1:
                    (
                        lambda __th_2:
                            (lambda __th_3: xa_be_x64_emit([1, 1, 11], __th_3))(xa_be_x64_emit([1, dg, 1], __th_2))
                    )(xa_be_x64_emit([1, 11, dg], __th_1))
            )(st) if (al_num_eq(ag, 1) and al_num_eq(bg, dg)) else ((
                lambda __th_1:
                    (
                        lambda __th_2:
                            xa_be_x64_load_gpr(b_xloc, 1, __th_2)
                    )(xa_be_x64_load_op_gpr(op_a, dg, loc_map, vmap, fr, None, data_map, __th_1))
            )(st) if al_num_eq(ag, 1) else (
                lambda __th_1:
                    (
                        lambda __th_2:
                            xa_be_x64_load_op_gpr(op_a, dg, loc_map, vmap, fr, None, data_map, __th_2)
                    )(xa_be_x64_load_gpr(b_xloc, 1, __th_1))
            )(st)))
            st1b = (xa_be_x64_wrap_reg_width(dg, dty, None, st1) if al_truthy(is_shr) else (xa_be_x64_wrap_reg_width(dg, dty, True, st1) if al_truthy(is_sar) else st1))
            __th_1 = st1b
            __th_2 = xa_be_x64_emit([rcl_op, dg], __th_1)
            return xa_be_x64_wrap_reg_width(dg, dty, True, __th_2)
        else:
            st1 = (
                (
                    lambda __th_1:
                        (
                            lambda __th_2:
                                xa_be_x64_load_gpr(b_xloc, 1, __th_2)
                        )(xa_be_x64_load_op_gpr(op_a, 11, loc_map, vmap, fr, None, data_map, __th_1))
                )(st)
                if al_num_eq(ag, 1)
                else (
                    lambda __th_1:
                        (
                            lambda __th_2:
                                xa_be_x64_load_op_gpr(op_a, 11, loc_map, vmap, fr, None, data_map, __th_2)
                        )(xa_be_x64_load_gpr(b_xloc, 1, __th_1))
                )(st)
            )
            st1b = (xa_be_x64_wrap_reg_width(11, dty, None, st1) if al_truthy(is_shr) else (xa_be_x64_wrap_reg_width(11, dty, True, st1) if al_truthy(is_sar) else st1))
            st2 = (
                lambda __th_1:
                    (
                        lambda __th_2:
                            xa_be_x64_wrap_reg_width(11, dty, True, __th_2)
                    )(xa_be_x64_emit([rcl_op, 11], __th_1))
            )(st1b)
            return xa_be_x64_store_gpr(dst_xloc, 11, st2)

# Emit signed/unsigned div/rem (opstr: l.sdiv/l.udiv/l.srem/l.urem)
# Narrow and sign- or zero-extend a GPR to match sub-64-bit AIR integer widths (i8, i16, i32).
def xa_be_x64_wrap_reg_width(reg, wty, signed_p, st):
    if al_equal(wty, "i8"):
        if al_truthy(signed_p):
            return xa_be_x64_emit([145, 8, reg, reg], st)
        else:
            return xa_be_x64_emit([31, reg, 255], st)
    elif al_equal(wty, "i16"):
        if al_truthy(signed_p):
            return xa_be_x64_emit([145, 16, reg, reg], st)
        else:
            return xa_be_x64_emit([31, reg, 65535], st)
    elif al_equal(wty, "i32"):
        if al_truthy(signed_p):
            return xa_be_x64_emit([145, 32, reg, reg], st)
        else:
            return xa_be_x64_emit([56, reg, reg], st)
    else:
        return st

# Lower signed/unsigned division and remainder with explicit zero-divisor trap (rt_div_zero)
# and signed INT64_MIN / -1 overflow guard so x86-64 idiv never raises #DE.
def xa_be_x64_emit_divrem(opstr, d0_ty, dst_xloc, op_a, op_b, loc_map, vmap, fr, data_map, st):
    signed_p = (al_equal(opstr, "l.sdiv") or al_equal(opstr, "l.srem"))
    rem_p = (al_equal(opstr, "l.srem") or al_equal(opstr, "l.urem"))
    wty = str(d0_ty)
    lz_r = xa_be_x64_new_lbl(".Ldivz_", st)
    ldivz = head(lz_r)
    st1 = (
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
                                                                    xa_be_x64_emit_trap_call_cold("rt_div_zero", fr, __th_8)
                                                            )(xa_be_x64_emit_cold([0, ldivz], __th_7))
                                                    )(xa_be_x64_emit([5, "e", ldivz], __th_6))
                                            )(xa_be_x64_emit([28, 11, 11], __th_5))
                                    )(xa_be_x64_wrap_reg_width(0, wty, signed_p, __th_4))
                            )(xa_be_x64_wrap_reg_width(11, wty, signed_p, __th_3))
                    )(xa_be_x64_load_op_gpr(op_a, 0, loc_map, vmap, fr, None, data_map, __th_2))
            )(xa_be_x64_load_op_gpr(op_b, 11, loc_map, vmap, fr, None, data_map, __th_1))
    )(tail(lz_r))
    if al_truthy(signed_p):
        l1 = xa_be_x64_new_lbl(".Ldivok_", st1)
        lok = head(l1)
        l2 = xa_be_x64_new_lbl(".Ldivdn_", tail(l1))
        ldn = head(l2)
        res_r = (2 if al_truthy(rem_p) else 0)
        st2 = (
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
                                                                                                        xa_be_x64_wrap_reg_width(res_r, wty, signed_p, __th_12)
                                                                                                )(xa_be_x64_emit([0, ldn], __th_11))
                                                                                        )(xa_be_x64_emit([66, 11], __th_10))
                                                                                )(xa_be_x64_emit([52], __th_9))
                                                                        )(xa_be_x64_emit([0, lok], __th_8))
                                                                )(xa_be_x64_emit([7, ldn], __th_7))
                                                        )(xa_be_x64_emit([4, res_r, (0 if al_truthy(rem_p) else -9223372036854775808)], __th_6))
                                                )(xa_be_x64_emit([5, "ne", lok], __th_5))
                                        )(xa_be_x64_emit([22, 0, 2], __th_4))
                                )(xa_be_x64_emit([4, 2, -9223372036854775808], __th_3))
                        )(xa_be_x64_emit([5, "ne", lok], __th_2))
                )(xa_be_x64_emit([10, 11, -1], __th_1))
        )(tail(l2))
        return xa_be_x64_store_gpr(dst_xloc, res_r, st2)
    else:
        res_r = (2 if al_truthy(rem_p) else 0)
        st2 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                xa_be_x64_wrap_reg_width(res_r, wty, True, __th_3)
                        )(xa_be_x64_emit([65, 11], __th_2))
                )(xa_be_x64_emit([27, 2, 2], __th_1))
        )(st1)
        return xa_be_x64_store_gpr(dst_xloc, res_r, st2)

# Compute byte address (base + off) into `addr-reg`
def xa_be_x64_emit_addr_add(addr_reg, op_base, op_off, loc_map, vmap, fr, data_map, st):
    b_var_p = al_eq(xa_air_v_op_tag(op_base), sym("var"))
    b_xloc = (
        xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr)
        if al_truthy(b_var_p)
        else None
    )
    bg = (xa_be_x64_op_gpr_id(b_xloc) if al_truthy(b_var_p) else -1)
    off_imm_p = (
        xa_be_x64_i32_fits(xa_air_v_op_arg1(op_off))
        if al_eq(xa_air_v_op_tag(op_off), sym("imm-i"))
        else None
    )
    if ((bg >= 0) and al_truthy(off_imm_p)):
        imm = xa_air_v_op_arg1(op_off)
        if al_num_eq(imm, 0):
            if al_num_eq(addr_reg, bg):
                return st
            else:
                return xa_be_x64_emit([1, addr_reg, bg], st)
        else:
            return xa_be_x64_emit([14, addr_reg, bg, imm], st)
    elif al_truthy(off_imm_p):
        imm = xa_air_v_op_arg1(op_off)
        if al_num_eq(imm, 0):
            return xa_be_x64_load_op_gpr(op_base, addr_reg, loc_map, vmap, fr, None, data_map, st)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_load_op_gpr(op_base, addr_reg, loc_map, vmap, fr, None, data_map, __th_1)
            return xa_be_x64_emit([11, addr_reg, imm], __th_2)
    else:
        o_var_p = al_eq(xa_air_v_op_tag(op_off), sym("var"))
        o_xloc = (
            xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_off), loc_map, vmap, fr)
            if al_truthy(o_var_p)
            else None
        )
        og = (xa_be_x64_op_gpr_id(o_xloc) if al_truthy(o_var_p) else -1)
        if ((bg >= 0) and (og >= 0) and ((not al_num_eq((og & 7), 4)) or (not al_num_eq((bg & 7), 4)))):
            swap_bo = al_bool(al_num_eq((og & 7), 4))
            lb = (og if al_truthy(swap_bo) else bg)
            li = (bg if al_truthy(swap_bo) else og)
            return xa_be_x64_emit([148, addr_reg, lb, li, 0, 0], st)
        elif (al_truthy(o_var_p) and (og >= 0) and (not al_num_eq(og, addr_reg))):
            __th_1 = st
            __th_2 = xa_be_x64_load_op_gpr(op_base, addr_reg, loc_map, vmap, fr, None, data_map, __th_1)
            return xa_be_x64_emit([23, addr_reg, og], __th_2)
        elif (al_truthy(b_var_p) and (bg >= 0) and (not al_num_eq(bg, addr_reg))):
            __th_1 = st
            __th_2 = xa_be_x64_load_op_gpr(op_off, addr_reg, loc_map, vmap, fr, None, data_map, __th_1)
            return xa_be_x64_emit([23, addr_reg, bg], __th_2)
        else:
            t0 = xa_be_x64_pick_gpr_temp(([addr_reg, bg] if (bg >= 0) else [addr_reg]))
            tmp2 = xa_be_x64_fr_tmp2(fr)
            __th_1 = st
            __th_2 = xa_be_x64_emit([3, 5, tmp2, t0], __th_1)
            __th_3 = xa_be_x64_load_op_gpr(op_off, t0, loc_map, vmap, fr, None, data_map, __th_2)
            __th_4 = xa_be_x64_load_op_gpr(op_base, addr_reg, loc_map, vmap, fr, None, data_map, __th_3)
            __th_5 = xa_be_x64_emit([23, addr_reg, t0], __th_4)
            return xa_be_x64_emit([2, t0, 5, tmp2], __th_5)

# Load width `ty` from `[base_reg + disp]` into `dst-xloc` (using `r11` or `t0` if needed)
def xa_be_x64_load_from_mem(dst_xloc, ty, base_reg, disp, fr, st):
    if al_equal(ty, "f64"):
        dx = xa_be_x64_op_xmm_id(dst_xloc)
        if (dx >= 0):
            return xa_be_x64_emit([95, dx, base_reg, disp], st)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_emit([2, 11, base_reg, disp], __th_1)
            return xa_be_x64_store_gpr(dst_xloc, 11, __th_2)
    elif al_equal(ty, "f32"):
        dx = xa_be_x64_op_xmm_id(dst_xloc)
        if (dx >= 0):
            return xa_be_x64_emit([114, dx, base_reg, disp], st)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_emit([135, 11, base_reg, disp], __th_1)
            return xa_be_x64_store_gpr(dst_xloc, 11, __th_2)
    elif al_equal(ty, "b1"):
        dg = xa_be_x64_op_gpr_id(dst_xloc)
        if (dg >= 0):
            __th_1 = st
            __th_2 = xa_be_x64_emit([38, dg, base_reg, disp], __th_1)
            __th_3 = xa_be_x64_emit([28, dg, dg], __th_2)
            __th_4 = xa_be_x64_emit([140, "ne", dg], __th_3)
            return xa_be_x64_emit([141, dg], __th_4)
        else:
            t0 = xa_be_x64_pick_gpr_temp(None)
            tmp1 = xa_be_x64_fr_tmp1(fr)
            __th_1 = st
            __th_2 = xa_be_x64_emit([3, 5, tmp1, t0], __th_1)
            __th_3 = xa_be_x64_emit([38, t0, base_reg, disp], __th_2)
            __th_4 = xa_be_x64_emit([28, t0, t0], __th_3)
            __th_5 = xa_be_x64_emit([140, "ne", t0], __th_4)
            __th_6 = xa_be_x64_emit([141, t0], __th_5)
            __th_7 = xa_be_x64_store_gpr(dst_xloc, t0, __th_6)
            return xa_be_x64_emit([2, t0, 5, tmp1], __th_7)
    elif al_equal(ty, "i8"):
        dg = xa_be_x64_op_gpr_id(dst_xloc)
        if (dg >= 0):
            __th_1 = st
            __th_2 = xa_be_x64_emit([38, dg, base_reg, disp], __th_1)
            return xa_be_x64_wrap_reg_width(dg, "i8", True, __th_2)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_emit([38, 11, base_reg, disp], __th_1)
            __th_3 = xa_be_x64_wrap_reg_width(11, "i8", True, __th_2)
            return xa_be_x64_store_gpr(dst_xloc, 11, __th_3)
    elif al_equal(ty, "i16"):
        dg = xa_be_x64_op_gpr_id(dst_xloc)
        if (dg >= 0):
            return xa_be_x64_emit([143, dg, base_reg, disp], st)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_emit([143, 11, base_reg, disp], __th_1)
            return xa_be_x64_store_gpr(dst_xloc, 11, __th_2)
    elif al_equal(ty, "i32"):
        dg = xa_be_x64_op_gpr_id(dst_xloc)
        if (dg >= 0):
            __th_1 = st
            __th_2 = xa_be_x64_emit([135, dg, base_reg, disp], __th_1)
            return xa_be_x64_wrap_reg_width(dg, "i32", True, __th_2)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_emit([135, 11, base_reg, disp], __th_1)
            __th_3 = xa_be_x64_wrap_reg_width(11, "i32", True, __th_2)
            return xa_be_x64_store_gpr(dst_xloc, 11, __th_3)
    else:
        dg = xa_be_x64_op_gpr_id(dst_xloc)
        if (dg >= 0):
            return xa_be_x64_emit([2, dg, base_reg, disp], st)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_emit([2, 11, base_reg, disp], __th_1)
            return xa_be_x64_store_gpr(dst_xloc, 11, __th_2)

# Clean 16-bit load via movsx r64, word ptr [base+disp] (Op 143)
def xa_be_x64_load_i16_safe(dst_xloc, base_reg, disp, fr, st):
    dg = xa_be_x64_op_gpr_id(dst_xloc)
    if (dg >= 0):
        return xa_be_x64_emit([143, dg, base_reg, disp], st)
    elif (not al_num_eq(base_reg, 11)):
        __th_1 = st
        __th_2 = xa_be_x64_emit([143, 11, base_reg, disp], __th_1)
        return xa_be_x64_store_gpr(dst_xloc, 11, __th_2)
    else:
        t0 = xa_be_x64_pick_gpr_temp([base_reg])
        tmp1 = xa_be_x64_fr_tmp1(fr)
        __th_1 = st
        __th_2 = xa_be_x64_emit([3, 5, tmp1, t0], __th_1)
        __th_3 = xa_be_x64_emit([143, t0, base_reg, disp], __th_2)
        __th_4 = xa_be_x64_store_gpr(dst_xloc, t0, __th_3)
        return xa_be_x64_emit([2, t0, 5, tmp1], __th_4)

# Single-copy atomic 16-bit load via 8B-aligned qword read (for l.load.acq / l.load.sc)
def xa_be_x64_load_i16_atomic(dst_xloc, op_base, op_off, loc_map, vmap, fr, data_map, st):
    dg = xa_be_x64_op_gpr_id(dst_xloc)
    need_save_rcx = al_bool((not al_num_eq(dg, 1)))
    t0 = (dg if ((dg >= 0) and (not al_num_eq(dg, 1))) else xa_be_x64_pick_gpr_temp([1]))
    need_save_t0 = al_bool((not al_num_eq(dg, t0)))
    tmp1 = xa_be_x64_fr_tmp1(fr)
    tmp3 = xa_be_x64_fr_tmp3(fr)
    s0 = (xa_be_x64_emit([3, 5, tmp1, 1], st) if al_truthy(need_save_rcx) else st)
    s1 = (xa_be_x64_emit([3, 5, tmp3, t0], s0) if al_truthy(need_save_t0) else s0)
    s2 = (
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
                                                                            xa_be_x64_wrap_reg_width(t0, "i16", True, __th_9)
                                                                    )(xa_be_x64_emit([31, t0, 65535], __th_8))
                                                            )(xa_be_x64_emit([58, t0], __th_7))
                                                    )(xa_be_x64_emit([2, t0, 11, 0], __th_6))
                                            )(xa_be_x64_emit([31, 11, -8], __th_5))
                                    )(xa_be_x64_emit([34, 1, 3], __th_4))
                            )(xa_be_x64_emit([31, 1, 7], __th_3))
                    )(xa_be_x64_emit([1, 1, 11], __th_2))
            )(xa_be_x64_emit_addr_add(11, op_base, op_off, loc_map, vmap, fr, data_map, __th_1))
    )(s1)
    s3 = (xa_be_x64_emit([2, 1, 5, tmp1], s2) if al_truthy(need_save_rcx) else s2)
    s4 = xa_be_x64_store_gpr(dst_xloc, t0, s3)
    if al_truthy(need_save_t0):
        return xa_be_x64_emit([2, t0, 5, tmp3], s4)
    else:
        return s4

# Lower l.load / l.load.imm / l.load.vol / l.load.acq / l.load.sc, dispatching base+disp32
# direct loads, computed addresses, and single-copy atomic 16-bit loads.
def xa_be_x64_emit_load_ex(dst_xloc, args, dty, atom_p, zext_p, loc_map, vmap, fr, data_map, st):
    has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
    mty = str((xa_air_v_op_arg1(head(args)) if al_truthy(has_ty) else dty))
    rem = (tail(args) if al_truthy(has_ty) else args)
    op_base = nth(0, rem)
    op_off = nth(1, rem)
    b_var_p = al_eq(xa_air_v_op_tag(op_base), sym("var"))
    b_xloc = (
        xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr)
        if al_truthy(b_var_p)
        else None
    )
    bg = (xa_be_x64_op_gpr_id(b_xloc) if al_truthy(b_var_p) else -1)
    off_imm_p = (
        xa_be_x64_i32_fits(xa_air_v_op_arg1(op_off))
        if al_eq(xa_air_v_op_tag(op_off), sym("imm-i"))
        else None
    )
    o_var_p = al_eq(xa_air_v_op_tag(op_off), sym("var"))
    og = (
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_off), loc_map, vmap, fr))
        if al_truthy(o_var_p)
        else -1
    )
    dg = xa_be_x64_op_gpr_id(dst_xloc)
    if (al_truthy(atom_p) and al_equal(mty, "i16")):
        return xa_be_x64_load_i16_atomic(dst_xloc, op_base, op_off, loc_map, vmap, fr, data_map, st)
    elif ((bg >= 0) and al_truthy(off_imm_p)):
        disp = xa_air_v_op_arg1(op_off)
        if (al_truthy(zext_p) and al_equal(mty, "i8")):
            rd = (dg if (dg >= 0) else 11)
            __th_1 = st
            __th_2 = xa_be_x64_emit([38, rd, bg, disp], __th_1)
            return xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
        elif (al_truthy(zext_p) and al_equal(mty, "i32")):
            rd = (dg if (dg >= 0) else 11)
            __th_1 = st
            __th_2 = xa_be_x64_emit([135, rd, bg, disp], __th_1)
            return xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
        elif al_equal(mty, "i16"):
            return xa_be_x64_load_i16_safe(dst_xloc, bg, disp, fr, st)
        else:
            return xa_be_x64_load_from_mem(dst_xloc, mty, bg, disp, fr, st)
    elif ((al_equal(mty, "i8") or al_equal(mty, "b1")) and
        (al_truthy(xa_be_x64_sib_regs_ok_p(bg, og)) or al_truthy(xa_be_x64_sib_regs_ok_p(og, bg)))):
        swap_bo = al_bool((not al_truthy(xa_be_x64_sib_regs_ok_p(bg, og))))
        sb = (og if al_truthy(swap_bo) else bg)
        si = (bg if al_truthy(swap_bo) else og)
        rd = (dg if (dg >= 0) else 11)
        if al_equal(mty, "b1"):
            __th_1 = st
            __th_2 = xa_be_x64_emit([40, rd, sb, si], __th_1)
            __th_3 = xa_be_x64_emit([28, rd, rd], __th_2)
            __th_4 = xa_be_x64_emit([140, "ne", rd], __th_3)
            __th_5 = xa_be_x64_emit([141, rd], __th_4)
            return xa_be_x64_store_gpr(dst_xloc, rd, __th_5)
        elif al_truthy(zext_p):
            __th_1 = st
            __th_2 = xa_be_x64_emit([40, rd, sb, si], __th_1)
            return xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_emit([40, rd, sb, si], __th_1)
            __th_3 = xa_be_x64_wrap_reg_width(rd, "i8", True, __th_2)
            return xa_be_x64_store_gpr(dst_xloc, rd, __th_3)
    elif (al_truthy(xa_be_x64_w64_p(mty)) and
        (al_truthy(xa_be_x64_sib_regs_ok_p(bg, og)) or al_truthy(xa_be_x64_sib_regs_ok_p(og, bg)))):
        swap_bo = al_bool((not al_truthy(xa_be_x64_sib_regs_ok_p(bg, og))))
        rd = (dg if (dg >= 0) else 11)
        __th_1 = st
        __th_2 = xa_be_x64_emit(
            [187, rd, (og if al_truthy(swap_bo) else bg), (bg if al_truthy(swap_bo) else og)],
            __th_1
        )
        return xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
    else:
        use_t0 = (
            al_bool((dg < 0)) and
            (al_bool((not al_equal(mty, "f64"))) and al_bool((not al_equal(mty, "f32"))))
        )
        areg = (xa_be_x64_pick_gpr_temp(None) if al_truthy(use_t0) else 11)
        tmp0 = xa_be_x64_fr_tmp0(fr)
        disp = (xa_air_v_op_arg1(op_off) if al_truthy(off_imm_p) else 0)
        st0 = (xa_be_x64_emit([3, 5, tmp0, areg], st) if al_truthy(use_t0) else st)
        st1 = (
            xa_be_x64_load_op_gpr(op_base, areg, loc_map, vmap, fr, None, data_map, st0)
            if al_truthy(off_imm_p)
            else xa_be_x64_emit_addr_add(areg, op_base, op_off, loc_map, vmap, fr, data_map, st0)
        )
        st2 = ((
            lambda rd:
                (
                    lambda __th_1:
                        (
                            lambda __th_2:
                                xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
                        )(xa_be_x64_emit([38, rd, areg, disp], __th_1))
                )(st1)
        )((dg if (dg >= 0) else 11)) if (al_truthy(zext_p) and al_equal(mty, "i8")) else ((
            lambda rd:
                (
                    lambda __th_1:
                        (
                            lambda __th_2:
                                xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
                        )(xa_be_x64_emit([135, rd, areg, disp], __th_1))
                )(st1)
        )((dg if (dg >= 0) else 11)) if (al_truthy(zext_p) and al_equal(mty, "i32")) else (xa_be_x64_load_i16_safe(dst_xloc, areg, disp, fr, st1) if al_equal(mty, "i16") else xa_be_x64_load_from_mem(dst_xloc, mty, areg, disp, fr, st1))))
        if al_truthy(use_t0):
            return xa_be_x64_emit([2, areg, 5, tmp0], st2)
        else:
            return st2

# Lower `l.load*` without forced zero-extension via `xa-be-x64-emit-load-ex`.
def xa_be_x64_emit_load(dst_xloc, args, dty, atom_p, loc_map, vmap, fr, data_map, st):
    return xa_be_x64_emit_load_ex(dst_xloc, args, dty, atom_p, None, loc_map, vmap, fr, data_map, st)

# Emit a sequentially-consistent memory barrier via locked `xchg [rbp+tmp2], r11`.
def xa_be_x64_emit_sc_fence(fr, st):
    __th_1 = st
    __th_2 = xa_be_x64_emit([4, 11, 0], __th_1)
    return xa_be_x64_emit([73, 5, xa_be_x64_fr_tmp2(fr), 11], __th_2)

# Lower `l.fence`: emit hardware I/O fences via opcode 186 (0=lfence, 1=sfence, 2=mfence) for io-acq/io-rel/io-seq,
# preserving legacy `(ord ...)` lowering otherwise. On x86-64 sfence orders stores only (not a full release fence).
def xa_be_x64_emit_fence(ins, args, fr, st):
    io_ord = xa_air_v_io_fence_ord(args, xa_air_inst_attrs(ins))
    if al_equal(io_ord, "io-acq"):
        return xa_be_x64_emit([186, 0], st)
    elif al_equal(io_ord, "io-rel"):
        return xa_be_x64_emit([186, 1], st)
    elif al_equal(io_ord, "io-seq"):
        return xa_be_x64_emit([186, 2], st)
    else:
        ord = (
            lambda h:
                ("sc" if (h is None) else str(tail(h)))
        )(xa_air_v_get_attr(xa_air_inst_attrs(ins), "ord"))
        if (al_equal(ord, "sc") or al_equal(ord, "acqrel")):
            __th_1 = st
            __th_2 = xa_be_x64_emit([4, 11, 0], __th_1)
            return xa_be_x64_emit([73, 5, xa_be_x64_fr_tmp2(fr), 11], __th_2)
        else:
            return st

# Emit a typed store (f64/f32/b1/i8/i16/i32/i64/val) to [base+disp], using xchg or a
# trailing SC fence when sequential consistency is required.
def xa_be_x64_store_to_mem(ty, base_reg, disp, op_val, sc_p, loc_map, vmap, fr, data_map, st):
    v_var_p = al_eq(xa_air_v_op_tag(op_val), sym("var"))
    v_xloc = (
        xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_val), loc_map, vmap, fr)
        if al_truthy(v_var_p)
        else None
    )
    vg = (xa_be_x64_op_gpr_id(v_xloc) if al_truthy(v_var_p) else -1)
    vx = (xa_be_x64_op_xmm_id(v_xloc) if al_truthy(v_var_p) else -1)
    st1 = ((
        xa_be_x64_emit([96, base_reg, disp, vx], st)
        if (vx >= 0)
        else (
            lambda t0, tmp1:
                (
                    lambda __th_1:
                        (
                            lambda __th_2:
                                (
                                    lambda __th_3:
                                        (
                                            lambda __th_4:
                                                xa_be_x64_emit_xmm_tmp_rest(fr, t0, 5, tmp1, __th_4)
                                        )(xa_be_x64_emit([96, base_reg, disp, t0], __th_3))
                                )(xa_be_x64_load_op_xmm(op_val, t0, loc_map, vmap, fr, data_map, __th_2))
                        )(xa_be_x64_emit_xmm_tmp_save(fr, 5, tmp1, t0, __th_1))
                )(st)
        )(xa_be_x64_pick_xmm_temp(None), xa_be_x64_fr_tmp1(fr))
    ) if al_equal(ty, "f64") else ((
        lambda need_cvt:
            (
                xa_be_x64_emit([115, base_reg, disp, vx], st)
                if ((vx >= 0) and (not al_truthy(need_cvt)))
                else (
                    lambda t0:
                        (
                            lambda tmp1:
                                (
                                    lambda s0:
                                        (
                                            lambda s1:
                                                (
                                                    lambda s2:
                                                        (
                                                            lambda __th_1:
                                                                (
                                                                    lambda __th_2:
                                                                        xa_be_x64_emit_xmm_tmp_rest(fr, t0, 5, tmp1, __th_2)
                                                                )(xa_be_x64_emit([115, base_reg, disp, t0], __th_1))
                                                        )(s2)
                                                )((xa_be_x64_emit([117, t0, t0], s1) if al_truthy(need_cvt) else s1))
                                        )(xa_be_x64_load_op_xmm(op_val, t0, loc_map, vmap, fr, data_map, s0))
                                )(xa_be_x64_emit_xmm_tmp_save(fr, 5, tmp1, t0, st))
                        )(xa_be_x64_fr_tmp1(fr))
                )(xa_be_x64_pick_xmm_temp(None))
            )
    )((
            al_bool((not al_truthy(v_var_p))) and
            al_bool((not al_eq(xa_air_v_op_tag(op_val), sym("imm-i"))))
        )) if al_equal(ty, "f32") else ((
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
                                                xa_be_x64_emit([39, base_reg, disp, 11], __th_5)
                                        )(xa_be_x64_emit([141, 11], __th_4))
                                )(xa_be_x64_emit([140, "ne", 11], __th_3))
                        )(xa_be_x64_emit([28, 11, 11], __th_2))
                )(xa_be_x64_load_op_gpr(op_val, 11, loc_map, vmap, fr, None, data_map, __th_1))
        )(st)
        if (not al_num_eq(base_reg, 11))
        else (
            lambda t0, tmp1:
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
                                                                        xa_be_x64_emit([2, t0, 5, tmp1], __th_7)
                                                                )(xa_be_x64_emit([39, base_reg, disp, t0], __th_6))
                                                        )(xa_be_x64_emit([141, t0], __th_5))
                                                )(xa_be_x64_emit([140, "ne", t0], __th_4))
                                        )(xa_be_x64_emit([28, t0, t0], __th_3))
                                )(xa_be_x64_load_op_gpr(op_val, t0, loc_map, vmap, fr, None, data_map, __th_2))
                        )(xa_be_x64_emit([3, 5, tmp1, t0], __th_1))
                )(st)
        )(xa_be_x64_pick_gpr_temp([base_reg]), xa_be_x64_fr_tmp1(fr))
    ) if al_equal(ty, "b1") else ((xa_be_x64_emit([39, base_reg, disp, vg], st) if (vg >= 0) else ((
        lambda __th_1:
            (
                lambda __th_2:
                    xa_be_x64_emit([39, base_reg, disp, 11], __th_2)
            )(xa_be_x64_load_op_gpr(op_val, 11, loc_map, vmap, fr, None, data_map, __th_1))
    )(st) if (not al_num_eq(base_reg, 11)) else (
        lambda t0, tmp1:
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (
                                        lambda __th_4:
                                            xa_be_x64_emit([2, t0, 5, tmp1], __th_4)
                                    )(xa_be_x64_emit([39, base_reg, disp, t0], __th_3))
                            )(xa_be_x64_load_op_gpr(op_val, t0, loc_map, vmap, fr, None, data_map, __th_2))
                    )(xa_be_x64_emit([3, 5, tmp1, t0], __th_1))
            )(st)
    )(xa_be_x64_pick_gpr_temp([base_reg]), xa_be_x64_fr_tmp1(fr)))) if al_equal(ty, "i8") else ((xa_be_x64_emit([144, base_reg, disp, vg], st) if (vg >= 0) else ((
        lambda __th_1:
            (
                lambda __th_2:
                    xa_be_x64_emit([144, base_reg, disp, 11], __th_2)
            )(xa_be_x64_load_op_gpr(op_val, 11, loc_map, vmap, fr, None, data_map, __th_1))
    )(st) if (not al_num_eq(base_reg, 11)) else (
        lambda t0, tmp1:
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (
                                        lambda __th_4:
                                            xa_be_x64_emit([2, t0, 5, tmp1], __th_4)
                                    )(xa_be_x64_emit([144, base_reg, disp, t0], __th_3))
                            )(xa_be_x64_load_op_gpr(op_val, t0, loc_map, vmap, fr, None, data_map, __th_2))
                    )(xa_be_x64_emit([3, 5, tmp1, t0], __th_1))
            )(st)
    )(xa_be_x64_pick_gpr_temp([base_reg]), xa_be_x64_fr_tmp1(fr)))) if al_equal(ty, "i16") else ((xa_be_x64_emit([136, base_reg, disp, vg], st) if (vg >= 0) else ((
        lambda __th_1:
            (
                lambda __th_2:
                    xa_be_x64_emit([136, base_reg, disp, 11], __th_2)
            )(xa_be_x64_load_op_gpr(op_val, 11, loc_map, vmap, fr, None, data_map, __th_1))
    )(st) if (not al_num_eq(base_reg, 11)) else (
        lambda t0, tmp1:
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (
                                        lambda __th_4:
                                            xa_be_x64_emit([2, t0, 5, tmp1], __th_4)
                                    )(xa_be_x64_emit([136, base_reg, disp, t0], __th_3))
                            )(xa_be_x64_load_op_gpr(op_val, t0, loc_map, vmap, fr, None, data_map, __th_2))
                    )(xa_be_x64_emit([3, 5, tmp1, t0], __th_1))
            )(st)
    )(xa_be_x64_pick_gpr_temp([base_reg]), xa_be_x64_fr_tmp1(fr)))) if al_equal(ty, "i32") else ((
        (
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_be_x64_emit([73, base_reg, disp, 11], __th_2)
                )(xa_be_x64_load_op_gpr(op_val, 11, loc_map, vmap, fr, None, data_map, __th_1))
        )(st)
        if (not al_num_eq(base_reg, 11))
        else (
            lambda t0, tmp1:
                (
                    lambda __th_1:
                        (
                            lambda __th_2:
                                (
                                    lambda __th_3:
                                        (
                                            lambda __th_4:
                                                xa_be_x64_emit([2, t0, 5, tmp1], __th_4)
                                        )(xa_be_x64_emit([73, base_reg, disp, t0], __th_3))
                                )(xa_be_x64_load_op_gpr(op_val, t0, loc_map, vmap, fr, None, data_map, __th_2))
                        )(xa_be_x64_emit([3, 5, tmp1, t0], __th_1))
                )(st)
        )(xa_be_x64_pick_gpr_temp([base_reg]), xa_be_x64_fr_tmp1(fr))
    ) if al_truthy(sc_p) else (
        xa_be_x64_emit([3, base_reg, disp, vg], st)
        if (vg >= 0)
        else (
            lambda imm32:
                (xa_be_x64_emit([142, base_reg, disp, imm32], st) if (not (imm32 is None)) else ((
                    lambda __th_1:
                        (
                            lambda __th_2:
                                xa_be_x64_emit([3, base_reg, disp, 11], __th_2)
                        )(xa_be_x64_load_op_gpr(op_val, 11, loc_map, vmap, fr, None, data_map, __th_1))
                )(st) if (not al_num_eq(base_reg, 11)) else (
                    lambda t0, tmp1:
                        (
                            lambda __th_1:
                                (
                                    lambda __th_2:
                                        (
                                            lambda __th_3:
                                                (
                                                    lambda __th_4:
                                                        xa_be_x64_emit([2, t0, 5, tmp1], __th_4)
                                                )(xa_be_x64_emit([3, base_reg, disp, t0], __th_3))
                                        )(xa_be_x64_load_op_gpr(op_val, t0, loc_map, vmap, fr, None, data_map, __th_2))
                                )(xa_be_x64_emit([3, 5, tmp1, t0], __th_1))
                        )(st)
                )(xa_be_x64_pick_gpr_temp([base_reg]), xa_be_x64_fr_tmp1(fr))))
        )(xa_be_x64_const_i32_if_ok(op_val, None, data_map))
    ))))))))
    if (al_truthy(sc_p) and
        (al_equal(ty, "b1") or
            al_equal(ty, "i8") or
            al_equal(ty, "i16") or
            al_equal(ty, "i32") or
            al_equal(ty, "f32") or
            al_equal(ty, "f64"))):
        return xa_be_x64_emit_sc_fence(fr, st1)
    else:
        return st1

# Lower l.store / l.store.vol / l.store.rel / l.store.sc using direct [base+disp32] or an address temp.
def xa_be_x64_emit_store(args, sc_p, loc_map, vmap, fr, data_map, st):
    has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
    rem = (tail(args) if al_truthy(has_ty) else args)
    op_base = nth(0, rem)
    op_off = nth(1, rem)
    op_val = nth(2, rem)
    mty = str((xa_air_v_op_arg1(head(args)) if al_truthy(has_ty) else (("i64" if (xa_air_ra_vmap_get(vmap, xa_air_v_op_arg1(op_val)) is None) else "val") if al_eq(xa_air_v_op_tag(op_val), sym("var")) else "i64")))
    b_var_p = al_eq(xa_air_v_op_tag(op_base), sym("var"))
    b_xloc = (
        xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr)
        if al_truthy(b_var_p)
        else None
    )
    bg = (xa_be_x64_op_gpr_id(b_xloc) if al_truthy(b_var_p) else -1)
    off_imm_p = (
        xa_be_x64_i32_fits(xa_air_v_op_arg1(op_off))
        if al_eq(xa_air_v_op_tag(op_off), sym("imm-i"))
        else None
    )
    o_var_p = al_eq(xa_air_v_op_tag(op_off), sym("var"))
    og = (
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_off), loc_map, vmap, fr))
        if al_truthy(o_var_p)
        else -1
    )
    v_var_p = al_eq(xa_air_v_op_tag(op_val), sym("var"))
    v_xloc = (
        xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_val), loc_map, vmap, fr)
        if al_truthy(v_var_p)
        else None
    )
    vg = (xa_be_x64_op_gpr_id(v_xloc) if al_truthy(v_var_p) else -1)
    if ((bg >= 0) and al_truthy(off_imm_p)):
        return xa_be_x64_store_to_mem(mty, bg, xa_air_v_op_arg1(op_off), op_val, sc_p, loc_map, vmap, fr, data_map, st)
    elif ((not al_truthy(sc_p)) and
        al_equal(mty, "i8") and
        (al_truthy(xa_be_x64_sib_regs_ok_p(bg, og)) or al_truthy(xa_be_x64_sib_regs_ok_p(og, bg)))):
        swap_bo = al_bool((not al_truthy(xa_be_x64_sib_regs_ok_p(bg, og))))
        sb = (og if al_truthy(swap_bo) else bg)
        si = (bg if al_truthy(swap_bo) else og)
        if (vg >= 0):
            return xa_be_x64_emit([41, sb, si, vg], st)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_load_op_gpr(op_val, 11, loc_map, vmap, fr, None, data_map, __th_1)
            return xa_be_x64_emit([41, sb, si, 11], __th_2)
    elif ((not al_truthy(sc_p)) and
        al_truthy(xa_be_x64_w64_p(mty)) and
        (al_truthy(xa_be_x64_sib_regs_ok_p(bg, og)) or al_truthy(xa_be_x64_sib_regs_ok_p(og, bg)))):
        swap_bo = al_bool((not al_truthy(xa_be_x64_sib_regs_ok_p(bg, og))))
        sb = (og if al_truthy(swap_bo) else bg)
        si = (bg if al_truthy(swap_bo) else og)
        if (vg >= 0):
            return xa_be_x64_emit([188, sb, si, vg], st)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_load_op_gpr(op_val, 11, loc_map, vmap, fr, None, data_map, __th_1)
            return xa_be_x64_emit([188, sb, si, 11], __th_2)
    elif ((not al_truthy(sc_p)) and
        (not al_equal(mty, "b1")) and
        ((vg >= 0) or
            (al_truthy(xa_be_x64_w64_p(mty)) and
                (not (xa_be_x64_const_i32_if_ok(op_val, None, data_map) is None))))):
        disp = (xa_air_v_op_arg1(op_off) if al_truthy(off_imm_p) else 0)
        st1 = (
            xa_be_x64_load_op_gpr(op_base, 11, loc_map, vmap, fr, None, data_map, st)
            if al_truthy(off_imm_p)
            else xa_be_x64_emit_addr_add(11, op_base, op_off, loc_map, vmap, fr, data_map, st)
        )
        return xa_be_x64_store_to_mem(mty, 11, disp, op_val, None, loc_map, vmap, fr, data_map, st1)
    else:
        areg = xa_be_x64_pick_gpr_temp(([vg] if (vg >= 0) else None))
        tmp0 = xa_be_x64_fr_tmp0(fr)
        disp = (xa_air_v_op_arg1(op_off) if al_truthy(off_imm_p) else 0)
        st0 = xa_be_x64_emit([3, 5, tmp0, areg], st)
        st1 = (
            xa_be_x64_load_op_gpr(op_base, areg, loc_map, vmap, fr, None, data_map, st0)
            if al_truthy(off_imm_p)
            else xa_be_x64_emit_addr_add(areg, op_base, op_off, loc_map, vmap, fr, data_map, st0)
        )
        __th_1 = st1
        __th_2 = xa_be_x64_store_to_mem(mty, areg, disp, op_val, sc_p, loc_map, vmap, fr, data_map, __th_1)
        return xa_be_x64_emit([2, areg, 5, tmp0], __th_2)

# Compute indexed byte address `base + idx * scale + disp` into areg without clobbering live vregs.
def xa_be_x64_emit_idx_addr_clean(areg, op_base, op_idx, op_sc, op_disp, loc_map, vmap, fr, data_map, st):
    b_var_p = al_eq(xa_air_v_op_tag(op_base), sym("var"))
    bg = (
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr))
        if al_truthy(b_var_p)
        else -1
    )
    sc_var_p = (al_bool((not (op_sc is None))) and al_eq(xa_air_v_op_tag(op_sc), sym("var")))
    sg = (
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_sc), loc_map, vmap, fr))
        if al_truthy(sc_var_p)
        else -1
    )
    disp_var_p = (al_bool((not (op_disp is None))) and al_eq(xa_air_v_op_tag(op_disp), sym("var")))
    dg = (
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_disp), loc_map, vmap, fr))
        if al_truthy(disp_var_p)
        else -1
    )
    sc_imm_p = (al_bool((not (op_sc is None))) and al_eq(xa_air_v_op_tag(op_sc), sym("imm-i")))
    sc_val = (8 if (op_sc is None) else (xa_air_v_op_arg1(op_sc) if al_truthy(sc_imm_p) else -1))
    disp_imm_ok = (
        True
        if (op_disp is None)
        else (
            xa_be_x64_i32_fits(xa_air_v_op_arg1(op_disp))
            if al_eq(xa_air_v_op_tag(op_disp), sym("imm-i"))
            else None
        )
    )
    disp_val = (0 if (op_disp is None) else (xa_air_v_op_arg1(op_disp) if al_truthy(disp_imm_ok) else 0))
    forb0 = ([areg, bg] if (bg >= 0) else [areg])
    forb1 = (cons(sg, forb0) if (sg >= 0) else forb0)
    forb = (cons(dg, forb1) if (dg >= 0) else forb1)
    t0 = xa_be_x64_pick_gpr_temp(forb)
    tmp1 = xa_be_x64_fr_tmp1(fr)
    st0 = xa_be_x64_emit([3, 5, tmp1, t0], st)
    st1 = xa_be_x64_load_op_gpr(op_idx, t0, loc_map, vmap, fr, None, data_map, st0)
    st2 = (st1 if al_num_eq(sc_val, 1) else (xa_be_x64_emit([34, t0, 1], st1) if al_num_eq(sc_val, 2) else (xa_be_x64_emit([34, t0, 2], st1) if al_num_eq(sc_val, 4) else (xa_be_x64_emit([34, t0, 3], st1) if al_num_eq(sc_val, 8) else (xa_be_x64_emit([77, t0, t0, sc_val], st1) if ((sc_val >= 0) and al_truthy(xa_be_x64_i32_fits(sc_val))) else (
        lambda __th_1:
            (
                lambda __th_2:
                    xa_be_x64_emit([37, t0, 11], __th_2)
            )(xa_be_x64_load_op_gpr(op_sc, 11, loc_map, vmap, fr, None, data_map, __th_1))
    )(st1))))))
    st3 = (
        (
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_be_x64_emit([23, t0, 11], __th_2)
                )(xa_be_x64_load_op_gpr(op_disp, 11, loc_map, vmap, fr, None, data_map, __th_1))
        )(st2)
        if ((not (op_disp is None)) and (not al_truthy(disp_imm_ok)))
        else st2
    )
    st4 = (
        lambda __th_1:
            (
                lambda __th_2:
                    xa_be_x64_emit([23, areg, t0], __th_2)
            )(xa_be_x64_load_op_gpr(op_base, areg, loc_map, vmap, fr, None, data_map, __th_1))
    )(st3)
    st5 = (
        xa_be_x64_emit([11, areg, disp_val], st4)
        if (al_truthy(disp_imm_ok) and (not al_num_eq(disp_val, 0)))
        else st4
    )
    return xa_be_x64_emit([2, t0, 5, tmp1], st5)

# Extract an optional disp32 displacement for x86-64 SIB addressing, or nil if dynamic/out-of-range.
def xa_be_x64_sib_disp_val(op_disp):
    if (op_disp is None):
        return 0
    elif (al_eq(xa_air_v_op_tag(op_disp), sym("imm-i")) and
        al_truthy(xa_be_x64_i32_fits(xa_air_v_op_arg1(op_disp)))):
        return xa_air_v_op_arg1(op_disp)
    else:
        return None

# Extract an immediate index scale factor (default 8 when omitted), or -1 if dynamic.
def xa_be_x64_imm_scale(op_sc):
    if (op_sc is None):
        return 8
    elif al_eq(xa_air_v_op_tag(op_sc), sym("imm-i")):
        return xa_air_v_op_arg1(op_sc)
    else:
        return -1

# Verify base/index GPRs are valid for direct x86-64 SIB encoding (rejecting r11 scratch and an rsp index).
def xa_be_x64_sib_regs_ok_p(bg, ig):
    return (
        al_bool((bg >= 0)) and
        (
            al_bool((not al_num_eq(bg, 11))) and
            (al_bool((ig >= 0)) and (al_bool((not al_num_eq(ig, 11))) and al_bool((not al_num_eq(ig, 4)))))
        )
    )

# Whether an immediate index scale has a register-only address form in xa-be-x64-emit-lea-scaled.
def xa_be_x64_lea_scale_p(sc):
    return (
        al_bool(al_num_eq(sc, 1)) or
        (
            al_bool(al_num_eq(sc, 2)) or
            (al_bool(al_num_eq(sc, 4)) or (al_bool(al_num_eq(sc, 8)) or al_bool(al_num_eq(sc, 16))))
        )
    )

# r11 = bg + ig * sc for register-resident base and index (one lea-sib; scale 16 doubles the index first), so an
# indexed f64/f32 access needs no saved temporary.
def xa_be_x64_emit_lea_scaled(bg, ig, sc, st):
    if al_num_eq(sc, 16):
        __th_1 = st
        __th_2 = xa_be_x64_emit([148, 11, ig, ig, 0, 0], __th_1)
        return xa_be_x64_emit([148, 11, bg, 11, 3, 0], __th_2)
    else:
        return xa_be_x64_emit(
            [
                148,
                11,
                bg,
                ig,
                (0 if al_num_eq(sc, 1) else (1 if al_num_eq(sc, 2) else (2 if al_num_eq(sc, 4) else 3))),
                0
            ],
            st
        )

# Lower indexed l.loadx using direct x86-64 SIB loads (scales 1/4/8) when legal, else clean address calc.
def xa_be_x64_emit_loadx_ex(dst_xloc, args, dty, zext_p, loc_map, vmap, fr, data_map, st):
    has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
    mty = str((xa_air_v_op_arg1(head(args)) if al_truthy(has_ty) else dty))
    rem = (tail(args) if al_truthy(has_ty) else args)
    op_base = nth(0, rem)
    op_idx = nth(1, rem)
    nrem = xa_list_len(rem)
    op_sc = (nth(2, rem) if (nrem >= 3) else None)
    op_disp = (nth(3, rem) if (nrem >= 4) else None)
    dg = xa_be_x64_op_gpr_id(dst_xloc)
    bg = (
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr))
        if al_eq(xa_air_v_op_tag(op_base), sym("var"))
        else -1
    )
    ig = (
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_idx), loc_map, vmap, fr))
        if al_eq(xa_air_v_op_tag(op_idx), sym("var"))
        else -1
    )
    sc_val = xa_be_x64_imm_scale(op_sc)
    disp_val = xa_be_x64_sib_disp_val(op_disp)
    sib_both = xa_be_x64_sib_regs_ok_p(bg, ig)
    sib_load_idx = (
        al_bool((not al_truthy(sib_both))) and
        (al_bool((bg >= 0)) and (al_bool((not al_num_eq(bg, 11))) and al_bool((ig < 0))))
    )
    sib_load_base = (
        al_bool((not al_truthy(sib_both))) and
        (
            al_bool((bg < 0)) and
            (
                al_bool((ig >= 0)) and
                (al_bool((not al_num_eq(ig, 11))) and al_bool((not al_num_eq((ig & 7), 4))))
            )
        )
    )
    sib_ok = (
        (
            sib_both
            if al_truthy(sib_both)
            else (sib_load_idx if al_truthy(sib_load_idx) else sib_load_base)
        )
        if (not (disp_val is None))
        else None
    )
    sib_b = (11 if al_truthy(sib_load_base) else bg)
    sib_i = (11 if al_truthy(sib_load_idx) else ig)
    if (al_truthy(sib_ok) and
        al_num_eq(sc_val, 8) and
        (al_equal(mty, "i64") or al_equal(mty, "val") or al_equal(mty, "ptr"))):
        rd = (dg if (dg >= 0) else 11)
        st0 = (xa_be_x64_load_op_gpr(op_idx, 11, loc_map, vmap, fr, None, data_map, st) if al_truthy(sib_load_idx) else (xa_be_x64_load_op_gpr(op_base, 11, loc_map, vmap, fr, None, data_map, st) if al_truthy(sib_load_base) else st))
        __th_1 = st0
        __th_2 = xa_be_x64_emit(
            ([44, rd, sib_b, sib_i] if al_num_eq(disp_val, 0) else [44, rd, sib_b, sib_i, disp_val]),
            __th_1
        )
        return xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
    elif (al_truthy(sib_ok) and al_num_eq(sc_val, 1) and al_truthy(xa_be_x64_w64_p(mty))):
        rd = (dg if (dg >= 0) else 11)
        st0 = (xa_be_x64_load_op_gpr(op_idx, 11, loc_map, vmap, fr, None, data_map, st) if al_truthy(sib_load_idx) else (xa_be_x64_load_op_gpr(op_base, 11, loc_map, vmap, fr, None, data_map, st) if al_truthy(sib_load_base) else st))
        __th_1 = st0
        __th_2 = xa_be_x64_emit(
            ([187, rd, sib_b, sib_i] if al_num_eq(disp_val, 0) else [187, rd, sib_b, sib_i, disp_val]),
            __th_1
        )
        return xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
    elif (al_truthy(sib_ok) and al_num_eq(sc_val, 4) and al_equal(mty, "i32")):
        rd = (dg if (dg >= 0) else 11)
        opc = (42 if al_truthy(zext_p) else 120)
        st0 = (xa_be_x64_load_op_gpr(op_idx, 11, loc_map, vmap, fr, None, data_map, st) if al_truthy(sib_load_idx) else (xa_be_x64_load_op_gpr(op_base, 11, loc_map, vmap, fr, None, data_map, st) if al_truthy(sib_load_base) else st))
        __th_1 = st0
        __th_2 = xa_be_x64_emit(
            ([opc, rd, sib_b, sib_i] if al_num_eq(disp_val, 0) else [opc, rd, sib_b, sib_i, disp_val]),
            __th_1
        )
        return xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
    elif (al_truthy(sib_ok) and al_num_eq(sc_val, 1) and al_equal(mty, "i8")):
        rd = (dg if (dg >= 0) else 11)
        st0 = (xa_be_x64_load_op_gpr(op_idx, 11, loc_map, vmap, fr, None, data_map, st) if al_truthy(sib_load_idx) else (xa_be_x64_load_op_gpr(op_base, 11, loc_map, vmap, fr, None, data_map, st) if al_truthy(sib_load_base) else st))
        if al_truthy(zext_p):
            __th_1 = st0
            __th_2 = xa_be_x64_emit(
                ([40, rd, sib_b, sib_i] if al_num_eq(disp_val, 0) else [40, rd, sib_b, sib_i, disp_val]),
                __th_1
            )
            return xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
        else:
            __th_1 = st0
            __th_2 = xa_be_x64_emit(
                ([40, rd, sib_b, sib_i] if al_num_eq(disp_val, 0) else [40, rd, sib_b, sib_i, disp_val]),
                __th_1
            )
            __th_3 = xa_be_x64_wrap_reg_width(rd, "i8", True, __th_2)
            return xa_be_x64_store_gpr(dst_xloc, rd, __th_3)
    elif (al_truthy(sib_ok) and al_num_eq(sc_val, 1) and al_equal(mty, "b1") and (dg >= 0)):
        st0 = (xa_be_x64_load_op_gpr(op_idx, 11, loc_map, vmap, fr, None, data_map, st) if al_truthy(sib_load_idx) else (xa_be_x64_load_op_gpr(op_base, 11, loc_map, vmap, fr, None, data_map, st) if al_truthy(sib_load_base) else st))
        __th_1 = st0
        __th_2 = xa_be_x64_emit(
            ([40, dg, sib_b, sib_i] if al_num_eq(disp_val, 0) else [40, dg, sib_b, sib_i, disp_val]),
            __th_1
        )
        __th_3 = xa_be_x64_emit([28, dg, dg], __th_2)
        __th_4 = xa_be_x64_emit([140, "ne", dg], __th_3)
        return xa_be_x64_emit([141, dg], __th_4)
    elif ((al_equal(mty, "f64") or al_equal(mty, "f32")) and
        al_truthy(sib_both) and
        (not (disp_val is None)) and
        (xa_be_x64_op_xmm_id(dst_xloc) >= 0) and
        (al_num_eq(sc_val, 1) or al_num_eq(sc_val, 2) or al_num_eq(sc_val, 4) or al_num_eq(sc_val, 8))):
        return xa_be_x64_emit(
            [
                (196 if al_equal(mty, "f64") else 197),
                xa_be_x64_op_xmm_id(dst_xloc),
                bg,
                ig,
                disp_val,
                (0 if al_num_eq(sc_val, 1) else (1 if al_num_eq(sc_val, 2) else (2 if al_num_eq(sc_val, 4) else 3)))
            ],
            st
        )
    elif ((al_equal(mty, "f64") or al_equal(mty, "f32")) and
        al_truthy(sib_both) and
        (not (disp_val is None)) and
        al_truthy(xa_be_x64_lea_scale_p(sc_val))):
        return xa_be_x64_load_from_mem(dst_xloc, mty, 11, disp_val, fr, xa_be_x64_emit_lea_scaled(bg, ig, sc_val, st))
    else:
        use_t0 = (
            al_bool((dg < 0)) and
            (al_bool((not al_equal(mty, "f64"))) and al_bool((not al_equal(mty, "f32"))))
        )
        areg = (xa_be_x64_pick_gpr_temp(None) if al_truthy(use_t0) else 11)
        tmp0 = xa_be_x64_fr_tmp0(fr)
        st0 = (xa_be_x64_emit([3, 5, tmp0, areg], st) if al_truthy(use_t0) else st)
        lsh = (0 if al_num_eq(sc_val, 1) else (1 if al_num_eq(sc_val, 2) else (2 if al_num_eq(sc_val, 4) else (3 if al_num_eq(sc_val, 8) else -1))))
        st1 = (
            xa_be_x64_emit([148, 11, bg, ig, lsh, disp_val], st0)
            if ((not al_truthy(use_t0)) and al_truthy(sib_both) and (not (disp_val is None)) and (lsh >= 0))
            else xa_be_x64_emit_idx_addr_clean(areg, op_base, op_idx, op_sc, op_disp, loc_map, vmap, fr, data_map, st0)
        )
        st2 = ((
            lambda rd:
                (
                    lambda __th_1:
                        (
                            lambda __th_2:
                                xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
                        )(xa_be_x64_emit([38, rd, areg, 0], __th_1))
                )(st1)
        )((dg if (dg >= 0) else 11)) if (al_truthy(zext_p) and al_equal(mty, "i8")) else ((
            lambda rd:
                (
                    lambda __th_1:
                        (
                            lambda __th_2:
                                xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
                        )(xa_be_x64_emit([135, rd, areg, 0], __th_1))
                )(st1)
        )((dg if (dg >= 0) else 11)) if (al_truthy(zext_p) and al_equal(mty, "i32")) else (xa_be_x64_load_i16_safe(dst_xloc, areg, 0, fr, st1) if al_equal(mty, "i16") else xa_be_x64_load_from_mem(dst_xloc, mty, areg, 0, fr, st1))))
        if al_truthy(use_t0):
            return xa_be_x64_emit([2, areg, 5, tmp0], st2)
        else:
            return st2

# Lower indexed `l.loadx` without forced zero-extension via `xa-be-x64-emit-loadx-ex`.
def xa_be_x64_emit_loadx(dst_xloc, args, dty, loc_map, vmap, fr, data_map, st):
    return xa_be_x64_emit_loadx_ex(dst_xloc, args, dty, None, loc_map, vmap, fr, data_map, st)

# Lower indexed l.storex using direct x86-64 SIB stores (scales 1/4/8) when legal, else clean address calc.
def xa_be_x64_emit_storex(args, valtbl, loc_map, vmap, fr, data_map, st):
    has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
    rem = (tail(args) if al_truthy(has_ty) else args)
    op_base = nth(0, rem)
    op_idx = nth(1, rem)
    nrem = xa_list_len(rem)
    op_val = head(reverse(rem))
    vty = xa_air_v_op_type(op_val, valtbl)
    mty = str((xa_air_v_op_arg1(head(args)) if al_truthy(has_ty) else (vty if (not (vty is None)) else "i64")))
    op_sc = (nth(2, rem) if (nrem >= 4) else None)
    op_disp = (nth(3, rem) if (nrem >= 5) else None)
    v_var_p = al_eq(xa_air_v_op_tag(op_val), sym("var"))
    v_xloc = (
        xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_val), loc_map, vmap, fr)
        if al_truthy(v_var_p)
        else None
    )
    vg = (xa_be_x64_op_gpr_id(v_xloc) if al_truthy(v_var_p) else -1)
    bg = (
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr))
        if al_eq(xa_air_v_op_tag(op_base), sym("var"))
        else -1
    )
    ig = (
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_idx), loc_map, vmap, fr))
        if al_eq(xa_air_v_op_tag(op_idx), sym("var"))
        else -1
    )
    sc_val = xa_be_x64_imm_scale(op_sc)
    disp_val = xa_be_x64_sib_disp_val(op_disp)
    sib_both = xa_be_x64_sib_regs_ok_p(bg, ig)
    sib_load_idx = (
        al_bool((not al_truthy(sib_both))) and
        (
            al_bool((bg >= 0)) and
            (
                al_bool((not al_num_eq(bg, 11))) and
                (al_bool((ig < 0)) and (al_bool((vg >= 0)) and al_bool((not al_num_eq(vg, 11)))))
            )
        )
    )
    sib_load_base = (
        al_bool((not al_truthy(sib_both))) and
        (
            al_bool((bg < 0)) and
            (
                al_bool((ig >= 0)) and
                (
                    al_bool((not al_num_eq(ig, 11))) and
                    (
                        al_bool((not al_num_eq((ig & 7), 4))) and
                        (al_bool((vg >= 0)) and al_bool((not al_num_eq(vg, 11))))
                    )
                )
            )
        )
    )
    sib_ok = (
        (
            sib_both
            if al_truthy(sib_both)
            else (sib_load_idx if al_truthy(sib_load_idx) else sib_load_base)
        )
        if (not (disp_val is None))
        else None
    )
    sib_op = (45 if (al_truthy(sib_ok) and
        al_num_eq(sc_val, 8) and
        (al_equal(mty, "i64") or al_equal(mty, "val") or al_equal(mty, "ptr"))) else (188 if (al_truthy(sib_ok) and al_num_eq(sc_val, 1) and al_truthy(xa_be_x64_w64_p(mty))) else (43 if (al_truthy(sib_ok) and al_num_eq(sc_val, 4) and al_equal(mty, "i32")) else (41 if (al_truthy(sib_ok) and al_num_eq(sc_val, 1) and al_equal(mty, "i8")) else 0))))
    if (sib_op > 0):
        if al_truthy(sib_load_idx):
            __th_1 = st
            __th_2 = xa_be_x64_load_op_gpr(op_idx, 11, loc_map, vmap, fr, None, data_map, __th_1)
            return xa_be_x64_emit(
                ([sib_op, bg, 11, vg] if al_num_eq(disp_val, 0) else [sib_op, bg, 11, vg, disp_val]),
                __th_2
            )
        elif al_truthy(sib_load_base):
            __th_1 = st
            __th_2 = xa_be_x64_load_op_gpr(op_base, 11, loc_map, vmap, fr, None, data_map, __th_1)
            return xa_be_x64_emit(
                ([sib_op, 11, ig, vg] if al_num_eq(disp_val, 0) else [sib_op, 11, ig, vg, disp_val]),
                __th_2
            )
        elif (vg >= 0):
            return xa_be_x64_emit(
                ([sib_op, bg, ig, vg] if al_num_eq(disp_val, 0) else [sib_op, bg, ig, vg, disp_val]),
                st
            )
        else:
            __th_1 = st
            __th_2 = xa_be_x64_load_op_gpr(op_val, 11, loc_map, vmap, fr, None, data_map, __th_1)
            return xa_be_x64_emit(
                ([sib_op, bg, ig, 11] if al_num_eq(disp_val, 0) else [sib_op, bg, ig, 11, disp_val]),
                __th_2
            )
    elif ((al_equal(mty, "f64") or al_equal(mty, "f32")) and
        al_truthy(v_var_p) and
        (xa_be_x64_op_xmm_id(v_xloc) >= 0) and
        al_truthy(sib_both) and
        (not (disp_val is None)) and
        al_truthy(xa_be_x64_lea_scale_p(sc_val))):
        return xa_be_x64_store_to_mem(mty, 11, disp_val, op_val, None, loc_map, vmap, fr, data_map, xa_be_x64_emit_lea_scaled(bg, ig, sc_val, st))
    elif ((al_equal(mty, "f64") or al_equal(mty, "f32")) and
        al_truthy(v_var_p) and
        (xa_be_x64_op_xmm_id(v_xloc) >= 0)):
        __th_1 = st
        __th_2 = xa_be_x64_emit_idx_addr_clean(11, op_base, op_idx, op_sc, op_disp, loc_map, vmap, fr, data_map, __th_1)
        return xa_be_x64_store_to_mem(mty, 11, 0, op_val, None, loc_map, vmap, fr, data_map, __th_2)
    elif ((vg >= 0) and
        (not al_num_eq(vg, 11)) and
        al_truthy(sib_both) and
        (not (disp_val is None)) and
        al_truthy(xa_be_x64_lea_scale_p(sc_val)) and
        (al_equal(mty, "i64") or
            al_equal(mty, "val") or
            al_equal(mty, "ptr") or
            al_equal(mty, "i32") or
            al_equal(mty, "i16"))):
        return xa_be_x64_store_to_mem(mty, 11, disp_val, op_val, None, loc_map, vmap, fr, data_map, xa_be_x64_emit_lea_scaled(bg, ig, sc_val, st))
    else:
        areg = xa_be_x64_pick_gpr_temp(([vg] if (vg >= 0) else None))
        tmp0 = xa_be_x64_fr_tmp0(fr)
        __th_1 = st
        __th_2 = xa_be_x64_emit([3, 5, tmp0, areg], __th_1)
        __th_3 = xa_be_x64_emit_idx_addr_clean(areg, op_base, op_idx, op_sc, op_disp, loc_map, vmap, fr, data_map, __th_2)
        __th_4 = xa_be_x64_store_to_mem(mty, areg, 0, op_val, None, loc_map, vmap, fr, data_map, __th_3)
        return xa_be_x64_emit([2, areg, 5, tmp0], __th_4)

# Lower l.store.wb: store the value, fast-skip fixnums/nil and nursery-only writes with no
# active arena, and call rt_rem_slot only for old-gen or arena-active heap pointer writes.
def xa_be_x64_emit_store_wb(args, loc_map, vmap, fr, data_map, st):
    has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
    rem = (tail(args) if al_truthy(has_ty) else args)
    op_base = nth(0, rem)
    op_off = nth(1, rem)
    op_val = nth(2, rem)
    v_var_p = al_eq(xa_air_v_op_tag(op_val), sym("var"))
    vg = (
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_val), loc_map, vmap, fr))
        if al_truthy(v_var_p)
        else -1
    )
    tmp0 = xa_be_x64_fr_tmp0(fr)
    lskip_r = xa_be_x64_new_lbl(".Lwbs_", st)
    lskip = head(lskip_r)
    lcall_r = xa_be_x64_new_lbl(".Lwbc_", tail(lskip_r))
    lcall = head(lcall_r)
    st0 = tail(lcall_r)
    st1 = (
        (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                xa_be_x64_emit([2, 6, 5, tmp0], __th_3)
                        )(xa_be_x64_emit_addr_add(7, op_base, op_off, loc_map, vmap, fr, data_map, __th_2))
                )(xa_be_x64_emit([3, 5, tmp0, 7], __th_1))
        )(st0)
        if al_num_eq(vg, 7)
        else (
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_be_x64_load_op_gpr(op_val, 6, loc_map, vmap, fr, None, data_map, __th_2)
                )(xa_be_x64_emit_addr_add(7, op_base, op_off, loc_map, vmap, fr, data_map, __th_1))
        )(st0)
    )
    __th_1 = st1
    __th_2 = xa_be_x64_emit([3, 7, 0, 6], __th_1)
    __th_3 = xa_be_x64_emit([1, 0, 6], __th_2)
    __th_4 = xa_be_x64_emit([31, 0, 7], __th_3)
    __th_5 = xa_be_x64_emit([5, "e", lskip], __th_4)
    __th_6 = xa_be_x64_emit([10, 0, 7], __th_5)
    __th_7 = xa_be_x64_emit([5, "e", lskip], __th_6)
    __th_8 = xa_be_x64_emit([70, 10, 16], __th_7)
    __th_9 = xa_be_x64_emit([1, 11, 7], __th_8)
    __th_10 = xa_be_x64_emit([24, 11, 10], __th_9)
    __th_11 = xa_be_x64_emit([70, 10, 32], __th_10)
    __th_12 = xa_be_x64_emit([22, 11, 10], __th_11)
    __th_13 = xa_be_x64_emit([5, "ae", lcall], __th_12)
    __th_14 = xa_be_x64_emit([70, 10, 65496], __th_13)
    __th_15 = xa_be_x64_emit([28, 10, 10], __th_14)
    __th_16 = xa_be_x64_emit([5, "ne", lcall], __th_15)
    __th_17 = xa_be_x64_emit([0, lskip], __th_16)
    __th_18 = xa_be_x64_emit_cold([0, lcall], __th_17)
    __th_19 = xa_be_x64_emit_cold([9, "rt_rem_slot"], __th_18)
    return xa_be_x64_emit_cold([7, lskip], __th_19)

# Indexes the RA cold-safepoint save plan by linear instruction position.
def xa_be_x64_save_plan_map(plan, m):
    if (plan is None):
        return m
    else:
        return xa_be_x64_save_plan_map(tail(plan), map_put(m, head(head(plan)), tail(head(plan))))

# Save pairs `((reg save-loc rk) ...)` the RA planned for the cold safepoint at linear position `ipos`, or nil.
def xa_be_x64_csp_saves(ctx, ipos):
    if (al_len(ctx) > 11):
        return (al_at(ctx, 11)).get(ipos)
    else:
        return None

# Highest raw save slot index in the pairs of one save-plan position, at least `mx`.
def xa_be_x64_pairs_max_raw(pairs, mx):
    if (pairs is None):
        return mx
    elif al_truthy(xa_air_ra_raw_slot_p(nth(1, head(pairs)))):
        return xa_be_x64_pairs_max_raw(tail(pairs), xa_be_x64_max2(mx, nth(1, nth(1, head(pairs)))))
    else:
        return xa_be_x64_pairs_max_raw(tail(pairs), mx)

# Highest raw save slot index of a cold-safepoint save plan, at least `mx` (the frame must lay those slots out).
def xa_be_x64_plan_max_raw(plan, mx):
    if (plan is None):
        return mx
    else:
        return xa_be_x64_plan_max_raw(tail(plan), xa_be_x64_pairs_max_raw(tail(head(plan)), mx))

# Emit, on the cold path before the slow call's argument setup, the stores of every register a cold safepoint must
# preserve into its save slot (GPRs by mov, FP values by movsd).
def xa_be_x64_emit_csp_saves_cold(saves, fr, st):
    return xa_be_x64_emit_csp_saves_in(True, saves, fr, st)

# Emit, on the cold path right after the slow call, the reloads of the saved registers; each GC save slot is then
# reset to nil so no stale root outlives the call.
def xa_be_x64_emit_csp_restores_cold(saves, fr, st):
    return xa_be_x64_emit_csp_restores_in(True, saves, fr, st)

# Emit `ins` onto the out-of-line cold stream when `cold-p`, else inline.
def xa_be_x64_emit_in(cold_p, ins, st):
    if al_truthy(cold_p):
        return xa_be_x64_emit_cold(ins, st)
    else:
        return xa_be_x64_emit(ins, st)

# Emit the save-slot stores of a cold safepoint's live caller-saved registers (GPRs by mov, FP values by movsd), on
# the cold stream when `cold-p` (an `l.alloc` slow path) or inline (a call that is itself in a cold block).
def xa_be_x64_emit_csp_saves_in(cold_p, saves, fr, st):
    if (saves is None):
        return st
    else:
        sv = head(saves)
        rx = xa_be_x64_resolve_loc(nth(0, sv), fr)
        sx = xa_be_x64_resolve_loc(nth(1, sv), fr)
        return xa_be_x64_emit_csp_saves_in(cold_p, tail(saves), fr, xa_be_x64_emit_in(cold_p, ([96, 5, tail(sx), tail(rx)] if al_eq(head(rx), sym("xmm")) else [3, 5, tail(sx), tail(rx)]), st))

# Emit the reloads of a cold safepoint's saved registers after its call, resetting each GC save slot to nil so no
# stale root outlives the call; cold stream or inline as in `xa-be-x64-emit-csp-saves-in`.
def xa_be_x64_emit_csp_restores_in(cold_p, saves, fr, st):
    if (saves is None):
        return st
    else:
        sv = head(saves)
        rx = xa_be_x64_resolve_loc(nth(0, sv), fr)
        sx = xa_be_x64_resolve_loc(nth(1, sv), fr)
        st1 = xa_be_x64_emit_in(cold_p, ([95, tail(rx), 5, tail(sx)] if al_eq(head(rx), sym("xmm")) else [2, tail(rx), 5, tail(sx)]), st)
        return xa_be_x64_emit_csp_restores_in(cold_p, tail(saves), fr, (
            xa_be_x64_emit_in(cold_p, [142, 5, tail(sx), 7], st1)
            if al_truthy(xa_air_ra_gc_slot_p(nth(1, sv)))
            else st1
        ))

# Lower a `c` op (`call*`). A call in a cold block is a cold safepoint: the caller-saved registers live across it
# (the RA save plan at `ipos`) are stored before its argument setup and reloaded after its results are received.
def xa_be_x64_lower_inst_op_c(ins, ipos, air_fn, ctx, st, opstr, c0, c2, args, dsts, data_map, loc_map, vmap, fr, valtbl, has_d0, d0, d0_ty, d0_xloc):
    saves = xa_be_x64_csp_saves(ctx, ipos)
    return xa_be_x64_emit_csp_restores_in(None, saves, fr, xa_be_x64_lower_call_op(
        ins,
        ctx,
        xa_be_x64_emit_csp_saves_in(None, saves, fr, st),
        opstr,
        args,
        dsts,
        data_map,
        loc_map,
        vmap,
        fr,
        valtbl
    ))

# Store a newly allocated object's 64-bit header word at `[r-dst + 0]`, using an immediate store when it fits in i32.
def xa_be_x64_emit_alloc_hdr(r_dst, hdr, st):
    if al_truthy(xa_be_x64_i32_fits(hdr)):
        return xa_be_x64_emit([142, r_dst, 0, hdr], st)
    else:
        __th_1 = st
        __th_2 = xa_be_x64_emit([4, 11, hdr], __th_1)
        return xa_be_x64_emit([3, r_dst, 0, 11], __th_2)

# Emit fast bump-pointer allocation (r12/r13) for constant 8B-aligned sizes, supporting
# batched nursery checks (alloc-batch-total / alloc-batch-member) and cold rt_alloc fallback.
def xa_be_x64_emit_alloc_const_fast(dst_xloc, n, ntot, hdr, batch_member_p, saves, fr, st):
    dg = xa_be_x64_op_gpr_id(dst_xloc)
    r_dst = (dg if (dg >= 0) else 0)
    if al_truthy(batch_member_p):
        __th_1 = st
        __th_2 = xa_be_x64_emit([1, r_dst, 12], __th_1)
        __th_3 = xa_be_x64_emit([11, 12, n], __th_2)
        __th_4 = xa_be_x64_emit_alloc_hdr(r_dst, hdr, __th_3)
        return xa_be_x64_store_gpr(dst_xloc, r_dst, __th_4)
    else:
        lslow_r = xa_be_x64_new_lbl(".Lalslow_", st)
        lslow = head(lslow_r)
        ldone_r = xa_be_x64_new_lbl(".Laldon_", tail(lslow_r))
        ldone = head(ldone_r)
        st0 = tail(ldone_r)
        st1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        (
                                            lambda __th_5:
                                                xa_be_x64_emit(([1, 12, 11] if al_num_eq(ntot, n) else [11, 12, n]), __th_5)
                                        )(xa_be_x64_emit([1, r_dst, 12], __th_4))
                                )(xa_be_x64_emit([5, "a", lslow], __th_3))
                        )(xa_be_x64_emit([22, 11, 13], __th_2))
                )(xa_be_x64_emit([14, 11, 12, ntot], __th_1))
        )(st0)
        st2 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        (
                                            lambda __th_5:
                                                xa_be_x64_emit_csp_restores_cold(saves, fr, __th_5)
                                        )(xa_be_x64_emit_cold([9, "rt_alloc"], __th_4))
                                )(xa_be_x64_emit_cold([4, 7, ntot], __th_3))
                        )(xa_be_x64_emit_csp_saves_cold(saves, fr, __th_2))
                )(xa_be_x64_emit_cold([0, lslow], __th_1))
        )(st1)
        st3 = (xa_be_x64_emit_cold([14, 12, 0, n], st2) if (ntot > n) else st2)
        st4 = (st3 if al_num_eq(r_dst, 0) else xa_be_x64_emit_cold([1, r_dst, 0], st3))
        st5 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                xa_be_x64_emit_alloc_hdr(r_dst, hdr, __th_3)
                        )(xa_be_x64_emit([0, ldone], __th_2))
                )(xa_be_x64_emit_cold([7, ldone], __th_1))
        )(st4)
        return xa_be_x64_store_gpr(dst_xloc, r_dst, st5)

# Lower l.alloc and l.alloc.fill: fast const bump path or dynamic size validation/alignment,
# cold rt_alloc slow path, fill loop, and conditional old-gen/arena write-barrier recording.
def xa_be_x64_emit_alloc(dst_xloc, args, attrs, fill_p, valtbl, loc_map, vmap, fr, data_map, saves, st):
    op_sz = nth(0, args)
    op_hdr = nth(1, args)
    sz_imm_p = (
        xa_be_x64_i32_fits(xa_air_v_op_arg1(op_sz))
        if al_eq(xa_air_v_op_tag(op_sz), sym("imm-i"))
        else None
    )
    imm_raw_sz = (xa_air_v_op_arg1(op_sz) if al_truthy(sz_imm_p) else 0)
    imm_oob = (
        (al_bool((imm_raw_sz < 0)) or al_bool((imm_raw_sz > 536870912)))
        if al_truthy(sz_imm_p)
        else None
    )
    imm_eff_sz = (
        (lambda a: (8 if (a < 8) else a))(xa_be_x64_align_up(imm_raw_sz, 8))
        if (al_truthy(sz_imm_p) and (not al_truthy(imm_oob)))
        else 0
    )
    const_fast_p = (
        (
            (
                al_bool((not al_truthy(imm_oob))) and
                (
                    al_bool((imm_raw_sz > 0)) and
                    (al_bool(al_num_eq((imm_raw_sz % 8), 0)) and al_eq(xa_air_v_op_tag(op_hdr), sym("imm-i")))
                )
            )
            if al_truthy(sz_imm_p)
            else None
        )
        if (not al_truthy(fill_p))
        else None
    )
    if al_truthy(const_fast_p):
        batch_member_p = xa_be_x64_attr_flag_p(attrs, "alloc-batch-member")
        bt_h = xa_air_v_get_attr(attrs, "alloc-batch-total")
        ntot = (
            tail(bt_h)
            if ((not (bt_h is None)) and
                numberp(tail(bt_h)) and
                (tail(bt_h) >= imm_eff_sz) and
                (tail(bt_h) <= 32768))
            else imm_eff_sz
        )
        return xa_be_x64_emit_alloc_const_fast(dst_xloc, imm_eff_sz, ntot, xa_air_v_op_arg1(op_hdr), batch_member_p, saves, fr, st)
    else:
        op_fill = (nth(2, args) if al_truthy(fill_p) else None)
        val_fill_p = (
            (
                lambda ft:
                    (
                        (
                            lambda fty:
                                (al_bool((fty is None)) or al_equal(str(fty), "val"))
                        )(xa_air_v_op_type(op_fill, valtbl))
                        if al_eq(ft, sym("var"))
                        else (
                            al_eq(ft, sym("imm-nil")) or
                            (
                                al_eq(ft, sym("imm-t")) or
                                (
                                    al_eq(ft, sym("imm-sym")) or
                                    (al_eq(ft, sym("imm-str")) or (al_eq(ft, sym("imm-data")) or al_eq(ft, sym("imm-quote"))))
                                )
                            )
                        )
                    )
            )(xa_air_v_op_tag(op_fill))
            if al_truthy(fill_p)
            else None
        )
        lslow_r = xa_be_x64_new_lbl(".Lalslow_", st)
        lslow = head(lslow_r)
        ldone_r = xa_be_x64_new_lbl(".Laldon_", tail(lslow_r))
        ldone = head(ldone_r)
        st0 = tail(ldone_r)
        tmp0 = xa_be_x64_fr_tmp0(fr)
        tmp1 = xa_be_x64_fr_tmp1(fr)
        tmp2 = xa_be_x64_fr_tmp2(fr)
        tmp3 = xa_be_x64_fr_tmp3(fr)
        fill_stage_off = xa_be_x64_stage_slot_off(fr, 0)
        fill_slot = (fill_stage_off if al_truthy(val_fill_p) else tmp2)
        st1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        xa_be_x64_emit([3, 5, tmp1, 11], __th_4)
                                )(xa_be_x64_load_op_gpr(op_hdr, 11, loc_map, vmap, fr, None, data_map, __th_3))
                        )(xa_be_x64_emit([3, 5, tmp0, 11], __th_2))
                )(xa_be_x64_load_op_gpr(op_sz, 11, loc_map, vmap, fr, None, data_map, __th_1))
        )(st0)
        st2a = (
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            xa_be_x64_emit([3, 5, fill_slot, 11], __th_2)
                    )(xa_be_x64_load_op_gpr(op_fill, 11, loc_map, vmap, fr, val_fill_p, data_map, __th_1))
            )(st1)
            if al_truthy(fill_p)
            else st1
        )
        st2 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_be_x64_emit([2, 1, 5, tmp1], __th_2)
                )(xa_be_x64_emit([2, 0, 5, tmp0], __th_1))
        )(st2a)
        st3 = (xa_be_x64_emit([7, lslow], st2) if al_truthy(imm_oob) else ((
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                xa_be_x64_emit([14, 11, 12, imm_eff_sz], __th_3)
                        )(xa_be_x64_emit([3, 5, tmp0, 11], __th_2))
                )(xa_be_x64_emit([4, 11, imm_eff_sz], __th_1))
        )(st2) if al_truthy(sz_imm_p) else (
            lambda lnz_r:
                (
                    lambda lnz:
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
                                                                                                        (lambda __th_11: xa_be_x64_emit([23, 11, 0], __th_11))(xa_be_x64_emit([1, 11, 12], __th_10))
                                                                                                )(xa_be_x64_emit([3, 5, tmp0, 0], __th_9))
                                                                                        )(xa_be_x64_emit([31, 0, -8], __th_8))
                                                                                )(xa_be_x64_emit([11, 0, 7], __th_7))
                                                                        )(xa_be_x64_emit([0, lnz], __th_6))
                                                                )(xa_be_x64_emit([4, 0, 8], __th_5))
                                                        )(xa_be_x64_emit([5, "g", lnz], __th_4))
                                                )(xa_be_x64_emit([10, 0, 0], __th_3))
                                        )(xa_be_x64_emit([5, "a", lslow], __th_2))
                                )(xa_be_x64_emit([10, 0, 536870912], __th_1))
                        )(tail(lnz_r))
                )(head(lnz_r))
        )(xa_be_x64_new_lbl(".Laln0_", st2))))
        st4 = (
            st3
            if al_truthy(imm_oob)
            else (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (
                                        lambda __th_4:
                                            (lambda __th_5: xa_be_x64_emit([3, 0, 0, 1], __th_5))(xa_be_x64_emit([1, 12, 11], __th_4))
                                    )(xa_be_x64_emit([1, 0, 12], __th_3))
                            )(xa_be_x64_emit([5, "a", lslow], __th_2))
                    )(xa_be_x64_emit([22, 11, 13], __th_1))
            )(st3)
        )
        st5 = (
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
                                                                        xa_be_x64_emit_cold([7, ldone], __th_8)
                                                                )(xa_be_x64_emit_cold([3, 0, 0, 1], __th_7))
                                                        )(xa_be_x64_emit_cold([2, 1, 5, tmp1], __th_6))
                                                )(xa_be_x64_emit_csp_restores_cold(saves, fr, __th_5))
                                        )(xa_be_x64_emit_cold([9, "rt_alloc"], __th_4))
                                )(xa_be_x64_emit_cold([2, 7, 5, tmp0], __th_3))
                        )(xa_be_x64_emit_csp_saves_cold(saves, fr, __th_2))
                )(xa_be_x64_emit_cold([0, lslow], __th_1))
        )(st4)
        st6 = xa_be_x64_emit([0, ldone], st5)
        if (not al_truthy(fill_p)):
            return xa_be_x64_store_gpr(dst_xloc, 0, st6)
        else:
            return xa_be_x64_emit_alloc_fill_post(dst_xloc, op_hdr, val_fill_p, tmp0, tmp1, tmp2, tmp3, fill_slot, fill_stage_off, st6)

# Fill the freshly-bumped object's body [rax+8 .. rax+size-8] from `fill-slot`, then (when fill is a heap val)
# emit an rt_rem_slot write-barrier loop so an old-gen or arena-rooted allocation remains sound.
def xa_be_x64_emit_alloc_fill_post(dst_xloc, op_hdr, val_fill_p, tmp0, tmp1, tmp2, tmp3, fill_slot, fill_stage_off, st6):
    lloop_r = xa_be_x64_new_lbl(".Lalfill_", st6)
    lloop = head(lloop_r)
    lfend_r = xa_be_x64_new_lbl(".Lalfdn_", tail(lloop_r))
    lfend = head(lfend_r)
    st7 = (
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
                                                                                            (lambda __th_12: xa_be_x64_emit([0, lfend], __th_12))(xa_be_x64_emit([7, lloop], __th_11))
                                                                                    )(xa_be_x64_emit([11, 8, 8], __th_10))
                                                                            )(xa_be_x64_emit([3, 8, 0, 2], __th_9))
                                                                    )(xa_be_x64_emit([5, "ae", lfend], __th_8))
                                                            )(xa_be_x64_emit([22, 8, 9], __th_7))
                                                    )(xa_be_x64_emit([0, lloop], __th_6))
                                            )(xa_be_x64_emit([23, 9, 1], __th_5))
                                    )(xa_be_x64_emit([1, 9, 0], __th_4))
                            )(xa_be_x64_emit([14, 8, 0, 8], __th_3))
                    )(xa_be_x64_emit([2, 2, 5, fill_slot], __th_2))
            )(xa_be_x64_emit([2, 1, 5, tmp0], __th_1))
    )(tail(lfend_r))
    if ((not al_truthy(val_fill_p)) or
        (al_eq(xa_air_v_op_tag(op_hdr), sym("imm-i")) and
            (not al_truthy(xa_air_v_hdr_kind_has_val_p((xa_air_v_op_arg1(op_hdr) % 256)))))):
        return xa_be_x64_store_gpr(dst_xloc, 0, st7)
    else:
        return xa_be_x64_emit_alloc_fill_wb(dst_xloc, op_hdr, tmp1, tmp2, tmp3, fill_stage_off, st7)

# When the fill value is a heap val and the allocation is old-gen (rt_alloc_large) or arena-rooted,
# walk the filled slots emitting rt_rem_slot write barriers to keep remembered sets sound.
def xa_be_x64_emit_alloc_fill_wb(dst_xloc, op_hdr, tmp1, tmp2, tmp3, fill_stage_off, st7):
    lwb_r = xa_be_x64_new_lbl(".Lalwb_", st7)
    lwb = head(lwb_r)
    lwbn_r = xa_be_x64_new_lbl(".Lalwbn_", tail(lwb_r))
    lwbn = head(lwbn_r)
    lwbdn_r = xa_be_x64_new_lbl(".Lalwbdn_", tail(lwbn_r))
    lwbdn = head(lwbdn_r)
    lskip_r = xa_be_x64_new_lbl(".Lalwbsk_", tail(lwbdn_r))
    lskip = head(lskip_r)
    wb_start = (
        16
        if (al_eq(xa_air_v_op_tag(op_hdr), sym("imm-i")) and
            al_num_eq((xa_air_v_op_arg1(op_hdr) % 256), 104))
        else 8
    )
    st8 = (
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
                                                                                                                    (
                                                                                                                        lambda __th_15:
                                                                                                                            (
                                                                                                                                lambda __th_16:
                                                                                                                                    (
                                                                                                                                        lambda __th_17:
                                                                                                                                            (
                                                                                                                                                lambda __th_18:
                                                                                                                                                    (
                                                                                                                                                        lambda __th_19:
                                                                                                                                                            (
                                                                                                                                                                lambda __th_20:
                                                                                                                                                                    (
                                                                                                                                                                        lambda __th_21:
                                                                                                                                                                            (
                                                                                                                                                                                lambda __th_22:
                                                                                                                                                                                    (
                                                                                                                                                                                        lambda __th_23:
                                                                                                                                                                                            (
                                                                                                                                                                                                lambda __th_24:
                                                                                                                                                                                                    (
                                                                                                                                                                                                        lambda __th_25:
                                                                                                                                                                                                            (
                                                                                                                                                                                                                lambda __th_26:
                                                                                                                                                                                                                    (
                                                                                                                                                                                                                        lambda __th_27:
                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                lambda __th_28:
                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                        lambda __th_29:
                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                lambda __th_30:
                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                        lambda __th_31:
                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                lambda __th_32:
                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                        lambda __th_33:
                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                lambda __th_34:
                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                        lambda __th_35:
                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                lambda __th_36:
                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                        lambda __th_37:
                                                                                                                                                                                                                                                                                                            xa_be_x64_emit([3, 5, fill_stage_off, 11], __th_37)
                                                                                                                                                                                                                                                                                                    )(xa_be_x64_emit([4, 11, 7], __th_36))
                                                                                                                                                                                                                                                                                            )(xa_be_x64_emit([0, lskip], __th_35))
                                                                                                                                                                                                                                                                                    )(xa_be_x64_emit([2, 0, 5, tmp1], __th_34))
                                                                                                                                                                                                                                                                            )(xa_be_x64_emit([0, lwbdn], __th_33))
                                                                                                                                                                                                                                                                    )(xa_be_x64_emit([7, lwbn], __th_32))
                                                                                                                                                                                                                                                            )(xa_be_x64_emit([3, 5, tmp2, 8], __th_31))
                                                                                                                                                                                                                                                    )(xa_be_x64_emit([11, 8, 8], __th_30))
                                                                                                                                                                                                                                            )(xa_be_x64_emit([2, 8, 5, tmp2], __th_29))
                                                                                                                                                                                                                                    )(xa_be_x64_emit([9, "rt_rem_slot"], __th_28))
                                                                                                                                                                                                                            )(xa_be_x64_emit([2, 6, 5, fill_stage_off], __th_27))
                                                                                                                                                                                                                    )(xa_be_x64_emit([1, 7, 8], __th_26))
                                                                                                                                                                                                            )(xa_be_x64_emit([5, "ae", lwbdn], __th_25))
                                                                                                                                                                                                    )(xa_be_x64_emit([22, 8, 9], __th_24))
                                                                                                                                                                                            )(xa_be_x64_emit([2, 9, 5, tmp3], __th_23))
                                                                                                                                                                                    )(xa_be_x64_emit([2, 8, 5, tmp2], __th_22))
                                                                                                                                                                            )(xa_be_x64_emit([0, lwbn], __th_21))
                                                                                                                                                                    )(xa_be_x64_emit([3, 5, tmp3, 9], __th_20))
                                                                                                                                                            )(xa_be_x64_emit([3, 5, tmp2, 8], __th_19))
                                                                                                                                                    )(xa_be_x64_emit([14, 8, 0, wb_start], __th_18))
                                                                                                                                            )(xa_be_x64_emit([3, 5, tmp1, 0], __th_17))
                                                                                                                                    )(xa_be_x64_emit([0, lwb], __th_16))
                                                                                                                            )(xa_be_x64_emit([7, lskip], __th_15))
                                                                                                                    )(xa_be_x64_emit([5, "ne", lwb], __th_14))
                                                                                                            )(xa_be_x64_emit([28, 11, 11], __th_13))
                                                                                                    )(xa_be_x64_emit([70, 11, 65496], __th_12))
                                                                                            )(xa_be_x64_emit([5, "ae", lwb], __th_11))
                                                                                    )(xa_be_x64_emit([22, 11, 8], __th_10))
                                                                            )(xa_be_x64_emit([70, 8, 32], __th_9))
                                                                    )(xa_be_x64_emit([24, 11, 8], __th_8))
                                                            )(xa_be_x64_emit([1, 11, 0], __th_7))
                                                    )(xa_be_x64_emit([70, 8, 16], __th_6))
                                            )(xa_be_x64_emit([5, "e", lskip], __th_5))
                                    )(xa_be_x64_emit([10, 11, 7], __th_4))
                            )(xa_be_x64_emit([5, "e", lskip], __th_3))
                    )(xa_be_x64_emit([31, 11, 7], __th_2))
            )(xa_be_x64_emit([1, 11, 2], __th_1))
    )(tail(lskip_r))
    return xa_be_x64_store_gpr(dst_xloc, 0, st8)

# Populate a newly allocated closure's captured environment slots via rt_rem_slot write barriers.
def xa_be_x64_emit_fill_clo_env(envs, idx, fr, st):
    if (envs is None):
        return st
    else:
        clo_off = xa_be_x64_stage_slot_off(fr, 0)
        env_off = xa_be_x64_stage_slot_off(fr, al_wrap((idx + 1)))
        slot_off = al_wrap((36 + al_wrap((8 * idx))))
        return xa_be_x64_emit_fill_clo_env(tail(envs), al_wrap((idx + 1)), fr, (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        xa_be_x64_emit([9, "rt_rem_slot"], __th_4)
                                )(xa_be_x64_emit([2, 6, 5, env_off], __th_3))
                        )(xa_be_x64_emit([14, 7, 7, slot_off], __th_2))
                )(xa_be_x64_emit([2, 7, 5, clo_off], __th_1))
        )(st))

# Store argument operands sequentially into GC-rooted staging slots before a safepoint call.
def xa_be_x64_stage_args_loop(args, idx, base_slot, loc_map, vmap, fr, data_map, st):
    if (args is None):
        return st
    else:
        off = xa_be_x64_gc_slot_off(al_wrap((base_slot + idx)))
        return xa_be_x64_stage_args_loop(tail(args), al_wrap((idx + 1)), base_slot, loc_map, vmap, fr, data_map, xa_be_x64_move_op_to_xloc(cons(sym("mem"), off), head(args), loc_map, vmap, fr, None, data_map, st))

# Stage arguments `a0..a{k-1}` in reverse GC-slot order so [argv_ptr + 8*j] is ascending!
def xa_be_x64_stage_argv_loop(args, j, argc, fr, loc_map, vmap, data_map, st):
    if (args is None):
        return st
    else:
        off = xa_be_x64_gc_slot_off(al_wrap((xa_be_x64_fr_stage_start(fr) + al_wrap((al_wrap((argc - 1)) - j)))))
        return xa_be_x64_stage_argv_loop(tail(args), al_wrap((j + 1)), argc, fr, loc_map, vmap, data_map, xa_be_x64_move_op_to_xloc(cons(sym("mem"), off), head(args), loc_map, vmap, fr, None, data_map, st))

# Overwrite used GC staging slots with tagged nil (7) after a call so dead pointers are not retained.
def xa_be_x64_scrub_stage_slots(cnt, fr, st):
    if (cnt <= 0):
        return st
    elif al_num_eq(cnt, 1):
        return xa_be_x64_emit([142, 5, xa_be_x64_stage_slot_off(fr, 0), 7], st)
    else:
        st1 = xa_be_x64_emit([4, 11, 7], st)
        return xa_be_x64_scrub_stage_slots_loop(0, cnt, fr, st1)

# Tail-recursive loop storing tagged nil (r11=7) into each staged GC slot.
def xa_be_x64_scrub_stage_slots_loop(idx, cnt, fr, st):
    if (idx >= cnt):
        return st
    else:
        off = xa_be_x64_stage_slot_off(fr, idx)
        return xa_be_x64_scrub_stage_slots_loop(al_wrap((idx + 1)), cnt, fr, xa_be_x64_emit([3, 5, off, 11], st))

# Lower h.clo.new: load static closure pointer (tag 4) when 0 captures, else stage captures,
# allocate via rt_alloc_clo, fill env slots with write barriers, and scrub staging slots.
def xa_be_x64_emit_clo_new(dst_xloc, args, fn_lbl_map, loc_map, vmap, fr, data_map, st):
    fname = xa_air_v_callee_name(args)
    envs = tail(args)
    nenv = xa_list_len(envs)
    if al_num_eq(nenv, 0):
        clbl = xa_be_x64_clo_lbl(fname, fn_lbl_map)
        if (clbl is None):
            raise RuntimeError(("Unknown builtin closure: " + fname))
        else:
            r_d = (xa_be_x64_op_gpr_id(dst_xloc) if (xa_be_x64_op_gpr_id(dst_xloc) >= 0) else 11)
            __th_1 = st
            __th_2 = xa_be_x64_emit([15, r_d, clbl], __th_1)
            __th_3 = xa_be_x64_emit([11, r_d, 4], __th_2)
            return xa_be_x64_store_gpr(dst_xloc, r_d, __th_3)
    else:
        flbl = xa_be_x64_fn_lbl(fname, fn_lbl_map)
        fh = (None if (fn_lbl_map is None) else fn_lbl_map.get(fname))
        arity = (0 if (fh is None) else nth(2, fh))
        clo_off = xa_be_x64_stage_slot_off(fr, 0)
        st1 = xa_be_x64_stage_args_loop(envs, 1, xa_be_x64_fr_stage_start(fr), loc_map, vmap, fr, data_map, st)
        __th_1 = (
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
                                                        xa_be_x64_emit([3, 5, clo_off, 0], __th_6)
                                                )(xa_be_x64_emit([9, "rt_alloc_clo"], __th_5))
                                        )(xa_be_x64_emit([4, 1, 7], __th_4))
                                )(xa_be_x64_emit([4, 2, nenv], __th_3))
                        )(xa_be_x64_emit([4, 6, arity], __th_2))
                )(xa_be_x64_emit([15, 7, flbl], __th_1))
        )(st1)
        __th_2 = xa_be_x64_emit_fill_clo_env(envs, 0, fr, __th_1)
        __th_3 = xa_be_x64_load_gpr(cons(sym("mem"), clo_off), 0, __th_2)
        __th_4 = xa_be_x64_scrub_stage_slots(al_wrap((1 + nenv)), fr, __th_3)
        return xa_be_x64_store_gpr(dst_xloc, 0, __th_4)

# Direct fixed-arg call setup (a0..a5 -> rdi..r9, xmm0..xmm7, overflow -> gs:[512..])
def xa_be_x64_split_call_args(args, gidx, fidx, eidx, vmap, valtbl, loc_map, reg_pairs, imm_regs, extras):
    if (args is None):
        if (eidx > 1024):
            raise RuntimeError(("x64 call extra-args overflow: max 1024 qwords, got " + str(eidx)))
        else:
            return [reverse(reg_pairs), reverse(imm_regs), reverse(extras), eidx]
    else:
        op = head(args)
        tag = xa_air_v_op_tag(op)
        oty = xa_air_v_op_type(op, valtbl)
        rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(("val" if (oty is None) else oty)))
        fp_or_simd = (al_eq(rk, sym("fp")) or al_eq(rk, sym("simd")))
        simd_p = al_eq(rk, sym("simd"))
        targs = ["rdi", "rsi", "rdx", "rcx", "r8", "r9"]
        tfp = ["xmm0", "xmm1", "xmm2", "xmm3", "xmm4", "xmm5", "xmm6", "xmm7"]
        if al_truthy(fp_or_simd):
            if (fidx < 8):
                dst_reg = nth(fidx, tfp)
                if al_eq(tag, sym("var")):
                    loc0 = loc_map.get(xa_air_ra_vmap_get(vmap, xa_air_v_op_arg1(op)))
                    loc = (
                        [sym("simd-slot"), nth(1, loc0)]
                        if (al_truthy(simd_p) and al_truthy(xa_air_ra_raw_slot_p(loc0)))
                        else loc0
                    )
                    return xa_be_x64_split_call_args(tail(args), gidx, al_wrap((fidx + 1)), eidx, vmap, valtbl, loc_map, cons(cons(dst_reg, loc), reg_pairs), imm_regs, extras)
                else:
                    return xa_be_x64_split_call_args(tail(args), gidx, al_wrap((fidx + 1)), eidx, vmap, valtbl, loc_map, reg_pairs, cons(cons(dst_reg, op), imm_regs), extras)
            elif (not al_truthy(xa_be_x64_extra_arg_slot_ok_p(eidx, rk))):
                raise RuntimeError(("x64 call extra-args overflow at slot " + str(eidx)))
            else:
                return xa_be_x64_split_call_args(tail(args), gidx, al_wrap((fidx + 1)), al_wrap((eidx + (2 if al_truthy(simd_p) else 1))), vmap, valtbl, loc_map, reg_pairs, imm_regs, cons([eidx, rk, op], extras))
        elif (gidx < 6):
            dst_reg = nth(gidx, targs)
            if al_eq(tag, sym("var")):
                loc = loc_map.get(xa_air_ra_vmap_get(vmap, xa_air_v_op_arg1(op)))
                return xa_be_x64_split_call_args(tail(args), al_wrap((gidx + 1)), fidx, eidx, vmap, valtbl, loc_map, cons(cons(dst_reg, loc), reg_pairs), imm_regs, extras)
            else:
                return xa_be_x64_split_call_args(tail(args), al_wrap((gidx + 1)), fidx, eidx, vmap, valtbl, loc_map, reg_pairs, cons(cons(dst_reg, op), imm_regs), extras)
        else:
            if (not al_truthy(xa_be_x64_extra_arg_slot_ok_p(eidx, sym("gpr")))):
                raise RuntimeError(("x64 call extra-args overflow at slot " + str(eidx)))
            else:
                return xa_be_x64_split_call_args(tail(args), al_wrap((gidx + 1)), fidx, al_wrap((eidx + 1)), vmap, valtbl, loc_map, reg_pairs, imm_regs, cons([eidx, sym("gpr"), op], extras))

# Spill >6 GPR / >8 XMM call arguments into gs:[512..] and publish the qword count in gs:[200].
def xa_be_x64_store_extra_call_args(extras, n_qwords, loc_map, vmap, fr, data_map, st):
    if (extras is None):
        return st
    else:
        __th_1 = st
        __th_2 = xa_be_x64_store_extra_call_args_loop(extras, 0, 0, loc_map, vmap, fr, data_map, __th_1)
        return xa_be_x64_emit([150, 200, n_qwords], __th_2)

# Store each overflow call argument into its gs:[512 + 8*idx] slot without clobbering saved t0.
def xa_be_x64_store_extra_call_args_loop(extras, t0, tmp0, loc_map, vmap, fr, data_map, st):
    if (extras is None):
        return st
    else:
        it = head(extras)
        eidx = nth(0, it)
        rk = nth(1, it)
        _chk = (
            None
            if al_truthy(xa_be_x64_extra_arg_slot_ok_p(eidx, rk))
            else raise_err(("x64 call extra-args overflow at slot " + str(eidx)))
        )
        op = nth(2, it)
        off = al_wrap((512 + al_wrap((8 * eidx))))
        st1 = ((
            lambda tx, tmp1:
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
                                                        xa_be_x64_emit([97, tx, 5, tmp1], __th_5)
                                                )(xa_be_x64_emit([98, 11, off, tx], __th_4))
                                        )(xa_be_x64_emit([70, 11, 0], __th_3))
                                )(xa_be_x64_load_op_xmm(op, tx, loc_map, vmap, fr, data_map, __th_2))
                        )(xa_be_x64_emit([98, 5, tmp1, tx], __th_1))
                )(st)
        )(xa_be_x64_pick_xmm_temp(None), xa_be_x64_fr_tmp1(fr)) if al_eq(rk, sym("simd")) else ((
            lambda v_var_p:
                (
                    lambda vxloc:
                        (
                            lambda vx:
                                (
                                    (
                                        lambda __th_1:
                                            (lambda __th_2: xa_be_x64_emit([71, off, 11], __th_2))(xa_be_x64_emit([80, 11, vx], __th_1))
                                    )(st)
                                    if (vx >= 0)
                                    else (
                                        lambda __th_1:
                                            (
                                                lambda __th_2:
                                                    xa_be_x64_emit([71, off, 11], __th_2)
                                            )(xa_be_x64_load_op_gpr(op, 11, loc_map, vmap, fr, None, data_map, __th_1))
                                    )(st)
                                )
                        )((xa_be_x64_op_xmm_id(vxloc) if al_truthy(v_var_p) else -1))
                )((xa_be_x64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr) if al_truthy(v_var_p) else None))
        )(al_eq(xa_air_v_op_tag(op), sym("var"))) if al_eq(rk, sym("fp")) else (
            lambda v_var_p:
                (
                    lambda vg:
                        (
                            xa_be_x64_emit([71, off, vg], st)
                            if (vg >= 0)
                            else (
                                lambda imm32:
                                    (
                                        xa_be_x64_emit([150, off, imm32], st)
                                        if (not (imm32 is None))
                                        else (
                                            lambda __th_1:
                                                (
                                                    lambda __th_2:
                                                        xa_be_x64_emit([71, off, 11], __th_2)
                                                )(xa_be_x64_load_op_gpr(op, 11, loc_map, vmap, fr, None, data_map, __th_1))
                                        )(st)
                                    )
                            )(xa_be_x64_const_i32_if_ok(op, None, data_map))
                        )
                )((
                        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr))
                        if al_truthy(v_var_p)
                        else -1
                    ))
        )(al_eq(xa_air_v_op_tag(op), sym("var")))))
        return xa_be_x64_store_extra_call_args_loop(tail(extras), t0, tmp0, loc_map, vmap, fr, data_map, st1)

# Materialize immediate GPR and XMM call arguments after register-to-register parcopies complete.
def xa_be_x64_load_imm_call_args(imm_regs, loc_map, vmap, fr, data_map, st):
    if (imm_regs is None):
        return st
    else:
        it = head(imm_regs)
        rname = head(it)
        op = tail(it)
        gid = xa_be_x64_gpr_id(rname)
        if (gid >= 0):
            return xa_be_x64_load_imm_call_args(tail(imm_regs), loc_map, vmap, fr, data_map, xa_be_x64_load_const_reg(op, gid, None, data_map, st))
        else:
            xid = xa_be_x64_xmm_id(rname)
            return xa_be_x64_load_imm_call_args(tail(imm_regs), loc_map, vmap, fr, data_map, xa_be_x64_load_op_xmm(op, xid, loc_map, vmap, fr, data_map, st))

# Set up all arguments for a fixed-arity direct call: overflow args to gs:[512..],
# cycle-free register parcopy into rdi..r9 / xmm0..xmm7, then immediate loads.
def xa_be_x64_emit_fixed_args_setup(args, extra_pairs, valtbl, loc_map, vmap, fr, data_map, st):
    sp = xa_be_x64_split_call_args(args, 0, 0, 0, vmap, valtbl, loc_map, None, None, None)
    reg_pairs = xa_append_fast(nth(0, sp), extra_pairs)
    imm_regs = nth(1, sp)
    extras = nth(2, sp)
    n_qwords = nth(3, sp)
    st1 = xa_be_x64_store_extra_call_args(extras, n_qwords, loc_map, vmap, fr, data_map, st)
    movs = (None if (reg_pairs is None) else xa_be_x64_resolve_parcopy_fr(reg_pairs, fr))
    if (pairp(movs) and al_eq(head(movs), sym("err"))):
        raise RuntimeError(("Call parcopy error: " + nth(1, movs)))
    else:
        __th_1 = st1
        __th_2 = xa_be_x64_emit_parcopy_movs(movs, fr, __th_1)
        return xa_be_x64_load_imm_call_args(imm_regs, loc_map, vmap, fr, data_map, __th_2)

# Receive 1 or multiple return values into dsts
# Map multi-value return index 0..3 to its x86-64 return GPR (rax, rdx, rcx, r8).
def xa_be_x64_mv_reg_for_idx(i):
    __xar_case_k = i
    if al_equal(__xar_case_k, 0):
        return "rax"
    elif al_equal(__xar_case_k, 1):
        return "rdx"
    elif al_equal(__xar_case_k, 2):
        return "rcx"
    elif al_equal(__xar_case_k, 3):
        return "r8"
    else:
        return None

# Fill live excess multi-value destination slots with tagged nil when a callee returned a single value.
def xa_be_x64_emit_recv_fill_nil_xlocs(xlocs, lives, st):
    if ((xlocs is None) or (lives is None)):
        return st
    else:
        return xa_be_x64_emit_recv_fill_nil_xlocs(tail(xlocs), tail(lives), (
            xa_be_x64_store_const_xloc(head(xlocs), [sym("imm-nil")], None, None, st)
            if al_truthy(head(lives))
            else st
        ))

# Build parallel-copy pairs moving secondary return values (rdx, rcx, r8) into live destinations.
def xa_be_x64_mv_build_parcopy_123(raw_locs, lives, idx, acc):
    if ((raw_locs is None) or (lives is None) or (idx >= 4)):
        return reverse(acc)
    elif al_truthy(head(lives)):
        return xa_be_x64_mv_build_parcopy_123(tail(raw_locs), tail(lives), al_wrap((idx + 1)), cons(cons(head(raw_locs), xa_be_x64_mv_reg_for_idx(idx)), acc))
    else:
        return xa_be_x64_mv_build_parcopy_123(tail(raw_locs), tail(lives), al_wrap((idx + 1)), acc)

# Bounds-check multi-value return index >=4 against the 4-qword thread-context mv-roots area (TC 232..263).
def xa_be_x64_mv_off_ok_p(idx):
    return al_bool((al_wrap((232 + al_wrap((8 * al_wrap((idx - 4)))))) < 264))

# Verify FP/SIMD return count fits within the 8 XMM return registers (xmm0..xmm7).
def xa_be_x64_fp_ret_count_ok_p(n):
    return al_bool((n <= 8))

# Receive multi-value return slots 4..7 from gs:[232..256], clamping missing values to nil via mv-count.
def xa_be_x64_emit_recv_mv_extra_4plus(xlocs, lives, idx, fr, st):
    if ((xlocs is None) or (lives is None)):
        return st
    elif (not al_truthy(xa_be_x64_mv_off_ok_p(idx))):
        raise RuntimeError(("x64 MV recv overflow: mv-roots max 4 qwords (TC 232..263), got idx " + str(idx)))
    elif (not al_truthy(head(lives))):
        return xa_be_x64_emit_recv_mv_extra_4plus(tail(xlocs), tail(lives), al_wrap((idx + 1)), fr, st)
    else:
        xloc = head(xlocs)
        tmp1 = xa_be_x64_fr_tmp1(fr)
        gs_off = al_wrap((232 + al_wrap((8 * al_wrap((idx - 4))))))
        lnil_r = xa_be_x64_new_lbl(".Lmv4n_", st)
        lnil = head(lnil_r)
        ldone_r = xa_be_x64_new_lbl(".Lmv4d_", tail(lnil_r))
        ldone = head(ldone_r)
        st1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (lambda __th_3: xa_be_x64_emit([5, "le", lnil], __th_3))(xa_be_x64_emit([10, 11, idx], __th_2))
                )(xa_be_x64_emit([2, 11, 5, tmp1], __th_1))
        )(tail(ldone_r))
        st2 = (
            xa_be_x64_emit([70, tail(xloc), gs_off], st1)
            if al_eq(head(xloc), sym("gpr"))
            else (
                lambda __th_1:
                    (lambda __th_2: xa_be_x64_store_gpr(xloc, 11, __th_2))(xa_be_x64_emit([70, 11, gs_off], __th_1))
            )(st1)
        )
        st3 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        xa_be_x64_emit([0, ldone], __th_4)
                                )(xa_be_x64_store_const_xloc(xloc, [sym("imm-nil")], None, None, __th_3))
                        )(xa_be_x64_emit([0, lnil], __th_2))
                )(xa_be_x64_emit([7, ldone], __th_1))
        )(st2)
        return xa_be_x64_emit_recv_mv_extra_4plus(tail(xlocs), tail(lives), al_wrap((idx + 1)), fr, st3)

# Advance past the first n elements of a list (used to slice return destinations 4+).
def xa_be_x64_drop_first_n(xs, n):
    if ((xs is None) or (n <= 0)):
        return xs
    else:
        return xa_be_x64_drop_first_n(tail(xs), al_wrap((n - 1)))

# Cycle-free multi-value GPR receiver (shared by call return & catch handler entry!):
# Expects raw RA locations (`ra-locs`), resolved x64 locations (`xlocs`), and `live-flags` (len >= 2).
def xa_be_x64_emit_mv_gpr_recv_core(ra_locs, xlocs, live_flags, fr, skip_clear_marker_p, st):
    n = xa_list_len(xlocs)
    lsng_r = xa_be_x64_new_lbl(".Lmvsng_", st)
    lsng = head(lsng_r)
    ldone_r = xa_be_x64_new_lbl(".Lmvdon_", tail(lsng_r))
    ldone = head(ldone_r)
    xloc0 = head(xlocs)
    live0 = head(live_flags)
    tmp0 = xa_be_x64_fr_tmp0(fr)
    tmp1 = xa_be_x64_fr_tmp1(fr)
    pairs123 = xa_be_x64_mv_build_parcopy_123(tail(ra_locs), tail(live_flags), 1, None)
    movs123 = (None if (pairs123 is None) else xa_air_ra_resolve_parcopy(pairs123, "r11"))
    st0 = tail(ldone_r)
    st1 = (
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
                                                                    (lambda __th_9: xa_be_x64_emit([76, "le", 2, 0], __th_9))(xa_be_x64_emit([10, 11, 1], __th_8))
                                                            )(xa_be_x64_emit([4, 0, 7], __th_7))
                                                    )(xa_be_x64_emit([3, 5, tmp1, 11], __th_6))
                                            )(xa_be_x64_emit([70, 11, 216], __th_5))
                                    )(xa_be_x64_emit([3, 5, tmp0, 0], __th_4))
                            )(xa_be_x64_emit([5, "ne", lsng], __th_3))
                    )(xa_be_x64_emit([22, 11, 4], __th_2))
            )(xa_be_x64_emit([70, 11, 224], __th_1))
    )(st0)
    st2 = (
        (
            lambda __th_1:
                (lambda __th_2: xa_be_x64_emit([76, "le", 1, 0], __th_2))(xa_be_x64_emit([10, 11, 2], __th_1))
        )(st1)
        if (n >= 3)
        else st1
    )
    st3 = (
        (
            lambda __th_1:
                (lambda __th_2: xa_be_x64_emit([76, "le", 8, 0], __th_2))(xa_be_x64_emit([10, 11, 3], __th_1))
        )(st2)
        if (n >= 4)
        else st2
    )
    st4 = (
        raise_err(("MV recv parcopy error: " + nth(1, movs123)))
        if (pairp(movs123) and al_eq(head(movs123), sym("err")))
        else xa_be_x64_emit_parcopy_movs(movs123, fr, st3)
    )
    rest4 = xa_be_x64_drop_first_n(xlocs, 4)
    rest4_l = xa_be_x64_drop_first_n(live_flags, 4)
    st4b = xa_be_x64_emit_recv_mv_extra_4plus(rest4, rest4_l, 4, fr, st4)
    st4c = (
        (
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_be_x64_store_gpr(xloc0, 11, __th_2)
                )(xa_be_x64_emit([2, 11, 5, tmp0], __th_1))
        )(st4b)
        if al_truthy(live0)
        else st4b
    )
    st4d = (
        lambda __th_1:
            (lambda __th_2: xa_be_x64_emit([0, lsng], __th_2))(xa_be_x64_emit([7, ldone], __th_1))
    )(st4c)
    st4e = (xa_be_x64_store_gpr(xloc0, 0, st4d) if al_truthy(live0) else st4d)
    st5 = (
        lambda __th_1:
            (
                lambda __th_2:
                    xa_be_x64_emit([0, ldone], __th_2)
            )(xa_be_x64_emit_recv_fill_nil_xlocs(tail(xlocs), tail(live_flags), __th_1))
    )(st4e)
    if al_truthy(skip_clear_marker_p):
        return st5
    else:
        __th_1 = st5
        __th_2 = xa_be_x64_emit([4, 11, 0], __th_1)
        return xa_be_x64_emit([71, 224, 11], __th_2)

# Check whether a named AIR vreg has a live RA interval (used to skip storing dead results).
def xa_be_x64_vname_live_p(vname, vmap, live_m):
    vid = xa_air_ra_vmap_get(vmap, vname)
    return (xa_be_x64_live_vid_p(live_m, vid) if (not (vid is None)) else None)

# Partition call return destinations into GPR return lanes and xmm0..xmm7 FP/SIMD parcopy pairs.
def xa_be_x64_split_recv_dsts(dsts, loc_map, vmap, fr, fidx, gpr_ra, gpr_xl, gpr_live, fp_pairs):
    if (dsts is None):
        return [reverse(gpr_ra), reverse(gpr_xl), reverse(gpr_live), reverse(fp_pairs)]
    else:
        d = head(dsts)
        dname = xa_air_v_dst_name(d)
        dty = xa_air_v_dst_type(d)
        rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(dty))
        fp_or_simd = (al_eq(rk, sym("fp")) or al_eq(rk, sym("simd")))
        vid = xa_air_ra_vmap_get(vmap, dname)
        live_p = xa_be_x64_live_vid_p(xa_be_x64_fr_live_m(fr), vid)
        loc0 = loc_map.get(vid)
        loc = (
            [sym("simd-slot"), nth(1, loc0)]
            if (al_eq(rk, sym("simd")) and al_truthy(xa_air_ra_raw_slot_p(loc0)))
            else loc0
        )
        tfp = ["xmm0", "xmm1", "xmm2", "xmm3", "xmm4", "xmm5", "xmm6", "xmm7"]
        if al_truthy(fp_or_simd):
            if (not al_truthy(xa_be_x64_fp_ret_count_ok_p(al_wrap((fidx + 1))))):
                raise RuntimeError(("x64 recv FP overflow: max 8 FP/SIMD return regs, got idx " + str(fidx)))
            else:
                np = (cons(cons(loc, nth(fidx, tfp)), fp_pairs) if al_truthy(live_p) else fp_pairs)
                return xa_be_x64_split_recv_dsts(tail(dsts), loc_map, vmap, fr, al_wrap((fidx + 1)), gpr_ra, gpr_xl, gpr_live, np)
        else:
            return xa_be_x64_split_recv_dsts(tail(dsts), loc_map, vmap, fr, fidx, cons(loc, gpr_ra), cons(xa_be_x64_resolve_loc(loc, fr), gpr_xl), cons(live_p, gpr_live), fp_pairs)

# Lower single- or multi-value call return reception across both XMM and GPR/TC return lanes.
def xa_be_x64_emit_recv_results(dsts, loc_map, vmap, fr, st):
    if (dsts is None):
        return st
    else:
        sp = xa_be_x64_split_recv_dsts(dsts, loc_map, vmap, fr, 0, None, None, None, None)
        gpr_ra = nth(0, sp)
        gpr_xl = nth(1, sp)
        gpr_live = nth(2, sp)
        fp_pairs = nth(3, sp)
        fp_movs = (None if (fp_pairs is None) else xa_be_x64_resolve_parcopy_fr(fp_pairs, fr))
        st1 = (
            raise_err(("Recv FP parcopy error: " + nth(1, fp_movs)))
            if (pairp(fp_movs) and al_eq(head(fp_movs), sym("err")))
            else xa_be_x64_emit_parcopy_movs(fp_movs, fr, st)
        )
        ng = xa_list_len(gpr_xl)
        if al_num_eq(ng, 0):
            return st1
        elif al_num_eq(ng, 1):
            if al_truthy(head(gpr_live)):
                return xa_be_x64_store_gpr(head(gpr_xl), 0, st1)
            else:
                return st1
        else:
            return xa_be_x64_emit_mv_gpr_recv_core(gpr_ra, gpr_xl, gpr_live, fr, None, st1)

# True when no destination in `dsts` has a use (operand of any instruction, terminator or edge copy).
def xa_be_x64_dsts_unused_p(dsts, use_cnt_m):
    if (dsts is None):
        return True
    elif (not (xa_be_x64_use_cnt(use_cnt_m, xa_air_v_dst_name(head(dsts))) is None)):
        return None
    else:
        return xa_be_x64_dsts_unused_p(tail(dsts), use_cnt_m)

# Destinations a call must receive: a multi-result call whose results after the first are never used receives only
# its first result (no MV-marker pre-clear, check or nil fill); `xa-be-x64-mv-post-clear` then clears the marker.
def xa_be_x64_mv_live_dsts(dsts, use_cnt_m):
    if (pairp(dsts) and
        pairp(tail(dsts)) and
        al_truthy(xa_be_x64_dsts_unused_p(tail(dsts), use_cnt_m))):
        return [head(dsts)]
    else:
        return dsts

# After a call whose unused extra results were dropped, clear gs:[224] so no MV marker the callee published
# outlives the call site (the same final marker state as the full MV receive sequence).
def xa_be_x64_mv_post_clear(dsts, rdsts, st):
    if (xa_list_len(dsts) > xa_list_len(rdsts)):
        return xa_be_x64_emit([150, 224, 0], st)
    else:
        return st

# Receive an `mv-exact` call's results (xa-air-l-exact-mv-loop): rax/rdx/rcx/r8 by one parallel copy, 4..7 from
# gs:[232..256], no marker/count check or nil fill; then clear the marker as after any MV receive.
def xa_be_x64_emit_recv_exact(dsts, loc_map, vmap, fr, st):
    sp = xa_be_x64_split_recv_dsts(dsts, loc_map, vmap, fr, 0, None, None, None, None)
    gpr_ra = nth(0, sp)
    gpr_xl = nth(1, sp)
    gpr_live = nth(2, sp)
    fp_pairs = nth(3, sp)
    fp_movs = (None if (fp_pairs is None) else xa_be_x64_resolve_parcopy_fr(fp_pairs, fr))
    st1 = (
        raise_err(("Recv FP parcopy error: " + nth(1, fp_movs)))
        if (pairp(fp_movs) and al_eq(head(fp_movs), sym("err")))
        else xa_be_x64_emit_parcopy_movs(fp_movs, fr, st)
    )
    pairs = xa_be_x64_mv_build_parcopy_123(gpr_ra, gpr_live, 0, None)
    movs = (None if (pairs is None) else xa_air_ra_resolve_parcopy(pairs, "r11"))
    __th_1 = (
        raise_err(("MV exact recv parcopy error: " + nth(1, movs)))
        if (pairp(movs) and al_eq(head(movs), sym("err")))
        else xa_be_x64_emit_parcopy_movs(movs, fr, st1)
    )
    __th_2 = xa_be_x64_emit_recv_exact_4plus(xa_be_x64_drop_first_n(gpr_xl, 4), xa_be_x64_drop_first_n(gpr_live, 4), 4, __th_1)
    return xa_be_x64_emit([150, 224, 0], __th_2)

# Load exact-MV results 4..7 from the thread-context mv-roots area gs:[232..256] into their live destinations.
def xa_be_x64_emit_recv_exact_4plus(xlocs, lives, idx, st):
    if ((xlocs is None) or (lives is None)):
        return st
    elif (not al_truthy(xa_be_x64_mv_off_ok_p(idx))):
        raise RuntimeError(("x64 MV recv overflow: mv-roots max 4 qwords (TC 232..263), got idx " + str(idx)))
    elif (not al_truthy(head(lives))):
        return xa_be_x64_emit_recv_exact_4plus(tail(xlocs), tail(lives), al_wrap((idx + 1)), st)
    else:
        xloc = head(xlocs)
        gs_off = al_wrap((232 + al_wrap((8 * al_wrap((idx - 4))))))
        st1 = (
            xa_be_x64_emit([70, tail(xloc), gs_off], st)
            if al_eq(head(xloc), sym("gpr"))
            else (
                lambda __th_1:
                    (lambda __th_2: xa_be_x64_store_gpr(xloc, 11, __th_2))(xa_be_x64_emit([70, 11, gs_off], __th_1))
            )(st)
        )
        return xa_be_x64_emit_recv_exact_4plus(tail(xlocs), tail(lives), al_wrap((idx + 1)), st1)

# Return true when all closure-call arguments are GPR/val (eligible for the inline direct-call fast path).
def xa_be_x64_args_all_gpr_p(args, valtbl):
    if (args is None):
        return True
    else:
        oty = xa_air_v_op_type(head(args), valtbl)
        rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(("val" if (oty is None) else oty)))
        if (al_eq(rk, sym("fp")) or al_eq(rk, sym("simd"))):
            return None
        else:
            return xa_be_x64_args_all_gpr_p(tail(args), valtbl)

# Lower call.clo / h.mv.call: inline tag-4 + arity check with direct indirect call for <=6 GPR args,
# falling back to GC-staged argv + rt_call_clo for variadic, mismatched, or multi-value calls.
def xa_be_x64_emit_call_clo(dsts, args, loc_map, vmap, fr, valtbl, data_map, st):
    op_clo = head(args)
    cargs = tail(args)
    argc = xa_list_len(cargs)
    if ((argc <= 6) and
        (xa_list_len(dsts) <= 1) and
        al_truthy(xa_be_x64_args_all_gpr_p(cargs, valtbl))):
        lslow_r = xa_be_x64_new_lbl(".Lccslw_", st)
        lslow = head(lslow_r)
        ldone_r = xa_be_x64_new_lbl(".Lccdn_", tail(lslow_r))
        ldone = head(ldone_r)
        st0 = tail(ldone_r)
        st1 = (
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
                                                                        xa_be_x64_emit([5, "ne", lslow], __th_8)
                                                                )(xa_be_x64_emit([10, 11, argc], __th_7))
                                                        )(xa_be_x64_emit([2, 11, 11, 12], __th_6))
                                                )(xa_be_x64_load_op_gpr(op_clo, 11, loc_map, vmap, fr, None, data_map, __th_5))
                                        )(xa_be_x64_emit([5, "ne", lslow], __th_4))
                                )(xa_be_x64_emit([10, 11, 4], __th_3))
                        )(xa_be_x64_emit([31, 11, 7], __th_2))
                )(xa_be_x64_load_op_gpr(op_clo, 11, loc_map, vmap, fr, None, data_map, __th_1))
        )(st0)
        clo_pair = (
            [cons("r10", loc_map.get(xa_air_ra_vmap_get(vmap, xa_air_v_op_arg1(op_clo))))]
            if al_eq(xa_air_v_op_tag(op_clo), sym("var"))
            else None
        )
        st2 = xa_be_x64_emit_fixed_args_setup(cargs, clo_pair, valtbl, loc_map, vmap, fr, data_map, st1)
        st3 = (
            st2
            if al_eq(xa_air_v_op_tag(op_clo), sym("var"))
            else xa_be_x64_load_op_gpr(op_clo, 10, loc_map, vmap, fr, None, data_map, st2)
        )
        st4 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (lambda __th_3: xa_be_x64_emit([0, ldone], __th_3))(xa_be_x64_emit([59, 11], __th_2))
                )(xa_be_x64_emit([2, 11, 10, 4], __th_1))
        )(st3)
        st5a = xa_be_x64_stage_argv_loop(cargs, 0, argc, fr, loc_map, vmap, data_map, [cons([0, lslow], nth(1, st4)), nth(0, st4), nth(2, st4)])
        st5b = (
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
                                                        xa_be_x64_emit([7, ldone], __th_6)
                                                )(xa_be_x64_scrub_stage_slots(argc, fr, __th_5))
                                        )(xa_be_x64_emit([9, "rt_call_clo"], __th_4))
                                )(xa_be_x64_emit(
                                        ([4, 2, 0] if al_num_eq(argc, 0) else [14, 2, 5, xa_be_x64_stage_argv_off(fr, argc)]),
                                        __th_3
                                    ))
                        )(xa_be_x64_emit([4, 6, argc], __th_2))
                )(xa_be_x64_load_op_gpr(op_clo, 7, loc_map, vmap, fr, None, data_map, __th_1))
        )(st5a)
        st5 = [nth(1, st5b), nth(0, st5b), nth(2, st5b)]
        return xa_be_x64_emit_recv_results(dsts, loc_map, vmap, fr, st5)
    else:
        st0 = (xa_be_x64_emit([150, 224, 0], st) if (xa_list_len(dsts) > 1) else st)
        st1 = xa_be_x64_stage_argv_loop(cargs, 0, argc, fr, loc_map, vmap, data_map, st0)
        st2 = xa_be_x64_load_op_gpr(op_clo, 7, loc_map, vmap, fr, None, data_map, st1)
        __th_1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                xa_be_x64_emit([9, "rt_call_clo"], __th_3)
                        )(xa_be_x64_emit(
                                ([4, 2, 0] if al_num_eq(argc, 0) else [14, 2, 5, xa_be_x64_stage_argv_off(fr, argc)]),
                                __th_2
                            ))
                )(xa_be_x64_emit([4, 6, argc], __th_1))
        )(st2)
        __th_2 = xa_be_x64_scrub_stage_slots(argc, fr, __th_1)
        return xa_be_x64_emit_recv_results(dsts, loc_map, vmap, fr, __th_2)

# Nursery-window half of the inline TC-window probes: `ro >=u gs:[16]` (nursery-start) and `ro >=u gs:[65488]`
# (arena-base) else jump to `lmiss`, then `cmp ro, r13` (the pinned nursery end) taking `j<last-cc> last-lbl`. Reads
# only clean TC slots and clobbers r10 and RFLAGS.
# local
def xa_be_x64_emit_nursery_win(ro, lmiss, last_cc, last_lbl, st):
    __th_1 = st
    __th_2 = xa_be_x64_emit([70, 10, 16], __th_1)
    __th_3 = xa_be_x64_emit([22, ro, 10], __th_2)
    __th_4 = xa_be_x64_emit([5, "b", lmiss], __th_3)
    __th_5 = xa_be_x64_emit([70, 10, 65488], __th_4)
    __th_6 = xa_be_x64_emit([22, ro, 10], __th_5)
    __th_7 = xa_be_x64_emit([5, "b", lmiss], __th_6)
    __th_8 = xa_be_x64_emit([22, ro, 13], __th_7)
    return xa_be_x64_emit([5, last_cc, last_lbl], __th_8)

# Thread-local old-space half of the `rt_w1d_vec_writable` probe: jumps to `lno` unless no arena is active
# (`gs:[65488] == 0`, `gs:[65496] == 0`), the sandbox mode `gs:[320]` is 0 and `gs:[40] <=u ro <u gs:[56]`, and falls
# through when `ro` is writable old space. Clobbers r10 and RFLAGS only.
# local
def xa_be_x64_emit_old_win(ro, lno, st):
    __th_1 = st
    __th_2 = xa_be_x64_emit([70, 10, 65488], __th_1)
    __th_3 = xa_be_x64_emit([28, 10, 10], __th_2)
    __th_4 = xa_be_x64_emit([5, "ne", lno], __th_3)
    __th_5 = xa_be_x64_emit([70, 10, 65496], __th_4)
    __th_6 = xa_be_x64_emit([28, 10, 10], __th_5)
    __th_7 = xa_be_x64_emit([5, "ne", lno], __th_6)
    __th_8 = xa_be_x64_emit([70, 10, 320], __th_7)
    __th_9 = xa_be_x64_emit([28, 10, 10], __th_8)
    __th_10 = xa_be_x64_emit([5, "ne", lno], __th_9)
    __th_11 = xa_be_x64_emit([70, 10, 40], __th_10)
    __th_12 = xa_be_x64_emit([22, ro, 10], __th_11)
    __th_13 = xa_be_x64_emit([5, "b", lno], __th_12)
    __th_14 = xa_be_x64_emit([70, 10, 56], __th_13)
    __th_15 = xa_be_x64_emit([22, ro, 10], __th_14)
    return xa_be_x64_emit([5, "ae", lno], __th_15)

# Lower call.rt using either GC-staged (argc, argv) for variadic runtime entries or fixed SysV setup.
# Inline x86-64 fast path for `call.rt rt_w1d_in_nursery(obj) -> i64`: tests
# `obj >=u gs:[16]` (nursery-start), `obj >=u gs:[65488]` (arena-base), and
# `obj <u r13` (pinned heap limit == nursery-end) using only clean TC slots
# (`xav-tc-clean-p`) and scratch regs r10/r11 (zero call, zero XMM/GPR spills).
# local
def xa_be_x64_emit_in_nursery(d0, op_obj, loc_map, vmap, fr, data_map, st):
    dloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(d0), loc_map, vmap, fr)
    dg = xa_be_x64_op_gpr_id(dloc)
    rd = (dg if (dg >= 0) else 11)
    lno_r = xa_be_x64_new_lbl(".Linn_", st)
    lno = head(lno_r)
    ldn_r = xa_be_x64_new_lbl(".Lind_", tail(lno_r))
    ldn = head(ldn_r)
    __th_1 = tail(ldn_r)
    __th_2 = xa_be_x64_load_op_gpr(op_obj, 11, loc_map, vmap, fr, None, data_map, __th_1)
    __th_3 = xa_be_x64_emit_nursery_win(11, lno, "ae", lno, __th_2)
    __th_4 = xa_be_x64_emit([4, rd, 1], __th_3)
    __th_5 = xa_be_x64_emit([7, ldn], __th_4)
    __th_6 = xa_be_x64_emit([0, lno], __th_5)
    __th_7 = xa_be_x64_emit([4, rd, 0], __th_6)
    __th_8 = xa_be_x64_emit([0, ldn], __th_7)
    return xa_be_x64_store_gpr(dloc, rd, __th_8)

# Inline x86-64 fast path for `call.rt rt_w1d_vec_writable(obj) -> i64`: accepts nursery
# (`obj >=u gs:[16] && obj >=u gs:[65488] && obj <u r13`) OR thread-local old space
# (`gs:[65488] == 0 && gs:[65496] == 0 && gs:[320] == 0 && gs:[40] <=u obj <u gs:[56]`).
# local
def xa_be_x64_emit_vec_writable(d0, op_obj, loc_map, vmap, fr, data_map, st):
    dloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(d0), loc_map, vmap, fr)
    dg = xa_be_x64_op_gpr_id(dloc)
    rd = (dg if (dg >= 0) else 11)
    lold_r = xa_be_x64_new_lbl(".Lvw_o_", st)
    lold = head(lold_r)
    lno_r = xa_be_x64_new_lbl(".Lvw_n_", tail(lold_r))
    lno = head(lno_r)
    ldn_r = xa_be_x64_new_lbl(".Lvw_d_", tail(lno_r))
    ldn = head(ldn_r)
    __th_1 = tail(ldn_r)
    __th_2 = xa_be_x64_load_op_gpr(op_obj, 11, loc_map, vmap, fr, None, data_map, __th_1)
    __th_3 = xa_be_x64_emit_nursery_win(11, lold, "ae", lold, __th_2)
    __th_4 = xa_be_x64_emit([4, rd, 1], __th_3)
    __th_5 = xa_be_x64_emit([7, ldn], __th_4)
    __th_6 = xa_be_x64_emit([0, lold], __th_5)
    __th_7 = xa_be_x64_emit_old_win(11, lno, __th_6)
    __th_8 = xa_be_x64_emit([4, rd, 1], __th_7)
    __th_9 = xa_be_x64_emit([7, ldn], __th_8)
    __th_10 = xa_be_x64_emit([0, lno], __th_9)
    __th_11 = xa_be_x64_emit([4, rd, 0], __th_10)
    __th_12 = xa_be_x64_emit([0, ldn], __th_11)
    return xa_be_x64_store_gpr(dloc, rd, __th_12)

# Branch-fused form of the two probes above (`vw-p`: `rt_w1d_vec_writable`, else `rt_w1d_in_nursery`) for a
# `br` on `w != 0`: jumps straight to the writable edge `wlbl` and the miss edge `nlbl` with no 0/1 result, `test` or
# `jz`. A nursery hit takes one forward `jb wlbl` over the inline old-space half (which falls through to the writable
# edge when `w-fall-p`); the in-nursery probe falls through on a hit instead. Kept inline so a frameless leaf never
# needs a cold-section frame bridge. The object address is read from its own GPR when it has one (else loaded into
# r11); only r10, r11 and RFLAGS are clobbered.
def xa_be_x64_emit_wr_probe_br(vw_p, op_obj, wlbl, nlbl, w_fall_p, loc_map, vmap, fr, data_map, st):
    g = (
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_obj), loc_map, vmap, fr))
        if al_eq(xa_air_v_op_tag(op_obj), sym("var"))
        else -1
    )
    ro = (g if ((g >= 0) and (not al_num_eq(g, 4)) and (not al_num_eq(g, 10))) else 11)
    st0 = (
        xa_be_x64_load_op_gpr(op_obj, 11, loc_map, vmap, fr, None, data_map, st)
        if al_num_eq(ro, 11)
        else st
    )
    lold_r = (xa_be_x64_new_lbl(".Lvwo_", st0) if al_truthy(vw_p) else cons(nlbl, st0))
    lold = head(lold_r)
    st1 = (
        (
            lambda __th_1:
                (
                    lambda __th_2:
                        (lambda __th_3: xa_be_x64_emit_old_win(ro, nlbl, __th_3))(xa_be_x64_emit([0, lold], __th_2))
                )(xa_be_x64_emit_nursery_win(ro, lold, "b", wlbl, __th_1))
        )(tail(lold_r))
        if al_truthy(vw_p)
        else xa_be_x64_emit_nursery_win(ro, nlbl, "ae", nlbl, tail(lold_r))
    )
    if al_truthy(w_fall_p):
        return st1
    else:
        return xa_be_x64_emit([7, wlbl], st1)

def xa_be_x64_emit_call_rt(dsts, args, loc_map, vmap, fr, valtbl, data_map, st):
    rt_name = xa_air_v_callee_name(args)
    cargs = tail(args)
    var_p = xa_be_x64_rt_variadic_p(rt_name)
    st0 = (xa_be_x64_emit([150, 224, 0], st) if (xa_list_len(dsts) > 1) else st)
    if (al_equal(rt_name, "rt_w1d_in_nursery") and
        al_num_eq(xa_list_len(cargs), 1) and
        al_num_eq(xa_list_len(dsts), 1)):
        return xa_be_x64_emit_in_nursery(head(dsts), head(cargs), loc_map, vmap, fr, data_map, st0)
    elif (al_equal(rt_name, "rt_w1d_vec_writable") and
        al_num_eq(xa_list_len(cargs), 1) and
        al_num_eq(xa_list_len(dsts), 1)):
        return xa_be_x64_emit_vec_writable(head(dsts), head(cargs), loc_map, vmap, fr, data_map, st0)
    elif al_truthy(var_p):
        argc = xa_list_len(cargs)
        st1 = xa_be_x64_stage_argv_loop(cargs, 0, argc, fr, loc_map, vmap, data_map, st0)
        __th_1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                xa_be_x64_emit([9, rt_name], __th_3)
                        )(xa_be_x64_emit(
                                ([4, 6, 0] if al_num_eq(argc, 0) else [14, 6, 5, xa_be_x64_stage_argv_off(fr, argc)]),
                                __th_2
                            ))
                )(xa_be_x64_emit([4, 7, argc], __th_1))
        )(st1)
        __th_2 = xa_be_x64_scrub_stage_slots(argc, fr, __th_1)
        return xa_be_x64_emit_recv_results(dsts, loc_map, vmap, fr, __th_2)
    else:
        st1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_be_x64_emit([9, rt_name], __th_2)
                )(xa_be_x64_emit_fixed_args_setup(cargs, None, valtbl, loc_map, vmap, fr, data_map, __th_1))
        )(st0)
        return xa_be_x64_emit_recv_results(dsts, loc_map, vmap, fr, st1)

# Count GPR and FP arguments for C-ABI call.ext / call.ext.raw, returning (cons ngpr nfp).
def xa_be_x64_count_c_args(cargs, valtbl, ng, nf):
    if (cargs is None):
        return cons(ng, nf)
    else:
        oty = xa_air_v_op_type(head(cargs), valtbl)
        rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(("i64" if (oty is None) else oty)))
        if al_eq(rk, sym("fp")):
            return xa_be_x64_count_c_args(tail(cargs), valtbl, ng, al_wrap((nf + 1)))
        else:
            return xa_be_x64_count_c_args(tail(cargs), valtbl, al_wrap((ng + 1)), nf)

# Store the single raw C-ABI return value (rax or xmm0) into optional destination without touching gs:.
def xa_be_x64_emit_recv_c_ret(dsts, loc_map, vmap, fr, st):
    if (dsts is None):
        return st
    else:
        d0 = head(dsts)
        dty = xa_air_v_dst_type(d0)
        xloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(d0), loc_map, vmap, fr)
        if (al_equal(dty, "f64") or al_equal(dty, "f32")):
            return xa_be_x64_store_xmm(xloc, 0, fr, st)
        else:
            return xa_be_x64_store_gpr(xloc, 0, st)

# Classify outbound C-ABI arguments for x86-64 (SysV or Win64) into (idx class slot size) records.
def xa_be_x64_classify_c_args_loop(cargs, valtbl, win64_p, idx, gi, fi, so, acc):
    if (cargs is None):
        return cons(reverse(acc), [gi, fi, so])
    else:
        op = head(cargs)
        oty = xa_air_v_op_type(op, valtbl)
        rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(("i64" if (oty is None) else oty)))
        is_fp = al_eq(rk, sym("fp"))
        if al_truthy(win64_p):
            if (idx < 4):
                return xa_be_x64_classify_c_args_loop(tail(cargs), valtbl, True, al_wrap((idx + 1)), (gi if al_truthy(is_fp) else al_wrap((gi + 1))), (al_wrap((fi + 1)) if al_truthy(is_fp) else fi), so, cons([idx, ("fpr" if al_truthy(is_fp) else "gpr"), idx, 8, op, is_fp], acc))
            else:
                return xa_be_x64_classify_c_args_loop(tail(cargs), valtbl, True, al_wrap((idx + 1)), gi, fi, al_wrap((so + 8)), cons([idx, "stack", so, 8, op, is_fp], acc))
        elif al_truthy(is_fp):
            if (fi < 8):
                return xa_be_x64_classify_c_args_loop(tail(cargs), valtbl, None, al_wrap((idx + 1)), gi, al_wrap((fi + 1)), so, cons([idx, "fpr", fi, 8, op, True], acc))
            else:
                return xa_be_x64_classify_c_args_loop(tail(cargs), valtbl, None, al_wrap((idx + 1)), gi, fi, al_wrap((so + 8)), cons([idx, "stack", so, 8, op, True], acc))
        elif (gi < 6):
            return xa_be_x64_classify_c_args_loop(tail(cargs), valtbl, None, al_wrap((idx + 1)), al_wrap((gi + 1)), fi, so, cons([idx, "gpr", gi, 8, op, None], acc))
        else:
            return xa_be_x64_classify_c_args_loop(tail(cargs), valtbl, None, al_wrap((idx + 1)), gi, fi, al_wrap((so + 8)), cons([idx, "stack", so, 8, op, None], acc))

# Map x86-64 C-ABI GPR slot index to register name for SysV (rdi..r9) or Win64 (rcx,rdx,r8,r9).
def xa_be_x64_c_gpr_name(slot, win64_p):
    if al_truthy(win64_p):
        __xar_case_k = slot
        if al_equal(__xar_case_k, 0):
            return "rcx"
        elif al_equal(__xar_case_k, 1):
            return "rdx"
        elif al_equal(__xar_case_k, 2):
            return "r8"
        else:
            return "r9"
    else:
        __xar_case_k = slot
        if al_equal(__xar_case_k, 0):
            return "rdi"
        elif al_equal(__xar_case_k, 1):
            return "rsi"
        elif al_equal(__xar_case_k, 2):
            return "rdx"
        elif al_equal(__xar_case_k, 3):
            return "rcx"
        elif al_equal(__xar_case_k, 4):
            return "r8"
        else:
            return "r9"

# Map Win64 GPR slot index 0..3 to hardware register number (rcx=1, rdx=2, r8=8, r9=9).
def xa_be_x64_win64_gpr_id(slot):
    __xar_case_k = slot
    if al_equal(__xar_case_k, 0):
        return 1
    elif al_equal(__xar_case_k, 1):
        return 2
    elif al_equal(__xar_case_k, 2):
        return 8
    else:
        return 9

# Map FPR slot index 0..7 to XMM register name ("xmm0".."xmm7").
def xa_be_x64_c_fpr_name(slot):
    __xar_case_k = slot
    if al_equal(__xar_case_k, 0):
        return "xmm0"
    elif al_equal(__xar_case_k, 1):
        return "xmm1"
    elif al_equal(__xar_case_k, 2):
        return "xmm2"
    elif al_equal(__xar_case_k, 3):
        return "xmm3"
    elif al_equal(__xar_case_k, 4):
        return "xmm4"
    elif al_equal(__xar_case_k, 5):
        return "xmm5"
    elif al_equal(__xar_case_k, 6):
        return "xmm6"
    else:
        return "xmm7"

# Store all stack-classified C-ABI arguments into [rsp + shadow-bytes + stack-off] before reg parcopy.
def xa_be_x64_store_c_stack_args(items, shadow_bytes, loc_map, vmap, fr, data_map, st):
    if (items is None):
        return st
    else:
        it = head(items)
        cls = nth(1, it)
        slot = nth(2, it)
        op = nth(4, it)
        is_fp = nth(5, it)
        if (not al_equal(cls, "stack")):
            return xa_be_x64_store_c_stack_args(tail(items), shadow_bytes, loc_map, vmap, fr, data_map, st)
        else:
            dst_off = al_wrap((shadow_bytes + slot))
            st2 = (
                (
                    (
                        lambda xloc:
                            (
                                xa_be_x64_emit([96, 4, dst_off, tail(xloc)], st)
                                if (pairp(xloc) and al_eq(head(xloc), sym("xmm")))
                                else (lambda s1: xa_be_x64_emit([3, 4, dst_off, 11], s1))(xa_be_x64_emit([2, 11, 5, tail(xloc)], st))
                            )
                    )(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr))
                    if al_eq(xa_air_v_op_tag(op), sym("var"))
                    else (
                        lambda s1:
                            xa_be_x64_emit([3, 4, dst_off, 11], s1)
                    )(xa_be_x64_load_op_gpr(op, 11, loc_map, vmap, fr, None, data_map, st))
                )
                if al_truthy(is_fp)
                else (
                    lambda s1:
                        xa_be_x64_emit([3, 4, dst_off, 11], s1)
                )(xa_be_x64_load_op_gpr(op, 11, loc_map, vmap, fr, None, data_map, st))
            )
            return xa_be_x64_store_c_stack_args(tail(items), shadow_bytes, loc_map, vmap, fr, data_map, st2)

# Split register-classified C-ABI args into parallel-copy pairs and immediate loads.
def xa_be_x64_split_c_reg_args(items, win64_p, vmap, loc_map, reg_pairs, imm_regs):
    if (items is None):
        return cons(reverse(reg_pairs), reverse(imm_regs))
    else:
        it = head(items)
        cls = nth(1, it)
        slot = nth(2, it)
        op = nth(4, it)
        if al_equal(cls, "stack"):
            return xa_be_x64_split_c_reg_args(tail(items), win64_p, vmap, loc_map, reg_pairs, imm_regs)
        else:
            dname = (xa_be_x64_c_fpr_name(slot) if al_equal(cls, "fpr") else xa_be_x64_c_gpr_name(slot, win64_p))
            if al_eq(xa_air_v_op_tag(op), sym("var")):
                src_loc = loc_map.get(xa_air_ra_vmap_get(vmap, xa_air_v_op_arg1(op)))
                return xa_be_x64_split_c_reg_args(tail(items), win64_p, vmap, loc_map, cons(cons(dname, src_loc), reg_pairs), imm_regs)
            else:
                return xa_be_x64_split_c_reg_args(tail(items), win64_p, vmap, loc_map, reg_pairs, cons(cons(dname, op), imm_regs))

# Duplicate Win64 variadic float arguments in slots 0..3 into their matching GPR (rcx/rdx/r8/r9).
def xa_be_x64_win64_dup_var_floats(items, nfixed, st):
    if (items is None):
        return st
    else:
        it = head(items)
        idx = nth(0, it)
        cls = nth(1, it)
        slot = nth(2, it)
        if ((nfixed > 0) and (idx >= nfixed) and al_equal(cls, "fpr") and (slot < 4)):
            return xa_be_x64_win64_dup_var_floats(tail(items), nfixed, xa_be_x64_emit([80, xa_be_x64_win64_gpr_id(slot), slot], st))
        else:
            return xa_be_x64_win64_dup_var_floats(tail(items), nfixed, st)

# Emit register C-ABI argument setup (parcopy + immediates + Win64 variadic float duplication).
def xa_be_x64_emit_c_reg_args(items, win64_p, nfixed, loc_map, vmap, fr, data_map, st):
    sp = xa_be_x64_split_c_reg_args(items, win64_p, vmap, loc_map, None, None)
    reg_pairs = head(sp)
    imm_regs = tail(sp)
    movs = (None if (reg_pairs is None) else xa_be_x64_resolve_parcopy_fr(reg_pairs, fr))
    if (pairp(movs) and al_eq(head(movs), sym("err"))):
        raise RuntimeError(("C-ABI call parcopy error: " + nth(1, movs)))
    else:
        __th_1 = st
        __th_2 = xa_be_x64_emit_parcopy_movs(movs, fr, __th_1)
        __th_3 = xa_be_x64_load_imm_call_args(imm_regs, loc_map, vmap, fr, data_map, __th_2)
        return xa_be_x64_win64_dup_var_floats(items, nfixed, __th_3)

# Lower call.ext.raw for target descriptor td (SysV 0..16 args or Win64 0..16 args with 32B shadow space).
def xa_be_x64_emit_call_ext_raw_td(dsts, args, loc_map, vmap, fr, valtbl, data_map, td, st):
    c_name = xa_air_v_callee_name(args)
    nfixed = xa_air_v_op_arg1(nth(1, args))
    cargs = tail(tail(args))
    win64_p = (xa_tgt_win64_abi_p(td) if (not (td is None)) else None)
    cls_r = xa_be_x64_classify_c_args_loop(cargs, valtbl, win64_p, 0, 0, 0, 0, None)
    items = head(cls_r)
    meta = tail(cls_r)
    ng = nth(0, meta)
    nf = nth(1, meta)
    spill_bytes = nth(2, meta)
    if (xa_list_len(cargs) > 16):
        raise RuntimeError(("x64 call.ext.raw exceeds 16-parameter FFI v2 limit: " + c_name))
    elif ((not al_truthy(win64_p)) and al_num_eq(spill_bytes, 0)):
        st1 = xa_be_x64_emit_fixed_args_setup(cargs, None, valtbl, loc_map, vmap, fr, data_map, st)
        __th_1 = (xa_be_x64_emit([4, 0, nf], st1) if (nfixed > 0) else st1)
        __th_2 = xa_be_x64_emit([9, c_name], __th_1)
        return xa_be_x64_emit_recv_c_ret(dsts, loc_map, vmap, fr, __th_2)
    else:
        shadow_bytes = (32 if al_truthy(win64_p) else 0)
        raw_tot = al_wrap((shadow_bytes + spill_bytes))
        tot = (raw_tot if al_num_eq((raw_tot & 15), 0) else al_wrap((raw_tot + 8)))
        st1 = (xa_be_x64_emit([12, 4, tot], st) if (tot > 0) else st)
        st2 = xa_be_x64_store_c_stack_args(items, shadow_bytes, loc_map, vmap, fr, data_map, st1)
        st3 = xa_be_x64_emit_c_reg_args(items, win64_p, nfixed, loc_map, vmap, fr, data_map, st2)
        st4 = (xa_be_x64_emit([4, 0, nf], st3) if ((not al_truthy(win64_p)) and (nfixed > 0)) else st3)
        st5 = xa_be_x64_emit([9, c_name], st4)
        st6 = (xa_be_x64_emit([11, 4, tot], st5) if (tot > 0) else st5)
        return xa_be_x64_emit_recv_c_ret(dsts, loc_map, vmap, fr, st6)

# Lower call.ext.raw: pure SysV C-ABI call with zero gs:, hp/hl, or TC[70056] access.
def xa_be_x64_emit_call_ext_raw(dsts, args, loc_map, vmap, fr, valtbl, data_map, st):
    return xa_be_x64_emit_call_ext_raw_td(dsts, args, loc_map, vmap, fr, valtbl, data_map, None, st)

# Lower call.ext for target descriptor td: combined 16B frame (shadow + stack args + FP-segment node),
# bypassing gs: save/restore under tc-r15 (Win64 and Android x86-64).
def xa_be_x64_emit_call_ext_td(dsts, args, loc_map, vmap, fr, valtbl, data_map, td, st):
    c_name = xa_air_v_callee_name(args)
    nfixed = xa_air_v_op_arg1(nth(1, args))
    cargs = tail(tail(args))
    win64_p = (xa_tgt_win64_abi_p(td) if (not (td is None)) else None)
    tc_r15_p = (xa_tgt_tc_r15_p(td) if (not (td is None)) else None)
    cls_r = xa_be_x64_classify_c_args_loop(cargs, valtbl, win64_p, 0, 0, 0, 0, None)
    items = head(cls_r)
    meta = tail(cls_r)
    nf = nth(1, meta)
    spill_bytes = nth(2, meta)
    cmod = nth(2, st)
    lib_p = (xa_cmod_lib_mode_p(cmod) if (not (cmod is None)) else None)
    swap_gs_p = (al_bool((not al_truthy(tc_r15_p))) if al_truthy(lib_p) else None)
    if (xa_list_len(cargs) > 16):
        raise RuntimeError(("x64 call.ext exceeds 16-parameter FFI v2 limit: " + c_name))
    elif ((not al_truthy(win64_p)) and (not al_truthy(tc_r15_p)) and al_num_eq(spill_bytes, 0)):
        return xa_be_x64_emit_call_ext(dsts, args, loc_map, vmap, fr, valtbl, data_map, st)
    else:
        shadow_bytes = (32 if al_truthy(win64_p) else 0)
        fp_off = al_wrap((shadow_bytes + spill_bytes))
        fp_seg_bytes = (32 if al_truthy(swap_gs_p) else 16)
        raw_tot = al_wrap((fp_off + fp_seg_bytes))
        tot = (raw_tot if al_num_eq((raw_tot & 15), 0) else al_wrap((raw_tot + 8)))
        st1 = xa_be_x64_emit([12, 4, tot], st)
        st2 = xa_be_x64_store_c_stack_args(items, shadow_bytes, loc_map, vmap, fr, data_map, st1)
        st3 = xa_be_x64_emit_c_reg_args(items, win64_p, nfixed, loc_map, vmap, fr, data_map, st2)
        if al_truthy(swap_gs_p):
            lpre_r = xa_be_x64_new_lbl(".Lext_prctl_pre_", st3)
            lpre = head(lpre_r)
            lcall_r = xa_be_x64_new_lbl(".Lext_call_", tail(lpre_r))
            lcall = head(lcall_r)
            lpost_r = xa_be_x64_new_lbl(".Lext_prctl_post_", tail(lcall_r))
            lpost = head(lpost_r)
            ldone_r = xa_be_x64_new_lbl(".Lext_done_", tail(lpost_r))
            ldone = head(ldone_r)
            st4 = (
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
                                                                                                                            (
                                                                                                                                lambda __th_15:
                                                                                                                                    (
                                                                                                                                        lambda __th_16:
                                                                                                                                            (
                                                                                                                                                lambda __th_17:
                                                                                                                                                    (
                                                                                                                                                        lambda __th_18:
                                                                                                                                                            (
                                                                                                                                                                lambda __th_19:
                                                                                                                                                                    (
                                                                                                                                                                        lambda __th_20:
                                                                                                                                                                            (
                                                                                                                                                                                lambda __th_21:
                                                                                                                                                                                    (
                                                                                                                                                                                        lambda __th_22:
                                                                                                                                                                                            (
                                                                                                                                                                                                lambda __th_23:
                                                                                                                                                                                                    (
                                                                                                                                                                                                        lambda __th_24:
                                                                                                                                                                                                            (
                                                                                                                                                                                                                lambda __th_25:
                                                                                                                                                                                                                    (
                                                                                                                                                                                                                        lambda __th_26:
                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                lambda __th_27:
                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                        lambda __th_28:
                                                                                                                                                                                                                                            (lambda __th_29: xa_be_x64_emit([0, lcall], __th_29))(xa_be_x64_emit([19, 7], __th_28))
                                                                                                                                                                                                                                    )(xa_be_x64_emit([19, 6], __th_27))
                                                                                                                                                                                                                            )(xa_be_x64_emit([19, 1], __th_26))
                                                                                                                                                                                                                    )(xa_be_x64_emit([19, 2], __th_25))
                                                                                                                                                                                                            )(xa_be_x64_emit([53], __th_24))
                                                                                                                                                                                                    )(xa_be_x64_emit([1, 6, 10], __th_23))
                                                                                                                                                                                            )(xa_be_x64_emit([4, 7, 4097], __th_22))
                                                                                                                                                                                    )(xa_be_x64_emit([4, 0, 158], __th_21))
                                                                                                                                                                            )(xa_be_x64_emit([18, 2], __th_20))
                                                                                                                                                                    )(xa_be_x64_emit([18, 1], __th_19))
                                                                                                                                                            )(xa_be_x64_emit([18, 6], __th_18))
                                                                                                                                                    )(xa_be_x64_emit([18, 7], __th_17))
                                                                                                                                            )(xa_be_x64_emit([0, lpre], __th_16))
                                                                                                                                    )(xa_be_x64_emit([7, lcall], __th_15))
                                                                                                                            )(xa_be_x64_emit([178, 10], __th_14))
                                                                                                                    )(xa_be_x64_emit([5, "e", lpre], __th_13))
                                                                                                            )(xa_be_x64_emit([10, 11, 0], __th_12))
                                                                                                    )(xa_be_x64_emit([16, 11, "rt_has_fsgsbase"], __th_11))
                                                                                            )(xa_be_x64_emit([70, 10, 70032], __th_10))
                                                                                    )(xa_be_x64_emit([3, 4, al_wrap((fp_off + 16)), 11], __th_9))
                                                                            )(xa_be_x64_emit([70, 11, 0], __th_8))
                                                                    )(xa_be_x64_emit([71, 70024, 13], __th_7))
                                                            )(xa_be_x64_emit([71, 70016, 12], __th_6))
                                                    )(xa_be_x64_emit([71, 70056, 11], __th_5))
                                            )(xa_be_x64_emit([14, 11, 4, fp_off], __th_4))
                                    )(xa_be_x64_emit([3, 4, al_wrap((fp_off + 8)), 5], __th_3))
                            )(xa_be_x64_emit([3, 4, fp_off, 11], __th_2))
                    )(xa_be_x64_emit([70, 11, 70056], __th_1))
            )(tail(ldone_r))
            st5 = (xa_be_x64_emit([4, 0, nf], st4) if (nfixed > 0) else st4)
            st6 = (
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
                                                                                                                            (
                                                                                                                                lambda __th_15:
                                                                                                                                    (
                                                                                                                                        lambda __th_16:
                                                                                                                                            (
                                                                                                                                                lambda __th_17:
                                                                                                                                                    (
                                                                                                                                                        lambda __th_18:
                                                                                                                                                            (
                                                                                                                                                                lambda __th_19:
                                                                                                                                                                    (
                                                                                                                                                                        lambda __th_20:
                                                                                                                                                                            xa_be_x64_emit([11, 4, tot], __th_20)
                                                                                                                                                                    )(xa_be_x64_emit([71, 70056, 11], __th_19))
                                                                                                                                                            )(xa_be_x64_emit([2, 11, 4, fp_off], __th_18))
                                                                                                                                                    )(xa_be_x64_emit([70, 13, 70024], __th_17))
                                                                                                                                            )(xa_be_x64_emit([70, 12, 70016], __th_16))
                                                                                                                                    )(xa_be_x64_emit([0, ldone], __th_15))
                                                                                                                            )(xa_be_x64_emit([2, 0, 4, al_wrap((fp_off + 24))], __th_14))
                                                                                                                    )(xa_be_x64_emit([53], __th_13))
                                                                                                            )(xa_be_x64_emit([1, 6, 10], __th_12))
                                                                                                    )(xa_be_x64_emit([4, 7, 4097], __th_11))
                                                                                            )(xa_be_x64_emit([4, 0, 158], __th_10))
                                                                                    )(xa_be_x64_emit([3, 4, al_wrap((fp_off + 24)), 0], __th_9))
                                                                            )(xa_be_x64_emit([0, lpost], __th_8))
                                                                    )(xa_be_x64_emit([7, ldone], __th_7))
                                                            )(xa_be_x64_emit([178, 10], __th_6))
                                                    )(xa_be_x64_emit([5, "e", lpost], __th_5))
                                            )(xa_be_x64_emit([10, 11, 0], __th_4))
                                    )(xa_be_x64_emit([16, 11, "rt_has_fsgsbase"], __th_3))
                            )(xa_be_x64_emit([2, 10, 4, al_wrap((fp_off + 16))], __th_2))
                    )(xa_be_x64_emit([9, c_name], __th_1))
            )(st5)
            return xa_be_x64_emit_recv_c_ret(dsts, loc_map, vmap, fr, st6)
        else:
            st4 = (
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
                                                                    xa_be_x64_emit([71, 70024, 13], __th_7)
                                                            )(xa_be_x64_emit([71, 70016, 12], __th_6))
                                                    )(xa_be_x64_emit([71, 70056, 11], __th_5))
                                            )(xa_be_x64_emit([14, 11, 4, fp_off], __th_4))
                                    )(xa_be_x64_emit([3, 4, al_wrap((fp_off + 8)), 5], __th_3))
                            )(xa_be_x64_emit([3, 4, fp_off, 11], __th_2))
                    )(xa_be_x64_emit([70, 11, 70056], __th_1))
            )(st3)
            st5 = (xa_be_x64_emit([4, 0, nf], st4) if ((not al_truthy(win64_p)) and (nfixed > 0)) else st4)
            st6 = (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (
                                        lambda __th_4:
                                            (
                                                lambda __th_5:
                                                    (lambda __th_6: xa_be_x64_emit([11, 4, tot], __th_6))(xa_be_x64_emit([71, 70056, 11], __th_5))
                                            )(xa_be_x64_emit([2, 11, 4, fp_off], __th_4))
                                    )(xa_be_x64_emit([70, 13, 70024], __th_3))
                            )(xa_be_x64_emit([70, 12, 70016], __th_2))
                    )(xa_be_x64_emit([9, c_name], __th_1))
            )(st5)
            return xa_be_x64_emit_recv_c_ret(dsts, loc_map, vmap, fr, st6)

# Lower call.ext: flush hp/hl, chain FP-segment node on stack into TC[70056], swap host gs: in --lib mode,
# call external C symbol with SysV 16B alignment, then restore gs:, hp/hl, and TC[70056].
def xa_be_x64_emit_call_ext(dsts, args, loc_map, vmap, fr, valtbl, data_map, st):
    c_name = xa_air_v_callee_name(args)
    nfixed = xa_air_v_op_arg1(nth(1, args))
    cargs = tail(tail(args))
    cnts = xa_be_x64_count_c_args(cargs, valtbl, 0, 0)
    ng = head(cnts)
    nf = tail(cnts)
    cmod = nth(2, st)
    lib_p = (xa_cmod_lib_mode_p(cmod) if (not (cmod is None)) else None)
    if ((ng > 6) or (nf > 8)):
        raise RuntimeError(("x64 call.ext exceeds v1 register-only C-ABI limit (max 6 GPR, 8 FPR): " + c_name))
    else:
        st1 = xa_be_x64_emit_fixed_args_setup(cargs, None, valtbl, loc_map, vmap, fr, data_map, st)
        if al_truthy(lib_p):
            lpre_r = xa_be_x64_new_lbl(".Lext_prctl_pre_", st1)
            lpre = head(lpre_r)
            lcall_r = xa_be_x64_new_lbl(".Lext_call_", tail(lpre_r))
            lcall = head(lcall_r)
            lpost_r = xa_be_x64_new_lbl(".Lext_prctl_post_", tail(lcall_r))
            lpost = head(lpost_r)
            ldone_r = xa_be_x64_new_lbl(".Lext_done_", tail(lpost_r))
            ldone = head(ldone_r)
            st2 = (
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
                                                                                                                            (
                                                                                                                                lambda __th_15:
                                                                                                                                    (
                                                                                                                                        lambda __th_16:
                                                                                                                                            (
                                                                                                                                                lambda __th_17:
                                                                                                                                                    (
                                                                                                                                                        lambda __th_18:
                                                                                                                                                            (
                                                                                                                                                                lambda __th_19:
                                                                                                                                                                    (
                                                                                                                                                                        lambda __th_20:
                                                                                                                                                                            (
                                                                                                                                                                                lambda __th_21:
                                                                                                                                                                                    (
                                                                                                                                                                                        lambda __th_22:
                                                                                                                                                                                            (
                                                                                                                                                                                                lambda __th_23:
                                                                                                                                                                                                    (
                                                                                                                                                                                                        lambda __th_24:
                                                                                                                                                                                                            (
                                                                                                                                                                                                                lambda __th_25:
                                                                                                                                                                                                                    (
                                                                                                                                                                                                                        lambda __th_26:
                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                lambda __th_27:
                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                        lambda __th_28:
                                                                                                                                                                                                                                            (lambda __th_29: xa_be_x64_emit([0, lcall], __th_29))(xa_be_x64_emit([19, 7], __th_28))
                                                                                                                                                                                                                                    )(xa_be_x64_emit([19, 6], __th_27))
                                                                                                                                                                                                                            )(xa_be_x64_emit([19, 1], __th_26))
                                                                                                                                                                                                                    )(xa_be_x64_emit([19, 2], __th_25))
                                                                                                                                                                                                            )(xa_be_x64_emit([53], __th_24))
                                                                                                                                                                                                    )(xa_be_x64_emit([1, 6, 10], __th_23))
                                                                                                                                                                                            )(xa_be_x64_emit([4, 7, 4097], __th_22))
                                                                                                                                                                                    )(xa_be_x64_emit([4, 0, 158], __th_21))
                                                                                                                                                                            )(xa_be_x64_emit([18, 2], __th_20))
                                                                                                                                                                    )(xa_be_x64_emit([18, 1], __th_19))
                                                                                                                                                            )(xa_be_x64_emit([18, 6], __th_18))
                                                                                                                                                    )(xa_be_x64_emit([18, 7], __th_17))
                                                                                                                                            )(xa_be_x64_emit([0, lpre], __th_16))
                                                                                                                                    )(xa_be_x64_emit([7, lcall], __th_15))
                                                                                                                            )(xa_be_x64_emit([178, 10], __th_14))
                                                                                                                    )(xa_be_x64_emit([5, "e", lpre], __th_13))
                                                                                                            )(xa_be_x64_emit([10, 11, 0], __th_12))
                                                                                                    )(xa_be_x64_emit([16, 11, "rt_has_fsgsbase"], __th_11))
                                                                                            )(xa_be_x64_emit([70, 10, 70032], __th_10))
                                                                                    )(xa_be_x64_emit([3, 4, 16, 11], __th_9))
                                                                            )(xa_be_x64_emit([70, 11, 0], __th_8))
                                                                    )(xa_be_x64_emit([71, 70024, 13], __th_7))
                                                            )(xa_be_x64_emit([71, 70016, 12], __th_6))
                                                    )(xa_be_x64_emit([71, 70056, 4], __th_5))
                                            )(xa_be_x64_emit([3, 4, 8, 5], __th_4))
                                    )(xa_be_x64_emit([3, 4, 0, 11], __th_3))
                            )(xa_be_x64_emit([70, 11, 70056], __th_2))
                    )(xa_be_x64_emit([12, 4, 32], __th_1))
            )(tail(ldone_r))
            st3 = (xa_be_x64_emit([4, 0, nf], st2) if (nfixed > 0) else st2)
            st4 = (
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
                                                                                                                            (
                                                                                                                                lambda __th_15:
                                                                                                                                    (
                                                                                                                                        lambda __th_16:
                                                                                                                                            (
                                                                                                                                                lambda __th_17:
                                                                                                                                                    (
                                                                                                                                                        lambda __th_18:
                                                                                                                                                            (
                                                                                                                                                                lambda __th_19:
                                                                                                                                                                    (lambda __th_20: xa_be_x64_emit([11, 4, 32], __th_20))(xa_be_x64_emit([71, 70056, 11], __th_19))
                                                                                                                                                            )(xa_be_x64_emit([2, 11, 4, 0], __th_18))
                                                                                                                                                    )(xa_be_x64_emit([70, 13, 70024], __th_17))
                                                                                                                                            )(xa_be_x64_emit([70, 12, 70016], __th_16))
                                                                                                                                    )(xa_be_x64_emit([0, ldone], __th_15))
                                                                                                                            )(xa_be_x64_emit([2, 0, 4, 24], __th_14))
                                                                                                                    )(xa_be_x64_emit([53], __th_13))
                                                                                                            )(xa_be_x64_emit([1, 6, 10], __th_12))
                                                                                                    )(xa_be_x64_emit([4, 7, 4097], __th_11))
                                                                                            )(xa_be_x64_emit([4, 0, 158], __th_10))
                                                                                    )(xa_be_x64_emit([3, 4, 24, 0], __th_9))
                                                                            )(xa_be_x64_emit([0, lpost], __th_8))
                                                                    )(xa_be_x64_emit([7, ldone], __th_7))
                                                            )(xa_be_x64_emit([178, 10], __th_6))
                                                    )(xa_be_x64_emit([5, "e", lpost], __th_5))
                                            )(xa_be_x64_emit([10, 11, 0], __th_4))
                                    )(xa_be_x64_emit([16, 11, "rt_has_fsgsbase"], __th_3))
                            )(xa_be_x64_emit([2, 10, 4, 16], __th_2))
                    )(xa_be_x64_emit([9, c_name], __th_1))
            )(st3)
            return xa_be_x64_emit_recv_c_ret(dsts, loc_map, vmap, fr, st4)
        else:
            st2 = (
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
                                                                    xa_be_x64_emit([71, 70024, 13], __th_7)
                                                            )(xa_be_x64_emit([71, 70016, 12], __th_6))
                                                    )(xa_be_x64_emit([71, 70056, 4], __th_5))
                                            )(xa_be_x64_emit([3, 4, 8, 5], __th_4))
                                    )(xa_be_x64_emit([3, 4, 0, 11], __th_3))
                            )(xa_be_x64_emit([70, 11, 70056], __th_2))
                    )(xa_be_x64_emit([12, 4, 16], __th_1))
            )(st1)
            st3 = (xa_be_x64_emit([4, 0, nf], st2) if (nfixed > 0) else st2)
            st4 = (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (
                                        lambda __th_4:
                                            (
                                                lambda __th_5:
                                                    (lambda __th_6: xa_be_x64_emit([11, 4, 16], __th_6))(xa_be_x64_emit([71, 70056, 11], __th_5))
                                            )(xa_be_x64_emit([2, 11, 4, 0], __th_4))
                                    )(xa_be_x64_emit([70, 13, 70024], __th_3))
                            )(xa_be_x64_emit([70, 12, 70016], __th_2))
                    )(xa_be_x64_emit([9, c_name], __th_1))
            )(st3)
            return xa_be_x64_emit_recv_c_ret(dsts, loc_map, vmap, fr, st4)

# `l.fmin` / `l.fmax` (exact `(a < b) ? a : b` / `(a > b) ? a : b`, the branchless f64 select the AIR-L pass
# xa-air-opt-l-fminmax-fn fuses) as scalar `minsd` / `maxsd` (MIR 184 / 185) with `a` in the destination: SSE2
# returns the second operand on NaN and on equal (signed-zero) operands, which is that select bit-for-bit. Not
# commutative, so a `b` living in the destination register goes through a temp (xa-be-x64-emit-xmm-binop-ex).
def xa_be_x64_emit_fminmax(opstr, d0_xloc, args, loc_map, vmap, fr, data_map, st):
    return xa_be_x64_emit_xmm_binop_ex(
        (184 if al_equal(opstr, "l.fmin") else 185),
        d0_xloc,
        nth(0, args),
        nth(1, args),
        loc_map,
        vmap,
        fr,
        data_map,
        st,
        "f64",
        None,
        None
    )

