// [Alien pure view (rust) | 129 fns, 0 structs | 0 effectful]
fn cons<A, B, A0: Into<A>, B0: Into<B>>(a: A0, b: B0) -> (A, B) { (a.into(), b.into()) }
fn concat(a: impl AsRef<str>, b: impl AsRef<str>) -> String { format!("{}{}", a.as_ref(), b.as_ref()) }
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
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Emit prologue + entry parameter setup
/// Push `cnt` tagged-nil (7) qwords in a counted prologue to zero-initialize GC spill/staging slots.
pub fn xa_be_x64_push_nil_slots(cnt: Val, st: Val) -> Val {
    if (cnt <= 0) {
        st
    } else {
        xa_be_x64_push_nil_slots(al_wrap((cnt - 1)), xa_be_x64_emit(vec![20, 7], st))
    }
}

/// Push callee-saved root GPRs directly into the counted GC frame area so GC scans and updates them.
pub fn xa_be_x64_push_roots(regs: Val, st: Val) -> Val {
    if regs.is_none() {
        st
    } else {
        xa_be_x64_push_roots(tail(regs), xa_be_x64_emit(vec![18, xa_be_x64_gpr_id(head(regs))], st))
    }
}

/// Save callee-saved GPRs to their raw rbp-relative slots in uncounted (non-GC) frames.
pub fn xa_be_x64_save_raw_roots(pairs: Val, st: Val) -> Val {
    if pairs.is_none() {
        st
    } else {
        let p = head(pairs);
        let rid = xa_be_x64_gpr_id(head(p));
        let off = tail(p);
        xa_be_x64_save_raw_roots(tail(pairs), xa_be_x64_emit(vec![3, 5, off, rid], st))
    }
}

/// Reload callee-saved root GPRs from the counted GC slots [rbp - 16 - 8*idx] during epilogue or catch entry.
pub fn xa_be_x64_restore_roots_counted(regs: Val, idx: Val, st: Val) -> Val {
    if regs.is_none() {
        st
    } else {
        let rid = xa_be_x64_gpr_id(head(regs));
        let off = xa_be_x64_gc_slot_off(idx);
        xa_be_x64_restore_roots_counted(tail(regs), al_wrap((idx + 1)), xa_be_x64_emit(vec![2, rid, 5, off], st))
    }
}

/// Reload callee-saved GPRs from their raw rbp-relative save slots in uncounted epilogues.
pub fn xa_be_x64_restore_roots_raw(pairs: Val, st: Val) -> Val {
    if pairs.is_none() {
        st
    } else {
        let p = head(pairs);
        let rid = xa_be_x64_gpr_id(head(p));
        let off = tail(p);
        xa_be_x64_restore_roots_raw(tail(pairs), xa_be_x64_emit(vec![2, rid, 5, off], st))
    }
}

/// When (prof-fid N) is set, increment call counter xpc_N_c and record entry RDTSC into the frame.
pub fn xa_be_x64_emit_prof_entry(fr: Val, st: Val) -> Val {
    let fid = xa_be_x64_fr_prof_fid(fr);
    if fid.is_none() {
        st
    } else {
        let clbl = concat("xpc_", fid.to_string(), "_c");
        let poff = xa_be_x64_fr_prof_off(fr);
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![16, 11, clbl], __th_1);
        let __th_3 = xa_be_x64_emit(vec![11, 11, 1], __th_2);
        let __th_4 = xa_be_x64_emit(vec![17, clbl, 11], __th_3);
        let __th_5 = xa_be_x64_emit(vec![18, 2], __th_4);
        let __th_6 = xa_be_x64_emit(vec![18, 0], __th_5);
        let __th_7 = xa_be_x64_emit(vec![68], __th_6);
        let __th_8 = xa_be_x64_emit(vec![34, 2, 32], __th_7);
        let __th_9 = xa_be_x64_emit(vec![25, 0, 2], __th_8);
        let __th_10 = xa_be_x64_emit(vec![3, 5, poff, 0], __th_9);
        let __th_11 = xa_be_x64_emit(vec![19, 0], __th_10);
        xa_be_x64_emit(vec![19, 2], __th_11)
    }
}

/// When (prof-fid N) is set, add elapsed RDTSC cycles since entry into accumulator xpc_N_t.
pub fn xa_be_x64_emit_prof_exit(fr: Val, st: Val) -> Val {
    let fid = xa_be_x64_fr_prof_fid(fr);
    if fid.is_none() {
        st
    } else {
        let tlbl = concat("xpc_", fid.to_string(), "_t");
        let poff = xa_be_x64_fr_prof_off(fr);
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![18, 2], __th_1);
        let __th_3 = xa_be_x64_emit(vec![18, 0], __th_2);
        let __th_4 = xa_be_x64_emit(vec![68], __th_3);
        let __th_5 = xa_be_x64_emit(vec![34, 2, 32], __th_4);
        let __th_6 = xa_be_x64_emit(vec![25, 0, 2], __th_5);
        let __th_7 = xa_be_x64_emit(vec![2, 11, 5, poff], __th_6);
        let __th_8 = xa_be_x64_emit(vec![24, 0, 11], __th_7);
        let __th_9 = xa_be_x64_emit(vec![16, 11, tlbl], __th_8);
        let __th_10 = xa_be_x64_emit(vec![23, 11, 0], __th_9);
        let __th_11 = xa_be_x64_emit(vec![17, tlbl, 11], __th_10);
        let __th_12 = xa_be_x64_emit(vec![19, 0], __th_11);
        xa_be_x64_emit(vec![19, 2], __th_12)
    }
}

/// Flatten string/symbol/list entry alias specifications into a list of assembly label names.
pub fn xa_be_x64_collect_entry_names(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        let x = head(xs);
        if stringp(x) {
            xa_be_x64_collect_entry_names(tail(xs), cons(x, acc))
        } else if symbolp(x) {
            xa_be_x64_collect_entry_names(tail(xs), cons(symbol_to_string(x), acc))
        } else if pairp(x) {
            if al_truthy(&(xa_air_proper_list_p(x))) {
                xa_be_x64_collect_entry_names(xa_append_fast(x, tail(xs)), acc)
            } else {
                xa_be_x64_collect_entry_names(tail(xs), acc)
            }
        } else {
            xa_be_x64_collect_entry_names(tail(xs), acc)
        }
    }
}

/// Extract additional public entry labels declared via (entry ...) function attributes.
pub fn xa_be_x64_fn_entry_aliases(attrs: Val, acc: Val) -> Val {
    if attrs.is_none() {
        reverse(acc)
    } else {
        let it = head(attrs);
        if (pairp(it) && (head(it).to_string() == "entry") && pairp(tail(it))) {
            xa_be_x64_fn_entry_aliases(tail(attrs), xa_be_x64_collect_entry_names(tail(it), acc))
        } else {
            xa_be_x64_fn_entry_aliases(tail(attrs), acc)
        }
    }
}

/// Emit label definitions for all extra function entry aliases at the function's start address.
pub fn xa_be_x64_emit_entry_aliases(aliases: Val, st: Val) -> Val {
    if aliases.is_none() {
        st
    } else {
        xa_be_x64_emit_entry_aliases(tail(aliases), xa_be_x64_emit(vec![0, head(aliases)], st))
    }
}

/// Emit the sandbox fuel tick: decrement the gs:[328] budget through r11 and `jl rt_sandbox_fuel_err` once it goes
/// negative (direct jump: only valid where rsp == 8 mod 16, i.e. a function entry or a frameless body).
pub fn xa_be_x64_emit_sb_fuel(st: Val) -> Val {
    let __th_1 = st;
    let __th_2 = xa_be_x64_emit(vec![70, 11, 328], __th_1);
    let __th_3 = xa_be_x64_emit(vec![12, 11, 1], __th_2);
    let __th_4 = xa_be_x64_emit(vec![71, 328, 11], __th_3);
    xa_be_x64_emit(vec![5, "l", "rt_sandbox_fuel_err"], __th_4)
}

/// Loop-header sandbox fuel tick: frameless functions keep rsp == 8 (mod 16) so the direct `jl` matches the callee
/// ABI; framed bodies sit at rsp == 0 (mod 16), so branch to a cold stub that CALLs rt_sandbox_fuel_err instead.
pub fn xa_be_x64_emit_sb_fuel_loop(frameless_p: Val, st: Val) -> Val {
    if al_truthy(&(frameless_p)) {
        xa_be_x64_emit_sb_fuel(st)
    } else {
        let lr = xa_be_x64_new_lbl(".Lsbf_", st);
        let lsbf = head(lr);
        let __th_1 = tail(lr);
        let __th_2 = xa_be_x64_emit(vec![70, 11, 328], __th_1);
        let __th_3 = xa_be_x64_emit(vec![12, 11, 1], __th_2);
        let __th_4 = xa_be_x64_emit(vec![71, 328, 11], __th_3);
        let __th_5 = xa_be_x64_emit(vec![5, "l", lsbf], __th_4);
        let __th_6 = xa_be_x64_emit_cold(vec![0, lsbf], __th_5);
        let __th_7 = xa_be_x64_emit_cold(vec![9, "rt_sandbox_fuel_err"], __th_6);
        xa_be_x64_emit_cold(vec![75], __th_7)
    }
}

/// Emit the `gs:[504]` entry stack guard; frames larger than 4 KiB add `frame-bytes` to the limit
/// with unsigned-wrap trapping so a large `sub rsp` cannot jump into or past a guard page.
pub fn xa_be_x64_emit_stack_guard(frame_bytes: Val, st: Val) -> Val {
    if (frame_bytes <= 4096) {
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![70, 11, 504], __th_1);
        let __th_3 = xa_be_x64_emit(vec![22, 4, 11], __th_2);
        xa_be_x64_emit(vec![5, "be", "rt_sb_stack_err"], __th_3)
    } else if al_truthy(&(xa_be_x64_i32_fits(frame_bytes))) {
        let lr = xa_be_x64_new_lbl(".Lsg_", st);
        let lok = head(lr);
        let __th_1 = tail(lr);
        let __th_2 = xa_be_x64_emit(vec![70, 11, 504], __th_1);
        let __th_3 = xa_be_x64_emit(vec![28, 11, 11], __th_2);
        let __th_4 = xa_be_x64_emit(vec![5, "e", lok], __th_3);
        let __th_5 = xa_be_x64_emit(vec![11, 11, frame_bytes], __th_4);
        let __th_6 = xa_be_x64_emit(vec![5, "b", "rt_sb_stack_err"], __th_5);
        let __th_7 = xa_be_x64_emit(vec![22, 4, 11], __th_6);
        let __th_8 = xa_be_x64_emit(vec![5, "be", "rt_sb_stack_err"], __th_7);
        xa_be_x64_emit(vec![0, lok], __th_8)
    } else {
        let lr = xa_be_x64_new_lbl(".Lsg_", st);
        let lok = head(lr);
        let __th_1 = tail(lr);
        let __th_2 = xa_be_x64_emit(vec![70, 11, 504], __th_1);
        let __th_3 = xa_be_x64_emit(vec![28, 11, 11], __th_2);
        let __th_4 = xa_be_x64_emit(vec![5, "e", lok], __th_3);
        let __th_5 = xa_be_x64_emit(vec![7, "rt_sb_stack_err"], __th_4);
        xa_be_x64_emit(vec![0, lok], __th_5)
    }
}

/// Emit the function entry label(s), gs:[504] stack overflow guard (unless noguard), the sandbox frame-size cap and
/// fuel tick (sandbox JIT units), counted/uncounted/frameless frame setup, callee-root saves, and optional profiler hook.
/// A counted frame whose GC slot count the GC walkers could not scan fails the compile (`xa-frame-slots-check`).
pub fn xa_be_x64_emit_prologue_opts(fn_lbl: Val, aliases: Val, noguard_p: Val, fr: Val, st: Val) -> Val {
    let counted_p = xa_be_x64_fr_counted_p(fr);
    let frameless_p = xa_be_x64_fr_frameless_p(fr);
    let n_tot = xa_be_x64_fr_n_tot(fr);
    let saved_roots = xa_be_x64_fr_saved_roots(fr);
    let k_roots = xa_list_len(saved_roots);
    let raw_sub = xa_be_x64_fr_raw_sub(fr);
    let tot_bytes = xa_be_x64_fr_tot_bytes(fr);
    let sb_p = (if (!al_truthy(&(noguard_p))) { xa_cmod_sandbox_p(nth(2, st)) } else { None });
    let _sb_fchk = if (al_truthy(&(sb_p)) && (tot_bytes > 32768)) {
        panic!("{}", "Sandbox frame size limit exceeded")
    } else {
        true
    };
    let _gc_fchk = (if al_truthy(&(counted_p)) { xa_frame_slots_check(n_tot) } else { 0 });
    let st0 = xa_be_x64_emit_entry_aliases(aliases, xa_be_x64_emit(vec![0, fn_lbl], st));
    let st1a = if al_truthy(&(noguard_p)) {
        st0
    } else {
        xa_be_x64_emit_stack_guard((if al_truthy(&(frameless_p)) { 0 } else { al_wrap((tot_bytes + 16)) }), st0)
    };
    let st1 = (if al_truthy(&(sb_p)) { xa_be_x64_emit_sb_fuel(st1a) } else { st1a });
    if al_truthy(&(frameless_p)) {
        st1
    } else if al_truthy(&(counted_p)) {
        let st2 = {
            let __th_1 = st1;
            let __th_2 = xa_be_x64_emit(vec![18, 5], __th_1);
            let __th_3 = xa_be_x64_emit(vec![1, 5, 4], __th_2);
            xa_be_x64_emit(vec![20, n_tot], __th_3)
        };
        let st3 = xa_be_x64_push_roots(saved_roots, st2);
        let st4 = xa_be_x64_push_nil_slots(al_wrap((n_tot - k_roots)), st3);
        let st5 = (if (raw_sub > 0) { xa_be_x64_emit(vec![12, 4, raw_sub], st4) } else { st4 });
        xa_be_x64_emit_prof_entry(fr, st5)
    } else {
        let sraw = xa_be_x64_fr_saved_raw_offs(fr);
        let st2 = {
            let __th_1 = st1;
            let __th_2 = xa_be_x64_emit(vec![18, 5], __th_1);
            let __th_3 = xa_be_x64_emit(vec![1, 5, 4], __th_2);
            xa_be_x64_emit(vec![20, xa_be_x64_nhr_hdr_tag(sraw)], __th_3)
        };
        let __th_1 = (if (raw_sub > 0) { xa_be_x64_emit(vec![12, 4, raw_sub], st2) } else { st2 });
        let __th_2 = xa_be_x64_save_raw_roots(sraw, __th_1);
        xa_be_x64_emit_prof_entry(fr, __th_2)
    }
}

/// Emit the standard guarded prologue with no extra entry aliases.
pub fn xa_be_x64_emit_prologue(fn_lbl: Val, fr: Val, st: Val) -> Val {
    xa_be_x64_emit_prologue_opts(fn_lbl, None, None, fr, st)
}

/// Restore callee-saved roots and tear down the rbp/rsp stack frame (no-op for frameless leaves).
pub fn xa_be_x64_emit_epilogue(fr: Val, st: Val) -> Val {
    if al_truthy(&(xa_be_x64_fr_frameless_p(fr))) {
        st
    } else if al_truthy(&(xa_be_x64_fr_counted_p(fr))) {
        let __th_1 = st;
        let __th_2 = xa_be_x64_restore_roots_counted(xa_be_x64_fr_saved_roots(fr), 0, __th_1);
        let __th_3 = xa_be_x64_emit(vec![1, 4, 5], __th_2);
        xa_be_x64_emit(vec![19, 5], __th_3)
    } else {
        let __th_1 = st;
        let __th_2 = xa_be_x64_restore_roots_raw(xa_be_x64_fr_saved_raw_offs(fr), __th_1);
        let __th_3 = xa_be_x64_emit(vec![1, 4, 5], __th_2);
        xa_be_x64_emit(vec![19, 5], __th_3)
    }
}

/// Build a fast lookup set of vreg ids whose RA live interval has a valid start position.
pub fn xa_be_x64_live_vids_map(ivs: Val, m: Val) -> Val {
    if ivs.is_none() {
        m
    } else {
        let iv = head(ivs);
        let s = xa_air_ra_iv_start(iv);
        xa_be_x64_live_vids_map(tail(ivs), (if (s >= 0) { map_put(m, xa_air_ra_iv_vid(iv), true) } else { m }))
    }
}

/// Largest vreg id a dense live-set bit table covers: 4000 slots (32000 bytes) stay below the 32 KiB young-generation
/// object limit and bound the whole-vector copy each `i64-vec-set` makes in the Stage-0 VM.
pub fn xa_be_x64_live_vids_cap() -> i64 {
    4000
}

/// Sets slot `vid` of an `nv`-slot dense live-set bit table for every interval with a valid start position, or nil
/// for an interval whose vreg id falls outside the table (RA leaves ids equal to their vreg index except on its
/// restart path), which sends the caller back to the hash set.
// local
// !unique: v: !i64-vec
fn xa_be_x64_live_vids_fill(ivs: Val, v: Vec<i64>, nv: i64) -> Val {
    if ivs.is_none() {
        v
    } else {
        let iv = head(ivs);
        let s = xa_air_ra_iv_start(iv);
        let vid = xa_air_ra_iv_vid(iv);
        if (s < 0) {
            xa_be_x64_live_vids_fill(tail(ivs), v, nv)
        } else if (numberp(vid) && (vid >= 0) && (vid < nv)) {
            xa_be_x64_live_vids_fill(tail(ivs), i64_vec_set(v, vid, 1), nv)
        } else {
            None
        }
    }
}

/// Live-vreg set of an RA interval list over `nv` vregs as a dense bit table, falling back to the hash set past the
/// dense cap or for an out-of-range id. Read it only through xa-be-x64-live-vid-p: a function's hundreds of live
/// vreg ids cost one vector slot each here instead of a hashed map insertion.
pub fn xa_be_x64_live_vids(ivs: Val, nv: i64) -> Val {
    if ((nv <= 0) || (nv > xa_be_x64_live_vids_cap())) {
        xa_be_x64_live_vids_map(ivs, HashMap::new())
    } else {
        let v = xa_be_x64_live_vids_fill(ivs, vec![0; (nv) as usize], nv);
        if v.is_none() {
            xa_be_x64_live_vids_map(ivs, HashMap::new())
        } else {
            v
        }
    }
}

/// True when vreg id `vid` has a live RA interval in either live-set representation (a nil id is never live).
pub fn xa_be_x64_live_vid_p(live_m: Val, vid: Val) -> Val {
    if i64_vecp(live_m) {
        (numberp(vid) && ((vid >= 0) && ((vid < live_m.len()) && (al_vec_ref(live_m, vid) == 1))))
    } else {
        live_m.contains_key(vid)
    }
}

/// Bounds-check an overflow argument slot against the 1024-qword gs:[512..] thread-context buffer.
pub fn xa_be_x64_extra_arg_slot_ok_p(eidx: Val, rk: Val) -> Val {
    let nq = (if al_eq(rk, sym("simd")) { 2 } else { 1 });
    (al_wrap((eidx + nq)) <= 1024)
}

/// Split incoming parameters into SysV register parcopy pairs (6 GPR, 8 XMM), gs:[512..]
/// overflow loads (skipping dead parameters), and `has-extra-p` so stale gs:[200] is always cleared.
pub fn xa_be_x64_entry_param_split(params: Val, gidx: Val, fidx: Val, eidx: Val, loc_map: Val, vmap: Val, live_m: Val, target: Val, reg_pairs: Val, extras: Val) -> Val {
    if params.is_none() {
        if (eidx > 1024) {
            panic!("{}", concat("x64 entry extra-args overflow: max 1024 qwords, got ", eidx.to_string()));
        } else {
            vec![reverse(reg_pairs), reverse(extras), (eidx > 0)]
        }
    } else {
        let p = head(params);
        let pname = xa_air_v_param_name(p);
        let pty = xa_air_v_param_type(p);
        let rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(pty));
        let fp_or_simd = (al_eq(rk, sym("fp")) || al_eq(rk, sym("simd")));
        let simd_p = al_eq(rk, sym("simd"));
        let vid0 = xa_air_ra_vmap_get(vmap, pname);
        let vid = (if vid0.is_none() { -1 } else { vid0 });
        let live_p = (if (vid >= 0) { xa_be_x64_live_vid_p(live_m, vid) } else { None });
        let loc_raw = (if (!al_truthy(&(live_p))) { None } else { loc_map.get(vid) });
        let loc = if ((!loc_raw.is_none()) && al_truthy(&(simd_p)) && al_truthy(&(xa_air_ra_raw_slot_p(loc_raw)))) {
            vec![sym("simd-slot"), nth(1, loc_raw)]
        } else {
            loc_raw
        };
        let targs = xa_air_ra_tgt_args(target);
        let tfp = xa_air_ra_tgt_fp(target);
        if al_truthy(&(fp_or_simd)) {
            if al_truthy(&(xa_air_int_fp_arg_reg_p(None, fidx))) {
                xa_be_x64_entry_param_split(tail(params), gidx, al_wrap((fidx + 1)), eidx, loc_map, vmap, live_m, target, (if loc.is_none() { reg_pairs } else { cons(cons(loc, nth(fidx, tfp)), reg_pairs) }), extras)
            } else {
                let next_eidx = al_wrap((eidx + (if al_truthy(&(simd_p)) { 2 } else { 1 })));
                if (!(al_truthy(&(xa_be_x64_extra_arg_slot_ok_p(eidx, rk))))) {
                    panic!("{}", concat("x64 entry extra-args overflow at slot ", eidx.to_string()));
                } else {
                    xa_be_x64_entry_param_split(tail(params), gidx, al_wrap((fidx + 1)), next_eidx, loc_map, vmap, live_m, target, reg_pairs, (if loc.is_none() { extras } else { cons(vec![eidx, rk, loc], extras) }))
                }
            }
        } else if (gidx < 6) {
            xa_be_x64_entry_param_split(tail(params), al_wrap((gidx + 1)), fidx, eidx, loc_map, vmap, live_m, target, (if loc.is_none() { reg_pairs } else { cons(cons(loc, nth(gidx, targs)), reg_pairs) }), extras)
        } else {
            if (!(al_truthy(&(xa_be_x64_extra_arg_slot_ok_p(eidx, sym("gpr")))))) {
                panic!("{}", concat("x64 entry extra-args overflow at slot ", eidx.to_string()));
            } else {
                xa_be_x64_entry_param_split(tail(params), al_wrap((gidx + 1)), fidx, al_wrap((eidx + 1)), loc_map, vmap, live_m, target, reg_pairs, (if loc.is_none() { extras } else { cons(vec![eidx, rk, loc], extras) }))
            }
        }
    }
}

/// Load overflow parameters (>6 GPR / >8 XMM) from gs:[512..] and clear gs:[200] extra-argc whenever
/// any overflow slot exists, even if all overflow parameters are dead.
pub fn xa_be_x64_load_extra_params(has_extra_p: Val, extras: Val, fr: Val, st: Val) -> Val {
    if (!al_truthy(&(has_extra_p))) {
        st
    } else {
        let __th_1 = st;
        let __th_2 = xa_be_x64_load_extra_params_loop(extras, fr, __th_1);
        xa_be_x64_emit(vec![150, 200, 0], __th_2)
    }
}

/// Emit per-slot loads from the thread-context extra-args buffer into allocated GPR/XMM/stack locations.
pub fn xa_be_x64_load_extra_params_loop(extras: Val, fr: Val, st: Val) -> Val {
    if extras.is_none() {
        st
    } else {
        let it = head(extras);
        let eidx = nth(0, it);
        let rk = nth(1, it);
        let _chk = if al_truthy(&(xa_be_x64_extra_arg_slot_ok_p(eidx, rk))) {
            None
        } else {
            panic!("{}", concat("x64 callee extra-args overflow at slot ", eidx.to_string()))
        };
        let xloc = xa_be_x64_resolve_loc_typed(nth(2, it), al_eq(rk, sym("simd")), fr);
        let off = al_wrap((512 + al_wrap((8 * eidx))));
        let st1 = (if al_eq(rk, sym("simd")) { if al_eq(head(xloc), sym("xmm")) {
            {
                let __th_1 = st;
                let __th_2 = xa_be_x64_emit(vec![70, 11, 0], __th_1);
                xa_be_x64_emit(vec![97, tail(xloc), 11, off], __th_2)
            }
        } else {
            {
                let tx = xa_be_x64_pick_xmm_temp(None);
                let tmp0 = xa_be_x64_fr_tmp0(fr);
                let __th_1 = st;
                let __th_2 = xa_be_x64_emit(vec![98, 5, tmp0, tx], __th_1);
                let __th_3 = xa_be_x64_emit(vec![70, 11, 0], __th_2);
                let __th_4 = xa_be_x64_emit(vec![97, tx, 11, off], __th_3);
                let __th_5 = xa_be_x64_store_xmm(xloc, tx, fr, __th_4);
                xa_be_x64_emit(vec![97, tx, 5, tmp0], __th_5)
            }
        } } else { (if al_eq(rk, sym("fp")) { if al_eq(head(xloc), sym("xmm")) {
            {
                let __th_1 = st;
                let __th_2 = xa_be_x64_emit(vec![70, 11, off], __th_1);
                xa_be_x64_emit(vec![79, tail(xloc), 11], __th_2)
            }
        } else {
            {
                let __th_1 = st;
                let __th_2 = xa_be_x64_emit(vec![70, 11, off], __th_1);
                xa_be_x64_store_gpr(xloc, 11, __th_2)
            }
        } } else { (if al_eq(head(xloc), sym("gpr")) { xa_be_x64_emit(vec![70, tail(xloc), off], st) } else { {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![70, 11, off], __th_1);
            xa_be_x64_store_gpr(xloc, 11, __th_2)
        } }) }) });
        xa_be_x64_load_extra_params_loop(tail(extras), fr, st1)
    }
}

/// Build entry parallel-copy pairs capturing closure-self from r10 for live l.clo.self vregs.
pub fn xa_be_x64_clo_self_pairs(vids: Val, loc_map: Val, live_m: Val, acc: Val) -> Val {
    if vids.is_none() {
        reverse(acc)
    } else {
        let vid = head(vids);
        let live_p = xa_be_x64_live_vid_p(live_m, vid);
        let loc = (if al_truthy(&(live_p)) { loc_map.get(vid) } else { None });
        xa_be_x64_clo_self_pairs(tail(vids), loc_map, live_m, (if loc.is_none() { acc } else { cons(cons(loc, "r10"), acc) }))
    }
}

/// Resolve and emit cycle-free entry parameter and r10 closure-self copies plus overflow arg loads.
pub fn xa_be_x64_emit_entry_params(air_fn: Val, ra_res: Val, loc_map: Val, vmap: Val, fr: Val, target: Val, clo_self_vids: Val, st: Val) -> Val {
    if al_truthy(&(xa_air_int_fn_v2_p(air_fn))) {
        xa_be_x64_emit_entry_params_v2(air_fn, ra_res, loc_map, vmap, fr, target, clo_self_vids, st)
    } else {
        let params = xa_air_fn_params(air_fn);
        let live_m = xa_be_x64_fr_live_m(fr);
        let sp = xa_be_x64_entry_param_split(params, 0, 0, 0, loc_map, vmap, live_m, target, None, None);
        let clo_pairs = xa_be_x64_clo_self_pairs(clo_self_vids, loc_map, live_m, None);
        let reg_pairs = xa_append_fast(nth(0, sp), clo_pairs);
        let extras = nth(1, sp);
        let has_extra_p = nth(2, sp);
        let movs = (if reg_pairs.is_none() { None } else { xa_be_x64_resolve_parcopy_fr(reg_pairs, fr) });
        if (pairp(movs) && al_eq(head(movs), sym("err"))) {
            panic!("{}", concat("Entry parcopy error: ", nth(1, movs)));
        } else {
            let st1 = xa_be_x64_emit_parcopy_movs(movs, fr, st);
            xa_be_x64_load_extra_params(has_extra_p, extras, fr, st1)
        }
    }
}

/// Map immediate multipliers 3, 5, and 9 to LEA SIB scale shifts (1, 2, 3) for single-cycle multiply.
pub fn xa_be_x64_mul_lea_sc(imm: Val) -> Val {
    if (imm == 3) {
        1
    } else if (imm == 5) {
        2
    } else if (imm == 9) {
        3
    } else {
        0
    }
}

/// Count trailing zero bits of a positive integer to compute log2 for power-of-two shift lowering, or -1 if non-power-of-two.
pub fn xa_be_x64_pow2_shift_loop(n: Val, sh: Val) -> Val {
    if (n == 1) {
        sh
    } else if ((n & 1) == 1) {
        -1
    } else {
        xa_be_x64_pow2_shift_loop((n >> 1), al_wrap((sh + 1)))
    }
}

