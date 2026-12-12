// [Alien pure view (rust) | 164 fns, 0 structs | 0 effectful]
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
fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } } // first non-nil operand
fn al_vec_ref<T: Clone>(v: impl AsRef<[T]>, i: i64) -> T { let s = v.as_ref(); let k = if i < 0 { (s.len() as i64) + i } else { i }; s[k as usize].clone() }
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Marks all vregs participating in a block's edge copies as cross-block so the fast allocator assigns them slots.
pub fn xa_air_ra_fast_mark_ecs(ecs: Val, cross_m: Val) -> Val {
    if ecs.is_none() {
        cross_m
    } else {
        let pairs = nth(1, head(ecs));
        xa_air_ra_fast_mark_ecs(tail(ecs), xa_air_ra_fast_mark_ec_pairs(pairs, cross_m))
    }
}

/// Adds both destination and source vregs of edge-copy pairs into the cross-block spill map.
pub fn xa_air_ra_fast_mark_ec_pairs(pairs: Val, cross_m: Val) -> Val {
    if pairs.is_none() {
        cross_m
    } else {
        let p = head(pairs);
        let cm1 = map_put(map_put(cross_m, tail(p), true), head(p), true);
        xa_air_ra_fast_mark_ec_pairs(tail(pairs), cm1)
    }
}

/// Single-pass O(N) use scanner detecting cross-block, safepoint-crossing, and call-crossing vregs without liveness fixpoint.
pub fn xa_air_ra_fast_scan_uses(uses: Val, ipos: Val, bid: Val, sp_cnt: Val, call_cnt: Val, def_blk: Val, cross_m: Val, sp_cross_m: Val, call_cross_m: Val, def_sp_m: Val, def_call_m: Val, fixed_m: Val, spans: Val) -> Val {
    if uses.is_none() {
        vec![cross_m, sp_cross_m, call_cross_m, fixed_m, spans]
    } else {
        let u = head(uses);
        let vid = u[1];
        let con = u[2];
        let db = def_blk.get(vid);
        let cross_p = (db.is_none() || (!(db == bid)));
        let cm1 = (if al_truthy(&(cross_p)) { map_put(cross_m, vid, true) } else { cross_m });
        let dsp = def_sp_m.get(vid);
        let dc = def_call_m.get(vid);
        let spm1 = (if ((!dsp.is_none()) && (sp_cnt > dsp)) { map_put(sp_cross_m, vid, true) } else { sp_cross_m });
        let clm1 = if ((!dc.is_none()) && (call_cnt > dc)) {
            map_put(call_cross_m, vid, true)
        } else {
            call_cross_m
        };
        let fm1 = if (pairp(con) && al_eq(head(con), sym("fixed")) && (!fixed_m.contains_key(vid))) {
            map_put(fixed_m, vid, nth(1, con))
        } else {
            fixed_m
        };
        let sp1 = xa_air_ra_iv_extend_span(vid, ipos, spans);
        xa_air_ra_fast_scan_uses(tail(uses), ipos, bid, sp_cnt, call_cnt, def_blk, cm1, spm1, clm1, def_sp_m, def_call_m, fm1, sp1)
    }
}

/// Single-pass O(N) def scanner recording defining block, safepoint/call counters, arena region, and non-SSA redefinitions.
pub fn xa_air_ra_fast_scan_defs(defs: Val, ipos: Val, bid: Val, sp_cnt: Val, call_cnt: Val, cur_rid: Val, def_blk: Val, cross_m: Val, def_sp_m: Val, def_call_m: Val, arena_m: Val, fixed_m: Val, spans: Val) -> Val {
    if defs.is_none() {
        vec![def_blk, cross_m, def_sp_m, def_call_m, arena_m, fixed_m, spans]
    } else {
        let d = head(defs);
        let vid = d[1];
        let con = d[2];
        let dpos = (if al_eq(con, sym("early")) { ipos } else { al_wrap((ipos + 1)) });
        let cm1 = (if def_blk.contains_key(vid) { map_put(cross_m, vid, true) } else { cross_m });
        let db1 = map_put(def_blk, vid, bid);
        let dsp1 = map_put(def_sp_m, vid, sp_cnt);
        let dc1 = map_put(def_call_m, vid, call_cnt);
        let am1 = (if (!cur_rid.is_none()) { map_put(arena_m, vid, cur_rid) } else { arena_m });
        let fm1 = if (pairp(con) && al_eq(head(con), sym("fixed")) && (!fixed_m.contains_key(vid))) {
            map_put(fixed_m, vid, nth(1, con))
        } else {
            fixed_m
        };
        let sp1 = xa_air_ra_iv_extend_span(vid, dpos, spans);
        xa_air_ra_fast_scan_defs(tail(defs), ipos, bid, sp_cnt, call_cnt, cur_rid, db1, cm1, dsp1, dc1, am1, fm1, sp1)
    }
}

/// Scans one block's instructions in O(N) to gather spans, crossing flags, flag ranges, safepoints, calls, and arena exits.
pub fn xa_air_ra_fast_scan_insts(minsts: Val, i: Val, n: Val, blk_start: Val, bid: Val, id_map: Val, sp_cnt: Val, call_cnt: Val, astk: Val, flag_open: Val, def_blk: Val, cross_m: Val, sp_cross_m: Val, call_cross_m: Val, def_sp_m: Val, def_call_m: Val, arena_m: Val, fixed_m: Val, spans: Val, fr_acc: Val, sp_acc: Val, call_acc: Val, clob_acc: Val, ae_acc: Val, fclob_acc: Val) -> Val {
    if (i >= n) {
        let blk_end = al_wrap((blk_start + al_wrap((2 * al_wrap((n + 1))))));
        let fr_acc1 = (if flag_open.is_none() { fr_acc } else { cons(cons(flag_open, blk_end), fr_acc) });
        vec![
            blk_end,
            def_blk,
            cross_m,
            sp_cross_m,
            call_cross_m,
            def_sp_m,
            def_call_m,
            arena_m,
            fixed_m,
            spans,
            fr_acc1,
            sp_acc,
            call_acc,
            clob_acc,
            ae_acc,
            fclob_acc
        ]
    } else {
        let ipos = al_wrap((blk_start + al_wrap((2 * al_wrap((i + 1))))));
        let mi = al_vec_ref(minsts, i);
        let uses = mi[1];
        let defs = mi[2];
        let clobs = mi[3];
        let fl = mi[4];
        let tcall_p = (if ((fl & 3) == 0) { None } else { xa_air_v_tailcall_op_p(mi[0]) });
        let sp_p = ((!al_truthy(&(tcall_p))) && (!((fl & 1) == 0)));
        let call_p = ((!al_truthy(&(tcall_p))) && (!((fl & 2) == 0)));
        let fdef_p = (!((fl & 4) == 0));
        let fuse_p = (!((fl & 8) == 0));
        let aenter_p = (!((fl & 16) == 0));
        let aexit_p = (!((fl & 32) == 0));
        let fclob_acc1 = if ((!flag_open.is_none()) &&
                (!al_truthy(&(fuse_p))) &&
                (al_truthy(&(fdef_p)) ||
                    al_truthy(&(call_p)) ||
                    al_truthy(&(xa_air_ra_in_list_p("flags", clobs))))) {
            cons(ipos, fclob_acc)
        } else {
            fclob_acc
        };
        let fr_acc1 = if (al_truthy(&(fuse_p)) && (!flag_open.is_none())) {
            cons(cons(flag_open, ipos), fr_acc)
        } else {
            fr_acc
        };
        let flag_open1 = (if al_truthy(&(fdef_p)) { ipos } else { (if al_truthy(&(fuse_p)) { None } else { flag_open }) });
        let ur = xa_air_ra_fast_scan_uses(uses, ipos, bid, sp_cnt, call_cnt, def_blk, cross_m, sp_cross_m, call_cross_m, def_sp_m, def_call_m, fixed_m, spans);
        let cross1 = nth(0, ur);
        let sp_cross1 = nth(1, ur);
        let call_cross1 = nth(2, ur);
        let fixed1 = nth(3, ur);
        let spans1 = nth(4, ur);
        let sp_cnt1 = (if al_truthy(&(sp_p)) { al_wrap((sp_cnt + 1)) } else { sp_cnt });
        let call_cnt1 = (if al_truthy(&(call_p)) { al_wrap((call_cnt + 1)) } else { call_cnt });
        let closing_rid = (if (al_truthy(&(aexit_p)) && pairp(astk)) { head(astk) } else { None });
        let astk_after_exit = (if (al_truthy(&(aexit_p)) && pairp(astk)) { tail(astk) } else { astk });
        let def_rid = (if pairp(astk_after_exit) { head(astk_after_exit) } else { None });
        let dr = xa_air_ra_fast_scan_defs(defs, ipos, bid, sp_cnt1, call_cnt1, def_rid, def_blk, cross1, def_sp_m, def_call_m, arena_m, fixed1, spans1);
        let def_blk1 = nth(0, dr);
        let cross2 = nth(1, dr);
        let def_sp1 = nth(2, dr);
        let def_call1 = nth(3, dr);
        let arena1 = nth(4, dr);
        let fixed2 = nth(5, dr);
        let spans2 = nth(6, dr);
        let astk_next = if al_truthy(&(aenter_p)) {
            {
                let rid0 = id_map.get(xa_air_ra_arena_id_key(bid, i));
                cons((if rid0.is_none() { 1 } else { rid0 }), astk_after_exit)
            }
        } else {
            astk_after_exit
        };
        let sp_acc1 = (if al_truthy(&(sp_p)) { cons(ipos, sp_acc) } else { sp_acc });
        let call_acc1 = (if al_truthy(&(call_p)) { cons(ipos, call_acc) } else { call_acc });
        let clob_acc1 = (if clobs.is_none() { clob_acc } else { cons(cons(ipos, clobs), clob_acc) });
        let ae_acc1 = if al_truthy(&(aexit_p)) {
            cons(vec![ipos, xa_air_ra_liv_opnds_vids(defs, None), closing_rid], ae_acc)
        } else {
            ae_acc
        };
        xa_air_ra_fast_scan_insts(minsts, al_wrap((i + 1)), n, blk_start, bid, id_map, sp_cnt1, call_cnt1, astk_next, flag_open1, def_blk1, cross2, sp_cross1, call_cross1, def_sp1, def_call1, arena1, fixed2, spans2, fr_acc1, sp_acc1, call_acc1, clob_acc1, ae_acc1, fclob_acc1)
    }
}

/// Marks block parameters as cross-block (forcing dedicated slots) and records their entry spans and arena region.
pub fn xa_air_ra_fast_scan_params(params: Val, bid: Val, sp_cnt: Val, call_cnt: Val, blk_start: Val, in_rid: Val, def_blk: Val, cross_m: Val, def_sp_m: Val, def_call_m: Val, arena_m: Val, spans: Val) -> Val {
    if params.is_none() {
        vec![def_blk, cross_m, def_sp_m, def_call_m, arena_m, spans]
    } else {
        let vid = head(params);
        let sp1 = xa_air_ra_iv_extend_span(
            vid,
            blk_start,
            xa_air_ra_iv_extend_span(vid, al_wrap((blk_start + 1)), spans)
        );
        xa_air_ra_fast_scan_params(tail(params), bid, sp_cnt, call_cnt, blk_start, in_rid, map_put(def_blk, vid, bid), map_put(cross_m, vid, true), map_put(def_sp_m, vid, sp_cnt), map_put(def_call_m, vid, call_cnt), (if (!in_rid.is_none()) { map_put(arena_m, vid, in_rid) } else { arena_m }), sp1)
    }
}

/// Walks blocks in RPO order to collect all single-pass metadata needed by the O(N) fast allocator.
pub fn xa_air_ra_fast_scan_blks(blks: Val, ord: Val, id_map: Val, arena_in: Val, cur_pos: Val, def_blk: Val, cross_m: Val, sp_cross_m: Val, call_cross_m: Val, def_sp_m: Val, def_call_m: Val, arena_m: Val, fixed_m: Val, spans: Val, fr_acc: Val, sp_acc: Val, call_acc: Val, clob_acc: Val, ae_acc: Val, fclob_acc: Val, blk_spans: Val) -> Val {
    if ord.is_none() {
        vec![
            def_blk,
            cross_m,
            sp_cross_m,
            call_cross_m,
            arena_m,
            fixed_m,
            spans,
            reverse(fr_acc),
            reverse(sp_acc),
            reverse(call_acc),
            reverse(clob_acc),
            reverse(ae_acc),
            reverse(fclob_acc),
            blk_spans
        ]
    } else {
        let bid = head(ord);
        let blk = al_vec_ref(blks, bid);
        let blk_start = cur_pos;
        let astk = arena_in.get(bid);
        let in_rid = (if pairp(astk) { head(astk) } else { None });
        let pr = xa_air_ra_fast_scan_params(blk[3], bid, 0, 0, blk_start, in_rid, def_blk, cross_m, def_sp_m, def_call_m, arena_m, spans);
        let cm1 = xa_air_ra_fast_mark_ecs(blk[6], nth(1, pr));
        let minsts = blk[4];
        let ir = xa_air_ra_fast_scan_insts(minsts, 0, minsts.len(), blk_start, bid, id_map, 0, 0, astk, None, nth(0, pr), cm1, sp_cross_m, call_cross_m, nth(2, pr), nth(3, pr), nth(4, pr), fixed_m, nth(5, pr), fr_acc, sp_acc, call_acc, clob_acc, ae_acc, fclob_acc);
        let blk_end = nth(0, ir);
        let bs1 = map_put(blk_spans, bid, cons(blk_start, blk_end));
        xa_air_ra_fast_scan_blks(blks, tail(ord), id_map, arena_in, blk_end, nth(1, ir), nth(2, ir), nth(3, ir), nth(4, ir), nth(5, ir), nth(6, ir), nth(7, ir), nth(8, ir), nth(9, ir), nth(10, ir), nth(11, ir), nth(12, ir), nth(13, ir), nth(14, ir), nth(15, ir), bs1)
    }
}

/// Pops the next unclobbered local scratch/FP register from a block's per-block register pool.
pub fn xa_air_ra_fast_pick_local(pool: Val, s: Val, e: Val, clob_map: Val) -> Val {
    if pool.is_none() {
        None
    } else {
        let r = head(pool);
        if al_truthy(&(xa_air_ra_reg_clobbered_p(r, s, e, clob_map))) {
            xa_air_ra_fast_pick_local(tail(pool), s, e, clob_map)
        } else {
            cons(r, tail(pool))
        }
    }
}

/// Assigns dedicated spill slots to cross-block/safepoint/call vregs and unique per-block scratch/FP regs to block-local vregs.
pub fn xa_air_ra_fast_assign_safe(vregs: Val, i: Val, n: Val, target: Val, cross_m: Val, sp_cross_m: Val, call_cross_m: Val, arena_m: Val, fixed_m: Val, spans: Val, def_blk: Val, clob_map: Val, allow_gc_p: Val, loc_map: Val, gc_next: Val, raw_next: Val, raw_sizes: Val, iv_acc: Val, blk_pools: Val) -> Val {
    if (i >= n) {
        vec![loc_map, gc_next, raw_next, raw_sizes, reverse(iv_acc)]
    } else {
        let vr = al_vec_ref(vregs, i);
        let vid = vr[0];
        let rep = vr[2];
        let rk = xa_air_ra_rep_kind(rep);
        let sph = spans.get(vid);
        let s = (if sph.is_none() { -1 } else { head(sph) });
        let e = (if sph.is_none() { -1 } else { tail(sph) });
        let cross_blk_p = cross_m.contains_key(vid);
        let cross_sp_p = (if al_truthy(&(cross_blk_p)) { cross_blk_p } else { sp_cross_m.contains_key(vid) });
        let cross_call_p = (if al_truthy(&(cross_blk_p)) { cross_blk_p } else { call_cross_m.contains_key(vid) });
        let ab_rid = arena_m.get(vid);
        let fixed = fixed_m.get(vid);
        let iv = vec![vid, rep, s, e, cross_sp_p, cross_call_p, fixed, None, ab_rid, cross_blk_p, None, sym("span")];
        let my_blk0 = def_blk.get(vid);
        let my_blk = (if my_blk0.is_none() { -1 } else { my_blk0 });
        let ph = blk_pools.get(my_blk);
        let lscr = (if ph.is_none() { xa_air_ra_tgt_scratch(target) } else { head(ph) });
        let lfp = (if ph.is_none() { xa_air_ra_tgt_fp(target) } else { tail(ph) });
        if (al_truthy(&(cross_blk_p)) || al_truthy(&(cross_sp_p)) || al_truthy(&(cross_call_p)) || (s < 0)) {
            if (al_truthy(&(allow_gc_p)) && al_eq(rk, sym("val"))) {
                xa_air_ra_fast_assign_safe(vregs, al_wrap((i + 1)), n, target, cross_m, sp_cross_m, call_cross_m, arena_m, fixed_m, spans, def_blk, clob_map, allow_gc_p, map_put(loc_map, vid, vec![sym("gc-slot"), gc_next]), al_wrap((gc_next + 1)), raw_next, raw_sizes, cons(iv, iv_acc), blk_pools)
            } else {
                let sz = (if al_eq(rk, sym("simd")) { 16 } else { 8 });
                xa_air_ra_fast_assign_safe(vregs, al_wrap((i + 1)), n, target, cross_m, sp_cross_m, call_cross_m, arena_m, fixed_m, spans, def_blk, clob_map, allow_gc_p, map_put(loc_map, vid, vec![sym("raw-slot"), raw_next]), gc_next, al_wrap((raw_next + 1)), map_put(raw_sizes, raw_next, sz), cons(iv, iv_acc), blk_pools)
            }
        } else if (al_eq(rk, sym("fp")) || al_eq(rk, sym("simd"))) {
            let pick = xa_air_ra_fast_pick_local(lfp, s, e, clob_map);
            if (!pick.is_none()) {
                xa_air_ra_fast_assign_safe(vregs, al_wrap((i + 1)), n, target, cross_m, sp_cross_m, call_cross_m, arena_m, fixed_m, spans, def_blk, clob_map, allow_gc_p, map_put(loc_map, vid, head(pick)), gc_next, raw_next, raw_sizes, cons(iv, iv_acc), map_put(blk_pools, my_blk, cons(lscr, tail(pick))))
            } else {
                let sz = (if al_eq(rk, sym("simd")) { 16 } else { 8 });
                xa_air_ra_fast_assign_safe(vregs, al_wrap((i + 1)), n, target, cross_m, sp_cross_m, call_cross_m, arena_m, fixed_m, spans, def_blk, clob_map, allow_gc_p, map_put(loc_map, vid, vec![sym("raw-slot"), raw_next]), gc_next, al_wrap((raw_next + 1)), map_put(raw_sizes, raw_next, sz), cons(iv, iv_acc), blk_pools)
            }
        } else {
            let pick = xa_air_ra_fast_pick_local(lscr, s, e, clob_map);
            if (!pick.is_none()) {
                xa_air_ra_fast_assign_safe(vregs, al_wrap((i + 1)), n, target, cross_m, sp_cross_m, call_cross_m, arena_m, fixed_m, spans, def_blk, clob_map, allow_gc_p, map_put(loc_map, vid, head(pick)), gc_next, raw_next, raw_sizes, cons(iv, iv_acc), map_put(blk_pools, my_blk, cons(tail(pick), lfp)))
            } else if (al_truthy(&(allow_gc_p)) && al_eq(rk, sym("val"))) {
                xa_air_ra_fast_assign_safe(vregs, al_wrap((i + 1)), n, target, cross_m, sp_cross_m, call_cross_m, arena_m, fixed_m, spans, def_blk, clob_map, allow_gc_p, map_put(loc_map, vid, vec![sym("gc-slot"), gc_next]), al_wrap((gc_next + 1)), raw_next, raw_sizes, cons(iv, iv_acc), blk_pools)
            } else {
                xa_air_ra_fast_assign_safe(vregs, al_wrap((i + 1)), n, target, cross_m, sp_cross_m, call_cross_m, arena_m, fixed_m, spans, def_blk, clob_map, allow_gc_p, map_put(loc_map, vid, vec![sym("raw-slot"), raw_next]), gc_next, al_wrap((raw_next + 1)), map_put(raw_sizes, raw_next, 8), cons(iv, iv_acc), blk_pools)
            }
        }
    }
}

/// Strict O(N) fallback/sandbox register allocator requiring no backward liveness iteration while preserving all GC/ABI invariants.
pub fn xa_air_ra_allocate_fast_opts(mfn: Val, target: Val, need_moves_p: Val) -> Val {
    let blks = mfn[3];
    let vregs = mfn[2];
    let order = xa_air_ra_lin_order(mfn);
    let acfg = xa_air_ra_compute_arena_cfg(blks, order);
    let id_map = head(acfg);
    let arena_in = tail(acfg);
    let scan = xa_air_ra_fast_scan_blks(blks, order, id_map, arena_in, 0, HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), None, None, None, None, None, None, HashMap::new());
    let def_blk = nth(0, scan);
    let cross_m = nth(1, scan);
    let sp_cross_m = nth(2, scan);
    let call_cross_m = nth(3, scan);
    let arena_m = nth(4, scan);
    let fixed_m = nth(5, scan);
    let spans = nth(6, scan);
    let fr_list = nth(7, scan);
    let sp_list = nth(8, scan);
    let call_list = nth(9, scan);
    let clob_list = nth(10, scan);
    let ae_list = nth(11, scan);
    let fclob_list = nth(12, scan);
    let blk_spans = nth(13, scan);
    let clob_map = xa_air_ra_build_clob_map(target, sp_list, call_list, clob_list);
    let csps = xa_air_ra_csp_positions(order, blks, blk_spans, None);
    let allow_gc_p = xa_air_ra_allow_gc_spill_p(mfn, true, sp_list);
    let ares = xa_air_ra_fast_assign_safe(vregs, 0, vregs.len(), target, cross_m, sp_cross_m, call_cross_m, arena_m, fixed_m, spans, def_blk, clob_map, allow_gc_p, HashMap::new(), 0, 0, HashMap::new(), None, HashMap::new());
    let ivs = nth(4, ares);
    let ivinfo = vec![
        sym("ra-ivinfo"),
        ivs,
        fr_list,
        sp_list,
        call_list,
        clob_list,
        ae_list,
        blk_spans,
        HashMap::new(),
        fclob_list,
        csps
    ];
    xa_air_ra_finalize_frame_and_res_opts(
        sym("fast"),
        mfn,
        target,
        order,
        ivinfo,
        ivs,
        nth(0, ares),
        nth(1, ares),
        nth(2, ares),
        nth(3, ares),
        None,
        need_moves_p
    )
}

/// Fast O(N) sandbox register allocator entry point with move-list generation enabled.
pub fn xa_air_ra_allocate_fast(mfn: Val, target: Val) -> Val {
    xa_air_ra_allocate_fast_opts(mfn, target, true)
}

/// Note: val in raw-slot is ONLY permitted when (not counted-p) (leaf/noalloc with zero safepoints & zero catch)
/// Raw values (raw-int/fp/simd) crossing EITHER safepoint OR call may NEVER use scratch or fp!
pub fn xa_air_ra_chk_loc_allowed_p(rk: Val, cross_sp: Val, cross_call: Val, counted_p: Val, loc: Val, target: Val) -> Val {
    if al_eq(rk, sym("val")) {
        if al_truthy(&(xa_air_ra_gc_slot_p(loc))) {
            counted_p
        } else if al_truthy(&(xa_air_ra_raw_slot_p(loc))) {
            (!al_truthy(&(counted_p)))
        } else if stringp(loc) {
            let cls = xa_air_ra_tgt_reg_class(target, loc);
            if al_eq(cls, sym("root")) {
                true
            } else if al_eq(cls, sym("scratch")) {
                ((!al_truthy(&(cross_sp))) && (!al_truthy(&(cross_call))))
            } else {
                None
            }
        } else {
            None
        }
    } else if al_eq(rk, sym("raw-int")) {
        if al_truthy(&(xa_air_ra_raw_slot_p(loc))) {
            true
        } else if al_truthy(&(xa_air_ra_gc_slot_p(loc))) {
            None
        } else if stringp(loc) {
            let cls = xa_air_ra_tgt_reg_class(target, loc);
            if al_eq(cls, sym("rawsave")) {
                true
            } else if al_eq(cls, sym("root")) {
                (!al_truthy(&(counted_p)))
            } else if al_eq(cls, sym("scratch")) {
                ((!al_truthy(&(cross_sp))) && (!al_truthy(&(cross_call))))
            } else {
                None
            }
        } else {
            None
        }
    } else if al_eq(rk, sym("fp")) {
        if al_truthy(&(xa_air_ra_raw_slot_p(loc))) {
            true
        } else if al_truthy(&(xa_air_ra_gc_slot_p(loc))) {
            None
        } else if stringp(loc) {
            let cls = xa_air_ra_tgt_reg_class(target, loc);
            if al_eq(cls, sym("fpsave")) {
                true
            } else if al_eq(cls, sym("fp")) {
                ((!al_truthy(&(cross_sp))) && (!al_truthy(&(cross_call))))
            } else {
                None
            }
        } else {
            None
        }
    } else if al_eq(rk, sym("simd")) {
        if al_truthy(&(xa_air_ra_raw_slot_p(loc))) {
            true
        } else if al_truthy(&(xa_air_ra_gc_slot_p(loc))) {
            None
        } else if stringp(loc) {
            let cls = xa_air_ra_tgt_reg_class(target, loc);
            (al_eq(cls, sym("fp")) && ((!al_truthy(&(cross_sp))) && (!al_truthy(&(cross_call)))))
        } else {
            None
        }
    } else {
        None
    }
}

/// Builds a set map of physical register names listed in `saved-roots` (unwrapping `(slot . reg)` pairs when counted).
pub fn xa_air_ra_chk_saved_roots_set(saved_roots: Val, counted_p: Val, m: Val) -> Val {
    if saved_roots.is_none() {
        m
    } else {
        let it = head(saved_roots);
        let r = (if (al_truthy(&(counted_p)) && pairp(it)) { tail(it) } else { it });
        xa_air_ra_chk_saved_roots_set(tail(saved_roots), counted_p, map_put(m, r, true))
    }
}

/// Verifies that every required callee-saved register (e.g. under `has-catch`) is present in the result's saved set.
pub fn xa_air_ra_chk_all_present(regs: Val, saved_m: Val, label: Val, errs: Val) -> Val {
    if regs.is_none() {
        errs
    } else {
        let r = head(regs);
        if (!saved_m.contains_key(r)) {
            xa_air_ra_chk_all_present(tail(regs), saved_m, label, cons(concat(label, concat(": missing saved reg ", r)), errs))
        } else {
            xa_air_ra_chk_all_present(tail(regs), saved_m, label, errs)
        }
    }
}

/// Verifies exact element-by-element agreement between the result's `loc-vec` and `loc-map`.
pub fn xa_air_ra_chk_loc_vec(vregs: Val, i: Val, n: Val, loc_vec: Val, loc_map: Val, errs: Val) -> Val {
    if (i >= n) {
        errs
    } else {
        let vid = (al_vec_ref(vregs, i))[0];
        let mloc = loc_map.get(vid);
        let vloc = al_vec_ref(loc_vec, i);
        if (mloc == vloc) {
            xa_air_ra_chk_loc_vec(vregs, al_wrap((i + 1)), n, loc_vec, loc_map, errs)
        } else {
            xa_air_ra_chk_loc_vec(vregs, al_wrap((i + 1)), n, loc_vec, loc_map, cons(concat("loc-vec mismatch at index ", i.to_string()), errs))
        }
    }
}

