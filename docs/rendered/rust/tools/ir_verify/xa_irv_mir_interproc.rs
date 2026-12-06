// [Alien pure view (rust) | 31 fns, 0 structs | 0 effectful]
fn cons<A, B, A0: Into<A>, B0: Into<B>>(a: A0, b: B0) -> (A, B) { (a.into(), b.into()) }
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// SysV GPR argument mask for a fixed arity `n` (rdi, rsi, rdx, rcx, r8, r9 in order; 6 or more means all six).
// local
fn xav_amir_arity_mask(n: i64) -> i64 {
    match n {
        0 => {
            0
        }
        1 => {
            128
        }
        2 => {
            192
        }
        3 => {
            196
        }
        4 => {
            198
        }
        5 => {
            454
        }
        _ => {
            966
        }
    }
}

/// GPRs a direct `rt_*` call or jump reads as arguments (the registers xav-amir-call-prov-err checks), or 0 for a trap.
// local
fn xav_amir_rt_use_mask(tgt: String) -> i64 {
    if (tgt == "rt_call_clo") {
        196
    } else if al_truthy(&(xav_rt_variadic_name_p(tgt))) {
        192
    } else if (tgt == "rt_unwind_return") {
        128
    } else if al_truthy(&(xav_trap_label_p(tgt))) {
        0
    } else if (tgt == "rt_tail_guard_chk") {
        2049
    } else if (tgt == "rt_alloc_clo") {
        198
    } else {
        xav_amir_arity_mask(xav_amir_rt_arity(tgt))
    }
}

/// Locate the `lea-rip r11, lbl` target of a `rt_tail_guard` transfer within the preceding `rem` instructions of
/// the same straight-line code, or nil.
// local
fn xav_amir_tg_target(imap: XaiInstVec, i: i64, rem: i64) -> Val {
    if ((i < 0) || (rem < 0)) {
        None
    } else {
        let ins = al_at(imap, i);
        let op = head(ins);
        if ((op == 15) && (xav_i1(ins) == 11) && stringp(xav_i2(ins))) {
            xav_i2(ins)
        } else if ((op == 0) || (op == 9) || (op == 59)) {
            None
        } else if (!((xav_gpr_write_superset(ins) & 2048) == 0)) {
            None
        } else {
            xav_amir_tg_target(imap, al_wrap((i - 1)), al_wrap((rem - 1)))
        }
    }
}

/// Proven SysV argument mask of the dynamic closure dispatch through `treg` at `i + 1`: scanning backward within
/// straight-line code, `treg` must be last written by the code-pointer load `(2 treg clo 4)`, and `clo` (followed back
/// through plain `mov` copies, never otherwise rewritten) must have passed the exact arity guard
/// `(2 r clo 12) (10 r K) (5|6 "ne" ...)` whose fallthrough reaches the dispatch, proving `K` (0..6) arguments.
/// Anything else (no guard, no branch, another register, a call or label on the way) fails closed to all six (966).
// local
fn xav_amir_clo_arity_mask(imap: XaiInstVec, i: i64, treg: i64) -> i64 {
    xav_amir_clo_tgt_scan(imap, i, 24, treg)
}

/// Find the code-pointer load `(2 treg clo 4)` that last wrote `treg`, then look for `clo`'s arity guard.
// local
fn xav_amir_clo_tgt_scan(imap: XaiInstVec, i: i64, rem: i64, treg: i64) -> i64 {
    if ((i < 0) || (rem < 0)) {
        966
    } else {
        let ins = al_at(imap, i);
        let op = head(ins);
        if ((op == 0) || (op == 9) || (op == 59)) {
            966
        } else if ((xav_gpr_write_superset(ins) & xav_bitm(treg)) == 0) {
            xav_amir_clo_tgt_scan(imap, al_wrap((i - 1)), al_wrap((rem - 1)), treg)
        } else if ((op == 2) &&
            (xav_i1(ins) == treg) &&
            (xav_i3(ins) == 4) &&
            al_truthy(&(fixnump(xav_i2(ins)))) &&
            (!(xav_i2(ins) == treg))) {
            xav_amir_clo_chk_scan(imap, al_wrap((i - 1)), al_wrap((rem - 1)), xav_i2(ins))
        } else {
            966
        }
    }
}