/// Return log2(imm) when `imm >= 2` is an exact power of two for shift strength reduction, or -1 otherwise.
pub fn xa_be_x64_pow2_shift(imm: Val) -> Val {
    if ((imm >= 2) && ((imm & al_wrap((imm - 1))) == 0)) {
        xa_be_x64_pow2_shift_loop(imm, 0)
    } else {
        -1
    }
}

/// Return true if an AIR type string is a 64-bit GPR-wide value (`i64`, `val`, or `ptr`).
pub fn xa_be_x64_w64_p(dty: Val) -> Val {
    ((dty == "i64") || ((dty == "val") || (dty == "ptr")))
}

/// Helper for 2-operand ALU on GPRs (handles any combination of reg/mem/imm)
pub fn xa_be_x64_emit_alu_gpr(rr_op: Val, ri_op: Val, dst_xloc: Val, op_a0: Val, op_b0: Val, dty: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let comm_p = ((rr_op == 23) || ((rr_op == 37) || ((rr_op == 26) || ((rr_op == 25) || (rr_op == 27)))));
    let swap_ab = if al_truthy(&(comm_p)) {
        (
            al_eq(xa_air_v_op_tag(op_a0), sym("imm-i")) &&
            (!(al_eq(xa_air_v_op_tag(op_b0), sym("imm-i"))))
        )
    } else {
        None
    };
    let op_a = (if al_truthy(&(swap_ab)) { op_b0 } else { op_a0 });
    let op_b = (if al_truthy(&(swap_ab)) { op_a0 } else { op_b0 });
    let a_var_p = al_eq(xa_air_v_op_tag(op_a), sym("var"));
    let b_var_p = al_eq(xa_air_v_op_tag(op_b), sym("var"));
    let a_xloc = if al_truthy(&(a_var_p)) {
        xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr)
    } else {
        None
    };
    let b_xloc = if al_truthy(&(b_var_p)) {
        xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr)
    } else {
        None
    };
    let dg = xa_be_x64_op_gpr_id(dst_xloc);
    let ag = (if al_truthy(&(a_var_p)) { xa_be_x64_op_gpr_id(a_xloc) } else { -1 });
    let bg = (if al_truthy(&(b_var_p)) { xa_be_x64_op_gpr_id(b_xloc) } else { -1 });
    let b_imm_ok = if (!ri_op.is_none()) {
        if al_eq(xa_air_v_op_tag(op_b), sym("imm-i")) {
            xa_be_x64_i32_fits(xa_air_v_op_arg1(op_b))
        } else {
            None
        }
    } else {
        None
    };
    if ((rr_op == 26) &&
        al_truthy(&(xa_be_x64_w64_p(dty))) &&
        al_eq(xa_air_v_op_tag(op_b), sym("imm-i")) &&
        (xa_air_v_op_arg1(op_b) == 4294967295)) {
        let r_d = (if (dg >= 0) { dg } else { 11 });
        if (ag >= 0) {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![56, r_d, ag], __th_1);
            xa_be_x64_store_gpr(dst_xloc, r_d, __th_2)
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, None, data_map, __th_1);
            let __th_3 = xa_be_x64_emit(vec![56, r_d, r_d], __th_2);
            xa_be_x64_store_gpr(dst_xloc, r_d, __th_3)
        }
    } else if ((rr_op == 24) &&
        al_eq(xa_air_v_op_tag(op_a), sym("imm-i")) &&
        (xa_air_v_op_arg1(op_a) == 0) &&
        al_truthy(&(b_var_p))) {
        let r_d = (if (dg >= 0) { dg } else { 11 });
        let __th_1 = st;
        let __th_2 = xa_be_x64_load_op_gpr(op_b, r_d, loc_map, vmap, fr, None, data_map, __th_1);
        let __th_3 = xa_be_x64_emit(vec![61, r_d], __th_2);
        let __th_4 = xa_be_x64_wrap_reg_width(r_d, dty, true, __th_3);
        xa_be_x64_store_gpr(dst_xloc, r_d, __th_4)
    } else if al_truthy(&(b_imm_ok)) {
        let r_d = (if (dg >= 0) { dg } else { 11 });
        let imm = xa_air_v_op_arg1(op_b);
        let w64_p = xa_be_x64_w64_p(dty);
        let mul_sc = (if ((ri_op == 77) && (ag >= 0) && (!((ag & 7) == 4))) { xa_be_x64_mul_lea_sc(imm) } else { 0 });
        let mul_sh = (if (ri_op == 77) { xa_be_x64_pow2_shift(imm) } else { -1 });
        let st1 = (if (al_truthy(&(w64_p)) &&
            (imm == 0) &&
            ((ri_op == 11) || (ri_op == 12) || (ri_op == 32) || (ri_op == 33))) { xa_be_x64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, None, data_map, st) } else { (if (al_truthy(&(w64_p)) && (((ri_op == 31) && (imm == -1)) || ((ri_op == 77) && (imm == 1)))) { xa_be_x64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, None, data_map, st) } else { (if ((imm == 0) && ((ri_op == 77) || (ri_op == 31))) { xa_be_x64_emit(vec![4, r_d, 0], st) } else { (if ((ri_op == 77) && (imm == 2) && (ag >= 0) && (!(r_d == ag)) && (!((ag & 7) == 4))) { xa_be_x64_emit(vec![148, r_d, ag, ag, 0, 0], st) } else { (if ((ri_op == 77) && (mul_sh > 0) && (mul_sh < 64)) { {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, None, data_map, __th_1);
            xa_be_x64_emit(vec![34, r_d, mul_sh], __th_2)
        } } else { (if (mul_sc > 0) { xa_be_x64_emit(vec![148, r_d, ag, ag, mul_sc, 0], st) } else { (if ((ri_op == 11) && (ag >= 0) && (!(r_d == ag))) { xa_be_x64_emit(vec![14, r_d, ag, imm], st) } else { (if ((ri_op == 12) && (ag >= 0) && (!(r_d == ag)) && al_truthy(&(xa_be_x64_i32_fits((0 - imm))))) { xa_be_x64_emit(vec![14, r_d, ag, (0 - imm)], st) } else { {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, None, data_map, __th_1);
            xa_be_x64_emit(
                (if (ri_op == 77) { vec![77, r_d, r_d, imm] } else { vec![ri_op, r_d, imm] }),
                __th_2
            )
        } }) }) }) }) }) }) }) });
        let __th_1 = st1;
        let __th_2 = xa_be_x64_wrap_reg_width(r_d, dty, true, __th_1);
        xa_be_x64_store_gpr(dst_xloc, r_d, __th_2)
    } else if (dg >= 0) {
        let add_swap = ((bg & 7) == 4);
        let add_base = (if al_truthy(&(add_swap)) { bg } else { ag });
        let add_idx = (if al_truthy(&(add_swap)) { ag } else { bg });
        let can_lea3 = ((rr_op == 23) && ((ag >= 0) && ((bg >= 0) && ((!(dg == ag)) && (!((add_idx & 7) == 4))))));
        if al_truthy(&(can_lea3)) {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![148, dg, add_base, add_idx, 0, 0], __th_1);
            xa_be_x64_wrap_reg_width(dg, dty, true, __th_2)
        } else if (al_truthy(&(comm_p)) && (bg == dg) && (!(ag == dg))) {
            let st1 = if (ag >= 0) {
                st
            } else {
                xa_be_x64_load_op_gpr(op_a, 11, loc_map, vmap, fr, None, data_map, st)
            };
            let __th_1 = st1;
            let __th_2 = xa_be_x64_emit(vec![rr_op, dg, (if (ag >= 0) { ag } else { 11 })], __th_1);
            xa_be_x64_wrap_reg_width(dg, dty, true, __th_2)
        } else if (al_truthy(&(comm_p)) && (ag >= 0) && (bg < 0) && (!(ag == dg))) {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(op_b, dg, loc_map, vmap, fr, None, data_map, __th_1);
            let __th_3 = xa_be_x64_emit(vec![rr_op, dg, ag], __th_2);
            xa_be_x64_wrap_reg_width(dg, dty, true, __th_3)
        } else if ((bg == dg) && (!(a_xloc == b_xloc))) {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![1, 11, bg], __th_1);
            let __th_3 = xa_be_x64_load_op_gpr(op_a, dg, loc_map, vmap, fr, None, data_map, __th_2);
            let __th_4 = xa_be_x64_emit(vec![rr_op, dg, 11], __th_3);
            xa_be_x64_wrap_reg_width(dg, dty, true, __th_4)
        } else {
            let st1 = xa_be_x64_load_op_gpr(op_a, dg, loc_map, vmap, fr, None, data_map, st);
            if (bg >= 0) {
                let __th_1 = st1;
                let __th_2 = xa_be_x64_emit(vec![rr_op, dg, bg], __th_1);
                xa_be_x64_wrap_reg_width(dg, dty, true, __th_2)
            } else {
                let __th_1 = st1;
                let __th_2 = xa_be_x64_load_op_gpr(op_b, 11, loc_map, vmap, fr, None, data_map, __th_1);
                let __th_3 = xa_be_x64_emit(vec![rr_op, dg, 11], __th_2);
                xa_be_x64_wrap_reg_width(dg, dty, true, __th_3)
            }
        }
    } else if (bg >= 0) {
        let add_swap = ((bg & 7) == 4);
        let add_base = (if al_truthy(&(add_swap)) { bg } else { ag });
        let add_idx = (if al_truthy(&(add_swap)) { ag } else { bg });
        let can_lea3 = ((rr_op == 23) && ((ag >= 0) && (!((add_idx & 7) == 4))));
        let st1 = if al_truthy(&(can_lea3)) {
            xa_be_x64_emit(vec![148, 11, add_base, add_idx, 0, 0], st)
        } else {
            {
                let __th_1 = st;
                let __th_2 = xa_be_x64_load_op_gpr(op_a, 11, loc_map, vmap, fr, None, data_map, __th_1);
                xa_be_x64_emit(vec![rr_op, 11, bg], __th_2)
            }
        };
        let __th_1 = st1;
        let __th_2 = xa_be_x64_wrap_reg_width(11, dty, true, __th_1);
        xa_be_x64_store_gpr(dst_xloc, 11, __th_2)
    } else {
        let t0 = xa_be_x64_pick_gpr_temp((if (ag >= 0) { vec![ag] } else { None }));
        let tmp0 = xa_be_x64_fr_tmp0(fr);
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![3, 5, tmp0, t0], __th_1);
        let __th_3 = xa_be_x64_load_op_gpr(op_a, t0, loc_map, vmap, fr, None, data_map, __th_2);
        let __th_4 = xa_be_x64_load_op_gpr(op_b, 11, loc_map, vmap, fr, None, data_map, __th_3);
        let __th_5 = xa_be_x64_emit(vec![rr_op, t0, 11], __th_4);
        let __th_6 = xa_be_x64_wrap_reg_width(t0, dty, true, __th_5);
        let __th_7 = xa_be_x64_store_gpr(dst_xloc, t0, __th_6);
        xa_be_x64_emit(vec![2, t0, 5, tmp0], __th_7)
    }
}

/// Emit ovf/carry arithmetic: sets res_dst and RFLAGS; optionally materializes flag_dst
pub fn xa_be_x64_emit_alu_ovf_core(rr_op: Val, cc: Val, d_res: Val, d_flag: Val, mat_flag_p: Val, op_a: Val, op_b: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let dg = xa_be_x64_op_gpr_id(d_res);
    let fg = (if al_truthy(&(mat_flag_p)) { xa_be_x64_op_gpr_id(d_flag) } else { 0 });
    let a_var_p = al_eq(xa_air_v_op_tag(op_a), sym("var"));
    let b_var_p = al_eq(xa_air_v_op_tag(op_b), sym("var"));
    let a_xloc = if al_truthy(&(a_var_p)) {
        xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr)
    } else {
        None
    };
    let b_xloc = if al_truthy(&(b_var_p)) {
        xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr)
    } else {
        None
    };
    let ag = (if al_truthy(&(a_var_p)) { xa_be_x64_op_gpr_id(a_xloc) } else { -1 });
    let bg = (if al_truthy(&(b_var_p)) { xa_be_x64_op_gpr_id(b_xloc) } else { -1 });
    let need_t0 = (if (dg < 0) { true } else { (if al_truthy(&(mat_flag_p)) { (fg < 0) } else { None }) });
    let forb = {
        let f1 = (if (dg >= 0) { vec![dg] } else { None });
        let f2 = (if (al_truthy(&(mat_flag_p)) && (fg >= 0)) { cons(fg, f1) } else { f1 });
        let f3 = (if (ag >= 0) { cons(ag, f2) } else { f2 });
        if (bg >= 0) {
            cons(bg, f3)
        } else {
            f3
        }
    };
    let t0 = (if al_truthy(&(need_t0)) { xa_be_x64_pick_gpr_temp(forb) } else { -1 });
    let tmp0 = xa_be_x64_fr_tmp0(fr);
    let r_res = (if (dg >= 0) { dg } else { t0 });
    let r_flg = (if (al_truthy(&(mat_flag_p)) && (fg >= 0)) { fg } else { t0 });
    let st0 = (if al_truthy(&(need_t0)) { xa_be_x64_emit(vec![3, 5, tmp0, t0], st) } else { st });
    let b_imm = if ((rr_op == 37) &&
            al_eq(xa_air_v_op_tag(op_b), sym("imm-i")) &&
            al_truthy(&(xa_be_x64_i32_fits(xa_air_v_op_arg1(op_b))))) {
        xa_air_v_op_arg1(op_b)
    } else {
        None
    };
    let st1 = (if (!b_imm.is_none()) { if (ag >= 0) {
        xa_be_x64_emit(vec![77, r_res, ag, b_imm], st0)
    } else {
        {
            let __th_1 = st0;
            let __th_2 = xa_be_x64_load_op_gpr(op_a, r_res, loc_map, vmap, fr, None, data_map, __th_1);
            xa_be_x64_emit(vec![77, r_res, r_res, b_imm], __th_2)
        }
    } } else { (if ((bg == r_res) && (!(a_xloc == b_xloc))) { {
        let __th_1 = st0;
        let __th_2 = xa_be_x64_emit(vec![1, 11, bg], __th_1);
        let __th_3 = xa_be_x64_load_op_gpr(op_a, r_res, loc_map, vmap, fr, None, data_map, __th_2);
        xa_be_x64_emit(vec![rr_op, r_res, 11], __th_3)
    } } else { {
        let s1 = xa_be_x64_load_op_gpr(op_a, r_res, loc_map, vmap, fr, None, data_map, st0);
        if (bg >= 0) {
            xa_be_x64_emit(vec![rr_op, r_res, bg], s1)
        } else {
            let __th_1 = s1;
            let __th_2 = xa_be_x64_load_op_gpr(op_b, 11, loc_map, vmap, fr, None, data_map, __th_1);
            xa_be_x64_emit(vec![rr_op, r_res, 11], __th_2)
        }
    } }) });
    let st2 = (if (dg < 0) { xa_be_x64_store_gpr(d_res, r_res, st1) } else { st1 });
    let st4 = if (!al_truthy(&(mat_flag_p))) {
        st2
    } else {
        {
            let st3 = {
                let __th_1 = st2;
                let __th_2 = xa_be_x64_emit(vec![140, cc, r_flg], __th_1);
                xa_be_x64_emit(vec![141, r_flg], __th_2)
            };
            if (fg < 0) {
                xa_be_x64_store_gpr(d_flag, r_flg, st3)
            } else {
                st3
            }
        }
    };
    if al_truthy(&(need_t0)) {
        xa_be_x64_emit(vec![2, t0, 5, tmp0], st4)
    } else {
        st4
    }
}

/// Emit overflow- or carry-checked arithmetic that materializes both result and b1 flag.
pub fn xa_be_x64_emit_alu_ovf(rr_op: Val, cc: Val, d_res: Val, d_flag: Val, op_a: Val, op_b: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    xa_be_x64_emit_alu_ovf_core(rr_op, cc, d_res, d_flag, true, op_a, op_b, loc_map, vmap, fr, data_map, st)
}

/// Map zero-comparison condition codes to flag predicates valid after `test r, r` (identical ZF/SF/OF=0/CF=0 to `cmp r, 0`).
pub fn xa_be_x64_test0_cc(cc: Val) -> Val {
    if ((cc == "e") || (cc == "ne") || (cc == "le") || (cc == "g")) {
        cc
    } else if (cc == "l") {
        "s"
    } else if (cc == "ge") {
        "ns"
    } else if (cc == "a") {
        "ne"
    } else if (cc == "be") {
        "e"
    } else {
        None
    }
}

/// Reverse an x86-64 condition code for swapped comparison operands (`a < b` -> `b > a`), or nil if unknown.
pub fn xa_be_x64_swap_cc(cc: Val) -> Val {
    if (cc == "e") {
        "e"
    } else if (cc == "ne") {
        "ne"
    } else if (cc == "l") {
        "g"
    } else if (cc == "g") {
        "l"
    } else if (cc == "le") {
        "ge"
    } else if (cc == "ge") {
        "le"
    } else if (cc == "b") {
        "a"
    } else if (cc == "a") {
        "b"
    } else if (cc == "be") {
        "ae"
    } else if (cc == "ae") {
        "be"
    } else {
        None
    }
}

/// Emit integer comparison into RFLAGS without clobbering any vreg; returns (cons eff-cc st1)
pub fn xa_be_x64_emit_cmp_flags_cc(cc0: Val, forbid: Val, op_a0: Val, op_b0: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let swap_cc = if ((!cc0.is_none()) &&
            al_eq(xa_air_v_op_tag(op_a0), sym("imm-i")) &&
            al_truthy(&(xa_be_x64_i32_fits(xa_air_v_op_arg1(op_a0)))) &&
            al_eq(xa_air_v_op_tag(op_b0), sym("var"))) {
        xa_be_x64_swap_cc(cc0)
    } else {
        None
    };
    let cc = (if swap_cc.is_none() { cc0 } else { swap_cc });
    let op_a = (if swap_cc.is_none() { op_a0 } else { op_b0 });
    let op_b = (if swap_cc.is_none() { op_b0 } else { op_a0 });
    let a_var_p = al_eq(xa_air_v_op_tag(op_a), sym("var"));
    let b_var_p = al_eq(xa_air_v_op_tag(op_b), sym("var"));
    let a_xloc = if al_truthy(&(a_var_p)) {
        xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr)
    } else {
        None
    };
    let b_xloc = if al_truthy(&(b_var_p)) {
        xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr)
    } else {
        None
    };
    let ag = (if al_truthy(&(a_var_p)) { xa_be_x64_op_gpr_id(a_xloc) } else { -1 });
    let bg = (if al_truthy(&(b_var_p)) { xa_be_x64_op_gpr_id(b_xloc) } else { -1 });
    let b_imm_ok = if al_eq(xa_air_v_op_tag(op_b), sym("imm-i")) {
        xa_be_x64_i32_fits(xa_air_v_op_arg1(op_b))
    } else {
        None
    };
    let t0cc = if (al_truthy(&(b_imm_ok)) && (xa_air_v_op_arg1(op_b) == 0)) {
        xa_be_x64_test0_cc(cc)
    } else {
        None
    };
    if ((ag >= 0) && (!t0cc.is_none())) {
        cons(t0cc, xa_be_x64_emit(vec![28, ag, ag], st))
    } else if ((ag >= 0) && al_truthy(&(b_imm_ok))) {
        cons(cc, xa_be_x64_emit(vec![10, ag, xa_air_v_op_arg1(op_b)], st))
    } else if ((ag >= 0) && (bg >= 0)) {
        cons(cc, xa_be_x64_emit(vec![22, ag, bg], st))
    } else if (ag >= 0) {
        cons(
            cc,
            {
                let __th_1 = st;
                let __th_2 = xa_be_x64_load_op_gpr(op_b, 11, loc_map, vmap, fr, None, data_map, __th_1);
                xa_be_x64_emit(vec![22, ag, 11], __th_2)
            }
        )
    } else if (!t0cc.is_none()) {
        cons(
            t0cc,
            {
                let __th_1 = st;
                let __th_2 = xa_be_x64_load_op_gpr(op_a, 11, loc_map, vmap, fr, None, data_map, __th_1);
                xa_be_x64_emit(vec![28, 11, 11], __th_2)
            }
        )
    } else if al_truthy(&(b_imm_ok)) {
        cons(
            cc,
            {
                let __th_1 = st;
                let __th_2 = xa_be_x64_load_op_gpr(op_a, 11, loc_map, vmap, fr, None, data_map, __th_1);
                xa_be_x64_emit(vec![10, 11, xa_air_v_op_arg1(op_b)], __th_2)
            }
        )
    } else if (bg >= 0) {
        cons(
            cc,
            {
                let __th_1 = st;
                let __th_2 = xa_be_x64_load_op_gpr(op_a, 11, loc_map, vmap, fr, None, data_map, __th_1);
                xa_be_x64_emit(vec![22, 11, bg], __th_2)
            }
        )
    } else {
        let t0 = xa_be_x64_pick_gpr_temp(forbid);
        let tmp0 = xa_be_x64_fr_tmp0(fr);
        cons(
            cc,
            {
                let __th_1 = st;
                let __th_2 = xa_be_x64_emit(vec![3, 5, tmp0, t0], __th_1);
                let __th_3 = xa_be_x64_load_op_gpr(op_a, t0, loc_map, vmap, fr, None, data_map, __th_2);
                let __th_4 = xa_be_x64_load_op_gpr(op_b, 11, loc_map, vmap, fr, None, data_map, __th_3);
                let __th_5 = xa_be_x64_emit(vec![22, t0, 11], __th_4);
                xa_be_x64_emit(vec![2, t0, 5, tmp0], __th_5)
            }
        )
    }
}

/// Emit an integer comparison into RFLAGS discarding any `test r, r` condition-code remapping.
pub fn xa_be_x64_emit_cmp_flags(forbid: Val, op_a: Val, op_b: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    tail(xa_be_x64_emit_cmp_flags_cc(None, forbid, op_a, op_b, loc_map, vmap, fr, data_map, st))
}

/// Emit integer comparison -> 0/1 in d-xloc
pub fn xa_be_x64_emit_cmp_b1(cc: Val, d_xloc: Val, op_a: Val, op_b: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let dg = xa_be_x64_op_gpr_id(d_xloc);
    let cres = xa_be_x64_emit_cmp_flags_cc(cc, (if (dg >= 0) { vec![dg] } else { None }), op_a, op_b, loc_map, vmap, fr, data_map, st);
    let eff_cc = head(cres);
    let st1 = tail(cres);
    if (dg >= 0) {
        let __th_1 = st1;
        let __th_2 = xa_be_x64_emit(vec![140, eff_cc, dg], __th_1);
        xa_be_x64_emit(vec![141, dg], __th_2)
    } else {
        let __th_1 = st1;
        let __th_2 = xa_be_x64_emit(vec![140, eff_cc, 11], __th_1);
        let __th_3 = xa_be_x64_emit(vec![141, 11], __th_2);
        xa_be_x64_store_gpr(d_xloc, 11, __th_3)
    }
}

/// Emit shifts (l.shl=34/57, l.shr=35/58, l.sar=36/67)
pub fn xa_be_x64_emit_shift(ri_op: Val, rcl_op: Val, skind: Val, dty: Val, dst_xloc: Val, op_a: Val, op_b: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let dg = xa_be_x64_op_gpr_id(dst_xloc);
    let is_shr = (skind == "shr");
    let is_sar = (skind == "sar");
    if al_eq(xa_air_v_op_tag(op_b), sym("imm-i")) {
        let cnt = al_mod(xa_air_v_op_arg1(op_b), 64);
        let r_d = (if (dg >= 0) { dg } else { 11 });
        let w64_p = xa_be_x64_w64_p(dty);
        let ag = if al_eq(xa_air_v_op_tag(op_a), sym("var")) {
            xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr))
        } else {
            -1
        };
        if (al_truthy(&(w64_p)) && (cnt == 0)) {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, None, data_map, __th_1);
            xa_be_x64_store_gpr(dst_xloc, r_d, __th_2)
        } else if (al_truthy(&(w64_p)) &&
            (ri_op == 34) &&
            (cnt == 1) &&
            (ag >= 0) &&
            (!(r_d == ag)) &&
            (!((ag & 7) == 4))) {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![148, r_d, ag, ag, 0, 0], __th_1);
            xa_be_x64_store_gpr(dst_xloc, r_d, __th_2)
        } else {
            let s0 = xa_be_x64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, None, data_map, st);
            let s1 = (if al_truthy(&(is_shr)) { xa_be_x64_wrap_reg_width(r_d, dty, None, s0) } else { (if al_truthy(&(is_sar)) { xa_be_x64_wrap_reg_width(r_d, dty, true, s0) } else { s0 }) });
            let __th_1 = s1;
            let __th_2 = xa_be_x64_emit(vec![ri_op, r_d, cnt], __th_1);
            let __th_3 = xa_be_x64_wrap_reg_width(r_d, dty, true, __th_2);
            xa_be_x64_store_gpr(dst_xloc, r_d, __th_3)
        }
    } else {
        let a_var_p = al_eq(xa_air_v_op_tag(op_a), sym("var"));
        let a_xloc = if al_truthy(&(a_var_p)) {
            xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr)
        } else {
            None
        };
        let b_xloc = xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr);
        let ag = (if al_truthy(&(a_var_p)) { xa_be_x64_op_gpr_id(a_xloc) } else { -1 });
        let bg = xa_be_x64_op_gpr_id(b_xloc);
        if ((dg >= 0) && (!(dg == 1))) {
            let st1 = (if ((ag == 1) && (bg == dg)) { {
                let __th_1 = st;
                let __th_2 = xa_be_x64_emit(vec![1, 11, dg], __th_1);
                let __th_3 = xa_be_x64_emit(vec![1, dg, 1], __th_2);
                xa_be_x64_emit(vec![1, 1, 11], __th_3)
            } } else { (if (ag == 1) { {
                let __th_1 = st;
                let __th_2 = xa_be_x64_load_op_gpr(op_a, dg, loc_map, vmap, fr, None, data_map, __th_1);
                xa_be_x64_load_gpr(b_xloc, 1, __th_2)
            } } else { {
                let __th_1 = st;
                let __th_2 = xa_be_x64_load_gpr(b_xloc, 1, __th_1);
                xa_be_x64_load_op_gpr(op_a, dg, loc_map, vmap, fr, None, data_map, __th_2)
            } }) });
            let st1b = (if al_truthy(&(is_shr)) { xa_be_x64_wrap_reg_width(dg, dty, None, st1) } else { (if al_truthy(&(is_sar)) { xa_be_x64_wrap_reg_width(dg, dty, true, st1) } else { st1 }) });
            let __th_1 = st1b;
            let __th_2 = xa_be_x64_emit(vec![rcl_op, dg], __th_1);
            xa_be_x64_wrap_reg_width(dg, dty, true, __th_2)
        } else {
            let st1 = if (ag == 1) {
                {
                    let __th_1 = st;
                    let __th_2 = xa_be_x64_load_op_gpr(op_a, 11, loc_map, vmap, fr, None, data_map, __th_1);
                    xa_be_x64_load_gpr(b_xloc, 1, __th_2)
                }
            } else {
                {
                    let __th_1 = st;
                    let __th_2 = xa_be_x64_load_gpr(b_xloc, 1, __th_1);
                    xa_be_x64_load_op_gpr(op_a, 11, loc_map, vmap, fr, None, data_map, __th_2)
                }
            };
            let st1b = (if al_truthy(&(is_shr)) { xa_be_x64_wrap_reg_width(11, dty, None, st1) } else { (if al_truthy(&(is_sar)) { xa_be_x64_wrap_reg_width(11, dty, true, st1) } else { st1 }) });
            let st2 = {
                let __th_1 = st1b;
                let __th_2 = xa_be_x64_emit(vec![rcl_op, 11], __th_1);
                xa_be_x64_wrap_reg_width(11, dty, true, __th_2)
            };
            xa_be_x64_store_gpr(dst_xloc, 11, st2)
        }
    }
}

/// Emit signed/unsigned div/rem (opstr: l.sdiv/l.udiv/l.srem/l.urem)
/// Narrow and sign- or zero-extend a GPR to match sub-64-bit AIR integer widths (i8, i16, i32).
pub fn xa_be_x64_wrap_reg_width(reg: Val, wty: Val, signed_p: Val, st: Val) -> Val {
    if (wty == "i8") {
        if al_truthy(&(signed_p)) {
            xa_be_x64_emit(vec![145, 8, reg, reg], st)
        } else {
            xa_be_x64_emit(vec![31, reg, 255], st)
        }
    } else if (wty == "i16") {
        if al_truthy(&(signed_p)) {
            xa_be_x64_emit(vec![145, 16, reg, reg], st)
        } else {
            xa_be_x64_emit(vec![31, reg, 65535], st)
        }
    } else if (wty == "i32") {
        if al_truthy(&(signed_p)) {
            xa_be_x64_emit(vec![145, 32, reg, reg], st)
        } else {
            xa_be_x64_emit(vec![56, reg, reg], st)
        }
    } else {
        st
    }
}