/// Audits every interval for completeness, R1/R2 legality, must-spill, R4 callee-save/GC-slot bounds, clobbers, and overlap buckets.
pub fn xa_air_ra_chk_ivs_loop(ivs: Val, loc_map: Val, target: Val, counted_p: Val, k_roots: Val, n_gc_slots: Val, saved_root_m: Val, saved_raw_m: Val, saved_fp_m: Val, clob_map: Val, buckets: Val, raw_sizes: Val, errs: Val) -> Val {
    if ivs.is_none() {
        vec![buckets, raw_sizes, errs]
    } else {
        let iv = head(ivs);
        let vid = iv[0];
        let rk = xa_air_ra_rep_kind(iv[1]);
        let s = iv[2];
        let e = iv[3];
        let cross_sp = iv[4];
        let cross_call = iv[5];
        let must_spill = iv[9];
        let loc = loc_map.get(vid);
        if loc.is_none() {
            xa_air_ra_chk_ivs_loop(tail(ivs), loc_map, target, counted_p, k_roots, n_gc_slots, saved_root_m, saved_raw_m, saved_fp_m, clob_map, buckets, raw_sizes, cons(concat("missing allocation for vreg ", vid.to_string()), errs))
        } else {
            let errs1 = if (stringp(loc) &&
                    (al_truthy(&(xa_air_ra_tgt_is_pinned_p(target, loc))) ||
                        al_truthy(&(xa_air_ra_tgt_is_reserved_p(target, loc))))) {
                cons(
                    concat("pinned/reserved reg assigned to vreg ", concat(vid.to_string(), concat(": ", loc))),
                    errs
                )
            } else {
                errs
            };
            let errs2 = if (!(al_truthy(&(xa_air_ra_chk_loc_allowed_p(rk, cross_sp, cross_call, counted_p, loc, target))))) {
                cons(
                    concat("R1/R2 violation on vreg ", concat(vid.to_string(), concat(" loc=", format_sexp(loc)))),
                    errs1
                )
            } else {
                errs1
            };
            let errs3 = if (al_truthy(&(must_spill)) && (!al_truthy(&(xa_air_ra_any_slot_p(loc))))) {
                cons(concat("catch handler live-in not spilled for vreg ", vid.to_string()), errs2)
            } else {
                errs2
            };
            let errs4 = if stringp(loc) {
                (if (al_truthy(&(xa_air_ra_tgt_is_root_p(target, loc))) && (!saved_root_m.contains_key(loc))) { cons(concat("R4 violation: used root reg not in saved-roots: ", loc), errs3) } else { (if (al_truthy(&(xa_air_ra_tgt_is_rawsave_p(target, loc))) && (!saved_raw_m.contains_key(loc))) { cons(concat("used rawsave reg not in saved-rawsave: ", loc), errs3) } else { (if (al_truthy(&(xa_air_ra_tgt_is_fpsave_p(target, loc))) && (!saved_fp_m.contains_key(loc))) { cons(concat("used fpsave reg not in saved-fpsave: ", loc), errs3) } else { errs3 }) }) })
            } else {
                errs3
            };
            let errs5 = if (al_truthy(&(xa_air_ra_gc_slot_p(loc))) &&
                    ((!al_truthy(&(counted_p))) || (nth(1, loc) < k_roots) || (nth(1, loc) >= n_gc_slots))) {
                cons(
                    concat("R4 violation: gc-slot out of range or collides with saved-roots: ", format_sexp(loc)),
                    errs4
                )
            } else {
                errs4
            };
            let errs6 = if (stringp(loc) && (s >= 0) && al_truthy(&(xa_air_ra_iv_clobbered_p(loc, iv, clob_map)))) {
                cons(concat("clobber violation on vreg ", concat(vid.to_string(), concat(" reg=", loc))), errs5)
            } else {
                errs5
            };
            let raw_sizes1 = if al_truthy(&(xa_air_ra_raw_slot_p(loc))) {
                {
                    let slot = nth(1, loc);
                    let sz = (if al_eq(rk, sym("simd")) { 16 } else { 8 });
                    let prev_sz0 = raw_sizes.get(slot);
                    let prev_sz = (if prev_sz0.is_none() { 0 } else { prev_sz0 });
                    if (sz > prev_sz) {
                        map_put(raw_sizes, slot, sz)
                    } else {
                        raw_sizes
                    }
                }
            } else {
                raw_sizes
            };
            let buckets1 = if ((s >= 0) && (!stringp(loc))) {
                {
                    let cur = buckets.get(loc);
                    map_put(buckets, loc, cons(iv, cur))
                }
            } else {
                buckets
            };
            xa_air_ra_chk_ivs_loop(tail(ivs), loc_map, target, counted_p, k_roots, n_gc_slots, saved_root_m, saved_raw_m, saved_fp_m, clob_map, buckets1, raw_sizes1, errs6)
        }
    }
}

/// Filters `act` down to intervals still unexpired at `s` (`end >= s`, order unimportant for set-wise checks).
// local
fn xa_air_ra_chk_act_live(act: Val, s: i64, acc: Val) -> Val {
    if act.is_none() {
        acc
    } else if (head(act)[3] >= s) {
        xa_air_ra_chk_act_live(tail(act), s, cons(head(act), acc))
    } else {
        xa_air_ra_chk_act_live(tail(act), s, acc)
    }
}

/// Checks `cur` (ranges `crs`) against every unexpired interval in `act` for exact range overlap on `loc`.
// local
fn xa_air_ra_chk_act_errs(act: Val, cur: Val, crs: Val, loc: Val, adj_m: Val, ccm: Val, errs: Val) -> Val {
    if act.is_none() {
        errs
    } else {
        let p = head(act);
        let ov = if al_truthy(&(xa_air_ra_ranges_meet_p(xa_air_ra_iv_ranges(p), crs))) {
            (
                (!((cur[2] == p[3]) && adj_m.contains_key(cons(cur[0], p[0])))) &&
                (!((!ccm.is_none()) && (xa_air_ra_chk_cls(cur[0], ccm) == xa_air_ra_chk_cls(p[0], ccm))))
            )
        } else {
            None
        };
        xa_air_ra_chk_act_errs(tail(act), cur, crs, loc, adj_m, ccm, if al_truthy(&(ov)) {
            cons(
                concat("overlap at loc ", concat(format_sexp(loc), concat(" between vregs ", concat(p[0].to_string(), concat(" and ", cur[0].to_string()))))),
                errs
            )
        } else {
            errs
        })
    }
}

/// Checks a location's start-sorted interval list for exact live-range overlaps (tolerating edge-copy touches and copy classes).
pub fn xa_air_ra_chk_bucket_sorted(sorted_ivs: Val, act: Val, loc: Val, adj_m: Val, ccm: Val, errs: Val) -> Val {
    if sorted_ivs.is_none() {
        errs
    } else {
        let cur = head(sorted_ivs);
        let act1 = xa_air_ra_chk_act_live(act, cur[2], None);
        let errs1 = xa_air_ra_chk_act_errs(act1, cur, xa_air_ra_iv_ranges(cur), loc, adj_m, ccm, errs);
        xa_air_ra_chk_bucket_sorted(tail(sorted_ivs), cons(cur, act1), loc, adj_m, ccm, errs1)
    }
}

/// Collects `(param . source)` pairs of every block's edge copies (self-copies skipped).
pub fn xa_air_ra_chk_adj_pairs(pairs: Val, m: Val) -> Val {
    if pairs.is_none() {
        m
    } else if (head(head(pairs)) == tail(head(pairs))) {
        xa_air_ra_chk_adj_pairs(tail(pairs), m)
    } else {
        xa_air_ra_chk_adj_pairs(tail(pairs), map_put(m, cons(head(head(pairs)), tail(head(pairs))), true))
    }
}

/// Builds the `(param . source)` edge-copy pair set over all blocks.
pub fn xa_air_ra_chk_adj_blks(blks: Val, i: Val, n: Val, m: Val) -> Val {
    if (i >= n) {
        m
    } else {
        xa_air_ra_chk_adj_blks(blks, al_wrap((i + 1)), n, xa_air_ra_chk_adj_ecs((al_vec_ref(blks, i))[6], m))
    }
}

/// Adds one block's edge-copy lists to the pair set.
pub fn xa_air_ra_chk_adj_ecs(ecs: Val, m: Val) -> Val {
    if ecs.is_none() {
        m
    } else {
        xa_air_ra_chk_adj_ecs(tail(ecs), xa_air_ra_chk_adj_pairs(nth(1, head(ecs)), m))
    }
}

/// Runs non-overlap verification across every physical register and stack slot bucket.
pub fn xa_air_ra_chk_all_buckets(keys: Val, buckets: Val, adj_m: Val, ccm: Val, errs: Val) -> Val {
    if keys.is_none() {
        errs
    } else {
        let loc = head(keys);
        let sorted = xa_air_ra_sort(buckets.get(loc), sym("iv-start"));
        xa_air_ra_chk_all_buckets(tail(keys), buckets, adj_m, ccm, xa_air_ra_chk_bucket_sorted(sorted, None, loc, adj_m, ccm, errs))
    }
}

/// Verifies that counted-frame `saved-roots` occupy contiguous GC slot indices `0..k-1` in order.
pub fn xa_air_ra_chk_saved_root_slots_order(saved_roots: Val, idx: Val, errs: Val) -> Val {
    if saved_roots.is_none() {
        errs
    } else {
        let it = head(saved_roots);
        if (pairp(it) && (head(it) == idx)) {
            xa_air_ra_chk_saved_root_slots_order(tail(saved_roots), al_wrap((idx + 1)), errs)
        } else {
            xa_air_ra_chk_saved_root_slots_order(tail(saved_roots), al_wrap((idx + 1)), cons(concat("R4 violation: saved-root slot mismatch at index ", idx.to_string()), errs))
        }
    }
}

/// Verifies that every pre/post move emitted inside a live hardware condition-flag range is marked `mov-noflags`.
pub fn xa_air_ra_chk_moves_flags(moves: Val, flag_ranges: Val, errs: Val) -> Val {
    if moves.is_none() {
        errs
    } else {
        let mv = head(moves);
        let pos = nth(0, mv);
        let kind = nth(2, mv);
        let in_fl_flag = nth(5, mv);
        let flav = nth(6, mv);
        let is_pre = (al_eq(kind, sym("reload")) || (al_eq(kind, sym("fixup-in")) || al_eq(kind, sym("tied-copy"))));
        let need_noflags = if al_truthy(&(is_pre)) {
            xa_air_ra_in_flag_pre_p(pos, flag_ranges)
        } else {
            xa_air_ra_in_flag_post_p(pos, flag_ranges)
        };
        if (al_truthy(&(need_noflags)) &&
            ((!al_truthy(&(in_fl_flag))) || (!(al_eq(flav, sym("mov-noflags")))))) {
            xa_air_ra_chk_moves_flags(tail(moves), flag_ranges, cons(concat("flag-liveness violation at pos ", pos.to_string()), errs))
        } else {
            xa_air_ra_chk_moves_flags(tail(moves), flag_ranges, errs)
        }
    }
}

/// Reports any MIR instruction recorded as illegally clobbering hardware flags inside an open flag-live range.
pub fn xa_air_ra_chk_flag_clobs(fclobs: Val, errs: Val) -> Val {
    if fclobs.is_none() {
        errs
    } else {
        xa_air_ra_chk_flag_clobs(tail(fclobs), cons(
            concat("flag-clobbering MIR op inside flag-live range at pos ", head(fclobs).to_string()),
            errs
        ))
    }
}

/// Index moves by (list pos vid kind) for O(1) lookup of fixup-in / fixup-out / tied-copy
pub fn xa_air_ra_chk_index_moves(moves: Val, m: Val) -> Val {
    if moves.is_none() {
        m
    } else {
        let mv = head(moves);
        let k = vec![nth(0, mv), nth(1, mv), nth(2, mv)];
        xa_air_ra_chk_index_moves(tail(moves), map_put(m, k, mv))
    }
}

/// Verifies that every fixed-register use constraint is either directly satisfied or backed by a matching `fixup-in` move.
pub fn xa_air_ra_chk_inst_uses_con(uses: Val, ipos: Val, loc_map: Val, mv_map: Val, errs: Val) -> Val {
    if uses.is_none() {
        errs
    } else {
        let u = head(uses);
        let vid = u[1];
        let con = u[2];
        if (pairp(con) && al_eq(head(con), sym("fixed"))) {
            let preg = nth(1, con);
            let loc = loc_map.get(vid);
            if (loc == preg) {
                xa_air_ra_chk_inst_uses_con(tail(uses), ipos, loc_map, mv_map, errs)
            } else {
                let mv = mv_map.get(vec![ipos, vid, sym("fixup-in")]);
                if ((!mv.is_none()) && (nth(3, mv) == preg) && (nth(4, mv) == loc)) {
                    xa_air_ra_chk_inst_uses_con(tail(uses), ipos, loc_map, mv_map, errs)
                } else {
                    xa_air_ra_chk_inst_uses_con(tail(uses), ipos, loc_map, mv_map, cons(
                        concat("fixed use constraint unlowered for vreg ", concat(vid.to_string(), concat(" at pos ", ipos.to_string()))),
                        errs
                    ))
                }
            }
        } else {
            xa_air_ra_chk_inst_uses_con(tail(uses), ipos, loc_map, mv_map, errs)
        }
    }
}

/// Verifies that every fixed or tied def constraint is either directly satisfied or backed by a matching `fixup-out`/`tied-copy` move.
pub fn xa_air_ra_chk_inst_defs_con(defs: Val, uses: Val, ipos: Val, loc_map: Val, mv_map: Val, errs: Val) -> Val {
    if defs.is_none() {
        errs
    } else {
        let d = head(defs);
        let dvid = d[1];
        let con = d[2];
        let dpos = (if al_eq(con, sym("early")) { ipos } else { al_wrap((ipos + 1)) });
        let dloc = loc_map.get(dvid);
        if (pairp(con) && al_eq(head(con), sym("fixed"))) {
            let preg = nth(1, con);
            if (dloc == preg) {
                xa_air_ra_chk_inst_defs_con(tail(defs), uses, ipos, loc_map, mv_map, errs)
            } else {
                let mv = mv_map.get(vec![dpos, dvid, sym("fixup-out")]);
                if ((!mv.is_none()) && (nth(3, mv) == dloc) && (nth(4, mv) == preg)) {
                    xa_air_ra_chk_inst_defs_con(tail(defs), uses, ipos, loc_map, mv_map, errs)
                } else {
                    xa_air_ra_chk_inst_defs_con(tail(defs), uses, ipos, loc_map, mv_map, cons(
                        concat("fixed def constraint unlowered for vreg ", concat(dvid.to_string(), concat(" at pos ", dpos.to_string()))),
                        errs
                    ))
                }
            }
        } else if (pairp(con) && al_eq(head(con), sym("tied")) && pairp(tail(con))) {
            let uidx = nth(1, con);
            if (numberp(uidx) && (uidx >= 0) && (uidx < xa_list_len(uses))) {
                let uvid = (nth(uidx, uses))[1];
                let uloc = loc_map.get(uvid);
                if (dloc == uloc) {
                    xa_air_ra_chk_inst_defs_con(tail(defs), uses, ipos, loc_map, mv_map, errs)
                } else {
                    let mv = mv_map.get(vec![ipos, dvid, sym("tied-copy")]);
                    if ((!mv.is_none()) && (nth(3, mv) == dloc) && (nth(4, mv) == uloc)) {
                        xa_air_ra_chk_inst_defs_con(tail(defs), uses, ipos, loc_map, mv_map, errs)
                    } else {
                        xa_air_ra_chk_inst_defs_con(tail(defs), uses, ipos, loc_map, mv_map, cons(
                            concat("tied def constraint unlowered for vreg ", concat(dvid.to_string(), concat(" at pos ", ipos.to_string()))),
                            errs
                        ))
                    }
                }
            } else {
                xa_air_ra_chk_inst_defs_con(tail(defs), uses, ipos, loc_map, mv_map, errs)
            }
        } else {
            xa_air_ra_chk_inst_defs_con(tail(defs), uses, ipos, loc_map, mv_map, errs)
        }
    }
}

/// Audits operand constraint satisfaction across every instruction in one basic block.
pub fn xa_air_ra_chk_constraints_insts(minsts: Val, i: Val, n: Val, bstart: Val, loc_map: Val, mv_map: Val, errs: Val) -> Val {
    if (i >= n) {
        errs
    } else {
        let ipos = al_wrap((bstart + al_wrap((2 * al_wrap((i + 1))))));
        let mi = al_vec_ref(minsts, i);
        let uses = mi[1];
        let defs = mi[2];
        let __th_1 = errs;
        let __th_2 = xa_air_ra_chk_inst_uses_con(uses, ipos, loc_map, mv_map, __th_1);
        let __th_3 = xa_air_ra_chk_inst_defs_con(defs, uses, ipos, loc_map, mv_map, __th_2);
        xa_air_ra_chk_constraints_insts(minsts, al_wrap((i + 1)), n, bstart, loc_map, mv_map, __th_3)
    }
}

/// Audits operand constraint lowering across all blocks in RPO order.
pub fn xa_air_ra_chk_constraints_blks(blks: Val, ord: Val, blk_spans: Val, loc_map: Val, mv_map: Val, errs: Val) -> Val {
    if ord.is_none() {
        errs
    } else {
        let bid = head(ord);
        let blk = al_vec_ref(blks, bid);
        let bh = blk_spans.get(bid);
        let bstart = (if bh.is_none() { 0 } else { head(bh) });
        let minsts = blk[4];
        xa_air_ra_chk_constraints_blks(blks, tail(ord), blk_spans, loc_map, mv_map, xa_air_ra_chk_constraints_insts(minsts, 0, minsts.len(), bstart, loc_map, mv_map, errs))
    }
}

/// Looks up the scrub-plan entry corresponding to an `h.arena.exit` linear position.
pub fn xa_air_ra_chk_ae_find(ae_pos: Val, scrub_plan: Val) -> Val {
    if scrub_plan.is_none() {
        None
    } else if (nth(0, head(scrub_plan)) == ae_pos) {
        head(scrub_plan)
    } else {
        xa_air_ra_chk_ae_find(ae_pos, tail(scrub_plan))
    }
}

/// Reports any dead arena-born root location omitted from an `h.arena.exit` scrub list.
pub fn xa_air_ra_chk_ae_missing(expected: Val, scrub_m: Val, ae_pos: Val, errs: Val) -> Val {
    if expected.is_none() {
        errs
    } else {
        let loc = head(expected);
        if (!scrub_m.contains_key(loc)) {
            xa_air_ra_chk_ae_missing(tail(expected), scrub_m, ae_pos, cons(
                concat("arena-exit scrub missing loc ", concat(format_sexp(loc), concat(" at pos ", ae_pos.to_string()))),
                errs
            ))
        } else {
            xa_air_ra_chk_ae_missing(tail(expected), scrub_m, ae_pos, errs)
        }
    }
}

/// Reports any `h.arena.exit` scrub entry that would erroneously overwrite a value still live across the exit.
pub fn xa_air_ra_chk_ae_live(scrub_locs: Val, live_locs: Val, ae_pos: Val, errs: Val) -> Val {
    if scrub_locs.is_none() {
        errs
    } else {
        let loc = head(scrub_locs);
        if live_locs.contains_key(loc) {
            xa_air_ra_chk_ae_live(tail(scrub_locs), live_locs, ae_pos, cons(
                concat("arena-exit scrub overwrites live loc ", concat(format_sexp(loc), concat(" at pos ", ae_pos.to_string()))),
                errs
            ))
        } else {
            xa_air_ra_chk_ae_live(tail(scrub_locs), live_locs, ae_pos, errs)
        }
    }
}

/// Verifies each `h.catch.enter` handler edge from `bid` agrees with the handler block's entry arena stack.
pub fn xa_air_ra_chk_arena_h_edges(h_edges: Val, bid: Val, nblks: Val, arena_in: Val, errs: Val) -> Val {
    if h_edges.is_none() {
        errs
    } else {
        let he = head(h_edges);
        let hid = nth(0, he);
        let h_stk = nth(1, he);
        if ((hid >= 0) &&
            (hid < nblks) &&
            ((!arena_in.contains_key(hid)) || (!(arena_in.get(hid) == h_stk)))) {
            xa_air_ra_chk_arena_h_edges(tail(h_edges), bid, nblks, arena_in, cons(
                concat("arena-cfg handler stack mismatch from block ", concat(bid.to_string(), concat(" to ", hid.to_string()))),
                errs
            ))
        } else {
            xa_air_ra_chk_arena_h_edges(tail(h_edges), bid, nblks, arena_in, errs)
        }
    }
}

/// Verifies every normal successor edge from `bid` (xa-air-ra-mblk-norm-succs) agrees with `out-stk` on its target's
/// entry arena stack, a jump into a handler included; abnormal catch edges are left to xa-air-ra-chk-arena-h-edges.
pub fn xa_air_ra_chk_arena_succ_edges(succs: Val, bid: Val, out_stk: Val, nblks: Val, arena_in: Val, errs: Val) -> Val {
    if succs.is_none() {
        errs
    } else {
        let s = head(succs);
        if ((s >= 0) && (s < nblks) && ((!arena_in.contains_key(s)) || (!(arena_in.get(s) == out_stk)))) {
            xa_air_ra_chk_arena_succ_edges(tail(succs), bid, out_stk, nblks, arena_in, cons(
                concat("arena-cfg edge stack mismatch from block ", concat(bid.to_string(), concat(" to ", s.to_string()))),
                errs
            ))
        } else {
            xa_air_ra_chk_arena_succ_edges(tail(succs), bid, out_stk, nblks, arena_in, errs)
        }
    }
}

/// Walks reachable blocks in `ord` to confirm every normal and `h.catch.enter` edge agrees on arena-region stacks.
pub fn xa_air_ra_chk_arena_cfg_blks(ord: Val, blks: Val, nblks: Val, id_map: Val, arena_in: Val, cstk_in: Val, errs: Val) -> Val {
    if ord.is_none() {
        errs
    } else {
        let bid = head(ord);
        if (!arena_in.contains_key(bid)) {
            xa_air_ra_chk_arena_cfg_blks(tail(ord), blks, nblks, id_map, arena_in, cstk_in, errs)
        } else {
            let blk = al_vec_ref(blks, bid);
            let minsts = xa_air_ra_mblk_minsts(blk);
            let step = xa_air_ra_arena_blk_step(
                minsts,
                0,
                minsts.len(),
                bid,
                id_map,
                arena_in.get(bid),
                cstk_in.get(bid),
                xa_air_ra_mblk_catch_enters(blk),
                None
            );
            let __th_1 = errs;
            let __th_2 = xa_air_ra_chk_arena_h_edges(step[2], bid, nblks, arena_in, __th_1);
            let __th_3 = xa_air_ra_chk_arena_succ_edges(xa_air_ra_mblk_norm_succs(blk), bid, step[0], nblks, arena_in, __th_2);
            xa_air_ra_chk_arena_cfg_blks(tail(ord), blks, nblks, id_map, arena_in, cstk_in, __th_3)
        }
    }
}

/// Independent region-based scrub verification
/// Recomputes expected arena-exit scrub sets from the checker's precise live locations (`ae-m`: ae-pos -> locations of
/// val vregs live across it) and checks every exit for missing scrubs and live-value clobbers.
pub fn xa_air_ra_chk_arena_exits(ae_list: Val, scrub_plan: Val, ivs: Val, loc_map: Val, target: Val, ae_m: Val, errs: Val) -> Val {
    if ae_list.is_none() {
        errs
    } else {
        let ae = head(ae_list);
        let ae_pos = nth(0, ae);
        let res_vids = nth(1, ae);
        let closing_rid = nth(2, ae);
        let lm0 = ae_m.get(ae_pos);
        let live_locs = (if lm0.is_none() { HashMap::new() } else { lm0 });
        let expected = xa_air_ra_scrub_locs_for_ae(
            ivs,
            closing_rid,
            res_vids,
            live_locs,
            loc_map,
            target,
            HashMap::new(),
            None
        );
        let entry = xa_air_ra_chk_ae_find(ae_pos, scrub_plan);
        if entry.is_none() {
            xa_air_ra_chk_arena_exits(tail(ae_list), scrub_plan, ivs, loc_map, target, ae_m, cons(concat("missing scrub-plan entry for arena-exit at pos ", ae_pos.to_string()), errs))
        } else {
            let slocs = nth(1, entry);
            let sm = xa_air_ra_wl_set_loop(slocs, HashMap::new());
            let __th_1 = errs;
            let __th_2 = xa_air_ra_chk_ae_missing(expected, sm, ae_pos, __th_1);
            let __th_3 = xa_air_ra_chk_ae_live(slocs, live_locs, ae_pos, __th_2);
            xa_air_ra_chk_arena_exits(tail(ae_list), scrub_plan, ivs, loc_map, target, ae_m, __th_3)
        }
    }
}

/// Verifies that a sequentialized parallel-copy move list contains zero illegal memory-to-memory moves.
pub fn xa_air_ra_chk_parcopy_movs(movs: Val, errs: Val) -> Val {
    if movs.is_none() {
        errs
    } else {
        let m = head(movs);
        if (pairp(m) &&
            al_eq(head(m), sym("mov")) &&
            al_truthy(&(xa_air_ra_parcopy_slot_p(nth(1, m)))) &&
            al_truthy(&(xa_air_ra_parcopy_slot_p(nth(2, m))))) {
            xa_air_ra_chk_parcopy_movs(tail(movs), cons("parcopy emitted illegal mem-to-mem mov", errs))
        } else {
            xa_air_ra_chk_parcopy_movs(tail(movs), errs)
        }
    }
}

/// Audits all resolved edge parallel copies for resolver errors and forbidden memory-to-memory moves.
pub fn xa_air_ra_chk_parcopies(pcs: Val, errs: Val) -> Val {
    if pcs.is_none() {
        errs
    } else {
        let movs = nth(2, head(pcs));
        if (pairp(movs) && al_eq(head(movs), sym("err"))) {
            xa_air_ra_chk_parcopies(tail(pcs), cons(concat("parcopy error: ", nth(1, movs)), errs))
        } else {
            xa_air_ra_chk_parcopies(tail(pcs), xa_air_ra_chk_parcopy_movs(movs, errs))
        }
    }
}

/// Tallies 16-byte SIMD vs 8-byte scalar raw slots observed by the checker to independently validate `raw-bytes`.
pub fn xa_air_ra_chk_sum_raw_sizes(keys: XaAirRaIset, raw_sizes: XaAirRaIntMap, n16: i64, n8: i64) -> XaAirRaIntPair {
    if keys.is_none() {
        cons(n16, n8)
    } else {
        let sz = raw_sizes.get(head(keys));
        if (sz > 8) {
            xa_air_ra_chk_sum_raw_sizes(tail(keys), raw_sizes, al_wrap((n16 + 1)), n8)
        } else {
            xa_air_ra_chk_sum_raw_sizes(tail(keys), raw_sizes, n16, al_wrap((n8 + 1)))
        }
    }
}

/// True when save-plan entries `ents` hold a `(loc save-loc rk)` pair saving register `loc` with kind `rk`.
pub fn xa_air_ra_chk_plan_has_p(ents: Val, loc: Val, rk: Val) -> Val {
    if ents.is_none() {
        None
    } else if ((nth(0, head(ents)) == loc) && al_eq(nth(2, head(ents)), rk)) {
        true
    } else {
        xa_air_ra_chk_plan_has_p(tail(ents), loc, rk)
    }
}

/// Checks the vregs live across one checker-visited instruction (independent of the interval builder): across a call
/// or safepoint they need a location legal there (R1/R2 rules with both crossing flags set); across a cold safepoint a
/// caller-saved register must be saved by the plan (never a SIMD value); and no clobbered register may hold them.
pub fn xa_air_ra_chk_precise_vids(vids: Val, defs: Val, sp_p: Val, call_p: Val, csp_p: Val, clobs: Val, ents: Val, loc_map: Val, vrep_m: Val, target: Val, counted_p: Val, ipos: Val, errs: Val) -> Val {
    if vids.is_none() {
        errs
    } else {
        let vid = head(vids);
        let loc = loc_map.get(vid);
        let rk = xa_air_ra_rep_kind(vrep_m.get(vid));
        let csave_p = if al_truthy(&(csp_p)) {
            if stringp(loc) {
                al_or(xa_air_ra_tgt_is_scratch_p(target, loc), || xa_air_ra_tgt_is_fp_p(target, loc))
            } else {
                None
            }
        } else {
            None
        };
        let errs1 = (if (loc.is_none() || defs.contains_key(vid)) { errs } else { (if ((al_truthy(&(sp_p)) ||
                al_truthy(&(call_p)) ||
                (al_truthy(&(csp_p)) && (!al_truthy(&(csave_p))))) &&
            (!(al_truthy(&(xa_air_ra_chk_loc_allowed_p(rk, (if al_truthy(&(sp_p)) { sp_p } else { csp_p }), call_p, counted_p, loc, target)))))) { cons(
            concat("live-across violation on vreg ", concat(vid.to_string(), concat(" loc=", concat(format_sexp(loc), concat(" at pos ", ipos.to_string()))))),
            errs
        ) } else { (if (stringp(loc) && al_truthy(&(xa_air_ra_in_list_p(loc, clobs)))) { cons(
            concat("live-across clobber of vreg ", concat(vid.to_string(), concat(" reg=", concat(loc, concat(" at pos ", ipos.to_string()))))),
            errs
        ) } else { (if (al_truthy(&(csave_p)) &&
            (al_eq(rk, sym("simd")) || (!(al_truthy(&(xa_air_ra_chk_plan_has_p(ents, loc, rk))))))) { cons(
            concat("cold-safepoint save missing for vreg ", concat(vid.to_string(), concat(" reg=", concat(loc, concat(" at pos ", ipos.to_string()))))),
            errs
        ) } else { errs }) }) }) });
        xa_air_ra_chk_precise_vids(tail(vids), defs, sp_p, call_p, csp_p, clobs, ents, loc_map, vrep_m, target, counted_p, ipos, errs1)
    }
}