/// Look backward for the arity guard `(2 r clo 12) (10 r K) (5|6 "ne" ...)` of closure register `clo`, following plain
/// `mov clo, src` copies to `src`; any other write to `clo`, a call or a label fails closed (966).
// local
fn xav_amir_clo_chk_scan(imap: XaiInstVec, i: i64, rem: i64, clo: i64) -> i64 {
    if ((i < 2) || (rem < 0)) {
        966
    } else {
        let ins = al_at(imap, i);
        let op = head(ins);
        if ((op == 0) || (op == 9) || (op == 59)) {
            966
        } else if (((op == 5) || (op == 6)) && (xav_i1(ins) == "ne")) {
            let cmp = al_at(imap, al_wrap((i - 1)));
            let ld = al_at(imap, al_wrap((i - 2)));
            if ((head(cmp) == 10) &&
                (head(ld) == 2) &&
                (xav_i1(cmp) == xav_i1(ld)) &&
                (xav_i2(ld) == clo) &&
                (xav_i3(ld) == 12) &&
                (!(xav_i1(ld) == clo)) &&
                al_truthy(&(fixnump(xav_i2(cmp)))) &&
                (xav_i2(cmp) >= 0) &&
                (xav_i2(cmp) <= 6)) {
                xav_amir_arity_mask(xav_i2(cmp))
            } else {
                xav_amir_clo_chk_scan(imap, al_wrap((i - 1)), al_wrap((rem - 1)), clo)
            }
        } else if ((xav_gpr_write_superset(ins) & xav_bitm(clo)) == 0) {
            xav_amir_clo_chk_scan(imap, al_wrap((i - 1)), al_wrap((rem - 1)), clo)
        } else if ((op == 1) && (xav_i1(ins) == clo) && al_truthy(&(fixnump(xav_i2(ins))))) {
            xav_amir_clo_chk_scan(imap, al_wrap((i - 1)), al_wrap((rem - 1)), xav_i2(ins))
        } else {
            966
        }
    }
}

/// True when block `[idx, end)` is a trap-only leaf: it touches no memory and no stack (no load, store, lea, push,
/// pop or string move) and ends in a non-returning trap transfer, so frame spills feeding only it are dead.
// local
fn xav_amir_trap_leaf_blk_p(imap: XaiInstVec, idx: i64, end: i64, saw_trap: bool) -> bool {
    if (idx >= end) {
        saw_trap
    } else {
        let ins = al_at(imap, idx);
        let op = head(ins);
        if (((op == 9) || (op == 7) || (op == 8)) && al_truthy(&(xav_trap_label_p(xav_i1(ins))))) {
            xav_amir_trap_leaf_blk_p(imap, al_wrap((idx + 1)), end, true)
        } else if ((op == 9) ||
            (op == 59) ||
            (op == 60) ||
            (op == 21) ||
            (op == 5) ||
            (op == 6) ||
            (op == 7) ||
            (op == 8) ||
            (op == 14) ||
            (op == 18) ||
            (op == 19) ||
            (op == 20) ||
            (op == 53) ||
            (op == 54) ||
            (op == 55) ||
            (op == 148)) {
            None
        } else if ((op == 1) && ((xav_i2(ins) == 4) || (xav_i2(ins) == 5))) {
            None
        } else if al_truthy(&({
            let (mk, _b, _d, _w) = xav_amir_mem_info(ins);
            (!(mk == 0))
        })) {
            None
        } else {
            xav_amir_trap_leaf_blk_p(imap, al_wrap((idx + 1)), end, saw_trap)
        }
    }
}