/// Lower signed/unsigned division and remainder with explicit zero-divisor trap (rt_div_zero)
/// and signed INT64_MIN / -1 overflow guard so x86-64 idiv never raises #DE.
/// Signed/unsigned div/rem (`l.sdiv`/`l.udiv`/`l.srem`/`l.urem`) with div-by-zero trap (skipped when `(attr nz t)`),
/// 32-bit `div r32` fast path when `(attr u32 t)` proves operands in `[0, 2^32-1]`, and INT64_MIN/-1 guard
/// (skipped when numerator is a known non-INT64_MIN immediate).
pub fn xa_be_x64_emit_divrem(opstr: Val, d0_ty: Val, dst_xloc: Val, op_a: Val, op_b: Val, attrs: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let signed_p = ((opstr == "l.sdiv") || (opstr == "l.srem"));
    let rem_p = ((opstr == "l.srem") || (opstr == "l.urem"));
    let nz_p = xa_be_x64_attr_flag_p(attrs, "nz");
    let wty = d0_ty.to_string();
    let u32_p = if (!al_truthy(&(signed_p))) {
        if (!al_truthy(&(rem_p))) {
            (if (wty == "i64") { xa_be_x64_attr_flag_p(attrs, "u32") } else { None })
        } else {
            None
        }
    } else {
        None
    };
    let st0 = {
        let __th_1 = st;
        let __th_2 = xa_be_x64_load_op_gpr(op_b, 11, loc_map, vmap, fr, None, data_map, __th_1);
        let __th_3 = xa_be_x64_load_op_gpr(op_a, 0, loc_map, vmap, fr, None, data_map, __th_2);
        let __th_4 = xa_be_x64_wrap_reg_width(11, wty, signed_p, __th_3);
        xa_be_x64_wrap_reg_width(0, wty, signed_p, __th_4)
    };
    let st1 = if al_truthy(&(nz_p)) {
        st0
    } else {
        {
            let lz_r = xa_be_x64_new_lbl(".Ldivz_", st0);
            let ldivz = head(lz_r);
            let __th_1 = tail(lz_r);
            let __th_2 = xa_be_x64_emit(vec![28, 11, 11], __th_1);
            let __th_3 = xa_be_x64_emit(vec![5, "e", ldivz], __th_2);
            let __th_4 = xa_be_x64_emit_cold(vec![0, ldivz], __th_3);
            xa_be_x64_emit_trap_call_cold("rt_div_zero", fr, __th_4)
        }
    };
    if al_truthy(&(signed_p)) {
        xa_be_x64_emit_divrem_signed(rem_p, wty, dst_xloc, op_a, st1)
    } else {
        let res_r = (if al_truthy(&(rem_p)) { 2 } else { 0 });
        let st2 = {
            let __th_1 = st1;
            let __th_2 = xa_be_x64_emit(vec![163, 2, 2], __th_1);
            let __th_3 = xa_be_x64_emit(vec![(if al_truthy(&(u32_p)) { 238 } else { 65 }), 11], __th_2);
            xa_be_x64_wrap_reg_width(res_r, wty, true, __th_3)
        };
        xa_be_x64_store_gpr(dst_xloc, res_r, st2)
    }
}

/// Compute byte address (base + off) into `addr-reg`
pub fn xa_be_x64_emit_addr_add(addr_reg: Val, op_base: Val, op_off: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let b_var_p = al_eq(xa_air_v_op_tag(op_base), sym("var"));
    let b_xloc = if al_truthy(&(b_var_p)) {
        xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr)
    } else {
        None
    };
    let bg = (if al_truthy(&(b_var_p)) { xa_be_x64_op_gpr_id(b_xloc) } else { -1 });
    let off_imm_p = if al_eq(xa_air_v_op_tag(op_off), sym("imm-i")) {
        xa_be_x64_i32_fits(xa_air_v_op_arg1(op_off))
    } else {
        None
    };
    if ((bg >= 0) && al_truthy(&(off_imm_p))) {
        let imm = xa_air_v_op_arg1(op_off);
        if (imm == 0) {
            if (addr_reg == bg) {
                st
            } else {
                xa_be_x64_emit(vec![1, addr_reg, bg], st)
            }
        } else {
            xa_be_x64_emit(vec![14, addr_reg, bg, imm], st)
        }
    } else if al_truthy(&(off_imm_p)) {
        let imm = xa_air_v_op_arg1(op_off);
        if (imm == 0) {
            xa_be_x64_load_op_gpr(op_base, addr_reg, loc_map, vmap, fr, None, data_map, st)
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(op_base, addr_reg, loc_map, vmap, fr, None, data_map, __th_1);
            xa_be_x64_emit(vec![11, addr_reg, imm], __th_2)
        }
    } else {
        let o_var_p = al_eq(xa_air_v_op_tag(op_off), sym("var"));
        let o_xloc = if al_truthy(&(o_var_p)) {
            xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_off), loc_map, vmap, fr)
        } else {
            None
        };
        let og = (if al_truthy(&(o_var_p)) { xa_be_x64_op_gpr_id(o_xloc) } else { -1 });
        if ((bg >= 0) && (og >= 0) && ((!((og & 7) == 4)) || (!((bg & 7) == 4)))) {
            let swap_bo = ((og & 7) == 4);
            let lb = (if al_truthy(&(swap_bo)) { og } else { bg });
            let li = (if al_truthy(&(swap_bo)) { bg } else { og });
            xa_be_x64_emit(vec![148, addr_reg, lb, li, 0, 0], st)
        } else if (al_truthy(&(o_var_p)) && (og >= 0) && (!(og == addr_reg))) {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(op_base, addr_reg, loc_map, vmap, fr, None, data_map, __th_1);
            xa_be_x64_emit(vec![23, addr_reg, og], __th_2)
        } else if (al_truthy(&(b_var_p)) && (bg >= 0) && (!(bg == addr_reg))) {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(op_off, addr_reg, loc_map, vmap, fr, None, data_map, __th_1);
            xa_be_x64_emit(vec![23, addr_reg, bg], __th_2)
        } else {
            let t0 = xa_be_x64_pick_gpr_temp((if (bg >= 0) { vec![addr_reg, bg] } else { vec![addr_reg] }));
            let tmp2 = xa_be_x64_fr_tmp2(fr);
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![3, 5, tmp2, t0], __th_1);
            let __th_3 = xa_be_x64_load_op_gpr(op_off, t0, loc_map, vmap, fr, None, data_map, __th_2);
            let __th_4 = xa_be_x64_load_op_gpr(op_base, addr_reg, loc_map, vmap, fr, None, data_map, __th_3);
            let __th_5 = xa_be_x64_emit(vec![23, addr_reg, t0], __th_4);
            xa_be_x64_emit(vec![2, t0, 5, tmp2], __th_5)
        }
    }
}

/// Load width `ty` from `[base_reg + disp]` into `dst-xloc` (using `r11` or `t0` if needed)
pub fn xa_be_x64_load_from_mem(dst_xloc: Val, ty: Val, base_reg: Val, disp: Val, fr: Val, st: Val) -> Val {
    if (ty == "f64") {
        let dx = xa_be_x64_op_xmm_id(dst_xloc);
        if (dx >= 0) {
            xa_be_x64_emit(vec![95, dx, base_reg, disp], st)
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![2, 11, base_reg, disp], __th_1);
            xa_be_x64_store_gpr(dst_xloc, 11, __th_2)
        }
    } else if (ty == "f32") {
        let dx = xa_be_x64_op_xmm_id(dst_xloc);
        if (dx >= 0) {
            xa_be_x64_emit(vec![114, dx, base_reg, disp], st)
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![135, 11, base_reg, disp], __th_1);
            xa_be_x64_store_gpr(dst_xloc, 11, __th_2)
        }
    } else if (ty == "b1") {
        let dg = xa_be_x64_op_gpr_id(dst_xloc);
        if (dg >= 0) {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![38, dg, base_reg, disp], __th_1);
            let __th_3 = xa_be_x64_emit(vec![28, dg, dg], __th_2);
            let __th_4 = xa_be_x64_emit(vec![140, "ne", dg], __th_3);
            xa_be_x64_emit(vec![141, dg], __th_4)
        } else {
            let t0 = xa_be_x64_pick_gpr_temp(None);
            let tmp1 = xa_be_x64_fr_tmp1(fr);
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![3, 5, tmp1, t0], __th_1);
            let __th_3 = xa_be_x64_emit(vec![38, t0, base_reg, disp], __th_2);
            let __th_4 = xa_be_x64_emit(vec![28, t0, t0], __th_3);
            let __th_5 = xa_be_x64_emit(vec![140, "ne", t0], __th_4);
            let __th_6 = xa_be_x64_emit(vec![141, t0], __th_5);
            let __th_7 = xa_be_x64_store_gpr(dst_xloc, t0, __th_6);
            xa_be_x64_emit(vec![2, t0, 5, tmp1], __th_7)
        }
    } else if (ty == "i8") {
        let dg = xa_be_x64_op_gpr_id(dst_xloc);
        if (dg >= 0) {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![38, dg, base_reg, disp], __th_1);
            xa_be_x64_wrap_reg_width(dg, "i8", true, __th_2)
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![38, 11, base_reg, disp], __th_1);
            let __th_3 = xa_be_x64_wrap_reg_width(11, "i8", true, __th_2);
            xa_be_x64_store_gpr(dst_xloc, 11, __th_3)
        }
    } else if (ty == "i16") {
        let dg = xa_be_x64_op_gpr_id(dst_xloc);
        if (dg >= 0) {
            xa_be_x64_emit(vec![143, dg, base_reg, disp], st)
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![143, 11, base_reg, disp], __th_1);
            xa_be_x64_store_gpr(dst_xloc, 11, __th_2)
        }
    } else if (ty == "i32") {
        let dg = xa_be_x64_op_gpr_id(dst_xloc);
        if (dg >= 0) {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![135, dg, base_reg, disp], __th_1);
            xa_be_x64_wrap_reg_width(dg, "i32", true, __th_2)
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![135, 11, base_reg, disp], __th_1);
            let __th_3 = xa_be_x64_wrap_reg_width(11, "i32", true, __th_2);
            xa_be_x64_store_gpr(dst_xloc, 11, __th_3)
        }
    } else {
        let dg = xa_be_x64_op_gpr_id(dst_xloc);
        if (dg >= 0) {
            xa_be_x64_emit(vec![2, dg, base_reg, disp], st)
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![2, 11, base_reg, disp], __th_1);
            xa_be_x64_store_gpr(dst_xloc, 11, __th_2)
        }
    }
}

/// Clean 16-bit load via movsx (Op 143) or movzx (Op 245, when `zext-p`) r64, word ptr [base+disp].
pub fn xa_be_x64_load_i16_safe(dst_xloc: Val, base_reg: Val, disp: Val, zext_p: Val, fr: Val, st: Val) -> Val {
    let dg = xa_be_x64_op_gpr_id(dst_xloc);
    let opc = (if al_truthy(&(zext_p)) { 245 } else { 143 });
    if (dg >= 0) {
        xa_be_x64_emit(vec![opc, dg, base_reg, disp], st)
    } else if (!(base_reg == 11)) {
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![opc, 11, base_reg, disp], __th_1);
        xa_be_x64_store_gpr(dst_xloc, 11, __th_2)
    } else {
        let t0 = xa_be_x64_pick_gpr_temp(vec![base_reg]);
        let tmp1 = xa_be_x64_fr_tmp1(fr);
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![3, 5, tmp1, t0], __th_1);
        let __th_3 = xa_be_x64_emit(vec![opc, t0, base_reg, disp], __th_2);
        let __th_4 = xa_be_x64_store_gpr(dst_xloc, t0, __th_3);
        xa_be_x64_emit(vec![2, t0, 5, tmp1], __th_4)
    }
}

/// Single-copy atomic 16-bit load via 8B-aligned qword read (for l.load.acq / l.load.sc)
pub fn xa_be_x64_load_i16_atomic(dst_xloc: Val, op_base: Val, op_off: Val, zext_p: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let dg = xa_be_x64_op_gpr_id(dst_xloc);
    let need_save_rcx = (!(dg == 1));
    let t0 = (if ((dg >= 0) && (!(dg == 1))) { dg } else { xa_be_x64_pick_gpr_temp(vec![1]) });
    let need_save_t0 = (!(dg == t0));
    let tmp1 = xa_be_x64_fr_tmp1(fr);
    let tmp3 = xa_be_x64_fr_tmp3(fr);
    let s0 = (if al_truthy(&(need_save_rcx)) { xa_be_x64_emit(vec![3, 5, tmp1, 1], st) } else { st });
    let s1 = (if al_truthy(&(need_save_t0)) { xa_be_x64_emit(vec![3, 5, tmp3, t0], s0) } else { s0 });
    let s2a = {
        let __th_1 = s1;
        let __th_2 = xa_be_x64_emit_addr_add(11, op_base, op_off, loc_map, vmap, fr, data_map, __th_1);
        let __th_3 = xa_be_x64_emit(vec![1, 1, 11], __th_2);
        let __th_4 = xa_be_x64_emit(vec![31, 1, 7], __th_3);
        let __th_5 = xa_be_x64_emit(vec![34, 1, 3], __th_4);
        let __th_6 = xa_be_x64_emit(vec![31, 11, -8], __th_5);
        let __th_7 = xa_be_x64_emit(vec![2, t0, 11, 0], __th_6);
        let __th_8 = xa_be_x64_emit(vec![58, t0], __th_7);
        xa_be_x64_emit(vec![31, t0, 65535], __th_8)
    };
    let s2 = (if al_truthy(&(zext_p)) { s2a } else { xa_be_x64_wrap_reg_width(t0, "i16", true, s2a) });
    let s3 = (if al_truthy(&(need_save_rcx)) { xa_be_x64_emit(vec![2, 1, 5, tmp1], s2) } else { s2 });
    let s4 = xa_be_x64_store_gpr(dst_xloc, t0, s3);
    if al_truthy(&(need_save_t0)) {
        xa_be_x64_emit(vec![2, t0, 5, tmp3], s4)
    } else {
        s4
    }
}

/// Lower l.load / l.load.imm / l.load.vol / l.load.acq / l.load.sc, dispatching base+disp32
/// direct loads, computed addresses, and single-copy atomic 16-bit loads.
pub fn xa_be_x64_emit_load_ex(dst_xloc: Val, args: Val, dty: Val, atom_p: Val, zext_p: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
    let mty = (if al_truthy(&(has_ty)) { xa_air_v_op_arg1(head(args)) } else { dty }).to_string();
    let rem = (if al_truthy(&(has_ty)) { tail(args) } else { args });
    let op_base = nth(0, rem);
    let op_off = nth(1, rem);
    let b_var_p = al_eq(xa_air_v_op_tag(op_base), sym("var"));
    let b_xloc = if al_truthy(&(b_var_p)) {
        xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr)
    } else {
        None
    };
    let bg = (if al_truthy(&(b_var_p)) { xa_be_x64_op_gpr_id(b_xloc) } else { -1 });
    let off_imm_p = if al_eq(xa_air_v_op_tag(op_off), sym("imm-i")) {
        xa_be_x64_i32_fits(xa_air_v_op_arg1(op_off))
    } else {
        None
    };
    let o_var_p = al_eq(xa_air_v_op_tag(op_off), sym("var"));
    let og = if al_truthy(&(o_var_p)) {
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_off), loc_map, vmap, fr))
    } else {
        -1
    };
    let dg = xa_be_x64_op_gpr_id(dst_xloc);
    if (al_truthy(&(atom_p)) && (mty == "i16")) {
        xa_be_x64_load_i16_atomic(dst_xloc, op_base, op_off, zext_p, loc_map, vmap, fr, data_map, st)
    } else if ((bg >= 0) && al_truthy(&(off_imm_p))) {
        let disp = xa_air_v_op_arg1(op_off);
        if (al_truthy(&(zext_p)) && (mty == "i8")) {
            let rd = (if (dg >= 0) { dg } else { 11 });
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![38, rd, bg, disp], __th_1);
            xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
        } else if (al_truthy(&(zext_p)) && (mty == "i32")) {
            let rd = (if (dg >= 0) { dg } else { 11 });
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![135, rd, bg, disp], __th_1);
            xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
        } else if (mty == "i16") {
            xa_be_x64_load_i16_safe(dst_xloc, bg, disp, zext_p, fr, st)
        } else {
            xa_be_x64_load_from_mem(dst_xloc, mty, bg, disp, fr, st)
        }
    } else if (((mty == "i8") || (mty == "b1")) &&
        (al_truthy(&(xa_be_x64_sib_regs_ok_p(bg, og))) || al_truthy(&(xa_be_x64_sib_regs_ok_p(og, bg))))) {
        let swap_bo = (!(al_truthy(&(xa_be_x64_sib_regs_ok_p(bg, og)))));
        let sb = (if al_truthy(&(swap_bo)) { og } else { bg });
        let si = (if al_truthy(&(swap_bo)) { bg } else { og });
        let rd = (if (dg >= 0) { dg } else { 11 });
        if (mty == "b1") {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![40, rd, sb, si], __th_1);
            let __th_3 = xa_be_x64_emit(vec![28, rd, rd], __th_2);
            let __th_4 = xa_be_x64_emit(vec![140, "ne", rd], __th_3);
            let __th_5 = xa_be_x64_emit(vec![141, rd], __th_4);
            xa_be_x64_store_gpr(dst_xloc, rd, __th_5)
        } else if al_truthy(&(zext_p)) {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![40, rd, sb, si], __th_1);
            xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![40, rd, sb, si], __th_1);
            let __th_3 = xa_be_x64_wrap_reg_width(rd, "i8", true, __th_2);
            xa_be_x64_store_gpr(dst_xloc, rd, __th_3)
        }
    } else if ((al_truthy(&(xa_be_x64_w64_p(mty))) ||
            (al_truthy(&(zext_p)) && ((mty == "i16") || (mty == "i32")))) &&
        (al_truthy(&(xa_be_x64_sib_regs_ok_p(bg, og))) || al_truthy(&(xa_be_x64_sib_regs_ok_p(og, bg))))) {
        let swap_bo = (!(al_truthy(&(xa_be_x64_sib_regs_ok_p(bg, og)))));
        let rd = (if (dg >= 0) { dg } else { 11 });
        let opc = (if (mty == "i16") { 246 } else { (if (mty == "i32") { 247 } else { 187 }) });
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(
            vec![
                opc,
                rd,
                (if al_truthy(&(swap_bo)) { og } else { bg }),
                (if al_truthy(&(swap_bo)) { bg } else { og })
            ],
            __th_1
        );
        xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
    } else {
        let use_t0 = ((dg < 0) && ((!(mty == "f64")) && (!(mty == "f32"))));
        let areg = (if al_truthy(&(use_t0)) { xa_be_x64_pick_gpr_temp(None) } else { 11 });
        let tmp0 = xa_be_x64_fr_tmp0(fr);
        let disp = (if al_truthy(&(off_imm_p)) { xa_air_v_op_arg1(op_off) } else { 0 });
        let st0 = (if al_truthy(&(use_t0)) { xa_be_x64_emit(vec![3, 5, tmp0, areg], st) } else { st });
        let st1 = if al_truthy(&(off_imm_p)) {
            xa_be_x64_load_op_gpr(op_base, areg, loc_map, vmap, fr, None, data_map, st0)
        } else {
            xa_be_x64_emit_addr_add(areg, op_base, op_off, loc_map, vmap, fr, data_map, st0)
        };
        let st2 = (if (al_truthy(&(zext_p)) && (mty == "i8")) { {
            let rd = (if (dg >= 0) { dg } else { 11 });
            let __th_1 = st1;
            let __th_2 = xa_be_x64_emit(vec![38, rd, areg, disp], __th_1);
            xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
        } } else { (if (al_truthy(&(zext_p)) && (mty == "i32")) { {
            let rd = (if (dg >= 0) { dg } else { 11 });
            let __th_1 = st1;
            let __th_2 = xa_be_x64_emit(vec![135, rd, areg, disp], __th_1);
            xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
        } } else { (if (mty == "i16") { xa_be_x64_load_i16_safe(dst_xloc, areg, disp, zext_p, fr, st1) } else { xa_be_x64_load_from_mem(dst_xloc, mty, areg, disp, fr, st1) }) }) });
        if al_truthy(&(use_t0)) {
            xa_be_x64_emit(vec![2, areg, 5, tmp0], st2)
        } else {
            st2
        }
    }
}

/// Lower `l.load*` without forced zero-extension via `xa-be-x64-emit-load-ex`.
pub fn xa_be_x64_emit_load(dst_xloc: Val, args: Val, dty: Val, atom_p: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    xa_be_x64_emit_load_ex(dst_xloc, args, dty, atom_p, None, loc_map, vmap, fr, data_map, st)
}

/// Emit a sequentially-consistent memory barrier via locked `xchg [rbp+tmp2], r11`.
pub fn xa_be_x64_emit_sc_fence(fr: Val, st: Val) -> Val {
    let __th_1 = st;
    let __th_2 = xa_be_x64_emit(vec![4, 11, 0], __th_1);
    xa_be_x64_emit(vec![73, 5, xa_be_x64_fr_tmp2(fr), 11], __th_2)
}

/// Lower `l.fence`: emit hardware I/O fences via opcode 186 (0=lfence, 1=sfence, 2=mfence) for io-acq/io-rel/io-seq,
/// preserving legacy `(ord ...)` lowering otherwise. On x86-64 sfence orders stores only (not a full release fence).
pub fn xa_be_x64_emit_fence(ins: Val, args: Val, fr: Val, st: Val) -> Val {
    let io_ord = xa_air_v_io_fence_ord(args, xa_air_inst_attrs(ins));
    if (io_ord == "io-acq") {
        xa_be_x64_emit(vec![186, 0], st)
    } else if (io_ord == "io-rel") {
        xa_be_x64_emit(vec![186, 1], st)
    } else if (io_ord == "io-seq") {
        xa_be_x64_emit(vec![186, 2], st)
    } else {
        let ord = {
            let h = xa_air_v_get_attr(xa_air_inst_attrs(ins), "ord");
            if h.is_none() {
                "sc"
            } else {
                tail(h).to_string()
            }
        };
        if ((ord == "sc") || (ord == "acqrel")) {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![4, 11, 0], __th_1);
            xa_be_x64_emit(vec![73, 5, xa_be_x64_fr_tmp2(fr), 11], __th_2)
        } else {
            st
        }
    }
}

/// Emit a typed store (f64/f32/b1/i8/i16/i32/i64/val) to [base+disp], using xchg or a
/// trailing SC fence when sequential consistency is required.
pub fn xa_be_x64_store_to_mem(ty: Val, base_reg: Val, disp: Val, op_val: Val, sc_p: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let v_var_p = al_eq(xa_air_v_op_tag(op_val), sym("var"));
    let v_xloc = if al_truthy(&(v_var_p)) {
        xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_val), loc_map, vmap, fr)
    } else {
        None
    };
    let vg = (if al_truthy(&(v_var_p)) { xa_be_x64_op_gpr_id(v_xloc) } else { -1 });
    let vx = (if al_truthy(&(v_var_p)) { xa_be_x64_op_xmm_id(v_xloc) } else { -1 });
    let st1 = (if (ty == "f64") { if (vx >= 0) {
        xa_be_x64_emit(vec![96, base_reg, disp, vx], st)
    } else {
        {
            let t0 = xa_be_x64_pick_xmm_temp(None);
            let tmp1 = xa_be_x64_fr_tmp1(fr);
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit_xmm_tmp_save(fr, 5, tmp1, t0, __th_1);
            let __th_3 = xa_be_x64_load_op_xmm(op_val, t0, loc_map, vmap, fr, data_map, __th_2);
            let __th_4 = xa_be_x64_emit(vec![96, base_reg, disp, t0], __th_3);
            xa_be_x64_emit_xmm_tmp_rest(fr, t0, 5, tmp1, __th_4)
        }
    } } else { (if (ty == "f32") { {
        let need_cvt = ((!al_truthy(&(v_var_p))) && (!(al_eq(xa_air_v_op_tag(op_val), sym("imm-i")))));
        if ((vx >= 0) && (!al_truthy(&(need_cvt)))) {
            xa_be_x64_emit(vec![115, base_reg, disp, vx], st)
        } else {
            let t0 = xa_be_x64_pick_xmm_temp(None);
            let tmp1 = xa_be_x64_fr_tmp1(fr);
            let s0 = xa_be_x64_emit_xmm_tmp_save(fr, 5, tmp1, t0, st);
            let s1 = xa_be_x64_load_op_xmm(op_val, t0, loc_map, vmap, fr, data_map, s0);
            let s2 = (if al_truthy(&(need_cvt)) { xa_be_x64_emit(vec![117, t0, t0], s1) } else { s1 });
            let __th_1 = s2;
            let __th_2 = xa_be_x64_emit(vec![115, base_reg, disp, t0], __th_1);
            xa_be_x64_emit_xmm_tmp_rest(fr, t0, 5, tmp1, __th_2)
        }
    } } else { (if (ty == "b1") { if (!(base_reg == 11)) {
        {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(op_val, 11, loc_map, vmap, fr, None, data_map, __th_1);
            let __th_3 = xa_be_x64_emit(vec![28, 11, 11], __th_2);
            let __th_4 = xa_be_x64_emit(vec![140, "ne", 11], __th_3);
            let __th_5 = xa_be_x64_emit(vec![141, 11], __th_4);
            xa_be_x64_emit(vec![39, base_reg, disp, 11], __th_5)
        }
    } else {
        {
            let t0 = xa_be_x64_pick_gpr_temp(vec![base_reg]);
            let tmp1 = xa_be_x64_fr_tmp1(fr);
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![3, 5, tmp1, t0], __th_1);
            let __th_3 = xa_be_x64_load_op_gpr(op_val, t0, loc_map, vmap, fr, None, data_map, __th_2);
            let __th_4 = xa_be_x64_emit(vec![28, t0, t0], __th_3);
            let __th_5 = xa_be_x64_emit(vec![140, "ne", t0], __th_4);
            let __th_6 = xa_be_x64_emit(vec![141, t0], __th_5);
            let __th_7 = xa_be_x64_emit(vec![39, base_reg, disp, t0], __th_6);
            xa_be_x64_emit(vec![2, t0, 5, tmp1], __th_7)
        }
    } } else { (if (ty == "i8") { (if (vg >= 0) { xa_be_x64_emit(vec![39, base_reg, disp, vg], st) } else { (if (!(base_reg == 11)) { {
        let __th_1 = st;
        let __th_2 = xa_be_x64_load_op_gpr(op_val, 11, loc_map, vmap, fr, None, data_map, __th_1);
        xa_be_x64_emit(vec![39, base_reg, disp, 11], __th_2)
    } } else { {
        let t0 = xa_be_x64_pick_gpr_temp(vec![base_reg]);
        let tmp1 = xa_be_x64_fr_tmp1(fr);
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![3, 5, tmp1, t0], __th_1);
        let __th_3 = xa_be_x64_load_op_gpr(op_val, t0, loc_map, vmap, fr, None, data_map, __th_2);
        let __th_4 = xa_be_x64_emit(vec![39, base_reg, disp, t0], __th_3);
        xa_be_x64_emit(vec![2, t0, 5, tmp1], __th_4)
    } }) }) } else { (if (ty == "i16") { (if (vg >= 0) { xa_be_x64_emit(vec![144, base_reg, disp, vg], st) } else { (if (!(base_reg == 11)) { {
        let __th_1 = st;
        let __th_2 = xa_be_x64_load_op_gpr(op_val, 11, loc_map, vmap, fr, None, data_map, __th_1);
        xa_be_x64_emit(vec![144, base_reg, disp, 11], __th_2)
    } } else { {
        let t0 = xa_be_x64_pick_gpr_temp(vec![base_reg]);
        let tmp1 = xa_be_x64_fr_tmp1(fr);
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![3, 5, tmp1, t0], __th_1);
        let __th_3 = xa_be_x64_load_op_gpr(op_val, t0, loc_map, vmap, fr, None, data_map, __th_2);
        let __th_4 = xa_be_x64_emit(vec![144, base_reg, disp, t0], __th_3);
        xa_be_x64_emit(vec![2, t0, 5, tmp1], __th_4)
    } }) }) } else { (if (ty == "i32") { (if (vg >= 0) { xa_be_x64_emit(vec![136, base_reg, disp, vg], st) } else { (if (!(base_reg == 11)) { {
        let __th_1 = st;
        let __th_2 = xa_be_x64_load_op_gpr(op_val, 11, loc_map, vmap, fr, None, data_map, __th_1);
        xa_be_x64_emit(vec![136, base_reg, disp, 11], __th_2)
    } } else { {
        let t0 = xa_be_x64_pick_gpr_temp(vec![base_reg]);
        let tmp1 = xa_be_x64_fr_tmp1(fr);
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![3, 5, tmp1, t0], __th_1);
        let __th_3 = xa_be_x64_load_op_gpr(op_val, t0, loc_map, vmap, fr, None, data_map, __th_2);
        let __th_4 = xa_be_x64_emit(vec![136, base_reg, disp, t0], __th_3);
        xa_be_x64_emit(vec![2, t0, 5, tmp1], __th_4)
    } }) }) } else { (if al_truthy(&(sc_p)) { if (!(base_reg == 11)) {
        {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(op_val, 11, loc_map, vmap, fr, None, data_map, __th_1);
            xa_be_x64_emit(vec![73, base_reg, disp, 11], __th_2)
        }
    } else {
        {
            let t0 = xa_be_x64_pick_gpr_temp(vec![base_reg]);
            let tmp1 = xa_be_x64_fr_tmp1(fr);
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![3, 5, tmp1, t0], __th_1);
            let __th_3 = xa_be_x64_load_op_gpr(op_val, t0, loc_map, vmap, fr, None, data_map, __th_2);
            let __th_4 = xa_be_x64_emit(vec![73, base_reg, disp, t0], __th_3);
            xa_be_x64_emit(vec![2, t0, 5, tmp1], __th_4)
        }
    } } else { if (vg >= 0) {
        xa_be_x64_emit(vec![3, base_reg, disp, vg], st)
    } else {
        {
            let imm32 = xa_be_x64_const_i32_if_ok(op_val, None, data_map);
            if (!imm32.is_none()) {
                xa_be_x64_emit(vec![142, base_reg, disp, imm32], st)
            } else if (!(base_reg == 11)) {
                let __th_1 = st;
                let __th_2 = xa_be_x64_load_op_gpr(op_val, 11, loc_map, vmap, fr, None, data_map, __th_1);
                xa_be_x64_emit(vec![3, base_reg, disp, 11], __th_2)
            } else {
                let t0 = xa_be_x64_pick_gpr_temp(vec![base_reg]);
                let tmp1 = xa_be_x64_fr_tmp1(fr);
                let __th_1 = st;
                let __th_2 = xa_be_x64_emit(vec![3, 5, tmp1, t0], __th_1);
                let __th_3 = xa_be_x64_load_op_gpr(op_val, t0, loc_map, vmap, fr, None, data_map, __th_2);
                let __th_4 = xa_be_x64_emit(vec![3, base_reg, disp, t0], __th_3);
                xa_be_x64_emit(vec![2, t0, 5, tmp1], __th_4)
            }
        }
    } }) }) }) }) }) }) });
    if (al_truthy(&(sc_p)) &&
        ((ty == "b1") ||
            (ty == "i8") ||
            (ty == "i16") ||
            (ty == "i32") ||
            (ty == "f32") ||
            (ty == "f64"))) {
        xa_be_x64_emit_sc_fence(fr, st1)
    } else {
        st1
    }
}