/// Removes the vregs of `opnds` from the live set map.
pub fn xa_air_ra_chk_live_kill(opnds: Val, live: Val) -> Val {
    if opnds.is_none() {
        live
    } else {
        xa_air_ra_chk_live_kill(tail(opnds), map_del(live, head(opnds)[1]))
    }
}

/// Adds the vregs of `opnds` to the live set map.
pub fn xa_air_ra_chk_live_gen(opnds: Val, live: Val) -> Val {
    if opnds.is_none() {
        live
    } else {
        xa_air_ra_chk_live_gen(tail(opnds), map_put(live, head(opnds)[1], true))
    }
}

/// Checker definition counts: adds one definition to the count of every operand vreg in `opnds`.
pub fn xa_air_ra_chk_cc_count_opnds(opnds: Val, m: Val) -> Val {
    if opnds.is_none() {
        m
    } else {
        let v = head(opnds)[1];
        let c = m.get(v);
        xa_air_ra_chk_cc_count_opnds(tail(opnds), map_put(m, v, (if c.is_none() { 1 } else { al_wrap((c + 1)) })))
    }
}

/// Adds one definition to the count of every vreg in `vids` (block parameters).
pub fn xa_air_ra_chk_cc_count_vids(vids: Val, m: Val) -> Val {
    if vids.is_none() {
        m
    } else {
        let c = m.get(head(vids));
        xa_air_ra_chk_cc_count_vids(tail(vids), map_put(m, head(vids), (if c.is_none() { 1 } else { al_wrap((c + 1)) })))
    }
}

/// Definition counts of minsts[i..n).
pub fn xa_air_ra_chk_cc_count_insts(minsts: Val, i: Val, n: Val, m: Val) -> Val {
    if (i >= n) {
        m
    } else {
        xa_air_ra_chk_cc_count_insts(minsts, al_wrap((i + 1)), n, xa_air_ra_chk_cc_count_opnds((al_vec_ref(minsts, i))[2], m))
    }
}

/// Checker copy classes, computed independently of the allocator: definition counts over the blocks of the linear
/// order `ord` (the blocks the allocator numbers).
pub fn xa_air_ra_chk_cc_count(ord: Val, blks: Val, m: Val) -> Val {
    if ord.is_none() {
        m
    } else {
        let blk = al_vec_ref(blks, head(ord));
        xa_air_ra_chk_cc_count(tail(ord), blks, xa_air_ra_chk_cc_count_insts(blk[4], 0, blk[4].len(), xa_air_ra_chk_cc_count_vids(blk[3], m)))
    }
}

/// Direct sources `d -> u` of the pure copies (one def, one use, both vregs defined exactly once) in minsts[i..n).
pub fn xa_air_ra_chk_cc_src_insts(minsts: Val, i: Val, n: Val, cnt: Val, m: Val) -> Val {
    if (i >= n) {
        m
    } else {
        let mi = al_vec_ref(minsts, i);
        let defs = mi[2];
        let uses = mi[1];
        let d = (if (pairp(defs) && tail(defs).is_none()) { head(defs)[1] } else { None });
        let u = (if (pairp(uses) && tail(uses).is_none()) { head(uses)[1] } else { None });
        xa_air_ra_chk_cc_src_insts(minsts, al_wrap((i + 1)), n, cnt, if ((!d.is_none()) &&
                (!u.is_none()) &&
                (!(d == u)) &&
                (cnt.get(d) == 1) &&
                (cnt.get(u) == 1) &&
                al_truthy(&(xa_air_ra_copy_op_p(mi[0])))) {
            map_put(m, d, u)
        } else {
            m
        })
    }
}

/// Direct copy sources over the blocks of `ord`.
pub fn xa_air_ra_chk_cc_src(ord: Val, blks: Val, cnt: Val, m: Val) -> Val {
    if ord.is_none() {
        m
    } else {
        let minsts = (al_vec_ref(blks, head(ord)))[4];
        xa_air_ra_chk_cc_src(tail(ord), blks, cnt, xa_air_ra_chk_cc_src_insts(minsts, 0, minsts.len(), cnt, m))
    }
}

/// Follows copy sources from `v` to the class root (at most `k` hops; past that the copy `v0` is its own class).
pub fn xa_air_ra_chk_cc_follow(v0: Val, v: Val, src: Val, k: Val) -> Val {
    let u = src.get(v);
    if u.is_none() {
        v
    } else if (k <= 0) {
        v0
    } else {
        xa_air_ra_chk_cc_follow(v0, u, src, al_wrap((k - 1)))
    }
}

/// Root map `vid -> root` for every copy in `ds`.
pub fn xa_air_ra_chk_cc_roots_loop(ds: Val, src: Val, m: Val) -> Val {
    if ds.is_none() {
        m
    } else {
        xa_air_ra_chk_cc_roots_loop(tail(ds), src, map_put(m, head(ds), xa_air_ra_chk_cc_follow(head(ds), head(ds), src, 64)))
    }
}

/// The checker's copy-class root map of `mfn` over its linear block order `ord`.
pub fn xa_air_ra_chk_cc_roots(mfn: Val, ord: Val) -> Val {
    let blks = mfn[3];
    let src = xa_air_ra_chk_cc_src(ord, blks, xa_air_ra_chk_cc_count(ord, blks, HashMap::new()), HashMap::new());
    xa_air_ra_chk_cc_roots_loop(map_keys(src), src, HashMap::new())
}

/// Copy class of `v` (its root, or itself).
pub fn xa_air_ra_chk_cls(v: Val, ccm: Val) -> Val {
    let r = ccm.get(v);
    if r.is_none() {
        v
    } else {
        r
    }
}

/// A vreg among `ws` other than `v` that is live, not defined by the instruction and of another copy class, or nil.
pub fn xa_air_ra_chk_occ_foe(ws: Val, v: Val, cls: Val, live: Val, dset: Val, ccm: Val) -> Val {
    if ws.is_none() {
        None
    } else if ((!(head(ws) == v)) &&
        live.contains_key(head(ws)) &&
        (!dset.contains_key(head(ws))) &&
        (!(xa_air_ra_chk_cls(head(ws), ccm) == cls))) {
        head(ws)
    } else {
        xa_air_ra_chk_occ_foe(tail(ws), v, cls, live, dset, ccm)
    }
}

/// Number of live vregs among `ws`.
pub fn xa_air_ra_chk_live_count(ws: Val, live: Val, k: Val) -> Val {
    if ws.is_none() {
        k
    } else if live.contains_key(head(ws)) {
        xa_air_ra_chk_live_count(tail(ws), live, al_wrap((k + 1)))
    } else {
        xa_air_ra_chk_live_count(tail(ws), live, k)
    }
}

/// Reports defs whose location holds another vreg (of another copy class) live after the instruction, or another def's
/// location.
pub fn xa_air_ra_chk_def_interf(defs: Val, dset: Val, live: Val, occ: Val, loc_map: Val, ccm: Val, seen: Val, ipos: Val, errs: Val) -> Val {
    if defs.is_none() {
        errs
    } else {
        let d = head(defs)[1];
        let loc = loc_map.get(d);
        let w = if loc.is_none() {
            None
        } else {
            xa_air_ra_chk_occ_foe(occ.get(loc), d, xa_air_ra_chk_cls(d, ccm), live, dset, ccm)
        };
        let errs1 = (if loc.is_none() { errs } else { (if seen.contains_key(loc) { cons(
            concat("interference: two defs share ", concat(format_sexp(loc), concat(" at pos ", ipos.to_string()))),
            errs
        ) } else { (if (!w.is_none()) { cons(
            concat("interference: def of vreg ", concat(d.to_string(), concat(" overwrites live vreg ", concat(w.to_string(), concat(" in ", concat(format_sexp(loc), concat(" at pos ", ipos.to_string()))))))),
            errs
        ) } else { errs }) }) });
        xa_air_ra_chk_def_interf(tail(defs), dset, live, occ, loc_map, ccm, (if loc.is_none() { seen } else { map_put(seen, loc, true) }), ipos, errs1)
    }
}

/// Reports an early-clobber def sharing the location of another vreg the same instruction reads.
pub fn xa_air_ra_chk_early_uses(d: Val, dloc: Val, uses: Val, loc_map: Val, ipos: Val, errs: Val) -> Val {
    if uses.is_none() {
        errs
    } else if ((!(head(uses)[1] == d)) && (loc_map.get(head(uses)[1]) == dloc)) {
        xa_air_ra_chk_early_uses(d, dloc, tail(uses), loc_map, ipos, cons(
            concat("interference: early-clobber def of vreg ", concat(d.to_string(), concat(" shares a use location at pos ", ipos.to_string()))),
            errs
        ))
    } else {
        xa_air_ra_chk_early_uses(d, dloc, tail(uses), loc_map, ipos, errs)
    }
}

/// Applies xa-air-ra-chk-early-uses to every early-clobber def.
pub fn xa_air_ra_chk_early_interf(defs: Val, uses: Val, loc_map: Val, ipos: Val, errs: Val) -> Val {
    if defs.is_none() {
        errs
    } else {
        xa_air_ra_chk_early_interf(tail(defs), uses, loc_map, ipos, if (al_eq(head(defs)[2], sym("early")) && (!loc_map.get(head(defs)[1]).is_none())) {
            xa_air_ra_chk_early_uses(head(defs)[1], loc_map.get(head(defs)[1]), uses, loc_map, ipos, errs)
        } else {
            errs
        })
    }
}

/// List `ws` without `v`.
pub fn xa_air_ra_chk_list_drop(ws: Val, v: Val, acc: Val) -> Val {
    if ws.is_none() {
        acc
    } else if (head(ws) == v) {
        xa_air_ra_chk_list_drop(tail(ws), v, acc)
    } else {
        xa_air_ra_chk_list_drop(tail(ws), v, cons(head(ws), acc))
    }
}

/// Removes defs from the location occupancy map (going backward a def ends its vreg's liveness).
pub fn xa_air_ra_chk_occ_kill(defs: Val, occ: Val, loc_map: Val) -> Val {
    if defs.is_none() {
        occ
    } else {
        let d = head(defs)[1];
        let loc = loc_map.get(d);
        let ws = (if loc.is_none() { None } else { occ.get(loc) });
        xa_air_ra_chk_occ_kill(tail(defs), if ws.is_none() {
            occ
        } else {
            {
                let ws1 = xa_air_ra_chk_list_drop(ws, d, None);
                if ws1.is_none() {
                    map_del(occ, loc)
                } else {
                    map_put(occ, loc, ws1)
                }
            }
        }, loc_map)
    }
}

/// Adds the vregs of `vids` (now live) to the occupancy map, reporting a location already held by a live vreg of another
/// copy class; returns `(occ . errs)`.
pub fn xa_air_ra_chk_occ_gen(vids: Val, live: Val, occ: Val, loc_map: Val, ccm: Val, ipos: Val, errs: Val) -> Val {
    if vids.is_none() {
        cons(occ, errs)
    } else {
        let v = head(vids);
        let loc = loc_map.get(v);
        if loc.is_none() {
            xa_air_ra_chk_occ_gen(tail(vids), live, occ, loc_map, ccm, ipos, errs)
        } else {
            let ws = occ.get(loc);
            let w = xa_air_ra_chk_occ_foe(ws, v, xa_air_ra_chk_cls(v, ccm), live, HashMap::new(), ccm);
            let occ1 = (if al_truthy(&(xa_air_ra_in_list_p(v, ws))) { occ } else { map_put(occ, loc, cons(v, ws)) });
            xa_air_ra_chk_occ_gen(tail(vids), live, occ1, loc_map, ccm, ipos, if w.is_none() {
                errs
            } else {
                cons(
                    concat("interference: live vregs ", concat(w.to_string(), concat(" and ", concat(v.to_string(), concat(" share ", concat(format_sexp(loc), concat(" at pos ", ipos.to_string()))))))),
                    errs
                )
            })
        }
    }
}

/// Use-operand vreg IDs of `opnds`.
pub fn xa_air_ra_chk_opnd_vids(opnds: Val, acc: Val) -> Val {
    if opnds.is_none() {
        acc
    } else {
        xa_air_ra_chk_opnd_vids(tail(opnds), cons(head(opnds)[1], acc))
    }
}

/// Reports block parameters sharing a location with each other or with another vreg live at the block start.
pub fn xa_air_ra_chk_param_interf(params: Val, live: Val, occ: Val, loc_map: Val, ccm: Val, seen: Val, bstart: Val, errs: Val) -> Val {
    if params.is_none() {
        errs
    } else {
        let p = head(params);
        let loc = loc_map.get(p);
        let w = if loc.is_none() {
            None
        } else {
            xa_air_ra_chk_occ_foe(occ.get(loc), p, -1, live, HashMap::new(), ccm)
        };
        let errs1 = (if loc.is_none() { errs } else { (if seen.contains_key(loc) { cons(
            concat("interference: two block parameters share ", concat(format_sexp(loc), concat(" at pos ", bstart.to_string()))),
            errs
        ) } else { (if (!w.is_none()) { cons(
            concat("interference: block parameter ", concat(p.to_string(), concat(" overwrites live vreg ", concat(w.to_string(), concat(" in ", concat(format_sexp(loc), concat(" at pos ", bstart.to_string()))))))),
            errs
        ) } else { errs }) }) });
        xa_air_ra_chk_param_interf(tail(params), live, occ, loc_map, ccm, (if loc.is_none() { seen } else { map_put(seen, loc, true) }), bstart, errs1)
    }
}

/// Reports locations holding two live vregs (pure copies of one value) across a call, safepoint, cold safepoint or
/// clobbering instruction, where save plans, scrubs and GC root updates assume one vreg per location.
pub fn xa_air_ra_chk_coloc(vids: Val, live: Val, occ: Val, loc_map: Val, ipos: Val, errs: Val) -> Val {
    if vids.is_none() {
        errs
    } else {
        let loc = loc_map.get(head(vids));
        xa_air_ra_chk_coloc(tail(vids), live, occ, loc_map, ipos, if ((!loc.is_none()) && (xa_air_ra_chk_live_count(occ.get(loc), live, 0) > 1)) {
            cons(
                concat("interference: co-located copies live across pos ", concat(ipos.to_string(), concat(" in ", format_sexp(loc)))),
                errs
            )
        } else {
            errs
        })
    }
}

/// Checks one cold safepoint's save entries `((reg save-loc rk) ...)`: each register saved once and holding exactly one
/// vreg live across the instruction (live after, not defined by it), of kind `rk`, so no save slot gets a stale value.
pub fn xa_air_ra_chk_plan_ents(ents: Val, dset: Val, live: Val, occ: Val, vrep_m: Val, seen: Val, ipos: Val, errs: Val) -> Val {
    if ents.is_none() {
        errs
    } else {
        let reg = nth(0, head(ents));
        let rk = nth(2, head(ents));
        let ws = occ.get(reg);
        let w = (if pairp(ws) { head(ws) } else { None });
        let bad = (if seen.contains_key(reg) { "register saved twice" } else { (if (w.is_none() || (!tail(ws).is_none()) || (!live.contains_key(w)) || dset.contains_key(w)) { "saved register holds no single live-across vreg" } else { (if (!(al_eq(xa_air_ra_rep_kind(vrep_m.get(w)), rk))) { "save kind differs from the live vreg's" } else { None }) }) });
        xa_air_ra_chk_plan_ents(tail(ents), dset, live, occ, vrep_m, map_put(seen, reg, true), ipos, if bad.is_none() {
            errs
        } else {
            cons(
                concat("cold-safepoint plan: ", concat(bad, concat(" (", concat(reg.to_string(), concat(") at pos ", ipos.to_string()))))),
                errs
            )
        })
    }
}

/// Locations of the `val` vregs among `vids` that are not defined by the instruction (live across an arena exit).
pub fn xa_air_ra_chk_ae_live_locs(vids: Val, dset: Val, loc_map: Val, vrep_m: Val, m: Val) -> Val {
    if vids.is_none() {
        m
    } else {
        let v = head(vids);
        let loc = loc_map.get(v);
        xa_air_ra_chk_ae_live_locs(tail(vids), dset, loc_map, vrep_m, if ((!loc.is_none()) &&
                (!dset.contains_key(v)) &&
                al_eq(xa_air_ra_rep_kind(vrep_m.get(v)), sym("val"))) {
            map_put(m, loc, true)
        } else {
            m
        })
    }
}

/// Backward per-instruction liveness over one block from its live-out set, checking every vreg live across each
/// non-tail call, safepoint, cold safepoint or clobbering instruction (calls and default safepoints clobber every
/// caller-saved register; `plan-m` maps cold-safepoint positions to their save entries), precise interference, the
/// save entries, and recording `ae-pos -> live val locations` at arena exits (using `abn-ctx` for exact suffix
/// liveness when the block carries abnormal catch edges). Returns `(vec errs live occ ae-m)`.
pub fn xa_air_ra_chk_precise_insts(minsts: Val, i: Val, blk_start: Val, live: Val, occ: Val, loc_map: Val, vrep_m: Val, target: Val, counted_p: Val, all_caller: Val, plan_m: Val, ccm: Val, ae_m: Val, abn_ctx: Val, errs: Val) -> Val {
    if (i < 0) {
        vec![errs, live, occ, ae_m]
    } else {
        let mi = al_vec_ref(minsts, i);
        let ipos = al_wrap((blk_start + al_wrap((2 * al_wrap((i + 1))))));
        let fl = mi[4];
        let tcall_p = (if ((fl & 3) == 0) { None } else { xa_air_v_tailcall_op_p(mi[0]) });
        let csp_p = (!((fl & 256) == 0));
        let sp_p = ((!al_truthy(&(tcall_p))) && ((!al_truthy(&(csp_p))) && (!((fl & 1) == 0))));
        let call_p = ((!al_truthy(&(tcall_p))) && ((!al_truthy(&(csp_p))) && (!((fl & 2) == 0))));
        let clobs0 = mi[3];
        let clobs = if (al_truthy(&(call_p)) || (al_truthy(&(sp_p)) && clobs0.is_none())) {
            all_caller
        } else {
            clobs0
        };
        let defs = mi[2];
        let uses = mi[1];
        let dset = xa_air_ra_chk_live_gen(defs, HashMap::new());
        let special_p = if (!clobs.is_none()) {
            true
        } else {
            if al_truthy(&(sp_p)) {
                sp_p
            } else {
                if al_truthy(&(call_p)) {
                    call_p
                } else {
                    (if al_truthy(&(csp_p)) { csp_p } else { (!((fl & 32) == 0)) })
                }
            }
        };
        let coloc_p = if al_truthy(&(sp_p)) {
            sp_p
        } else {
            (if al_truthy(&(csp_p)) { csp_p } else { (!((fl & 32) == 0)) })
        };
        let errs1a = if (!al_truthy(&(special_p))) {
            errs
        } else {
            xa_air_ra_chk_precise_vids(map_keys(live), dset, sp_p, call_p, csp_p, clobs, (if al_truthy(&(csp_p)) { plan_m.get(ipos) } else { None }), loc_map, vrep_m, target, counted_p, ipos, errs)
        };
        let errs1 = if (!al_truthy(&(coloc_p))) {
            errs1a
        } else {
            xa_air_ra_chk_coloc(map_keys(live), xa_air_ra_chk_live_kill(defs, live), occ, loc_map, ipos, errs1a)
        };
        let errs2 = {
            let __th_1 = errs1;
            let __th_2 = xa_air_ra_chk_def_interf(defs, dset, live, occ, loc_map, ccm, HashMap::new(), ipos, __th_1);
            xa_air_ra_chk_early_interf(defs, uses, loc_map, ipos, __th_2)
        };
        let errs3 = if al_truthy(&(csp_p)) {
            xa_air_ra_chk_plan_ents(plan_m.get(ipos), dset, live, occ, vrep_m, HashMap::new(), ipos, errs2)
        } else {
            errs2
        };
        let ae_m1 = if ((fl & 32) == 0) {
            ae_m
        } else {
            map_put(ae_m, ipos, if (!abn_ctx.is_none()) {
                xa_air_ra_ae_exact_live_locs(
                    nth(0, abn_ctx),
                    nth(1, abn_ctx),
                    i,
                    nth(2, abn_ctx),
                    nth(3, abn_ctx),
                    loc_map,
                    vrep_m
                )
            } else {
                xa_air_ra_chk_ae_live_locs(map_keys(live), dset, loc_map, vrep_m, HashMap::new())
            })
        };
        let live1 = xa_air_ra_chk_live_kill(defs, live);
        let live2 = xa_air_ra_chk_live_gen(uses, live1);
        let og = xa_air_ra_chk_occ_gen(xa_air_ra_chk_opnd_vids(uses, None), live2, xa_air_ra_chk_occ_kill(defs, occ, loc_map), loc_map, ccm, ipos, errs3);
        xa_air_ra_chk_precise_insts(minsts, al_wrap((i - 1)), blk_start, live2, head(og), loc_map, vrep_m, target, counted_p, all_caller, plan_m, ccm, ae_m1, abn_ctx, tail(og))
    }
}

/// Independent hole-aware crossing and interference check over every block (live-in/live-out sets from the shared
/// liveness solver and `cstk-in` for exact post-arena-exit suffix liveness); returns `(errs . ae-m)`.
pub fn xa_air_ra_chk_precise_blks(ord: Val, blks: Val, blk_spans: Val, live_in: Val, live_out: Val, cstk_in: Val, loc_map: Val, vrep_m: Val, target: Val, counted_p: Val, plan_m: Val, ccm: Val, ae_m: Val, errs: Val) -> Val {
    if ord.is_none() {
        cons(errs, ae_m)
    } else {
        let bid = head(ord);
        let bs = blk_spans.get(bid);
        let blk = al_vec_ref(blks, bid);
        let minsts = blk[4];
        let lo = (if (bid < live_out.len()) { al_vec_ref(live_out, bid) } else { None });
        if bs.is_none() {
            xa_air_ra_chk_precise_blks(tail(ord), blks, blk_spans, live_in, live_out, cstk_in, loc_map, vrep_m, target, counted_p, plan_m, ccm, ae_m, errs)
        } else {
            let live0 = xa_air_ra_wl_set_loop(lo, HashMap::new());
            let og = xa_air_ra_chk_occ_gen(lo, live0, HashMap::new(), loc_map, ccm, tail(bs), errs);
            let abn_ctx = if al_truthy(&(xa_air_ra_mblk_has_norm_succs_p(blk))) {
                vec![blks, bid, live_in, cstk_in]
            } else {
                None
            };
            let r = xa_air_ra_chk_precise_insts(minsts, al_wrap((minsts.len() - 1)), head(bs), live0, head(og), loc_map, vrep_m, target, counted_p, xa_air_ra_tgt_all_caller(target), plan_m, ccm, ae_m, abn_ctx, tail(og));
            let errs1 = xa_air_ra_chk_param_interf(blk[3], r[1], r[2], loc_map, ccm, HashMap::new(), head(bs), r[0]);
            xa_air_ra_chk_precise_blks(tail(ord), blks, blk_spans, live_in, live_out, cstk_in, loc_map, vrep_m, target, counted_p, plan_m, ccm, r[3], errs1)
        }
    }
}

/// Map each cold-safepoint instruction position in block `minsts` to `t` if GC-capable (bit 1 set) or `nil` if nogc.
pub fn xa_air_ra_chk_csp_insts(minsts: Val, i: Val, n: Val, blk_start: Val, m: Val) -> Val {
    if (i >= n) {
        m
    } else {
        let fl = (al_vec_ref(minsts, i))[4];
        xa_air_ra_chk_csp_insts(minsts, al_wrap((i + 1)), n, blk_start, if ((fl & 256) == 0) {
            m
        } else {
            map_put(m, al_wrap((blk_start + al_wrap((2 * al_wrap((i + 1)))))), (!((fl & 1) == 0)))
        })
    }
}

/// Build `pos -> gc-capable-p` map over all cold-safepoint instructions of `mfn`.
pub fn xa_air_ra_chk_csp_map(ord: Val, blks: Val, blk_spans: Val, m: Val) -> Val {
    if ord.is_none() {
        m
    } else {
        let bid = head(ord);
        let bs = blk_spans.get(bid);
        let minsts = (al_vec_ref(blks, bid))[4];
        xa_air_ra_chk_csp_map(tail(ord), blks, blk_spans, (if bs.is_none() { m } else { xa_air_ra_chk_csp_insts(minsts, 0, minsts.len(), head(bs), m) }))
    }
}

/// True when a cold safepoint at a position of `ps` may GC (`csp-m`, see xa-air-ra-chk-csp-map): it needs a counted
/// frame even when the MIR summary (mfn slot 4) misses it; a nogc one (flag 256 alone) does not.
pub fn xa_air_ra_chk_gc_csp_p(ps: Val, csp_m: Val) -> Val {
    if ps.is_none() {
        None
    } else if al_truthy(&(csp_m.get(head(ps)))) {
        true
    } else {
        xa_air_ra_chk_gc_csp_p(tail(ps), csp_m)
    }
}

/// Save plan sanity: positions ascending, unique and cold safepoints (`csp-m`), every save slot a dedicated location
/// (a GC slot at or above `gc-floor` and below `n-gc-slots`, or a non-negative raw slot no vreg owns) never shared by
/// two saves of one position, every saved register caller-saved.
pub fn xa_air_ra_chk_save_plan(plan: Val, prev: Val, csp_m: Val, gc_floor: Val, n_gc_slots: Val, owned_m: Val, target: Val, errs: Val) -> Val {
    if plan.is_none() {
        errs
    } else {
        let ent = head(plan);
        let pos = head(ent);
        let gc_cap_p = csp_m.get(pos);
        let __th_1 = (if (pos <= prev) { cons(concat("save plan position out of order: ", pos.to_string()), errs) } else { (if (!csp_m.contains_key(pos)) { cons(concat("save plan position is no cold safepoint: ", pos.to_string()), errs) } else { errs }) });
        let __th_2 = xa_air_ra_chk_save_slots(tail(ent), gc_floor, n_gc_slots, gc_cap_p, owned_m, target, HashMap::new(), pos, __th_1);
        xa_air_ra_chk_save_plan(tail(plan), pos, csp_m, gc_floor, n_gc_slots, owned_m, target, __th_2)
    }
}

/// Checks one position's `(reg save-loc rk)` pairs (see xa-air-ra-chk-save-plan).
pub fn xa_air_ra_chk_save_slots(pairs: Val, gc_floor: Val, n_gc_slots: Val, gc_cap_p: Val, owned_m: Val, target: Val, seen: Val, pos: Val, errs: Val) -> Val {
    if pairs.is_none() {
        errs
    } else {
        let reg = nth(0, head(pairs));
        let sl = nth(1, head(pairs));
        let rk = nth(2, head(pairs));
        let bad = (if (!(stringp(reg) &&
            (al_truthy(&(xa_air_ra_tgt_is_scratch_p(target, reg))) ||
                al_truthy(&(xa_air_ra_tgt_is_fp_p(target, reg)))))) { "saved register not caller-saved" } else { (if seen.contains_key(sl) { "shared save slot" } else { (if owned_m.contains_key(sl) { "save slot owned by a vreg" } else { (if (al_eq(rk, sym("val")) && (al_truthy(&(gc_cap_p)) || (n_gc_slots > 0))) { if (al_truthy(&(xa_air_ra_gc_slot_p(sl))) && (nth(1, sl) >= gc_floor) && (nth(1, sl) < n_gc_slots)) {
            None
        } else {
            "val save outside the GC save area"
        } } else { (if (al_truthy(&(xa_air_ra_raw_slot_p(sl))) && (nth(1, sl) >= 0)) { None } else { "raw save not in a raw slot" }) }) }) }) });
        xa_air_ra_chk_save_slots(tail(pairs), gc_floor, n_gc_slots, gc_cap_p, owned_m, target, map_put(seen, sl, true), pos, if bad.is_none() {
            errs
        } else {
            cons(concat(bad, concat(" at pos ", pos.to_string())), errs)
        })
    }
}

/// Adds the raw save slots of a save plan (8 bytes each) to the checker's raw slot size map so the raw area must
/// cover them too.
pub fn xa_air_ra_chk_plan_raw_sizes(plan: Val, m: Val) -> Val {
    if plan.is_none() {
        m
    } else {
        xa_air_ra_chk_plan_raw_sizes(tail(plan), xa_air_ra_chk_pairs_raw_sizes(tail(head(plan)), m))
    }
}