/// Scan backward before a `ret` at `i + 1` within straight-line code for the explicit publication `(4 11 K)
/// (71 216 11)` or `(150 216 K)` plus a `(71 224 r)` marker with no intervening call, label, branch, syscall or
/// `(150 224 0)`: the proven count 2..4, or 1 when unproven. The count must come from the gs:[216] write closest to
/// the `ret`, so any other gs:[216] or gs:[224] immediate write, a second gs:[216] write, or an r11 rewrite between
/// `(4 11 K)` and `(71 216 11)` fails closed to 1.
// local
fn xav_amir_ret_mv_k_loop(imap: XaiInstVec, i: i64, rem: i64, has224: bool, saw216: bool, k: i64) -> i64 {
    if ((i < 0) || (rem < 0) || (al_truthy(&(has224)) && (k >= 2))) {
        if (al_truthy(&(has224)) && (k >= 2)) {
            if (k > 4) {
                4
            } else {
                k
            }
        } else {
            1
        }
    } else {
        let ins = al_at(imap, i);
        let op = head(ins);
        let gs_off = (if ((op == 71) || (op == 150)) { xav_i1(ins) } else { -1 });
        if ((op == 0) ||
            (op == 9) ||
            (op == 59) ||
            (op == 53) ||
            (op == 5) ||
            (op == 6) ||
            (op == 7) ||
            (op == 8) ||
            (op == 21) ||
            (op == 60)) {
            1
        } else if ((op == 71) && (gs_off == 224)) {
            xav_amir_ret_mv_k_loop(imap, al_wrap((i - 1)), al_wrap((rem - 1)), true, saw216, k)
        } else if (((op == 150) && (gs_off == 224)) || ((gs_off == 216) && (al_truthy(&(saw216)) || (k >= 2)))) {
            1
        } else if ((op == 71) && (gs_off == 216)) {
            if (xav_i2(ins) == 11) {
                xav_amir_ret_mv_k_loop(imap, al_wrap((i - 1)), al_wrap((rem - 1)), has224, true, k)
            } else {
                1
            }
        } else if ((op == 150) && (gs_off == 216)) {
            let iv = xav_i2(ins);
            if (al_truthy(&(fixnump(iv))) && (iv >= 2) && (iv <= 8)) {
                xav_amir_ret_mv_k_loop(imap, al_wrap((i - 1)), al_wrap((rem - 1)), has224, None, iv)
            } else {
                1
            }
        } else if (al_truthy(&(saw216)) && (op == 4) && (xav_i1(ins) == 11)) {
            let iv = xav_i2(ins);
            if (al_truthy(&(fixnump(iv))) && (iv >= 2) && (iv <= 8)) {
                xav_amir_ret_mv_k_loop(imap, al_wrap((i - 1)), al_wrap((rem - 1)), has224, None, iv)
            } else {
                1
            }
        } else if (al_truthy(&(saw216)) && (!((xav_gpr_write_superset(ins) & 2048) == 0))) {
            1
        } else {
            xav_amir_ret_mv_k_loop(imap, al_wrap((i - 1)), al_wrap((rem - 1)), has224, saw216, k)
        }
    }
}

/// Uses of a direct, conditional or indirect transfer `ins` at `idx` for xav-amir-blk-arg-sum:
/// `(values use-mask def-mask callee)`, `callee` a user target string whose live-on-entry mask also flows in, or nil.
// local
fn xav_amir_xfer_arg_use(imap: XaiInstVec, ins: Vec<Val>, idx: i64, is_jtbl: bool) -> (i64, i64, Val) {
    let op = head(ins);
    let tgt = (if ((op == 5) || (op == 6)) { xav_i2(ins) } else { xav_i1(ins) });
    let call_p = ((op == 9) || (op == 59));
    if ((op == 59) || (op == 60)) {
        ((xav_bitm(tgt) | if ((op == 60) && al_truthy(&(is_jtbl))) {
            0
        } else {
            (1024 | xav_amir_clo_arity_mask(imap, al_wrap((idx - 1)), tgt))
        }), (if al_truthy(&(call_p)) { 263 } else { 0 }), None)
    } else if (tgt == "rt_tail_guard") {
        let rtgt = xav_amir_tg_target(imap, al_wrap((idx - 1)), 12);
        if ((rtgt == "rt_b_apply") || (rtgt == "rt_b_funcall")) {
            (2241, 0, None)
        } else if (stringp(rtgt) && (!(al_truthy(&(string_eq_at(rtgt, 0, "rt_")))))) {
            (2049, 0, rtgt)
        } else {
            ((3073 | xav_amir_clo_arity_mask(imap, al_wrap((idx - 1)), 11)), 0, None)
        }
    } else if (stringp(tgt) && al_truthy(&(string_eq_at(tgt, 0, "rt_")))) {
        (xav_amir_rt_use_mask(tgt), (if (!al_truthy(&(call_p))) { 0 } else { (if ((tgt == "rt_b_funcall") || (tgt == "rt_b_apply") || (tgt == "rt_call_clo")) { 263 } else { 1 }) }), None)
    } else if stringp(tgt) {
        (0, (if al_truthy(&(call_p)) { 263 } else { 0 }), tgt)
    } else {
        (966, (if al_truthy(&(call_p)) { 263 } else { 0 }), None)
    }
}