/// Lower l.store / l.store.vol / l.store.rel / l.store.sc using direct [base+disp32] or an address temp.
pub fn xa_be_x64_emit_store(args: Val, sc_p: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
    let rem = (if al_truthy(&(has_ty)) { tail(args) } else { args });
    let op_base = nth(0, rem);
    let op_off = nth(1, rem);
    let op_val = nth(2, rem);
    let mty = (if al_truthy(&(has_ty)) { xa_air_v_op_arg1(head(args)) } else { (if al_eq(xa_air_v_op_tag(op_val), sym("var")) { (if (xa_air_ra_vmap_get(vmap, xa_air_v_op_arg1(op_val))).is_none() { "i64" } else { "val" }) } else { "i64" }) }).to_string();
    let b_var_p = al_eq(xa_air_v_op_tag(op_base), sym("var"));
    let b_xloc = if al_truthy(&(b_var_p)) {
        xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr)
    } else {
        None
    };
    let bg = (if al_truthy(&(b_var_p)) { xa_be_x64_op_gpr_id(b_xloc) } else { -1 });
    let off_imm_p = if al_eq(xa_air_v_op_tag(op_off), sym("imm-i")) {
        xa_be_x64_i32_fits(xa_air_v_op_arg1(op_off))
    } else {
        None
    };
    let o_var_p = al_eq(xa_air_v_op_tag(op_off), sym("var"));
    let og = if al_truthy(&(o_var_p)) {
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_off), loc_map, vmap, fr))
    } else {
        -1
    };
    let v_var_p = al_eq(xa_air_v_op_tag(op_val), sym("var"));
    let v_xloc = if al_truthy(&(v_var_p)) {
        xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_val), loc_map, vmap, fr)
    } else {
        None
    };
    let vg = (if al_truthy(&(v_var_p)) { xa_be_x64_op_gpr_id(v_xloc) } else { -1 });
    if ((bg >= 0) && al_truthy(&(off_imm_p))) {
        xa_be_x64_store_to_mem(mty, bg, xa_air_v_op_arg1(op_off), op_val, sc_p, loc_map, vmap, fr, data_map, st)
    } else if ((!al_truthy(&(sc_p))) &&
        (mty == "i8") &&
        (al_truthy(&(xa_be_x64_sib_regs_ok_p(bg, og))) || al_truthy(&(xa_be_x64_sib_regs_ok_p(og, bg))))) {
        let swap_bo = (!(al_truthy(&(xa_be_x64_sib_regs_ok_p(bg, og)))));
        let sb = (if al_truthy(&(swap_bo)) { og } else { bg });
        let si = (if al_truthy(&(swap_bo)) { bg } else { og });
        if (vg >= 0) {
            xa_be_x64_emit(vec![41, sb, si, vg], st)
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(op_val, 11, loc_map, vmap, fr, None, data_map, __th_1);
            xa_be_x64_emit(vec![41, sb, si, 11], __th_2)
        }
    } else if ((!al_truthy(&(sc_p))) &&
        al_truthy(&(xa_be_x64_w64_p(mty))) &&
        (al_truthy(&(xa_be_x64_sib_regs_ok_p(bg, og))) || al_truthy(&(xa_be_x64_sib_regs_ok_p(og, bg))))) {
        let swap_bo = (!(al_truthy(&(xa_be_x64_sib_regs_ok_p(bg, og)))));
        let sb = (if al_truthy(&(swap_bo)) { og } else { bg });
        let si = (if al_truthy(&(swap_bo)) { bg } else { og });
        if (vg >= 0) {
            xa_be_x64_emit(vec![188, sb, si, vg], st)
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(op_val, 11, loc_map, vmap, fr, None, data_map, __th_1);
            xa_be_x64_emit(vec![188, sb, si, 11], __th_2)
        }
    } else if ((!al_truthy(&(sc_p))) &&
        (!(mty == "b1")) &&
        ((vg >= 0) ||
            (al_truthy(&(xa_be_x64_w64_p(mty))) &&
                (!(xa_be_x64_const_i32_if_ok(op_val, None, data_map)).is_none())))) {
        let disp = (if al_truthy(&(off_imm_p)) { xa_air_v_op_arg1(op_off) } else { 0 });
        let st1 = if al_truthy(&(off_imm_p)) {
            xa_be_x64_load_op_gpr(op_base, 11, loc_map, vmap, fr, None, data_map, st)
        } else {
            xa_be_x64_emit_addr_add(11, op_base, op_off, loc_map, vmap, fr, data_map, st)
        };
        xa_be_x64_store_to_mem(mty, 11, disp, op_val, None, loc_map, vmap, fr, data_map, st1)
    } else {
        let areg = xa_be_x64_pick_gpr_temp((if (vg >= 0) { vec![vg] } else { None }));
        let tmp0 = xa_be_x64_fr_tmp0(fr);
        let disp = (if al_truthy(&(off_imm_p)) { xa_air_v_op_arg1(op_off) } else { 0 });
        let st0 = xa_be_x64_emit(vec![3, 5, tmp0, areg], st);
        let st1 = if al_truthy(&(off_imm_p)) {
            xa_be_x64_load_op_gpr(op_base, areg, loc_map, vmap, fr, None, data_map, st0)
        } else {
            xa_be_x64_emit_addr_add(areg, op_base, op_off, loc_map, vmap, fr, data_map, st0)
        };
        let __th_1 = st1;
        let __th_2 = xa_be_x64_store_to_mem(mty, areg, disp, op_val, sc_p, loc_map, vmap, fr, data_map, __th_1);
        xa_be_x64_emit(vec![2, areg, 5, tmp0], __th_2)
    }
}

/// Compute indexed byte address `base + idx * scale + disp` into areg without clobbering live vregs.
pub fn xa_be_x64_emit_idx_addr_clean(areg: Val, op_base: Val, op_idx: Val, op_sc: Val, op_disp: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let b_var_p = al_eq(xa_air_v_op_tag(op_base), sym("var"));
    let bg = if al_truthy(&(b_var_p)) {
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr))
    } else {
        -1
    };
    let sc_var_p = ((!op_sc.is_none()) && al_eq(xa_air_v_op_tag(op_sc), sym("var")));
    let sg = if al_truthy(&(sc_var_p)) {
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_sc), loc_map, vmap, fr))
    } else {
        -1
    };
    let disp_var_p = ((!op_disp.is_none()) && al_eq(xa_air_v_op_tag(op_disp), sym("var")));
    let dg = if al_truthy(&(disp_var_p)) {
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_disp), loc_map, vmap, fr))
    } else {
        -1
    };
    let sc_imm_p = ((!op_sc.is_none()) && al_eq(xa_air_v_op_tag(op_sc), sym("imm-i")));
    let sc_val = (if op_sc.is_none() { 8 } else { (if al_truthy(&(sc_imm_p)) { xa_air_v_op_arg1(op_sc) } else { -1 }) });
    let disp_imm_ok = if op_disp.is_none() {
        true
    } else {
        if al_eq(xa_air_v_op_tag(op_disp), sym("imm-i")) {
            xa_be_x64_i32_fits(xa_air_v_op_arg1(op_disp))
        } else {
            None
        }
    };
    let disp_val = (if op_disp.is_none() { 0 } else { (if al_truthy(&(disp_imm_ok)) { xa_air_v_op_arg1(op_disp) } else { 0 }) });
    let forb0 = (if (bg >= 0) { vec![areg, bg] } else { vec![areg] });
    let forb1 = (if (sg >= 0) { cons(sg, forb0) } else { forb0 });
    let forb = (if (dg >= 0) { cons(dg, forb1) } else { forb1 });
    let t0 = xa_be_x64_pick_gpr_temp(forb);
    let tmp1 = xa_be_x64_fr_tmp1(fr);
    let st0 = xa_be_x64_emit(vec![3, 5, tmp1, t0], st);
    let st1 = xa_be_x64_load_op_gpr(op_idx, t0, loc_map, vmap, fr, None, data_map, st0);
    let st2 = (if (sc_val == 1) { st1 } else { (if (sc_val == 2) { xa_be_x64_emit(vec![34, t0, 1], st1) } else { (if (sc_val == 4) { xa_be_x64_emit(vec![34, t0, 2], st1) } else { (if (sc_val == 8) { xa_be_x64_emit(vec![34, t0, 3], st1) } else { (if ((sc_val >= 0) && al_truthy(&(xa_be_x64_i32_fits(sc_val)))) { xa_be_x64_emit(vec![77, t0, t0, sc_val], st1) } else { {
        let __th_1 = st1;
        let __th_2 = xa_be_x64_load_op_gpr(op_sc, 11, loc_map, vmap, fr, None, data_map, __th_1);
        xa_be_x64_emit(vec![37, t0, 11], __th_2)
    } }) }) }) }) });
    let st3 = if ((!op_disp.is_none()) && (!al_truthy(&(disp_imm_ok)))) {
        {
            let __th_1 = st2;
            let __th_2 = xa_be_x64_load_op_gpr(op_disp, 11, loc_map, vmap, fr, None, data_map, __th_1);
            xa_be_x64_emit(vec![23, t0, 11], __th_2)
        }
    } else {
        st2
    };
    let st4 = {
        let __th_1 = st3;
        let __th_2 = xa_be_x64_load_op_gpr(op_base, areg, loc_map, vmap, fr, None, data_map, __th_1);
        xa_be_x64_emit(vec![23, areg, t0], __th_2)
    };
    let st5 = if (al_truthy(&(disp_imm_ok)) && (!(disp_val == 0))) {
        xa_be_x64_emit(vec![11, areg, disp_val], st4)
    } else {
        st4
    };
    xa_be_x64_emit(vec![2, t0, 5, tmp1], st5)
}

/// Extract an optional disp32 displacement for x86-64 SIB addressing, or nil if dynamic/out-of-range.
pub fn xa_be_x64_sib_disp_val(op_disp: Val) -> Val {
    if op_disp.is_none() {
        0
    } else if (al_eq(xa_air_v_op_tag(op_disp), sym("imm-i")) &&
        al_truthy(&(xa_be_x64_i32_fits(xa_air_v_op_arg1(op_disp))))) {
        xa_air_v_op_arg1(op_disp)
    } else {
        None
    }
}

/// Extract an immediate index scale factor (default 8 when omitted), or -1 if dynamic.
pub fn xa_be_x64_imm_scale(op_sc: Val) -> Val {
    if op_sc.is_none() {
        8
    } else if al_eq(xa_air_v_op_tag(op_sc), sym("imm-i")) {
        xa_air_v_op_arg1(op_sc)
    } else {
        -1
    }
}

/// Verify base/index GPRs are valid for direct x86-64 SIB encoding (rejecting r11 scratch and an rsp index).
pub fn xa_be_x64_sib_regs_ok_p(bg: Val, ig: Val) -> Val {
    ((bg >= 0) && ((!(bg == 11)) && ((ig >= 0) && ((!(ig == 11)) && (!(ig == 4))))))
}

/// Whether an immediate index scale has a register-only address form in xa-be-x64-emit-lea-scaled.
pub fn xa_be_x64_lea_scale_p(sc: Val) -> Val {
    ((sc == 1) || ((sc == 2) || ((sc == 4) || ((sc == 8) || (sc == 16)))))
}

/// r11 = bg + ig * sc for register-resident base and index (one lea-sib; scale 16 doubles the index first), so an
/// indexed f64/f32 access needs no saved temporary.
pub fn xa_be_x64_emit_lea_scaled(bg: Val, ig: Val, sc: Val, st: Val) -> Val {
    if (sc == 16) {
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![148, 11, ig, ig, 0, 0], __th_1);
        xa_be_x64_emit(vec![148, 11, bg, 11, 3, 0], __th_2)
    } else {
        xa_be_x64_emit(
            vec![
                148,
                11,
                bg,
                ig,
                (if (sc == 1) { 0 } else { (if (sc == 2) { 1 } else { (if (sc == 4) { 2 } else { 3 }) }) }),
                0
            ],
            st
        )
    }
}

/// Lower indexed l.loadx using direct x86-64 SIB loads (scales 1/4/8) when legal, else clean address calc.
pub fn xa_be_x64_emit_loadx_ex(dst_xloc: Val, args: Val, dty: Val, zext_p: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
    let mty = (if al_truthy(&(has_ty)) { xa_air_v_op_arg1(head(args)) } else { dty }).to_string();
    let rem = (if al_truthy(&(has_ty)) { tail(args) } else { args });
    let op_base = nth(0, rem);
    let op_idx = nth(1, rem);
    let nrem = xa_list_len(rem);
    let op_sc = (if (nrem >= 3) { nth(2, rem) } else { None });
    let op_disp = (if (nrem >= 4) { nth(3, rem) } else { None });
    let dg = xa_be_x64_op_gpr_id(dst_xloc);
    let bg = if al_eq(xa_air_v_op_tag(op_base), sym("var")) {
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr))
    } else {
        -1
    };
    let ig = if al_eq(xa_air_v_op_tag(op_idx), sym("var")) {
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_idx), loc_map, vmap, fr))
    } else {
        -1
    };
    let sc_val = xa_be_x64_imm_scale(op_sc);
    let disp_val = xa_be_x64_sib_disp_val(op_disp);
    let sib_both = xa_be_x64_sib_regs_ok_p(bg, ig);
    let sib_load_idx = ((!al_truthy(&(sib_both))) && ((bg >= 0) && ((!(bg == 11)) && (ig < 0))));
    let sib_load_base = (
        (!al_truthy(&(sib_both))) &&
        ((bg < 0) && ((ig >= 0) && ((!(ig == 11)) && (!((ig & 7) == 4)))))
    );
    let sib_ok = if (!disp_val.is_none()) {
        if al_truthy(&(sib_both)) {
            sib_both
        } else {
            (if al_truthy(&(sib_load_idx)) { sib_load_idx } else { sib_load_base })
        }
    } else {
        None
    };
    let sib_b = (if al_truthy(&(sib_load_base)) { 11 } else { bg });
    let sib_i = (if al_truthy(&(sib_load_idx)) { 11 } else { ig });
    if (al_truthy(&(sib_ok)) && (sc_val == 8) && ((mty == "i64") || (mty == "val") || (mty == "ptr"))) {
        let rd = (if (dg >= 0) { dg } else { 11 });
        let st0 = (if al_truthy(&(sib_load_idx)) { xa_be_x64_load_op_gpr(op_idx, 11, loc_map, vmap, fr, None, data_map, st) } else { (if al_truthy(&(sib_load_base)) { xa_be_x64_load_op_gpr(op_base, 11, loc_map, vmap, fr, None, data_map, st) } else { st }) });
        let __th_1 = st0;
        let __th_2 = xa_be_x64_emit(
            if (disp_val == 0) {
                vec![44, rd, sib_b, sib_i]
            } else {
                vec![44, rd, sib_b, sib_i, disp_val]
            },
            __th_1
        );
        xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
    } else if (al_truthy(&(sib_ok)) && (sc_val == 1) && al_truthy(&(xa_be_x64_w64_p(mty)))) {
        let rd = (if (dg >= 0) { dg } else { 11 });
        let st0 = (if al_truthy(&(sib_load_idx)) { xa_be_x64_load_op_gpr(op_idx, 11, loc_map, vmap, fr, None, data_map, st) } else { (if al_truthy(&(sib_load_base)) { xa_be_x64_load_op_gpr(op_base, 11, loc_map, vmap, fr, None, data_map, st) } else { st }) });
        let __th_1 = st0;
        let __th_2 = xa_be_x64_emit(
            if (disp_val == 0) {
                vec![187, rd, sib_b, sib_i]
            } else {
                vec![187, rd, sib_b, sib_i, disp_val]
            },
            __th_1
        );
        xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
    } else if (al_truthy(&(sib_ok)) && (sc_val == 4) && (mty == "i32")) {
        let rd = (if (dg >= 0) { dg } else { 11 });
        let opc = (if al_truthy(&(zext_p)) { 42 } else { 120 });
        let st0 = (if al_truthy(&(sib_load_idx)) { xa_be_x64_load_op_gpr(op_idx, 11, loc_map, vmap, fr, None, data_map, st) } else { (if al_truthy(&(sib_load_base)) { xa_be_x64_load_op_gpr(op_base, 11, loc_map, vmap, fr, None, data_map, st) } else { st }) });
        let __th_1 = st0;
        let __th_2 = xa_be_x64_emit(
            if (disp_val == 0) {
                vec![opc, rd, sib_b, sib_i]
            } else {
                vec![opc, rd, sib_b, sib_i, disp_val]
            },
            __th_1
        );
        xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
    } else if (al_truthy(&(sib_ok)) &&
        (sc_val == 1) &&
        ((mty == "i32") || (al_truthy(&(zext_p)) && (mty == "i16")))) {
        let rd = (if (dg >= 0) { dg } else { 11 });
        let opc = (if (mty == "i16") { 246 } else { 247 });
        let st0 = (if al_truthy(&(sib_load_idx)) { xa_be_x64_load_op_gpr(op_idx, 11, loc_map, vmap, fr, None, data_map, st) } else { (if al_truthy(&(sib_load_base)) { xa_be_x64_load_op_gpr(op_base, 11, loc_map, vmap, fr, None, data_map, st) } else { st }) });
        let st1 = xa_be_x64_emit(
            if (disp_val == 0) {
                vec![opc, rd, sib_b, sib_i]
            } else {
                vec![opc, rd, sib_b, sib_i, disp_val]
            },
            st0
        );
        let st2 = (if al_truthy(&(zext_p)) { st1 } else { xa_be_x64_wrap_reg_width(rd, "i32", true, st1) });
        xa_be_x64_store_gpr(dst_xloc, rd, st2)
    } else if (al_truthy(&(sib_ok)) && (sc_val == 1) && (mty == "i8")) {
        let rd = (if (dg >= 0) { dg } else { 11 });
        let st0 = (if al_truthy(&(sib_load_idx)) { xa_be_x64_load_op_gpr(op_idx, 11, loc_map, vmap, fr, None, data_map, st) } else { (if al_truthy(&(sib_load_base)) { xa_be_x64_load_op_gpr(op_base, 11, loc_map, vmap, fr, None, data_map, st) } else { st }) });
        if al_truthy(&(zext_p)) {
            let __th_1 = st0;
            let __th_2 = xa_be_x64_emit(
                if (disp_val == 0) {
                    vec![40, rd, sib_b, sib_i]
                } else {
                    vec![40, rd, sib_b, sib_i, disp_val]
                },
                __th_1
            );
            xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
        } else {
            let __th_1 = st0;
            let __th_2 = xa_be_x64_emit(
                if (disp_val == 0) {
                    vec![40, rd, sib_b, sib_i]
                } else {
                    vec![40, rd, sib_b, sib_i, disp_val]
                },
                __th_1
            );
            let __th_3 = xa_be_x64_wrap_reg_width(rd, "i8", true, __th_2);
            xa_be_x64_store_gpr(dst_xloc, rd, __th_3)
        }
    } else if (al_truthy(&(sib_ok)) && (sc_val == 1) && (mty == "b1") && (dg >= 0)) {
        let st0 = (if al_truthy(&(sib_load_idx)) { xa_be_x64_load_op_gpr(op_idx, 11, loc_map, vmap, fr, None, data_map, st) } else { (if al_truthy(&(sib_load_base)) { xa_be_x64_load_op_gpr(op_base, 11, loc_map, vmap, fr, None, data_map, st) } else { st }) });
        let __th_1 = st0;
        let __th_2 = xa_be_x64_emit(
            if (disp_val == 0) {
                vec![40, dg, sib_b, sib_i]
            } else {
                vec![40, dg, sib_b, sib_i, disp_val]
            },
            __th_1
        );
        let __th_3 = xa_be_x64_emit(vec![28, dg, dg], __th_2);
        let __th_4 = xa_be_x64_emit(vec![140, "ne", dg], __th_3);
        xa_be_x64_emit(vec![141, dg], __th_4)
    } else if (((mty == "f64") || (mty == "f32")) &&
        al_truthy(&(sib_both)) &&
        (!disp_val.is_none()) &&
        (xa_be_x64_op_xmm_id(dst_xloc) >= 0) &&
        ((sc_val == 1) || (sc_val == 2) || (sc_val == 4) || (sc_val == 8))) {
        xa_be_x64_emit(
            vec![
                (if (mty == "f64") { 196 } else { 197 }),
                xa_be_x64_op_xmm_id(dst_xloc),
                bg,
                ig,
                disp_val,
                (if (sc_val == 1) { 0 } else { (if (sc_val == 2) { 1 } else { (if (sc_val == 4) { 2 } else { 3 }) }) })
            ],
            st
        )
    } else if (((mty == "f64") || (mty == "f32")) &&
        al_truthy(&(sib_both)) &&
        (!disp_val.is_none()) &&
        al_truthy(&(xa_be_x64_lea_scale_p(sc_val)))) {
        xa_be_x64_load_from_mem(dst_xloc, mty, 11, disp_val, fr, xa_be_x64_emit_lea_scaled(bg, ig, sc_val, st))
    } else {
        let use_t0 = ((dg < 0) && ((!(mty == "f64")) && (!(mty == "f32"))));
        let areg = (if al_truthy(&(use_t0)) { xa_be_x64_pick_gpr_temp(None) } else { 11 });
        let tmp0 = xa_be_x64_fr_tmp0(fr);
        let st0 = (if al_truthy(&(use_t0)) { xa_be_x64_emit(vec![3, 5, tmp0, areg], st) } else { st });
        let lsh = (if (sc_val == 1) { 0 } else { (if (sc_val == 2) { 1 } else { (if (sc_val == 4) { 2 } else { (if (sc_val == 8) { 3 } else { -1 }) }) }) });
        let st1 = if ((!al_truthy(&(use_t0))) && al_truthy(&(sib_both)) && (!disp_val.is_none()) && (lsh >= 0)) {
            xa_be_x64_emit(vec![148, 11, bg, ig, lsh, disp_val], st0)
        } else {
            xa_be_x64_emit_idx_addr_clean(areg, op_base, op_idx, op_sc, op_disp, loc_map, vmap, fr, data_map, st0)
        };
        let st2 = (if (al_truthy(&(zext_p)) && (mty == "i8")) { {
            let rd = (if (dg >= 0) { dg } else { 11 });
            let __th_1 = st1;
            let __th_2 = xa_be_x64_emit(vec![38, rd, areg, 0], __th_1);
            xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
        } } else { (if (al_truthy(&(zext_p)) && (mty == "i32")) { {
            let rd = (if (dg >= 0) { dg } else { 11 });
            let __th_1 = st1;
            let __th_2 = xa_be_x64_emit(vec![135, rd, areg, 0], __th_1);
            xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
        } } else { (if (mty == "i16") { xa_be_x64_load_i16_safe(dst_xloc, areg, 0, zext_p, fr, st1) } else { xa_be_x64_load_from_mem(dst_xloc, mty, areg, 0, fr, st1) }) }) });
        if al_truthy(&(use_t0)) {
            xa_be_x64_emit(vec![2, areg, 5, tmp0], st2)
        } else {
            st2
        }
    }
}

/// Lower indexed `l.loadx` without forced zero-extension via `xa-be-x64-emit-loadx-ex`.
pub fn xa_be_x64_emit_loadx(dst_xloc: Val, args: Val, dty: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    xa_be_x64_emit_loadx_ex(dst_xloc, args, dty, None, loc_map, vmap, fr, data_map, st)
}