/// Adds one position's raw save slots to the raw slot size map (see xa-air-ra-chk-plan-raw-sizes).
pub fn xa_air_ra_chk_pairs_raw_sizes(pairs: Val, m: Val) -> Val {
    if pairs.is_none() {
        m
    } else if (al_truthy(&(xa_air_ra_raw_slot_p(nth(1, head(pairs))))) &&
        (!(m.contains_key(nth(1, nth(1, head(pairs))))))) {
        xa_air_ra_chk_pairs_raw_sizes(tail(pairs), map_put(m, nth(1, nth(1, head(pairs))), 8))
    } else {
        xa_air_ra_chk_pairs_raw_sizes(tail(pairs), m)
    }
}

/// Collects every stack slot location assigned to a vreg.
pub fn xa_air_ra_chk_owned_slots(vregs: Val, i: Val, n: Val, loc_map: Val, m: Val) -> Val {
    if (i >= n) {
        m
    } else {
        let loc = loc_map.get((al_vec_ref(vregs, i))[0]);
        xa_air_ra_chk_owned_slots(vregs, al_wrap((i + 1)), n, loc_map, (if al_truthy(&(xa_air_ra_any_slot_p(loc))) { map_put(m, loc, true) } else { m }))
    }
}

/// One past the highest GC slot index any vreg owns, and at least `floor` (the first free GC save slot index).
pub fn xa_air_ra_chk_gc_floor(vregs: Val, i: Val, n: Val, loc_map: Val, floor: Val) -> Val {
    if (i >= n) {
        floor
    } else {
        let loc = loc_map.get((al_vec_ref(vregs, i))[0]);
        xa_air_ra_chk_gc_floor(vregs, al_wrap((i + 1)), n, loc_map, if (al_truthy(&(xa_air_ra_gc_slot_p(loc))) && (nth(1, loc) >= floor)) {
            al_wrap((nth(1, loc) + 1))
        } else {
            floor
        })
    }
}

/// Indexes a save plan by position.
pub fn xa_air_ra_chk_plan_map(plan: Val, m: Val) -> Val {
    if plan.is_none() {
        m
    } else {
        xa_air_ra_chk_plan_map(tail(plan), map_put(m, head(head(plan)), tail(head(plan))))
    }
}

/// Independent post-allocation soundness verifier checking liveness, R1/R2/R4 invariants, overlaps, alignment, constraints, flags, parcopies, and scrubs.
/// Post-RA soundness checker entry point. The arena region pass refuses an ambiguous function by raising, which
/// must not escape a verifier whose contract is `(ok-p errs)`, so that case is reported here as an ordinary error.
pub fn xa_air_ra_check_result(mfn: Val, target: Val, res: Val) -> Val {
    let pr = xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(mfn));
    let bid = nth(2, pr);
    if bid.is_none() {
        xa_air_ra_check_result_core(mfn, target, res, pr)
    } else {
        vec![None, vec![concat("arena-cfg ambiguous region stack at block ", bid.to_string())]]
    }
}

/// Full post-RA soundness check of one allocation, reached once the arena region CFG probe `pr` is unambiguous.
pub fn xa_air_ra_check_result_core(mfn: Val, target: Val, res: Val, pr: Val) -> Val {
    let order = xa_air_ra_lin_order(mfn);
    let liv = xa_air_ra_liveness(mfn, order, 0);
    let errs0 = if (!((nth(3, liv)).is_none())) {
        vec!["liveness worklist truncated before fixpoint"]
    } else {
        None
    };
    let ivinfo = xa_air_ra_build_intervals(mfn, order, nth(0, liv), nth(1, liv));
    let ivs = xa_air_ra_ivinfo_ivs(ivinfo);
    let clob_map = xa_air_ra_build_clob_map(
        target,
        xa_air_ra_ivinfo_safepoints(ivinfo),
        xa_air_ra_ivinfo_calls(ivinfo),
        xa_air_ra_ivinfo_clobbers(ivinfo)
    );
    let vregs = mfn[2];
    let nv = vregs.len();
    let loc_map = xa_air_ra_res_loc_map(res);
    let loc_vec = xa_air_ra_res_loc_vec(res);
    let counted_p = xa_air_ra_res_counted_p(res);
    let n_gc_slots = xa_air_ra_res_n_gc_slots(res);
    let saved_roots = xa_air_ra_res_saved_roots(res);
    let saved_rawsave = xa_air_ra_res_saved_rawsave(res);
    let saved_fpsave = xa_air_ra_res_saved_fpsave(res);
    let k_roots = xa_list_len(saved_roots);
    let saved_root_m = xa_air_ra_chk_saved_roots_set(saved_roots, counted_p, HashMap::new());
    let saved_raw_m = xa_air_ra_wl_set_loop(saved_rawsave, HashMap::new());
    let saved_fp_m = xa_air_ra_wl_set_loop(saved_fpsave, HashMap::new());
    let raw_bytes = xa_air_ra_res_raw_bytes(res);
    let tot_bytes = xa_air_ra_res_total_frame_bytes(res);
    let align = xa_air_ra_tgt_stack_align(target);
    let has_catch = (!mfn[5].is_none());
    let csp_m = xa_air_ra_chk_csp_map(order, mfn[3], xa_air_ra_ivinfo_blk_spans(ivinfo), HashMap::new());
    let has_sp = if (!mfn[4].is_none()) {
        true
    } else {
        if (!xa_air_ra_ivinfo_safepoints(ivinfo).is_none()) {
            true
        } else {
            if al_truthy(&(has_catch)) {
                has_catch
            } else {
                xa_air_ra_chk_gc_csp_p(map_keys(csp_m), csp_m)
            }
        }
    };
    let errs1 = (if al_truthy(&(counted_p)) { xa_air_ra_chk_saved_root_slots_order(saved_roots, 0, errs0) } else { (if (!(n_gc_slots == 0)) { cons("uncounted frame must have n-gc-slots = 0", errs0) } else { errs0 }) });
    let errs2 = if (al_truthy(&(has_sp)) && (!al_truthy(&(counted_p)))) {
        cons("safepointing/catch function must have counted frame", errs1)
    } else {
        errs1
    };
    let errs3 = if al_truthy(&(has_catch)) {
        {
            let __th_1 = errs2;
            let __th_2 = xa_air_ra_chk_all_present(xa_air_ra_tgt_root(target), saved_root_m, "has-catch root", __th_1);
            let __th_3 = xa_air_ra_chk_all_present(xa_air_ra_tgt_rawsave(target), saved_raw_m, "has-catch rawsave", __th_2);
            xa_air_ra_chk_all_present(xa_air_ra_tgt_fpsave(target), saved_fp_m, "has-catch fpsave", __th_3)
        }
    } else {
        errs2
    };
    let errs4 = if ((!vecp(loc_vec)) || (!(loc_vec.len() == nv))) {
        cons("loc-vec length mismatch", errs3)
    } else {
        xa_air_ra_chk_loc_vec(vregs, 0, nv, loc_vec, loc_map, errs3)
    };
    let chk = xa_air_ra_chk_ivs_loop(ivs, loc_map, target, counted_p, k_roots, n_gc_slots, saved_root_m, saved_raw_m, saved_fp_m, clob_map, HashMap::new(), HashMap::new(), errs4);
    let buckets = nth(0, chk);
    let raw_sizes = xa_air_ra_chk_plan_raw_sizes(xa_air_ra_res_save_plan(res), nth(1, chk));
    let errs5 = nth(2, chk);
    let rstats = xa_air_ra_chk_sum_raw_sizes(map_keys(raw_sizes), raw_sizes, 0, 0);
    let n16 = head(rstats);
    let n8 = tail(rstats);
    let eff_align = (if (n16 > 0) { xa_air_ra_max2(16, align) } else { align });
    let save_raw_bytes = al_wrap((8 * al_wrap(((if al_truthy(&(counted_p)) { 0 } else { k_roots }) + al_wrap((xa_list_len(saved_rawsave) + xa_list_len(saved_fpsave)))))));
    let req_raw = xa_air_ra_align_up(
        al_wrap((al_wrap((16 * n16)) + al_wrap((al_wrap((8 * n8)) + save_raw_bytes)))),
        eff_align
    );
    let hdr_gc_bytes = (if al_truthy(&(counted_p)) { al_wrap((8 * al_wrap((1 + n_gc_slots)))) } else { 0 });
    let errs6 = if (!(al_mod(raw_bytes, eff_align) == 0)) {
        cons(concat("raw-bytes not aligned to ", eff_align.to_string()), errs5)
    } else {
        errs5
    };
    let errs7 = if (raw_bytes < req_raw) {
        cons(
            concat("raw-bytes too small: ", concat(raw_bytes.to_string(), concat(" < ", req_raw.to_string()))),
            errs6
        )
    } else {
        errs6
    };
    let errs8 = if (tot_bytes < al_wrap((hdr_gc_bytes + raw_bytes))) {
        cons("total-frame-bytes smaller than hdr+gc+raw", errs7)
    } else {
        errs7
    };
    let errs9 = if ((align == 16) && (!(al_mod(tot_bytes, 16) == 0))) {
        cons("A64 total frame bytes not 16-byte aligned", errs8)
    } else {
        errs8
    };
    let errs10 = if ((align == 16) && al_truthy(&(counted_p)) && (!(al_mod(hdr_gc_bytes, 16) == 0))) {
        cons("A64 counted GC area not 16-byte aligned", errs9)
    } else {
        errs9
    };
    let errs11 = xa_air_ra_chk_all_buckets(map_keys(buckets), buckets, xa_air_ra_chk_adj_blks(mfn[3], 0, mfn[3].len(), HashMap::new()), xa_air_ra_chk_cc_roots(mfn, order), errs10);
    let errs12 = xa_air_ra_chk_moves_flags(xa_air_ra_res_moves(res), xa_air_ra_ivinfo_flag_ranges(ivinfo), errs11);
    let errs13 = xa_air_ra_chk_flag_clobs(xa_air_ra_ivinfo_flag_clobs(ivinfo), errs12);
    let mv_map = xa_air_ra_chk_index_moves(xa_air_ra_res_moves(res), HashMap::new());
    let errs14 = xa_air_ra_chk_constraints_blks(mfn[3], order, xa_air_ra_ivinfo_blk_spans(ivinfo), loc_map, mv_map, errs13);
    let errs15 = xa_air_ra_chk_parcopies(xa_air_ra_res_parcopies(res), errs14);
    let plan = xa_air_ra_res_save_plan(res);
    let owned_m = xa_air_ra_chk_owned_slots(vregs, 0, nv, loc_map, HashMap::new());
    let gc_floor = xa_air_ra_chk_gc_floor(vregs, 0, nv, loc_map, k_roots);
    let acfg_id_map = nth(0, pr);
    let acfg_arena_in = nth(1, pr);
    let acfg_cstk_in = nth(3, pr);
    let prec = xa_air_ra_chk_precise_blks(order, mfn[3], xa_air_ra_ivinfo_blk_spans(ivinfo), nth(0, liv), nth(1, liv), acfg_cstk_in, loc_map, xa_air_ra_build_vrep_map(vregs, 0, nv, HashMap::new()), target, counted_p, xa_air_ra_chk_plan_map(plan, HashMap::new()), xa_air_ra_chk_cc_roots(mfn, order), HashMap::new(), errs15);
    let errs16a = xa_air_ra_chk_arena_exits(xa_air_ra_ivinfo_arena_exits(ivinfo), xa_air_ra_res_scrub_plan(res), ivs, loc_map, target, tail(prec), head(prec));
    let errs16 = if (acfg_id_map.len() == 0) {
        errs16a
    } else {
        xa_air_ra_chk_arena_cfg_blks(order, xa_air_ra_mfn_blks(mfn), xa_air_ra_mfn_blks(mfn).len(), acfg_id_map, acfg_arena_in, acfg_cstk_in, errs16a)
    };
    let errs18 = xa_air_ra_chk_save_plan(plan, -1, csp_m, gc_floor, n_gc_slots, owned_m, target, errs16);
    let errs19 = if (xa_air_ra_tgt_name(target) == "aarch64") {
        xa_air_ra_chk_a64_csp_blks(mfn[3], 0, mfn[3].len(), counted_p, plan, errs18)
    } else {
        errs18
    };
    let final_errs = reverse(errs19);
    vec![final_errs.is_none(), final_errs]
}

/// AArch64 cold-safepoint kinds (W13-A): every MIR flag-256 instruction of blocks [i, n) is a flag-257 `l.alloc` or a
/// clobber-free `call` / `call.u` / `call.rt` that kept its safepoint and call bits (never `call.clo`, `call.ext*`, a
/// `nogc` or NHR-demoted call), and a plan holding a GC save slot needs a counted frame.
pub fn xa_air_ra_chk_a64_csp_blks(blks: Val, i: Val, n: Val, counted_p: Val, plan: Val, errs: Val) -> Val {
    if (i >= n) {
        if ((!al_truthy(&(counted_p))) && al_truthy(&(xa_air_ra_chk_plan_has_gc_p(plan)))) {
            cons("A64 cold-safepoint save plan holds a GC save slot in an uncounted frame", errs)
        } else {
            errs
        }
    } else {
        let ms = (al_vec_ref(blks, i))[4];
        xa_air_ra_chk_a64_csp_blks(blks, al_wrap((i + 1)), n, counted_p, plan, xa_air_ra_chk_a64_csp_insts(ms, 0, ms.len(), errs))
    }
}

/// Per-instruction body of xa-air-ra-chk-a64-csp-blks over minsts[i, n).
pub fn xa_air_ra_chk_a64_csp_insts(ms: Val, i: Val, n: Val, errs: Val) -> Val {
    if (i >= n) {
        errs
    } else {
        let mi = al_vec_ref(ms, i);
        let op = mi[0];
        let fl = mi[4];
        let bad = (
            (!((fl & 256) == 0)) &&
            (!(al_truthy(&(if (op == "l.alloc") {
                ((fl & 259) == 257)
            } else {
                (
                    ((op == "call") || ((op == "call.u") || (op == "call.rt"))) &&
                    (((fl & 3) == 3) && mi[3].is_none())
                )
            }))))
        );
        xa_air_ra_chk_a64_csp_insts(ms, al_wrap((i + 1)), n, if al_truthy(&(bad)) {
            cons(concat("A64 cold safepoint on an ineligible instruction: ", op.to_string()), errs)
        } else {
            errs
        })
    }
}

/// True when a save plan `((pos (reg save-loc rk) ...) ...)` uses a GC save slot.
pub fn xa_air_ra_chk_plan_has_gc_p(plan: Val) -> Val {
    if plan.is_none() {
        None
    } else if al_truthy(&(xa_air_ra_chk_ents_have_gc_p(tail(head(plan))))) {
        true
    } else {
        xa_air_ra_chk_plan_has_gc_p(tail(plan))
    }
}

/// True when one position's save entries use a GC save slot.
pub fn xa_air_ra_chk_ents_have_gc_p(ents: Val) -> Val {
    if ents.is_none() {
        None
    } else if al_truthy(&(xa_air_ra_gc_slot_p(nth(1, head(ents))))) {
        true
    } else {
        xa_air_ra_chk_ents_have_gc_p(tail(ents))
    }
}

/// Deterministic 50% `val` / 30% `i64` / 10% `f64` / 10% `simd` rep selector for synthetic stress benchmarks.
pub fn xa_air_ra_gen_rep_for(idx: Val) -> Val {
    let m = al_mod(idx, 10);
    if (m < 5) {
        "val"
    } else if (m < 8) {
        "i64"
    } else if (m == 8) {
        "f64"
    } else {
        "simd"
    }
}

/// Synthesizes a block's batch of typed virtual register descriptors for stress testing.
pub fn xa_air_ra_gen_blk_vregs(vid: Val, count: Val, base_idx: Val, acc: Val) -> Val {
    if (count <= 0) {
        reverse(acc)
    } else {
        let rep = xa_air_ra_gen_rep_for(al_wrap((base_idx + count)));
        let vr = xa_air_ra_mk_vreg(vid, concat("v", vid.to_string()), rep);
        xa_air_ra_gen_blk_vregs(al_wrap((vid + 1)), al_wrap((count - 1)), base_idx, cons(vr, acc))
    }
}

/// Synthesizes mixed GC, call, arithmetic, flag-def, FP, SIMD, and arena enter/exit instructions for one stress block.
pub fn xa_air_ra_gen_blk_insts(vids: Val, live_val: Val, live_i64: Val, live_f64: Val, live_simd: Val, bid: Val, in_arena: Val, acc: Val) -> Val {
    if vids.is_none() {
        reverse(acc)
    } else {
        let vid = head(vids);
        let rest = tail(vids);
        let idx = al_wrap((bid + vid));
        let rep = xa_air_ra_gen_rep_for(vid);
        let is_last = rest.is_none();
        if (al_truthy(&(in_arena)) && al_truthy(&(is_last)) && (al_mod(bid, 10) == 7)) {
            xa_air_ra_gen_blk_insts(rest, vid, live_i64, live_f64, live_simd, bid, None, cons(
                xa_air_ra_mk_minst(
                    "h.arena.exit",
                    vec![xa_air_ra_mk_use(live_val, sym("any"))],
                    vec![xa_air_ra_mk_def(vid, sym("any"))],
                    None,
                    33
                ),
                acc
            ))
        } else if ((!al_truthy(&(in_arena))) && acc.is_none() && (al_mod(bid, 10) == 4)) {
            xa_air_ra_gen_blk_insts(rest, vid, live_i64, live_f64, live_simd, bid, true, cons(
                xa_air_ra_mk_minst(
                    "h.cons",
                    vec![xa_air_ra_mk_use(live_val, sym("any"))],
                    vec![xa_air_ra_mk_def(vid, sym("any"))],
                    None,
                    1
                ),
                cons(xa_air_ra_mk_minst("h.arena.enter", None, None, None, 16), acc)
            ))
        } else if (rep == "val") {
            let is_call = (al_mod(idx, 5) == 0);
            let is_sp = (al_mod(idx, 3) == 0);
            xa_air_ra_gen_blk_insts(rest, vid, live_i64, live_f64, live_simd, bid, in_arena, cons(
                xa_air_ra_mk_minst(
                    (if al_truthy(&(is_call)) { "call" } else { (if al_truthy(&(is_sp)) { "h.cons" } else { "h.car" }) }),
                    vec![xa_air_ra_mk_use(live_val, sym("any"))],
                    vec![xa_air_ra_mk_def(vid, sym("any"))],
                    None,
                    (if al_truthy(&(is_call)) { 3 } else { (if al_truthy(&(is_sp)) { 1 } else { 0 }) })
                ),
                acc
            ))
        } else if (rep == "i64") {
            let is_fdef = (if al_truthy(&(is_last)) { (al_mod(bid, 10) == 4) } else { None });
            xa_air_ra_gen_blk_insts(rest, live_val, vid, live_f64, live_simd, bid, in_arena, cons(
                xa_air_ra_mk_minst(
                    (if al_truthy(&(is_fdef)) { "l.add.ovf" } else { "l.add" }),
                    vec![xa_air_ra_mk_use(live_i64, sym("any"))],
                    vec![xa_air_ra_mk_def(vid, sym("any"))],
                    None,
                    (if al_truthy(&(is_fdef)) { 4 } else { 0 })
                ),
                acc
            ))
        } else if (rep == "f64") {
            xa_air_ra_gen_blk_insts(rest, live_val, live_i64, vid, live_simd, bid, in_arena, cons(
                xa_air_ra_mk_minst(
                    "l.fadd",
                    vec![xa_air_ra_mk_use(live_f64, sym("fp"))],
                    vec![xa_air_ra_mk_def(vid, sym("fp"))],
                    None,
                    0
                ),
                acc
            ))
        } else {
            xa_air_ra_gen_blk_insts(rest, live_val, live_i64, live_f64, vid, bid, in_arena, cons(
                xa_air_ra_mk_minst(
                    "v.add",
                    vec![xa_air_ra_mk_use(live_simd, sym("fp"))],
                    vec![xa_air_ra_mk_def(vid, sym("fp"))],
                    None,
                    0
                ),
                acc
            ))
        }
    }
}

/// Generates a contiguous list of sequential vreg IDs for stress-block parameters or body defs.
pub fn xa_air_ra_gen_vid_list(start: i64, cnt: i64, acc: XaAirRaIset) -> XaAirRaIset {
    if (cnt <= 0) {
        reverse(acc)
    } else {
        xa_air_ra_gen_vid_list(al_wrap((start + 1)), al_wrap((cnt - 1)), cons(start, acc))
    }
}

/// Constructs a cyclic CFG with loops, diamonds, cold blocks, arena regions, and swapping edge copies for stress testing.
pub fn xa_air_ra_gen_stress_loop(bid: Val, n_blks: Val, vpb: Val, next_vid: Val, live_val: Val, live_i64: Val, live_f64: Val, live_simd: Val, vreg_acc: Val, blk_acc: Val) -> Val {
    if (bid >= n_blks) {
        xa_air_ra_mk_mfn(
            "stress_fn",
            xa_air_list_to_vec(reverse(vreg_acc)),
            xa_air_list_to_vec(reverse(blk_acc)),
            true,
            None,
            None
        )
    } else {
        let is_entry = (bid == 0);
        let rem_blks = al_wrap((n_blks - bid));
        let mod10 = al_mod(bid, 10);
        let is_loop_hdr = ((!al_truthy(&(is_entry))) && ((mod10 == 2) && (rem_blks >= 3)));
        let is_loop_body = ((!al_truthy(&(is_entry))) && ((mod10 == 3) && (bid >= 3)));
        let is_diamond_split = ((!al_truthy(&(is_entry))) && ((mod10 == 4) && (rem_blks >= 4)));
        let is_diamond_join = ((!al_truthy(&(is_entry))) && (mod10 == 7));
        let is_cold = ((!al_truthy(&(is_entry))) && ((mod10 == 9) && (al_wrap((bid + 1)) < n_blks)));
        let n_params = (if al_truthy(&(is_entry)) { 4 } else { (if (al_truthy(&(is_loop_hdr)) || al_truthy(&(is_diamond_join))) { 2 } else { 0 }) });
        let n_body = xa_air_ra_max2(2, al_wrap((vpb - n_params)));
        let pvids = xa_air_ra_gen_vid_list(next_vid, n_params, None);
        let bvids = xa_air_ra_gen_vid_list(al_wrap((next_vid + n_params)), n_body, None);
        let p_vregs = (if al_truthy(&(is_entry)) { vec![
            xa_air_ra_mk_vreg(nth(0, pvids), "p_val", "val"),
            xa_air_ra_mk_vreg(nth(1, pvids), "p_i64", "i64"),
            xa_air_ra_mk_vreg(nth(2, pvids), "p_f64", "f64"),
            xa_air_ra_mk_vreg(nth(3, pvids), "p_simd", "simd")
        ] } else { (if (n_params == 2) { vec![
            xa_air_ra_mk_vreg(nth(0, pvids), concat("p", (nth(0, pvids)).to_string()), "val"),
            xa_air_ra_mk_vreg(nth(1, pvids), concat("p", (nth(1, pvids)).to_string()), "val")
        ] } else { None }) });
        let b_vregs = xa_air_ra_gen_blk_vregs(al_wrap((next_vid + n_params)), n_body, bid, None);
        let lv0 = (if al_truthy(&(is_entry)) { nth(0, pvids) } else { (if (n_params == 2) { nth(0, pvids) } else { live_val }) });
        let li0 = (if al_truthy(&(is_entry)) { nth(1, pvids) } else { live_i64 });
        let lf0 = (if al_truthy(&(is_entry)) { nth(2, pvids) } else { live_f64 });
        let ls0 = (if al_truthy(&(is_entry)) { nth(3, pvids) } else { live_simd });
        let in_arena0 = (mod10 == 7);
        let body_insts = xa_air_ra_gen_blk_insts(bvids, lv0, li0, lf0, ls0, bid, in_arena0, None);
        let last_bvid = nth(al_wrap((n_body - 1)), bvids);
        let ret_inst = if (al_wrap((bid + 1)) == n_blks) {
            vec![xa_air_ra_mk_minst("ret", vec![xa_air_ra_mk_use(lv0, sym("any"))], None, None, 0)]
        } else {
            vec![
                xa_air_ra_mk_minst(
                    (if al_truthy(&(is_diamond_split)) { "br" } else { "jump" }),
                    vec![xa_air_ra_mk_use(last_bvid, sym("any"))],
                    None,
                    None,
                    (if al_truthy(&(is_diamond_split)) { 8 } else { 0 })
                )
            ]
        };
        let minsts = xa_append_fast(body_insts, ret_inst);
        let next_bid = al_wrap((bid + 1));
        let succs = (if (next_bid == n_blks) { None } else { (if al_truthy(&(is_loop_body)) { vec![al_wrap((bid - 1)), next_bid] } else { (if al_truthy(&(is_diamond_split)) { vec![next_bid, al_wrap((bid + 2))] } else { (if ((mod10 == 5) && (al_wrap((bid + 2)) < n_blks)) { vec![al_wrap((bid + 2))] } else { vec![next_bid] }) }) }) });
        let ecs = (if al_truthy(&(is_loop_body)) { {
            let hdr_p0 = al_wrap((next_vid - vpb));
            let hdr_p1 = al_wrap((hdr_p0 + 1));
            vec![vec![al_wrap((bid - 1)), vec![cons(hdr_p0, hdr_p1), cons(hdr_p1, hdr_p0)]]]
        } } else { (if ((al_mod(next_bid, 10) == 2) && (al_wrap((next_bid + 3)) <= n_blks)) { {
            let np0 = al_wrap((next_vid + al_wrap((n_params + n_body))));
            let np1 = al_wrap((np0 + 1));
            vec![vec![next_bid, vec![cons(np0, lv0), cons(np1, lv0)]]]
        } } else { (if ((al_mod(next_bid, 10) == 7) && (next_bid < n_blks)) { {
            let np0 = al_wrap((next_vid + al_wrap((n_params + n_body))));
            let np1 = al_wrap((np0 + 1));
            vec![vec![next_bid, vec![cons(np0, lv0), cons(np1, lv0)]]]
        } } else { (if ((mod10 == 5) && (al_wrap((bid + 2)) < n_blks) && (al_mod(al_wrap((bid + 2)), 10) == 7)) { {
            let np0 = al_wrap((next_vid + al_wrap((n_params + al_wrap((n_body + vpb))))));
            let np1 = al_wrap((np0 + 1));
            vec![vec![al_wrap((bid + 2)), vec![cons(np0, lv0), cons(np1, lv0)]]]
        } } else { None }) }) }) });
        let blk = xa_air_ra_mk_mblk(bid, concat("b", bid.to_string()), is_cold, pvids, minsts, succs, ecs);
        let vreg_acc1 = xa_rev_prepend(b_vregs, xa_rev_prepend(p_vregs, vreg_acc));
        xa_air_ra_gen_stress_loop(al_wrap((bid + 1)), n_blks, vpb, al_wrap((next_vid + al_wrap((n_params + n_body)))), lv0, li0, lf0, ls0, vreg_acc1, cons(blk, blk_acc))
    }
}

/// Builds a parameterized synthetic MIR stress function (minimum 6 blocks, 4 vregs/block) for benchmarking and verification.
pub fn xa_air_ra_gen_stress_mfn(n_blks: Val, vregs_per_blk: Val) -> Val {
    let nb = xa_air_ra_max2(6, n_blks);
    let vpb = xa_air_ra_max2(4, vregs_per_blk);
    xa_air_ra_gen_stress_loop(0, nb, vpb, 0, 0, 1, 2, 3, None, None)
}

/// Pure benchmark runner & self-test suite (covers all 12 audit fixes!)
/// Sums the total sequentialized moves emitted across all resolved CFG edge parallel copies for benchmark stats.
pub fn xa_air_ra_count_parcopy_movs(pcs: Val, acc: Val) -> Val {
    if pcs.is_none() {
        acc
    } else {
        xa_air_ra_count_parcopy_movs(tail(pcs), al_wrap((acc + xa_list_len(nth(2, head(pcs))))))
    }
}

/// `v[i] = l.val.bits v[i-1]` for i in [i, n] (the copy chain of xa-air-ra-cc-chain-mfn), in order.
pub fn xa_air_ra_cc_chain_insts(i: Val, n: Val, acc: Val) -> Val {
    if (i > n) {
        reverse(acc)
    } else {
        xa_air_ra_cc_chain_insts(al_wrap((i + 1)), n, cons(
            xa_air_ra_mk_minst(
                "l.val.bits",
                vec![xa_air_ra_mk_use(al_wrap((i - 1)), sym("any"))],
                vec![xa_air_ra_mk_def(i, sym("any"))],
                None,
                0
            ),
            acc
        ))
    }
}