/// Summarize block `[idx, end)` for conservative live-on-entry GPR reads (mask 53199: every GPR but rsp/rbp/r12/r13):
/// `(values use-mask def-mask user-callees)` where each user callee is `(tgt . avail)`, `avail` the registers the
/// block has not yet defined at the transfer. Only full writes define a register (cmov, setcc, partial and implicit
/// writes never do); a frame spill feeding a trap-only leaf successor (`trap-succ`) is no use. A multi-value count store
/// `(71 216 r)` or `(150 216 K)` uses the rdx/rcx/r8 registers its count returns (all three when the count is not an
/// adjacent constant), since a caller reads them as values after the call.
// local
fn xav_amir_blk_arg_sum(imap: XaiInstVec, idx: i64, end: i64, l2b: XaiStrIntMap, is_jtbl: bool, trap_succ: bool, used: i64, defd: i64, callees: Vec<Val>) -> Val {
    if (idx >= end) {
        (used, defd, callees)
    } else {
        let ins = al_at(imap, idx);
        let op = head(ins);
        let avail = (53199 & (defd ^ 65535));
        match op {
            5 | 6 | 7 | 8 => {
                if l2b.contains_key(xav_lbl_key((if ((op == 5) || (op == 6)) { xav_i2(ins) } else { xav_i1(ins) }))) {
                    xav_amir_blk_arg_sum(imap, al_wrap((idx + 1)), end, l2b, is_jtbl, trap_succ, used, defd, callees)
                } else {
                    xav_amir_blk_arg_xfer(imap, ins, idx, end, l2b, is_jtbl, trap_succ, used, defd, callees, avail)
                }
            }
            9 | 59 | 60 => {
                xav_amir_blk_arg_xfer(imap, ins, idx, end, l2b, is_jtbl, trap_succ, used, defd, callees, avail)
            }
            21 => {
                xav_amir_blk_arg_sum(imap, al_wrap((idx + 1)), end, l2b, is_jtbl, trap_succ, (used | (1 & avail)), defd, callees)
            }
            18 => {
                if ((al_wrap((idx + 20)) == end) && al_truthy(&(xav_amir_catch_arena_unwind_p(imap, idx, end)))) {
                    ((used | (512 & avail)), defd, callees)
                } else {
                    xav_amir_blk_arg_plain(imap, ins, op, idx, end, l2b, is_jtbl, trap_succ, used, defd, callees, avail)
                }
            }
            4 => {
                if ((al_wrap((idx + 11)) == end) && al_truthy(&(xav_amir_catch_ret_tail_p(imap, idx, end)))) {
                    let k = xav_i2(ins);
                    let rm = (if (k >= 4) { 902 } else { (if (k == 3) { 646 } else { 644 }) });
                    ((used | (rm & avail)), defd, callees)
                } else {
                    xav_amir_blk_arg_plain(imap, ins, op, idx, end, l2b, is_jtbl, trap_succ, used, defd, callees, avail)
                }
            }
            71 => {
                if (xav_i1(ins) == 216) {
                    let r = xav_i2(ins);
                    let prv = (if (idx > 0) { al_at(imap, al_wrap((idx - 1))) } else { None });
                    let k = if (pairp(prv) && (head(prv) == 4) && (xav_i1(prv) == r) && al_truthy(&(fixnump(xav_i2(prv))))) {
                        xav_i2(prv)
                    } else {
                        4
                    };
                    let rm = (xav_bitm(r) | xav_amir_mv_need_mask(k));
                    xav_amir_blk_arg_sum(imap, al_wrap((idx + 1)), end, l2b, is_jtbl, trap_succ, (used | (rm & avail)), defd, callees)
                } else {
                    xav_amir_blk_arg_plain(imap, ins, op, idx, end, l2b, is_jtbl, trap_succ, used, defd, callees, avail)
                }
            }
            150 => {
                if (xav_i1(ins) == 216) {
                    let iv = xav_i2(ins);
                    let rm = xav_amir_mv_need_mask((if al_truthy(&(fixnump(iv))) { iv } else { 4 }));
                    xav_amir_blk_arg_sum(imap, al_wrap((idx + 1)), end, l2b, is_jtbl, trap_succ, (used | (rm & avail)), defd, callees)
                } else {
                    xav_amir_blk_arg_plain(imap, ins, op, idx, end, l2b, is_jtbl, trap_succ, used, defd, callees, avail)
                }
            }
            140 => {
                if ((al_wrap((idx + 1)) < end) &&
                    al_truthy(&(xav_amir_setcc_zext_p(al_at(imap, al_wrap((idx + 1))), ins)))) {
                    xav_amir_blk_arg_sum(imap, al_wrap((idx + 2)), end, l2b, is_jtbl, trap_succ, used, (defd | (xav_bitm(xav_i2(ins)) & 53199)), callees)
                } else {
                    xav_amir_blk_arg_plain(imap, ins, op, idx, end, l2b, is_jtbl, trap_succ, used, defd, callees, avail)
                }
            }
            3 => {
                if (al_truthy(&(trap_succ)) && (xav_i1(ins) == 5)) {
                    xav_amir_blk_arg_sum(imap, al_wrap((idx + 1)), end, l2b, is_jtbl, trap_succ, used, defd, callees)
                } else {
                    xav_amir_blk_arg_plain(imap, ins, op, idx, end, l2b, is_jtbl, trap_succ, used, defd, callees, avail)
                }
            }
            _ => {
                xav_amir_blk_arg_plain(imap, ins, op, idx, end, l2b, is_jtbl, trap_succ, used, defd, callees, avail)
            }
        }
    }
}