/// Lower indexed l.storex using direct x86-64 SIB stores (scales 1/4/8) when legal, else clean address calc.
pub fn xa_be_x64_emit_storex(args: Val, valtbl: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
    let rem = (if al_truthy(&(has_ty)) { tail(args) } else { args });
    let op_base = nth(0, rem);
    let op_idx = nth(1, rem);
    let nrem = xa_list_len(rem);
    let op_val = head(reverse(rem));
    let vty = xa_air_v_op_type(op_val, valtbl);
    let mty = (if al_truthy(&(has_ty)) { xa_air_v_op_arg1(head(args)) } else { (if (!vty.is_none()) { vty } else { "i64" }) }).to_string();
    let op_sc = (if (nrem >= 4) { nth(2, rem) } else { None });
    let op_disp = (if (nrem >= 5) { nth(3, rem) } else { None });
    let v_var_p = al_eq(xa_air_v_op_tag(op_val), sym("var"));
    let v_xloc = if al_truthy(&(v_var_p)) {
        xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_val), loc_map, vmap, fr)
    } else {
        None
    };
    let vg = (if al_truthy(&(v_var_p)) { xa_be_x64_op_gpr_id(v_xloc) } else { -1 });
    let bg = if al_eq(xa_air_v_op_tag(op_base), sym("var")) {
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr))
    } else {
        -1
    };
    let ig = if al_eq(xa_air_v_op_tag(op_idx), sym("var")) {
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_idx), loc_map, vmap, fr))
    } else {
        -1
    };
    let sc_val = xa_be_x64_imm_scale(op_sc);
    let disp_val = xa_be_x64_sib_disp_val(op_disp);
    let sib_both = xa_be_x64_sib_regs_ok_p(bg, ig);
    let sib_load_idx = (
        (!al_truthy(&(sib_both))) &&
        ((bg >= 0) && ((!(bg == 11)) && ((ig < 0) && ((vg >= 0) && (!(vg == 11))))))
    );
    let sib_load_base = (
        (!al_truthy(&(sib_both))) &&
        (
            (bg < 0) &&
            ((ig >= 0) && ((!(ig == 11)) && ((!((ig & 7) == 4)) && ((vg >= 0) && (!(vg == 11))))))
        )
    );
    let sib_ok = if (!disp_val.is_none()) {
        if al_truthy(&(sib_both)) {
            sib_both
        } else {
            (if al_truthy(&(sib_load_idx)) { sib_load_idx } else { sib_load_base })
        }
    } else {
        None
    };
    let sib_op = (if (al_truthy(&(sib_ok)) && (sc_val == 8) && ((mty == "i64") || (mty == "val") || (mty == "ptr"))) { 45 } else { (if (al_truthy(&(sib_ok)) && (sc_val == 1) && al_truthy(&(xa_be_x64_w64_p(mty)))) { 188 } else { (if (al_truthy(&(sib_ok)) && (sc_val == 4) && (mty == "i32")) { 43 } else { (if (al_truthy(&(sib_ok)) && (sc_val == 1) && (mty == "i32")) { 248 } else { (if (al_truthy(&(sib_ok)) && (sc_val == 1) && (mty == "i8")) { 41 } else { 0 }) }) }) }) });
    if (sib_op > 0) {
        if al_truthy(&(sib_load_idx)) {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(op_idx, 11, loc_map, vmap, fr, None, data_map, __th_1);
            xa_be_x64_emit(
                (if (disp_val == 0) { vec![sib_op, bg, 11, vg] } else { vec![sib_op, bg, 11, vg, disp_val] }),
                __th_2
            )
        } else if al_truthy(&(sib_load_base)) {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(op_base, 11, loc_map, vmap, fr, None, data_map, __th_1);
            xa_be_x64_emit(
                (if (disp_val == 0) { vec![sib_op, 11, ig, vg] } else { vec![sib_op, 11, ig, vg, disp_val] }),
                __th_2
            )
        } else if (vg >= 0) {
            xa_be_x64_emit(
                (if (disp_val == 0) { vec![sib_op, bg, ig, vg] } else { vec![sib_op, bg, ig, vg, disp_val] }),
                st
            )
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(op_val, 11, loc_map, vmap, fr, None, data_map, __th_1);
            xa_be_x64_emit(
                (if (disp_val == 0) { vec![sib_op, bg, ig, 11] } else { vec![sib_op, bg, ig, 11, disp_val] }),
                __th_2
            )
        }
    } else if (((mty == "f64") || (mty == "f32")) &&
        al_truthy(&(v_var_p)) &&
        (xa_be_x64_op_xmm_id(v_xloc) >= 0) &&
        al_truthy(&(sib_both)) &&
        (!disp_val.is_none()) &&
        al_truthy(&(xa_be_x64_lea_scale_p(sc_val)))) {
        xa_be_x64_store_to_mem(mty, 11, disp_val, op_val, None, loc_map, vmap, fr, data_map, xa_be_x64_emit_lea_scaled(bg, ig, sc_val, st))
    } else if (((mty == "f64") || (mty == "f32")) &&
        al_truthy(&(v_var_p)) &&
        (xa_be_x64_op_xmm_id(v_xloc) >= 0)) {
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit_idx_addr_clean(11, op_base, op_idx, op_sc, op_disp, loc_map, vmap, fr, data_map, __th_1);
        xa_be_x64_store_to_mem(mty, 11, 0, op_val, None, loc_map, vmap, fr, data_map, __th_2)
    } else if ((vg >= 0) &&
        (!(vg == 11)) &&
        al_truthy(&(sib_both)) &&
        (!disp_val.is_none()) &&
        al_truthy(&(xa_be_x64_lea_scale_p(sc_val))) &&
        ((mty == "i64") || (mty == "val") || (mty == "ptr") || (mty == "i32") || (mty == "i16"))) {
        xa_be_x64_store_to_mem(mty, 11, disp_val, op_val, None, loc_map, vmap, fr, data_map, xa_be_x64_emit_lea_scaled(bg, ig, sc_val, st))
    } else {
        let areg = xa_be_x64_pick_gpr_temp((if (vg >= 0) { vec![vg] } else { None }));
        let tmp0 = xa_be_x64_fr_tmp0(fr);
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![3, 5, tmp0, areg], __th_1);
        let __th_3 = xa_be_x64_emit_idx_addr_clean(areg, op_base, op_idx, op_sc, op_disp, loc_map, vmap, fr, data_map, __th_2);
        let __th_4 = xa_be_x64_store_to_mem(mty, areg, 0, op_val, None, loc_map, vmap, fr, data_map, __th_3);
        xa_be_x64_emit(vec![2, areg, 5, tmp0], __th_4)
    }
}

/// Lower l.store.wb: store the value, fast-skip fixnums/nil and nursery-only writes with no
/// active arena, and call rt_rem_slot only for old-gen or arena-active heap pointer writes.
pub fn xa_be_x64_emit_store_wb(args: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
    let rem = (if al_truthy(&(has_ty)) { tail(args) } else { args });
    let op_base = nth(0, rem);
    let op_off = nth(1, rem);
    let op_val = nth(2, rem);
    let v_var_p = al_eq(xa_air_v_op_tag(op_val), sym("var"));
    let vg = if al_truthy(&(v_var_p)) {
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_val), loc_map, vmap, fr))
    } else {
        -1
    };
    let tmp0 = xa_be_x64_fr_tmp0(fr);
    let lskip_r = xa_be_x64_new_lbl(".Lwbs_", st);
    let lskip = head(lskip_r);
    let lcall_r = xa_be_x64_new_lbl(".Lwbc_", tail(lskip_r));
    let lcall = head(lcall_r);
    let st0 = tail(lcall_r);
    let st1 = if (vg == 7) {
        {
            let __th_1 = st0;
            let __th_2 = xa_be_x64_emit(vec![3, 5, tmp0, 7], __th_1);
            let __th_3 = xa_be_x64_emit_addr_add(7, op_base, op_off, loc_map, vmap, fr, data_map, __th_2);
            xa_be_x64_emit(vec![2, 6, 5, tmp0], __th_3)
        }
    } else {
        {
            let __th_1 = st0;
            let __th_2 = xa_be_x64_emit_addr_add(7, op_base, op_off, loc_map, vmap, fr, data_map, __th_1);
            xa_be_x64_load_op_gpr(op_val, 6, loc_map, vmap, fr, None, data_map, __th_2)
        }
    };
    let __th_1 = st1;
    let __th_2 = xa_be_x64_emit(vec![3, 7, 0, 6], __th_1);
    let __th_3 = xa_be_x64_emit(vec![1, 0, 6], __th_2);
    let __th_4 = xa_be_x64_emit(vec![31, 0, 7], __th_3);
    let __th_5 = xa_be_x64_emit(vec![5, "e", lskip], __th_4);
    let __th_6 = xa_be_x64_emit(vec![10, 0, 7], __th_5);
    let __th_7 = xa_be_x64_emit(vec![5, "e", lskip], __th_6);
    let __th_8 = xa_be_x64_emit(vec![70, 10, 16], __th_7);
    let __th_9 = xa_be_x64_emit(vec![1, 11, 7], __th_8);
    let __th_10 = xa_be_x64_emit(vec![24, 11, 10], __th_9);
    let __th_11 = xa_be_x64_emit(vec![70, 10, 32], __th_10);
    let __th_12 = xa_be_x64_emit(vec![22, 11, 10], __th_11);
    let __th_13 = xa_be_x64_emit(vec![5, "ae", lcall], __th_12);
    let __th_14 = xa_be_x64_emit(vec![70, 10, 65496], __th_13);
    let __th_15 = xa_be_x64_emit(vec![28, 10, 10], __th_14);
    let __th_16 = xa_be_x64_emit(vec![5, "ne", lcall], __th_15);
    let __th_17 = xa_be_x64_emit(vec![0, lskip], __th_16);
    let __th_18 = xa_be_x64_emit_cold(vec![0, lcall], __th_17);
    let __th_19 = xa_be_x64_emit_cold(vec![9, "rt_rem_slot"], __th_18);
    xa_be_x64_emit_cold(vec![7, lskip], __th_19)
}

/// Indexes the RA cold-safepoint save plan by linear instruction position.
pub fn xa_be_x64_save_plan_map(plan: Val, m: Val) -> Val {
    if plan.is_none() {
        m
    } else {
        xa_be_x64_save_plan_map(tail(plan), map_put(m, head(head(plan)), tail(head(plan))))
    }
}

/// Save pairs `((reg save-loc rk) ...)` the RA planned for the cold safepoint at linear position `ipos`, or nil.
pub fn xa_be_x64_csp_saves(ctx: Val, ipos: Val) -> Val {
    if (ctx.len() > 11) {
        (al_at(ctx, 11)).get(ipos)
    } else {
        None
    }
}

/// Highest raw save slot index in the pairs of one save-plan position, at least `mx`.
pub fn xa_be_x64_pairs_max_raw(pairs: Val, mx: Val) -> Val {
    if pairs.is_none() {
        mx
    } else if al_truthy(&(xa_air_ra_raw_slot_p(nth(1, head(pairs))))) {
        xa_be_x64_pairs_max_raw(tail(pairs), xa_be_x64_max2(mx, nth(1, nth(1, head(pairs)))))
    } else {
        xa_be_x64_pairs_max_raw(tail(pairs), mx)
    }
}

/// Highest raw save slot index of a cold-safepoint save plan, at least `mx` (the frame must lay those slots out).
pub fn xa_be_x64_plan_max_raw(plan: Val, mx: Val) -> Val {
    if plan.is_none() {
        mx
    } else {
        xa_be_x64_plan_max_raw(tail(plan), xa_be_x64_pairs_max_raw(tail(head(plan)), mx))
    }
}

/// Emit, on the cold path before the slow call's argument setup, the stores of every register a cold safepoint must
/// preserve into its save slot (GPRs by mov, FP values by movsd).
pub fn xa_be_x64_emit_csp_saves_cold(saves: Val, fr: Val, st: Val) -> Val {
    xa_be_x64_emit_csp_saves_in(true, saves, fr, st)
}

/// Emit, on the cold path right after the slow call, the reloads of the saved registers; each GC save slot is then
/// reset to nil so no stale root outlives the call.
pub fn xa_be_x64_emit_csp_restores_cold(saves: Val, fr: Val, st: Val) -> Val {
    xa_be_x64_emit_csp_restores_in(true, saves, fr, st)
}

/// Emit `ins` onto the out-of-line cold stream when `cold-p`, else inline.
pub fn xa_be_x64_emit_in(cold_p: Val, ins: Val, st: Val) -> Val {
    if al_truthy(&(cold_p)) {
        xa_be_x64_emit_cold(ins, st)
    } else {
        xa_be_x64_emit(ins, st)
    }
}

/// Emit the save-slot stores of a cold safepoint's live caller-saved registers (GPRs by mov, FP values by movsd), on
/// the cold stream when `cold-p` (an `l.alloc` slow path) or inline (a call that is itself in a cold block).
pub fn xa_be_x64_emit_csp_saves_in(cold_p: Val, saves: Val, fr: Val, st: Val) -> Val {
    if saves.is_none() {
        st
    } else {
        let sv = head(saves);
        let rx = xa_be_x64_resolve_loc(nth(0, sv), fr);
        let sx = xa_be_x64_resolve_loc(nth(1, sv), fr);
        xa_be_x64_emit_csp_saves_in(cold_p, tail(saves), fr, xa_be_x64_emit_in(cold_p, if al_eq(head(rx), sym("xmm")) {
            vec![96, 5, tail(sx), tail(rx)]
        } else {
            vec![3, 5, tail(sx), tail(rx)]
        }, st))
    }
}

/// Emit the reloads of a cold safepoint's saved registers after its call, resetting each GC save slot to nil so no
/// stale root outlives the call; cold stream or inline as in `xa-be-x64-emit-csp-saves-in`.
pub fn xa_be_x64_emit_csp_restores_in(cold_p: Val, saves: Val, fr: Val, st: Val) -> Val {
    if saves.is_none() {
        st
    } else {
        let sv = head(saves);
        let rx = xa_be_x64_resolve_loc(nth(0, sv), fr);
        let sx = xa_be_x64_resolve_loc(nth(1, sv), fr);
        let st1 = xa_be_x64_emit_in(cold_p, if al_eq(head(rx), sym("xmm")) {
            vec![95, tail(rx), 5, tail(sx)]
        } else {
            vec![2, tail(rx), 5, tail(sx)]
        }, st);
        xa_be_x64_emit_csp_restores_in(cold_p, tail(saves), fr, if al_truthy(&(xa_air_ra_gc_slot_p(nth(1, sv)))) {
            xa_be_x64_emit_in(cold_p, vec![142, 5, tail(sx), 7], st1)
        } else {
            st1
        })
    }
}

/// Lower a `c` op (`call*`). A call in a cold block is a cold safepoint: the caller-saved registers live across it
/// (the RA save plan at `ipos`) are stored before its argument setup and reloaded after its results are received.
pub fn xa_be_x64_lower_inst_op_c(ins: Val, ipos: Val, air_fn: Val, ctx: Val, st: Val, opstr: Val, c0: Val, c2: Val, args: Val, dsts: Val, data_map: Val, loc_map: Val, vmap: Val, fr: Val, valtbl: Val, has_d0: Val, d0: Val, d0_ty: Val, d0_xloc: Val) -> Val {
    let saves = xa_be_x64_csp_saves(ctx, ipos);
    let st0 = xa_be_x64_emit_csp_saves_in(None, saves, fr, st);
    xa_be_x64_emit_csp_restores_in(None, saves, fr, if (((opstr == "call") || (opstr == "call.u")) && (!xa_air_int_abi_attr(ins).is_none())) {
        xa_be_x64_lower_abi_call(ins, ctx, st0, args, dsts, data_map, loc_map, vmap, fr, valtbl)
    } else {
        xa_be_x64_lower_call_op(ins, ctx, st0, opstr, args, dsts, data_map, loc_map, vmap, fr, valtbl)
    })
}

/// Store a newly allocated object's 64-bit header word at `[r-dst + 0]`, using an immediate store when it fits in i32.
pub fn xa_be_x64_emit_alloc_hdr(r_dst: Val, hdr: Val, st: Val) -> Val {
    if al_truthy(&(xa_be_x64_i32_fits(hdr))) {
        xa_be_x64_emit(vec![142, r_dst, 0, hdr], st)
    } else {
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![4, 11, hdr], __th_1);
        xa_be_x64_emit(vec![3, r_dst, 0, 11], __th_2)
    }
}

/// Emit fast bump-pointer allocation (r12/r13) for constant 8B-aligned sizes, supporting
/// batched nursery checks (alloc-batch-total / alloc-batch-member) and cold rt_alloc fallback.
pub fn xa_be_x64_emit_alloc_const_fast(dst_xloc: Val, n: Val, ntot: Val, hdr: Val, batch_member_p: Val, saves: Val, fr: Val, st: Val) -> Val {
    let dg = xa_be_x64_op_gpr_id(dst_xloc);
    let r_dst = (if (dg >= 0) { dg } else { 0 });
    if al_truthy(&(batch_member_p)) {
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![1, r_dst, 12], __th_1);
        let __th_3 = xa_be_x64_emit(vec![11, 12, n], __th_2);
        let __th_4 = xa_be_x64_emit_alloc_hdr(r_dst, hdr, __th_3);
        xa_be_x64_store_gpr(dst_xloc, r_dst, __th_4)
    } else {
        let lslow_r = xa_be_x64_new_lbl(".Lalslow_", st);
        let lslow = head(lslow_r);
        let ldone_r = xa_be_x64_new_lbl(".Laldon_", tail(lslow_r));
        let ldone = head(ldone_r);
        let st0 = tail(ldone_r);
        let st1 = {
            let __th_1 = st0;
            let __th_2 = xa_be_x64_emit(vec![14, 11, 12, ntot], __th_1);
            let __th_3 = xa_be_x64_emit(vec![22, 11, 13], __th_2);
            let __th_4 = xa_be_x64_emit(vec![5, "a", lslow], __th_3);
            let __th_5 = xa_be_x64_emit(vec![1, r_dst, 12], __th_4);
            xa_be_x64_emit((if (ntot == n) { vec![1, 12, 11] } else { vec![11, 12, n] }), __th_5)
        };
        let st2 = {
            let __th_1 = st1;
            let __th_2 = xa_be_x64_emit_cold(vec![0, lslow], __th_1);
            let __th_3 = xa_be_x64_emit_csp_saves_cold(saves, fr, __th_2);
            let __th_4 = xa_be_x64_emit_cold(vec![4, 7, ntot], __th_3);
            let __th_5 = xa_be_x64_emit_cold(vec![9, "rt_alloc"], __th_4);
            xa_be_x64_emit_csp_restores_cold(saves, fr, __th_5)
        };
        let st3 = (if (ntot > n) { xa_be_x64_emit_cold(vec![14, 12, 0, n], st2) } else { st2 });
        let st4 = (if (r_dst == 0) { st3 } else { xa_be_x64_emit_cold(vec![1, r_dst, 0], st3) });
        let st5 = {
            let __th_1 = st4;
            let __th_2 = xa_be_x64_emit_cold(vec![7, ldone], __th_1);
            let __th_3 = xa_be_x64_emit(vec![0, ldone], __th_2);
            xa_be_x64_emit_alloc_hdr(r_dst, hdr, __th_3)
        };
        xa_be_x64_store_gpr(dst_xloc, r_dst, st5)
    }
}

/// Lower l.alloc and l.alloc.fill: fast const bump path or dynamic size validation/alignment,
/// cold rt_alloc slow path, fill loop, and conditional old-gen/arena write-barrier recording.
pub fn xa_be_x64_emit_alloc(dst_xloc: Val, args: Val, attrs: Val, fill_p: Val, valtbl: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, saves: Val, st: Val) -> Val {
    let op_sz = nth(0, args);
    let op_hdr = nth(1, args);
    let sz_imm_p = if al_eq(xa_air_v_op_tag(op_sz), sym("imm-i")) {
        xa_be_x64_i32_fits(xa_air_v_op_arg1(op_sz))
    } else {
        None
    };
    let imm_raw_sz = (if al_truthy(&(sz_imm_p)) { xa_air_v_op_arg1(op_sz) } else { 0 });
    let imm_oob = (if al_truthy(&(sz_imm_p)) { ((imm_raw_sz < 0) || (imm_raw_sz > 536870912)) } else { None });
    let imm_eff_sz = if (al_truthy(&(sz_imm_p)) && (!al_truthy(&(imm_oob)))) {
        {
            let a = xa_be_x64_align_up(imm_raw_sz, 8);
            if (a < 8) {
                8
            } else {
                a
            }
        }
    } else {
        0
    };
    let const_fast_p = if (!al_truthy(&(fill_p))) {
        if al_truthy(&(sz_imm_p)) {
            (
                (!al_truthy(&(imm_oob))) &&
                (
                    (imm_raw_sz > 0) &&
                    ((al_mod(imm_raw_sz, 8) == 0) && al_eq(xa_air_v_op_tag(op_hdr), sym("imm-i")))
                )
            )
        } else {
            None
        }
    } else {
        None
    };
    if al_truthy(&(const_fast_p)) {
        let batch_member_p = xa_be_x64_attr_flag_p(attrs, "alloc-batch-member");
        let bt_h = xa_air_v_get_attr(attrs, "alloc-batch-total");
        let ntot = if ((!bt_h.is_none()) &&
                numberp(tail(bt_h)) &&
                (tail(bt_h) >= imm_eff_sz) &&
                (tail(bt_h) <= 32768)) {
            tail(bt_h)
        } else {
            imm_eff_sz
        };
        xa_be_x64_emit_alloc_const_fast(dst_xloc, imm_eff_sz, ntot, xa_air_v_op_arg1(op_hdr), batch_member_p, saves, fr, st)
    } else {
        let op_fill = (if al_truthy(&(fill_p)) { nth(2, args) } else { None });
        let val_fill_p = if al_truthy(&(fill_p)) {
            {
                let ft = xa_air_v_op_tag(op_fill);
                if al_eq(ft, sym("var")) {
                    let fty = xa_air_v_op_type(op_fill, valtbl);
                    (fty.is_none() || (fty.to_string() == "val"))
                } else {
                    (
                        al_eq(ft, sym("imm-nil")) ||
                        (
                            al_eq(ft, sym("imm-t")) ||
                            (
                                al_eq(ft, sym("imm-sym")) ||
                                (al_eq(ft, sym("imm-str")) || (al_eq(ft, sym("imm-data")) || al_eq(ft, sym("imm-quote"))))
                            )
                        )
                    )
                }
            }
        } else {
            None
        };
        let lslow_r = xa_be_x64_new_lbl(".Lalslow_", st);
        let lslow = head(lslow_r);
        let ldone_r = xa_be_x64_new_lbl(".Laldon_", tail(lslow_r));
        let ldone = head(ldone_r);
        let st0 = tail(ldone_r);
        let tmp0 = xa_be_x64_fr_tmp0(fr);
        let tmp1 = xa_be_x64_fr_tmp1(fr);
        let tmp2 = xa_be_x64_fr_tmp2(fr);
        let tmp3 = xa_be_x64_fr_tmp3(fr);
        let fill_stage_off = xa_be_x64_stage_slot_off(fr, 0);
        let fill_slot = (if al_truthy(&(val_fill_p)) { fill_stage_off } else { tmp2 });
        let st1 = {
            let __th_1 = st0;
            let __th_2 = xa_be_x64_load_op_gpr(op_sz, 11, loc_map, vmap, fr, None, data_map, __th_1);
            let __th_3 = xa_be_x64_emit(vec![3, 5, tmp0, 11], __th_2);
            let __th_4 = xa_be_x64_load_op_gpr(op_hdr, 11, loc_map, vmap, fr, None, data_map, __th_3);
            xa_be_x64_emit(vec![3, 5, tmp1, 11], __th_4)
        };
        let st2a = if al_truthy(&(fill_p)) {
            {
                let __th_1 = st1;
                let __th_2 = xa_be_x64_load_op_gpr(op_fill, 11, loc_map, vmap, fr, val_fill_p, data_map, __th_1);
                xa_be_x64_emit(vec![3, 5, fill_slot, 11], __th_2)
            }
        } else {
            st1
        };
        let st2 = {
            let __th_1 = st2a;
            let __th_2 = xa_be_x64_emit(vec![2, 0, 5, tmp0], __th_1);
            xa_be_x64_emit(vec![2, 1, 5, tmp1], __th_2)
        };
        let st3 = (if al_truthy(&(imm_oob)) { xa_be_x64_emit(vec![7, lslow], st2) } else { (if al_truthy(&(sz_imm_p)) { {
            let __th_1 = st2;
            let __th_2 = xa_be_x64_emit(vec![4, 11, imm_eff_sz], __th_1);
            let __th_3 = xa_be_x64_emit(vec![3, 5, tmp0, 11], __th_2);
            xa_be_x64_emit(vec![14, 11, 12, imm_eff_sz], __th_3)
        } } else { {
            let lnz_r = xa_be_x64_new_lbl(".Laln0_", st2);
            let lnz = head(lnz_r);
            let __th_1 = tail(lnz_r);
            let __th_2 = xa_be_x64_emit(vec![10, 0, 536870912], __th_1);
            let __th_3 = xa_be_x64_emit(vec![5, "a", lslow], __th_2);
            let __th_4 = xa_be_x64_emit(vec![10, 0, 0], __th_3);
            let __th_5 = xa_be_x64_emit(vec![5, "g", lnz], __th_4);
            let __th_6 = xa_be_x64_emit(vec![4, 0, 8], __th_5);
            let __th_7 = xa_be_x64_emit(vec![0, lnz], __th_6);
            let __th_8 = xa_be_x64_emit(vec![11, 0, 7], __th_7);
            let __th_9 = xa_be_x64_emit(vec![31, 0, -8], __th_8);
            let __th_10 = xa_be_x64_emit(vec![3, 5, tmp0, 0], __th_9);
            let __th_11 = xa_be_x64_emit(vec![1, 11, 12], __th_10);
            xa_be_x64_emit(vec![23, 11, 0], __th_11)
        } }) });
        let st4 = if al_truthy(&(imm_oob)) {
            st3
        } else {
            {
                let __th_1 = st3;
                let __th_2 = xa_be_x64_emit(vec![22, 11, 13], __th_1);
                let __th_3 = xa_be_x64_emit(vec![5, "a", lslow], __th_2);
                let __th_4 = xa_be_x64_emit(vec![1, 0, 12], __th_3);
                let __th_5 = xa_be_x64_emit(vec![1, 12, 11], __th_4);
                xa_be_x64_emit(vec![3, 0, 0, 1], __th_5)
            }
        };
        let st5 = {
            let __th_1 = st4;
            let __th_2 = xa_be_x64_emit_cold(vec![0, lslow], __th_1);
            let __th_3 = xa_be_x64_emit_csp_saves_cold(saves, fr, __th_2);
            let __th_4 = xa_be_x64_emit_cold(vec![2, 7, 5, tmp0], __th_3);
            let __th_5 = xa_be_x64_emit_cold(vec![9, "rt_alloc"], __th_4);
            let __th_6 = xa_be_x64_emit_csp_restores_cold(saves, fr, __th_5);
            let __th_7 = xa_be_x64_emit_cold(vec![2, 1, 5, tmp1], __th_6);
            let __th_8 = xa_be_x64_emit_cold(vec![3, 0, 0, 1], __th_7);
            xa_be_x64_emit_cold(vec![7, ldone], __th_8)
        };
        let st6 = xa_be_x64_emit(vec![0, ldone], st5);
        if (!al_truthy(&(fill_p))) {
            xa_be_x64_store_gpr(dst_xloc, 0, st6)
        } else {
            xa_be_x64_emit_alloc_fill_post(dst_xloc, op_hdr, val_fill_p, tmp0, tmp1, tmp2, tmp3, fill_slot, fill_stage_off, st6)
        }
    }
}

/// Fill the freshly-bumped object's body [rax+8 .. rax+size-8] from `fill-slot`, then (when fill is a heap val)
/// emit an rt_rem_slot write-barrier loop so an old-gen or arena-rooted allocation remains sound.
pub fn xa_be_x64_emit_alloc_fill_post(dst_xloc: Val, op_hdr: Val, val_fill_p: Val, tmp0: Val, tmp1: Val, tmp2: Val, tmp3: Val, fill_slot: Val, fill_stage_off: Val, st6: Val) -> Val {
    let lloop_r = xa_be_x64_new_lbl(".Lalfill_", st6);
    let lloop = head(lloop_r);
    let lfend_r = xa_be_x64_new_lbl(".Lalfdn_", tail(lloop_r));
    let lfend = head(lfend_r);
    let st7 = {
        let __th_1 = tail(lfend_r);
        let __th_2 = xa_be_x64_emit(vec![2, 1, 5, tmp0], __th_1);
        let __th_3 = xa_be_x64_emit(vec![2, 2, 5, fill_slot], __th_2);
        let __th_4 = xa_be_x64_emit(vec![14, 8, 0, 8], __th_3);
        let __th_5 = xa_be_x64_emit(vec![1, 9, 0], __th_4);
        let __th_6 = xa_be_x64_emit(vec![23, 9, 1], __th_5);
        let __th_7 = xa_be_x64_emit(vec![0, lloop], __th_6);
        let __th_8 = xa_be_x64_emit(vec![22, 8, 9], __th_7);
        let __th_9 = xa_be_x64_emit(vec![5, "ae", lfend], __th_8);
        let __th_10 = xa_be_x64_emit(vec![3, 8, 0, 2], __th_9);
        let __th_11 = xa_be_x64_emit(vec![11, 8, 8], __th_10);
        let __th_12 = xa_be_x64_emit(vec![7, lloop], __th_11);
        xa_be_x64_emit(vec![0, lfend], __th_12)
    };
    if ((!al_truthy(&(val_fill_p))) ||
        (al_eq(xa_air_v_op_tag(op_hdr), sym("imm-i")) &&
            (!(al_truthy(&(xa_air_v_hdr_kind_has_val_p(al_mod(xa_air_v_op_arg1(op_hdr), 256)))))))) {
        xa_be_x64_store_gpr(dst_xloc, 0, st7)
    } else {
        xa_be_x64_emit_alloc_fill_wb(dst_xloc, op_hdr, tmp1, tmp2, tmp3, fill_stage_off, st7)
    }
}

