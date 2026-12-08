// [Alien pure view (rust) | 56 fns, 0 structs | 0 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T> AlienTruthy for [T] { fn is_alien_truthy(&self) -> bool { true } }
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_vec_ref<T: Clone>(v: impl AsRef<[T]>, i: i64) -> T { let s = v.as_ref(); let k = if i < 0 { (s.len() as i64) + i } else { i }; s[k as usize].clone() }
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Encode an f64 bit pattern as the 8-bit VFP immediate of `fmov Dd, #imm`, or return -1 when it is not representable
/// (the low 48 bits must be zero and the exponent must be `!b:bbbbbbbb:cd`).
pub fn xa_be_a64_fmov_imm8(bits: Val) -> Val {
    let cs = xa_be_a64_u64_chunks(bits);
    let w3 = nth(3, cs);
    if (!((nth(0, cs) == 0) && (nth(1, cs) == 0) && (nth(2, cs) == 0))) {
        -1
    } else {
        let b = ((w3 >> 13) & 1);
        let mid = ((w3 >> 6) & 255);
        let nb = ((w3 >> 14) & 1);
        if ((mid == (if (b == 1) { 255 } else { 0 })) && (nb == al_wrap((1 - b)))) {
            (al_wrap(((w3 >> 15) << 7)) | (al_wrap((b << 6)) | (al_wrap((((w3 >> 4) & 3) << 4)) | (w3 & 15))))
        } else {
            -1
        }
    }
}

/// Decode the raw IEEE-754 bit pattern of an `imm-f` AIR operand payload (special names, `#x` hex, or decimal).
pub fn xa_be_a64_imm_f_bits(a1: Val) -> Val {
    let spbits = xa_be_a64_float_special_bits(a1);
    if (!spbits.is_none()) {
        spbits
    } else if al_truthy(&(xa_air_hex_imm_p(a1))) {
        xa_be_a64_parse_hex_i64(a1)
    } else {
        xa_be_a64_f64_to_bits(f64(a1))
    }
}

/// Scan reversed cmod data list `xs` (up to `lim` items) for an immutable 8B `xba_dfk_` pool entry matching `bits`.
// local
fn xa_be_a64_find_f64_pool_lbl(xs: Val, bits: Val, lim: Val) -> Val {
    if (xs.is_none() || (lim <= 0)) {
        None
    } else {
        let d0 = head(xs);
        let r1 = tail(xs);
        if (pairp(d0) &&
            al_eq(head(d0), 46) &&
            (head(tail(d0)) == bits) &&
            pairp(r1) &&
            pairp(head(r1)) &&
            al_eq(head(head(r1)), 0) &&
            stringp(head(tail(head(r1)))) &&
            al_truthy(&({
                let p = string_find(head(tail(head(r1))), "xba_dfk_", 0);
                (numberp(p) && (p >= 0))
            })) &&
            pairp(tail(r1)) &&
            (head(tail(r1)) == vec![50])) {
            head(tail(head(r1)))
        } else {
            xa_be_a64_find_f64_pool_lbl(r1, bits, al_wrap((lim - 1)))
        }
    }
}

/// Materialize f64 bits into FPR `freg` with the shortest sequence: `movi` for +0.0, one `fmov #imm8`, a deduplicated
/// data-pool `adrp`+`add`+`ldr d` through GPR `tmp` when move-wide needs >= 3 insns, else move-wide + `fmov`.
pub fn xa_be_a64_emit_f64_bits_fpr(bits: Val, freg: Val, tmp: Val, st: Val) -> Val {
    let imm8 = xa_be_a64_fmov_imm8(bits);
    if (bits == 0) {
        xa_be_a64_emit(vec![sym("v-movi0"), freg], st)
    } else if (imm8 >= 0) {
        xa_be_a64_emit(vec![sym("fmov-di"), freg, imm8], st)
    } else if (xa_list_len(xa_be_a64_emit_imm64_onto(tmp, bits, None)) >= 3) {
        let hit = xa_be_a64_find_f64_pool_lbl(xa_cmod_xcmdata(nth(2, st)), bits, 512);
        if (!hit.is_none()) {
            let __th_1 = st;
            let __th_2 = xa_be_a64_emit(vec![sym("adr-lbl"), tmp, hit], __th_1);
            xa_be_a64_emit_load_off(sym("d"), freg, tmp, 0, 17, __th_2)
        } else {
            let lp = xa_be_a64_new_data_lbl("xba_dfk_", st);
            let lbl = head(lp);
            let st1 = tail(lp);
            let cm1 = {
                let __th_1 = nth(2, st1);
                let __th_2 = xa_cmod_emit_data(vec![50], __th_1);
                let __th_3 = xa_cmod_emit_data(vec![0, lbl], __th_2);
                xa_cmod_emit_data(vec![46, bits], __th_3)
            };
            let __th_1 = vec![nth(0, st1), nth(1, st1), cm1];
            let __th_2 = xa_be_a64_emit(vec![sym("adr-lbl"), tmp, lbl], __th_1);
            xa_be_a64_emit_load_off(sym("d"), freg, tmp, 0, 17, __th_2)
        }
    } else {
        let __th_1 = st;
        let __th_2 = xa_be_a64_emit_imm64(tmp, bits, __th_1);
        xa_be_a64_emit(vec![sym("fmov-dx"), freg, tmp], __th_2)
    }
}

/// Load a constant AIR operand into FPR `freg`: `imm-f` payloads use `xa-be-a64-emit-f64-bits-fpr`, every other constant
/// keeps the GPR staging through `tmp` + `fmov`.
pub fn xa_be_a64_load_const_fpr(op: Val, freg: Val, tmp: Val, data_map: Val, st: Val) -> Val {
    if al_eq(xa_air_v_op_tag(op), sym("imm-f")) {
        xa_be_a64_emit_f64_bits_fpr(xa_be_a64_imm_f_bits(xa_air_v_op_arg1(op)), freg, tmp, st)
    } else {
        let __th_1 = st;
        let __th_2 = xa_be_a64_load_const_reg(op, tmp, None, data_map, __th_1);
        xa_be_a64_emit(vec![sym("fmov-dx"), freg, tmp], __th_2)
    }
}

/// True when `l.bitcast` of constant `op` into f64 location `xloc` can use the FPR constant forms: the destination is an
/// FPR and the operand is raw integer bits (`imm-i`) or an `imm-f` literal.
pub fn xa_be_a64_f64_imm_to_fpr_p(xloc: Val, op: Val) -> Val {
    let tag = xa_air_v_op_tag(op);
    let a1 = xa_air_v_op_arg1(op);
    (
        (xa_be_a64_op_fpr_id(xloc) >= 0) &&
        ((al_eq(tag, sym("imm-i")) && (numberp(a1) && (!f64p(a1)))) || al_eq(tag, sym("imm-f")))
    )
}

/// Materialize the constant f64 operand `op` straight into the FPR named by `xloc` (staging through `x16` if needed).
pub fn xa_be_a64_emit_f64_imm_to_fpr(xloc: Val, op: Val, st: Val) -> Val {
    let a1 = xa_air_v_op_arg1(op);
    let bits = (if al_eq(xa_air_v_op_tag(op), sym("imm-f")) { xa_be_a64_imm_f_bits(a1) } else { a1 });
    xa_be_a64_emit_f64_bits_fpr(bits, xa_be_a64_op_fpr_id(xloc), 16, st)
}