/// xav-amir-blk-arg-sum step for a non-local transfer (xav-amir-xfer-arg-use): its argument uses, return-register
/// definitions and user callee edge.
// local
fn xav_amir_blk_arg_xfer(imap: XaiInstVec, ins: Vec<Val>, idx: i64, end: i64, l2b: XaiStrIntMap, is_jtbl: bool, trap_succ: bool, used: i64, defd: i64, callees: Vec<Val>, avail: i64) -> Val {
    let (rm, dm, callee) = xav_amir_xfer_arg_use(imap, ins, idx, is_jtbl);
    xav_amir_blk_arg_sum(imap, al_wrap((idx + 1)), end, l2b, is_jtbl, trap_succ, (used | (rm & avail)), (defd | (dm & 53199)), (if callee.is_none() { callees } else { cons(cons(callee, avail), callees) }))
}

/// xav-amir-blk-arg-sum step for any other instruction: its GPR reads are uses, and only a full write (never cmov,
/// setcc, bsf/bsr or syscall) defines its destination.
// local
fn xav_amir_blk_arg_plain(imap: XaiInstVec, ins: Vec<Val>, op: i64, idx: i64, end: i64, l2b: XaiStrIntMap, is_jtbl: bool, trap_succ: bool, used: i64, defd: i64, callees: Vec<Val>, avail: i64) -> Val {
    let (rm, wm, _xr, _xw) = xav_amir_rw_masks(ins);
    let full_w = (!((op == 76) || (op == 140) || (op == 78) || (op == 139) || (op == 53)));
    xav_amir_blk_arg_sum(imap, al_wrap((idx + 1)), end, l2b, is_jtbl, trap_succ, (used | (rm & avail)), (if al_truthy(&(full_w)) { (defd | (wm & 53199)) } else { defd }), callees)
}

/// Summarize every block `b` in `[b, nb)` of one MIR function into `(vec use-mask def-mask succs callees)`; a block
/// whose successors cannot be resolved reads every GPR (53199): unreachable it adds nothing, reachable the verifier
/// rejects its function anyway. Returns (values t acc acyclic), `acyclic` when every successor follows its block
/// (one backward pass then reaches the liveness fixed point).
// local
fn xav_amir_fn_arg_blks(b: i64, nb: i64, bmap: XaiBlkVec, imap: XaiInstVec, llist: Vec<Val>, l2b: XaiStrIntMap, fn_name: String, has_jtbl: bool, jtbl_map: XaiJtblMap, acc: HashMap<i64, Val>, acyc: bool) -> Val {
    if (b >= nb) {
        (true, acc, acyc)
    } else {
        let (succs, is_jtbl, err, _dt) = xav_amir_block_succs(b, nb, bmap, imap, llist, l2b, fn_name, has_jtbl, jtbl_map);
        if (!err.is_none()) {
            xav_amir_fn_arg_blks(al_wrap((b + 1)), nb, bmap, imap, llist, l2b, fn_name, has_jtbl, jtbl_map, map_put(acc, b, vec![53199, 0, None, None]), acyc)
        } else {
            let br = al_at(bmap, b);
            let trap_succ = if pairp(succs) {
                if tail(succs).is_none() {
                    {
                        let sbr = al_at(bmap, head(succs));
                        xav_amir_trap_leaf_blk_p(imap, head(sbr), tail(sbr), None)
                    }
                } else {
                    None
                }
            } else {
                None
            };
            let (u, d, cs) = xav_amir_blk_arg_sum(imap, head(br), tail(br), l2b, is_jtbl, trap_succ, 0, 0, None);
            xav_amir_fn_arg_blks(al_wrap((b + 1)), nb, bmap, imap, llist, l2b, fn_name, has_jtbl, jtbl_map, map_put(acc, b, vec![u, d, succs, cs]), (if al_truthy(&(acyc)) { xav_amir_succs_after_p(succs, b) } else { None }))
        }
    }
}

/// True when every successor block id in `succs` is greater than `b` (no back edge or self loop).
// local
fn xav_amir_succs_after_p(succs: XaiIntList, b: i64) -> bool {
    if succs.is_none() {
        true
    } else if (head(succs) <= b) {
        None
    } else {
        xav_amir_succs_after_p(tail(succs), b)
    }
}

/// Live-on-entry mask of block 0 under the current callee masks: one backward pass for an acyclic CFG, else the
/// iterated fixed point (xav-amir-fn-liveness-fix).
// local
fn xav_amir_fn_live_in(nb: i64, bsum: HashMap<i64, Val>, masks: XaiStrIntMap, acyc: bool) -> i64 {
    if al_truthy(&(acyc)) {
        let (lin2, _chg) = xav_amir_fn_liveness_pass(al_wrap((nb - 1)), bsum, masks, HashMap::new(), None);
        al_map_get_or(lin2, 0, 0)
    } else {
        xav_amir_fn_liveness_fix(nb, bsum, masks, HashMap::new(), al_wrap((24 + nb)))
    }
}