/// When the fill value is a heap val and the allocation is old-gen (rt_alloc_large) or arena-rooted,
/// walk the filled slots emitting rt_rem_slot write barriers to keep remembered sets sound.
pub fn xa_be_x64_emit_alloc_fill_wb(dst_xloc: Val, op_hdr: Val, tmp1: Val, tmp2: Val, tmp3: Val, fill_stage_off: Val, st7: Val) -> Val {
    let lwb_r = xa_be_x64_new_lbl(".Lalwb_", st7);
    let lwb = head(lwb_r);
    let lwbn_r = xa_be_x64_new_lbl(".Lalwbn_", tail(lwb_r));
    let lwbn = head(lwbn_r);
    let lwbdn_r = xa_be_x64_new_lbl(".Lalwbdn_", tail(lwbn_r));
    let lwbdn = head(lwbdn_r);
    let lskip_r = xa_be_x64_new_lbl(".Lalwbsk_", tail(lwbdn_r));
    let lskip = head(lskip_r);
    let wb_start = if (al_eq(xa_air_v_op_tag(op_hdr), sym("imm-i")) && (al_mod(xa_air_v_op_arg1(op_hdr), 256) == 104)) {
        16
    } else {
        8
    };
    let st8 = {
        let __th_1 = tail(lskip_r);
        let __th_2 = xa_be_x64_emit(vec![1, 11, 2], __th_1);
        let __th_3 = xa_be_x64_emit(vec![31, 11, 7], __th_2);
        let __th_4 = xa_be_x64_emit(vec![5, "e", lskip], __th_3);
        let __th_5 = xa_be_x64_emit(vec![10, 11, 7], __th_4);
        let __th_6 = xa_be_x64_emit(vec![5, "e", lskip], __th_5);
        let __th_7 = xa_be_x64_emit(vec![70, 8, 16], __th_6);
        let __th_8 = xa_be_x64_emit(vec![1, 11, 0], __th_7);
        let __th_9 = xa_be_x64_emit(vec![24, 11, 8], __th_8);
        let __th_10 = xa_be_x64_emit(vec![70, 8, 32], __th_9);
        let __th_11 = xa_be_x64_emit(vec![22, 11, 8], __th_10);
        let __th_12 = xa_be_x64_emit(vec![5, "ae", lwb], __th_11);
        let __th_13 = xa_be_x64_emit(vec![70, 11, 65496], __th_12);
        let __th_14 = xa_be_x64_emit(vec![28, 11, 11], __th_13);
        let __th_15 = xa_be_x64_emit(vec![5, "ne", lwb], __th_14);
        let __th_16 = xa_be_x64_emit(vec![7, lskip], __th_15);
        let __th_17 = xa_be_x64_emit(vec![0, lwb], __th_16);
        let __th_18 = xa_be_x64_emit(vec![3, 5, tmp1, 0], __th_17);
        let __th_19 = xa_be_x64_emit(vec![14, 8, 0, wb_start], __th_18);
        let __th_20 = xa_be_x64_emit(vec![3, 5, tmp2, 8], __th_19);
        let __th_21 = xa_be_x64_emit(vec![3, 5, tmp3, 9], __th_20);
        let __th_22 = xa_be_x64_emit(vec![0, lwbn], __th_21);
        let __th_23 = xa_be_x64_emit(vec![2, 8, 5, tmp2], __th_22);
        let __th_24 = xa_be_x64_emit(vec![2, 9, 5, tmp3], __th_23);
        let __th_25 = xa_be_x64_emit(vec![22, 8, 9], __th_24);
        let __th_26 = xa_be_x64_emit(vec![5, "ae", lwbdn], __th_25);
        let __th_27 = xa_be_x64_emit(vec![1, 7, 8], __th_26);
        let __th_28 = xa_be_x64_emit(vec![2, 6, 5, fill_stage_off], __th_27);
        let __th_29 = xa_be_x64_emit(vec![9, "rt_rem_slot"], __th_28);
        let __th_30 = xa_be_x64_emit(vec![2, 8, 5, tmp2], __th_29);
        let __th_31 = xa_be_x64_emit(vec![11, 8, 8], __th_30);
        let __th_32 = xa_be_x64_emit(vec![3, 5, tmp2, 8], __th_31);
        let __th_33 = xa_be_x64_emit(vec![7, lwbn], __th_32);
        let __th_34 = xa_be_x64_emit(vec![0, lwbdn], __th_33);
        let __th_35 = xa_be_x64_emit(vec![2, 0, 5, tmp1], __th_34);
        let __th_36 = xa_be_x64_emit(vec![0, lskip], __th_35);
        let __th_37 = xa_be_x64_emit(vec![4, 11, 7], __th_36);
        xa_be_x64_emit(vec![3, 5, fill_stage_off, 11], __th_37)
    };
    xa_be_x64_store_gpr(dst_xloc, 0, st8)
}

/// Populate a newly allocated closure's captured environment slots via rt_rem_slot write barriers.
pub fn xa_be_x64_emit_fill_clo_env(envs: Val, idx: Val, fr: Val, st: Val) -> Val {
    if envs.is_none() {
        st
    } else {
        let clo_off = xa_be_x64_stage_slot_off(fr, 0);
        let env_off = xa_be_x64_stage_slot_off(fr, al_wrap((idx + 1)));
        let slot_off = al_wrap((36 + al_wrap((8 * idx))));
        xa_be_x64_emit_fill_clo_env(tail(envs), al_wrap((idx + 1)), fr, {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![2, 7, 5, clo_off], __th_1);
            let __th_3 = xa_be_x64_emit(vec![14, 7, 7, slot_off], __th_2);
            let __th_4 = xa_be_x64_emit(vec![2, 6, 5, env_off], __th_3);
            xa_be_x64_emit(vec![9, "rt_rem_slot"], __th_4)
        })
    }
}

/// Store argument operands sequentially into GC-rooted staging slots before a safepoint call.
pub fn xa_be_x64_stage_args_loop(args: Val, idx: Val, base_slot: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    if args.is_none() {
        st
    } else {
        let off = xa_be_x64_gc_slot_off(al_wrap((base_slot + idx)));
        xa_be_x64_stage_args_loop(tail(args), al_wrap((idx + 1)), base_slot, loc_map, vmap, fr, data_map, xa_be_x64_move_op_to_xloc(cons(sym("mem"), off), head(args), loc_map, vmap, fr, None, data_map, st))
    }
}

/// Stage arguments `a0..a{k-1}` in reverse GC-slot order so [argv_ptr + 8*j] is ascending!
pub fn xa_be_x64_stage_argv_loop(args: Val, j: Val, argc: Val, fr: Val, loc_map: Val, vmap: Val, data_map: Val, st: Val) -> Val {
    if args.is_none() {
        st
    } else {
        let off = xa_be_x64_gc_slot_off(al_wrap((xa_be_x64_fr_stage_start(fr) + al_wrap((al_wrap((argc - 1)) - j)))));
        xa_be_x64_stage_argv_loop(tail(args), al_wrap((j + 1)), argc, fr, loc_map, vmap, data_map, xa_be_x64_move_op_to_xloc(cons(sym("mem"), off), head(args), loc_map, vmap, fr, None, data_map, st))
    }
}

/// Overwrite used GC staging slots with tagged nil (7) after a call so dead pointers are not retained.
pub fn xa_be_x64_scrub_stage_slots(cnt: Val, fr: Val, st: Val) -> Val {
    if (cnt <= 0) {
        st
    } else if (cnt == 1) {
        xa_be_x64_emit(vec![142, 5, xa_be_x64_stage_slot_off(fr, 0), 7], st)
    } else {
        let st1 = xa_be_x64_emit(vec![4, 11, 7], st);
        xa_be_x64_scrub_stage_slots_loop(0, cnt, fr, st1)
    }
}

/// Tail-recursive loop storing tagged nil (r11=7) into each staged GC slot.
pub fn xa_be_x64_scrub_stage_slots_loop(idx: Val, cnt: Val, fr: Val, st: Val) -> Val {
    if (idx >= cnt) {
        st
    } else {
        let off = xa_be_x64_stage_slot_off(fr, idx);
        xa_be_x64_scrub_stage_slots_loop(al_wrap((idx + 1)), cnt, fr, xa_be_x64_emit(vec![3, 5, off, 11], st))
    }
}

/// Lower h.clo.new: load static closure pointer (tag 4) when 0 captures, else stage captures,
/// allocate via rt_alloc_clo, fill env slots with write barriers, and scrub staging slots.
pub fn xa_be_x64_emit_clo_new(dst_xloc: Val, args: Val, fn_lbl_map: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let fname = xa_air_v_callee_name(args);
    let envs = tail(args);
    let nenv = xa_list_len(envs);
    if (nenv == 0) {
        let clbl = xa_be_x64_clo_lbl(fname, fn_lbl_map);
        if clbl.is_none() {
            panic!("{}", concat("Unknown builtin closure: ", fname));
        } else {
            let r_d = (if (xa_be_x64_op_gpr_id(dst_xloc) >= 0) { xa_be_x64_op_gpr_id(dst_xloc) } else { 11 });
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![15, r_d, clbl], __th_1);
            let __th_3 = xa_be_x64_emit(vec![11, r_d, 4], __th_2);
            xa_be_x64_store_gpr(dst_xloc, r_d, __th_3)
        }
    } else {
        let flbl = xa_be_x64_fn_lbl(fname, fn_lbl_map);
        let fh = (if fn_lbl_map.is_none() { None } else { fn_lbl_map.get(fname) });
        let arity = (if fh.is_none() { 0 } else { nth(2, fh) });
        let clo_off = xa_be_x64_stage_slot_off(fr, 0);
        let st1 = xa_be_x64_stage_args_loop(envs, 1, xa_be_x64_fr_stage_start(fr), loc_map, vmap, fr, data_map, st);
        let __th_1 = {
            let __th_1 = st1;
            let __th_2 = xa_be_x64_emit(vec![15, 7, flbl], __th_1);
            let __th_3 = xa_be_x64_emit(vec![4, 6, arity], __th_2);
            let __th_4 = xa_be_x64_emit(vec![4, 2, nenv], __th_3);
            let __th_5 = xa_be_x64_emit(vec![4, 1, 7], __th_4);
            let __th_6 = xa_be_x64_emit(vec![9, "rt_alloc_clo"], __th_5);
            xa_be_x64_emit(vec![3, 5, clo_off, 0], __th_6)
        };
        let __th_2 = xa_be_x64_emit_fill_clo_env(envs, 0, fr, __th_1);
        let __th_3 = xa_be_x64_load_gpr(cons(sym("mem"), clo_off), 0, __th_2);
        let __th_4 = xa_be_x64_scrub_stage_slots(al_wrap((1 + nenv)), fr, __th_3);
        xa_be_x64_store_gpr(dst_xloc, 0, __th_4)
    }
}

/// Direct fixed-arg call setup (a0..a5 -> rdi..r9, xmm0..xmm7, overflow -> gs:[512..])
pub fn xa_be_x64_split_call_args(args: Val, gidx: Val, fidx: Val, eidx: Val, vmap: Val, valtbl: Val, loc_map: Val, reg_pairs: Val, imm_regs: Val, extras: Val) -> Val {
    if args.is_none() {
        if (eidx > 1024) {
            panic!("{}", concat("x64 call extra-args overflow: max 1024 qwords, got ", eidx.to_string()));
        } else {
            vec![reverse(reg_pairs), reverse(imm_regs), reverse(extras), eidx]
        }
    } else {
        let op = head(args);
        let tag = xa_air_v_op_tag(op);
        let oty = xa_air_v_op_type(op, valtbl);
        let rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep((if oty.is_none() { "val" } else { oty })));
        let fp_or_simd = (al_eq(rk, sym("fp")) || al_eq(rk, sym("simd")));
        let simd_p = al_eq(rk, sym("simd"));
        let targs = vec!["rdi", "rsi", "rdx", "rcx", "r8", "r9"];
        let tfp = vec!["xmm0", "xmm1", "xmm2", "xmm3", "xmm4", "xmm5", "xmm6", "xmm7"];
        if al_truthy(&(fp_or_simd)) {
            if al_truthy(&(xa_air_int_fp_arg_reg_p(None, fidx))) {
                let dst_reg = nth(fidx, tfp);
                if al_eq(tag, sym("var")) {
                    let loc0 = loc_map.get(xa_air_ra_vmap_get(vmap, xa_air_v_op_arg1(op)));
                    let loc = if (al_truthy(&(simd_p)) && al_truthy(&(xa_air_ra_raw_slot_p(loc0)))) {
                        vec![sym("simd-slot"), nth(1, loc0)]
                    } else {
                        loc0
                    };
                    xa_be_x64_split_call_args(tail(args), gidx, al_wrap((fidx + 1)), eidx, vmap, valtbl, loc_map, cons(cons(dst_reg, loc), reg_pairs), imm_regs, extras)
                } else {
                    xa_be_x64_split_call_args(tail(args), gidx, al_wrap((fidx + 1)), eidx, vmap, valtbl, loc_map, reg_pairs, cons(cons(dst_reg, op), imm_regs), extras)
                }
            } else if (!(al_truthy(&(xa_be_x64_extra_arg_slot_ok_p(eidx, rk))))) {
                panic!("{}", concat("x64 call extra-args overflow at slot ", eidx.to_string()));
            } else {
                xa_be_x64_split_call_args(tail(args), gidx, al_wrap((fidx + 1)), al_wrap((eidx + (if al_truthy(&(simd_p)) { 2 } else { 1 }))), vmap, valtbl, loc_map, reg_pairs, imm_regs, cons(vec![eidx, rk, op], extras))
            }
        } else if (gidx < 6) {
            let dst_reg = nth(gidx, targs);
            if al_eq(tag, sym("var")) {
                let loc = loc_map.get(xa_air_ra_vmap_get(vmap, xa_air_v_op_arg1(op)));
                xa_be_x64_split_call_args(tail(args), al_wrap((gidx + 1)), fidx, eidx, vmap, valtbl, loc_map, cons(cons(dst_reg, loc), reg_pairs), imm_regs, extras)
            } else {
                xa_be_x64_split_call_args(tail(args), al_wrap((gidx + 1)), fidx, eidx, vmap, valtbl, loc_map, reg_pairs, cons(cons(dst_reg, op), imm_regs), extras)
            }
        } else {
            if (!(al_truthy(&(xa_be_x64_extra_arg_slot_ok_p(eidx, sym("gpr")))))) {
                panic!("{}", concat("x64 call extra-args overflow at slot ", eidx.to_string()));
            } else {
                xa_be_x64_split_call_args(tail(args), al_wrap((gidx + 1)), fidx, al_wrap((eidx + 1)), vmap, valtbl, loc_map, reg_pairs, imm_regs, cons(vec![eidx, sym("gpr"), op], extras))
            }
        }
    }
}

/// Spill >6 GPR / >8 XMM call arguments into gs:[512..] and publish the qword count in gs:[200].
pub fn xa_be_x64_store_extra_call_args(extras: Val, n_qwords: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    if extras.is_none() {
        st
    } else {
        let __th_1 = st;
        let __th_2 = xa_be_x64_store_extra_call_args_loop(extras, 0, 0, loc_map, vmap, fr, data_map, __th_1);
        xa_be_x64_emit(vec![150, 200, n_qwords], __th_2)
    }
}

/// Store each overflow call argument into its gs:[512 + 8*idx] slot without clobbering saved t0.
pub fn xa_be_x64_store_extra_call_args_loop(extras: Val, t0: Val, tmp0: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    if extras.is_none() {
        st
    } else {
        let it = head(extras);
        let eidx = nth(0, it);
        let rk = nth(1, it);
        let _chk = if al_truthy(&(xa_be_x64_extra_arg_slot_ok_p(eidx, rk))) {
            None
        } else {
            panic!("{}", concat("x64 call extra-args overflow at slot ", eidx.to_string()))
        };
        let op = nth(2, it);
        let off = al_wrap((512 + al_wrap((8 * eidx))));
        let st1 = (if al_eq(rk, sym("simd")) { {
            let tx = xa_be_x64_pick_xmm_temp(None);
            let tmp1 = xa_be_x64_fr_tmp1(fr);
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![98, 5, tmp1, tx], __th_1);
            let __th_3 = xa_be_x64_load_op_xmm(op, tx, loc_map, vmap, fr, data_map, __th_2);
            let __th_4 = xa_be_x64_emit(vec![70, 11, 0], __th_3);
            let __th_5 = xa_be_x64_emit(vec![98, 11, off, tx], __th_4);
            xa_be_x64_emit(vec![97, tx, 5, tmp1], __th_5)
        } } else { (if al_eq(rk, sym("fp")) { {
            let v_var_p = al_eq(xa_air_v_op_tag(op), sym("var"));
            let vxloc = if al_truthy(&(v_var_p)) {
                xa_be_x64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr)
            } else {
                None
            };
            let vx = (if al_truthy(&(v_var_p)) { xa_be_x64_op_xmm_id(vxloc) } else { -1 });
            if (vx >= 0) {
                let __th_1 = st;
                let __th_2 = xa_be_x64_emit(vec![80, 11, vx], __th_1);
                xa_be_x64_emit(vec![71, off, 11], __th_2)
            } else {
                let __th_1 = st;
                let __th_2 = xa_be_x64_load_op_gpr(op, 11, loc_map, vmap, fr, None, data_map, __th_1);
                xa_be_x64_emit(vec![71, off, 11], __th_2)
            }
        } } else { {
            let v_var_p = al_eq(xa_air_v_op_tag(op), sym("var"));
            let vg = if al_truthy(&(v_var_p)) {
                xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr))
            } else {
                -1
            };
            if (vg >= 0) {
                xa_be_x64_emit(vec![71, off, vg], st)
            } else {
                let imm32 = xa_be_x64_const_i32_if_ok(op, None, data_map);
                if (!imm32.is_none()) {
                    xa_be_x64_emit(vec![150, off, imm32], st)
                } else {
                    let __th_1 = st;
                    let __th_2 = xa_be_x64_load_op_gpr(op, 11, loc_map, vmap, fr, None, data_map, __th_1);
                    xa_be_x64_emit(vec![71, off, 11], __th_2)
                }
            }
        } }) });
        xa_be_x64_store_extra_call_args_loop(tail(extras), t0, tmp0, loc_map, vmap, fr, data_map, st1)
    }
}

/// Materialize immediate GPR and XMM call arguments after register-to-register parcopies complete.
pub fn xa_be_x64_load_imm_call_args(imm_regs: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    if imm_regs.is_none() {
        st
    } else {
        let it = head(imm_regs);
        let rname = head(it);
        let op = tail(it);
        let gid = xa_be_x64_gpr_id(rname);
        if (gid >= 0) {
            xa_be_x64_load_imm_call_args(tail(imm_regs), loc_map, vmap, fr, data_map, xa_be_x64_load_const_reg(op, gid, None, data_map, st))
        } else {
            let xid = xa_be_x64_xmm_id(rname);
            xa_be_x64_load_imm_call_args(tail(imm_regs), loc_map, vmap, fr, data_map, xa_be_x64_load_op_xmm(op, xid, loc_map, vmap, fr, data_map, st))
        }
    }
}

/// Set up all arguments for a fixed-arity direct call: overflow args to gs:[512..],
/// cycle-free register parcopy into rdi..r9 / xmm0..xmm7, then immediate loads.
pub fn xa_be_x64_emit_fixed_args_setup(args: Val, extra_pairs: Val, valtbl: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let sp = xa_be_x64_split_call_args(args, 0, 0, 0, vmap, valtbl, loc_map, None, None, None);
    let reg_pairs = xa_append_fast(nth(0, sp), extra_pairs);
    let imm_regs = nth(1, sp);
    let extras = nth(2, sp);
    let n_qwords = nth(3, sp);
    let st1 = xa_be_x64_store_extra_call_args(extras, n_qwords, loc_map, vmap, fr, data_map, st);
    let movs = (if reg_pairs.is_none() { None } else { xa_be_x64_resolve_parcopy_fr(reg_pairs, fr) });
    if (pairp(movs) && al_eq(head(movs), sym("err"))) {
        panic!("{}", concat("Call parcopy error: ", nth(1, movs)));
    } else {
        let __th_1 = st1;
        let __th_2 = xa_be_x64_emit_parcopy_movs(movs, fr, __th_1);
        xa_be_x64_load_imm_call_args(imm_regs, loc_map, vmap, fr, data_map, __th_2)
    }
}

/// Receive 1 or multiple return values into dsts
/// Map multi-value return index 0..3 to its x86-64 return GPR (rax, rdx, rcx, r8).
pub fn xa_be_x64_mv_reg_for_idx(i: Val) -> Val {
    match i {
        0 => {
            "rax"
        }
        1 => {
            "rdx"
        }
        2 => {
            "rcx"
        }
        3 => {
            "r8"
        }
        _ => {
            None
        }
    }
}

/// Fill live excess multi-value destination slots with tagged nil when a callee returned a single value.
pub fn xa_be_x64_emit_recv_fill_nil_xlocs(xlocs: Val, lives: Val, st: Val) -> Val {
    if (xlocs.is_none() || lives.is_none()) {
        st
    } else {
        xa_be_x64_emit_recv_fill_nil_xlocs(tail(xlocs), tail(lives), if al_truthy(&(head(lives))) {
            xa_be_x64_store_const_xloc(head(xlocs), vec![sym("imm-nil")], None, None, st)
        } else {
            st
        })
    }
}

/// Build parallel-copy pairs moving secondary return values (rdx, rcx, r8) into live destinations.
pub fn xa_be_x64_mv_build_parcopy_123(raw_locs: Val, lives: Val, idx: Val, acc: Val) -> Val {
    if (raw_locs.is_none() || lives.is_none() || (idx >= 4)) {
        reverse(acc)
    } else if al_truthy(&(head(lives))) {
        xa_be_x64_mv_build_parcopy_123(tail(raw_locs), tail(lives), al_wrap((idx + 1)), cons(cons(head(raw_locs), xa_be_x64_mv_reg_for_idx(idx)), acc))
    } else {
        xa_be_x64_mv_build_parcopy_123(tail(raw_locs), tail(lives), al_wrap((idx + 1)), acc)
    }
}

/// Bounds-check multi-value return index >=4 against the 4-qword thread-context mv-roots area (TC 232..263).
pub fn xa_be_x64_mv_off_ok_p(idx: Val) -> Val {
    (al_wrap((232 + al_wrap((8 * al_wrap((idx - 4)))))) < 264)
}

/// Verify FP/SIMD return count fits within the 8 XMM return registers (xmm0..xmm7).
pub fn xa_be_x64_fp_ret_count_ok_p(n: Val) -> Val {
    (n <= 8)
}

/// Receive multi-value return slots 4..7 from gs:[232..256], clamping missing values to nil via mv-count.
pub fn xa_be_x64_emit_recv_mv_extra_4plus(xlocs: Val, lives: Val, idx: Val, fr: Val, st: Val) -> Val {
    if (xlocs.is_none() || lives.is_none()) {
        st
    } else if (!al_truthy(&(xa_be_x64_mv_off_ok_p(idx)))) {
        panic!("{}", concat("x64 MV recv overflow: mv-roots max 4 qwords (TC 232..263), got idx ", idx.to_string()));
    } else if (!al_truthy(&(head(lives)))) {
        xa_be_x64_emit_recv_mv_extra_4plus(tail(xlocs), tail(lives), al_wrap((idx + 1)), fr, st)
    } else {
        let xloc = head(xlocs);
        let tmp1 = xa_be_x64_fr_tmp1(fr);
        let gs_off = al_wrap((232 + al_wrap((8 * al_wrap((idx - 4))))));
        let lnil_r = xa_be_x64_new_lbl(".Lmv4n_", st);
        let lnil = head(lnil_r);
        let ldone_r = xa_be_x64_new_lbl(".Lmv4d_", tail(lnil_r));
        let ldone = head(ldone_r);
        let st1 = {
            let __th_1 = tail(ldone_r);
            let __th_2 = xa_be_x64_emit(vec![2, 11, 5, tmp1], __th_1);
            let __th_3 = xa_be_x64_emit(vec![10, 11, idx], __th_2);
            xa_be_x64_emit(vec![5, "le", lnil], __th_3)
        };
        let st2 = if al_eq(head(xloc), sym("gpr")) {
            xa_be_x64_emit(vec![70, tail(xloc), gs_off], st1)
        } else {
            {
                let __th_1 = st1;
                let __th_2 = xa_be_x64_emit(vec![70, 11, gs_off], __th_1);
                xa_be_x64_store_gpr(xloc, 11, __th_2)
            }
        };
        let st3 = {
            let __th_1 = st2;
            let __th_2 = xa_be_x64_emit(vec![7, ldone], __th_1);
            let __th_3 = xa_be_x64_emit(vec![0, lnil], __th_2);
            let __th_4 = xa_be_x64_store_const_xloc(xloc, vec![sym("imm-nil")], None, None, __th_3);
            xa_be_x64_emit(vec![0, ldone], __th_4)
        };
        xa_be_x64_emit_recv_mv_extra_4plus(tail(xlocs), tail(lives), al_wrap((idx + 1)), fr, st3)
    }
}

/// Advance past the first n elements of a list (used to slice return destinations 4+).
pub fn xa_be_x64_drop_first_n(xs: Val, n: Val) -> Val {
    if (xs.is_none() || (n <= 0)) {
        xs
    } else {
        xa_be_x64_drop_first_n(tail(xs), al_wrap((n - 1)))
    }
}

/// Cycle-free multi-value GPR receiver (shared by call return & catch handler entry!):
/// Expects raw RA locations (`ra-locs`), resolved x64 locations (`xlocs`), and `live-flags` (len >= 2).
pub fn xa_be_x64_emit_mv_gpr_recv_core(ra_locs: Val, xlocs: Val, live_flags: Val, fr: Val, skip_clear_marker_p: Val, st: Val) -> Val {
    let n = xa_list_len(xlocs);
    let lsng_r = xa_be_x64_new_lbl(".Lmvsng_", st);
    let lsng = head(lsng_r);
    let ldone_r = xa_be_x64_new_lbl(".Lmvdon_", tail(lsng_r));
    let ldone = head(ldone_r);
    let xloc0 = head(xlocs);
    let live0 = head(live_flags);
    let tmp0 = xa_be_x64_fr_tmp0(fr);
    let tmp1 = xa_be_x64_fr_tmp1(fr);
    let pairs123 = xa_be_x64_mv_build_parcopy_123(tail(ra_locs), tail(live_flags), 1, None);
    let movs123 = (if pairs123.is_none() { None } else { xa_air_ra_resolve_parcopy(pairs123, "r11") });
    let st0 = tail(ldone_r);
    let st1 = {
        let __th_1 = st0;
        let __th_2 = xa_be_x64_emit(vec![70, 11, 224], __th_1);
        let __th_3 = xa_be_x64_emit(vec![22, 11, 4], __th_2);
        let __th_4 = xa_be_x64_emit(vec![5, "ne", lsng], __th_3);
        let __th_5 = xa_be_x64_emit(vec![3, 5, tmp0, 0], __th_4);
        let __th_6 = xa_be_x64_emit(vec![70, 11, 216], __th_5);
        let __th_7 = xa_be_x64_emit(vec![3, 5, tmp1, 11], __th_6);
        let __th_8 = xa_be_x64_emit(vec![4, 0, 7], __th_7);
        let __th_9 = xa_be_x64_emit(vec![10, 11, 1], __th_8);
        xa_be_x64_emit(vec![76, "le", 2, 0], __th_9)
    };
    let st2 = if (n >= 3) {
        {
            let __th_1 = st1;
            let __th_2 = xa_be_x64_emit(vec![10, 11, 2], __th_1);
            xa_be_x64_emit(vec![76, "le", 1, 0], __th_2)
        }
    } else {
        st1
    };
    let st3 = if (n >= 4) {
        {
            let __th_1 = st2;
            let __th_2 = xa_be_x64_emit(vec![10, 11, 3], __th_1);
            xa_be_x64_emit(vec![76, "le", 8, 0], __th_2)
        }
    } else {
        st2
    };
    let st4 = if (pairp(movs123) && al_eq(head(movs123), sym("err"))) {
        panic!("{}", concat("MV recv parcopy error: ", nth(1, movs123)))
    } else {
        xa_be_x64_emit_parcopy_movs(movs123, fr, st3)
    };
    let rest4 = xa_be_x64_drop_first_n(xlocs, 4);
    let rest4_l = xa_be_x64_drop_first_n(live_flags, 4);
    let st4b = xa_be_x64_emit_recv_mv_extra_4plus(rest4, rest4_l, 4, fr, st4);
    let st4c = if al_truthy(&(live0)) {
        {
            let __th_1 = st4b;
            let __th_2 = xa_be_x64_emit(vec![2, 11, 5, tmp0], __th_1);
            xa_be_x64_store_gpr(xloc0, 11, __th_2)
        }
    } else {
        st4b
    };
    let st4d = {
        let __th_1 = st4c;
        let __th_2 = xa_be_x64_emit(vec![7, ldone], __th_1);
        xa_be_x64_emit(vec![0, lsng], __th_2)
    };
    let st4e = (if al_truthy(&(live0)) { xa_be_x64_store_gpr(xloc0, 0, st4d) } else { st4d });
    let st5 = {
        let __th_1 = st4e;
        let __th_2 = xa_be_x64_emit_recv_fill_nil_xlocs(tail(xlocs), tail(live_flags), __th_1);
        xa_be_x64_emit(vec![0, ldone], __th_2)
    };
    if al_truthy(&(skip_clear_marker_p)) {
        st5
    } else {
        let __th_1 = st5;
        let __th_2 = xa_be_x64_emit(vec![4, 11, 0], __th_1);
        xa_be_x64_emit(vec![71, 224, 11], __th_2)
    }
}

/// Check whether a named AIR vreg has a live RA interval (used to skip storing dead results).
pub fn xa_be_x64_vname_live_p(vname: Val, vmap: Val, live_m: Val) -> Val {
    let vid = xa_air_ra_vmap_get(vmap, vname);
    (if (!vid.is_none()) { xa_be_x64_live_vid_p(live_m, vid) } else { None })
}