/// Audited runtime leaves allowed inside NHR code: GC-free per `xa-be-a64-rt-nogc-p`, never arena entry/exit, never the
/// variadic argv-staging ABI, and none of the helpers that read `hp`/`hl` or touch GC metadata.
pub fn xa_be_a64_rt_nhr_p(callee: Val) -> Val {
    if stringp(callee) {
        if al_truthy(&(xa_be_a64_rt_nogc_p(callee))) {
            (
                (!(al_truthy(&(string_eq_at(callee, 0, "rt_arena_"))))) &&
                (
                    (!al_truthy(&(xa_be_a64_rt_variadic_p(callee)))) &&
                    (
                        (!(callee == "rt_rem_slot")) &&
                        (
                            (!(callee == "rt_b_recv_stash_put")) &&
                            (
                                (!(callee == "rt_ffi_memset")) &&
                                (
                                    (!(callee == "rt_fatal_str")) &&
                                    (
                                        (!(callee == "rt_w1d_in_nursery")) &&
                                        (
                                            (!(callee == "rt_w1d_vec_writable")) &&
                                            (
                                                (!(callee == "rt_w1d_strbuf_writable")) &&
                                                (
                                                    (!(callee == "rt_b_fx_add")) &&
                                                    (
                                                        (!(callee == "rt_b_fx_sub")) &&
                                                        ((!(callee == "rt_b_fx_mul")) && ((!(callee == "rt_b_fx_div")) && (!(callee == "rt_b_fx_mod"))))
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        } else {
            None
        }
    } else {
        None
    }
}

/// True for AIR-L `l.*` opcodes that may appear in NHR code (rejects allocation, GC polls, write barriers, syscalls,
/// frame/heap/limit register access, thread-context slots and any `l.arena*` op).
pub fn xa_be_a64_nhr_l_op_ok_p(op: Val) -> Val {
    (!((op == "l.alloc") ||
        (op == "l.alloc.fill") ||
        (op == "l.gc.poll") ||
        (op == "l.sys") ||
        (op == "l.store.wb") ||
        (op == "l.fp.get") ||
        (op == "l.hp.get") ||
        (op == "l.hp.set") ||
        (op == "l.hl.get") ||
        (op == "l.hl.set") ||
        (op == "l.tc.load") ||
        (op == "l.tc.store") ||
        al_truthy(&(string_eq_at(op, 0, "l.arena")))))
}

/// Classify one call for NHR analysis: `deps` (t = none yet, list = module callees) or nil when the call is not provable.
pub fn xa_be_a64_nhr_call_deps(op: Val, args: Val, attrs: Val, deps: Val) -> Val {
    let callee = xa_air_v_callee_name(args);
    if (callee.is_none() || (pairp(attrs) && al_truthy(&(xa_air_v_has_attr_p(attrs, "safepoint"))))) {
        None
    } else if al_truthy(&(xa_air_v_call_op_p(op))) {
        cons(callee, (if al_eq(deps, true) { None } else { deps }))
    } else if al_truthy(&(xa_be_a64_rt_nhr_p(callee))) {
        deps
    } else {
        None
    }
}

/// Scan one block's instructions for NHR eligibility, threading the dependency state (nil stops the scan).
pub fn xa_be_a64_nhr_inst_deps(insts: Val, i: Val, n: Val, deps: Val) -> Val {
    if (deps.is_none() || (i >= n)) {
        deps
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let op = xa_air_inst_op(ins).to_string();
        let d1 = (if (al_truthy(&(xa_air_v_call_op_p(op))) || (op == "call.rt")) { xa_be_a64_nhr_call_deps(op, xa_air_inst_args(ins), xa_air_inst_attrs(ins), deps) } else { (if ((op == "h.const") || (op == "h.refine")) { deps } else { (if al_truthy(&(string_eq_at(op, 0, "v."))) { deps } else { (if (al_truthy(&(string_eq_at(op, 0, "l."))) && al_truthy(&(xa_be_a64_nhr_l_op_ok_p(op)))) { deps } else { None }) }) }) });
        xa_be_a64_nhr_inst_deps(insts, al_wrap((i + 1)), n, d1)
    }
}

/// Scan every block (handler blocks and user traps disqualify; tail calls count as call-graph edges).
pub fn xa_be_a64_nhr_blk_deps(blocks: Val, i: Val, n: Val, deps: Val) -> Val {
    if (deps.is_none() || (i >= n)) {
        deps
    } else {
        let blk = xa_air_v_blk_at(blocks, i);
        let tm = xa_air_blk_term(blk);
        let op = xa_air_term_op(tm).to_string();
        let args = xa_air_term_args(tm);
        let d1 = (if al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler"))) { None } else { (if (al_truthy(&(xa_air_v_call_op_p(op))) || (op == "tailcall.rt")) { xa_be_a64_nhr_call_deps(op, args, xa_air_term_attrs(tm), deps) } else { (if ((op == "ret") || (op == "jump") || (op == "br") || (op == "switch") || (op == "unreachable")) { deps } else { (if ((op == "trap") && pairp(args) && (!(xa_air_v_op_arg1(head(args)).to_string() == "user"))) { deps } else { None }) }) }) });
        xa_be_a64_nhr_blk_deps(blocks, al_wrap((i + 1)), n, xa_be_a64_nhr_inst_deps(xa_air_blk_insts(blk), 0, xa_air_v_ninsts(xa_air_blk_insts(blk)), d1))
    }
}

/// Dependency state of one AIR-L function: t (leaf-like), a callee name list, or nil (not NHR).
pub fn xa_be_a64_nhr_fn_deps(fn_: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    xa_be_a64_nhr_blk_deps(blocks, 0, xa_air_v_nblks(blocks), true)
}

/// Collect optimistic NHR candidates and their call-graph edges for greatest-fixpoint pruning.
pub fn xa_be_a64_nhr_init(funcs: Val, candidates: Val, edges: Val) -> Val {
    if funcs.is_none() {
        cons(candidates, edges)
    } else {
        let fn_ = head(funcs);
        let nm = xa_air_fn_name(fn_);
        let deps = xa_be_a64_nhr_fn_deps(fn_);
        xa_be_a64_nhr_init(tail(funcs), (if al_truthy(&(deps)) { map_put(candidates, nm, true) } else { candidates }), (if pairp(deps) { cons(cons(nm, deps), edges) } else { edges }))
    }
}

/// Prove transitive NHR over `funcs` (closed recursive cycles survive, calls leaving the set are pruned); returns the
/// name map or nil when no function qualifies.
pub fn xa_be_a64_compute_nhr_fns(funcs: Val) -> Val {
    let init = xa_be_a64_nhr_init(funcs, HashMap::new(), None);
    let m = xa_be_a64_sv_fixpoint(tail(init), head(init));
    if (m.len() == 0) {
        None
    } else {
        m
    }
}

/// True when every callee in `deps` is `self-nm` (self-recursion is the only call-graph edge a local check can close).
pub fn xa_be_a64_nhr_all_self_p(deps: Val, self_nm: Val) -> Val {
    if deps.is_none() {
        true
    } else if (head(deps) == self_nm) {
        xa_be_a64_nhr_all_self_p(tail(deps), self_nm)
    } else {
        None
    }
}

/// Single-function NHR check used without module facts: leaf, NHR-runtime-only, or purely self-recursive functions.
pub fn xa_be_a64_fn_local_nhr_p(air_fn: Val) -> Val {
    let deps = xa_be_a64_nhr_fn_deps(air_fn);
    if deps.is_none() {
        None
    } else if al_eq(deps, true) {
        true
    } else {
        xa_be_a64_nhr_all_self_p(deps, xa_air_fn_name(air_fn))
    }
}

/// Resolve the NHR callee map for compiling `air-fn`: nil when disabled (fast RA, sandbox), a module map as given, or for
/// `'local` the singleton self map when the function passes the local check.
pub fn xa_be_a64_nhr_resolve(nhr: Val, air_fn: Val, cmod: Val, fast_ra_p: Val) -> Val {
    if (nhr.is_none() || al_truthy(&(fast_ra_p)) || al_truthy(&(xa_cmod_sandbox_p(cmod)))) {
        None
    } else if al_eq(nhr, sym("local")) {
        if al_truthy(&(xa_be_a64_fn_local_nhr_p(air_fn))) {
            map_put(HashMap::new(), xa_air_fn_name(air_fn), true)
        } else {
            None
        }
    } else {
        nhr
    }
}

/// Module NHR map for user code compiled into `cmod` (nil for sandboxed modules, which keep every call a safepoint).
pub fn xa_be_a64_user_nhr_fns(funcs: Val, cmod: Val) -> Val {
    if al_truthy(&(xa_cmod_sandbox_p(cmod))) {
        None
    } else {
        xa_be_a64_compute_nhr_fns(funcs)
    }
}

/// Append no-heap-regs facts `nhr` as element 8 of each packed worker task list in vector `tasks` (unchanged when nil).
pub fn xa_be_a64_par_tasks_add_nhr(tasks: Val, i: Val, n: Val, nhr: Val) -> Val {
    if (nhr.is_none() || (i >= n)) {
        tasks
    } else {
        xa_be_a64_par_tasks_add_nhr(map_put(tasks, i, xa_append_fast(al_vec_ref(tasks, i), vec![nhr])), al_wrap((i + 1)), n, nhr)
    }
}

/// Clear the safepoint bit of a direct `call`/`call.u` MIR instruction whose callee is in `nhr-m` (no GC can run in the
/// callee, so live roots need no GC-visible home across it); every other instruction is returned unchanged.
pub fn xa_be_a64_nhr_demote_call(mi: Val, ins: Val, op: Val, c0: Val, nhr_m: Val) -> Val {
    if (nhr_m.is_none() ||
        (!(c0 == 99)) ||
        ((xa_air_ra_minst_flags(mi) & 1) == 0) ||
        (!((op == "call") || (op == "call.u")))) {
        mi
    } else {
        let attrs = xa_air_inst_attrs(ins);
        let callee = xa_air_v_callee_name(xa_air_inst_args(ins));
        if ((!callee.is_none()) &&
            nhr_m.contains_key(callee) &&
            (!(pairp(attrs) && al_truthy(&(xa_air_v_has_attr_p(attrs, "safepoint")))))) {
            map_put(mi, 4, al_wrap((xa_air_ra_minst_flags(mi) - 1)))
        } else {
            mi
        }
    }
}

/// True when `ins` neither reads nor writes NZCV nor touches GPR `r`, so a `cset r` may move across it.
pub fn xa_be_a64_peep_cset_neutral_p(ins: Val, r: Val) -> Val {
    let __xar_case_k = head(ins);
    if __xar_case_k == sym("movz") || __xar_case_k == sym("movn") || __xar_case_k == sym("movk") || __xar_case_k == sym("adr-ldr-x") || __xar_case_k == sym("adr-lbl") || __xar_case_k == sym("adr-lbl-add") {
        (!(nth(1, ins) == r))
    } else if __xar_case_k == sym("mov-rr") || __xar_case_k == sym("add-i") || __xar_case_k == sym("sub-i") || __xar_case_k == sym("neg-r") || __xar_case_k == sym("mvn-r") {
        ((!(nth(1, ins) == r)) && (!(nth(2, ins) == r)))
    } else {
        None
    }
}

/// Scan up to `fuel` neutral insns after `cset r`; returns `(mids-rev . rest)` when `rest` starts with `cmp-i r 0`.
pub fn xa_be_a64_peep_cset_sink_scan(xs: Val, r: Val, fuel: Val, mids_rev: Val) -> Val {
    if xs.is_none() {
        None
    } else if al_truthy(&({
        let ins = head(xs);
        (al_eq(head(ins), sym("cmp-i")) && ((nth(1, ins) == r) && (nth(2, ins) == 0)))
    })) {
        if mids_rev.is_none() {
            None
        } else {
            cons(mids_rev, xs)
        }
    } else if (fuel <= 0) {
        None
    } else if al_truthy(&(xa_be_a64_peep_cset_neutral_p(head(xs), r))) {
        xa_be_a64_peep_cset_sink_scan(tail(xs), r, al_wrap((fuel - 1)), cons(head(xs), mids_rev))
    } else {
        None
    }
}

/// Forward loop sinking each `cset r cc` past flag/`r`-neutral moves so it lands next to its `cmp-i r 0` test.
pub fn xa_be_a64_peep_pre_loop(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let ins = head(xs);
        if (al_eq(head(ins), sym("cset")) && pairp(tail(xs))) {
            let m = xa_be_a64_peep_cset_sink_scan(tail(xs), nth(1, ins), 4, None);
            if m.is_none() {
                xa_be_a64_peep_pre_loop(tail(xs), cons(ins, acc))
            } else {
                xa_be_a64_peep_pre_loop(tail(m), cons(ins, xa_append_fast(head(m), acc)))
            }
        } else {
            xa_be_a64_peep_pre_loop(tail(xs), cons(ins, acc))
        }
    }
}

/// True when `xs` contains an instruction with opcode `op` (zero-alloc prescan).
pub fn xa_be_a64_peep_has_op_p(xs: Val, op: Val) -> Val {
    if xs.is_none() {
        None
    } else if al_eq(head(head(xs)), op) {
        true
    } else {
        xa_be_a64_peep_has_op_p(tail(xs), op)
    }
}

/// Pre-peephole pass: sinks `cset` next to its `cmp-i #0` so the backward fusion folds `cset; cmp; csel/b.cc` (bool
/// boxing of `fcmp` results). Returns `ir` itself when it contains no `cset`.
pub fn xa_be_a64_peep_pre(ir: Val) -> Val {
    if al_truthy(&(xa_be_a64_peep_has_op_p(ir, sym("cset")))) {
        xa_be_a64_peep_pre_loop(ir, None)
    } else {
        ir
    }
}

/// True for the frame base registers whose slots are thread-private and never device memory (`x29`, `sp`).
pub fn xa_be_a64_peep_frame_base_p(b: Val) -> Val {
    ((b == 29) || (b == 31))
}

/// Rewrite for `str/stur xR, [fb, off]; ldr/ldur xR2, [fb, off]`: `'drop` (R2 = R), a `mov-rr R2 R`, or nil (no match).
pub fn xa_be_a64_peep_st_ld_rep(ins: Val, ins1: Val) -> Val {
    let op = head(ins);
    let op1 = head(ins1);
    if ((al_eq(op, sym("str-x")) || al_eq(op, sym("stur-x"))) &&
        (al_eq(op1, sym("ldr-x")) || al_eq(op1, sym("ldur-x"))) &&
        al_truthy(&(xa_be_a64_peep_frame_base_p(nth(2, ins)))) &&
        (nth(2, ins) == nth(2, ins1)) &&
        (nth(3, ins) == nth(3, ins1)) &&
        numberp(nth(1, ins)) &&
        numberp(nth(1, ins1)) &&
        (nth(1, ins) < 29) &&
        (nth(1, ins1) < 29)) {
        if (nth(1, ins) == nth(1, ins1)) {
            sym("drop")
        } else {
            vec![sym("mov-rr"), nth(1, ins1), nth(1, ins)]
        }
    } else {
        None
    }
}

/// True when `mov-rr d s` is dead because the very next instruction overwrites all of `d` without reading it.
pub fn xa_be_a64_peep_dead_mov_p(ins: Val, ins1: Val) -> Val {
    let d = nth(1, ins);
    let s = nth(2, ins);
    if numberp(d) {
        if numberp(s) {
            if (d < 29) {
                (if (s < 31) { xa_be_a64_peep_kills_gpr_p(ins1, d) } else { None })
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Rewrite `cmp-i r 0; b.eq/b.ne L` to `cbz/cbnz r L` (flags must be dead on fallthrough and at `L`), or return nil.
pub fn xa_be_a64_peep_cmp0_br(ins: Val, ins1: Val, rest: Val, flag_m: Val) -> Val {
    if (al_eq(head(ins), sym("cmp-i")) &&
        (nth(2, ins) == 0) &&
        numberp(nth(1, ins)) &&
        (nth(1, ins) < 31) &&
        al_eq(head(ins1), sym("bcond")) &&
        ((nth(1, ins1) == "eq") || (nth(1, ins1) == "ne")) &&
        al_truthy(&(xa_be_a64_peep_flags_dead_both_p(rest, nth(2, ins1), flag_m)))) {
        vec![(if (nth(1, ins1) == "eq") { sym("cbz") } else { sym("cbnz") }), nth(1, ins), nth(2, ins1)]
    } else {
        None
    }
}

/// Forward post-RA rewrite loop over the final IR (self/dead moves, frame reload forwarding, cbz/cbnz fusion).
pub fn xa_be_a64_peep_post_loop(xs: Val, flag_m: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let ins = head(xs);
        let op = head(ins);
        let rest = tail(xs);
        let ins1 = (if pairp(rest) { head(rest) } else { None });
        if (al_eq(op, sym("mov-rr")) && (nth(1, ins) == nth(2, ins))) {
            xa_be_a64_peep_post_loop(rest, flag_m, acc)
        } else if (al_eq(op, sym("mov-rr")) && pairp(ins1) && al_truthy(&(xa_be_a64_peep_dead_mov_p(ins, ins1)))) {
            xa_be_a64_peep_post_loop(rest, flag_m, acc)
        } else if ins1.is_none() {
            xa_be_a64_peep_post_loop(rest, flag_m, cons(ins, acc))
        } else if (al_eq(op, sym("str-x")) || al_eq(op, sym("stur-x"))) {
            let rep = xa_be_a64_peep_st_ld_rep(ins, ins1);
            if rep.is_none() {
                xa_be_a64_peep_post_loop(rest, flag_m, cons(ins, acc))
            } else if al_eq(rep, sym("drop")) {
                xa_be_a64_peep_post_loop(tail(rest), flag_m, cons(ins, acc))
            } else {
                xa_be_a64_peep_post_loop(tail(rest), flag_m, cons(rep, cons(ins, acc)))
            }
        } else if (al_eq(op, sym("cmp-i")) && (!flag_m.is_none())) {
            let fz = xa_be_a64_peep_cmp0_br(ins, ins1, tail(rest), flag_m);
            if fz.is_none() {
                xa_be_a64_peep_post_loop(rest, flag_m, cons(ins, acc))
            } else {
                xa_be_a64_peep_post_loop(tail(rest), flag_m, cons(fz, acc))
            }
        } else {
            xa_be_a64_peep_post_loop(rest, flag_m, cons(ins, acc))
        }
    }
}

/// True when `xs` holds any `cmp-i r 0` immediately followed by `b.eq`/`b.ne` (gates the label-info pass).
pub fn xa_be_a64_peep_has_cmp0_br_p(xs: Val) -> Val {
    if (xs.is_none() || tail(xs).is_none()) {
        None
    } else if al_truthy(&({
        let ins = head(xs);
        let ins1 = head(tail(xs));
        (
            al_eq(head(ins), sym("cmp-i")) &&
            (
                (nth(2, ins) == 0) &&
                (al_eq(head(ins1), sym("bcond")) && ((nth(1, ins1) == "eq") || (nth(1, ins1) == "ne")))
            )
        )
    })) {
        true
    } else {
        xa_be_a64_peep_has_cmp0_br_p(tail(xs))
    }
}

/// True when `xs` holds a self move, a dead move, or an adjacent frame store/reload pair (zero-alloc prescan).
pub fn xa_be_a64_peep_has_mov_st_p(xs: Val) -> Val {
    if (xs.is_none() || tail(xs).is_none()) {
        None
    } else if al_truthy(&({
        let ins = head(xs);
        let ins1 = head(tail(xs));
        let op = head(ins);
        if al_eq(op, sym("mov-rr")) {
            (if (nth(1, ins) == nth(2, ins)) { true } else { xa_be_a64_peep_dead_mov_p(ins, ins1) })
        } else if (al_eq(op, sym("str-x")) || al_eq(op, sym("stur-x"))) {
            (!(xa_be_a64_peep_st_ld_rep(ins, ins1)).is_none())
        } else {
            None
        }
    })) {
        true
    } else {
        xa_be_a64_peep_has_mov_st_p(tail(xs))
    }
}

/// Post-RA AArch64 peephole on a finished function IR list, run before LDP/STP pairing so new adjacencies pair:
/// drops `mov xA, xA` and dead moves, forwards `str xR,[fp/sp,#o]; ldr xR2,[fp/sp,#o]` and fuses flag-dead
/// `cmp xR, #0; b.eq/b.ne` into `cbz`/`cbnz`. Returns `ir` itself when nothing applies.
pub fn xa_be_a64_peep_post(ir: Val) -> Val {
    let br_p = xa_be_a64_peep_has_cmp0_br_p(ir);
    if ((!al_truthy(&(br_p))) && (!al_truthy(&(xa_be_a64_peep_has_mov_st_p(ir))))) {
        ir
    } else {
        let flag_m = if al_truthy(&(br_p)) {
            nth(1, xa_be_a64_peep_label_info(ir, HashMap::new(), HashMap::new(), HashMap::new()))
        } else {
            None
        };
        xa_be_a64_peep_post_loop(ir, flag_m, None)
    }
}

/// True when any integer operand in `args` equals `29` (x29) or `30` (x30), conservatively guarding leaf frame elision.
// local
fn xa_be_a64_peep_args_has_fp_lr_p(args: Val) -> Val {
    if args.is_none() {
        None
    } else if ((head(args) == 29) || (head(args) == 30)) {
        true
    } else {
        xa_be_a64_peep_args_has_fp_lr_p(tail(args))
    }
}

/// True when `ins` reads or writes `x29`, `x30`, or `sp` (register `31` in SP-bearing operand positions), or is a call/indirect jump.
// local
fn xa_be_a64_peep_leaf_unsafe_p(ins: Val) -> Val {
    let op = head(ins);
    if al_truthy(&({
        let __xar_case_k = op;
        if __xar_case_k == sym("lbl") || __xar_case_k == sym("b") || __xar_case_k == sym("bcond") || __xar_case_k == sym("bcond-far") || __xar_case_k == sym("ret") || __xar_case_k == sym("brk") || __xar_case_k == sym("nop") || __xar_case_k == sym("dmb-ish") {
            true
        } else {
            None
        }
    })) {
        None
    } else if al_truthy(&({
        let __xar_case_k = op;
        if __xar_case_k == sym("bl") || __xar_case_k == sym("blr") || __xar_case_k == sym("svc") || __xar_case_k == sym("br") {
            true
        } else {
            None
        }
    })) {
        true
    } else if al_truthy(&(xa_be_a64_chk_neg_fp_p(ins))) {
        true
    } else if al_truthy(&({
        let __xar_case_k = op;
        if __xar_case_k == sym("sub-i") || __xar_case_k == sym("add-i") || __xar_case_k == sym("sub-i12") || __xar_case_k == sym("add-i12") {
            ((nth(1, ins) == 31) || (nth(2, ins) == 31))
        } else if __xar_case_k == sym("ldr-x") || __xar_case_k == sym("ldur-x") || __xar_case_k == sym("str-x") || __xar_case_k == sym("stur-x") || __xar_case_k == sym("ldr-w") || __xar_case_k == sym("ldur-w") || __xar_case_k == sym("str-w") || __xar_case_k == sym("stur-w") || __xar_case_k == sym("ldr-h") || __xar_case_k == sym("ldur-h") || __xar_case_k == sym("str-h") || __xar_case_k == sym("stur-h") || __xar_case_k == sym("ldr-b") || __xar_case_k == sym("ldur-b") || __xar_case_k == sym("str-b") || __xar_case_k == sym("stur-b") || __xar_case_k == sym("ldr-d") || __xar_case_k == sym("ldur-d") || __xar_case_k == sym("str-d") || __xar_case_k == sym("stur-d") || __xar_case_k == sym("ldr-s") || __xar_case_k == sym("ldur-s") || __xar_case_k == sym("str-s") || __xar_case_k == sym("stur-s") || __xar_case_k == sym("ldr-q") || __xar_case_k == sym("ldur-q") || __xar_case_k == sym("str-q") || __xar_case_k == sym("stur-q") {
            (nth(2, ins) == 31)
        } else if __xar_case_k == sym("stp-off") || __xar_case_k == sym("ldp-off") || __xar_case_k == sym("stp-pre") || __xar_case_k == sym("ldp-post") || __xar_case_k == sym("stp-d-off") || __xar_case_k == sym("ldp-d-off") || __xar_case_k == sym("stp-q-off") || __xar_case_k == sym("ldp-q-off") {
            (nth(3, ins) == 31)
        } else if __xar_case_k == sym("mov-rr") {
            ((nth(1, ins) == 31) || (nth(2, ins) == 31))
        } else {
            None
        }
    })) {
        true
    } else {
        let __xar_case_k = op;
        if __xar_case_k == sym("movz") || __xar_case_k == sym("movn") || __xar_case_k == sym("movk") || __xar_case_k == sym("add-i") || __xar_case_k == sym("sub-i") || __xar_case_k == sym("add-i12") || __xar_case_k == sym("sub-i12") || __xar_case_k == sym("adds-i") || __xar_case_k == sym("subs-i") || __xar_case_k == sym("adds-i12") || __xar_case_k == sym("subs-i12") || __xar_case_k == sym("cmp-i") || __xar_case_k == sym("cmn-i") || __xar_case_k == sym("cmp-i12") || __xar_case_k == sym("cmn-i12") || __xar_case_k == sym("ubfm") || __xar_case_k == sym("sbfm") || __xar_case_k == sym("and-bm") || __xar_case_k == sym("and-bm0") || __xar_case_k == sym("orr-bm") || __xar_case_k == sym("orr-bm0") || __xar_case_k == sym("eor-bm") || __xar_case_k == sym("eor-bm0") || __xar_case_k == sym("tst-bm") || __xar_case_k == sym("tst-bm0") || __xar_case_k == sym("ror-i32") || __xar_case_k == sym("ror-i64") || __xar_case_k == sym("add-r-lsl") || __xar_case_k == sym("add-r-lsr") || __xar_case_k == sym("add-r-asr") || __xar_case_k == sym("sub-r-lsl") || __xar_case_k == sym("sub-r-lsr") || __xar_case_k == sym("sub-r-asr") || __xar_case_k == sym("and-r-lsl") || __xar_case_k == sym("and-r-lsr") || __xar_case_k == sym("and-r-asr") || __xar_case_k == sym("orr-r-lsl") || __xar_case_k == sym("orr-r-lsr") || __xar_case_k == sym("orr-r-asr") || __xar_case_k == sym("eor-r-lsl") || __xar_case_k == sym("eor-r-lsr") || __xar_case_k == sym("eor-r-asr") || __xar_case_k == sym("cmp-r-lsl") || __xar_case_k == sym("cmp-r-lsr") || __xar_case_k == sym("cmp-r-asr") || __xar_case_k == sym("tst-r-lsl") || __xar_case_k == sym("tst-r-lsr") || __xar_case_k == sym("tst-r-asr") || __xar_case_k == sym("tbz") || __xar_case_k == sym("tbnz") || __xar_case_k == sym("ldr-x") || __xar_case_k == sym("ldur-x") || __xar_case_k == sym("str-x") || __xar_case_k == sym("stur-x") || __xar_case_k == sym("ldr-w") || __xar_case_k == sym("ldur-w") || __xar_case_k == sym("str-w") || __xar_case_k == sym("stur-w") || __xar_case_k == sym("ldr-h") || __xar_case_k == sym("ldur-h") || __xar_case_k == sym("str-h") || __xar_case_k == sym("stur-h") || __xar_case_k == sym("ldr-b") || __xar_case_k == sym("ldur-b") || __xar_case_k == sym("str-b") || __xar_case_k == sym("stur-b") || __xar_case_k == sym("ldrsw-x") || __xar_case_k == sym("ldursw-x") || __xar_case_k == sym("ldrsh-x") || __xar_case_k == sym("ldursh-x") || __xar_case_k == sym("ldrsb-x") || __xar_case_k == sym("ldursb-x") || __xar_case_k == sym("ldr-rx") || __xar_case_k == sym("ldr-rw") || __xar_case_k == sym("ldrsw-rx") || __xar_case_k == sym("ldr-rh") || __xar_case_k == sym("ldrsh-rx") || __xar_case_k == sym("ldr-rb") || __xar_case_k == sym("ldrsb-rx") || __xar_case_k == sym("str-rx") || __xar_case_k == sym("str-rw") || __xar_case_k == sym("str-rh") || __xar_case_k == sym("str-rb") || __xar_case_k == sym("ldr-rd") || __xar_case_k == sym("ldr-rs") || __xar_case_k == sym("ldr-rq") || __xar_case_k == sym("str-rd") || __xar_case_k == sym("str-rs") || __xar_case_k == sym("str-rq") {
            let r1 = nth(1, ins);
            let r2 = (if pairp(tail(tail(ins))) { nth(2, ins) } else { None });
            let r3 = (if pairp(tail(tail(tail(ins)))) { nth(3, ins) } else { None });
            if ((!(al_truthy(&({
                        let __xar_case_k_2 = op;
                        if __xar_case_k_2 == sym("ldr-rd") || __xar_case_k_2 == sym("ldr-rs") || __xar_case_k_2 == sym("ldr-rq") || __xar_case_k_2 == sym("str-rd") || __xar_case_k_2 == sym("str-rs") || __xar_case_k_2 == sym("str-rq") {
                            true
                        } else {
                            None
                        }
                    })))) &&
                    ((r1 == 29) || (r1 == 30))) {
                true
            } else {
                if ((!(al_truthy(&({
                            let __xar_case_k_2 = op;
                            if __xar_case_k_2 == sym("movz") || __xar_case_k_2 == sym("movn") || __xar_case_k_2 == sym("movk") || __xar_case_k_2 == sym("tbz") || __xar_case_k_2 == sym("tbnz") || __xar_case_k_2 == sym("cmp-i") || __xar_case_k_2 == sym("cmn-i") || __xar_case_k_2 == sym("cmp-i12") || __xar_case_k_2 == sym("cmn-i12") {
                                true
                            } else {
                                None
                            }
                        })))) &&
                        ((r2 == 29) || (r2 == 30))) {
                    true
                } else {
                    if al_truthy(&({
                            let __xar_case_k_2 = op;
                            if __xar_case_k_2 == sym("add-r-lsl") || __xar_case_k_2 == sym("add-r-lsr") || __xar_case_k_2 == sym("add-r-asr") || __xar_case_k_2 == sym("sub-r-lsl") || __xar_case_k_2 == sym("sub-r-lsr") || __xar_case_k_2 == sym("sub-r-asr") || __xar_case_k_2 == sym("and-r-lsl") || __xar_case_k_2 == sym("and-r-lsr") || __xar_case_k_2 == sym("and-r-asr") || __xar_case_k_2 == sym("orr-r-lsl") || __xar_case_k_2 == sym("orr-r-lsr") || __xar_case_k_2 == sym("orr-r-asr") || __xar_case_k_2 == sym("eor-r-lsl") || __xar_case_k_2 == sym("eor-r-lsr") || __xar_case_k_2 == sym("eor-r-asr") || __xar_case_k_2 == sym("ldr-rx") || __xar_case_k_2 == sym("ldr-rw") || __xar_case_k_2 == sym("ldrsw-rx") || __xar_case_k_2 == sym("ldr-rh") || __xar_case_k_2 == sym("ldrsh-rx") || __xar_case_k_2 == sym("ldr-rb") || __xar_case_k_2 == sym("ldrsb-rx") || __xar_case_k_2 == sym("str-rx") || __xar_case_k_2 == sym("str-rw") || __xar_case_k_2 == sym("str-rh") || __xar_case_k_2 == sym("str-rb") || __xar_case_k_2 == sym("ldr-rd") || __xar_case_k_2 == sym("ldr-rs") || __xar_case_k_2 == sym("ldr-rq") || __xar_case_k_2 == sym("str-rd") || __xar_case_k_2 == sym("str-rs") || __xar_case_k_2 == sym("str-rq") {
                                true
                            } else {
                                None
                            }
                        })) {
                        ((r3 == 29) || (r3 == 30))
                    } else {
                        None
                    }
                }
            }
        } else if __xar_case_k == sym("fmov-di") || __xar_case_k == sym("v-movi0") || __xar_case_k == sym("fadd-d") || __xar_case_k == sym("fsub-d") || __xar_case_k == sym("fmul-d") || __xar_case_k == sym("fdiv-d") || __xar_case_k == sym("fsqrt-d") || __xar_case_k == sym("fmadd-d") || __xar_case_k == sym("fmsub-d") || __xar_case_k == sym("fcmp-d") || __xar_case_k == sym("fcsel-d") || __xar_case_k == sym("fmov-dd") || __xar_case_k == sym("fadd-s") || __xar_case_k == sym("fsub-s") || __xar_case_k == sym("fmul-s") || __xar_case_k == sym("fdiv-s") || __xar_case_k == sym("fsqrt-s") || __xar_case_k == sym("fmadd-s") || __xar_case_k == sym("fmsub-s") || __xar_case_k == sym("fcmp-s") || __xar_case_k == sym("fmov-ss") || __xar_case_k == sym("fcvt-ds") || __xar_case_k == sym("fcvt-sd") || __xar_case_k == sym("fcvt-sh") || __xar_case_k == sym("fcvt-hs") {
            None
        } else if __xar_case_k == sym("ldr-d") || __xar_case_k == sym("ldur-d") || __xar_case_k == sym("str-d") || __xar_case_k == sym("stur-d") || __xar_case_k == sym("ldr-s") || __xar_case_k == sym("ldur-s") || __xar_case_k == sym("str-s") || __xar_case_k == sym("stur-s") || __xar_case_k == sym("ldr-q") || __xar_case_k == sym("ldur-q") || __xar_case_k == sym("str-q") || __xar_case_k == sym("stur-q") {
            ((nth(2, ins) == 29) || (nth(2, ins) == 30))
        } else if __xar_case_k == sym("fmov-dx") || __xar_case_k == sym("fmov-sx") || __xar_case_k == sym("scvtf-dx") {
            ((nth(2, ins) == 29) || (nth(2, ins) == 30))
        } else if __xar_case_k == sym("fmov-xd") || __xar_case_k == sym("fmov-xs") || __xar_case_k == sym("fcvtzs-xd") {
            ((nth(1, ins) == 29) || (nth(1, ins) == 30))
        } else {
            xa_be_a64_peep_args_has_fp_lr_p(tail(ins))
        }
    }
}

/// Scan `xs` for pure zero-call leaf frame elision: exactly one `stp x29,x30; mov x29,sp` prologue (with optional
/// empty 16B `sub sp,#16; stur xzr,[x29,#-8]`), matching `ldp x29,x30` epilogue(s), and zero calls or fp/lr/sp uses.
// local
fn xa_be_a64_pure_leaf_scan(xs: Val, pro_cnt: Val) -> Val {
    if xs.is_none() {
        (pro_cnt == 1)
    } else {
        let ins = head(xs);
        let r1 = tail(xs);
        if ((ins == vec![sym("stp-pre"), 29, 30, 31, -2]) &&
            pairp(r1) &&
            (head(r1) == vec![sym("mov-rr"), 29, 31])) {
            if (pro_cnt == 0) {
                let r2 = tail(r1);
                if (pairp(r2) &&
                    (head(r2) == vec![sym("sub-i"), 31, 31, 16]) &&
                    pairp(tail(r2)) &&
                    (head(tail(r2)) == vec![sym("stur-x"), 31, 29, -8])) {
                    xa_be_a64_pure_leaf_scan(tail(tail(r2)), 1)
                } else {
                    xa_be_a64_pure_leaf_scan(r2, 1)
                }
            } else {
                None
            }
        } else if ((ins == vec![sym("mov-rr"), 31, 29]) &&
            pairp(r1) &&
            (head(r1) == vec![sym("ldp-post"), 29, 30, 31, 2])) {
            if (pro_cnt == 1) {
                xa_be_a64_pure_leaf_scan(tail(r1), pro_cnt)
            } else {
                None
            }
        } else if (ins == vec![sym("ldp-post"), 29, 30, 31, 2]) {
            if (pro_cnt == 1) {
                xa_be_a64_pure_leaf_scan(r1, pro_cnt)
            } else {
                None
            }
        } else if al_truthy(&(xa_be_a64_peep_leaf_unsafe_p(ins))) {
            None
        } else {
            xa_be_a64_pure_leaf_scan(r1, pro_cnt)
        }
    }
}

/// Strip the validated pure zero-call leaf frame (`stp-pre`/`mov-rr 29 31`/optional empty 16B slot and `ldp-post`).
// local
fn xa_be_a64_pure_leaf_strip(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let ins = head(xs);
        let r1 = tail(xs);
        if ((ins == vec![sym("stp-pre"), 29, 30, 31, -2]) &&
            pairp(r1) &&
            (head(r1) == vec![sym("mov-rr"), 29, 31])) {
            let r2 = tail(r1);
            if (pairp(r2) &&
                (head(r2) == vec![sym("sub-i"), 31, 31, 16]) &&
                pairp(tail(r2)) &&
                (head(tail(r2)) == vec![sym("stur-x"), 31, 29, -8])) {
                xa_be_a64_pure_leaf_strip(tail(tail(r2)), acc)
            } else {
                xa_be_a64_pure_leaf_strip(r2, acc)
            }
        } else if ((ins == vec![sym("mov-rr"), 31, 29]) &&
            pairp(r1) &&
            (head(r1) == vec![sym("ldp-post"), 29, 30, 31, 2])) {
            xa_be_a64_pure_leaf_strip(tail(r1), acc)
        } else if (ins == vec![sym("ldp-post"), 29, 30, 31, 2]) {
            xa_be_a64_pure_leaf_strip(r1, acc)
        } else {
            xa_be_a64_pure_leaf_strip(r1, cons(ins, acc))
        }
    }
}

/// Fold `(add-i d s 1)` / `(neg-r d s)` / `(mvn-r d s)` + `(csel dst a b cc)` into one `csinc`/`csneg`/`csinv`
/// (caller verifies `d == dst` or `d` is dead after `csel`). Returns the fused instruction or nil.
pub fn xa_be_a64_peep_fold_csel_op(ins: Val, ins1: Val) -> Val {
    let op = head(ins);
    if (!(al_eq(head(ins1), sym("csel")) && (xa_be_a64_cc_code(nth(4, ins1)) < 14))) {
        None
    } else {
        let cop = (if (al_eq(op, sym("add-i")) && (nth(3, ins) == 1)) { sym("csinc") } else { (if al_eq(op, sym("neg-r")) { sym("csneg") } else { (if al_eq(op, sym("mvn-r")) { sym("csinv") } else { None }) }) });
        if (cop.is_none() || (!(nth(2, ins) < 31))) {
            None
        } else {
            let d = nth(1, ins);
            let s = nth(2, ins);
            let dst = nth(1, ins1);
            let a = nth(2, ins1);
            let b = nth(3, ins1);
            let cc = nth(4, ins1);
            if ((a == d) && (!(b == d)) && (b < 31)) {
                vec![cop, dst, b, s, xa_be_a64_invert_cc(cc)]
            } else if ((b == d) && (!(a == d)) && (a < 31)) {
                vec![cop, dst, a, s, cc]
            } else {
                None
            }
        }
    }
}

/// Elide unused `x29`/`x30` prologue/epilogue in pure zero-call `no-tc`+`noguard`+non-counted+non-fp-get leaves;
/// returns `ir` unchanged whenever any call, trap, or `x29`/`x30`/`sp` use exists (preserving all user backtraces).
pub fn xa_be_a64_elide_pure_leaf_frame(ir: Val, no_tc_p: Val, noguard_p: Val, counted_p: Val, has_fp: Val) -> Val {
    if (al_truthy(&(no_tc_p)) &&
        al_truthy(&(noguard_p)) &&
        (!al_truthy(&(counted_p))) &&
        (!al_truthy(&(has_fp))) &&
        (!al_truthy(&(xa_be_a64_tier2_in_p(ir)))) &&
        al_truthy(&(xa_be_a64_pure_leaf_scan(ir, 0)))) {
        xa_be_a64_pure_leaf_strip(ir, None)
    } else {
        ir
    }
}

/// AIR-L fixture for the NHR analysis: a leaf, a self-recursive fn, a caller of the leaf, an `hp` reader and its caller.
pub fn xa_be_a64_nhr_st_src() -> Val {
    "(air-module nhr_st (attrs privileged)\n    (func leaf ((a i64)) -> (i64) (attrs (effects) (caps))\n      (block entry ((a i64)) (= (r i64) (l.add a (i 1))) (ret r)))\n    (func rec ((a i64)) -> (i64) (attrs (effects trap) (caps))\n      (block entry ((a i64)) (= (r i64) (call (sym rec) a)) (ret r)))\n    (func mid ((a i64)) -> (i64) (attrs (effects trap) (caps))\n      (block entry ((a i64)) (= (r i64) (call (sym leaf) a)) (ret r)))\n    (func hpr ((a i64)) -> (i64) (attrs (effects hp) (caps) noguard)\n      (block entry ((a i64)) (= (h i64) (l.hp.get)) (ret h)))\n    (func up ((a i64)) -> (i64) (attrs (effects trap hp) (caps))\n      (block entry ((a i64)) (= (r i64) (call (sym hpr) a)) (ret r))))"
}

/// NHR analysis checks: transitive membership, pruning through an `hp` reader, and the local self-recursion check.
pub fn xa_be_a64_nhr_selftest() -> Val {
    let pr = xa_air_parse_str(xa_be_a64_nhr_st_src());
    let funcs = (if al_truthy(&(head(pr))) { xa_air_mod_funcs(tail(pr)) } else { None });
    let m = xa_be_a64_compute_nhr_fns(funcs);
    let by_name = xa_be_a64_nhr_st_find(funcs, "rec");
    let mid_fn = xa_be_a64_nhr_st_find(funcs, "mid");
    if (!m.is_none()) {
        if m.contains_key("leaf") {
            if m.contains_key("rec") {
                if m.contains_key("mid") {
                    if (!m.contains_key("hpr")) {
                        if (!m.contains_key("up")) {
                            if al_truthy(&(xa_be_a64_fn_local_nhr_p(by_name))) {
                                if (!al_truthy(&(xa_be_a64_fn_local_nhr_p(mid_fn)))) {
                                    if al_truthy(&(xa_be_a64_rt_nhr_p("rt_b_len"))) {
                                        (
                                            (!al_truthy(&(xa_be_a64_rt_nhr_p("rt_arena_enter")))) &&
                                            (
                                                (!al_truthy(&(xa_be_a64_rt_nhr_p("rt_w1d_in_nursery")))) &&
                                                (!al_truthy(&(xa_be_a64_rt_nhr_p("rt_alloc"))))
                                            )
                                        )
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Find the AIR function named `nm` in `funcs` (nil when absent).
pub fn xa_be_a64_nhr_st_find(funcs: Val, nm: Val) -> Val {
    if funcs.is_none() {
        None
    } else if (xa_air_fn_name(head(funcs)).to_string() == nm) {
        head(funcs)
    } else {
        xa_be_a64_nhr_st_find(tail(funcs), nm)
    }
}

/// f64 constant checks: VFP imm8 encodability (incl. the 2^-3..31 range edges) and the exact `fmov-di` encoding.
pub fn xa_be_a64_fconst_selftest() -> Val {
    (
        (xa_be_a64_fmov_imm8(xa_be_a64_f64_to_bits(f64(1))) == 112) &&
        (
            (xa_be_a64_fmov_imm8(xa_be_a64_f64_to_bits(f64(3))) == 8) &&
            (
                (xa_be_a64_fmov_imm8(xa_be_a64_f64_to_bits(f64(-2.5))) == 132) &&
                (
                    (xa_be_a64_fmov_imm8(xa_be_a64_f64_to_bits(f64(0.125))) == 64) &&
                    (
                        (xa_be_a64_fmov_imm8(xa_be_a64_f64_to_bits(f64(31))) == 63) &&
                        (
                            (xa_be_a64_fmov_imm8(xa_be_a64_f64_to_bits(f64(32))) == -1) &&
                            (
                                (xa_be_a64_fmov_imm8(xa_be_a64_f64_to_bits(f64(0.0625))) == -1) &&
                                (
                                    (xa_be_a64_fmov_imm8(0) == -1) &&
                                    (
                                        (xa_be_a64_fmov_imm8(xa_be_a64_f64_to_bits(f64(0.1))) == -1) &&
                                        (
                                            (xa_be_a64_fmov_imm8(xa_be_a64_f64_to_bits(f64("inf"))) == -1) &&
                                            (
                                                (xa_be_a64_fmov_imm8(xa_be_a64_u64_to_i64(9223372036854775808i128)) == -1) &&
                                                (
                                                    (xa_be_a64_inst_word(vec![sym("fmov-di"), 1, 112], 0, None) == 510529537) &&
                                                    (xa_be_a64_inst_word(vec![sym("fmov-di"), 31, 132], 0, None) == 510693407)
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )
}

/// Post-RA peephole checks: self/dead moves, frame reload forwarding (and non-frame refusal), cbz/cbnz fusion only with
/// dead flags on both paths, and `cset` sinking that stops at labels and `r` writers.
pub fn xa_be_a64_post_peep_selftest() -> Val {
    (
        (xa_be_a64_peep_post(vec![vec![sym("mov-rr"), 3, 3], vec![sym("ret")]]) == vec![vec![sym("ret")]]) &&
        (
            (xa_be_a64_peep_post(vec![vec![sym("mov-rr"), 4, 5], vec![sym("movz"), 4, 1, 0], vec![sym("ret")]]) == vec![vec![sym("movz"), 4, 1, 0], vec![sym("ret")]]) &&
            (
                (xa_be_a64_peep_post(vec![vec![sym("mov-rr"), 4, 5], vec![sym("add-i"), 4, 4, 1], vec![sym("ret")]]) == vec![vec![sym("mov-rr"), 4, 5], vec![sym("add-i"), 4, 4, 1], vec![sym("ret")]]) &&
                (
                    (xa_be_a64_peep_post(vec![vec![sym("stur-x"), 5, 29, -24], vec![sym("ldur-x"), 5, 29, -24], vec![sym("ret")]]) == vec![vec![sym("stur-x"), 5, 29, -24], vec![sym("ret")]]) &&
                    (
                        (xa_be_a64_peep_post(vec![vec![sym("str-x"), 5, 31, 16], vec![sym("ldr-x"), 6, 31, 16], vec![sym("ret")]]) == vec![vec![sym("str-x"), 5, 31, 16], vec![sym("mov-rr"), 6, 5], vec![sym("ret")]]) &&
                        (
                            (xa_be_a64_peep_post(vec![vec![sym("stur-x"), 5, 0, 8], vec![sym("ldur-x"), 6, 0, 8], vec![sym("ret")]]) == vec![vec![sym("stur-x"), 5, 0, 8], vec![sym("ldur-x"), 6, 0, 8], vec![sym("ret")]]) &&
                            (
                                (xa_be_a64_peep_post(vec![vec![sym("stur-x"), 5, 29, -8], vec![sym("ldur-x"), 6, 29, -16], vec![sym("ret")]]) == vec![vec![sym("stur-x"), 5, 29, -8], vec![sym("ldur-x"), 6, 29, -16], vec![sym("ret")]]) &&
                                (
                                    (xa_be_a64_peep_post(vec![
                                        vec![sym("cmp-i"), 3, 0],
                                        vec![sym("bcond"), "eq", 7],
                                        vec![sym("movz"), 0, 1, 0],
                                        vec![sym("ret")],
                                        vec![sym("lbl"), 7],
                                        vec![sym("movz"), 0, 2, 0],
                                        vec![sym("ret")]
                                    ]) == vec![
                                        vec![sym("cbz"), 3, 7],
                                        vec![sym("movz"), 0, 1, 0],
                                        vec![sym("ret")],
                                        vec![sym("lbl"), 7],
                                        vec![sym("movz"), 0, 2, 0],
                                        vec![sym("ret")]
                                    ]) &&
                                    (
                                        (xa_be_a64_peep_post(vec![
                                            vec![sym("cmp-i"), 3, 0],
                                            vec![sym("bcond"), "ne", 7],
                                            vec![sym("ret")],
                                            vec![sym("lbl"), 7],
                                            vec![sym("movz"), 0, 2, 0],
                                            vec![sym("ret")]
                                        ]) == vec![
                                            vec![sym("cbnz"), 3, 7],
                                            vec![sym("ret")],
                                            vec![sym("lbl"), 7],
                                            vec![sym("movz"), 0, 2, 0],
                                            vec![sym("ret")]
                                        ]) &&
                                        (
                                            (xa_be_a64_peep_post(vec![
                                                vec![sym("cmp-i"), 3, 0],
                                                vec![sym("bcond"), "eq", 7],
                                                vec![sym("ret")],
                                                vec![sym("lbl"), 7],
                                                vec![sym("cset"), 0, "eq"],
                                                vec![sym("ret")]
                                            ]) == vec![
                                                vec![sym("cmp-i"), 3, 0],
                                                vec![sym("bcond"), "eq", 7],
                                                vec![sym("ret")],
                                                vec![sym("lbl"), 7],
                                                vec![sym("cset"), 0, "eq"],
                                                vec![sym("ret")]
                                            ]) &&
                                            (
                                                (xa_be_a64_peep_post(vec![
                                                    vec![sym("cmp-i"), 3, 0],
                                                    vec![sym("bcond"), "ne", 7],
                                                    vec![sym("cset"), 0, "eq"],
                                                    vec![sym("ret")],
                                                    vec![sym("lbl"), 7],
                                                    vec![sym("ret")]
                                                ]) == vec![
                                                    vec![sym("cmp-i"), 3, 0],
                                                    vec![sym("bcond"), "ne", 7],
                                                    vec![sym("cset"), 0, "eq"],
                                                    vec![sym("ret")],
                                                    vec![sym("lbl"), 7],
                                                    vec![sym("ret")]
                                                ]) &&
                                                (
                                                    (xa_be_a64_peep_post(vec![
                                                        vec![sym("cmp-i"), 3, 0],
                                                        vec![sym("bcond"), "lt", 7],
                                                        vec![sym("ret")],
                                                        vec![sym("lbl"), 7],
                                                        vec![sym("ret")]
                                                    ]) == vec![
                                                        vec![sym("cmp-i"), 3, 0],
                                                        vec![sym("bcond"), "lt", 7],
                                                        vec![sym("ret")],
                                                        vec![sym("lbl"), 7],
                                                        vec![sym("ret")]
                                                    ]) &&
                                                    (
                                                        (xa_be_a64_peep_pre(vec![
                                                            vec![sym("fcmp-d"), 0, 1],
                                                            vec![sym("cset"), 0, "mi"],
                                                            vec![sym("adr-ldr-x"), 1, "rt_val_t"],
                                                            vec![sym("movz"), 2, 7, 0],
                                                            vec![sym("cmp-i"), 0, 0],
                                                            vec![sym("csel"), 0, 1, 2, "ne"]
                                                        ]) == vec![
                                                            vec![sym("fcmp-d"), 0, 1],
                                                            vec![sym("adr-ldr-x"), 1, "rt_val_t"],
                                                            vec![sym("movz"), 2, 7, 0],
                                                            vec![sym("cset"), 0, "mi"],
                                                            vec![sym("cmp-i"), 0, 0],
                                                            vec![sym("csel"), 0, 1, 2, "ne"]
                                                        ]) &&
                                                        (
                                                            (xa_be_a64_peep_pre(vec![
                                                                vec![sym("cset"), 0, "mi"],
                                                                vec![sym("lbl"), 9],
                                                                vec![sym("movz"), 2, 7, 0],
                                                                vec![sym("cmp-i"), 0, 0]
                                                            ]) == vec![
                                                                vec![sym("cset"), 0, "mi"],
                                                                vec![sym("lbl"), 9],
                                                                vec![sym("movz"), 2, 7, 0],
                                                                vec![sym("cmp-i"), 0, 0]
                                                            ]) &&
                                                            (
                                                                (xa_be_a64_peep_pre(vec![vec![sym("cset"), 0, "mi"], vec![sym("movz"), 0, 7, 0], vec![sym("cmp-i"), 0, 0]]) == vec![vec![sym("cset"), 0, "mi"], vec![sym("movz"), 0, 7, 0], vec![sym("cmp-i"), 0, 0]]) &&
                                                                (
                                                                    (xa_be_a64_peep_pre(vec![
                                                                        vec![sym("cset"), 0, "eq"],
                                                                        vec![sym("add-i"), 2, 1, 1],
                                                                        vec![sym("cmp-i"), 0, 0],
                                                                        vec![sym("csel"), 0, 2, 1, "ne"]
                                                                    ]) == vec![
                                                                        vec![sym("add-i"), 2, 1, 1],
                                                                        vec![sym("cset"), 0, "eq"],
                                                                        vec![sym("cmp-i"), 0, 0],
                                                                        vec![sym("csel"), 0, 2, 1, "ne"]
                                                                    ]) &&
                                                                    (
                                                                        (xa_be_a64_peep_pre(vec![
                                                                            vec![sym("cset"), 0, "eq"],
                                                                            vec![sym("neg-r"), 2, 1],
                                                                            vec![sym("cmp-i"), 0, 0],
                                                                            vec![sym("csel"), 0, 2, 1, "ne"]
                                                                        ]) == vec![
                                                                            vec![sym("neg-r"), 2, 1],
                                                                            vec![sym("cset"), 0, "eq"],
                                                                            vec![sym("cmp-i"), 0, 0],
                                                                            vec![sym("csel"), 0, 2, 1, "ne"]
                                                                        ]) &&
                                                                        (
                                                                            (xa_be_a64_elide_pure_leaf_frame(vec![
                                                                                vec![sym("lbl"), "f"],
                                                                                vec![sym("stp-pre"), 29, 30, 31, -2],
                                                                                vec![sym("mov-rr"), 29, 31],
                                                                                vec![sym("sub-i"), 31, 31, 16],
                                                                                vec![sym("stur-x"), 31, 29, -8],
                                                                                vec![sym("add-i"), 0, 0, 1],
                                                                                vec![sym("mov-rr"), 31, 29],
                                                                                vec![sym("ldp-post"), 29, 30, 31, 2],
                                                                                vec![sym("ret")]
                                                                            ], true, true, None, None) == vec![vec![sym("lbl"), "f"], vec![sym("add-i"), 0, 0, 1], vec![sym("ret")]]) &&
                                                                            (
                                                                                (xa_be_a64_elide_pure_leaf_frame(vec![
                                                                                    vec![sym("lbl"), "f"],
                                                                                    vec![sym("stp-pre"), 29, 30, 31, -2],
                                                                                    vec![sym("mov-rr"), 29, 31],
                                                                                    vec![sym("bl"), "g"],
                                                                                    vec![sym("ldp-post"), 29, 30, 31, 2],
                                                                                    vec![sym("ret")]
                                                                                ], true, true, None, None) == vec![
                                                                                    vec![sym("lbl"), "f"],
                                                                                    vec![sym("stp-pre"), 29, 30, 31, -2],
                                                                                    vec![sym("mov-rr"), 29, 31],
                                                                                    vec![sym("bl"), "g"],
                                                                                    vec![sym("ldp-post"), 29, 30, 31, 2],
                                                                                    vec![sym("ret")]
                                                                                ]) &&
                                                                                (
                                                                                    (xa_be_a64_elide_pure_leaf_frame(vec![
                                                                                        vec![sym("lbl"), "f"],
                                                                                        vec![sym("stp-pre"), 29, 30, 31, -2],
                                                                                        vec![sym("mov-rr"), 29, 31],
                                                                                        vec![sym("add-i"), 0, 0, 1],
                                                                                        vec![sym("ldp-post"), 29, 30, 31, 2],
                                                                                        vec![sym("ret")]
                                                                                    ], None, true, None, None) == vec![
                                                                                        vec![sym("lbl"), "f"],
                                                                                        vec![sym("stp-pre"), 29, 30, 31, -2],
                                                                                        vec![sym("mov-rr"), 29, 31],
                                                                                        vec![sym("add-i"), 0, 0, 1],
                                                                                        vec![sym("ldp-post"), 29, 30, 31, 2],
                                                                                        vec![sym("ret")]
                                                                                    ]) &&
                                                                                    (
                                                                                        (xa_be_a64_peep_pair_ldst(
                                                                                            vec![vec![sym("ldur-x"), 1, 29, -16], vec![sym("ldur-x"), 2, 29, -8], vec![sym("ret")]],
                                                                                            None
                                                                                        ) == vec![vec![sym("ldp-off"), 1, 2, 29, -2], vec![sym("ret")]]) &&
                                                                                        (
                                                                                            (xa_be_a64_peep_pair_ldst(
                                                                                                vec![vec![sym("str-d"), 0, 31, 16], vec![sym("str-d"), 1, 31, 24], vec![sym("ret")]],
                                                                                                None
                                                                                            ) == vec![vec![sym("stp-d-off"), 0, 1, 31, 2], vec![sym("ret")]]) &&
                                                                                            (
                                                                                                (xa_be_a64_peep_pair_ldst(
                                                                                                    vec![vec![sym("ldr-x"), 0, 0, 0], vec![sym("ldr-x"), 1, 0, 8], vec![sym("ret")]],
                                                                                                    None
                                                                                                ) == vec![vec![sym("ldr-x"), 0, 0, 0], vec![sym("ldr-x"), 1, 0, 8], vec![sym("ret")]]) &&
                                                                                                (
                                                                                                    (xa_be_a64_peep_pair_ldst(
                                                                                                        vec![vec![sym("ldr-x"), 1, 0, 0], vec![sym("ldr-x"), 1, 0, 8], vec![sym("ret")]],
                                                                                                        None
                                                                                                    ) == vec![vec![sym("ldr-x"), 1, 0, 0], vec![sym("ldr-x"), 1, 0, 8], vec![sym("ret")]]) &&
                                                                                                    (xa_be_a64_peep_pair_ldst(
                                                                                                        vec![vec![sym("ldr-x"), 1, 0, 512], vec![sym("ldr-x"), 2, 0, 520], vec![sym("ret")]],
                                                                                                        None
                                                                                                    ) == vec![vec![sym("ldr-x"), 1, 0, 512], vec![sym("ldr-x"), 2, 0, 520], vec![sym("ret")]])
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )
}

/// Combined P9 AArch64 peephole/NHR/f64-constant selftest returning t, or raising with the failing group's name.
pub fn xa_be_a64_p9_peep_selftest() -> Val {
    if (!al_truthy(&(xa_be_a64_fconst_selftest()))) {
        panic!("{}", "a64 P9 f64 constant selftest failed");
    } else if (!al_truthy(&(xa_be_a64_post_peep_selftest()))) {
        panic!("{}", "a64 P9 post-RA peephole selftest failed");
    } else if (!al_truthy(&(xa_be_a64_nhr_selftest()))) {
        panic!("{}", "a64 P9 NHR selftest failed");
    } else {
        true
    }
}

// local
fn xa_be_a64_hc_imm_weight(op: Val, idx: Val, c: Val) -> i64 {
    if ((!numberp(c)) || f64p(c)) {
        0
    } else if (((op == "l.mul") || (op == "l.umulh") || (op == "l.mulh")) && (idx == 1)) {
        if ((c < 0) || (c > 65535)) {
            8
        } else if (c > 1) {
            3
        } else {
            0
        }
    } else if (((op == "l.udiv") || (op == "l.sdiv")) && (idx == 0)) {
        if ((c < 0) || (c > 65535)) {
            6
        } else {
            0
        }
    } else if ((op == "l.add") ||
        (op == "l.sub") ||
        (op == "l.lt") ||
        (op == "l.le") ||
        (op == "l.gt") ||
        (op == "l.ge") ||
        (op == "l.eq") ||
        (op == "l.ne")) {
        if ((c >= 0) && (c <= 4095)) {
            0
        } else if ((c < 0) || (c > 65535)) {
            6
        } else {
            2
        }
    } else {
        0
    }
}

// local
fn xa_be_a64_hc_add_cnt(c: Val, w: i64, cnt_m: Val, ks: Val) -> Val {
    if (w <= 0) {
        cons(cnt_m, ks)
    } else {
        let prev = (if cnt_m.contains_key(c) { cnt_m.get(c) } else { 0 });
        let nks = (if (prev == 0) { cons(c, ks) } else { ks });
        cons(map_put(cnt_m, c, al_wrap((prev + w))), nks)
    }
}

// local
fn xa_be_a64_hc_count_insts(insts: Vec<Val>, i: i64, n: i64, valtbl: Val, cnt_m: Val, ks: Val) -> Val {
    if (i >= n) {
        cons(cnt_m, ks)
    } else {
        let ins = al_vec_ref(insts, i);
        let op = xa_air_inst_op(ins).to_string();
        let args = xa_air_inst_args(ins);
        let dsts = xa_air_inst_dsts(ins);
        let i64_ok = (
            pairp(dsts) &&
            (
                (xa_air_v_dst_type(head(dsts)).to_string() == "i64") ||
                (
                    (xa_air_v_dst_type(head(dsts)).to_string() == "b1") &&
                    (
                        pairp(args) &&
                        (
                            pairp(tail(args)) &&
                            (
                                ((xa_air_v_op_type(nth(0, args), valtbl)).to_string() == "i64") &&
                                ((xa_air_v_op_type(nth(1, args), valtbl)).to_string() == "i64")
                            )
                        )
                    )
                )
            )
        );
        if ((!al_truthy(&(i64_ok))) ||
            (!pairp(args)) ||
            (!pairp(tail(args))) ||
            ((op == "l.add") && (nth(1, args) == vec![sym("imm-i"), 0]))) {
            xa_be_a64_hc_count_insts(insts, al_wrap((i + 1)), n, valtbl, cnt_m, ks)
        } else {
            let a0 = nth(0, args);
            let a1 = nth(1, args);
            let r0 = if al_eq(xa_air_v_op_tag(a0), sym("imm-i")) {
                xa_be_a64_hc_add_cnt(xa_air_v_op_arg1(a0), xa_be_a64_hc_imm_weight(op, 0, xa_air_v_op_arg1(a0)), cnt_m, ks)
            } else {
                cons(cnt_m, ks)
            };
            let r1 = if al_eq(xa_air_v_op_tag(a1), sym("imm-i")) {
                xa_be_a64_hc_add_cnt(xa_air_v_op_arg1(a1), xa_be_a64_hc_imm_weight(op, 1, xa_air_v_op_arg1(a1)), head(r0), tail(r0))
            } else {
                r0
            };
            xa_be_a64_hc_count_insts(insts, al_wrap((i + 1)), n, valtbl, head(r1), tail(r1))
        }
    }
}

// local
fn xa_be_a64_hc_count_blks(bids: Val, bm: Val, valtbl: Val, cnt_m: Val, ks: Val) -> Val {
    if bids.is_none() {
        cons(cnt_m, ks)
    } else {
        let iv = bm.get(head(bids));
        let r = xa_be_a64_hc_count_insts(iv, 0, iv.len(), valtbl, cnt_m, ks);
        xa_be_a64_hc_count_blks(tail(bids), bm, valtbl, head(r), tail(r))
    }
}

// local
fn xa_be_a64_hc_pick_best(ks: Val, cnt_m: Val, taken: Val, best_k: Val, best_w: i64) -> Val {
    if ks.is_none() {
        best_k
    } else {
        let k = head(ks);
        let w = cnt_m.get(k);
        if ((!taken.contains_key(k)) && (w > best_w)) {
            xa_be_a64_hc_pick_best(tail(ks), cnt_m, taken, k, w)
        } else {
            xa_be_a64_hc_pick_best(tail(ks), cnt_m, taken, best_k, best_w)
        }
    }
}

// local
fn xa_be_a64_hc_pick_n(ks: Val, cnt_m: Val, valtbl: Val, rem: i64, id: i64, km: Val, ins_acc: Val) -> Val {
    if (rem <= 0) {
        vec![km, reverse(ins_acc), id]
    } else {
        let bk = xa_be_a64_hc_pick_best(ks, cnt_m, km, None, 3);
        if bk.is_none() {
            vec![km, reverse(ins_acc), id]
        } else {
            let fr = xa_air_opt_fresh_var("_a64k_", id, valtbl);
            let vn = head(fr);
            let mi = xa_air_mk_inst(
                vec![vec![vn, "i64"]],
                "l.add",
                vec![vec![sym("imm-i"), bk], vec![sym("imm-i"), 0]],
                None,
                None,
                None
            );
            xa_be_a64_hc_pick_n(ks, cnt_m, valtbl, al_wrap((rem - 1)), tail(fr), map_put(km, bk, vn), cons(mi, ins_acc))
        }
    }
}

// local
fn xa_be_a64_hc_rw_insts(insts: Vec<Val>, i: i64, n: i64, valtbl: Val, km: Val, acc: Val, chg: Val) -> Val {
    if (i >= n) {
        if al_truthy(&(chg)) {
            xa_air_list_to_vec(reverse(acc))
        } else {
            None
        }
    } else {
        let ins = al_vec_ref(insts, i);
        let op = xa_air_inst_op(ins).to_string();
        let args = xa_air_inst_args(ins);
        let dsts = xa_air_inst_dsts(ins);
        let i64_ok = (
            pairp(dsts) &&
            (
                (xa_air_v_dst_type(head(dsts)).to_string() == "i64") ||
                (
                    (xa_air_v_dst_type(head(dsts)).to_string() == "b1") &&
                    (
                        pairp(args) &&
                        (
                            pairp(tail(args)) &&
                            (
                                ((xa_air_v_op_type(nth(0, args), valtbl)).to_string() == "i64") &&
                                ((xa_air_v_op_type(nth(1, args), valtbl)).to_string() == "i64")
                            )
                        )
                    )
                )
            )
        );
        if ((!al_truthy(&(i64_ok))) ||
            (!pairp(args)) ||
            (!pairp(tail(args))) ||
            ((op == "l.add") && (nth(1, args) == vec![sym("imm-i"), 0]))) {
            xa_be_a64_hc_rw_insts(insts, al_wrap((i + 1)), n, valtbl, km, cons(ins, acc), chg)
        } else {
            let a0 = nth(0, args);
            let a1 = nth(1, args);
            let h0 = (
                al_eq(xa_air_v_op_tag(a0), sym("imm-i")) &&
                (
                    (xa_be_a64_hc_imm_weight(op, 0, xa_air_v_op_arg1(a0)) > 0) &&
                    km.contains_key(xa_air_v_op_arg1(a0))
                )
            );
            let h1 = (
                al_eq(xa_air_v_op_tag(a1), sym("imm-i")) &&
                (
                    (xa_be_a64_hc_imm_weight(op, 1, xa_air_v_op_arg1(a1)) > 0) &&
                    km.contains_key(xa_air_v_op_arg1(a1))
                )
            );
            if (al_truthy(&(h0)) || al_truthy(&(h1))) {
                let na0 = (if al_truthy(&(h0)) { vec![sym("var"), km.get(xa_air_v_op_arg1(a0))] } else { a0 });
                let na1 = (if al_truthy(&(h1)) { vec![sym("var"), km.get(xa_air_v_op_arg1(a1))] } else { a1 });
                let nins = xa_air_mk_inst(
                    dsts,
                    xa_air_inst_op(ins),
                    cons(na0, cons(na1, tail(tail(args)))),
                    xa_air_inst_facts(ins),
                    xa_air_inst_src(ins),
                    xa_air_inst_attrs(ins)
                );
                xa_be_a64_hc_rw_insts(insts, al_wrap((i + 1)), n, valtbl, km, cons(nins, acc), true)
            } else {
                xa_be_a64_hc_rw_insts(insts, al_wrap((i + 1)), n, valtbl, km, cons(ins, acc), chg)
            }
        }
    }
}

// local
fn xa_be_a64_hc_rw_blks(bids: Val, bm: Val, valtbl: Val, km: Val) -> Val {
    if bids.is_none() {
        bm
    } else {
        let b = head(bids);
        let iv = bm.get(b);
        let nv = xa_be_a64_hc_rw_insts(iv, 0, iv.len(), valtbl, km, None, None);
        xa_be_a64_hc_rw_blks(tail(bids), (if nv.is_none() { bm } else { map_put(bm, b, nv) }), valtbl, km)
    }
}

// local
fn xa_be_a64_hc_loops(hdrs: Val, hm: Val, preds_m: Val, rn: Val, rpo: Val, blocks: Val, blkidx: Val, valtbl: Val, bm: Val, entry_ins: Val, id: i64, chg: Val) -> Val {
    if hdrs.is_none() {
        vec![bm, entry_ins, id, chg]
    } else {
        let h = head(hdrs);
        let li = xa_air_opt_licm_loop_info(h, hm, preds_m, rn, rpo, bm, blocks, blkidx, valtbl);
        let bids = nth(1, li);
        let pre = nth(2, li);
        if (pre.is_none() || (!(al_truthy(&(xa_air_opt_lh_loop_safe_p(bids, bm)))))) {
            xa_be_a64_hc_loops(tail(hdrs), hm, preds_m, rn, rpo, blocks, blkidx, valtbl, bm, entry_ins, id, chg)
        } else {
            let cr = xa_be_a64_hc_count_blks(bids, bm, valtbl, HashMap::new(), None);
            let pr = xa_be_a64_hc_pick_n(tail(cr), head(cr), valtbl, 6, id, HashMap::new(), None);
            let km = nth(0, pr);
            let pins = nth(1, pr);
            if pins.is_none() {
                xa_be_a64_hc_loops(tail(hdrs), hm, preds_m, rn, rpo, blocks, blkidx, valtbl, bm, entry_ins, nth(2, pr), chg)
            } else {
                let bm1 = xa_be_a64_hc_rw_blks(bids, bm, valtbl, km);
                if al_eq(pre, sym("entry")) {
                    xa_be_a64_hc_loops(tail(hdrs), hm, preds_m, rn, rpo, blocks, blkidx, valtbl, bm1, xa_append_fast(entry_ins, pins), nth(2, pr), true)
                } else {
                    let pv = bm1.get(pre);
                    let npv = xa_air_opt_licm_vec_append(pv, 0, pv.len(), pins, None);
                    xa_be_a64_hc_loops(tail(hdrs), hm, preds_m, rn, rpo, blocks, blkidx, valtbl, map_put(bm1, pre, npv), entry_ins, nth(2, pr), true)
                }
            }
        }
    }
}

/// Hoist up to 6 multi-instruction / >12-bit immediates out of call-free natural loops on AArch64.
pub fn xa_be_a64_hoist_loop_consts(fn_: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let nb = (if vecp(blocks) { blocks.len() } else { 0 });
    let blkidx = xa_air_fn_blkidx(fn_);
    if ((nb <= 1) ||
        blkidx.is_none() ||
        al_truthy(&(xa_air_v_has_attr_p(xa_air_fn_attrs(fn_), "isr"))) ||
        (!(al_truthy(&(xa_air_opt_licm_has_retreat_p(blocks, 0, nb, blkidx))))) ||
        al_truthy(&(xa_air_opt_has_handler_p(blocks, 0, nb))) ||
        al_truthy(&(xa_air_opt_rpo_has_hcase_p(xa_air_opt_licm_iota(0, nb, None), blocks)))) {
        fn_
    } else {
        let valtbl = xa_air_fn_valtbl(fn_);
        let pri = xa_air_opt_blks_pri(blocks, blkidx);
        let preds_m = nth(0, pri);
        let rpo = nth(1, pri);
        let idom = nth(2, pri);
        let hm = xa_air_opt_licm_backedges(rpo, blocks, blkidx, idom, HashMap::new());
        if (hm.len() == 0) {
            fn_
        } else {
            let rn = xa_air_opt_build_rpo_num(rpo, 0, HashMap::new());
            let bm0 = xa_air_opt_licm_bm_init(blocks, 0, nb, HashMap::new());
            let hdrs = xa_air_opt_licm_headers(rpo, hm, None);
            let res = xa_be_a64_hc_loops(hdrs, hm, preds_m, rn, rpo, blocks, blkidx, valtbl, bm0, None, 0, None);
            if (!(al_truthy(&(nth(3, res))))) {
                fn_
            } else {
                let blks = xa_air_opt_licm_blks_from_bm(blocks, 0, nb, nth(0, res), None);
                let blks2 = if (nth(1, res)).is_none() {
                    blks
                } else {
                    xa_air_opt_licm_entry_pre(blks, nth(1, res), blkidx, valtbl)
                };
                xa_air_opt_rebuild_fn(fn_, xa_air_list_to_vec(blks2))
            }
        }
    }
}