/// Vregs `0..n` of the copy-chain test function.
pub fn xa_air_ra_cc_chain_vregs(i: Val, n: Val, acc: Val) -> Val {
    if (i > n) {
        reverse(acc)
    } else {
        xa_air_ra_cc_chain_vregs(al_wrap((i + 1)), n, cons(xa_air_ra_mk_vreg(i, concat("c", number_to_string(i)), "i64"), acc))
    }
}

/// Two-block function whose entry chains `n` pure copies off parameter 0 (each copy's class root lies one hop further
/// away), the exit returning the last copy and the parameter: copy classes deeper than 64 hops must fall back to
/// singletons in both the allocator and the checker.
pub fn xa_air_ra_cc_chain_mfn(n: Val) -> Val {
    xa_air_ra_mk_mfn(
        "cc_chain",
        xa_air_list_to_vec(xa_air_ra_cc_chain_vregs(0, n, None)),
        xa_air_list_to_vec(
            vec![
                xa_air_ra_mk_mblk(
                    0,
                    "entry",
                    None,
                    vec![0],
                    xa_air_list_to_vec(
                        xa_append_fast(
                            xa_air_ra_cc_chain_insts(1, n, None),
                            vec![xa_air_ra_mk_minst("jump", None, None, None, 0)]
                        )
                    ),
                    vec![1],
                    None
                ),
                xa_air_ra_mk_mblk(
                    1,
                    "exit",
                    None,
                    None,
                    xa_air_list_to_vec(
                        vec![
                            xa_air_ra_mk_minst(
                                "ret",
                                vec![xa_air_ra_mk_use(n, sym("any")), xa_air_ra_mk_use(0, sym("any"))],
                                None,
                                None,
                                0
                            )
                        ]
                    ),
                    None,
                    None
                )
            ]
        ),
        None,
        None,
        None
    )
}

/// True when the full allocation of the `n`-copy chain passes the checker on `target`.
pub fn xa_air_ra_cc_chain_ok_p(n: Val, target: Val) -> Val {
    let mfn = xa_air_ra_cc_chain_mfn(n);
    (!((nth(0, xa_air_ra_check_result(mfn, target, xa_air_ra_allocate(mfn, target)))).is_none()))
}

/// Compare both root walkers directly so the test cannot take the sparse dispatch in both arms.
// local
fn xa_air_ra_ccd_parity_p(cand: Val, ds: Val, defs: Val, n: Val, expected: Val) -> Val {
    let dense = xa_air_ra_sort_car(xa_air_ra_ccd_dense_roots(cand, ds, defs, n));
    let sparse_cnt = xa_air_ra_cc_count_list(defs, xa_air_ra_cc_want(ds, cand, HashMap::new()));
    let sparse = xa_air_ra_sort_car(xa_air_ra_cc_roots_loop(ds, cand, sparse_cnt, None));
    ((dense == sparse) && (dense == expected))
}

/// Build a chain rooted at 0. The 64th copy qualifies and the 65th must not get a root event.
// local
fn xa_air_ra_ccd_test_chain(d: i64, cand: Val, ds: Val, expected: Val) -> Val {
    if (d == 0) {
        xa_air_ra_ccd_parity_p(cand, ds, cons(0, ds), 66, expected)
    } else {
        xa_air_ra_ccd_test_chain(al_wrap((d - 1)), map_put(cand, d, al_wrap((d - 1))), cons(d, ds), (if (d <= 64) { cons(cons(d, 0), expected) } else { expected }))
    }
}

/// Exercise the hop boundary, a cycle, and links with redefined or missing sources.
// local
fn xa_air_ra_ccd_test_p() -> Val {
    if al_truthy(&(xa_air_ra_ccd_test_chain(65, HashMap::new(), None, None))) {
        xa_air_ra_ccd_parity_p(HashMap::from([(0, 1), (1, 2), (2, 3), (3, 4), (4, 5), (6, 7), (7, 6), (8, 9)]), vec![0, 1, 2, 3, 4, 6, 7, 8], vec![0, 1, 2, 3, 4, 5, 5, 6, 7, 8], 10, vec![cons(0, 4), cons(1, 4), cons(2, 4), cons(3, 4)])
    } else {
        None
    }
}

/// Runs and verifies both `allocate` and `allocate-fast` on a MIR function and returns pass flags and frame metrics.
pub fn xa_air_ra_bench_run(mfn: Val, target: Val) -> Val {
    let r_full = xa_air_ra_allocate(mfn, target);
    let c_full = xa_air_ra_check_result(mfn, target, r_full);
    let r_fast = xa_air_ra_allocate_fast(mfn, target);
    let c_fast = xa_air_ra_check_result(mfn, target, r_fast);
    vec![
        nth(0, c_full),
        nth(0, c_fast),
        mfn[2].len(),
        mfn[3].len(),
        xa_air_ra_res_n_gc_slots(r_full),
        xa_air_ra_res_n_gc_slots(r_fast),
        xa_air_ra_res_raw_bytes(r_full),
        xa_air_ra_count_parcopy_movs(xa_air_ra_res_parcopies(r_full), 0),
        nth(1, c_full),
        nth(1, c_fast)
    ]
}

/// Executes a resolved sequential move list against a symbolic register/slot environment for parallel-copy testing.
pub fn xa_air_ra_sim_parcopy_apply(movs: Val, env: Val) -> Val {
    if movs.is_none() {
        env
    } else {
        let m = head(movs);
        let dst = nth(1, m);
        let src = nth(2, m);
        let val = (if env.contains_key(src) { env.get(src) } else { src });
        xa_air_ra_sim_parcopy_apply(tail(movs), map_put(env, dst, val))
    }
}

/// Populates distinct symbolic initial values for every location referenced by a parallel-copy test case.
pub fn xa_air_ra_sim_init_env(copies: Val, env: Val) -> Val {
    if copies.is_none() {
        env
    } else {
        let p = head(copies);
        let d = head(p);
        let s = tail(p);
        let e1 = (if env.contains_key(d) { env } else { map_put(env, d, concat("V_", format_sexp(d))) });
        let e2 = (if e1.contains_key(s) { e1 } else { map_put(e1, s, concat("V_", format_sexp(s))) });
        xa_air_ra_sim_init_env(tail(copies), e2)
    }
}

/// Checks that each parallel-copy destination ends up holding the exact initial symbolic value of its source.
pub fn xa_air_ra_sim_verify_copies(copies: Val, init_env: Val, end_env: Val) -> Val {
    if copies.is_none() {
        true
    } else {
        let p = head(copies);
        let d = head(p);
        let s = tail(p);
        let want = init_env.get(s);
        let got = end_env.get(d);
        if (want == got) {
            xa_air_ra_sim_verify_copies(tail(copies), init_env, end_env)
        } else {
            None
        }
    }
}

/// Predicate asserting that a simulated parallel-copy move sequence contains no direct slot-to-slot moves.
pub fn xa_air_ra_sim_no_mem2mem(movs: Val) -> Val {
    if movs.is_none() {
        true
    } else if (pairp(head(movs)) &&
        al_eq(head(head(movs)), sym("mov")) &&
        al_truthy(&(xa_air_ra_parcopy_slot_p(nth(1, head(movs))))) &&
        al_truthy(&(xa_air_ra_parcopy_slot_p(nth(2, head(movs)))))) {
        None
    } else {
        xa_air_ra_sim_no_mem2mem(tail(movs))
    }
}

/// End-to-end oracle testing `xa-air-ra-resolve-parcopy` for error-free, mem-to-mem-free semantic equivalence.
pub fn xa_air_ra_sim_parcopy_check_p(copies: Val, tmp_reg: Val) -> Val {
    let movs = xa_air_ra_resolve_parcopy(copies, tmp_reg);
    if (pairp(movs) && al_eq(head(movs), sym("err"))) {
        None
    } else {
        let init_env = xa_air_ra_sim_init_env(copies, HashMap::new());
        let end_env = xa_air_ra_sim_parcopy_apply(movs, init_env);
        if al_truthy(&(xa_air_ra_sim_no_mem2mem(movs))) {
            xa_air_ra_sim_verify_copies(copies, init_env, end_env)
        } else {
            None
        }
    }
}

/// Reuses a spill home for disjoint intervals but not for a touching interval; traced and raw homes never alias.
pub fn xa_air_ra_spill_homes_test() -> Val {
    let gc0 = vec![0, "val", 0, 2];
    let raw0 = vec![1, "i64", 1, 2];
    let gc1 = vec![2, "val", 2, 4];
    let gc2 = vec![3, "val", 3, 4];
    let simd0 = vec![4, "simd", 3, 4];
    let st = vec![HashMap::new(), None, vec![gc1, simd0, gc2, raw0, gc0], None, 0];
    let homes = xa_air_ra_lx_spill_homes(st, true);
    let locs = homes[0];
    (
        (homes[1] == 2) &&
        (
            (homes[2] == 1) &&
            (
                (homes[3].get(0) == 16) &&
                (
                    (locs.get(0) == locs.get(3)) &&
                    (
                        (!(locs.get(0) == locs.get(2))) &&
                        ((locs.get(1) == locs.get(4)) && (!(locs.get(0) == locs.get(1))))
                    )
                )
            )
        )
    )
}

/// Builds a synthetic `nv`-vreg 3-block diamond/loop MIR function to verify multi-word bitmask liveness equals general.
pub fn xa_air_ra_mk_liv_test_vregs(i: Val, nv: Val, acc: Val) -> Val {
    if (i >= nv) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        xa_air_ra_mk_liv_test_vregs(al_wrap((i + 1)), nv, cons(xa_air_ra_mk_vreg(i, concat("v", i.to_string()), "i64"), acc))
    }
}

/// Verifies `xa-air-ra-liveness` matches `xa-air-ra-liveness-general` identically for `nv` vregs (covering 120- and 240-bit paths).
pub fn xa_air_ra_liv_multi_ok_p(nv: Val) -> Val {
    let hi = al_wrap((nv - 1));
    let mid = al_wrap(al_div(nv, 2));
    let b0 = xa_air_ra_mk_mblk(
        0,
        "entry",
        None,
        vec![0],
        xa_air_list_to_vec(
            vec![
                xa_air_ra_mk_minst(
                    "l.add",
                    vec![xa_air_ra_mk_use(0, sym("any"))],
                    vec![xa_air_ra_mk_def(mid, sym("any"))],
                    None,
                    0
                ),
                xa_air_ra_mk_minst("br", vec![xa_air_ra_mk_use(mid, sym("any"))], None, None, 0)
            ]
        ),
        vec![1, 2],
        None
    );
    let b1 = xa_air_ra_mk_mblk(
        1,
        "loop",
        None,
        vec![1],
        xa_air_list_to_vec(
            vec![
                xa_air_ra_mk_minst(
                    "l.add",
                    vec![xa_air_ra_mk_use(1, sym("any")), xa_air_ra_mk_use(mid, sym("any"))],
                    vec![xa_air_ra_mk_def(hi, sym("any"))],
                    None,
                    0
                ),
                xa_air_ra_mk_minst("br", vec![xa_air_ra_mk_use(hi, sym("any"))], None, None, 0)
            ]
        ),
        vec![1, 2],
        vec![vec![1, vec![cons(1, hi)]]]
    );
    let b2 = xa_air_ra_mk_mblk(
        2,
        "done",
        None,
        None,
        xa_air_list_to_vec(
            vec![
                xa_air_ra_mk_minst(
                    "ret",
                    vec![xa_air_ra_mk_use(0, sym("any")), xa_air_ra_mk_use(hi, sym("any"))],
                    None,
                    None,
                    0
                )
            ]
        ),
        None,
        None
    );
    let mfn = xa_air_ra_mk_mfn(
        "liv_multi",
        xa_air_ra_mk_liv_test_vregs(0, nv, None),
        vec![b0, b1, b2],
        None,
        None,
        None
    );
    let ord = vec![0, 1, 2];
    let lbm = xa_air_ra_liveness(mfn, ord, 0);
    let lgn = xa_air_ra_liveness_general(mfn, ord, 0);
    ((nth(0, lbm) == nth(0, lgn)) && (nth(1, lbm) == nth(1, lgn)))
}

/// A clobber-only point inside a range is still interesting even when it clobbers only a reserved register.
pub fn xa_air_ra_compact_crossing_test(target: Val) -> Val {
    let clobs = vec![cons(2, xa_air_ra_tgt_reserved(target))];
    let xpc = xa_air_ra_xp_context(None, None, clobs, None);
    let xq = xa_air_ra_xq_context(xpc, xa_air_ra_build_clob_map(target, None, None, clobs), target, 4);
    let next = xq[5];
    let kinds = xq[2];
    let masks = xq[3];
    (
        (xa_air_ra_xq_ranges(vec![cons(0, 4)], next, kinds, masks, 0, 0) == cons(8, 0)) &&
        (xa_air_ra_xq_ranges(vec![cons(2, 4)], next, kinds, masks, 0, 0)).is_none()
    )
}

/// The `(ae-pos res-vids closing-rid)` descriptor of the arena exit that closes region `rid`, for self-tests.
pub fn xa_air_ra_ae_with_rid(aes: Val, rid: Val) -> Val {
    if aes.is_none() {
        None
    } else if (nth(2, head(aes)) == rid) {
        head(aes)
    } else {
        xa_air_ra_ae_with_rid(tail(aes), rid)
    }
}

/// True when the scrub plan of arena exit `ae` covers the allocated location of every vreg id in `vids`, which is
/// how a self-test asserts that a dead arena-born root is actually zeroed before the region is rewound.
pub fn xa_air_ra_ae_scrubs_p(res: Val, ae: Val, vids: Val) -> Val {
    let entry = xa_air_ra_chk_ae_find(nth(0, ae), xa_air_ra_res_scrub_plan(res));
    if entry.is_none() {
        None
    } else {
        xa_air_ra_ae_scrubs_locs_p(xa_air_ra_res_loc_map(res), nth(1, entry), vids)
    }
}

/// Tail-recursive membership half of the arena-exit scrub assertion over a vreg id list.
pub fn xa_air_ra_ae_scrubs_locs_p(loc_map: Val, locs: Val, vids: Val) -> Val {
    if vids.is_none() {
        true
    } else if loc_map.get(head(vids)).is_none() {
        None
    } else if (!(al_truthy(&(xa_air_ra_in_list_p(loc_map.get(head(vids)), locs))))) {
        None
    } else {
        xa_air_ra_ae_scrubs_locs_p(loc_map, locs, tail(vids))
    }
}

/// The cold handler block `hnd` (id `bid`) of the arena-edge fixtures, jumping to block `succ`.
pub fn xa_air_ra_arena_edge_hnd(bid: Val, succ: Val) -> Val {
    xa_air_ra_mk_mblk_h(
        bid,
        "hnd",
        true,
        true,
        None,
        vec![xa_air_ra_mk_minst("jump", None, None, None, 0)],
        vec![succ],
        None
    )
}

/// The returning exit block (id `bid`) of the arena-edge fixtures.
pub fn xa_air_ra_arena_edge_ret(bid: Val) -> Val {
    xa_air_ra_mk_mblk(
        bid,
        "exit",
        None,
        None,
        vec![xa_air_ra_mk_minst("ret", None, None, None, 0)],
        None,
        None
    )
}

/// An arena-edge fixture `(mfn . blamed-block)` over `blocks`, with two spare val vregs.
pub fn xa_air_ra_arena_edge_mfn(nm: Val, blocks: Val, blame: Val) -> Val {
    cons(
        xa_air_ra_mk_mfn(
            nm,
            xa_air_list_to_vec(vec![xa_air_ra_mk_vreg(0, "ev0", "val"), xa_air_ra_mk_vreg(1, "ev1", "val")]),
            xa_air_list_to_vec(blocks),
            true,
            true,
            None
        ),
        blame
    )
}

/// Hand-built MIR functions probing which edges into a snapshot-seeded handler `hnd` the region checks compare, as
/// `(mfn . blamed-block)` (nil: accepted); each block lists its normal successors, the rest of its successors being
/// abnormal catch edges. `"diamond"` and `"loop"` jump into `hnd` normally (one arm, one back edge) after its frame
/// closed, `"open"` jumps in from inside the frame from a block with no call, `"reenter"` unwinds to `hnd` and then
/// jumps there after closing the frame and opening a region, `"unreached"` merges two stacks into a handler only an
/// unreachable `h.catch.enter` names, and `"m3"` / `"m4"` jump into `hnd` from inside its own open frame after
/// opening a region (with and without a call). Accepted: `"closed"` unwinds from a block that closes the frame with
/// the handler's stack restored, `"m1"` opens a region around the whole frame in one block, and `"m2"` opens a region
/// after closing the frame, so each unwind edge's block exit stack differs from the handler's snapshot.
pub fn xa_air_ra_arena_edge_fixture(which: Val) -> Val {
    let ce = xa_air_ra_mk_minst("h.catch.enter", None, None, None, 65);
    let cx = xa_air_ra_mk_minst("h.catch.exit", None, None, None, 129);
    let ae = xa_air_ra_mk_minst("h.arena.enter", None, None, None, 16);
    let ax = xa_air_ra_mk_minst("h.arena.exit", None, None, None, 33);
    let call = xa_air_ra_mk_minst("call", None, None, None, 3);
    let jmp = xa_air_ra_mk_minst("jump", None, None, None, 0);
    let br = xa_air_ra_mk_minst("br", None, None, None, 0);
    if (which == "diamond") {
        xa_air_ra_arena_edge_mfn("arena_edge_diamond", vec![
            xa_air_ra_mk_mblk_hn(
                0,
                "entry",
                None,
                None,
                None,
                vec![ce, call, cx, br],
                vec![1, 2, 3],
                vec![1, 2],
                None,
                vec![cons(0, 3)]
            ),
            xa_air_ra_mk_mblk(1, "left", None, None, vec![ae, jmp], vec![3], None),
            xa_air_ra_mk_mblk(2, "right", None, None, vec![jmp], vec![4], None),
            xa_air_ra_arena_edge_hnd(3, 4),
            xa_air_ra_arena_edge_ret(4)
        ], 3)
    } else if (which == "loop") {
        xa_air_ra_arena_edge_mfn("arena_edge_loop", vec![
            xa_air_ra_mk_mblk_hn(
                0,
                "entry",
                None,
                None,
                None,
                vec![ce, call, cx, jmp],
                vec![1, 2],
                vec![2],
                None,
                vec![cons(0, 1)]
            ),
            xa_air_ra_arena_edge_hnd(1, 2),
            xa_air_ra_mk_mblk(2, "body", None, None, vec![ae, call, br], vec![1, 3], None),
            xa_air_ra_arena_edge_ret(3)
        ], 1)
    } else if (which == "open") {
        xa_air_ra_arena_edge_mfn("arena_edge_open", vec![
            xa_air_ra_mk_mblk_hn(
                0,
                "entry",
                None,
                None,
                None,
                vec![ce, br],
                vec![1, 2, 3],
                vec![1, 2],
                None,
                vec![cons(0, 3)]
            ),
            xa_air_ra_mk_mblk(1, "left", None, None, vec![ae, jmp], vec![3], None),
            xa_air_ra_mk_mblk(2, "right", None, None, vec![cx, jmp], vec![4], None),
            xa_air_ra_arena_edge_hnd(3, 4),
            xa_air_ra_arena_edge_ret(4)
        ], 3)
    } else if (which == "reenter") {
        xa_air_ra_arena_edge_mfn("arena_edge_reenter", vec![
            xa_air_ra_mk_mblk_hn(
                0,
                "entry",
                None,
                None,
                None,
                vec![ce, call, cx, ae, jmp],
                vec![1],
                vec![1],
                None,
                vec![cons(0, 1)]
            ),
            xa_air_ra_arena_edge_hnd(1, 2),
            xa_air_ra_arena_edge_ret(2)
        ], 1)
    } else if (which == "unreached") {
        xa_air_ra_arena_edge_mfn("arena_edge_unreached", vec![
            xa_air_ra_mk_mblk(0, "entry", None, None, vec![br], vec![1, 2], None),
            xa_air_ra_mk_mblk(1, "left", None, None, vec![ae, jmp], vec![3], None),
            xa_air_ra_mk_mblk(2, "right", None, None, vec![jmp], vec![3], None),
            xa_air_ra_mk_mblk_h(
                3,
                "hnd",
                true,
                true,
                None,
                vec![xa_air_ra_mk_minst("ret", None, None, None, 0)],
                None,
                None
            ),
            xa_air_ra_mk_mblk_hn(
                4,
                "dead",
                None,
                None,
                None,
                vec![ce, jmp],
                vec![3],
                vec![3],
                None,
                vec![cons(0, 3)]
            )
        ], 3)
    } else if (which == "m3") {
        xa_air_ra_arena_edge_mfn("arena_edge_m3", vec![
            xa_air_ra_mk_mblk_hn(
                0,
                "entry",
                None,
                None,
                None,
                vec![ce, ae, call, jmp],
                vec![1],
                vec![1],
                None,
                vec![cons(0, 1)]
            ),
            xa_air_ra_arena_edge_hnd(1, 2),
            xa_air_ra_arena_edge_ret(2)
        ], 1)
    } else if (which == "m4") {
        xa_air_ra_arena_edge_mfn("arena_edge_m4", vec![
            xa_air_ra_mk_mblk_hn(
                0,
                "entry",
                None,
                None,
                None,
                vec![ce, ae, jmp],
                vec![1],
                vec![1],
                None,
                vec![cons(0, 1)]
            ),
            xa_air_ra_arena_edge_hnd(1, 2),
            xa_air_ra_arena_edge_ret(2)
        ], 1)
    } else if (which == "m1") {
        xa_air_ra_arena_edge_mfn("arena_edge_m1", vec![
            xa_air_ra_mk_mblk_hn(
                0,
                "entry",
                None,
                None,
                None,
                vec![ae, ce, call, cx, ax, jmp],
                vec![1, 2],
                vec![2],
                None,
                vec![cons(1, 1)]
            ),
            xa_air_ra_mk_mblk_h(1, "hnd", true, true, None, vec![ax, jmp], vec![2], None),
            xa_air_ra_arena_edge_ret(2)
        ], None)
    } else if (which == "m2") {
        xa_air_ra_arena_edge_mfn("arena_edge_m2", vec![
            xa_air_ra_mk_mblk_hn(
                0,
                "entry",
                None,
                None,
                None,
                vec![ce, call, cx, ae, jmp],
                vec![1, 2],
                vec![2],
                None,
                vec![cons(0, 1)]
            ),
            xa_air_ra_arena_edge_hnd(1, 3),
            xa_air_ra_mk_mblk(2, "b1", None, None, vec![ax, jmp], vec![3], None),
            xa_air_ra_arena_edge_ret(3)
        ], None)
    } else {
        xa_air_ra_arena_edge_mfn("arena_edge_closed", vec![
            xa_air_ra_mk_mblk_hn(
                0,
                "entry",
                None,
                None,
                None,
                vec![
                    ce,
                    ae,
                    xa_air_ra_mk_minst("call", None, vec![xa_air_ra_mk_def(0, sym("any"))], None, 3),
                    xa_air_ra_mk_minst(
                        "h.arena.exit",
                        vec![xa_air_ra_mk_use(0, sym("any"))],
                        vec![xa_air_ra_mk_def(1, sym("any"))],
                        None,
                        33
                    ),
                    cx,
                    jmp
                ],
                vec![1, 2],
                vec![2],
                None,
                vec![cons(0, 1)]
            ),
            xa_air_ra_arena_edge_hnd(1, 2),
            xa_air_ra_mk_mblk(
                2,
                "join",
                None,
                None,
                vec![xa_air_ra_mk_minst("ret", None, None, None, 0)],
                None,
                None
            )
        ], None)
    }
}

/// AIR source of arena-edge shape `which` (`"m1"` .. `"m4"` of xa-air-ra-arena-edge-fixture, and `"m5"`: a block
/// inside the handler's open frame, with no catch edge of its own, opening a region and jumping into the handler) for
/// the AIR-to-MIR bridge and the backend MIR builders, which derive each block's exact normal successors themselves.
pub fn xa_air_ra_arena_edge_air(which: Val) -> Val {
    let hd = "(func f ((x val)) -> (val) (attrs (effects alloc move hp trap) (caps)) (block entry ((x val)) ";
    let tl = " (block hnd () (attrs handler) (jump join)) (block join () (ret x)))";
    if (which == "m1") {
        concat(hd, "(h.arena.enter) (h.catch.enter (blk hnd)) (= (y val) (call.clo x)) (h.catch.exit)", " (= (z val) (h.arena.exit y)) (jump join))", " (block hnd () (attrs handler) (= (w val) (h.arena.exit x)) (jump join)) (block join () (ret x)))")
    } else if (which == "m2") {
        concat(hd, "(h.catch.enter (blk hnd)) (= (y val) (call.clo x)) (h.catch.exit) (h.arena.enter) (jump b1))", " (block b1 () (= (z val) (h.arena.exit x)) (jump join))", tl)
    } else if (which == "m3") {
        concat(hd, "(h.catch.enter (blk hnd)) (h.arena.enter) (= (y val) (call.clo x)) (jump hnd))", tl)
    } else if (which == "m5") {
        concat(hd, "(h.catch.enter (blk hnd)) (jump b1)) (block b1 () (h.arena.enter) (jump hnd))", tl)
    } else {
        concat(hd, "(h.catch.enter (blk hnd)) (h.arena.enter) (jump hnd))", tl)
    }
}