/// Partition call return destinations into GPR return lanes and xmm0..xmm7 FP/SIMD parcopy pairs.
pub fn xa_be_x64_split_recv_dsts(dsts: Val, loc_map: Val, vmap: Val, fr: Val, fidx: Val, gpr_ra: Val, gpr_xl: Val, gpr_live: Val, fp_pairs: Val) -> Val {
    if dsts.is_none() {
        vec![reverse(gpr_ra), reverse(gpr_xl), reverse(gpr_live), reverse(fp_pairs)]
    } else {
        let d = head(dsts);
        let dname = xa_air_v_dst_name(d);
        let dty = xa_air_v_dst_type(d);
        let rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(dty));
        let fp_or_simd = (al_eq(rk, sym("fp")) || al_eq(rk, sym("simd")));
        let vid = xa_air_ra_vmap_get(vmap, dname);
        let live_p = xa_be_x64_live_vid_p(xa_be_x64_fr_live_m(fr), vid);
        let loc0 = loc_map.get(vid);
        let loc = if (al_eq(rk, sym("simd")) && al_truthy(&(xa_air_ra_raw_slot_p(loc0)))) {
            vec![sym("simd-slot"), nth(1, loc0)]
        } else {
            loc0
        };
        let tfp = vec!["xmm0", "xmm1", "xmm2", "xmm3", "xmm4", "xmm5", "xmm6", "xmm7"];
        if al_truthy(&(fp_or_simd)) {
            if (!(al_truthy(&(xa_be_x64_fp_ret_count_ok_p(al_wrap((fidx + 1))))))) {
                panic!("{}", concat("x64 recv FP overflow: max 8 FP/SIMD return regs, got idx ", fidx.to_string()));
            } else {
                let np = (if al_truthy(&(live_p)) { cons(cons(loc, nth(fidx, tfp)), fp_pairs) } else { fp_pairs });
                xa_be_x64_split_recv_dsts(tail(dsts), loc_map, vmap, fr, al_wrap((fidx + 1)), gpr_ra, gpr_xl, gpr_live, np)
            }
        } else {
            xa_be_x64_split_recv_dsts(tail(dsts), loc_map, vmap, fr, fidx, cons(loc, gpr_ra), cons(xa_be_x64_resolve_loc(loc, fr), gpr_xl), cons(live_p, gpr_live), fp_pairs)
        }
    }
}

/// Lower single- or multi-value call return reception across both XMM and GPR/TC return lanes.
pub fn xa_be_x64_emit_recv_results(dsts: Val, loc_map: Val, vmap: Val, fr: Val, st: Val) -> Val {
    if dsts.is_none() {
        st
    } else {
        let sp = xa_be_x64_split_recv_dsts(dsts, loc_map, vmap, fr, 0, None, None, None, None);
        let gpr_ra = nth(0, sp);
        let gpr_xl = nth(1, sp);
        let gpr_live = nth(2, sp);
        let fp_pairs = nth(3, sp);
        let fp_movs = (if fp_pairs.is_none() { None } else { xa_be_x64_resolve_parcopy_fr(fp_pairs, fr) });
        let st1 = if (pairp(fp_movs) && al_eq(head(fp_movs), sym("err"))) {
            panic!("{}", concat("Recv FP parcopy error: ", nth(1, fp_movs)))
        } else {
            xa_be_x64_emit_parcopy_movs(fp_movs, fr, st)
        };
        let ng = xa_list_len(gpr_xl);
        if (ng == 0) {
            st1
        } else if (ng == 1) {
            if al_truthy(&(head(gpr_live))) {
                xa_be_x64_store_gpr(head(gpr_xl), 0, st1)
            } else {
                st1
            }
        } else {
            xa_be_x64_emit_mv_gpr_recv_core(gpr_ra, gpr_xl, gpr_live, fr, None, st1)
        }
    }
}

/// True when no destination in `dsts` has a use (operand of any instruction, terminator or edge copy).
pub fn xa_be_x64_dsts_unused_p(dsts: Val, use_cnt_m: Val) -> Val {
    if dsts.is_none() {
        true
    } else if (!(xa_be_x64_use_cnt(use_cnt_m, xa_air_v_dst_name(head(dsts)))).is_none()) {
        None
    } else {
        xa_be_x64_dsts_unused_p(tail(dsts), use_cnt_m)
    }
}

/// Destinations a call must receive: a multi-result call whose results after the first are never used receives only
/// its first result (no MV-marker pre-clear, check or nil fill); `xa-be-x64-mv-post-clear` then clears the marker.
pub fn xa_be_x64_mv_live_dsts(dsts: Val, use_cnt_m: Val) -> Val {
    if (pairp(dsts) &&
        pairp(tail(dsts)) &&
        al_truthy(&(xa_be_x64_dsts_unused_p(tail(dsts), use_cnt_m)))) {
        vec![head(dsts)]
    } else {
        dsts
    }
}

/// After a call whose unused extra results were dropped, clear gs:[224] so no MV marker the callee published
/// outlives the call site (the same final marker state as the full MV receive sequence).
pub fn xa_be_x64_mv_post_clear(dsts: Val, rdsts: Val, st: Val) -> Val {
    if (xa_list_len(dsts) > xa_list_len(rdsts)) {
        xa_be_x64_emit(vec![150, 224, 0], st)
    } else {
        st
    }
}

/// Receive an `mv-exact` call's results (xa-air-l-exact-mv-loop): rax/rdx/rcx/r8 by one parallel copy, 4..7 from
/// gs:[232..256], no marker/count check or nil fill; then clear the marker as after any MV receive.
pub fn xa_be_x64_emit_recv_exact(dsts: Val, loc_map: Val, vmap: Val, fr: Val, st: Val) -> Val {
    let sp = xa_be_x64_split_recv_dsts(dsts, loc_map, vmap, fr, 0, None, None, None, None);
    let gpr_ra = nth(0, sp);
    let gpr_xl = nth(1, sp);
    let gpr_live = nth(2, sp);
    let fp_pairs = nth(3, sp);
    let fp_movs = (if fp_pairs.is_none() { None } else { xa_be_x64_resolve_parcopy_fr(fp_pairs, fr) });
    let st1 = if (pairp(fp_movs) && al_eq(head(fp_movs), sym("err"))) {
        panic!("{}", concat("Recv FP parcopy error: ", nth(1, fp_movs)))
    } else {
        xa_be_x64_emit_parcopy_movs(fp_movs, fr, st)
    };
    let pairs = xa_be_x64_mv_build_parcopy_123(gpr_ra, gpr_live, 0, None);
    let movs = (if pairs.is_none() { None } else { xa_air_ra_resolve_parcopy(pairs, "r11") });
    let __th_1 = if (pairp(movs) && al_eq(head(movs), sym("err"))) {
        panic!("{}", concat("MV exact recv parcopy error: ", nth(1, movs)))
    } else {
        xa_be_x64_emit_parcopy_movs(movs, fr, st1)
    };
    let __th_2 = xa_be_x64_emit_recv_exact_4plus(xa_be_x64_drop_first_n(gpr_xl, 4), xa_be_x64_drop_first_n(gpr_live, 4), 4, __th_1);
    xa_be_x64_emit(vec![150, 224, 0], __th_2)
}

/// Load exact-MV results 4..7 from the thread-context mv-roots area gs:[232..256] into their live destinations.
pub fn xa_be_x64_emit_recv_exact_4plus(xlocs: Val, lives: Val, idx: Val, st: Val) -> Val {
    if (xlocs.is_none() || lives.is_none()) {
        st
    } else if (!al_truthy(&(xa_be_x64_mv_off_ok_p(idx)))) {
        panic!("{}", concat("x64 MV recv overflow: mv-roots max 4 qwords (TC 232..263), got idx ", idx.to_string()));
    } else if (!al_truthy(&(head(lives)))) {
        xa_be_x64_emit_recv_exact_4plus(tail(xlocs), tail(lives), al_wrap((idx + 1)), st)
    } else {
        let xloc = head(xlocs);
        let gs_off = al_wrap((232 + al_wrap((8 * al_wrap((idx - 4))))));
        let st1 = if al_eq(head(xloc), sym("gpr")) {
            xa_be_x64_emit(vec![70, tail(xloc), gs_off], st)
        } else {
            {
                let __th_1 = st;
                let __th_2 = xa_be_x64_emit(vec![70, 11, gs_off], __th_1);
                xa_be_x64_store_gpr(xloc, 11, __th_2)
            }
        };
        xa_be_x64_emit_recv_exact_4plus(tail(xlocs), tail(lives), al_wrap((idx + 1)), st1)
    }
}

/// Return true when all closure-call arguments are GPR/val (eligible for the inline direct-call fast path).
pub fn xa_be_x64_args_all_gpr_p(args: Val, valtbl: Val) -> Val {
    if args.is_none() {
        true
    } else {
        let oty = xa_air_v_op_type(head(args), valtbl);
        let rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep((if oty.is_none() { "val" } else { oty })));
        if (al_eq(rk, sym("fp")) || al_eq(rk, sym("simd"))) {
            None
        } else {
            xa_be_x64_args_all_gpr_p(tail(args), valtbl)
        }
    }
}

/// Lower call.clo / h.mv.call: inline tag-4 + arity check with direct indirect call for <=6 GPR args,
/// falling back to GC-staged argv + rt_call_clo for variadic, mismatched, or multi-value calls.
pub fn xa_be_x64_emit_call_clo(dsts: Val, args: Val, loc_map: Val, vmap: Val, fr: Val, valtbl: Val, data_map: Val, st: Val) -> Val {
    let op_clo = head(args);
    let cargs = tail(args);
    let argc = xa_list_len(cargs);
    if ((argc <= 6) &&
        (xa_list_len(dsts) <= 1) &&
        al_truthy(&(xa_be_x64_args_all_gpr_p(cargs, valtbl)))) {
        let lslow_r = xa_be_x64_new_lbl(".Lccslw_", st);
        let lslow = head(lslow_r);
        let ldone_r = xa_be_x64_new_lbl(".Lccdn_", tail(lslow_r));
        let ldone = head(ldone_r);
        let st0 = tail(ldone_r);
        let st1 = {
            let __th_1 = st0;
            let __th_2 = xa_be_x64_load_op_gpr(op_clo, 11, loc_map, vmap, fr, None, data_map, __th_1);
            let __th_3 = xa_be_x64_emit(vec![31, 11, 7], __th_2);
            let __th_4 = xa_be_x64_emit(vec![10, 11, 4], __th_3);
            let __th_5 = xa_be_x64_emit(vec![5, "ne", lslow], __th_4);
            let __th_6 = xa_be_x64_load_op_gpr(op_clo, 11, loc_map, vmap, fr, None, data_map, __th_5);
            let __th_7 = xa_be_x64_emit(vec![2, 11, 11, 12], __th_6);
            let __th_8 = xa_be_x64_emit(vec![10, 11, argc], __th_7);
            xa_be_x64_emit(vec![5, "ne", lslow], __th_8)
        };
        let clo_pair = if al_eq(xa_air_v_op_tag(op_clo), sym("var")) {
            vec![cons("r10", loc_map.get(xa_air_ra_vmap_get(vmap, xa_air_v_op_arg1(op_clo))))]
        } else {
            None
        };
        let st2 = xa_be_x64_emit_fixed_args_setup(cargs, clo_pair, valtbl, loc_map, vmap, fr, data_map, st1);
        let st3 = if al_eq(xa_air_v_op_tag(op_clo), sym("var")) {
            st2
        } else {
            xa_be_x64_load_op_gpr(op_clo, 10, loc_map, vmap, fr, None, data_map, st2)
        };
        let st4 = {
            let __th_1 = st3;
            let __th_2 = xa_be_x64_emit(vec![2, 11, 10, 4], __th_1);
            let __th_3 = xa_be_x64_emit(vec![59, 11], __th_2);
            xa_be_x64_emit(vec![0, ldone], __th_3)
        };
        let st5a = xa_be_x64_stage_argv_loop(cargs, 0, argc, fr, loc_map, vmap, data_map, vec![cons(vec![0, lslow], nth(1, st4)), nth(0, st4), nth(2, st4)]);
        let st5b = {
            let __th_1 = st5a;
            let __th_2 = xa_be_x64_load_op_gpr(op_clo, 7, loc_map, vmap, fr, None, data_map, __th_1);
            let __th_3 = xa_be_x64_emit(vec![4, 6, argc], __th_2);
            let __th_4 = xa_be_x64_emit(
                (if (argc == 0) { vec![4, 2, 0] } else { vec![14, 2, 5, xa_be_x64_stage_argv_off(fr, argc)] }),
                __th_3
            );
            let __th_5 = xa_be_x64_emit(vec![9, "rt_call_clo"], __th_4);
            let __th_6 = xa_be_x64_scrub_stage_slots(argc, fr, __th_5);
            xa_be_x64_emit(vec![7, ldone], __th_6)
        };
        let st5 = vec![nth(1, st5b), nth(0, st5b), nth(2, st5b)];
        xa_be_x64_emit_recv_results(dsts, loc_map, vmap, fr, st5)
    } else {
        let st0 = (if (xa_list_len(dsts) > 1) { xa_be_x64_emit(vec![150, 224, 0], st) } else { st });
        let st1 = xa_be_x64_stage_argv_loop(cargs, 0, argc, fr, loc_map, vmap, data_map, st0);
        let st2 = xa_be_x64_load_op_gpr(op_clo, 7, loc_map, vmap, fr, None, data_map, st1);
        let __th_1 = {
            let __th_1 = st2;
            let __th_2 = xa_be_x64_emit(vec![4, 6, argc], __th_1);
            let __th_3 = xa_be_x64_emit(
                (if (argc == 0) { vec![4, 2, 0] } else { vec![14, 2, 5, xa_be_x64_stage_argv_off(fr, argc)] }),
                __th_2
            );
            xa_be_x64_emit(vec![9, "rt_call_clo"], __th_3)
        };
        let __th_2 = xa_be_x64_scrub_stage_slots(argc, fr, __th_1);
        xa_be_x64_emit_recv_results(dsts, loc_map, vmap, fr, __th_2)
    }
}

/// Nursery-window half of the inline TC-window probes: `ro >=u gs:[16]` (nursery-start) and `ro >=u gs:[65488]`
/// (arena-base) else jump to `lmiss`, then `cmp ro, r13` (the pinned nursery end) taking `j<last-cc> last-lbl`. Reads
/// only clean TC slots and clobbers r10 and RFLAGS.
// local
fn xa_be_x64_emit_nursery_win(ro: Val, lmiss: Val, last_cc: Val, last_lbl: Val, st: Val) -> Val {
    let __th_1 = st;
    let __th_2 = xa_be_x64_emit(vec![70, 10, 16], __th_1);
    let __th_3 = xa_be_x64_emit(vec![22, ro, 10], __th_2);
    let __th_4 = xa_be_x64_emit(vec![5, "b", lmiss], __th_3);
    let __th_5 = xa_be_x64_emit(vec![70, 10, 65488], __th_4);
    let __th_6 = xa_be_x64_emit(vec![22, ro, 10], __th_5);
    let __th_7 = xa_be_x64_emit(vec![5, "b", lmiss], __th_6);
    let __th_8 = xa_be_x64_emit(vec![22, ro, 13], __th_7);
    xa_be_x64_emit(vec![5, last_cc, last_lbl], __th_8)
}

/// Thread-local old-space half of the `rt_w1d_vec_writable` probe: jumps to `lno` unless no arena is active
/// (`gs:[65488] == 0`, `gs:[65496] == 0`), sandbox mode `gs:[320]` is 0 or 3 (`xa-try`), and `gs:[40] <=u ro <u gs:[56]`,
/// falling through when `ro` is writable old space. Clobbers r10 and RFLAGS only.
// local
fn xa_be_x64_emit_old_win(ro: Val, lno: Val, st: Val) -> Val {
    let lr = xa_be_x64_new_lbl(".Lsbo_", st);
    let lok = head(lr);
    let __th_1 = tail(lr);
    let __th_2 = xa_be_x64_emit(vec![70, 10, 65488], __th_1);
    let __th_3 = xa_be_x64_emit(vec![28, 10, 10], __th_2);
    let __th_4 = xa_be_x64_emit(vec![5, "ne", lno], __th_3);
    let __th_5 = xa_be_x64_emit(vec![70, 10, 65496], __th_4);
    let __th_6 = xa_be_x64_emit(vec![28, 10, 10], __th_5);
    let __th_7 = xa_be_x64_emit(vec![5, "ne", lno], __th_6);
    let __th_8 = xa_be_x64_emit(vec![70, 10, 320], __th_7);
    let __th_9 = xa_be_x64_emit(vec![28, 10, 10], __th_8);
    let __th_10 = xa_be_x64_emit(vec![5, "e", lok], __th_9);
    let __th_11 = xa_be_x64_emit(vec![10, 10, 3], __th_10);
    let __th_12 = xa_be_x64_emit(vec![5, "ne", lno], __th_11);
    let __th_13 = xa_be_x64_emit(vec![0, lok], __th_12);
    let __th_14 = xa_be_x64_emit(vec![70, 10, 40], __th_13);
    let __th_15 = xa_be_x64_emit(vec![22, ro, 10], __th_14);
    let __th_16 = xa_be_x64_emit(vec![5, "b", lno], __th_15);
    let __th_17 = xa_be_x64_emit(vec![70, 10, 56], __th_16);
    let __th_18 = xa_be_x64_emit(vec![22, ro, 10], __th_17);
    xa_be_x64_emit(vec![5, "ae", lno], __th_18)
}

/// Lower call.rt using either GC-staged (argc, argv) for variadic runtime entries or fixed SysV setup.
/// Inline x86-64 fast path for `call.rt rt_w1d_in_nursery(obj) -> i64`: tests
/// `obj >=u gs:[16]` (nursery-start), `obj >=u gs:[65488]` (arena-base), and
/// `obj <u r13` (pinned heap limit == nursery-end) using only clean TC slots
/// (`xav-tc-clean-p`) and scratch regs r10/r11 (zero call, zero XMM/GPR spills).
// local
fn xa_be_x64_emit_in_nursery(d0: Val, op_obj: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let dloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(d0), loc_map, vmap, fr);
    let dg = xa_be_x64_op_gpr_id(dloc);
    let rd = (if (dg >= 0) { dg } else { 11 });
    let lno_r = xa_be_x64_new_lbl(".Linn_", st);
    let lno = head(lno_r);
    let ldn_r = xa_be_x64_new_lbl(".Lind_", tail(lno_r));
    let ldn = head(ldn_r);
    let __th_1 = tail(ldn_r);
    let __th_2 = xa_be_x64_load_op_gpr(op_obj, 11, loc_map, vmap, fr, None, data_map, __th_1);
    let __th_3 = xa_be_x64_emit_nursery_win(11, lno, "ae", lno, __th_2);
    let __th_4 = xa_be_x64_emit(vec![4, rd, 1], __th_3);
    let __th_5 = xa_be_x64_emit(vec![7, ldn], __th_4);
    let __th_6 = xa_be_x64_emit(vec![0, lno], __th_5);
    let __th_7 = xa_be_x64_emit(vec![4, rd, 0], __th_6);
    let __th_8 = xa_be_x64_emit(vec![0, ldn], __th_7);
    xa_be_x64_store_gpr(dloc, rd, __th_8)
}

/// Inline x86-64 fast path for `call.rt rt_w1d_vec_writable(obj) -> i64`: accepts nursery
/// (`obj >=u gs:[16] && obj >=u gs:[65488] && obj <u r13`) OR thread-local old space
/// (`gs:[65488] == 0 && gs:[65496] == 0 && gs:[320] == 0 && gs:[40] <=u obj <u gs:[56]`).
// local
fn xa_be_x64_emit_vec_writable(d0: Val, op_obj: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let dloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(d0), loc_map, vmap, fr);
    let dg = xa_be_x64_op_gpr_id(dloc);
    let rd = (if (dg >= 0) { dg } else { 11 });
    let lold_r = xa_be_x64_new_lbl(".Lvw_o_", st);
    let lold = head(lold_r);
    let lno_r = xa_be_x64_new_lbl(".Lvw_n_", tail(lold_r));
    let lno = head(lno_r);
    let ldn_r = xa_be_x64_new_lbl(".Lvw_d_", tail(lno_r));
    let ldn = head(ldn_r);
    let __th_1 = tail(ldn_r);
    let __th_2 = xa_be_x64_load_op_gpr(op_obj, 11, loc_map, vmap, fr, None, data_map, __th_1);
    let __th_3 = xa_be_x64_emit_nursery_win(11, lold, "ae", lold, __th_2);
    let __th_4 = xa_be_x64_emit(vec![4, rd, 1], __th_3);
    let __th_5 = xa_be_x64_emit(vec![7, ldn], __th_4);
    let __th_6 = xa_be_x64_emit(vec![0, lold], __th_5);
    let __th_7 = xa_be_x64_emit_old_win(11, lno, __th_6);
    let __th_8 = xa_be_x64_emit(vec![4, rd, 1], __th_7);
    let __th_9 = xa_be_x64_emit(vec![7, ldn], __th_8);
    let __th_10 = xa_be_x64_emit(vec![0, lno], __th_9);
    let __th_11 = xa_be_x64_emit(vec![4, rd, 0], __th_10);
    let __th_12 = xa_be_x64_emit(vec![0, ldn], __th_11);
    xa_be_x64_store_gpr(dloc, rd, __th_12)
}

/// Branch-fused form of the two probes above (`vw-p`: `rt_w1d_vec_writable`, else `rt_w1d_in_nursery`) for a
/// `br` on `w != 0`: jumps straight to the writable edge `wlbl` and the miss edge `nlbl` with no 0/1 result, `test` or
/// `jz`. A nursery hit takes one forward `jb wlbl` over the inline old-space half (which falls through to the writable
/// edge when `w-fall-p`); the in-nursery probe falls through on a hit instead. Kept inline so a frameless leaf never
/// needs a cold-section frame bridge. The object address is read from its own GPR when it has one (else loaded into
/// r11); only r10, r11 and RFLAGS are clobbered.
pub fn xa_be_x64_emit_wr_probe_br(vw_p: Val, op_obj: Val, wlbl: Val, nlbl: Val, w_fall_p: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let g = if al_eq(xa_air_v_op_tag(op_obj), sym("var")) {
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_obj), loc_map, vmap, fr))
    } else {
        -1
    };
    let ro = (if ((g >= 0) && (!(g == 4)) && (!(g == 10))) { g } else { 11 });
    let st0 = if (ro == 11) {
        xa_be_x64_load_op_gpr(op_obj, 11, loc_map, vmap, fr, None, data_map, st)
    } else {
        st
    };
    let lold_r = (if al_truthy(&(vw_p)) { xa_be_x64_new_lbl(".Lvwo_", st0) } else { cons(nlbl, st0) });
    let lold = head(lold_r);
    let st1 = if al_truthy(&(vw_p)) {
        {
            let __th_1 = tail(lold_r);
            let __th_2 = xa_be_x64_emit_nursery_win(ro, lold, "b", wlbl, __th_1);
            let __th_3 = xa_be_x64_emit(vec![0, lold], __th_2);
            xa_be_x64_emit_old_win(ro, nlbl, __th_3)
        }
    } else {
        xa_be_x64_emit_nursery_win(ro, nlbl, "ae", nlbl, tail(lold_r))
    };
    if al_truthy(&(w_fall_p)) {
        st1
    } else {
        xa_be_x64_emit(vec![7, wlbl], st1)
    }
}

pub fn xa_be_x64_emit_call_rt(dsts: Val, args: Val, loc_map: Val, vmap: Val, fr: Val, valtbl: Val, data_map: Val, st: Val) -> Val {
    let rt_name = xa_air_v_callee_name(args);
    let cargs = tail(args);
    let var_p = xa_be_x64_rt_variadic_p(rt_name);
    let st0 = (if (xa_list_len(dsts) > 1) { xa_be_x64_emit(vec![150, 224, 0], st) } else { st });
    if ((rt_name == "rt_w1d_in_nursery") && (xa_list_len(cargs) == 1) && (xa_list_len(dsts) == 1)) {
        xa_be_x64_emit_in_nursery(head(dsts), head(cargs), loc_map, vmap, fr, data_map, st0)
    } else if ((rt_name == "rt_w1d_vec_writable") && (xa_list_len(cargs) == 1) && (xa_list_len(dsts) == 1)) {
        xa_be_x64_emit_vec_writable(head(dsts), head(cargs), loc_map, vmap, fr, data_map, st0)
    } else if ((rt_name == "rt_w1d_hash_seed") && cargs.is_none() && (xa_list_len(dsts) == 1)) {
        let dloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(head(dsts)), loc_map, vmap, fr);
        let dg = xa_be_x64_op_gpr_id(dloc);
        if (dg >= 0) {
            xa_be_x64_emit(vec![16, dg, "rt_hash_seed"], st0)
        } else {
            let __th_1 = st0;
            let __th_2 = xa_be_x64_emit(vec![16, 11, "rt_hash_seed"], __th_1);
            xa_be_x64_store_gpr(dloc, 11, __th_2)
        }
    } else if al_truthy(&(var_p)) {
        let argc = xa_list_len(cargs);
        let st1 = xa_be_x64_stage_argv_loop(cargs, 0, argc, fr, loc_map, vmap, data_map, st0);
        let __th_1 = {
            let __th_1 = st1;
            let __th_2 = xa_be_x64_emit(vec![4, 7, argc], __th_1);
            let __th_3 = xa_be_x64_emit(
                (if (argc == 0) { vec![4, 6, 0] } else { vec![14, 6, 5, xa_be_x64_stage_argv_off(fr, argc)] }),
                __th_2
            );
            xa_be_x64_emit(vec![9, rt_name], __th_3)
        };
        let __th_2 = xa_be_x64_scrub_stage_slots(argc, fr, __th_1);
        xa_be_x64_emit_recv_results(dsts, loc_map, vmap, fr, __th_2)
    } else {
        let st1 = {
            let __th_1 = st0;
            let __th_2 = xa_be_x64_emit_fixed_args_setup(cargs, None, valtbl, loc_map, vmap, fr, data_map, __th_1);
            xa_be_x64_emit(vec![9, rt_name], __th_2)
        };
        xa_be_x64_emit_recv_results(dsts, loc_map, vmap, fr, st1)
    }
}

/// Count GPR and FP arguments for C-ABI call.ext / call.ext.raw, returning (cons ngpr nfp).
pub fn xa_be_x64_count_c_args(cargs: Val, valtbl: Val, ng: Val, nf: Val) -> Val {
    if cargs.is_none() {
        cons(ng, nf)
    } else {
        let oty = xa_air_v_op_type(head(cargs), valtbl);
        let rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep((if oty.is_none() { "i64" } else { oty })));
        if al_eq(rk, sym("fp")) {
            xa_be_x64_count_c_args(tail(cargs), valtbl, ng, al_wrap((nf + 1)))
        } else {
            xa_be_x64_count_c_args(tail(cargs), valtbl, al_wrap((ng + 1)), nf)
        }
    }
}

/// Store the single raw C-ABI return value (rax or xmm0) into optional destination without touching gs:.
pub fn xa_be_x64_emit_recv_c_ret(dsts: Val, loc_map: Val, vmap: Val, fr: Val, st: Val) -> Val {
    if dsts.is_none() {
        st
    } else {
        let d0 = head(dsts);
        let dty = xa_air_v_dst_type(d0);
        let xloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(d0), loc_map, vmap, fr);
        if ((dty == "f64") || (dty == "f32")) {
            xa_be_x64_store_xmm(xloc, 0, fr, st)
        } else {
            xa_be_x64_store_gpr(xloc, 0, st)
        }
    }
}

/// Classify outbound C-ABI arguments for x86-64 (SysV or Win64) into (idx class slot size) records.
pub fn xa_be_x64_classify_c_args_loop(cargs: Val, valtbl: Val, win64_p: Val, idx: Val, gi: Val, fi: Val, so: Val, acc: Val) -> Val {
    if cargs.is_none() {
        cons(reverse(acc), vec![gi, fi, so])
    } else {
        let op = head(cargs);
        let oty = xa_air_v_op_type(op, valtbl);
        let rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep((if oty.is_none() { "i64" } else { oty })));
        let is_fp = al_eq(rk, sym("fp"));
        if al_truthy(&(win64_p)) {
            if (idx < 4) {
                xa_be_x64_classify_c_args_loop(tail(cargs), valtbl, true, al_wrap((idx + 1)), (if al_truthy(&(is_fp)) { gi } else { al_wrap((gi + 1)) }), (if al_truthy(&(is_fp)) { al_wrap((fi + 1)) } else { fi }), so, cons(vec![idx, (if al_truthy(&(is_fp)) { "fpr" } else { "gpr" }), idx, 8, op, is_fp], acc))
            } else {
                xa_be_x64_classify_c_args_loop(tail(cargs), valtbl, true, al_wrap((idx + 1)), gi, fi, al_wrap((so + 8)), cons(vec![idx, "stack", so, 8, op, is_fp], acc))
            }
        } else if al_truthy(&(is_fp)) {
            if (fi < 8) {
                xa_be_x64_classify_c_args_loop(tail(cargs), valtbl, None, al_wrap((idx + 1)), gi, al_wrap((fi + 1)), so, cons(vec![idx, "fpr", fi, 8, op, true], acc))
            } else {
                xa_be_x64_classify_c_args_loop(tail(cargs), valtbl, None, al_wrap((idx + 1)), gi, fi, al_wrap((so + 8)), cons(vec![idx, "stack", so, 8, op, true], acc))
            }
        } else if (gi < 6) {
            xa_be_x64_classify_c_args_loop(tail(cargs), valtbl, None, al_wrap((idx + 1)), al_wrap((gi + 1)), fi, so, cons(vec![idx, "gpr", gi, 8, op, None], acc))
        } else {
            xa_be_x64_classify_c_args_loop(tail(cargs), valtbl, None, al_wrap((idx + 1)), gi, fi, al_wrap((so + 8)), cons(vec![idx, "stack", so, 8, op, None], acc))
        }
    }
}