/// Union the live-in masks `lin` of successor blocks `succs`.
// local
fn xav_amir_succ_live_or(succs: XaiIntList, lin: XaiIntIntMap, acc: i64) -> i64 {
    if succs.is_none() {
        acc
    } else {
        xav_amir_succ_live_or(tail(succs), lin, (acc | al_map_get_or(lin, head(succs), 0)))
    }
}

/// Fold the current callee masks `masks` over one block's `(tgt . avail)` callee list.
// local
fn xav_amir_arg_edges_or(cs: Vec<Val>, masks: XaiStrIntMap, acc: i64) -> i64 {
    if cs.is_none() {
        acc
    } else {
        let c = head(cs);
        xav_amir_arg_edges_or(tail(cs), masks, (acc | (al_map_get_or(masks, head(c), 53199) & tail(c))))
    }
}

/// One backward liveness pass over blocks `b` down to 0: (values lin changed).
// local
fn xav_amir_fn_liveness_pass(b: i64, bsum: HashMap<i64, Val>, masks: XaiStrIntMap, lin: XaiIntIntMap, chg: bool) -> Val {
    if (b < 0) {
        (lin, chg)
    } else {
        let v = bsum.get(b);
        let cs = al_at(v, 3);
        let u = (if cs.is_none() { al_at(v, 0) } else { xav_amir_arg_edges_or(cs, masks, al_at(v, 0)) });
        let nv = (u | (xav_amir_succ_live_or(al_at(v, 2), lin, 0) & (53199 & (al_at(v, 1) ^ 65535))));
        let ov = al_map_get_or(lin, b, 0);
        if (nv == ov) {
            xav_amir_fn_liveness_pass(al_wrap((b - 1)), bsum, masks, lin, chg)
        } else {
            xav_amir_fn_liveness_pass(al_wrap((b - 1)), bsum, masks, map_put(lin, b, nv), true)
        }
    }
}

/// Iterate intra-procedural liveness to its fixed point and return block 0's live-in mask (53199 if not converged).
// local
fn xav_amir_fn_liveness_fix(nb: i64, bsum: HashMap<i64, Val>, masks: XaiStrIntMap, lin: XaiIntIntMap, steps: i64) -> i64 {
    if (steps <= 0) {
        53199
    } else {
        let (lin2, chg) = xav_amir_fn_liveness_pass(al_wrap((nb - 1)), bsum, masks, lin, None);
        if al_truthy(&(chg)) {
            xav_amir_fn_liveness_fix(nb, bsum, masks, lin2, al_wrap((steps - 1)))
        } else {
            al_map_get_or(lin2, 0, 0)
        }
    }
}

/// True when some block in `[b, nb)` has a user callee.
// local
fn xav_amir_fn_has_callees_p(b: i64, nb: i64, bsum: HashMap<i64, Val>) -> bool {
    if (b >= nb) {
        None
    } else if (!(al_at(bsum.get(b), 3)).is_none()) {
        true
    } else {
        xav_amir_fn_has_callees_p(al_wrap((b + 1)), nb, bsum)
    }
}

/// Minimum straight-line MV count over every `ret` of a function and its non-local tail callees: (values k callees);
/// an indirect tail jump that is no verified jump-table dispatch, or a tail transfer into the runtime, proves only 1.
// local
fn xav_amir_fn_mv_scan(imap: XaiInstVec, i: i64, n: i64, l2b: XaiStrIntMap, mink: i64, tcallees: Vec<Val>) -> Val {
    if ((i >= n) || (mink <= 1)) {
        (mink, tcallees)
    } else {
        let ins = al_at(imap, i);
        let op = head(ins);
        if (op == 21) {
            let k = xav_amir_ret_mv_k_loop(imap, al_wrap((i - 1)), 16, None, None, 0);
            xav_amir_fn_mv_scan(imap, al_wrap((i + 1)), n, l2b, (if (k < mink) { k } else { mink }), tcallees)
        } else if ((op == 7) || (op == 8) || (op == 5) || (op == 6)) {
            let tgt = (if ((op == 5) || (op == 6)) { xav_i2(ins) } else { xav_i1(ins) });
            if (l2b.contains_key(xav_lbl_key(tgt)) || al_truthy(&(xav_trap_label_p(tgt)))) {
                xav_amir_fn_mv_scan(imap, al_wrap((i + 1)), n, l2b, mink, tcallees)
            } else if (stringp(tgt) && (!(al_truthy(&(string_eq_at(tgt, 0, "rt_")))))) {
                xav_amir_fn_mv_scan(imap, al_wrap((i + 1)), n, l2b, mink, cons(tgt, tcallees))
            } else {
                (1, None)
            }
        } else if (op == 60) {
            let (_jl, tlbl) = xav_amir_jtbl_load_site(imap, 0, al_wrap((i - 1)), xav_i1(ins), 3);
            if tlbl.is_none() {
                (1, None)
            } else {
                xav_amir_fn_mv_scan(imap, al_wrap((i + 1)), n, l2b, mink, tcallees)
            }
        } else {
            xav_amir_fn_mv_scan(imap, al_wrap((i + 1)), n, l2b, mink, tcallees)
        }
    }
}