/// Allocates fixture `which` of xa-air-ra-arena-edge-fixture (prefix `fast-`: the fast allocator, `a64-`: AArch64,
/// `air-`: the AIR form of xa-air-ra-arena-edge-air through the AIR-to-MIR bridge, else linear scan for x86-64) and
/// returns the post-RA checker's `(ok-p errs)`; a fixture whose regions disagree raises the allocator's ambiguous
/// arena-CFG refusal instead, which a regression test observes through `--call`.
pub fn xa_air_ra_arena_edge_refusal(which: Val) -> Val {
    let fast_p = (if (which.len() > 5) { string_eq_at(which, 0, "fast-") } else { None });
    let a64_p = (if (which.len() > 4) { string_eq_at(which, 0, "a64-") } else { None });
    let n0 = (if al_truthy(&(fast_p)) { (&which[5..which.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */) } else { (if al_truthy(&(a64_p)) { (&which[4..which.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */) } else { which }) });
    let air_p = (if (n0.len() > 4) { string_eq_at(n0, 0, "air-") } else { None });
    let name = if al_truthy(&(air_p)) {
        (&n0[4..n0.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    } else {
        n0
    };
    let tgt = (if al_truthy(&(a64_p)) { xa_air_ra_target_a64() } else { xa_air_ra_target_x64() });
    let mfn = if al_truthy(&(air_p)) {
        xa_air_ra_from_air_fn(
            tail(xa_air_parse_func(head(xa_std_parse_lisp(xa_air_ra_arena_edge_air(name))))),
            tgt
        )
    } else {
        head(xa_air_ra_arena_edge_fixture(name))
    };
    let res = if al_truthy(&(fast_p)) {
        xa_air_ra_allocate_fast(mfn, tgt)
    } else {
        xa_air_ra_allocate(mfn, tgt)
    };
    xa_air_ra_check_result(mfn, tgt, res)
}

/// The block the region probe blames for AIR arena-edge shape `which` (xa-air-ra-arena-edge-air) built by the
/// AIR-to-MIR bridge for `target`, or nil when every edge agrees on its target's region stack.
pub fn xa_air_ra_arena_edge_air_blame(which: Val, target: Val) -> Val {
    nth(
        2,
        xa_air_ra_arena_cfg_probe(
            xa_air_ra_mfn_blks(
                xa_air_ra_from_air_fn(
                    tail(xa_air_parse_func(head(xa_std_parse_lisp(xa_air_ra_arena_edge_air(which))))),
                    target
                )
            )
        )
    )
}

/// True when the region probe blames fixture `which`'s handler and the post-RA checker reports that ambiguity as an
/// ordinary error; the allocator raises on the probe's verdict (xa-air-ra-compute-arena-cfg).
pub fn xa_air_ra_arena_edge_refused_p(which: Val, target: Val) -> Val {
    let fx = xa_air_ra_arena_edge_fixture(which);
    let chk = xa_air_ra_check_result(head(fx), target, None);
    (
        (!tail(fx).is_none()) &&
        (
            (nth(2, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(head(fx)))) == tail(fx)) &&
            (
                (nth(0, chk)).is_none() &&
                (nth(1, chk) == vec![concat("arena-cfg ambiguous region stack at block ", tail(fx).to_string())])
            )
        )
    )
}

/// Test helper converting a list of integer vreg IDs into `'any`-constrained MIR use or def operands.
// local
fn xa_air_ra_t_opnds(kind: Val, vids: Val, acc: Val) -> Val {
    if vids.is_none() {
        reverse(acc)
    } else {
        xa_air_ra_t_opnds(kind, tail(vids), cons(
            if al_eq(kind, sym("use")) {
                xa_air_ra_mk_use(head(vids), sym("any"))
            } else {
                xa_air_ra_mk_def(head(vids), sym("any"))
            },
            acc
        ))
    }
}

/// Test helper building a MIR instruction with `'any`-constrained use/def vid lists and zero clobbers.
// local
fn xa_air_ra_t_mi(op: Val, uses: Val, defs: Val, flags: Val) -> Val {
    xa_air_ra_mk_minst(
        op,
        xa_air_ra_t_opnds(sym("use"), uses, None),
        xa_air_ra_t_opnds(sym("def"), defs, None),
        None,
        flags
    )
}

/// Test helper building a dense vreg vector from a list of `(name . rep)` pairs numbered from `i`.
// local
fn xa_air_ra_t_vregs(specs: Val, i: Val, acc: Val) -> Val {
    if specs.is_none() {
        xa_air_list_to_vec(reverse(acc))
    } else {
        xa_air_ra_t_vregs(tail(specs), al_wrap((i + 1)), cons(xa_air_ra_mk_vreg(i, head(head(specs)), tail(head(specs))), acc))
    }
}

/// Test helper copying an `ra-result` vector with slot `idx` replaced by `val` for negative-checker tests.
// local
fn xa_air_ra_t_res_set_loop(r: Val, idx: Val, val: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        xa_air_ra_t_res_set_loop(r, idx, val, al_wrap((i + 1)), n, cons((if (i == idx) { val } else { al_vec_ref(r, i) }), acc))
    }
}

/// Returns a copy of `ra-result` with slot `idx` replaced by `val` (preserving optional slot 17).
// local
fn xa_air_ra_t_res_with(r: Val, idx: Val, val: Val) -> Val {
    xa_air_ra_t_res_set_loop(r, idx, val, 0, r.len(), None)
}

/// Self-test suite verifying arena-CFG conflict detection (unreachable catch-enter, normal edge to snapshotted
/// handler in both BFS orders, same-block catch+branch into handler, exact target block reporting) and post-`h.catch.exit`
/// arena-exit root scrubbing across x86-64 and AArch64 (both full and fast allocators).
pub fn xa_air_ra_arena_audit_tests(tx64: Val, ta64: Val) -> Val {
    let vregs = xa_air_ra_t_vregs(vec![cons("av0", "val"), cons("av1", "val"), cons("av2", "val"), cons("av3", "val")], 0, None);
    let br = xa_air_ra_t_mi("br", None, None, 0);
    let ae_jmp = vec![xa_air_ra_t_mi("h.arena.enter", None, None, 16), xa_air_ra_t_mi("jump", None, None, 0)];
    let m_dead_ce = xa_air_ra_mk_mfn(
        "audit_dead_ce",
        vregs,
        xa_air_list_to_vec(
            vec![
                xa_air_ra_mk_mblk(0, "entry", None, None, vec![br], vec![1, 2], None),
                xa_air_ra_mk_mblk(1, "left", None, None, ae_jmp, vec![3], None),
                xa_air_ra_mk_mblk(2, "right", None, None, ae_jmp, vec![3], None),
                xa_air_ra_mk_mblk_h(
                    3,
                    "hjoin",
                    None,
                    true,
                    None,
                    vec![xa_air_ra_t_mi("h.arena.exit", vec![0], vec![1], 33), xa_air_ra_t_mi("ret", vec![1], None, 0)],
                    None,
                    None
                ),
                xa_air_ra_mk_mblk_hn(
                    4,
                    "dead_ce",
                    None,
                    None,
                    None,
                    vec![xa_air_ra_t_mi("h.catch.enter", None, None, 64), xa_air_ra_t_mi("ret", None, None, 0)],
                    vec![3],
                    None,
                    None,
                    vec![cons(0, 3)]
                )
            ]
        ),
        true,
        true,
        None
    );
    let dead_ce_bid = nth(2, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(m_dead_ce)));
    let b_ce = xa_air_ra_mk_mblk_hn(
        1,
        "ce_blk",
        None,
        None,
        None,
        vec![
            xa_air_ra_t_mi("h.catch.enter", None, None, 64),
            xa_air_ra_t_mi("call", None, vec![0], 3),
            xa_air_ra_t_mi("h.catch.exit", None, None, 128),
            xa_air_ra_t_mi("ret", vec![0], None, 0)
        ],
        vec![3],
        None,
        None,
        vec![cons(0, 3)]
    );
    let b_bad = xa_air_ra_mk_mblk(2, "bad_norm", None, None, ae_jmp, vec![3], None);
    let b_hnd = xa_air_ra_mk_mblk_h(
        3,
        "hblk",
        None,
        true,
        None,
        vec![xa_air_ra_t_mi("ret", None, None, 0)],
        None,
        None
    );
    let m_ord12 = xa_air_ra_mk_mfn(
        "audit_ord12",
        vregs,
        xa_air_list_to_vec(vec![xa_air_ra_mk_mblk(0, "entry", None, None, vec![br], vec![1, 2], None), b_ce, b_bad, b_hnd]),
        true,
        true,
        None
    );
    let m_ord21 = xa_air_ra_mk_mfn(
        "audit_ord21",
        vregs,
        xa_air_list_to_vec(vec![xa_air_ra_mk_mblk(0, "entry", None, None, vec![br], vec![2, 1], None), b_ce, b_bad, b_hnd]),
        true,
        true,
        None
    );
    let ord12_bid = nth(2, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(m_ord12)));
    let ord21_bid = nth(2, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(m_ord21)));
    let air_norm = "(func audit_inner_norm ((c b1)) -> (val)\n                      (attrs (effects alloc trap) (caps))\n                      (block entry ((c b1))\n                        (h.catch.enter (blk hblk))\n                        (h.arena.enter)\n                        (br c nout hblk))\n                      (block nout ()\n                        (= x (h.const (i 1)))\n                        (= ev (h.arena.exit x))\n                        (h.catch.exit)\n                        (ret ev))\n                      (block hblk () (attrs handler)\n                        (= r (h.const (i 2)))\n                        (ret r)))";
    let air_jump = "(func audit_jump_to_h ((c b1)) -> (val)\n                      (attrs (effects alloc trap) (caps))\n                      (block entry ((c b1))\n                        (br c ce_blk bad_jmp))\n                      (block ce_blk ()\n                        (h.catch.enter (blk hblk))\n                        (= x (h.const (i 1)))\n                        (h.catch.exit)\n                        (ret x))\n                      (block bad_jmp ()\n                        (h.arena.enter)\n                        (= y (h.const (i 2)))\n                        (jump hblk))\n                      (block hblk () (attrs handler)\n                        (= r (h.const (i 3)))\n                        (ret r)))";
    let m_norm = xa_air_ra_from_air_fn(tail(xa_air_parse_func(head(xa_std_parse_lisp(air_norm)))), tx64);
    let m_jump = xa_air_ra_from_air_fn(tail(xa_air_parse_func(head(xa_std_parse_lisp(air_jump)))), tx64);
    let norm_bid = nth(2, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(m_norm)));
    let jump_bid = nth(2, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(m_jump)));
    let chk_norm = xa_air_ra_check_result(m_norm, tx64, None);
    let chk_jump = xa_air_ra_check_result(m_jump, tx64, None);
    let air_ce_ae = "(func audit_ce_then_ae ((x val)) -> (val)\n                       (attrs (effects read write alloc move hp trap div sync) (caps dyn))\n                       (block entry ((x val))\n                         (h.arena.enter)\n                         (= (p0 ptr) (l.alloc (i 24) (i 6152)))\n                         (l.store (type val) p0 (i 8) x)\n                         (l.store (type val) p0 (i 16) x)\n                         (= (v0 val) (l.tag p0 (i 1)))\n                         (h.catch.enter (blk hblk))\n                         (= (v1 val) (call.clo x v0))\n                         (h.catch.exit)\n                         (= (v2 val) (h.arena.exit v1))\n                         (= (p3 ptr) (l.alloc (i 24) (i 6152)))\n                         (l.store (type val) p3 (i 8) v2)\n                         (l.store (type val) p3 (i 16) v2)\n                         (= (v3 val) (l.tag p3 (i 1)))\n                         (ret v3))\n                       (block hblk () (attrs handler)\n                         (= (pr ptr) (l.alloc (i 24) (i 6152)))\n                         (l.store (type val) pr (i 8) v0)\n                         (l.store (type val) pr (i 16) v0)\n                         (= (r0 val) (l.tag pr (i 1)))\n                         (= (r1 val) (h.arena.exit r0))\n                         (ret r1)))";
    let af_ca = tail(xa_air_parse_func(head(xa_std_parse_lisp(air_ce_ae))));
    let mx_ca = xa_air_ra_from_air_fn(af_ca, tx64);
    let ma_ca = xa_air_ra_from_air_fn(af_ca, ta64);
    let rx_f = xa_air_ra_allocate(mx_ca, tx64);
    let rx_q = xa_air_ra_allocate_fast(mx_ca, tx64);
    let ra_f = xa_air_ra_allocate(ma_ca, ta64);
    let ra_q = xa_air_ra_allocate_fast(ma_ca, ta64);
    let aex_f = head(xa_air_ra_ivinfo_arena_exits(xa_air_ra_res_ivinfo(rx_f)));
    let aex_q = head(xa_air_ra_ivinfo_arena_exits(xa_air_ra_res_ivinfo(rx_q)));
    let aea_f = head(xa_air_ra_ivinfo_arena_exits(xa_air_ra_res_ivinfo(ra_f)));
    let aea_q = head(xa_air_ra_ivinfo_arena_exits(xa_air_ra_res_ivinfo(ra_q)));
    let sp0 = xa_air_ra_res_scrub_plan(rx_f);
    let bad_rx = xa_air_ra_t_res_with(rx_f, 12, cons(vec![nth(0, head(sp0)), None], tail(sp0)));
    if (dead_ce_bid == 3) {
        if (ord12_bid == 3) {
            if (ord21_bid == 3) {
                if (norm_bid == 2) {
                    if (jump_bid == 3) {
                        if (nth(0, chk_norm)).is_none() {
                            if (nth(0, chk_jump)).is_none() {
                                if al_truthy(&(head(xa_air_verify_fn(af_ca, None, HashMap::new())))) {
                                    if al_truthy(&(nth(0, xa_air_ra_check_result(mx_ca, tx64, rx_f)))) {
                                        if al_truthy(&(nth(0, xa_air_ra_check_result(mx_ca, tx64, rx_q)))) {
                                            if al_truthy(&(nth(0, xa_air_ra_check_result(ma_ca, ta64, ra_f)))) {
                                                if al_truthy(&(nth(0, xa_air_ra_check_result(ma_ca, ta64, ra_q)))) {
                                                    if (nth(0, xa_air_ra_check_result(mx_ca, tx64, bad_rx))).is_none() {
                                                        if al_truthy(&(xa_air_ra_ae_scrubs_p(rx_f, aex_f, vec![2, 3]))) {
                                                            if al_truthy(&(xa_air_ra_ae_scrubs_p(rx_q, aex_q, vec![2, 3]))) {
                                                                if al_truthy(&(xa_air_ra_ae_scrubs_p(ra_f, aea_f, vec![2, 3]))) {
                                                                    xa_air_ra_ae_scrubs_p(ra_q, aea_q, vec![2, 3])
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

/// Bench-suite group 1: hardened parallel-copy resolution (cycles, slot swaps, SIMD/FP partitioning, rejected
/// inputs); returns the six pass flags `(pc1 pc2 pc3 simd-fp tmp-err dup-err)`.
// local
fn xa_air_ra_bs_parcopy() -> Val {
    let pc1 = xa_air_ra_sim_parcopy_check_p(vec![cons("rax", "rbx"), cons("rbx", "rax"), cons("rcx", "rax"), cons("rdx", "rdx")], "r11");
    let pc2 = xa_air_ra_sim_parcopy_check_p(vec![
        cons("x0", "x1"),
        cons("x1", "x2"),
        cons("x2", "x0"),
        cons(vec![sym("gc-slot"), 0], vec![sym("gc-slot"), 1]),
        cons(vec![sym("gc-slot"), 1], vec![sym("gc-slot"), 0])
    ], "x16");
    let pc3 = xa_air_ra_sim_parcopy_check_p(vec![
        cons(vec![sym("gc-slot"), 0], vec![sym("gc-slot"), 1]),
        cons(vec![sym("gc-slot"), 1], vec![sym("gc-slot"), 0]),
        cons("xmm0", "xmm1"),
        cons("xmm1", "xmm0"),
        cons(vec![sym("simd-slot"), 0], vec![sym("simd-slot"), 1]),
        cons(vec![sym("simd-slot"), 1], vec![sym("simd-slot"), 0])
    ], "r11");
    let pc_a64_simd_fp_movs = xa_air_ra_resolve_parcopy(vec![cons(vec![sym("simd-slot"), 0], "d0"), cons("d0", "d1")], "x16");
    let pc_a64_simd_fp_ok = if (pc_a64_simd_fp_movs == vec![vec![sym("mov"), vec![sym("simd-slot"), 0], "d0"], vec![sym("mov"), "d0", "d1"]]) {
        if al_truthy(&(xa_air_ra_sim_parcopy_check_p(vec![cons(vec![sym("simd-slot"), 0], "d0"), cons("d0", "d1"), cons("d1", "d0")], "x16"))) {
            if al_truthy(&(xa_air_ra_sim_parcopy_check_p(vec![cons("d0", vec![sym("raw-slot"), 0]), cons(vec![sym("raw-slot"), 0], vec![sym("raw-slot"), 1])], "x16"))) {
                (xa_air_ra_resolve_parcopy(
                    vec![cons(vec![sym("simd-slot"), 0], "xmm0"), cons("xmm0", "xmm1")],
                    "r11"
                ) == vec![vec![sym("mov"), vec![sym("simd-slot"), 0], "xmm0"], vec![sym("mov"), "xmm0", "xmm1"]])
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let pc_err_tmp = al_eq(head(xa_air_ra_resolve_parcopy(vec![cons("rax", "r11")], "r11")), sym("err"));
    let pc_err_dup = al_eq(head(xa_air_ra_resolve_parcopy(vec![cons("rax", "rbx"), cons("rax", "rcx")], "r11")), sym("err"));
    vec![pc1, pc2, pc3, pc_a64_simd_fp_ok, pc_err_tmp, pc_err_dup]
}

/// Bench-suite groups 2 and 7: allocates the AIR-bridged `sum_loop` on both targets and checks that a forged R1
/// violation is caught; returns `(bench-x64 bench-a64 neg-check)`.
// local
fn xa_air_ra_bs_air_bridge(tx64: Val, ta64: Val) -> Val {
    let air_src = "(func sum_loop ((xs val) (acc val)) -> (val)\n                     (attrs (effects alloc trap) (caps))\n                     (block entry ((xs val) (acc val))\n                       (= c (h.null? xs))\n                       (br c (done) (step)))\n                     (block done ()\n                       (ret acc))\n                     (block step ()\n                       (= hd (h.car xs))\n                       (= tl (h.cdr xs))\n                       (= s (h.add acc hd))\n                       (jump entry tl s)))";
    let air_fn = tail(xa_air_parse_func(head(xa_std_parse_lisp(air_src))));
    let mfn_x64 = xa_air_ra_from_air_fn(air_fn, tx64);
    let mfn_a64 = xa_air_ra_from_air_fn(air_fn, ta64);
    let b_air_x64 = xa_air_ra_bench_run(mfn_x64, tx64);
    let b_air_a64 = xa_air_ra_bench_run(mfn_a64, ta64);
    let r_x64 = xa_air_ra_allocate(mfn_x64, tx64);
    let __th_1 = xa_air_ra_t_res_with(r_x64, 3, map_put(xa_air_ra_res_loc_map(r_x64), 1, "rax"));
    let __th_2 = xa_air_ra_check_result(mfn_x64, tx64, __th_1);
    vec![b_air_x64, b_air_a64, __th_2]
}

/// Bench-suite group 3: nested arenas with a cold inner block must scrub only the inner-arena value at the first
/// exit, under both the full and the fast allocator.
// local
fn xa_air_ra_bs_arena_nested(tx64: Val) -> Val {
    let avregs = xa_air_ra_t_vregs(vec![
        cons("v_outer", "val"),
        cons("v_a1", "val"),
        cons("v_a2_cold", "val"),
        cons("v_res2", "val"),
        cons("v_res1", "val")
    ], 0, None);
    let ab0 = xa_air_ra_mk_mblk(
        0,
        "entry",
        None,
        vec![0],
        vec![
            xa_air_ra_t_mi("h.arena.enter", None, None, 16),
            xa_air_ra_t_mi("h.cons", vec![0], vec![1], 1),
            xa_air_ra_t_mi("h.arena.enter", None, None, 16),
            xa_air_ra_t_mi("br", vec![1], None, 0)
        ],
        vec![2, 1],
        None
    );
    let ab1 = xa_air_ra_mk_mblk(
        1,
        "inner_cold",
        true,
        None,
        vec![
            xa_air_ra_t_mi("h.cons", vec![1], vec![2], 1),
            xa_air_ra_t_mi("call", None, None, 3),
            xa_air_ra_t_mi("h.car", vec![2], None, 0),
            xa_air_ra_t_mi("jump", None, None, 0)
        ],
        vec![2],
        None
    );
    let ab2 = xa_air_ra_mk_mblk(
        2,
        "exits",
        None,
        None,
        vec![
            xa_air_ra_t_mi("h.arena.exit", vec![1], vec![3], 33),
            xa_air_ra_t_mi("h.arena.exit", vec![3], vec![4], 33),
            xa_air_ra_t_mi("h.cons", vec![0, 4], vec![4], 1),
            xa_air_ra_t_mi("ret", vec![0, 4], None, 0)
        ],
        None,
        None
    );
    let amfn = xa_air_ra_mk_mfn(
        "nested_arena_cold",
        avregs,
        xa_air_list_to_vec(vec![ab0, ab1, ab2]),
        true,
        None,
        None
    );
    let ar_x64 = xa_air_ra_allocate(amfn, tx64);
    let ac_x64 = xa_air_ra_check_result(amfn, tx64, ar_x64);
    let ar_fast = xa_air_ra_allocate_fast(amfn, tx64);
    let ac_fast = xa_air_ra_check_result(amfn, tx64, ar_fast);
    let v2_loc = xa_air_ra_res_loc_map(ar_x64).get(2);
    let v0_loc = xa_air_ra_res_loc_map(ar_x64).get(0);
    let v1_loc = xa_air_ra_res_loc_map(ar_x64).get(1);
    let ae0_scrubs = nth(1, nth(0, xa_air_ra_res_scrub_plan(ar_x64)));
    let arena_nested_ok = if al_truthy(&(nth(0, ac_x64))) {
        if al_truthy(&(nth(0, ac_fast))) {
            if al_truthy(&(xa_air_ra_in_list_p(v2_loc, ae0_scrubs))) {
                (
                    (!(al_truthy(&(xa_air_ra_in_list_p(v0_loc, ae0_scrubs))))) &&
                    (!(al_truthy(&(xa_air_ra_in_list_p(v1_loc, ae0_scrubs)))))
                )
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    arena_nested_ok
}

/// Bench-suite group 3b: arena-born values defined in a catch handler are scrubbed at the outer exit (with and
/// without a catch-enter snapshot), and a region-stack mismatch at a join is refused.
// local
fn xa_air_ra_bs_arena_handler(tx64: Val, ta64: Val) -> Val {
    let hvregs = xa_air_ra_t_vregs(vec![
        cons("hv0", "val"),
        cons("hv_in", "val"),
        cons("hvd", "val"),
        cons("hv_t", "val"),
        cons("hv_h", "val"),
        cons("hv_c", "val"),
        cons("hv_e", "val")
    ], 0, None);
    let hb0_insts = vec![
        xa_air_ra_t_mi("h.arena.enter", None, None, 16),
        xa_air_ra_t_mi("call", None, vec![0], 3),
        xa_air_ra_t_mi("h.catch.enter", None, None, 64),
        xa_air_ra_t_mi("call", None, vec![5], 3),
        xa_air_ra_t_mi("call", vec![0, 5], vec![1], 3),
        xa_air_ra_t_mi("br", vec![1], None, 0)
    ];
    let hb1 = xa_air_ra_mk_mblk_h(
        1,
        "hblk",
        None,
        true,
        vec![4],
        vec![
            xa_air_ra_t_mi("call", None, vec![2], 3),
            xa_air_ra_t_mi("call", vec![4], vec![3], 3),
            xa_air_ra_t_mi("call", vec![2, 3], vec![1], 3),
            xa_air_ra_t_mi("jump", vec![1], None, 0)
        ],
        vec![2],
        None
    );
    let hb2 = xa_air_ra_mk_mblk(
        2,
        "join",
        None,
        vec![1],
        vec![xa_air_ra_t_mi("h.arena.exit", vec![1], vec![6], 33), xa_air_ra_t_mi("ret", vec![6], None, 0)],
        None,
        None
    );
    let hmfn_ce = xa_air_ra_mk_mfn(
        "arena_handler_def_ce",
        hvregs,
        xa_air_list_to_vec(
            vec![
                xa_air_ra_mk_mblk_hn(
                    0,
                    "entry",
                    None,
                    None,
                    None,
                    hb0_insts,
                    vec![1, 2],
                    vec![2],
                    None,
                    vec![cons(2, 1)]
                ),
                hb1,
                hb2
            ]
        ),
        true,
        true,
        None
    );
    let hmfn_no = xa_air_ra_mk_mfn(
        "arena_handler_def_no_ce",
        hvregs,
        xa_air_list_to_vec(vec![xa_air_ra_mk_mblk_h(0, "entry", None, None, None, hb0_insts, vec![1, 2], None), hb1, hb2]),
        true,
        true,
        None
    );
    let hr_ce = xa_air_ra_allocate(hmfn_ce, tx64);
    let hr_no = xa_air_ra_allocate(hmfn_no, tx64);
    let hae_ce = xa_air_ra_ae_with_rid(xa_air_ra_ivinfo_arena_exits(xa_air_ra_res_ivinfo(hr_ce)), 1);
    let hae_no = xa_air_ra_ae_with_rid(xa_air_ra_ivinfo_arena_exits(xa_air_ra_res_ivinfo(hr_no)), 1);
    let arena_handler_ok = if al_truthy(&(nth(0, xa_air_ra_check_result(hmfn_ce, tx64, hr_ce)))) {
        if al_truthy(&(nth(0, xa_air_ra_check_result(hmfn_no, tx64, hr_no)))) {
            if (!hae_ce.is_none()) {
                if (!hae_no.is_none()) {
                    if al_truthy(&(xa_air_ra_ae_scrubs_p(hr_ce, hae_ce, vec![0, 2]))) {
                        if al_truthy(&(xa_air_ra_ae_scrubs_p(hr_no, hae_no, vec![0, 2]))) {
                            if (nth(2, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(hmfn_ce)))).is_none() {
                                if (nth(2, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(hmfn_no)))).is_none() {
                                    if (nth(
                                            2,
                                            xa_air_ra_arena_cfg_probe(
                                                xa_air_list_to_vec(
                                                    vec![
                                                        xa_air_ra_mk_mblk(
                                                            0,
                                                            "entry",
                                                            None,
                                                            None,
                                                            vec![xa_air_ra_mk_minst("br", None, None, None, 0)],
                                                            vec![1, 2],
                                                            None
                                                        ),
                                                        xa_air_ra_mk_mblk(
                                                            1,
                                                            "left",
                                                            None,
                                                            None,
                                                            vec![
                                                                xa_air_ra_mk_minst("h.arena.enter", None, None, None, 16),
                                                                xa_air_ra_mk_minst("jump", None, None, None, 0)
                                                            ],
                                                            vec![3],
                                                            None
                                                        ),
                                                        xa_air_ra_mk_mblk(
                                                            2,
                                                            "right",
                                                            None,
                                                            None,
                                                            vec![
                                                                xa_air_ra_mk_minst("h.arena.enter", None, None, None, 16),
                                                                xa_air_ra_mk_minst("jump", None, None, None, 0)
                                                            ],
                                                            vec![3],
                                                            None
                                                        ),
                                                        xa_air_ra_mk_mblk(
                                                            3,
                                                            "join",
                                                            None,
                                                            vec![1],
                                                            vec![
                                                                xa_air_ra_mk_minst(
                                                                    "h.arena.exit",
                                                                    vec![xa_air_ra_mk_use(1, sym("any"))],
                                                                    vec![xa_air_ra_mk_def(6, sym("any"))],
                                                                    None,
                                                                    33
                                                                ),
                                                                xa_air_ra_mk_minst("ret", vec![xa_air_ra_mk_use(6, sym("any"))], None, None, 0)
                                                            ],
                                                            None,
                                                            None
                                                        )
                                                    ]
                                                )
                                            )
                                        ) == 3) {
                                        xa_air_ra_arena_audit_tests(tx64, ta64)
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
    };
    arena_handler_ok
}

/// Bench-suite group 3c: normal edges into a snapshot-seeded handler are refused while unwind edges are accepted.
// local
fn xa_air_ra_bs_arena_edge(tx64: Val, ta64: Val) -> Val {
    let arena_edge_ok = if al_truthy(&(xa_air_ra_arena_edge_refused_p("diamond", tx64))) {
        if al_truthy(&(xa_air_ra_arena_edge_refused_p("loop", tx64))) {
            if al_truthy(&(xa_air_ra_arena_edge_refused_p("open", ta64))) {
                if al_truthy(&(xa_air_ra_arena_edge_refused_p("reenter", tx64))) {
                    if al_truthy(&(xa_air_ra_arena_edge_refused_p("unreached", ta64))) {
                        if al_truthy(&(xa_air_ra_arena_edge_refused_p("m3", tx64))) {
                            if al_truthy(&(xa_air_ra_arena_edge_refused_p("m4", ta64))) {
                                (
                                    (xa_air_ra_arena_edge_air_blame("m5", tx64) == 2) &&
                                    (
                                        (xa_air_ra_arena_edge_air_blame("m5", ta64) == 2) &&
                                        (
                                            (xa_air_ra_arena_edge_air_blame("m2", tx64)).is_none() &&
                                            (
                                                (xa_air_ra_arena_edge_refusal("closed") == vec![true, None]) &&
                                                (
                                                    (xa_air_ra_arena_edge_refusal("fast-closed") == vec![true, None]) &&
                                                    (
                                                        (xa_air_ra_arena_edge_refusal("a64-closed") == vec![true, None]) &&
                                                        (
                                                            (xa_air_ra_arena_edge_refusal("m1") == vec![true, None]) &&
                                                            (
                                                                (xa_air_ra_arena_edge_refusal("fast-m2") == vec![true, None]) &&
                                                                (
                                                                    (xa_air_ra_arena_edge_refusal("air-m1") == vec![true, None]) &&
                                                                    (xa_air_ra_arena_edge_refusal("a64-air-m2") == vec![true, None])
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
    };
    arena_edge_ok
}

/// Bench-suite group 4: a catch handler with non-parameter live-ins saves every callee-saved register and spills
/// the handler live-in, on both targets and the fast allocator.
// local
fn xa_air_ra_bs_catch(tx64: Val, ta64: Val) -> Val {
    let air_catch = "(func catch_test ((x val) (n i64)) -> (val)\n                       (attrs (effects alloc trap) (caps))\n                       (block entry ((x val) (n i64))\n                         (h.catch.enter (blk hblk))\n                         (= (sh i64) (l.shl (i 1) n))\n                         (= y (call.clo x sh))\n                         (h.catch.exit)\n                         (ret y))\n                       (block hblk () (attrs handler)\n                         (= r (h.cons x x))\n                         (ret r)))";
    let af_catch = tail(xa_air_parse_func(head(xa_std_parse_lisp(air_catch))));
    let mc_x64 = xa_air_ra_from_air_fn(af_catch, tx64);
    let mc_a64 = xa_air_ra_from_air_fn(af_catch, ta64);
    let rc_x64 = xa_air_ra_allocate(mc_x64, tx64);
    let rc_a64 = xa_air_ra_allocate(mc_a64, ta64);
    let rc_fast = xa_air_ra_allocate_fast(mc_x64, tx64);
    let cc_x64 = xa_air_ra_check_result(mc_x64, tx64, rc_x64);
    let cc_a64 = xa_air_ra_check_result(mc_a64, ta64, rc_a64);
    let cc_fast = xa_air_ra_check_result(mc_x64, tx64, rc_fast);
    let catch_ok = if al_truthy(&(nth(0, cc_x64))) {
        if al_truthy(&(nth(0, cc_a64))) {
            if al_truthy(&(nth(0, cc_fast))) {
                if al_truthy(&(xa_air_ra_res_counted_p(rc_x64))) {
                    if (xa_list_len(xa_air_ra_res_saved_roots(rc_a64)) == 4) {
                        if (xa_list_len(xa_air_ra_res_saved_rawsave(rc_a64)) == 3) {
                            if (xa_list_len(xa_air_ra_res_saved_fpsave(rc_a64)) == 8) {
                                xa_air_ra_gc_slot_p(xa_air_ra_res_loc_map(rc_x64).get(0))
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
    };
    catch_ok
}

/// Bench-suite group 5: raw values live across a non-call safepoint spill to raw slots on x86-64.
// local
fn xa_air_ra_bs_raw_sp(tx64: Val, ta64: Val) -> Val {
    let lvregs = xa_air_list_to_vec(
        vec![
            xa_air_ra_mk_vreg(0, "a", "val"),
            xa_air_ra_mk_vreg(1, "b", "i64"),
            xa_air_ra_mk_vreg(2, "c", "f64")
        ]
    );
    let linsts = xa_air_list_to_vec(
        vec![
            xa_air_ra_mk_minst(
                "h.cons",
                vec![xa_air_ra_mk_use(0, sym("any"))],
                vec![xa_air_ra_mk_def(0, sym("any"))],
                None,
                1
            ),
            xa_air_ra_mk_minst(
                "ret",
                vec![
                    xa_air_ra_mk_use(0, sym("any")),
                    xa_air_ra_mk_use(1, sym("any")),
                    xa_air_ra_mk_use(2, sym("fp"))
                ],
                None,
                None,
                0
            )
        ]
    );
    let raw_sp_mfn = xa_air_ra_mk_mfn(
        "raw_across_sp",
        lvregs,
        xa_air_list_to_vec(vec![xa_air_ra_mk_mblk(0, "entry", None, vec![0, 1, 2], linsts, None, None)]),
        true,
        None,
        None
    );
    let rsp_x64 = xa_air_ra_allocate(raw_sp_mfn, tx64);
    let rsp_a64 = xa_air_ra_allocate(raw_sp_mfn, ta64);
    let raw_sp_ok = if al_truthy(&(nth(0, xa_air_ra_check_result(raw_sp_mfn, tx64, rsp_x64)))) {
        if al_truthy(&(nth(0, xa_air_ra_check_result(raw_sp_mfn, ta64, rsp_a64)))) {
            if al_truthy(&(xa_air_ra_raw_slot_p(xa_air_ra_res_loc_map(rsp_x64).get(1)))) {
                xa_air_ra_raw_slot_p(xa_air_ra_res_loc_map(rsp_x64).get(2))
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    raw_sp_ok
}

/// Bench-suite group 6: RPO linearization keeps entry first and appends the unreachable block.
// local
fn xa_air_ra_bs_rpo() -> Val {
    let unr_mfn = xa_air_ra_mk_mfn(
        "unreach",
        xa_air_list_to_vec(vec![xa_air_ra_mk_vreg(0, "v0", "val")]),
        xa_air_list_to_vec(
            vec![
                xa_air_ra_mk_mblk(
                    0,
                    "entry",
                    None,
                    vec![0],
                    vec![xa_air_ra_mk_minst("jump", None, None, None, 0)],
                    vec![2],
                    None
                ),
                xa_air_ra_mk_mblk(
                    1,
                    "dead",
                    None,
                    None,
                    vec![xa_air_ra_mk_minst("ret", None, None, None, 0)],
                    None,
                    None
                ),
                xa_air_ra_mk_mblk(
                    2,
                    "exit",
                    None,
                    None,
                    vec![xa_air_ra_mk_minst("ret", vec![xa_air_ra_mk_use(0, sym("any"))], None, None, 0)],
                    None,
                    None
                )
            ]
        ),
        None,
        None,
        None
    );
    let unr_ord = xa_air_ra_rpo_order(unr_mfn);
    let rpo_ok = (unr_ord == vec![0, 2, 1]);
    rpo_ok
}

/// Bench-suite group 8: l.alloca frame scan offsets plus allocation of the alloca function on both targets.
// local
fn xa_air_ra_bs_alloca(tx64: Val, ta64: Val) -> Val {
    let air_alloca = "(func alloca_test ((n i64)) -> (i64)\n                        (attrs (effects sync) (caps))\n                        (block entry ((n i64))\n                          (= (b0 ptr) (l.alloca (i 24)))\n                          (= (b1 ptr) (l.alloca (i 8)))\n                          (= (a0 i64) (l.ptr.to.i64 b0))\n                          (l.icache.flush a0 n)\n                          (ret a0)))";
    let af_alloca = tail(xa_air_parse_func(head(xa_std_parse_lisp(air_alloca))));
    let al_scan = xa_air_ra_scan_allocas(af_alloca);
    let al_tot = head(al_scan);
    let al_m = tail(al_scan);
    let ma_x64 = xa_air_ra_from_air_fn(af_alloca, tx64);
    let ma_a64 = xa_air_ra_from_air_fn(af_alloca, ta64);
    let ba_x64 = xa_air_ra_bench_run(ma_x64, tx64);
    let ba_a64 = xa_air_ra_bench_run(ma_a64, ta64);
    let alloca_ok = if (al_tot == 48) {
        if al_m.contains_key("b0") {
            if (al_m.get("b0") == 0) {
                if al_m.contains_key("b1") {
                    if (al_m.get("b1") == 32) {
                        if al_truthy(&(nth(0, ba_x64))) {
                            if al_truthy(&(nth(1, ba_x64))) {
                                (if al_truthy(&(nth(0, ba_a64))) { nth(1, ba_a64) } else { None })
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
    };
    alloca_ok
}

/// Bench-suite groups 10 and 12: cold tailcall ordering without call-crossing poisoning, then bitmask liveness
/// parity with general liveness; returns `(tailcall-ok liveness-ok)`.
// local
fn xa_air_ra_bs_tailcall(tx64: Val) -> Val {
    let air_tcall = "(func tcall_fast ((x i64) (y i64) (cond b1)) -> (i64)\n                       (attrs (effects) (caps))\n                       (block entry ((x i64) (y i64) (cond b1))\n                         (br cond slow fast))\n                       (block slow ()\n                         (tailcall \"rt_slow\" x))\n                       (block fast ()\n                         (= (s i64) (l.add x y))\n                         (ret s)))";
    let af_tc = tail(xa_air_parse_func(head(xa_std_parse_lisp(air_tcall))));
    let mtc_x64 = xa_air_ra_from_air_fn(af_tc, tx64);
    let rtc_x64 = xa_air_ra_allocate(mtc_x64, tx64);
    let ctc_x64 = xa_air_ra_check_result(mtc_x64, tx64, rtc_x64);
    let tc_ord = xa_air_ra_res_order(rtc_x64);
    let tc_ivs = xa_air_ra_ivinfo_ivs(xa_air_ra_res_ivinfo(rtc_x64));
    let tc_ok = if al_truthy(&(nth(0, ctc_x64))) {
        (
            (tc_ord == vec![0, 2, 1]) &&
            (
                xa_air_ra_ivinfo_calls(xa_air_ra_res_ivinfo(rtc_x64)).is_none() &&
                ((nth(1, tc_ivs))[5]).is_none()
            )
        )
    } else {
        None
    };
    let liv_bm = xa_air_ra_liveness(mtc_x64, tc_ord, 0);
    let liv_gen = xa_air_ra_liveness_general(mtc_x64, tc_ord, 0);
    let liv_eq_ok = if (nth(0, liv_bm) == nth(0, liv_gen)) {
        if (nth(1, liv_bm) == nth(1, liv_gen)) {
            (if al_truthy(&(xa_air_ra_liv_multi_ok_p(90))) { xa_air_ra_liv_multi_ok_p(180) } else { None })
        } else {
            None
        }
    } else {
        None
    };
    vec![tc_ok, liv_eq_ok]
}

/// Bench-suite group 11: a nogc call-crossing raw int gets a callee-saved root register, and the checker rejects
/// the same plan when the frame is counted.
// local
fn xa_air_ra_bs_raw_root(tx64: Val) -> Val {
    let ng_vregs = xa_air_list_to_vec(vec![xa_air_ra_mk_vreg(0, "a", "i64"), xa_air_ra_mk_vreg(1, "b", "i64")]);
    let ng_insts = xa_air_list_to_vec(
        vec![
            xa_air_ra_mk_minst(
                "call.rt",
                vec![xa_air_ra_mk_use(0, vec![sym("fixed"), "rdi"])],
                vec![xa_air_ra_mk_def(0, vec![sym("fixed"), "rax"])],
                xa_air_ra_tgt_all_caller(tx64),
                2
            ),
            xa_air_ra_mk_minst(
                "l.add",
                vec![xa_air_ra_mk_use(0, sym("any")), xa_air_ra_mk_use(1, sym("any"))],
                vec![xa_air_ra_mk_def(0, sym("any"))],
                None,
                0
            ),
            xa_air_ra_mk_minst("ret", vec![xa_air_ra_mk_use(0, vec![sym("fixed"), "rax"])], None, None, 0)
        ]
    );
    let ng_mfn = xa_air_ra_mk_mfn(
        "nogc_raw_root",
        ng_vregs,
        xa_air_list_to_vec(vec![xa_air_ra_mk_mblk(0, "entry", None, vec![0, 1], ng_insts, None, None)]),
        None,
        None,
        None
    );
    let rng_x64 = xa_air_ra_allocate(ng_mfn, tx64);
    let cng_x64 = xa_air_ra_check_result(ng_mfn, tx64, rng_x64);
    let loc_b = xa_air_ra_res_loc_map(rng_x64).get(1);
    let bad_ng_res = vec![
        sym("ra-result"),
        sym("full"),
        "x86-64",
        xa_air_ra_res_loc_map(rng_x64),
        xa_air_ra_res_loc_vec(rng_x64),
        true,
        1,
        vec![cons(0, loc_b)],
        None,
        None,
        0,
        16,
        None,
        None,
        None,
        xa_air_ra_res_order(rng_x64),
        xa_air_ra_res_ivinfo(rng_x64)
    ];
    let neg_raw_root = xa_air_ra_check_result(ng_mfn, tx64, bad_ng_res);
    let raw_root_ok = if al_truthy(&(nth(0, cng_x64))) {
        if (!al_truthy(&(xa_air_ra_res_counted_p(rng_x64)))) {
            if stringp(loc_b) {
                if al_truthy(&(xa_air_ra_tgt_is_root_p(tx64, loc_b))) {
                    if al_truthy(&(xa_air_ra_in_list_p(loc_b, xa_air_ra_res_saved_roots(rng_x64)))) {
                        (nth(0, neg_raw_root)).is_none()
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
    };
    raw_root_ok
}

/// AArch64 cold-safepoint call fixture (W13-A): a `val`, an `i64` and an `f64` live across one MIR instruction `op`
/// with flags `fl` and clobbers `clobs`, all three consumed after it.
// local
fn xa_air_ra_bs_csp_a64_mfn(op: Val, fl: Val, clobs: Val) -> Val {
    xa_air_ra_mk_mfn(
        "csp_a64",
        xa_air_list_to_vec(
            vec![
                xa_air_ra_mk_vreg(0, "v", "val"),
                xa_air_ra_mk_vreg(1, "n", "i64"),
                xa_air_ra_mk_vreg(2, "d", "f64"),
                xa_air_ra_mk_vreg(3, "r", "val"),
                xa_air_ra_mk_vreg(4, "s", "i64")
            ]
        ),
        xa_air_list_to_vec(
            vec![
                xa_air_ra_mk_mblk(
                    0,
                    "entry",
                    true,
                    vec![0, 1, 2],
                    xa_air_list_to_vec(
                        vec![
                            xa_air_ra_mk_minst(op, None, vec![xa_air_ra_mk_def(3, vec![sym("fixed"), "x0"])], clobs, fl),
                            xa_air_ra_mk_minst(
                                "l.add",
                                vec![
                                    xa_air_ra_mk_use(0, sym("any")),
                                    xa_air_ra_mk_use(1, sym("any")),
                                    xa_air_ra_mk_use(2, sym("any")),
                                    xa_air_ra_mk_use(3, sym("any"))
                                ],
                                vec![xa_air_ra_mk_def(4, sym("any"))],
                                None,
                                0
                            ),
                            xa_air_ra_mk_minst("ret", vec![xa_air_ra_mk_use(4, vec![sym("fixed"), "x0"])], None, None, 0)
                        ]
                    ),
                    None,
                    None
                )
            ]
        ),
        true,
        None,
        None
    )
}

/// True when the post-RA checker rejects the allocation of the fixture with MIR instruction `op` / `fl` / `clobs`.
// local
fn xa_air_ra_bs_csp_a64_rej_p(op: Val, fl: Val, clobs: Val, ta64: Val) -> Val {
    let m = xa_air_ra_bs_csp_a64_mfn(op, fl, clobs);
    (nth(0, xa_air_ra_check_result(m, ta64, xa_air_ra_allocate(m, ta64)))).is_none()
}

/// Bench-suite group (W13-A): an AArch64 cold-safepoint `call` (flags 259, no clobbers) keeps its three crossing values
/// in caller-saved registers with GC (`val`) and raw (`i64`, `f64`) save slots in a counted frame and passes the
/// post-RA checker, which rejects the flag on `call.clo`, on a call without its safepoint bit, on a call with clobbers
/// and a GC save slot in a forged uncounted result.
// local
fn xa_air_ra_bs_csp_a64(ta64: Val) -> Val {
    let mfn = xa_air_ra_bs_csp_a64_mfn("call", 259, None);
    let res = xa_air_ra_allocate(mfn, ta64);
    let plan = xa_air_ra_res_save_plan(res);
    let ents = (if pairp(plan) { tail(head(plan)) } else { None });
    if al_truthy(&(nth(0, xa_air_ra_check_result(mfn, ta64, res)))) {
        if al_truthy(&(xa_air_ra_res_counted_p(res))) {
            if (xa_list_len(ents) == 3) {
                if al_truthy(&(xa_air_ra_chk_ents_have_gc_p(ents))) {
                    if al_truthy(&(xa_air_ra_bs_csp_a64_rej_p("call.clo", 259, None, ta64))) {
                        if al_truthy(&(xa_air_ra_bs_csp_a64_rej_p("call", 258, None, ta64))) {
                            if al_truthy(&(xa_air_ra_bs_csp_a64_rej_p("call", 259, vec!["x0"], ta64))) {
                                (nth(0, xa_air_ra_check_result(mfn, ta64, xa_air_ra_t_res_with(res, 5, None)))).is_none()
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

/// Bench-suite group 13: cold-safepoint plan checker accepts real plans and rejects forged raw-save plans; a nogc cold
/// safepoint (flag 256 alone) keeps its frame uncounted, and a GC-capable one (flag 257) needs a counted frame.
// local
fn xa_air_ra_bs_csp(tx64: Val) -> Val {
    let cs_mfn = xa_air_ra_mk_mfn(
        "csp_neg",
        xa_air_list_to_vec(vec![xa_air_ra_mk_vreg(0, "x", "i64"), xa_air_ra_mk_vreg(1, "p", "ptr")]),
        xa_air_list_to_vec(
            vec![
                xa_air_ra_mk_mblk(
                    0,
                    "entry",
                    None,
                    vec![0],
                    xa_air_list_to_vec(
                        vec![
                            xa_air_ra_mk_minst("l.alloc", None, vec![xa_air_ra_mk_def(1, sym("any"))], vec!["rax", "rcx"], 257),
                            xa_air_ra_mk_minst("ret", vec![xa_air_ra_mk_use(0, sym("any"))], None, None, 0)
                        ]
                    ),
                    None,
                    None
                )
            ]
        ),
        true,
        None,
        None
    );
    let cs_res = xa_air_ra_allocate(cs_mfn, tx64);
    let cs_reg = xa_air_ra_res_loc_map(cs_res).get(0);
    let cs_bad = xa_air_ra_t_res_with(xa_air_ra_t_res_with(cs_res, 10, 0), 17, vec![cons(2, vec![vec![cs_reg, vec![sym("raw-slot"), -5], sym("raw-int")]])]);
    let bs_mfn = xa_air_ra_bs_csp_bare_mfn(256);
    let bs_res = xa_air_ra_allocate(bs_mfn, tx64);
    let bs_bad = vec![
        sym("ra-result"),
        sym("full"),
        "x86-64",
        map_put(map_put(map_put(HashMap::new(), 0, vec![sym("raw-slot"), 0]), 1, "rbx"), 2, "rax"),
        vec![vec![sym("raw-slot"), 0], "rbx", "rax"],
        None,
        0,
        vec!["rbx"],
        None,
        None,
        16,
        16,
        None,
        None,
        None,
        vec![0],
        xa_air_ra_build_intervals_core(bs_mfn, vec![0], vec![None], vec![None], true),
        None
    ];
    let csp_ok = if al_truthy(&(nth(0, xa_air_ra_check_result(cs_mfn, tx64, cs_res)))) {
        if stringp(cs_reg) {
            if (nth(0, xa_air_ra_check_result(cs_mfn, tx64, cs_bad))).is_none() {
                if al_truthy(&(nth(0, xa_air_ra_check_result(bs_mfn, tx64, bs_res)))) {
                    if (!al_truthy(&(xa_air_ra_res_counted_p(bs_res)))) {
                        if al_truthy(&(nth(0, xa_air_ra_check_result(bs_mfn, tx64, bs_bad)))) {
                            if (nth(0, xa_air_ra_check_result(xa_air_ra_bs_csp_bare_mfn(257), tx64, bs_bad))).is_none() {
                                if al_truthy(&(xa_air_ra_bs_csp_uncounted_p(xa_air_ra_bs_csp_press_mfn(16, None), xa_air_ra_target_x64_nhr()))) {
                                    xa_air_ra_bs_csp_uncounted_p(xa_air_ra_bs_csp_press_mfn(16, true), xa_air_ra_target_x64_nhr())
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
    };
    csp_ok
}

/// One-block function `v`, `n` live across an `l.alloc` cold safepoint with MIR flags `fl` and slot 4 clear.
// local
fn xa_air_ra_bs_csp_bare_mfn(fl: Val) -> Val {
    xa_air_ra_mk_mfn(
        "csp_bare",
        xa_air_list_to_vec(
            vec![
                xa_air_ra_mk_vreg(0, "v", "val"),
                xa_air_ra_mk_vreg(1, "n", "i64"),
                xa_air_ra_mk_vreg(2, "p", "ptr")
            ]
        ),
        xa_air_list_to_vec(
            vec![
                xa_air_ra_mk_mblk(
                    0,
                    "entry",
                    None,
                    vec![0, 1],
                    xa_air_list_to_vec(
                        vec![
                            xa_air_ra_mk_minst("l.alloc", None, vec![xa_air_ra_mk_def(2, sym("any"))], vec!["rax", "rcx"], fl),
                            xa_air_ra_mk_minst(
                                "ret",
                                vec![xa_air_ra_mk_use(0, sym("any")), xa_air_ra_mk_use(1, sym("any"))],
                                None,
                                None,
                                0
                            )
                        ]
                    ),
                    None,
                    None
                )
            ]
        ),
        None,
        None,
        None
    )
}

/// Vals `v0..v{n-1}` defined in order, then a nogc cold-block call (MIR flags 258) they all cross before `ret` reads
/// them; `two-p` puts the `ret` in a second block. With more vals than GPRs some spill.
// local
fn xa_air_ra_bs_csp_press_mfn(n: Val, two_p: Val) -> Val {
    let defs = xa_air_ra_bs_csp_insts(0, n, sym("def"), None);
    let csp = xa_air_ra_mk_minst("call.rt", None, None, None, 258);
    let ret = xa_air_ra_mk_minst("ret", xa_air_ra_bs_csp_insts(0, n, sym("use"), None), None, None, 0);
    xa_air_ra_mk_mfn(
        "csp_press",
        xa_air_list_to_vec(xa_air_ra_bs_csp_insts(0, n, sym("vreg"), None)),
        xa_air_list_to_vec(
            if al_truthy(&(two_p)) {
                vec![
                    xa_air_ra_mk_mblk(
                        0,
                        "entry",
                        None,
                        None,
                        xa_air_list_to_vec(xa_append_fast(defs, vec![csp, xa_air_ra_mk_minst("jump", None, None, None, 0)])),
                        vec![1],
                        None
                    ),
                    xa_air_ra_mk_mblk(1, "exit", None, None, xa_air_list_to_vec(vec![ret]), None, None)
                ]
            } else {
                vec![
                    xa_air_ra_mk_mblk(
                        0,
                        "entry",
                        None,
                        None,
                        xa_air_list_to_vec(xa_append_fast(defs, vec![csp, ret])),
                        None,
                        None
                    )
                ]
            }
        ),
        None,
        None,
        None
    )
}

/// Per val `i` in [i, n): its vreg, defining `h.const` or use operand (`kind` `'vreg`, `'def` or `'use`), in order.
// local
fn xa_air_ra_bs_csp_insts(i: Val, n: Val, kind: Val, acc: Val) -> Val {
    if (i >= n) {
        reverse(acc)
    } else {
        xa_air_ra_bs_csp_insts(al_wrap((i + 1)), n, kind, cons(
            (if al_eq(kind, sym("vreg")) { xa_air_ra_mk_vreg(i, concat("v", i.to_string()), "val") } else { (if al_eq(kind, sym("def")) { xa_air_ra_mk_minst("h.const", None, vec![xa_air_ra_mk_def(i, sym("any"))], None, 0) } else { xa_air_ra_mk_use(i, sym("any")) }) }),
            acc
        ))
    }
}

/// Both allocators keep `mfn` (nogc cold safepoints only) uncounted with no GC slot although vals spill, so the x86-64
/// no-heap-regs target may keep `r12`/`r13` (a counted frame would need them pinned), and the checker accepts both.
// local
fn xa_air_ra_bs_csp_uncounted_p(mfn: Val, tgt: Val) -> Val {
    let full = xa_air_ra_allocate(mfn, tgt);
    let fast = xa_air_ra_allocate_fast(mfn, tgt);
    if (!al_truthy(&(xa_air_ra_res_counted_p(full)))) {
        if (xa_air_ra_res_n_gc_slots(full) == 0) {
            if al_truthy(&(xa_air_ra_bs_csp_raw_val_p(0, mfn[2].len(), xa_air_ra_res_loc_map(full)))) {
                if al_truthy(&(nth(0, xa_air_ra_check_result(mfn, tgt, full)))) {
                    if (!al_truthy(&(xa_air_ra_res_counted_p(fast)))) {
                        if (xa_air_ra_res_n_gc_slots(fast) == 0) {
                            nth(0, xa_air_ra_check_result(mfn, tgt, fast))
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

/// True when some vreg in [i, n) has a raw stack slot in `loc-map` (the pressure spilled a val).
// local
fn xa_air_ra_bs_csp_raw_val_p(i: Val, n: Val, loc_map: Val) -> Val {
    if (i >= n) {
        None
    } else if al_truthy(&(xa_air_ra_raw_slot_p(loc_map.get(i)))) {
        true
    } else {
        xa_air_ra_bs_csp_raw_val_p(al_wrap((i + 1)), n, loc_map)
    }
}

/// Bench-suite fast-RA arena-exit scrubbing fixture (cold sibling laid out last); returns
/// `(ok check-x64 check-a64)`.
// local
fn xa_air_ra_bs_fast_ae(tx64: Val, ta64: Val) -> Val {
    let fast_ae_mfn = xa_air_ra_mk_mfn(
        "fast_ae_cold",
        xa_air_list_to_vec(
            vec![
                xa_air_ra_mk_vreg(0, "a", "val"),
                xa_air_ra_mk_vreg(1, "b", "val"),
                xa_air_ra_mk_vreg(2, "r", "val")
            ]
        ),
        xa_air_list_to_vec(
            vec![
                xa_air_ra_mk_mblk(
                    0,
                    "entry",
                    None,
                    None,
                    xa_air_list_to_vec(
                        vec![
                            xa_air_ra_mk_minst("h.arena.enter", None, None, None, 16),
                            xa_air_ra_mk_minst("l.alloc", None, vec![xa_air_ra_mk_def(0, sym("any"))], None, 257),
                            xa_air_ra_mk_minst("l.alloc", None, vec![xa_air_ra_mk_def(1, sym("any"))], None, 257),
                            xa_air_ra_mk_minst("br", vec![xa_air_ra_mk_use(0, sym("any"))], None, None, 0)
                        ]
                    ),
                    vec![1, 2],
                    None
                ),
                xa_air_ra_mk_mblk(
                    1,
                    "mid",
                    None,
                    None,
                    xa_air_list_to_vec(
                        vec![
                            xa_air_ra_mk_minst(
                                "h.arena.exit",
                                vec![xa_air_ra_mk_use(0, sym("any"))],
                                vec![xa_air_ra_mk_def(2, sym("any"))],
                                None,
                                33
                            ),
                            xa_air_ra_mk_minst("jmp", None, None, None, 0)
                        ]
                    ),
                    vec![3],
                    None
                ),
                xa_air_ra_mk_mblk(
                    2,
                    "cold",
                    true,
                    None,
                    xa_air_list_to_vec(vec![xa_air_ra_mk_minst("ret", vec![xa_air_ra_mk_use(1, sym("any"))], None, None, 0)]),
                    None,
                    None
                ),
                xa_air_ra_mk_mblk(
                    3,
                    "exit",
                    None,
                    None,
                    xa_air_list_to_vec(vec![xa_air_ra_mk_minst("ret", vec![xa_air_ra_mk_use(2, sym("any"))], None, None, 0)]),
                    None,
                    None
                )
            ]
        ),
        true,
        None,
        None
    );
    let fast_ae_x64 = xa_air_ra_allocate_fast(fast_ae_mfn, tx64);
    let fast_ae_a64 = xa_air_ra_allocate_fast(fast_ae_mfn, ta64);
    let fast_ae_chk_x64 = xa_air_ra_check_result(fast_ae_mfn, tx64, fast_ae_x64);
    let fast_ae_chk_a64 = xa_air_ra_check_result(fast_ae_mfn, ta64, fast_ae_a64);
    let fast_ae_iv = xa_air_ra_res_ivinfo(fast_ae_x64);
    let fast_ae_lin_plan = xa_air_ra_build_scrub_plan(
        xa_air_ra_ivinfo_arena_exits(fast_ae_iv),
        xa_air_ra_ivinfo_ivs(fast_ae_iv),
        xa_air_ra_res_loc_map(fast_ae_x64),
        tx64,
        None
    );
    let fast_ae_b0_plan = xa_air_ra_build_scrub_plan_fast(
        xa_air_ra_ivinfo_arena_exits(fast_ae_iv),
        fast_ae_mfn[3],
        xa_air_ra_res_order(fast_ae_x64),
        xa_air_ra_ivinfo_blk_spans(fast_ae_iv),
        xa_air_ra_ivinfo_ivs(fast_ae_iv),
        xa_air_ra_res_loc_map(fast_ae_x64),
        tx64,
        0,
        0,
        None
    );
    let fast_ae_ok = if (xa_air_ra_res_order(fast_ae_x64) == vec![0, 1, 3, 2]) {
        if (xa_air_ra_res_order(fast_ae_a64) == vec![0, 1, 3, 2]) {
            if al_truthy(&(nth(0, fast_ae_chk_x64))) {
                if al_truthy(&(nth(0, fast_ae_chk_a64))) {
                    (
                        (fast_ae_b0_plan == fast_ae_lin_plan) &&
                        (!(xa_air_ra_res_scrub_plan(fast_ae_x64) == fast_ae_lin_plan))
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
    };
    vec![fast_ae_ok, fast_ae_chk_x64, fast_ae_chk_a64]
}

/// Bench-suite arena-CFG catch-handler snapshot fixture: the handler gets the outer region stack and the outer exit
/// scrubs the dead outer-arena value on both allocators and targets.
// local
fn xa_air_ra_bs_catch_arena_snap(tx64: Val, ta64: Val) -> Val {
    let ce_ar_mfn = xa_air_ra_mk_mfn(
        "catch_arena_snap",
        xa_air_list_to_vec(
            vec![
                xa_air_ra_mk_vreg(0, "d0", "val"),
                xa_air_ra_mk_vreg(1, "in_r", "val"),
                xa_air_ra_mk_vreg(2, "out_r", "val")
            ]
        ),
        xa_air_list_to_vec(
            vec![
                xa_air_ra_mk_mblk_hn(
                    0,
                    "entry",
                    None,
                    None,
                    None,
                    vec![
                        xa_air_ra_mk_minst("h.arena.enter", None, None, None, 16),
                        xa_air_ra_mk_minst("l.alloc", None, vec![xa_air_ra_mk_def(0, sym("any"))], None, 257),
                        xa_air_ra_mk_minst("h.catch.enter", None, None, None, 65),
                        xa_air_ra_mk_minst("h.arena.enter", None, None, None, 16),
                        xa_air_ra_mk_minst("jump", None, None, None, 0)
                    ],
                    vec![1, 4],
                    vec![1],
                    None,
                    vec![cons(2, 4)]
                ),
                xa_air_ra_mk_mblk_hn(
                    1,
                    "inner_a",
                    None,
                    None,
                    None,
                    vec![
                        xa_air_ra_mk_minst("call", None, None, None, 3),
                        xa_air_ra_mk_minst("jump", None, None, None, 0)
                    ],
                    vec![2, 4],
                    vec![2],
                    None,
                    None
                ),
                xa_air_ra_mk_mblk_hn(
                    2,
                    "inner_b",
                    None,
                    None,
                    None,
                    vec![
                        xa_air_ra_mk_minst(
                            "h.arena.exit",
                            vec![xa_air_ra_mk_use(0, sym("any"))],
                            vec![xa_air_ra_mk_def(1, sym("any"))],
                            None,
                            33
                        ),
                        xa_air_ra_mk_minst("h.catch.exit", None, None, None, 129),
                        xa_air_ra_mk_minst("jump", None, None, None, 0)
                    ],
                    vec![3],
                    vec![3],
                    None,
                    None
                ),
                xa_air_ra_mk_mblk_hn(
                    3,
                    "join_exit",
                    None,
                    None,
                    None,
                    vec![
                        xa_air_ra_mk_minst(
                            "h.arena.exit",
                            vec![xa_air_ra_mk_use(1, sym("any"))],
                            vec![xa_air_ra_mk_def(2, sym("any"))],
                            None,
                            33
                        ),
                        xa_air_ra_mk_minst("ret", vec![xa_air_ra_mk_use(2, sym("any"))], None, None, 0)
                    ],
                    None,
                    None,
                    None,
                    None
                ),
                xa_air_ra_mk_mblk_hn(
                    4,
                    "catch_h",
                    true,
                    true,
                    None,
                    vec![xa_air_ra_mk_minst("jump", None, None, None, 0)],
                    vec![3],
                    vec![3],
                    None,
                    None
                )
            ]
        ),
        true,
        true,
        None
    );
    let ce_ar_cfg = xa_air_ra_compute_arena_cfg(xa_air_ra_mfn_blks(ce_ar_mfn), xa_air_ra_lin_order(ce_ar_mfn));
    let ce_ar_x64 = xa_air_ra_allocate(ce_ar_mfn, tx64);
    let ce_ar_a64 = xa_air_ra_allocate(ce_ar_mfn, ta64);
    let ce_ar_fx64 = xa_air_ra_allocate_fast(ce_ar_mfn, tx64);
    let ce_ar_fa64 = xa_air_ra_allocate_fast(ce_ar_mfn, ta64);
    let ce_ar_ok = if (tail(ce_ar_cfg).get(4) == vec![1]) {
        if (tail(ce_ar_cfg).get(3) == vec![1]) {
            if al_truthy(&(nth(0, xa_air_ra_check_result(ce_ar_mfn, tx64, ce_ar_x64)))) {
                if al_truthy(&(nth(0, xa_air_ra_check_result(ce_ar_mfn, ta64, ce_ar_a64)))) {
                    if al_truthy(&(nth(0, xa_air_ra_check_result(ce_ar_mfn, tx64, ce_ar_fx64)))) {
                        if al_truthy(&(nth(0, xa_air_ra_check_result(ce_ar_mfn, ta64, ce_ar_fa64)))) {
                            if al_truthy(&(xa_air_ra_in_list_p(
                                    xa_air_ra_res_loc_map(ce_ar_x64).get(0),
                                    nth(1, nth(1, xa_air_ra_res_scrub_plan(ce_ar_x64)))
                                ))) {
                                xa_air_ra_in_list_p(
                                    xa_air_ra_res_loc_map(ce_ar_a64).get(0),
                                    nth(1, nth(1, xa_air_ra_res_scrub_plan(ce_ar_a64)))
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
    };
    ce_ar_ok
}

/// AIR-L fixture for the remat group: six fixnum, a nil and a negative constant all live across two calls.
pub fn xa_air_ra_bs_remat_src() -> Val {
    concat("(func rm_hp ((x val)) -> (val) (attrs (effects read write alloc move hp trap div)) (block entry ((x val)) ", "(= (c1 val) (h.const (i 101)) (facts fix)) (= (c2 val) (h.const (i 102)) (facts fix)) ", "(= (c3 val) (h.const (i 103)) (facts fix)) (= (c4 val) (h.const (i 104)) (facts fix)) ", "(= (c5 val) (h.const (i 105)) (facts fix)) (= (c6 val) (h.const (i 106)) (facts fix)) ", "(= (c7 val) (h.const nil)) (= (c8 val) (h.const (i -7))) ", "(= (r1 val) (call g x)) (= (r2 val) (call g r1)) ", "(= (s1 val) (call g6 c1 c2 c3 c4 c5 c6)) (= (s2 val) (call g6 c7 c8 c1 c2 c3 r2)) ", "(= (s3 val) (call g6 c4 c5 c6 c7 c8 s1)) (= (s4 val) (call g6 s2 s3 c1 c2 c3 c4)) (ret s4)))")
}

/// One target's remat check: the chosen allocation is the split function, its frame is strictly smaller than the
/// spilling allocation's, the post-RA checker accepts it, and no surviving `h.const` vreg lives in a stack slot.
pub fn xa_air_ra_bs_remat_ok_p(air_fn: Val, mir0: Val, rm: Val, target: Val) -> Val {
    let ra0 = xa_air_ra_allocate(nth(0, mir0), target);
    let fn1 = nth(0, rm);
    let mfn1 = nth(0, nth(1, rm));
    let ra1 = nth(2, rm);
    let sc = xa_air_ra_remat_scan_blks(
        xa_air_fn_blocks(fn1),
        0,
        xa_air_fn_blocks(fn1).len(),
        xa_air_ra_tgt_name(target),
        HashMap::new(),
        HashMap::new()
    );
    let left = xa_air_ra_remat_spilled(
        mfn1[2],
        0,
        mfn1[2].len(),
        xa_air_ra_res_loc_map(ra1),
        nth(0, sc),
        HashMap::new(),
        HashMap::new()
    );
    (
        (!(al_eq(fn1, air_fn))) &&
        (
            (xa_air_ra_res_total_frame_bytes(ra1) < xa_air_ra_res_total_frame_bytes(ra0)) &&
            (
                (xa_air_ra_res_n_gc_slots(ra1) < xa_air_ra_res_n_gc_slots(ra0)) &&
                ((!((head(xa_air_ra_check_result(mfn1, target, ra1))).is_none())) && (left.len() == 0))
            )
        )
    )
}

/// AIR-L fixture whose six constants cross calls only in an intermediate block, so the pre-allocation split leaves
/// them and the allocator's spills drive the rematerializing retry.
pub fn xa_air_ra_bs_remat_src2() -> Val {
    concat("(func rm_mid ((x val)) -> (val) (attrs (effects read write alloc move hp trap div)) (block entry ((x val)) ", "(= (c1 val) (h.const (i 11)) (facts fix)) (= (c2 val) (h.const (i 12)) (facts fix)) ", "(= (c3 val) (h.const (i 13)) (facts fix)) (= (c4 val) (h.const (i 14)) (facts fix)) ", "(= (c5 val) (h.const nil)) (= (c6 val) (h.const (i -3))) (jump (mid))) ", "(block mid () (= (r1 val) (call g x)) (= (r2 val) (call g r1)) (jump (use r2))) ", "(block use ((p val)) (= (s1 val) (call g6 c1 c2 c3 c4 c5 c6)) (= (s2 val) (call g2 p s1)) (ret s2)))")
}

/// The backends' rematerializing allocation (xa-be-x64-ra-remat / xa-be-a64-ra-remat) over the generic AIR -> MIR
/// bridge: pre-allocation split, allocation, then one spill-driven retry kept when the frame is no larger.
pub fn xa_air_ra_bs_remat_run(air_fn0: Val, target: Val) -> Val {
    let air_fn = xa_air_ra_remat_presplit(air_fn0, target);
    let mfn0 = xa_air_ra_from_air_fn(air_fn, target);
    let ra0 = xa_air_ra_allocate(mfn0, target);
    let fn1 = xa_air_ra_remat_fn(air_fn, mfn0, ra0, target);
    if fn1.is_none() {
        vec![air_fn, vec![mfn0], ra0]
    } else {
        let mfn1 = xa_air_ra_from_air_fn(fn1, target);
        let ra1 = xa_air_ra_allocate(mfn1, target);
        if al_truthy(&(xa_air_ra_remat_better_p(ra0, ra1))) {
            vec![fn1, vec![mfn1], ra1]
        } else {
            vec![air_fn, vec![mfn0], ra0]
        }
    }
}

/// Bench-suite group: constants live across calls on x86-64 and AArch64 are rematerialized at their uses, by the
/// pre-allocation split (fixture 1) and by the spill-driven retry (fixture 2), removing GC slots with a clean post-RA
/// check.
pub fn xa_air_ra_bs_remat(tx64: Val, ta64: Val) -> Val {
    let f1 = tail(xa_air_parse_func(head(xa_std_parse_lisp(xa_air_ra_bs_remat_src()))));
    let f2 = tail(xa_air_parse_func(head(xa_std_parse_lisp(xa_air_ra_bs_remat_src2()))));
    if al_truthy(&(xa_air_ra_bs_remat_ok_p(f1, vec![xa_air_ra_from_air_fn(f1, tx64)], xa_air_ra_bs_remat_run(f1, tx64), tx64))) {
        if al_truthy(&(xa_air_ra_bs_remat_ok_p(f1, vec![xa_air_ra_from_air_fn(f1, ta64)], xa_air_ra_bs_remat_run(f1, ta64), ta64))) {
            if al_eq(xa_air_ra_remat_presplit(f2, tx64), f2) {
                if al_eq(xa_air_ra_remat_presplit(f2, ta64), f2) {
                    if al_truthy(&(xa_air_ra_bs_remat_ok_p(f2, vec![xa_air_ra_from_air_fn(f2, tx64)], xa_air_ra_bs_remat_run(f2, tx64), tx64))) {
                        xa_air_ra_bs_remat_ok_p(f2, vec![xa_air_ra_from_air_fn(f2, ta64)], xa_air_ra_bs_remat_run(f2, ta64), ta64)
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

/// Self-test and benchmark suite covering parallel copies, AIR bridging, nested arenas, catch handlers, raw safepoints, RPO, allocas, tailcalls, copy chains, and 100-block stress.
pub fn xa_air_ra_bench_suite() -> Val {
    let tx64 = xa_air_ra_target_x64();
    let ta64 = xa_air_ra_target_a64();
    let pcs = xa_air_ra_bs_parcopy();
    let pc1 = nth(0, pcs);
    let pc2 = nth(1, pcs);
    let pc3 = nth(2, pcs);
    let pc_a64_simd_fp_ok = nth(3, pcs);
    let pc_err_tmp = nth(4, pcs);
    let pc_err_dup = nth(5, pcs);
    let bridge = xa_air_ra_bs_air_bridge(tx64, ta64);
    let b_air_x64 = nth(0, bridge);
    let b_air_a64 = nth(1, bridge);
    let neg_chk = nth(2, bridge);
    let arena_nested_ok = xa_air_ra_bs_arena_nested(tx64);
    let arena_handler_ok = xa_air_ra_bs_arena_handler(tx64, ta64);
    let arena_edge_ok = xa_air_ra_bs_arena_edge(tx64, ta64);
    let catch_ok = xa_air_ra_bs_catch(tx64, ta64);
    let raw_sp_ok = xa_air_ra_bs_raw_sp(tx64, ta64);
    let rpo_ok = xa_air_ra_bs_rpo();
    let alloca_ok = xa_air_ra_bs_alloca(tx64, ta64);
    let stress = xa_air_ra_gen_stress_mfn(100, 10);
    let b_stress_x64 = xa_air_ra_bench_run(stress, tx64);
    let b_stress_a64 = xa_air_ra_bench_run(stress, ta64);
    let tcl = xa_air_ra_bs_tailcall(tx64);
    let tc_ok = nth(0, tcl);
    let liv_eq_ok = nth(1, tcl);
    let raw_root_ok = xa_air_ra_bs_raw_root(tx64);
    let csp_ok = xa_air_ra_bs_csp(tx64);
    let csp_a64_ok = xa_air_ra_bs_csp_a64(ta64);
    let cc_chain_ok = if al_truthy(&(xa_air_ra_ccd_test_p())) {
        if al_truthy(&(xa_air_ra_cc_chain_ok_p(64, tx64))) {
            if al_truthy(&(xa_air_ra_cc_chain_ok_p(65, tx64))) {
                if al_truthy(&(xa_air_ra_cc_chain_ok_p(64, ta64))) {
                    xa_air_ra_cc_chain_ok_p(65, ta64)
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
    };
    let fae = xa_air_ra_bs_fast_ae(tx64, ta64);
    let fast_ae_ok = nth(0, fae);
    let fast_ae_chk_x64 = nth(1, fae);
    let fast_ae_chk_a64 = nth(2, fae);
    let ce_ar_ok = xa_air_ra_bs_catch_arena_snap(tx64, ta64);
    let remat_ok = xa_air_ra_bs_remat(tx64, ta64);
    let remat_f64_ok = xa_air_ra_bs_remat_f64(tx64, ta64);
    let loop_co_ok = xa_air_ra_bs_loop_coalesce(tx64, ta64);
    vec![
        if al_truthy(&(pc1)) {
            if al_truthy(&(pc2)) {
                if al_truthy(&(pc3)) {
                    if al_truthy(&(pc_a64_simd_fp_ok)) {
                        if al_truthy(&(pc_err_tmp)) {
                            if al_truthy(&(pc_err_dup)) {
                                if al_truthy(&(nth(0, b_air_x64))) {
                                    if al_truthy(&(nth(1, b_air_x64))) {
                                        if al_truthy(&(nth(0, b_air_a64))) {
                                            if al_truthy(&(nth(1, b_air_a64))) {
                                                if al_truthy(&(arena_nested_ok)) {
                                                    if al_truthy(&(arena_handler_ok)) {
                                                        if al_truthy(&(arena_edge_ok)) {
                                                            if al_truthy(&(catch_ok)) {
                                                                if al_truthy(&(raw_sp_ok)) {
                                                                    if al_truthy(&(rpo_ok)) {
                                                                        if al_truthy(&(alloca_ok)) {
                                                                            if al_truthy(&(tc_ok)) {
                                                                                if al_truthy(&(raw_root_ok)) {
                                                                                    if al_truthy(&(liv_eq_ok)) {
                                                                                        if al_truthy(&(csp_ok)) {
                                                                                            if al_truthy(&(csp_a64_ok)) {
                                                                                                if al_truthy(&(cc_chain_ok)) {
                                                                                                    if al_truthy(&(fast_ae_ok)) {
                                                                                                        if al_truthy(&(ce_ar_ok)) {
                                                                                                            if al_truthy(&(remat_ok)) {
                                                                                                                if al_truthy(&(remat_f64_ok)) {
                                                                                                                    if al_truthy(&(loop_co_ok)) {
                                                                                                                        if al_truthy(&(xa_air_ra_spill_homes_test())) {
                                                                                                                            if al_truthy(&(xa_air_ra_compact_crossing_test(tx64))) {
                                                                                                                                if al_truthy(&(xa_air_ra_compact_crossing_test(ta64))) {
                                                                                                                                    if (nth(0, neg_chk)).is_none() {
                                                                                                                                        if al_truthy(&(nth(0, b_stress_x64))) {
                                                                                                                                            if al_truthy(&(nth(1, b_stress_x64))) {
                                                                                                                                                (if al_truthy(&(nth(0, b_stress_a64))) { nth(1, b_stress_a64) } else { None })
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
        },
        vec![sym("parcopy"), pc1, pc2, pc3, pc_a64_simd_fp_ok, pc_err_tmp, pc_err_dup],
        vec![sym("air-x64"), nth(0, b_air_x64), nth(1, b_air_x64), nth(4, b_air_x64)],
        vec![sym("air-a64"), nth(0, b_air_a64), nth(1, b_air_a64), nth(4, b_air_a64)],
        vec![sym("nested-arena"), arena_nested_ok],
        vec![sym("arena-handler"), arena_handler_ok],
        vec![sym("arena-edge"), arena_edge_ok],
        vec![sym("catch"), catch_ok],
        vec![sym("raw-sp"), raw_sp_ok],
        vec![sym("rpo"), rpo_ok],
        vec![sym("alloca"), alloca_ok],
        vec![sym("tailcall-rpo"), tc_ok],
        vec![sym("raw-root"), raw_root_ok],
        vec![sym("liv-bm-eq"), liv_eq_ok],
        vec![sym("cc-chain"), cc_chain_ok],
        vec![sym("fast-ae"), fast_ae_ok, fast_ae_chk_x64, fast_ae_chk_a64],
        vec![sym("catch-arena-snap"), ce_ar_ok],
        vec![sym("remat"), remat_ok],
        vec![sym("remat-f64"), remat_f64_ok],
        vec![sym("loop-coalesce"), loop_co_ok],
        vec![sym("csp-a64"), csp_a64_ok],
        vec![sym("neg-caught"), (nth(0, neg_chk)).is_none()],
        vec![sym("stress-x64"), b_stress_x64],
        vec![sym("stress-a64"), b_stress_a64]
    ]
}

/// Removes the occupancy entry for `vid` from `occ`.
// local
fn xa_air_ra_occ_drop_vid(occ: Val, vid: i64, acc: Val) -> Val {
    if occ.is_none() {
        reverse(acc)
    } else if (tail(tail(head(occ)))[0] == vid) {
        xa_rev_prepend(acc, tail(occ))
    } else {
        xa_air_ra_occ_drop_vid(tail(occ), vid, cons(head(occ), acc))
    }
}

/// True when any vreg in `ps` is currently assigned register name `reg-s` in `loc-map`.
// local
fn xa_air_ra_recoal_has_reg_p(ps: Val, reg_s: Val, loc_map: Val) -> Val {
    if ps.is_none() {
        None
    } else if (loc_map.get(head(ps)) == reg_s) {
        true
    } else {
        xa_air_ra_recoal_has_reg_p(tail(ps), reg_s, loc_map)
    }
}

/// Looks up total edge weight of register index `r` in `(idx . w)` list `ws` (0 if absent).
// local
fn xa_air_ra_recoal_reg_w(ws: Val, r: i64) -> i64 {
    if ws.is_none() {
        0
    } else if (head(head(ws)) == r) {
        tail(head(ws))
    } else {
        xa_air_ra_recoal_reg_w(tail(ws), r)
    }
}

/// Picks the heaviest register `r != cur` from `(idx . w)` list `ws` beating `best-w` that fits `rs` without soft hit.
// local
fn xa_air_ra_recoal_best(ws: Val, cur: i64, occ: Val, rs: Val, softv: Val, vid: i64, best: i64, best_w: i64) -> i64 {
    if ws.is_none() {
        best
    } else {
        let r = head(head(ws));
        let w = tail(head(ws));
        if ((!(r == cur)) &&
            (w > best_w) &&
            al_truthy(&(xa_air_ra_lx_fits_all_p(al_vec_ref(occ, r), rs))) &&
            (softv.is_none() ||
                (al_vec_ref(softv, r)).is_none() ||
                (!(al_truthy(&(xa_air_ra_soft_hit_p(al_vec_ref(softv, r), vid, rs))))))) {
            xa_air_ra_recoal_best(tail(ws), cur, occ, rs, softv, vid, r, w)
        } else {
            xa_air_ra_recoal_best(tail(ws), cur, occ, rs, softv, vid, best, best_w)
        }
    }
}

/// Post-scan weighted edge-copy re-coalescing: moves non-fixed intervals (whose tie hints are unsatisfied and have no
/// coalesced tie-child) into an already-used `ein`/`eout` partner register strictly increasing total coalesced edge weight.
pub fn xa_air_ra_lx_recoal_loop(ivs: Val, cx: Val, loc_map: Val, occ: Val, used: i64) -> Val {
    if ivs.is_none() {
        loc_map
    } else {
        let iv = head(ivs);
        let vid = iv[0];
        let ein = xa_air_ra_iv_ein(iv);
        let eout = xa_air_ra_iv_eout(iv);
        let ecw = (if (cx.len() > 14) { cx[14] } else { None });
        let cur_s = if ((!ecw.is_none()) &&
                ((!ein.is_none()) || (!eout.is_none())) &&
                (iv[2] >= 0) &&
                iv[6].is_none() &&
                xa_air_ra_iv_croot(iv).is_none()) {
            loc_map.get(vid)
        } else {
            None
        };
        let t0 = iv[7];
        let t2 = xa_air_ra_iv_tied2(iv);
        if ((!stringp(cur_s)) ||
            ((!t0.is_none()) && (loc_map.get(t0) == cur_s)) ||
            ((!t2.is_none()) && (loc_map.get(t2) == cur_s)) ||
            ((cx.len() > 16) && al_truthy(&(xa_air_ra_recoal_has_reg_p(cx[16].get(vid), cur_s, loc_map))))) {
            xa_air_ra_lx_recoal_loop(tail(ivs), cx, loc_map, occ, used)
        } else {
            let code = xa_air_ra_lx_cand_code(iv, cx[3]);
            let cur = cx[5].get(cur_s);
            let pmask = cx[7];
            let cmask = (if code.is_none() { 0 } else { (if ((code == 1) && cx[13].contains_key(xa_air_ra_iv_class(iv))) { xa_air_ra_bm_andnot(pmask[1], pmask[0]) } else { al_vec_ref(pmask, code) }) });
            let elig = if (code.is_none() || cur.is_none()) {
                0
            } else {
                (xa_air_ra_bm_andnot(cmask, xa_air_ra_lx_clob_mask(iv, cx)) & used)
            };
            let rs = xa_air_ra_iv_ranges(iv);
            let wmask = (if (elig == 0) { 0 } else { (elig | al_wrap((1 << (cur & 63)))) });
            let ws = if (elig == 0) {
                None
            } else {
                xa_air_ra_pw_add(
                    eout,
                    vid,
                    None,
                    loc_map,
                    cx[5],
                    ecw,
                    wmask,
                    xa_air_ra_pw_add(ein, vid, true, loc_map, cx[5], ecw, wmask, None)
                )
            };
            let cw = (if ws.is_none() { 0 } else { xa_air_ra_recoal_reg_w(ws, cur) });
            let r = (if ws.is_none() { -1 } else { xa_air_ra_recoal_best(ws, cur, occ, rs, cx[11], vid, -1, cw) });
            if (r < 0) {
                xa_air_ra_lx_recoal_loop(tail(ivs), cx, loc_map, occ, used)
            } else {
                let occ1 = vec_set(occ, cur, xa_air_ra_occ_drop_vid(al_vec_ref(occ, cur), vid, None));
                let occ2 = vec_set(occ1, r, cons(cons(iv[3], cons(rs, iv)), al_vec_ref(occ1, r)));
                xa_air_ra_lx_recoal_loop(tail(ivs), cx, map_put(loc_map, vid, al_vec_ref(cx[4], r)), occ2, used)
            }
        }
    }
}

/// True when MIR instruction `mi` defines `cv` as a branch-fusible compare, fcmp, or overflow/carry flag.
// local
fn xa_air_ra_fused_cmp_def_p(mi: Val, cv: i64) -> bool {
    let op = mi[0];
    let ds = mi[2];
    if (pairp(ds) && tail(ds).is_none() && (head(ds)[1] == cv)) {
        (
            (op == "l.ult") ||
            (
                (op == "l.lt") ||
                (
                    (op == "l.eq") ||
                    (
                        (op == "l.ne") ||
                        (
                            (op == "l.gt") ||
                            (
                                (op == "l.ge") ||
                                (
                                    (op == "l.le") ||
                                    ((op == "l.ule") || ((op == "l.ugt") || ((op == "l.uge") || (op == "l.fcmp"))))
                                )
                            )
                        )
                    )
                )
            )
        )
    } else if (pairp(ds) && pairp(tail(ds)) && (head(tail(ds))[1] == cv)) {
        (
            (op == "l.add.ovf") ||
            ((op == "l.sub.ovf") || ((op == "l.mul.ovf") || ((op == "l.add.c") || (op == "l.sub.c"))))
        )
    } else {
        None
    }
}

/// Discounts pure-immediate x86-64 `l.add` constants (`uses == nil`, weight <= 450) so live loop values beat remat constants.
// local
// !unique: wm: !i64-vec, -> !i64-vec
fn xa_air_ra_wv_const_insts(minsts: Val, i: i64, n: i64, wm: Vec<i64>) -> Vec<i64> {
    if (i >= n) {
        wm
    } else {
        let mi = al_vec_ref(minsts, i);
        let ds = mi[2];
        let v = if (mi[1].is_none() && pairp(ds) && tail(ds).is_none() && (mi[0] == "l.add")) {
            head(ds)[1]
        } else {
            -1
        };
        let c = (if (numberp(v) && (v >= 0) && (v < wm.len())) { al_vec_ref(wm, v) } else { 0 });
        xa_air_ra_wv_const_insts(minsts, al_wrap((i + 1)), n, (if ((c > 0) && (c <= 450)) { i64_vec_set(wm, v, xa_air_ra_max2(1, (c >> 4))) } else { wm }))
    }
}

/// Zeros spill weight for single-use branch-fused `b1` flags (`cmp/fcmp/ovf + br`) and discounts x86-64 `l.add` constants.
// local
// !unique: wm: !i64-vec, -> !i64-vec
fn xa_air_ra_wv_post_blks(ord: Val, blks: Val, dv: Val, x64_p: Val, wm: Vec<i64>) -> Vec<i64> {
    if ord.is_none() {
        wm
    } else {
        let bid = head(ord);
        let blk = al_vec_ref(blks, bid);
        let ms = blk[4];
        let nm = ms.len();
        let bw = xa_air_ra_w_blk_bw(blk, bid, dv);
        let w1: Vec<i64> = (if al_truthy(&(x64_p)) { xa_air_ra_wv_const_insts(ms, 0, nm, wm) } else { wm }); // !unique
        let tm = (if (nm >= 2) { al_vec_ref(ms, al_wrap((nm - 1))) } else { None });
        let tus = (if ((!tm.is_none()) && (tm[0] == "br")) { tm[1] } else { None });
        let cv = (if (pairp(tus) && tail(tus).is_none()) { head(tus)[1] } else { -1 });
        let zero_p = if numberp(cv) {
            if (cv >= 0) {
                if (cv < w1.len()) {
                    if (al_vec_ref(w1, cv) == al_wrap((bw * 2))) {
                        xa_air_ra_fused_cmp_def_p(al_vec_ref(ms, al_wrap((nm - 2))), cv)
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
        };
        xa_air_ra_wv_post_blks(tail(ord), blks, dv, x64_p, (if al_truthy(&(zero_p)) { i64_vec_set(w1, cv, 0) } else { w1 }))
    }
}

/// Computes target-aware loop-depth spill weights (fused-`b1` zeroing and x86-64 const decay before `pwf_` downweight).
pub fn xa_air_ra_compute_weights_impl(order: Val, blks: Val, vregs: Val, target: Val) -> Val {
    let dv = xa_air_ra_loop_depths(order, blks);
    let n = (if vecp(vregs) { xa_air_ra_w_dense_len(vregs, 0, vregs.len(), 0) } else { -1 });
    if (n < 0) {
        xa_air_ra_w_blks(order, blks, dv, HashMap::new())
    } else {
        xa_air_ra_wv_depri_pwf(
            vregs,
            0,
            vregs.len(),
            xa_air_ra_wv_post_blks(order, blks, dv, ((!target.is_none()) && (xa_air_ra_tgt_name(target) == "x86-64")), xa_air_ra_wv_blks(order, blks, dv, vec![0; (n) as usize]))
        )
    }
}