/// Map x86-64 C-ABI GPR slot index to register name for SysV (rdi..r9) or Win64 (rcx,rdx,r8,r9).
pub fn xa_be_x64_c_gpr_name(slot: Val, win64_p: Val) -> Val {
    if al_truthy(&(win64_p)) {
        match slot {
            0 => {
                "rcx"
            }
            1 => {
                "rdx"
            }
            2 => {
                "r8"
            }
            _ => {
                "r9"
            }
        }
    } else {
        match slot {
            0 => {
                "rdi"
            }
            1 => {
                "rsi"
            }
            2 => {
                "rdx"
            }
            3 => {
                "rcx"
            }
            4 => {
                "r8"
            }
            _ => {
                "r9"
            }
        }
    }
}

/// Map Win64 GPR slot index 0..3 to hardware register number (rcx=1, rdx=2, r8=8, r9=9).
pub fn xa_be_x64_win64_gpr_id(slot: Val) -> Val {
    match slot {
        0 => {
            1
        }
        1 => {
            2
        }
        2 => {
            8
        }
        _ => {
            9
        }
    }
}

/// Map FPR slot index 0..7 to XMM register name ("xmm0".."xmm7").
pub fn xa_be_x64_c_fpr_name(slot: Val) -> Val {
    match slot {
        0 => {
            "xmm0"
        }
        1 => {
            "xmm1"
        }
        2 => {
            "xmm2"
        }
        3 => {
            "xmm3"
        }
        4 => {
            "xmm4"
        }
        5 => {
            "xmm5"
        }
        6 => {
            "xmm6"
        }
        _ => {
            "xmm7"
        }
    }
}

/// Store all stack-classified C-ABI arguments into [rsp + shadow-bytes + stack-off] before reg parcopy.
pub fn xa_be_x64_store_c_stack_args(items: Val, shadow_bytes: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    if items.is_none() {
        st
    } else {
        let it = head(items);
        let cls = nth(1, it);
        let slot = nth(2, it);
        let op = nth(4, it);
        let is_fp = nth(5, it);
        if (!(cls == "stack")) {
            xa_be_x64_store_c_stack_args(tail(items), shadow_bytes, loc_map, vmap, fr, data_map, st)
        } else {
            let dst_off = al_wrap((shadow_bytes + slot));
            let st2 = if al_truthy(&(is_fp)) {
                if al_eq(xa_air_v_op_tag(op), sym("var")) {
                    {
                        let xloc = xa_be_x64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr);
                        if (pairp(xloc) && al_eq(head(xloc), sym("xmm"))) {
                            xa_be_x64_emit(vec![96, 4, dst_off, tail(xloc)], st)
                        } else {
                            let s1 = xa_be_x64_emit(vec![2, 11, 5, tail(xloc)], st);
                            xa_be_x64_emit(vec![3, 4, dst_off, 11], s1)
                        }
                    }
                } else {
                    {
                        let s1 = xa_be_x64_load_op_gpr(op, 11, loc_map, vmap, fr, None, data_map, st);
                        xa_be_x64_emit(vec![3, 4, dst_off, 11], s1)
                    }
                }
            } else {
                {
                    let s1 = xa_be_x64_load_op_gpr(op, 11, loc_map, vmap, fr, None, data_map, st);
                    xa_be_x64_emit(vec![3, 4, dst_off, 11], s1)
                }
            };
            xa_be_x64_store_c_stack_args(tail(items), shadow_bytes, loc_map, vmap, fr, data_map, st2)
        }
    }
}

/// Split register-classified C-ABI args into parallel-copy pairs and immediate loads.
pub fn xa_be_x64_split_c_reg_args(items: Val, win64_p: Val, vmap: Val, loc_map: Val, reg_pairs: Val, imm_regs: Val) -> Val {
    if items.is_none() {
        cons(reverse(reg_pairs), reverse(imm_regs))
    } else {
        let it = head(items);
        let cls = nth(1, it);
        let slot = nth(2, it);
        let op = nth(4, it);
        if (cls == "stack") {
            xa_be_x64_split_c_reg_args(tail(items), win64_p, vmap, loc_map, reg_pairs, imm_regs)
        } else {
            let dname = (if (cls == "fpr") { xa_be_x64_c_fpr_name(slot) } else { xa_be_x64_c_gpr_name(slot, win64_p) });
            if al_eq(xa_air_v_op_tag(op), sym("var")) {
                let src_loc = loc_map.get(xa_air_ra_vmap_get(vmap, xa_air_v_op_arg1(op)));
                xa_be_x64_split_c_reg_args(tail(items), win64_p, vmap, loc_map, cons(cons(dname, src_loc), reg_pairs), imm_regs)
            } else {
                xa_be_x64_split_c_reg_args(tail(items), win64_p, vmap, loc_map, reg_pairs, cons(cons(dname, op), imm_regs))
            }
        }
    }
}

/// Duplicate Win64 variadic float arguments in slots 0..3 into their matching GPR (rcx/rdx/r8/r9).
pub fn xa_be_x64_win64_dup_var_floats(items: Val, nfixed: Val, st: Val) -> Val {
    if items.is_none() {
        st
    } else {
        let it = head(items);
        let idx = nth(0, it);
        let cls = nth(1, it);
        let slot = nth(2, it);
        if ((nfixed > 0) && (idx >= nfixed) && (cls == "fpr") && (slot < 4)) {
            xa_be_x64_win64_dup_var_floats(tail(items), nfixed, xa_be_x64_emit(vec![80, xa_be_x64_win64_gpr_id(slot), slot], st))
        } else {
            xa_be_x64_win64_dup_var_floats(tail(items), nfixed, st)
        }
    }
}

/// Emit register C-ABI argument setup (parcopy + immediates + Win64 variadic float duplication).
pub fn xa_be_x64_emit_c_reg_args(items: Val, win64_p: Val, nfixed: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let sp = xa_be_x64_split_c_reg_args(items, win64_p, vmap, loc_map, None, None);
    let reg_pairs = head(sp);
    let imm_regs = tail(sp);
    let movs = (if reg_pairs.is_none() { None } else { xa_be_x64_resolve_parcopy_fr(reg_pairs, fr) });
    if (pairp(movs) && al_eq(head(movs), sym("err"))) {
        panic!("{}", concat("C-ABI call parcopy error: ", nth(1, movs)));
    } else {
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit_parcopy_movs(movs, fr, __th_1);
        let __th_3 = xa_be_x64_load_imm_call_args(imm_regs, loc_map, vmap, fr, data_map, __th_2);
        xa_be_x64_win64_dup_var_floats(items, nfixed, __th_3)
    }
}

/// Lower call.ext.raw for target descriptor td (SysV 0..16 args or Win64 0..16 args with 32B shadow space).
pub fn xa_be_x64_emit_call_ext_raw_td(dsts: Val, args: Val, loc_map: Val, vmap: Val, fr: Val, valtbl: Val, data_map: Val, td: Val, st: Val) -> Val {
    let c_name = xa_air_v_callee_name(args);
    let nfixed = xa_air_v_op_arg1(nth(1, args));
    let cargs = tail(tail(args));
    let win64_p = (if (!td.is_none()) { xa_tgt_win64_abi_p(td) } else { None });
    let cls_r = xa_be_x64_classify_c_args_loop(cargs, valtbl, win64_p, 0, 0, 0, 0, None);
    let items = head(cls_r);
    let meta = tail(cls_r);
    let ng = nth(0, meta);
    let nf = nth(1, meta);
    let spill_bytes = nth(2, meta);
    if (xa_list_len(cargs) > 16) {
        panic!("{}", concat("x64 call.ext.raw exceeds 16-parameter FFI v2 limit: ", c_name));
    } else if ((!al_truthy(&(win64_p))) && (spill_bytes == 0)) {
        let st1 = xa_be_x64_emit_fixed_args_setup(cargs, None, valtbl, loc_map, vmap, fr, data_map, st);
        let __th_1 = (if (nfixed > 0) { xa_be_x64_emit(vec![4, 0, nf], st1) } else { st1 });
        let __th_2 = xa_be_x64_emit(vec![9, c_name], __th_1);
        xa_be_x64_emit_recv_c_ret(dsts, loc_map, vmap, fr, __th_2)
    } else {
        let shadow_bytes = (if al_truthy(&(win64_p)) { 32 } else { 0 });
        let raw_tot = al_wrap((shadow_bytes + spill_bytes));
        let tot = (if ((raw_tot & 15) == 0) { raw_tot } else { al_wrap((raw_tot + 8)) });
        let st1 = (if (tot > 0) { xa_be_x64_emit(vec![12, 4, tot], st) } else { st });
        let st2 = xa_be_x64_store_c_stack_args(items, shadow_bytes, loc_map, vmap, fr, data_map, st1);
        let st3 = xa_be_x64_emit_c_reg_args(items, win64_p, nfixed, loc_map, vmap, fr, data_map, st2);
        let st4 = if ((!al_truthy(&(win64_p))) && (nfixed > 0)) {
            xa_be_x64_emit(vec![4, 0, nf], st3)
        } else {
            st3
        };
        let st5 = xa_be_x64_emit(vec![9, c_name], st4);
        let st6 = (if (tot > 0) { xa_be_x64_emit(vec![11, 4, tot], st5) } else { st5 });
        xa_be_x64_emit_recv_c_ret(dsts, loc_map, vmap, fr, st6)
    }
}

/// Lower call.ext.raw: pure SysV C-ABI call with zero gs:, hp/hl, or TC[70056] access.
pub fn xa_be_x64_emit_call_ext_raw(dsts: Val, args: Val, loc_map: Val, vmap: Val, fr: Val, valtbl: Val, data_map: Val, st: Val) -> Val {
    xa_be_x64_emit_call_ext_raw_td(dsts, args, loc_map, vmap, fr, valtbl, data_map, None, st)
}

/// Emit pre-call host gs: swap for SysV call.ext (saving Alien TC at [rsp+fp-off+16] and skipping when host gs is 0
/// under standalone --out-obj via [rsp+fp-off+24]); uses wrgsbase when available or clobber-safe arch_prctl otherwise.
// local
fn xa_be_x64_emit_ext_gs_pre(fp_off: Val, zero_skip_p: Val, lpre: Val, lcall: Val, st: Val) -> Val {
    let __th_1 = st;
    let __th_2 = xa_be_x64_emit(vec![70, 11, 0], __th_1);
    let __th_3 = xa_be_x64_emit(vec![3, 4, al_wrap((fp_off + 16)), 11], __th_2);
    let __th_4 = xa_be_x64_emit(vec![70, 10, 70032], __th_3);
    let __th_5 = xa_be_x64_emit_if(zero_skip_p, vec![3, 4, al_wrap((fp_off + 24)), 10], __th_4);
    let __th_6 = xa_be_x64_emit_if(zero_skip_p, vec![28, 10, 10], __th_5);
    let __th_7 = xa_be_x64_emit_if(zero_skip_p, vec![5, "e", lcall], __th_6);
    let __th_8 = xa_be_x64_emit(vec![16, 11, "rt_has_fsgsbase"], __th_7);
    let __th_9 = xa_be_x64_emit(vec![10, 11, 0], __th_8);
    let __th_10 = xa_be_x64_emit(vec![5, "e", lpre], __th_9);
    let __th_11 = xa_be_x64_emit(vec![178, 10], __th_10);
    let __th_12 = xa_be_x64_emit(vec![7, lcall], __th_11);
    let __th_13 = xa_be_x64_emit(vec![0, lpre], __th_12);
    let __th_14 = xa_be_x64_emit(vec![18, 7], __th_13);
    let __th_15 = xa_be_x64_emit(vec![18, 6], __th_14);
    let __th_16 = xa_be_x64_emit(vec![18, 1], __th_15);
    let __th_17 = xa_be_x64_emit(vec![18, 2], __th_16);
    let __th_18 = xa_be_x64_emit(vec![4, 0, 158], __th_17);
    let __th_19 = xa_be_x64_emit(vec![4, 7, 4097], __th_18);
    let __th_20 = xa_be_x64_emit(vec![1, 6, 10], __th_19);
    let __th_21 = xa_be_x64_emit(vec![53], __th_20);
    let __th_22 = xa_be_x64_emit(vec![19, 2], __th_21);
    let __th_23 = xa_be_x64_emit(vec![19, 1], __th_22);
    let __th_24 = xa_be_x64_emit(vec![19, 6], __th_23);
    let __th_25 = xa_be_x64_emit(vec![19, 7], __th_24);
    xa_be_x64_emit(vec![0, lcall], __th_25)
}

/// Emit post-call Alien gs: restore from [rsp+fp-off+16] (skipping when [rsp+fp-off+24] is 0 under standalone --out-obj),
/// preserving return rax and xmm0 across wrgsbase or arch_prctl.
// local
fn xa_be_x64_emit_ext_gs_post(fp_off: Val, zero_skip_p: Val, lpost: Val, ldone: Val, st: Val) -> Val {
    let __th_1 = st;
    let __th_2 = xa_be_x64_emit_if(zero_skip_p, vec![2, 10, 4, al_wrap((fp_off + 24))], __th_1);
    let __th_3 = xa_be_x64_emit_if(zero_skip_p, vec![28, 10, 10], __th_2);
    let __th_4 = xa_be_x64_emit_if(zero_skip_p, vec![5, "e", ldone], __th_3);
    let __th_5 = xa_be_x64_emit(vec![2, 10, 4, al_wrap((fp_off + 16))], __th_4);
    let __th_6 = xa_be_x64_emit(vec![16, 11, "rt_has_fsgsbase"], __th_5);
    let __th_7 = xa_be_x64_emit(vec![10, 11, 0], __th_6);
    let __th_8 = xa_be_x64_emit(vec![5, "e", lpost], __th_7);
    let __th_9 = xa_be_x64_emit(vec![178, 10], __th_8);
    let __th_10 = xa_be_x64_emit(vec![7, ldone], __th_9);
    let __th_11 = xa_be_x64_emit(vec![0, lpost], __th_10);
    let __th_12 = xa_be_x64_emit(vec![3, 4, al_wrap((fp_off + 24)), 0], __th_11);
    let __th_13 = xa_be_x64_emit(vec![4, 0, 158], __th_12);
    let __th_14 = xa_be_x64_emit(vec![4, 7, 4097], __th_13);
    let __th_15 = xa_be_x64_emit(vec![1, 6, 10], __th_14);
    let __th_16 = xa_be_x64_emit(vec![53], __th_15);
    let __th_17 = xa_be_x64_emit(vec![2, 0, 4, al_wrap((fp_off + 24))], __th_16);
    xa_be_x64_emit(vec![0, ldone], __th_17)
}

/// Lower call.ext for target descriptor td: combined 16B frame (shadow + stack args + FP-segment node),
/// bypassing gs: save/restore under tc-r15 (Win64 and Android x86-64). Standalone --out-obj SysV skips both swaps
/// while the startup host gs: (TC[70032]) is 0 and swaps whenever it is non-zero, matching xa-be-x64-emit-call-ext.
pub fn xa_be_x64_emit_call_ext_td(dsts: Val, args: Val, loc_map: Val, vmap: Val, fr: Val, valtbl: Val, data_map: Val, td: Val, st: Val) -> Val {
    let c_name = xa_air_v_callee_name(args);
    let nfixed = xa_air_v_op_arg1(nth(1, args));
    let cargs = tail(tail(args));
    let win64_p = (if (!td.is_none()) { xa_tgt_win64_abi_p(td) } else { None });
    let tc_r15_p = (if (!td.is_none()) { xa_tgt_tc_r15_p(td) } else { None });
    let cls_r = xa_be_x64_classify_c_args_loop(cargs, valtbl, win64_p, 0, 0, 0, 0, None);
    let items = head(cls_r);
    let meta = tail(cls_r);
    let nf = nth(1, meta);
    let spill_bytes = nth(2, meta);
    let cmod = nth(2, st);
    let lib_p = (if (!cmod.is_none()) { xa_cmod_lib_mode_p(cmod) } else { None });
    let out_obj_p = (if (!cmod.is_none()) { xa_cmod_out_obj_p(cmod) } else { None });
    let swap_gs_p = if al_truthy(&((if al_truthy(&(lib_p)) { lib_p } else { out_obj_p }))) {
        (!al_truthy(&(tc_r15_p)))
    } else {
        None
    };
    let zero_skip_p = (if al_truthy(&(swap_gs_p)) { (!al_truthy(&(lib_p))) } else { None });
    if (xa_list_len(cargs) > 16) {
        panic!("{}", concat("x64 call.ext exceeds 16-parameter FFI v2 limit: ", c_name));
    } else if ((!al_truthy(&(win64_p))) && (!al_truthy(&(tc_r15_p))) && (spill_bytes == 0)) {
        xa_be_x64_emit_call_ext(dsts, args, loc_map, vmap, fr, valtbl, data_map, st)
    } else {
        let shadow_bytes = (if al_truthy(&(win64_p)) { 32 } else { 0 });
        let fp_off = al_wrap((shadow_bytes + spill_bytes));
        let fp_seg_bytes = (if al_truthy(&(swap_gs_p)) { 32 } else { 16 });
        let raw_tot = al_wrap((fp_off + fp_seg_bytes));
        let tot = (if ((raw_tot & 15) == 0) { raw_tot } else { al_wrap((raw_tot + 8)) });
        let st1 = xa_be_x64_emit(vec![12, 4, tot], st);
        let st2 = xa_be_x64_store_c_stack_args(items, shadow_bytes, loc_map, vmap, fr, data_map, st1);
        let st3 = xa_be_x64_emit_c_reg_args(items, win64_p, nfixed, loc_map, vmap, fr, data_map, st2);
        if al_truthy(&(swap_gs_p)) {
            let lpre_r = xa_be_x64_new_lbl(".Lext_prctl_pre_", st3);
            let lpre = head(lpre_r);
            let lcall_r = xa_be_x64_new_lbl(".Lext_call_", tail(lpre_r));
            let lcall = head(lcall_r);
            let lpost_r = xa_be_x64_new_lbl(".Lext_prctl_post_", tail(lcall_r));
            let lpost = head(lpost_r);
            let ldone_r = xa_be_x64_new_lbl(".Lext_done_", tail(lpost_r));
            let ldone = head(ldone_r);
            let st4 = {
                let __th_1 = tail(ldone_r);
                let __th_2 = xa_be_x64_emit(vec![70, 11, 70056], __th_1);
                let __th_3 = xa_be_x64_emit(vec![3, 4, fp_off, 11], __th_2);
                let __th_4 = xa_be_x64_emit(vec![3, 4, al_wrap((fp_off + 8)), 5], __th_3);
                let __th_5 = xa_be_x64_emit(vec![14, 11, 4, fp_off], __th_4);
                let __th_6 = xa_be_x64_emit(vec![71, 70056, 11], __th_5);
                let __th_7 = xa_be_x64_emit(vec![71, 70016, 12], __th_6);
                let __th_8 = xa_be_x64_emit(vec![71, 70024, 13], __th_7);
                xa_be_x64_emit_ext_gs_pre(fp_off, zero_skip_p, lpre, lcall, __th_8)
            };
            let st5 = (if (nfixed > 0) { xa_be_x64_emit(vec![4, 0, nf], st4) } else { st4 });
            let st6 = {
                let __th_1 = st5;
                let __th_2 = xa_be_x64_emit(vec![9, c_name], __th_1);
                let __th_3 = xa_be_x64_emit_ext_gs_post(fp_off, zero_skip_p, lpost, ldone, __th_2);
                let __th_4 = xa_be_x64_emit(vec![70, 12, 70016], __th_3);
                let __th_5 = xa_be_x64_emit(vec![70, 13, 70024], __th_4);
                let __th_6 = xa_be_x64_emit(vec![2, 11, 4, fp_off], __th_5);
                let __th_7 = xa_be_x64_emit(vec![71, 70056, 11], __th_6);
                xa_be_x64_emit(vec![11, 4, tot], __th_7)
            };
            xa_be_x64_emit_recv_c_ret(dsts, loc_map, vmap, fr, st6)
        } else {
            let st4 = {
                let __th_1 = st3;
                let __th_2 = xa_be_x64_emit(vec![70, 11, 70056], __th_1);
                let __th_3 = xa_be_x64_emit(vec![3, 4, fp_off, 11], __th_2);
                let __th_4 = xa_be_x64_emit(vec![3, 4, al_wrap((fp_off + 8)), 5], __th_3);
                let __th_5 = xa_be_x64_emit(vec![14, 11, 4, fp_off], __th_4);
                let __th_6 = xa_be_x64_emit(vec![71, 70056, 11], __th_5);
                let __th_7 = xa_be_x64_emit(vec![71, 70016, 12], __th_6);
                xa_be_x64_emit(vec![71, 70024, 13], __th_7)
            };
            let st5 = if ((!al_truthy(&(win64_p))) && (nfixed > 0)) {
                xa_be_x64_emit(vec![4, 0, nf], st4)
            } else {
                st4
            };
            let st6 = {
                let __th_1 = st5;
                let __th_2 = xa_be_x64_emit(vec![9, c_name], __th_1);
                let __th_3 = xa_be_x64_emit(vec![70, 12, 70016], __th_2);
                let __th_4 = xa_be_x64_emit(vec![70, 13, 70024], __th_3);
                let __th_5 = xa_be_x64_emit(vec![2, 11, 4, fp_off], __th_4);
                let __th_6 = xa_be_x64_emit(vec![71, 70056, 11], __th_5);
                xa_be_x64_emit(vec![11, 4, tot], __th_6)
            };
            xa_be_x64_emit_recv_c_ret(dsts, loc_map, vmap, fr, st6)
        }
    }
}

/// Lower call.ext: flush hp/hl, chain FP-segment node on stack into TC[70056], swap host gs: in --out-obj/--lib mode,
/// call external C symbol with SysV 16B alignment, then restore gs:, hp/hl, and TC[70056]. A standalone --out-obj
/// skips both swaps while the host gs saved at startup (TC[70032]) is 0, the glibc default: C code that never set gs
/// does not read it, and the two wrgsbase (or arch_prctl syscalls) would otherwise cost every call 35 to 500 ns.
pub fn xa_be_x64_emit_call_ext(dsts: Val, args: Val, loc_map: Val, vmap: Val, fr: Val, valtbl: Val, data_map: Val, st: Val) -> Val {
    let c_name = xa_air_v_callee_name(args);
    let nfixed = xa_air_v_op_arg1(nth(1, args));
    let cargs = tail(tail(args));
    let cnts = xa_be_x64_count_c_args(cargs, valtbl, 0, 0);
    let ng = head(cnts);
    let nf = tail(cnts);
    let cmod = nth(2, st);
    let lib_p = (if (!cmod.is_none()) { xa_cmod_lib_mode_p(cmod) } else { None });
    let swap_gs_p = if al_truthy(&(lib_p)) {
        lib_p
    } else {
        (if (!cmod.is_none()) { xa_cmod_out_obj_p(cmod) } else { None })
    };
    let zero_skip_p = (if al_truthy(&(swap_gs_p)) { (!al_truthy(&(lib_p))) } else { None });
    if ((ng > 6) || (nf > 8)) {
        panic!("{}", concat("x64 call.ext exceeds v1 register-only C-ABI limit (max 6 GPR, 8 FPR): ", c_name));
    } else {
        let st1 = xa_be_x64_emit_fixed_args_setup(cargs, None, valtbl, loc_map, vmap, fr, data_map, st);
        if al_truthy(&(swap_gs_p)) {
            let lpre_r = xa_be_x64_new_lbl(".Lext_prctl_pre_", st1);
            let lpre = head(lpre_r);
            let lcall_r = xa_be_x64_new_lbl(".Lext_call_", tail(lpre_r));
            let lcall = head(lcall_r);
            let lpost_r = xa_be_x64_new_lbl(".Lext_prctl_post_", tail(lcall_r));
            let lpost = head(lpost_r);
            let ldone_r = xa_be_x64_new_lbl(".Lext_done_", tail(lpost_r));
            let ldone = head(ldone_r);
            let st2 = {
                let __th_1 = tail(ldone_r);
                let __th_2 = xa_be_x64_emit(vec![12, 4, 32], __th_1);
                let __th_3 = xa_be_x64_emit(vec![70, 11, 70056], __th_2);
                let __th_4 = xa_be_x64_emit(vec![3, 4, 0, 11], __th_3);
                let __th_5 = xa_be_x64_emit(vec![3, 4, 8, 5], __th_4);
                let __th_6 = xa_be_x64_emit(vec![71, 70056, 4], __th_5);
                let __th_7 = xa_be_x64_emit(vec![71, 70016, 12], __th_6);
                let __th_8 = xa_be_x64_emit(vec![71, 70024, 13], __th_7);
                xa_be_x64_emit_ext_gs_pre(0, zero_skip_p, lpre, lcall, __th_8)
            };
            let st3 = (if (nfixed > 0) { xa_be_x64_emit(vec![4, 0, nf], st2) } else { st2 });
            let st4 = {
                let __th_1 = st3;
                let __th_2 = xa_be_x64_emit(vec![9, c_name], __th_1);
                let __th_3 = xa_be_x64_emit_ext_gs_post(0, zero_skip_p, lpost, ldone, __th_2);
                let __th_4 = xa_be_x64_emit(vec![70, 12, 70016], __th_3);
                let __th_5 = xa_be_x64_emit(vec![70, 13, 70024], __th_4);
                let __th_6 = xa_be_x64_emit(vec![2, 11, 4, 0], __th_5);
                let __th_7 = xa_be_x64_emit(vec![71, 70056, 11], __th_6);
                xa_be_x64_emit(vec![11, 4, 32], __th_7)
            };
            xa_be_x64_emit_recv_c_ret(dsts, loc_map, vmap, fr, st4)
        } else {
            let st2 = {
                let __th_1 = st1;
                let __th_2 = xa_be_x64_emit(vec![12, 4, 16], __th_1);
                let __th_3 = xa_be_x64_emit(vec![70, 11, 70056], __th_2);
                let __th_4 = xa_be_x64_emit(vec![3, 4, 0, 11], __th_3);
                let __th_5 = xa_be_x64_emit(vec![3, 4, 8, 5], __th_4);
                let __th_6 = xa_be_x64_emit(vec![71, 70056, 4], __th_5);
                let __th_7 = xa_be_x64_emit(vec![71, 70016, 12], __th_6);
                xa_be_x64_emit(vec![71, 70024, 13], __th_7)
            };
            let st3 = (if (nfixed > 0) { xa_be_x64_emit(vec![4, 0, nf], st2) } else { st2 });
            let st4 = {
                let __th_1 = st3;
                let __th_2 = xa_be_x64_emit(vec![9, c_name], __th_1);
                let __th_3 = xa_be_x64_emit(vec![70, 12, 70016], __th_2);
                let __th_4 = xa_be_x64_emit(vec![70, 13, 70024], __th_3);
                let __th_5 = xa_be_x64_emit(vec![2, 11, 4, 0], __th_4);
                let __th_6 = xa_be_x64_emit(vec![71, 70056, 11], __th_5);
                xa_be_x64_emit(vec![11, 4, 16], __th_6)
            };
            xa_be_x64_emit_recv_c_ret(dsts, loc_map, vmap, fr, st4)
        }
    }
}

/// `l.fmin` / `l.fmax` (exact `(a < b) ? a : b` / `(a > b) ? a : b`, the branchless f64 select the AIR-L pass
/// xa-air-opt-l-fminmax-fn fuses) as scalar `minsd` / `maxsd` (MIR 184 / 185) with `a` in the destination: SSE2
/// returns the second operand on NaN and on equal (signed-zero) operands, which is that select bit-for-bit. Not
/// commutative, so a `b` living in the destination register goes through a temp (xa-be-x64-emit-xmm-binop-ex).
pub fn xa_be_x64_emit_fminmax(opstr: Val, d0_xloc: Val, args: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    xa_be_x64_emit_xmm_binop_ex(
        (if (opstr == "l.fmin") { 184 } else { 185 }),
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
}