/// Per-function pre-pass: index one well-formed MIR function entry (kept in `icache` for xav-amir-verify-fn) and fold
/// its argument-liveness block summaries, local live-in mask and MV-count scan into `(masks cfgs mvmap edges)`.
// local
fn xav_amir_interproc_fn(fe: Val, masks: XaiStrIntMap, cfgs: Vec<Val>, mvmap: XaiStrIntMap, edges: Vec<Val>, icache: HashMap<Val, Val>) -> Val {
    let fn_name = (nth(0, fe)).to_string();
    let idx_res = xav_index_fn(nth(4, fe));
    let n = nth(0, idx_res);
    let imap = nth(1, idx_res);
    let bmap = nth(2, idx_res);
    let nb = nth(3, idx_res);
    let l2b = nth(4, idx_res);
    let llist = nth(5, idx_res);
    let has_jtbl = (xav_list_len(fe) == 6);
    let jmap = if al_truthy(&(has_jtbl)) {
        {
            let (jok, _je, jm, _cl) = xav_amir_build_jtbl_map(nth(5, fe), l2b, fn_name, HashMap::new(), HashMap::new());
            if al_truthy(&(jok)) {
                jm
            } else {
                HashMap::new()
            }
        }
    } else {
        HashMap::new()
    };
    let (ok_s, bsum, acyc) = xav_amir_fn_arg_blks(0, nb, bmap, imap, llist, l2b, fn_name, has_jtbl, jmap, HashMap::new(), true);
    let (mk, tcs) = xav_amir_fn_mv_scan(imap, 0, n, l2b, 5, None);
    let m0 = (if al_truthy(&(ok_s)) { xav_amir_fn_live_in(nb, bsum, masks, acyc) } else { 53199 });
    let init_k = (if (mk <= 1) { 1 } else { (if (mk > 4) { (if tcs.is_none() { 1 } else { 4 }) } else { mk }) });
    (map_put(masks, fn_name, m0), if (al_truthy(&(ok_s)) && al_truthy(&(xav_amir_fn_has_callees_p(0, nb, bsum)))) {
        cons(vec![fn_name, nb, bsum, acyc], cfgs)
    } else {
        cfgs
    }, (if (init_k > 1) { map_put(mvmap, fn_name, init_k) } else { mvmap }), (if ((init_k > 1) && (!tcs.is_none())) { cons(cons(fn_name, tcs), edges) } else { edges }), map_put(icache, fn_name, idx_res))
}

/// Run xav-amir-interproc-fn over every function entry: (values masks cfgs mvmap edges icache).
// local
fn xav_amir_interproc_init(fents: Vec<Val>, masks: XaiStrIntMap, cfgs: Vec<Val>, mvmap: XaiStrIntMap, edges: Vec<Val>, icache: HashMap<Val, Val>) -> Val {
    if fents.is_none() {
        (masks, cfgs, mvmap, edges, icache)
    } else {
        let (m1, c1, v1, e1, i1) = xav_amir_interproc_fn(head(fents), masks, cfgs, mvmap, edges, icache);
        xav_amir_interproc_init(tail(fents), m1, c1, v1, e1, i1)
    }
}

/// One inter-procedural least-fixed-point pass of the argument masks over the summaries `cfgs`: (values masks chg).
// local
fn xav_amir_arg_masks_pass(cfgs: Vec<Val>, masks: XaiStrIntMap, chg: bool) -> Val {
    if cfgs.is_none() {
        (masks, chg)
    } else {
        let e = head(cfgs);
        let fn_ = nth(0, e);
        let ov = al_map_get_or(masks, fn_, 0);
        let nv = (ov | xav_amir_fn_live_in(nth(1, e), nth(2, e), masks, nth(3, e)));
        if (nv == ov) {
            xav_amir_arg_masks_pass(tail(cfgs), masks, chg)
        } else {
            xav_amir_arg_masks_pass(tail(cfgs), map_put(masks, fn_, nv), true)
        }
    }
}

/// Set every function of `cfgs` to the all-GPR mask 53199 (fail closed when the fixed point is not reached).
// local
fn xav_amir_arg_masks_top(cfgs: Vec<Val>, masks: XaiStrIntMap) -> XaiStrIntMap {
    if cfgs.is_none() {
        masks
    } else {
        xav_amir_arg_masks_top(tail(cfgs), map_put(masks, nth(0, head(cfgs)), 53199))
    }
}

/// Iterate the argument masks to their least fixed point; each pass grows some mask by a bit, so 16 bits per function
/// plus one bound it, and an unconverged result fails closed to 53199 for every function with callees.
// local
fn xav_amir_arg_masks_fix(cfgs: Vec<Val>, masks: XaiStrIntMap, steps: i64) -> XaiStrIntMap {
    if (steps <= 0) {
        xav_amir_arg_masks_top(cfgs, masks)
    } else {
        let (m2, chg) = xav_amir_arg_masks_pass(cfgs, masks, None);
        if al_truthy(&(chg)) {
            xav_amir_arg_masks_fix(cfgs, m2, al_wrap((steps - 1)))
        } else {
            m2
        }
    }
}

/// Minimum MV count over the tail callees `tcs` (an unknown callee counts as 1).
// local
fn xav_amir_mv_min_tcs(tcs: Vec<Val>, mvmap: XaiStrIntMap, acc: i64) -> i64 {
    if (tcs.is_none() || (acc <= 1)) {
        acc
    } else {
        let ck = al_map_get_or(mvmap, head(tcs), 1);
        xav_amir_mv_min_tcs(tail(tcs), mvmap, (if (ck < acc) { ck } else { acc }))
    }
}

/// One greatest-fixed-point pruning pass of `fn-mv-min` over the tail-call edges: (values mvmap chg).
// local
fn xav_amir_mv_min_pass(edges: Vec<Val>, mvmap: XaiStrIntMap, chg: bool) -> Val {
    if edges.is_none() {
        (mvmap, chg)
    } else {
        let e = head(edges);
        let fn_ = head(e);
        let ov = al_map_get_or(mvmap, fn_, 1);
        let nv = xav_amir_mv_min_tcs(tail(e), mvmap, ov);
        if (nv == ov) {
            xav_amir_mv_min_pass(tail(edges), mvmap, chg)
        } else {
            xav_amir_mv_min_pass(tail(edges), (if (nv <= 1) { map_del(mvmap, fn_) } else { map_put(mvmap, fn_, nv) }), true)
        }
    }
}

/// Iterate `fn-mv-min` pruning to convergence; an unconverged result fails closed to the empty map (every count 1).
// local
fn xav_amir_mv_min_fix(edges: Vec<Val>, mvmap: XaiStrIntMap, steps: i64) -> XaiStrIntMap {
    if (steps <= 0) {
        HashMap::new()
    } else {
        let (m2, chg) = xav_amir_mv_min_pass(edges, mvmap, None);
        if al_truthy(&(chg)) {
            xav_amir_mv_min_fix(edges, m2, al_wrap((steps - 1)))
        } else {
            m2
        }
    }
}

/// Seed every function of the dump with mask 0 (the least-fixed-point bottom); callees outside the dump default to 53199.
// local
fn xav_amir_arg_masks_seed(fents: Vec<Val>, masks: XaiStrIntMap) -> XaiStrIntMap {
    if fents.is_none() {
        masks
    } else {
        xav_amir_arg_masks_seed(tail(fents), map_put(masks, (nth(0, head(fents))).to_string(), 0))
    }
}

/// Compute the inter-procedural summaries of a well-formed dump: (values fn-amasks fn-mv-min icache), `icache` each
/// function's xav-index-fn result, reused by xav-amir-verify-fn instead of indexing the function twice.
pub fn xav_amir_compute_interproc(fents: Vec<Val>) -> (XaiStrIntMap, XaiStrIntMap, HashMap<Val, Val>) {
    let (masks, cfgs, mvmap, edges, icache) = xav_amir_interproc_init(fents, xav_amir_arg_masks_seed(fents, HashMap::new()), None, HashMap::new(), None, HashMap::new());
    let nf = xav_list_len(fents);
    (if cfgs.is_none() {
        masks
    } else {
        xav_amir_arg_masks_fix(cfgs, masks, al_wrap((2 + al_wrap((16 * nf)))))
    }, if edges.is_none() {
        mvmap
    } else {
        xav_amir_mv_min_fix(edges, mvmap, al_wrap((2 + al_wrap((3 * nf)))))
    }, icache)
}

