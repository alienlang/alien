// [Alien pure view (rust) | 128 fns, 0 structs | 0 effectful]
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

/// Checks the vregs live across one checker-visited instruction via unordered `map-fold` (zero `map-keys` sort):
/// across a call or safepoint they need a location legal there (R1/R2 rules with both crossing flags set); across a
/// cold safepoint a caller-saved register must be saved by the plan (never a SIMD value); and no clobbered register
/// may hold them.
pub fn xa_air_ra_chk_precise_vids(live: Val, defs: Val, sp_p: Val, call_p: Val, csp_p: Val, clobs: Val, ents: Val, loc_map: Val, vrep_m: Val, target: Val, counted_p: Val, ipos: Val, errs: Val) -> Val {
    if (live.is_none() || (live.len() == 0)) {
        errs
    } else {
        al_map_fold((|es, vid, _v| {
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
            if (loc.is_none() || defs.contains_key(vid)) {
                es
            } else if ((al_truthy(&(sp_p)) ||
                    al_truthy(&(call_p)) ||
                    (al_truthy(&(csp_p)) && (!al_truthy(&(csave_p))))) &&
                (!(al_truthy(&(xa_air_ra_chk_loc_allowed_p(rk, (if al_truthy(&(sp_p)) { sp_p } else { csp_p }), call_p, counted_p, loc, target)))))) {
                cons(
                    concat("live-across violation on vreg ", concat(vid.to_string(), concat(" loc=", concat(format_sexp(loc), concat(" at pos ", ipos.to_string()))))),
                    es
                )
            } else if (stringp(loc) && al_truthy(&(xa_air_ra_in_list_p(loc, clobs)))) {
                cons(
                    concat("live-across clobber of vreg ", concat(vid.to_string(), concat(" reg=", concat(loc, concat(" at pos ", ipos.to_string()))))),
                    es
                )
            } else if (al_truthy(&(csave_p)) &&
                (al_eq(rk, sym("simd")) || (!(al_truthy(&(xa_air_ra_chk_plan_has_p(ents, loc, rk))))))) {
                cons(
                    concat("cold-safepoint save missing for vreg ", concat(vid.to_string(), concat(" reg=", concat(loc, concat(" at pos ", ipos.to_string()))))),
                    es
                )
            } else {
                es
            }
        }), errs, live)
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
                let ws1 = xa_air_opt_l_dp_back_preds(ws, d, None);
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
/// clobbering instruction via unordered `map-fold` (zero `map-keys` sort), where save plans, scrubs and GC root
/// updates assume one vreg per location.
pub fn xa_air_ra_chk_coloc(live: Val, live_after: Val, occ: Val, loc_map: Val, ipos: Val, errs: Val) -> Val {
    if (live.is_none() || (live.len() == 0)) {
        errs
    } else {
        al_map_fold((|es, vid, _v| {
            let loc = loc_map.get(vid);
            if ((!loc.is_none()) && (xa_air_ra_chk_live_count(occ.get(loc), live_after, 0) > 1)) {
                cons(
                    concat("interference: co-located copies live across pos ", concat(ipos.to_string(), concat(" in ", format_sexp(loc)))),
                    es
                )
            } else {
                es
            }
        }), errs, live)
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

/// Collects live `val` locations directly from `live` map via O(K) unordered `map-fold` (zero `map-keys` sort).
pub fn xa_air_ra_chk_ae_live_locs_map(live: Val, dset: Val, loc_map: Val, vrep_m: Val) -> Val {
    if (live.is_none() || (live.len() == 0)) {
        HashMap::new()
    } else {
        al_map_fold((|m, v, _val| {
            let loc = loc_map.get(v);
            if ((!loc.is_none()) &&
                (!dset.contains_key(v)) &&
                al_eq(xa_air_ra_rep_kind(vrep_m.get(v)), sym("val"))) {
                map_put(m, loc, true)
            } else {
                m
            }
        }), HashMap::new(), live)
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
        let dset = xa_air_ra_opnds_add_defs(defs, HashMap::new());
        let live1 = xa_air_ra_chk_live_kill(defs, live);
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
            xa_air_ra_chk_precise_vids(live, dset, sp_p, call_p, csp_p, clobs, (if al_truthy(&(csp_p)) { plan_m.get(ipos) } else { None }), loc_map, vrep_m, target, counted_p, ipos, errs)
        };
        let errs1 = if (!al_truthy(&(coloc_p))) {
            errs1a
        } else {
            xa_air_ra_chk_coloc(live, live1, occ, loc_map, ipos, errs1a)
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
                xa_air_ra_chk_ae_live_locs_map(live, dset, loc_map, vrep_m)
            })
        };
        let live2 = xa_air_ra_opnds_add_defs(uses, live1);
        let og = xa_air_ra_chk_occ_gen(xa_air_ra_liv_opnds_vids(uses, None), live2, xa_air_ra_chk_occ_kill(defs, occ, loc_map), loc_map, ccm, ipos, errs3);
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
    let prec = xa_air_ra_chk_precise_blks(order, mfn[3], xa_air_ra_ivinfo_blk_spans(ivinfo), nth(0, liv), nth(1, liv), acfg_cstk_in, loc_map, xa_air_ra_build_vrep_map(vregs, 0, nv, HashMap::new()), target, counted_p, xa_be_leaf_ut_al_map(plan, HashMap::new()), xa_air_ra_chk_cc_roots(mfn, order), HashMap::new(), errs15);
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

/// Signed bit-width `w` (`1..64`) of fixnum `n` (`-2^(w-1) <= n <= 2^(w-1)-1`), or 64 if non-fixnum.
// local
fn xa_air_u8t_sw(n: Val) -> Val {
    if (!al_truthy(&(xa_air_s3_fixnum_p(n)))) {
        64
    } else {
        xa_air_u8t_sw_l((if (n < 0) { al_wrap((-1 - n)) } else { n }), 1)
    }
}

/// Bit-counting loop for `xa-air-u8t-sw`.
// local
fn xa_air_u8t_sw_l(m: Val, w: Val) -> Val {
    if ((m <= 0) || (w >= 64)) {
        w
    } else {
        xa_air_u8t_sw_l((m >> 1), al_wrap((w + 1)))
    }
}

/// Fast O(N) pre-check: bit0=has `(l.zext i64 i8)`, bit1=has `l.shl`, bit2=some block has `>= 6` `(l.loadx (type i8))`.
// local
fn xa_air_u8t_cand(blks: Val, b: Val, nb: Val, vt: Val, fl: Val) -> Val {
    if ((b >= nb) || (fl == 7)) {
        fl
    } else {
        let iv = xa_air_blk_insts(al_vec_ref(blks, b));
        let r = xa_air_u8t_cand_iv(iv, 0, iv.len(), vt, fl, 0);
        xa_air_u8t_cand(blks, al_wrap((b + 1)), nb, vt, (if (tail(r) >= 6) { (head(r) | 4) } else { head(r) }))
    }
}

/// Per-block scan for `xa-air-u8t-cand`.
// local
fn xa_air_u8t_cand_iv(iv: Val, i: Val, n: Val, vt: Val, fl: Val, lc: Val) -> Val {
    if (i >= n) {
        cons(fl, lc)
    } else {
        let ins = al_vec_ref(iv, i);
        let op = xa_air_inst_op(ins).to_string();
        let as_ = xa_air_inst_args(ins);
        let f1 = (if ((op == "l.zext") &&
            pairp(as_) &&
            pairp(tail(as_)) &&
            ((xa_air_v_op_type(nth(1, as_), vt)).to_string() == "i8")) { (fl | 1) } else { (if (op == "l.shl") { (fl | 2) } else { fl }) });
        let lc1 = if ((op == "l.loadx") && pairp(as_) && (xa_air_v_op_arg1(head(as_)).to_string() == "i8")) {
            al_wrap((lc + 1))
        } else {
            lc
        };
        xa_air_u8t_cand_iv(iv, al_wrap((i + 1)), n, vt, f1, lc1)
    }
}

/// Raw signed bit-width of operand `o` from `sw-m` or immediate, defaulting to 64.
// local
fn xa_air_u8t_rsw(o: Val, sw_m: Val) -> Val {
    if al_eq(xa_air_v_op_tag(o), sym("imm-i")) {
        xa_air_u8t_sw(xa_air_v_op_arg1(o))
    } else if al_eq(xa_air_v_op_tag(o), sym("var")) {
        let w = sw_m.get(xa_air_v_op_arg1(o));
        if w.is_none() {
            64
        } else {
            w
        }
    } else {
        64
    }
}

/// Resolve operand `o` as untagged `(uvar v)` or `(imm-i (c>>3))` when proven `sw <= 58`, else nil.
// local
fn xa_air_u8t_uop(o: Val, usw_m: Val) -> Val {
    if al_eq(xa_air_v_op_tag(o), sym("var")) {
        let w = usw_m.get(xa_air_v_op_arg1(o));
        if ((!w.is_none()) && (w <= 58)) {
            cons(vec![sym("uvar"), xa_air_v_op_arg1(o)], w)
        } else {
            None
        }
    } else if al_eq(xa_air_v_op_tag(o), sym("imm-i")) {
        let c = xa_air_v_op_arg1(o);
        if (al_truthy(&(xa_air_s3_fixnum_p(c))) && ((c & 7) == 0)) {
            let w = xa_air_u8t_sw((c >> 3));
            if (w <= 58) {
                cons(vec![sym("imm-i"), (c >> 3)], w)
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

/// True when `attrs` contains only `k0`/`k1` `"fix"` metadata (safe to strip when untagging `l.cmp`).
// local
fn xa_air_u8t_cmp_attrs_ok_p(attrs: Val) -> Val {
    if attrs.is_none() {
        true
    } else if (pairp(head(attrs)) &&
        ((head(head(attrs)).to_string() == "k0") || (head(head(attrs)).to_string() == "k1")) &&
        (tail(head(attrs)) == "fix")) {
        xa_air_u8t_cmp_attrs_ok_p(tail(attrs))
    } else {
        None
    }
}

/// Match one single-result `i64` instruction as a tagged `u8-vec-ref` fixnum tree (`usw <= 58`): returns `(ut . usw)` or nil.
// local
fn xa_air_u8t_match(op: Val, as_: Val, sw_m: Val, usw_m: Val, sar_m: Val) -> Val {
    let n = xa_list_len(as_);
    if ((op == "l.shl") &&
        (n == 2) &&
        al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) &&
        al_eq(xa_air_v_op_tag(nth(1, as_)), sym("imm-i")) &&
        al_truthy(&(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(1, as_)))))) {
        let x = xa_air_v_op_arg1(nth(0, as_));
        let k = xa_air_v_op_arg1(nth(1, as_));
        let ux = usw_m.get(x);
        let sx = sar_m.get(x);
        let wx = xa_air_u8t_rsw(nth(0, as_), sw_m);
        if (ux.is_none() && (k == 3) && (wx <= 58)) {
            cons(vec![sym("leaf"), x], wx)
        } else if ((!ux.is_none()) && (k >= 1) && (k <= 24) && (al_wrap((ux + k)) <= 58)) {
            cons(vec![sym("shl-u"), x, k], al_wrap((ux + k)))
        } else if (pairp(sx) &&
            (tail(sx) == 3) &&
            (k >= 4) &&
            (k <= 24) &&
            usw_m.contains_key(head(sx)) &&
            (al_wrap((usw_m.get(head(sx)) + al_wrap((k - 3)))) <= 58)) {
            cons(
                vec![sym("shl-u"), head(sx), al_wrap((k - 3))],
                al_wrap((usw_m.get(head(sx)) + al_wrap((k - 3))))
            )
        } else if (ux.is_none() && (k >= 4) && (k <= 24) && (al_wrap((wx + al_wrap((k - 3)))) <= 58)) {
            cons(vec![sym("shl-r"), x, al_wrap((k - 3))], al_wrap((wx + al_wrap((k - 3)))))
        } else {
            None
        }
    } else if ((op == "l.mul") && (n == 2)) {
        let a0 = nth(0, as_);
        let a1 = nth(1, as_);
        let t0 = xa_air_v_op_tag(a0);
        let t1 = xa_air_v_op_tag(a1);
        let vo = (if (al_eq(t0, sym("var")) && al_eq(t1, sym("imm-i"))) { a0 } else { (if (al_eq(t1, sym("var")) && al_eq(t0, sym("imm-i"))) { a1 } else { None }) });
        let co = (if (al_eq(t0, sym("var")) && al_eq(t1, sym("imm-i"))) { a1 } else { (if (al_eq(t1, sym("var")) && al_eq(t0, sym("imm-i"))) { a0 } else { None }) });
        if ((!vo.is_none()) && al_truthy(&(xa_air_s3_fixnum_p(xa_air_v_op_arg1(co))))) {
            let v = xa_air_v_op_arg1(vo);
            let c = xa_air_v_op_arg1(co);
            let uv = usw_m.get(v);
            let wv = xa_air_u8t_rsw(vo, sw_m);
            if ((!uv.is_none()) && (al_wrap((uv + xa_air_u8t_sw(c))) <= 58)) {
                cons(vec![sym("mul-u"), v, c], al_wrap((uv + xa_air_u8t_sw(c))))
            } else if (uv.is_none() && ((c & 7) == 0) && (al_wrap((wv + xa_air_u8t_sw((c >> 3)))) <= 58)) {
                cons(vec![sym("mul-r"), v, (c >> 3)], al_wrap((wv + xa_air_u8t_sw((c >> 3)))))
            } else {
                None
            }
        } else if (al_eq(t0, sym("var")) && al_eq(t1, sym("var"))) {
            let v0 = xa_air_v_op_arg1(a0);
            let v1 = xa_air_v_op_arg1(a1);
            let u0 = usw_m.get(v0);
            let u1 = usw_m.get(v1);
            let w0 = xa_air_u8t_rsw(a0, sw_m);
            let w1 = xa_air_u8t_rsw(a1, sw_m);
            if ((!u0.is_none()) && u1.is_none() && (al_wrap((u0 + w1)) <= 58)) {
                cons(vec![sym("mul-ur"), v0, v1], al_wrap((u0 + w1)))
            } else if ((!u1.is_none()) && u0.is_none() && (al_wrap((u1 + w0)) <= 58)) {
                cons(vec![sym("mul-ur"), v1, v0], al_wrap((u1 + w0)))
            } else {
                None
            }
        } else {
            None
        }
    } else if ((op == "l.and") &&
        (n == 2) &&
        al_truthy(&({
            let sv = (if (al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) && (nth(1, as_) == vec![sym("imm-i"), -8])) { xa_air_v_op_arg1(nth(0, as_)) } else { (if (al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) && (nth(0, as_) == vec![sym("imm-i"), -8])) { xa_air_v_op_arg1(nth(1, as_)) } else { None }) });
            ((!sv.is_none()) && (pairp(sar_m.get(sv)) && usw_m.contains_key(head(sar_m.get(sv)))))
        }))) {
        let se = sar_m.get(if al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) {
            xa_air_v_op_arg1(nth(0, as_))
        } else {
            xa_air_v_op_arg1(nth(1, as_))
        });
        cons(
            vec![sym("sar-u"), head(se), tail(se)],
            xa_air_ra_max2(1, al_wrap((usw_m.get(head(se)) - tail(se))))
        )
    } else if (((op == "l.add") || (op == "l.sub") || (op == "l.and") || (op == "l.or") || (op == "l.xor")) &&
        (n == 2)) {
        let u0 = xa_air_u8t_uop(nth(0, as_), usw_m);
        let u1 = xa_air_u8t_uop(nth(1, as_), usw_m);
        if ((!u0.is_none()) && (!u1.is_none())) {
            let nw = al_wrap((xa_air_ra_max2(tail(u0), tail(u1)) + (if ((op == "l.add") || (op == "l.sub")) { 1 } else { 0 })));
            if (nw <= 58) {
                cons(vec![sym("bin"), op, head(u0), head(u1)], nw)
            } else {
                None
            }
        } else {
            None
        }
    } else if ((op == "l.select") && (n == 3)) {
        let u1 = xa_air_u8t_uop(nth(1, as_), usw_m);
        let u2 = xa_air_u8t_uop(nth(2, as_), usw_m);
        if ((!u1.is_none()) && (!u2.is_none())) {
            cons(vec![sym("sel"), nth(0, as_), head(u1), head(u2)], xa_air_ra_max2(tail(u1), tail(u2)))
        } else {
            None
        }
    } else {
        None
    }
}

/// Forward RPO scan of `i8` narrow-load bit-widths (`sw-m`) and pure untaggable fixnum trees (`ut-m`/`usw-m`), tracking key lists in scan order.
// local
fn xa_air_u8t_scan_iv(iv: Val, i: Val, n: Val, vt: Val, sw_m: Val, ut_m: Val, usw_m: Val, sar_m: Val, uks: Val, sks: Val) -> Val {
    if (i >= n) {
        vec![sw_m, ut_m, usw_m, sar_m, uks, sks]
    } else {
        let ins = al_vec_ref(iv, i);
        let op = xa_air_inst_op(ins).to_string();
        let as_ = xa_air_inst_args(ins);
        let ds = xa_air_inst_dsts(ins);
        if (!(pairp(ds) && tail(ds).is_none() && (xa_air_v_param_type(head(ds)).to_string() == "i64"))) {
            xa_air_u8t_scan_iv(iv, al_wrap((i + 1)), n, vt, sw_m, ut_m, usw_m, sar_m, uks, sks)
        } else {
            let d = xa_air_v_dst_name(head(ds));
            let w = (if ((op == "l.zext") &&
                pairp(tail(as_)) &&
                ((xa_air_v_op_type(nth(1, as_), vt)).to_string() == "i8")) { 9 } else { (if ((op == "l.sext") &&
                pairp(tail(as_)) &&
                ((xa_air_v_op_type(nth(1, as_), vt)).to_string() == "i8")) { 8 } else { (if (((op == "l.add") || (op == "l.sub")) && (xa_list_len(as_) == 2)) { xa_air_ra_min2(
                64,
                al_wrap((xa_air_ra_max2(xa_air_u8t_rsw(nth(0, as_), sw_m), xa_air_u8t_rsw(nth(1, as_), sw_m)) + 1))
            ) } else { (if ((op == "l.mul") && (xa_list_len(as_) == 2)) { xa_air_ra_min2(64, al_wrap((xa_air_u8t_rsw(nth(0, as_), sw_m) + xa_air_u8t_rsw(nth(1, as_), sw_m)))) } else { (if ((op == "l.sar") &&
                (xa_list_len(as_) == 2) &&
                al_eq(xa_air_v_op_tag(nth(1, as_)), sym("imm-i")) &&
                al_truthy(&(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(1, as_))))) &&
                (xa_air_v_op_arg1(nth(1, as_)) >= 1) &&
                (xa_air_v_op_arg1(nth(1, as_)) <= 63)) { xa_air_ra_max2(1, al_wrap((xa_air_u8t_rsw(nth(0, as_), sw_m) - xa_air_v_op_arg1(nth(1, as_))))) } else { 64 }) }) }) }) });
            let sw1 = (if (w < 64) { map_put(sw_m, d, w) } else { sw_m });
            let plain_p = (xa_air_inst_facts(ins).is_none() && xa_air_inst_attrs(ins).is_none());
            let sar_hit = if al_truthy(&(plain_p)) {
                if (op == "l.sar") {
                    if (xa_list_len(as_) == 2) {
                        if al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) {
                            if al_eq(xa_air_v_op_tag(nth(1, as_)), sym("imm-i")) {
                                if al_truthy(&(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(1, as_))))) {
                                    (
                                        (xa_air_v_op_arg1(nth(1, as_)) >= 1) &&
                                        ((xa_air_v_op_arg1(nth(1, as_)) <= 57) && usw_m.contains_key(xa_air_v_op_arg1(nth(0, as_))))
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
            };
            let sar1 = if al_truthy(&(sar_hit)) {
                map_put(sar_m, d, cons(xa_air_v_op_arg1(nth(0, as_)), xa_air_v_op_arg1(nth(1, as_))))
            } else {
                sar_m
            };
            let sks1 = (if al_truthy(&(sar_hit)) { cons(d, sks) } else { sks });
            let mu = (if al_truthy(&(plain_p)) { xa_air_u8t_match(op, as_, sw1, usw_m, sar1) } else { None });
            xa_air_u8t_scan_iv(iv, al_wrap((i + 1)), n, vt, sw1, (if mu.is_none() { ut_m } else { map_put(ut_m, d, head(mu)) }), (if mu.is_none() { usw_m } else { map_put(usw_m, d, tail(mu)) }), sar1, (if mu.is_none() { uks } else { cons(d, uks) }), sks1)
        }
    }
}

/// Run `xa-air-u8t-scan-iv` across blocks in RPO order.
// local
fn xa_air_u8t_scan_rpo(rpo: Val, blks: Val, vt: Val, st: Val) -> Val {
    if rpo.is_none() {
        st
    } else {
        let iv = xa_air_blk_insts(al_vec_ref(blks, head(rpo)));
        xa_air_u8t_scan_rpo(tail(rpo), blks, vt, xa_air_u8t_scan_iv(iv, 0, iv.len(), vt, nth(0, st), nth(1, st), nth(2, st), nth(3, st), nth(4, st), nth(5, st)))
    }
}

/// Mark escaping tagged uses in `esc-m` for operand list `ops`.
// local
fn xa_air_u8t_esc_ops(ops: Val, ut_m: Val, sar_m: Val, esc_m: Val) -> Val {
    if ops.is_none() {
        esc_m
    } else {
        let o = head(ops);
        let tg = xa_air_v_op_tag(o);
        if al_eq(tg, sym("var")) {
            let v = xa_air_v_op_arg1(o);
            xa_air_u8t_esc_ops(tail(ops), ut_m, sar_m, (if (ut_m.contains_key(v) || sar_m.contains_key(v)) { map_put(esc_m, v, true) } else { esc_m }))
        } else if al_eq(tg, sym("blk-ref")) {
            xa_air_u8t_esc_ops(xa_append_fast(xa_air_v_op_arg2(o), tail(ops)), ut_m, sar_m, esc_m)
        } else if al_eq(tg, sym("sw-arm")) {
            xa_air_u8t_esc_ops(cons(xa_air_v_op_arg2(o), tail(ops)), ut_m, sar_m, esc_m)
        } else {
            xa_air_u8t_esc_ops(tail(ops), ut_m, sar_m, esc_m)
        }
    }
}

/// Collect escaping tagged uses (`esc-m`), untagged-consumed keys (`uu-m`), and sink count (`sc`) across all blocks.
// local
fn xa_air_u8t_esc(blks: Val, b: Val, nb: Val, ut_m: Val, usw_m: Val, sar_m: Val, esc_m: Val, uu_m: Val, sc: Val) -> Val {
    if (b >= nb) {
        vec![esc_m, uu_m, sc]
    } else {
        let blk = al_vec_ref(blks, b);
        let iv = xa_air_blk_insts(blk);
        let tm = xa_air_blk_term(blk);
        let r = xa_air_u8t_esc_iv(iv, 0, iv.len(), ut_m, usw_m, sar_m, esc_m, uu_m, sc);
        let e1 = if tm.is_none() {
            nth(0, r)
        } else {
            xa_air_u8t_esc_ops(xa_air_term_args(tm), ut_m, sar_m, nth(0, r))
        };
        xa_air_u8t_esc(blks, al_wrap((b + 1)), nb, ut_m, usw_m, sar_m, e1, nth(1, r), nth(2, r))
    }
}

/// Per-block escape/use scan for `xa-air-u8t-esc`.
// local
fn xa_air_u8t_esc_iv(iv: Val, i: Val, n: Val, ut_m: Val, usw_m: Val, sar_m: Val, esc_m: Val, uu_m: Val, sc: Val) -> Val {
    if (i >= n) {
        vec![esc_m, uu_m, sc]
    } else {
        let ins = al_vec_ref(iv, i);
        let op = xa_air_inst_op(ins).to_string();
        let as_ = xa_air_inst_args(ins);
        let ds = xa_air_inst_dsts(ins);
        let d = (if (pairp(ds) && tail(ds).is_none()) { xa_air_v_dst_name(head(ds)) } else { None });
        if ((!d.is_none()) && ut_m.contains_key(d)) {
            let u = ut_m.get(d);
            let tg = head(u);
            let e0 = if al_eq(tg, sym("sel")) {
                xa_air_u8t_esc_ops(vec![nth(1, u)], ut_m, sar_m, esc_m)
            } else {
                esc_m
            };
            let rv = (if (al_eq(tg, sym("leaf")) || al_eq(tg, sym("shl-r")) || al_eq(tg, sym("mul-r"))) { nth(1, u) } else { (if al_eq(tg, sym("mul-ur")) { nth(2, u) } else { None }) });
            let e1 = if ((!rv.is_none()) && (ut_m.contains_key(rv) || sar_m.contains_key(rv))) {
                map_put(e0, rv, true)
            } else {
                e0
            };
            let u1 = (if (al_eq(tg, sym("shl-u")) ||
                al_eq(tg, sym("mul-u")) ||
                al_eq(tg, sym("mul-ur")) ||
                al_eq(tg, sym("sar-u"))) { map_put(uu_m, nth(1, u), true) } else { (if (al_eq(tg, sym("bin")) || al_eq(tg, sym("sel"))) { {
                let a = nth(2, u);
                let b = nth(3, u);
                let ua = (if al_eq(head(a), sym("uvar")) { map_put(uu_m, nth(1, a), true) } else { uu_m });
                if al_eq(head(b), sym("uvar")) {
                    map_put(ua, nth(1, b), true)
                } else {
                    ua
                }
            } } else { uu_m }) });
            xa_air_u8t_esc_iv(iv, al_wrap((i + 1)), n, ut_m, usw_m, sar_m, e1, u1, (if al_eq(tg, sym("sar-u")) { al_wrap((sc + 1)) } else { sc }))
        } else if ((op == "l.sar") &&
            (xa_list_len(as_) == 2) &&
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) &&
            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("imm-i")) &&
            al_truthy(&(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(1, as_))))) &&
            usw_m.contains_key(xa_air_v_op_arg1(nth(0, as_)))) {
            let k = xa_air_v_op_arg1(nth(1, as_));
            let vn = xa_air_v_op_arg1(nth(0, as_));
            if ((k >= 3) && (k <= 60) && xa_air_inst_facts(ins).is_none() && xa_air_inst_attrs(ins).is_none()) {
                xa_air_u8t_esc_iv(iv, al_wrap((i + 1)), n, ut_m, usw_m, sar_m, esc_m, map_put(uu_m, vn, true), al_wrap((sc + 1)))
            } else if ((!d.is_none()) && sar_m.contains_key(d) && (k < 3)) {
                xa_air_u8t_esc_iv(iv, al_wrap((i + 1)), n, ut_m, usw_m, sar_m, esc_m, uu_m, sc)
            } else {
                xa_air_u8t_esc_iv(iv, al_wrap((i + 1)), n, ut_m, usw_m, sar_m, xa_air_u8t_esc_ops(as_, ut_m, sar_m, esc_m), uu_m, sc)
            }
        } else if (al_truthy(&(xa_air_s3_cmp_op_p(op))) &&
            (xa_list_len(as_) == 2) &&
            (!d.is_none()) &&
            xa_air_inst_facts(ins).is_none() &&
            al_truthy(&(xa_air_u8t_cmp_attrs_ok_p(xa_air_inst_attrs(ins)))) &&
            (!((xa_air_u8t_uop(nth(0, as_), usw_m)).is_none())) &&
            (!((xa_air_u8t_uop(nth(1, as_), usw_m)).is_none()))) {
            let u0 = head(xa_air_u8t_uop(nth(0, as_), usw_m));
            let u1 = head(xa_air_u8t_uop(nth(1, as_), usw_m));
            let ua = (if al_eq(head(u0), sym("uvar")) { map_put(uu_m, nth(1, u0), true) } else { uu_m });
            let ub = (if al_eq(head(u1), sym("uvar")) { map_put(ua, nth(1, u1), true) } else { ua });
            xa_air_u8t_esc_iv(iv, al_wrap((i + 1)), n, ut_m, usw_m, sar_m, esc_m, ub, al_wrap((sc + 1)))
        } else {
            xa_air_u8t_esc_iv(iv, al_wrap((i + 1)), n, ut_m, usw_m, sar_m, xa_air_u8t_esc_ops(as_, ut_m, sar_m, esc_m), uu_m, sc)
        }
    }
}

/// Find next free `_u8u_<k>` name starting at `k`, returning `(name . next-k)` in amortized O(1).
// local
fn xa_air_u8t_fresh(k: Val, vt: Val, taken: Val) -> Val {
    let nm = concat("_u8u_", k.to_string());
    if (vt.contains_key(nm) || taken.contains_key(nm)) {
        xa_air_u8t_fresh(al_wrap((k + 1)), vt, taken)
    } else {
        cons(nm, al_wrap((k + 1)))
    }
}

/// Allocate untagged SSA names (`'leaf x -> x`) while pruning escaped single-op `shl-r`/`mul-r` nodes with zero untagged uses.
// local
fn xa_air_u8t_prep(ks: Val, ut_m: Val, usw_m: Val, esc_m: Val, uu_m: Val, vt: Val, taken: Val, unm: Val, dl: Val, nxt: Val) -> Val {
    if ks.is_none() {
        vec![ut_m, usw_m, unm, dl]
    } else {
        let v = head(ks);
        let u = ut_m.get(v);
        let tg = head(u);
        if (esc_m.contains_key(v) &&
            (!uu_m.contains_key(v)) &&
            (al_eq(tg, sym("shl-r")) || al_eq(tg, sym("mul-r")))) {
            xa_air_u8t_prep(tail(ks), map_del(ut_m, v), map_del(usw_m, v), esc_m, uu_m, vt, taken, unm, dl, nxt)
        } else if al_eq(tg, sym("leaf")) {
            xa_air_u8t_prep(tail(ks), ut_m, usw_m, esc_m, uu_m, vt, taken, map_put(unm, v, nth(1, u)), (if esc_m.contains_key(v) { dl } else { al_wrap((dl + 1)) }), nxt)
        } else {
            let fr = xa_air_u8t_fresh(nxt, vt, taken);
            xa_air_u8t_prep(tail(ks), ut_m, usw_m, esc_m, uu_m, vt, map_put(taken, head(fr), true), map_put(unm, v, head(fr)), dl, tail(fr))
        }
    }
}

/// Rewrite instructions of one block using untagged `unm` for `u8-vec-ref` fixnum trees.
// local
fn xa_air_u8t_rw_iv(iv: Val, i: Val, n: Val, ut_m: Val, usw_m: Val, esc_m: Val, unm: Val, sub_m: Val, acc: Val, chg: Val) -> Val {
    if (i >= n) {
        vec![(if al_truthy(&(chg)) { xa_air_list_to_vec(reverse(acc)) } else { iv }), sub_m, chg]
    } else {
        let ins = al_vec_ref(iv, i);
        let op = xa_air_inst_op(ins).to_string();
        let as_ = xa_air_inst_args(ins);
        let ds = xa_air_inst_dsts(ins);
        let d = (if (pairp(ds) && tail(ds).is_none()) { xa_air_v_dst_name(head(ds)) } else { None });
        if ((!d.is_none()) && ut_m.contains_key(d)) {
            let u = ut_m.get(d);
            let tg = head(u);
            if al_eq(tg, sym("leaf")) {
                xa_air_u8t_rw_iv(iv, al_wrap((i + 1)), n, ut_m, usw_m, esc_m, unm, sub_m, (if esc_m.contains_key(d) { cons(ins, acc) } else { acc }), (if al_truthy(&(chg)) { chg } else { (!esc_m.contains_key(d)) }))
            } else {
                let nm = unm.get(d);
                let src = xa_air_inst_src(ins);
                let t2 = if (al_eq(tg, sym("bin")) || al_eq(tg, sym("sel"))) {
                    if al_eq(head(nth(2, u)), sym("uvar")) {
                        vec![sym("var"), unm.get(nth(1, nth(2, u)))]
                    } else {
                        nth(2, u)
                    }
                } else {
                    None
                };
                let t3 = if (al_eq(tg, sym("bin")) || al_eq(tg, sym("sel"))) {
                    if al_eq(head(nth(3, u)), sym("uvar")) {
                        vec![sym("var"), unm.get(nth(1, nth(3, u)))]
                    } else {
                        nth(3, u)
                    }
                } else {
                    None
                };
                let ui = (if al_eq(tg, sym("shl-r")) { xa_air_mk_inst(
                    vec![vec![nm, "i64"]],
                    "l.shl",
                    vec![vec![sym("var"), nth(1, u)], vec![sym("imm-i"), nth(2, u)]],
                    None,
                    src,
                    None
                ) } else { (if al_eq(tg, sym("shl-u")) { xa_air_mk_inst(
                    vec![vec![nm, "i64"]],
                    "l.shl",
                    vec![vec![sym("var"), unm.get(nth(1, u))], vec![sym("imm-i"), nth(2, u)]],
                    None,
                    src,
                    None
                ) } else { (if al_eq(tg, sym("mul-r")) { xa_air_mk_inst(
                    vec![vec![nm, "i64"]],
                    "l.mul",
                    vec![vec![sym("var"), nth(1, u)], vec![sym("imm-i"), nth(2, u)]],
                    None,
                    src,
                    None
                ) } else { (if al_eq(tg, sym("mul-u")) { xa_air_mk_inst(
                    vec![vec![nm, "i64"]],
                    "l.mul",
                    vec![vec![sym("var"), unm.get(nth(1, u))], vec![sym("imm-i"), nth(2, u)]],
                    None,
                    src,
                    None
                ) } else { (if al_eq(tg, sym("mul-ur")) { xa_air_mk_inst(
                    vec![vec![nm, "i64"]],
                    "l.mul",
                    vec![vec![sym("var"), unm.get(nth(1, u))], vec![sym("var"), nth(2, u)]],
                    None,
                    src,
                    None
                ) } else { (if al_eq(tg, sym("sar-u")) { xa_air_mk_inst(
                    vec![vec![nm, "i64"]],
                    "l.sar",
                    vec![vec![sym("var"), unm.get(nth(1, u))], vec![sym("imm-i"), nth(2, u)]],
                    None,
                    src,
                    None
                ) } else { (if al_eq(tg, sym("bin")) { xa_air_mk_inst(vec![vec![nm, "i64"]], nth(1, u), vec![t2, t3], None, src, None) } else { xa_air_mk_inst(vec![vec![nm, "i64"]], "l.select", vec![nth(1, u), t2, t3], None, src, None) }) }) }) }) }) }) });
                let a1 = if esc_m.contains_key(d) {
                    cons(
                        xa_air_mk_inst(ds, "l.shl", vec![vec![sym("var"), nm], vec![sym("imm-i"), 3]], None, src, None),
                        cons(ui, acc)
                    )
                } else {
                    cons(ui, acc)
                };
                xa_air_u8t_rw_iv(iv, al_wrap((i + 1)), n, ut_m, usw_m, esc_m, unm, sub_m, a1, true)
            }
        } else if ((op == "l.sar") &&
            (!d.is_none()) &&
            xa_air_inst_facts(ins).is_none() &&
            xa_air_inst_attrs(ins).is_none() &&
            (xa_list_len(as_) == 2) &&
            al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) &&
            al_eq(xa_air_v_op_tag(nth(1, as_)), sym("imm-i")) &&
            al_truthy(&(xa_air_s3_fixnum_p(xa_air_v_op_arg1(nth(1, as_))))) &&
            ut_m.contains_key(xa_air_v_op_arg1(nth(0, as_))) &&
            (xa_air_v_op_arg1(nth(1, as_)) >= 3) &&
            (xa_air_v_op_arg1(nth(1, as_)) <= 60)) {
            let uv = unm.get(xa_air_v_op_arg1(nth(0, as_)));
            let k = xa_air_v_op_arg1(nth(1, as_));
            if (k == 3) {
                xa_air_u8t_rw_iv(iv, al_wrap((i + 1)), n, ut_m, usw_m, esc_m, unm, map_put(sub_m, d, vec![sym("var"), uv]), acc, true)
            } else {
                xa_air_u8t_rw_iv(iv, al_wrap((i + 1)), n, ut_m, usw_m, esc_m, unm, sub_m, cons(
                    xa_air_mk_inst(
                        ds,
                        "l.sar",
                        vec![vec![sym("var"), uv], vec![sym("imm-i"), al_wrap((k - 3))]],
                        None,
                        xa_air_inst_src(ins),
                        None
                    ),
                    acc
                ), true)
            }
        } else if (al_truthy(&(xa_air_s3_cmp_op_p(op))) &&
            (!d.is_none()) &&
            xa_air_inst_facts(ins).is_none() &&
            al_truthy(&(xa_air_u8t_cmp_attrs_ok_p(xa_air_inst_attrs(ins)))) &&
            (xa_list_len(as_) == 2)) {
            let u0 = xa_air_u8t_uop(nth(0, as_), usw_m);
            let u1 = xa_air_u8t_uop(nth(1, as_), usw_m);
            if ((!u0.is_none()) &&
                (!u1.is_none()) &&
                (al_eq(head(head(u0)), sym("uvar")) || al_eq(head(head(u1)), sym("uvar")))) {
                let r0 = if al_eq(head(head(u0)), sym("uvar")) {
                    vec![sym("var"), unm.get(nth(1, head(u0)))]
                } else {
                    head(u0)
                };
                let r1 = if al_eq(head(head(u1)), sym("uvar")) {
                    vec![sym("var"), unm.get(nth(1, head(u1)))]
                } else {
                    head(u1)
                };
                xa_air_u8t_rw_iv(iv, al_wrap((i + 1)), n, ut_m, usw_m, esc_m, unm, sub_m, cons(xa_air_mk_inst(ds, op, vec![r0, r1], None, xa_air_inst_src(ins), None), acc), true)
            } else {
                xa_air_u8t_rw_iv(iv, al_wrap((i + 1)), n, ut_m, usw_m, esc_m, unm, sub_m, cons(ins, acc), chg)
            }
        } else {
            xa_air_u8t_rw_iv(iv, al_wrap((i + 1)), n, ut_m, usw_m, esc_m, unm, sub_m, cons(ins, acc), chg)
        }
    }
}

/// Rewrite all blocks for `xa-air-opt-u8-tree-unbox-fn`.
// local
fn xa_air_u8t_rw_blks(blks: Val, b: Val, nb: Val, ut_m: Val, usw_m: Val, esc_m: Val, unm: Val, sub_m: Val, acc: Val, chg: Val) -> Val {
    if (b >= nb) {
        vec![xa_air_list_to_vec(reverse(acc)), sub_m, chg]
    } else {
        let blk = al_vec_ref(blks, b);
        let iv = xa_air_blk_insts(blk);
        let r = xa_air_u8t_rw_iv(iv, 0, iv.len(), ut_m, usw_m, esc_m, unm, sub_m, None, None);
        let nbk = if al_truthy(&(nth(2, r))) {
            xa_air_mk_blk(
                b,
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                nth(0, r),
                xa_air_blk_term(blk),
                xa_air_blk_attrs(blk)
            )
        } else {
            blk
        };
        xa_air_u8t_rw_blks(blks, al_wrap((b + 1)), nb, ut_m, usw_m, esc_m, unm, nth(1, r), cons(nbk, acc), (if al_truthy(&(chg)) { chg } else { nth(2, r) }))
    }
}

/// Propagate escaping intermediate `sar < 3` uses back to their source in `esc-m`.
// local
fn xa_air_u8t_sar_esc(ks: Val, sar_m: Val, esc_m: Val) -> Val {
    if ks.is_none() {
        esc_m
    } else {
        let se = sar_m.get(head(ks));
        xa_air_u8t_sar_esc(tail(ks), sar_m, if (esc_m.contains_key(head(ks)) && (tail(se) < 3)) {
            map_put(esc_m, head(se), true)
        } else {
            esc_m
        })
    }
}

/// Pure-segment predicate for intra-block `i8` `l.loadx` live-range shrinking.
// local
fn xa_air_u8t_pure_p(ins: Val) -> Val {
    if xa_air_inst_attrs(ins).is_none() {
        if xa_air_inst_facts(ins).is_none() {
            xa_set_has(
                xa_air_inst_op(ins).to_string(),
                " l.loadx l.zext l.sext l.trunc l.add l.sub l.mul l.and l.or l.xor l.shl l.shr l.sar l.neg l.not l.select l.eq l.ne l.lt l.le l.gt l.ge l.ult l.ule l.ugt l.uge "
            )
        } else {
            None
        }
    } else {
        None
    }
}

/// Sink plain `(l.loadx (type i8) ...)` (+ single-use `(l.zext (type i64) ...)`) before first use in wide pure segments (`>= 6` `i8` loads).
// local
fn xa_air_u8t_sink_iv(iv: Val, i: Val, n: Val, uses_m: Val, acc: Val, chg: Val) -> Val {
    if (i >= n) {
        cons((if al_truthy(&(chg)) { xa_air_list_to_vec(reverse(acc)) } else { iv }), chg)
    } else {
        let hi = xa_air_u8t_seg_end(iv, i, n, 0);
        if (head(hi) == i) {
            xa_air_u8t_sink_iv(iv, al_wrap((i + 1)), n, uses_m, cons(al_vec_ref(iv, i), acc), chg)
        } else if (tail(hi) < 6) {
            xa_air_u8t_sink_iv(iv, head(hi), n, uses_m, xa_air_u8t_emit_seg(iv, i, head(hi), HashMap::new(), HashMap::new(), acc), chg)
        } else {
            let fm = xa_air_u8t_fpos(iv, i, head(hi), HashMap::new());
            let pl = xa_air_u8t_plan(iv, i, head(hi), fm, uses_m, HashMap::new(), HashMap::new(), None);
            xa_air_u8t_sink_iv(iv, head(hi), n, uses_m, xa_air_u8t_emit_seg(iv, i, head(hi), (if al_truthy(&(nth(2, pl))) { nth(0, pl) } else { HashMap::new() }), (if al_truthy(&(nth(2, pl))) { nth(1, pl) } else { HashMap::new() }), acc), (if al_truthy(&(chg)) { chg } else { nth(2, pl) }))
        }
    }
}

/// Scan contiguous pure segment starting at `j`, returning `(end-idx . i8-loadx-count)`.
// local
fn xa_air_u8t_seg_end(iv: Val, j: Val, n: Val, lc: Val) -> Val {
    if ((j >= n) || (!(al_truthy(&(xa_air_u8t_pure_p(al_vec_ref(iv, j))))))) {
        cons(j, lc)
    } else {
        let ins = al_vec_ref(iv, j);
        let as_ = xa_air_inst_args(ins);
        let is_i8 = (
            (xa_air_inst_op(ins).to_string() == "l.loadx") &&
            (pairp(as_) && (xa_air_v_op_arg1(head(as_)).to_string() == "i8"))
        );
        xa_air_u8t_seg_end(iv, al_wrap((j + 1)), n, (if al_truthy(&(is_i8)) { al_wrap((lc + 1)) } else { lc }))
    }
}

/// Record first-use index in `iv[i..hi)` for every variable operand.
// local
fn xa_air_u8t_fpos(iv: Val, i: Val, hi: Val, fm: Val) -> Val {
    if (i >= hi) {
        fm
    } else {
        xa_air_u8t_fpos(iv, al_wrap((i + 1)), hi, xa_air_u8t_fpos_ops(xa_air_inst_args(al_vec_ref(iv, i)), i, fm))
    }
}

/// Helper for `xa-air-u8t-fpos`.
// local
fn xa_air_u8t_fpos_ops(ops: Val, pos: Val, fm: Val) -> Val {
    if ops.is_none() {
        fm
    } else {
        let o = head(ops);
        xa_air_u8t_fpos_ops(tail(ops), pos, if (al_eq(xa_air_v_op_tag(o), sym("var")) && (!fm.contains_key(xa_air_v_op_arg1(o)))) {
            map_put(fm, xa_air_v_op_arg1(o), pos)
        } else {
            fm
        })
    }
}

/// Plan forward sinking of plain `i8` `l.loadx` (+ single-use `l.zext i64`) units inside `iv[k..hi)`.
// local
fn xa_air_u8t_plan(iv: Val, k: Val, hi: Val, fm: Val, uses_m: Val, dm: Val, im: Val, chg: Val) -> Val {
    if (k >= hi) {
        vec![dm, im, chg]
    } else {
        let ins = al_vec_ref(iv, k);
        let as_ = xa_air_inst_args(ins);
        let ds = xa_air_inst_dsts(ins);
        let ok = (
            (xa_air_inst_op(ins).to_string() == "l.loadx") &&
            (
                pairp(ds) &&
                (tail(ds).is_none() && (pairp(as_) && (xa_air_v_op_arg1(head(as_)).to_string() == "i8")))
            )
        );
        if (!al_truthy(&(ok))) {
            xa_air_u8t_plan(iv, al_wrap((k + 1)), hi, fm, uses_m, dm, im, chg)
        } else {
            let b = xa_air_v_dst_name(head(ds));
            let nx = (if (al_wrap((k + 1)) < hi) { al_vec_ref(iv, al_wrap((k + 1))) } else { None });
            let pp = (
                (!nx.is_none()) &&
                (
                    (uses_m.get(b) == 1) &&
                    (
                        (xa_air_inst_op(nx).to_string() == "l.zext") &&
                        (
                            pairp(xa_air_inst_dsts(nx)) &&
                            (
                                tail(xa_air_inst_dsts(nx)).is_none() &&
                                (
                                    (xa_air_v_param_type(head(xa_air_inst_dsts(nx))).to_string() == "i64") &&
                                    (
                                        (xa_list_len(xa_air_inst_args(nx)) == 2) &&
                                        (
                                            al_eq(xa_air_v_op_tag(nth(1, xa_air_inst_args(nx))), sym("var")) &&
                                            (xa_air_v_op_arg1(nth(1, xa_air_inst_args(nx))) == b)
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            );
            let v = (if al_truthy(&(pp)) { xa_air_v_dst_name(head(xa_air_inst_dsts(nx))) } else { b });
            let ek = (if al_truthy(&(pp)) { al_wrap((k + 2)) } else { al_wrap((k + 1)) });
            let pos = fm.get(v);
            if ((!pos.is_none()) && (pos > ek)) {
                xa_air_u8t_plan(iv, ek, hi, fm, uses_m, if al_truthy(&(pp)) {
                    map_put(map_put(dm, k, true), al_wrap((k + 1)), true)
                } else {
                    map_put(dm, k, true)
                }, map_put(im, pos, cons((if al_truthy(&(pp)) { vec![ins, nx] } else { vec![ins] }), im.get(pos))), true)
            } else {
                xa_air_u8t_plan(iv, ek, hi, fm, uses_m, dm, im, chg)
            }
        }
    }
}

/// Materialize pure segment `iv[k..hi)` inserting sunk units before their first uses.
// local
fn xa_air_u8t_emit_seg(iv: Val, k: Val, hi: Val, dm: Val, im: Val, acc: Val) -> Val {
    if (k >= hi) {
        acc
    } else {
        let a1 = (if im.contains_key(k) { xa_air_u8t_push_u(reverse(im.get(k)), acc) } else { acc });
        let a2 = (if dm.contains_key(k) { a1 } else { cons(al_vec_ref(iv, k), a1) });
        xa_air_u8t_emit_seg(iv, al_wrap((k + 1)), hi, dm, im, a2)
    }
}

/// Push sunk load units onto reversed instruction accumulator `acc`.
// local
fn xa_air_u8t_push_u(us: Val, acc: Val) -> Val {
    if us.is_none() {
        acc
    } else {
        let u = head(us);
        xa_air_u8t_push_u(tail(us), (if pairp(tail(u)) { cons(nth(1, u), cons(nth(0, u), acc)) } else { cons(nth(0, u), acc) }))
    }
}

/// Apply `xa-air-u8t-sink-iv` across blocks `b..nb-1`.
// local
fn xa_air_u8t_sink_blks(blks: Val, b: Val, nb: Val, uses_m: Val, acc: Val, chg: Val) -> Val {
    if (b >= nb) {
        cons((if al_truthy(&(chg)) { xa_air_list_to_vec(reverse(acc)) } else { blks }), chg)
    } else {
        let blk = al_vec_ref(blks, b);
        let iv = xa_air_blk_insts(blk);
        let r = if (iv.len() >= 8) {
            xa_air_u8t_sink_iv(iv, 0, iv.len(), uses_m, None, None)
        } else {
            cons(iv, None)
        };
        let nbk = if al_truthy(&(tail(r))) {
            xa_air_mk_blk(
                b,
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                head(r),
                xa_air_blk_term(blk),
                xa_air_blk_attrs(blk)
            )
        } else {
            blk
        };
        xa_air_u8t_sink_blks(blks, al_wrap((b + 1)), nb, uses_m, cons(nbk, acc), (if al_truthy(&(chg)) { chg } else { tail(r) }))
    }
}

/// `-O2` AIR-L pass eliminating dual untagged+tagged spills on wide `u8-vec-ref` (`i8`) pure fixnum arithmetic trees.
pub fn xa_air_opt_u8_tree_unbox_fn(fn_: Val) -> Val {
    if (!al_truthy(&(xa_air_opt_loop_enabled_p(fn_)))) {
        fn_
    } else {
        let blks = xa_air_fn_blocks(fn_);
        let nb = blks.len();
        let vt = xa_air_fn_valtbl(fn_);
        let fl = xa_air_u8t_cand(blks, 0, nb, vt, 0);
        if (fl == 0) {
            fn_
        } else {
            let f1 = if (!((fl & 3) == 3)) {
                fn_
            } else {
                {
                    let pri = if (nb <= 1) {
                        vec![HashMap::new(), vec![0], map_put(HashMap::new(), 0, 0)]
                    } else {
                        xa_air_opt_blks_pri(blks, xa_air_fn_blkidx(fn_))
                    };
                    let sc = xa_air_u8t_scan_rpo(nth(1, pri), blks, vt, vec![HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), None, None]);
                    let ut0 = nth(1, sc);
                    let usw0 = nth(2, sc);
                    let sarm = nth(3, sc);
                    let uks = reverse(nth(4, sc));
                    let sks = nth(5, sc);
                    if (ut0.len() < 2) {
                        fn_
                    } else {
                        let er = xa_air_u8t_esc(blks, 0, nb, ut0, usw0, sarm, HashMap::new(), HashMap::new(), 0);
                        let em = xa_air_u8t_sar_esc(sks, sarm, nth(0, er));
                        let pr = xa_air_u8t_prep(uks, ut0, usw0, em, nth(1, er), vt, HashMap::new(), HashMap::new(), 0, 0);
                        if ((nth(3, pr) == 0) && (nth(2, er) == 0)) {
                            fn_
                        } else {
                            let rr = xa_air_u8t_rw_blks(blks, 0, nb, nth(0, pr), nth(1, pr), em, nth(2, pr), HashMap::new(), None, None);
                            if (!(al_truthy(&(nth(2, rr))))) {
                                fn_
                            } else {
                                let b1 = nth(0, rr);
                                let sm = nth(1, rr);
                                let b2 = (if (sm.len() == 0) { b1 } else { xa_air_opt_apply_subst_blks(b1, 0, nb, sm, None) });
                                xa_air_opt_dce_fn(xa_air_opt_rebuild_fn(fn_, b2))
                            }
                        }
                    }
                }
            };
            let b1 = xa_air_fn_blocks(f1);
            let nb1 = b1.len();
            if ((fl & 4) == 0) {
                f1
            } else {
                let sr = xa_air_u8t_sink_blks(b1, 0, nb1, xa_air_opt_count_uses_blks(b1, 0, nb1, HashMap::new()), None, None);
                if (!al_truthy(&(tail(sr)))) {
                    f1
                } else {
                    xa_air_opt_rebuild_fn(f1, head(sr))
                }
            }
        }
    }
}

/// Intern load descriptor `ld = (base . off)` into `srcs` (cap 2), returning `(idx . srcs1)` or nil.
// local
fn xa_air_opt_lv_u8m_src(ld: Val, srcs: Val) -> Val {
    if (pairp(srcs) && (ld == nth(0, srcs))) {
        cons(0, srcs)
    } else if (pairp(srcs) && pairp(tail(srcs)) && (ld == nth(1, srcs))) {
        cons(1, srcs)
    } else if (xa_list_len(srcs) >= 2) {
        None
    } else {
        cons(xa_list_len(srcs), xa_append_fast(srcs, vec![ld]))
    }
}

/// Scan header parameters `hps` and latch arguments `las` in lockstep O(P), matching 1..5 `u8-vec` accumulators over 1..2 sources.
// local
fn xa_air_opt_lv_u8m_params(hps: Val, las: Val, k: Val, cnt: Val, lp: Val, iv: Val, fx: Val, srcs: Val, items: Val) -> Val {
    if (hps.is_none() || las.is_none()) {
        if ((cnt > 0) && pairp(srcs)) {
            vec![srcs, reverse(items)]
        } else {
            None
        }
    } else {
        let p = head(hps);
        let pn = nth(0, p);
        let pty = nth(1, p);
        let la = head(las);
        if ((k == iv[0]) || (la == vec![sym("var"), pn])) {
            xa_air_opt_lv_u8m_params(tail(hps), tail(las), al_wrap((k + 1)), cnt, lp, iv, fx, srcs, items)
        } else if (cnt >= 5) {
            None
        } else {
            let aval = (pty == "val");
            let w = (if (al_truthy(&(aval)) && (xa_air_opt_loop_def_op(la, fx) == "l.fix.word")) { head(xa_air_opt_loop_def_args(la, fx)) } else { (if (pty == "i64") { la } else { None }) });
            let wa = if ((!w.is_none()) && (xa_air_opt_loop_def_op(w, fx) == "l.add")) {
                xa_air_opt_loop_def_args(w, fx)
            } else {
                None
            };
            let eop = if ((!wa.is_none()) &&
                    (xa_list_len(wa) == 2) &&
                    ((!al_truthy(&(aval))) || al_truthy(&(xa_air_opt_loop_fix_param_p(pn, lp, fx))))) {
                (if al_truthy(&(xa_air_opt_loop_x_p(nth(0, wa), pn, aval, fx))) { nth(1, wa) } else { (if al_truthy(&(xa_air_opt_loop_x_p(nth(1, wa), pn, aval, fx))) { nth(0, wa) } else { None }) })
            } else {
                None
            };
            let sl = (if eop.is_none() { None } else { xa_air_opt_lv_u8_zext_off(eop, aval, lp, iv, fx) });
            let mp = if ((!eop.is_none()) && sl.is_none()) {
                {
                    let op = xa_air_opt_loop_def_op(eop, fx);
                    let as_ = xa_air_opt_loop_def_args(eop, fx);
                    let unw = if (al_truthy(&(aval)) &&
                            (op == "l.shl") &&
                            (xa_list_len(as_) == 2) &&
                            (xa_air_opt_loop_imm(nth(1, as_)) == 3)) {
                        nth(0, as_)
                    } else {
                        None
                    };
                    let mop = (if unw.is_none() { op } else { xa_air_opt_loop_def_op(unw, fx) });
                    let mas = (if unw.is_none() { as_ } else { xa_air_opt_loop_def_args(unw, fx) });
                    let tm = (if al_truthy(&(aval)) { unw.is_none() } else { None });
                    if (!((mop == "l.mul") && (xa_list_len(mas) == 2))) {
                        None
                    } else {
                        let a0 = xa_air_opt_lv_u8_zext_off(nth(0, mas), None, lp, iv, fx);
                        let b0 = (if a0.is_none() { None } else { xa_air_opt_lv_u8_zext_off(nth(1, mas), tm, lp, iv, fx) });
                        let a1 = if (al_truthy(&(tm)) && (a0.is_none() || b0.is_none())) {
                            xa_air_opt_lv_u8_zext_off(nth(0, mas), true, lp, iv, fx)
                        } else {
                            None
                        };
                        let b1 = (if a1.is_none() { None } else { xa_air_opt_lv_u8_zext_off(nth(1, mas), None, lp, iv, fx) });
                        if ((!a0.is_none()) && (!b0.is_none())) {
                            cons(a0, b0)
                        } else if ((!a1.is_none()) && (!b1.is_none())) {
                            cons(a1, b1)
                        } else {
                            None
                        }
                    }
                }
            } else {
                None
            };
            if (!sl.is_none()) {
                let r = xa_air_opt_lv_u8m_src(sl, srcs);
                if r.is_none() {
                    None
                } else {
                    xa_air_opt_lv_u8m_params(tail(hps), tail(las), al_wrap((k + 1)), al_wrap((cnt + 1)), lp, iv, fx, tail(r), cons(vec![(if (head(r) == 0) { sym("sum0") } else { sym("sum1") }), k, aval], items))
                }
            } else if (!mp.is_none()) {
                let r0 = xa_air_opt_lv_u8m_src(head(mp), srcs);
                let r1 = (if r0.is_none() { None } else { xa_air_opt_lv_u8m_src(tail(mp), tail(r0)) });
                if r1.is_none() {
                    None
                } else {
                    let kd = (if ((head(r0) == 0) && (head(r1) == 0)) { sym("p00") } else { (if ((head(r0) == 1) && (head(r1) == 1)) { sym("p11") } else { sym("p01") }) });
                    xa_air_opt_lv_u8m_params(tail(hps), tail(las), al_wrap((k + 1)), al_wrap((cnt + 1)), lp, iv, fx, tail(r1), cons(vec![kd, k, aval], items))
                }
            } else {
                None
            }
        }
    }
}

/// Allocate `(vec i32 4)` param names for active bits `0..4` of `mask` (`bit0=s0, bit1=s1, bit2=p00, bit3=p11, bit4=p01`).
// local
fn xa_air_opt_lv_u8m_eps(mask: Val, bit: Val, vty: Val, pfx: Val, fx: Val, taken: Val, sm: Val, eps: Val) -> Val {
    if (bit >= 5) {
        vec![sm, reverse(eps), taken]
    } else if ((mask & al_wrap((1 << (bit & 63)))) == 0) {
        xa_air_opt_lv_u8m_eps(mask, al_wrap((bit + 1)), vty, pfx, fx, taken, sm, eps)
    } else {
        let vn = xa_air_opt_licm_fresh(concat(pfx, bit.to_string()), "_", 0, fx[2], taken);
        xa_air_opt_lv_u8m_eps(mask, al_wrap((bit + 1)), vty, pfx, fx, map_put(taken, vn, true), map_put(sm, bit, vn), cons(vec![vn, vty], eps))
    }
}

/// Emit active `v.sdot` updates (`bit = 0..4`) in `vbody`: returns `(new-vars . ms)`.
// local
fn xa_air_opt_lv_u8m_dots(mask: Val, bit: Val, sm: Val, xa: Val, xb: Val, v1: Val, vty: Val, ms: Val, fx: Val, acc: Val) -> Val {
    if (bit >= 5) {
        cons(reverse(acc), ms)
    } else if ((mask & al_wrap((1 << (bit & 63)))) == 0) {
        xa_air_opt_lv_u8m_dots(mask, al_wrap((bit + 1)), sm, xa, xb, v1, vty, ms, fx, acc)
    } else {
        let a = (if ((bit == 0) || (bit == 2) || (bit == 4)) { xa } else { xb });
        let b = (if ((bit == 0) || (bit == 1)) { v1 } else { (if (bit == 2) { xa } else { xb }) });
        let nd = xa_air_opt_loop_emit(ms, "lv_ud", vty, "v.sdot", vec![vec![sym("var"), sm.get(bit)], a, b], fx);
        xa_air_opt_lv_u8m_dots(mask, al_wrap((bit + 1)), sm, xa, xb, v1, vty, tail(nd), fx, cons(head(nd), acc))
    }
}

/// Horizontally reduce active `(vec i32 4)` exit params `0..4` into `rmap` (`bit -> i64`).
// local
fn xa_air_opt_lv_u8m_red(mask: Val, bit: Val, esm: Val, ms: Val, fx: Val, rm: Val) -> Val {
    if (bit >= 5) {
        cons(rm, ms)
    } else if ((mask & al_wrap((1 << (bit & 63)))) == 0) {
        xa_air_opt_lv_u8m_red(mask, al_wrap((bit + 1)), esm, ms, fx, rm)
    } else {
        let r = xa_air_opt_lv_red4_i32(vec![sym("var"), esm.get(bit)], "l.add", ms, fx);
        xa_air_opt_lv_u8m_red(mask, al_wrap((bit + 1)), esm, tail(r), fx, map_put(rm, bit, head(r)))
    }
}

/// Apply centered-byte (`x = x'+128`) bias correction and fold each user accumulator into `hvs`.
// local
fn xa_air_opt_lv_u8m_fold(items: Val, rm: Val, n128: Val, n16k: Val, hvs: Val, ms: Val, fx: Val) -> Val {
    if items.is_none() {
        cons(hvs, ms)
    } else {
        let it = head(items);
        let kd = nth(0, it);
        let aidx = nth(1, it);
        let aval = nth(2, it);
        let dr = (if (al_eq(kd, sym("sum0")) || al_eq(kd, sym("sum1"))) { xa_air_opt_loop_emit(
            ms,
            "lv_s",
            "i64",
            "l.add",
            vec![rm.get((if al_eq(kd, sym("sum0")) { 0 } else { 1 })), n128],
            fx
        ) } else { (if (al_eq(kd, sym("p00")) || al_eq(kd, sym("p11"))) { {
            let si = (if al_eq(kd, sym("p00")) { 0 } else { 1 });
            let pi = (if al_eq(kd, sym("p00")) { 2 } else { 3 });
            let b = xa_air_opt_loop_emit(ms, "lv_b", "i64", "l.shl", vec![rm.get(si), vec![sym("imm-i"), 8]], fx);
            let t1 = xa_air_opt_loop_emit(tail(b), "lv_t", "i64", "l.add", vec![rm.get(pi), head(b)], fx);
            xa_air_opt_loop_emit(tail(t1), "lv_p", "i64", "l.add", vec![head(t1), n16k], fx)
        } } else { {
            let ss = xa_air_opt_loop_emit(ms, "lv_ss", "i64", "l.add", vec![rm.get(0), rm.get(1)], fx);
            let b = xa_air_opt_loop_emit(tail(ss), "lv_b", "i64", "l.shl", vec![head(ss), vec![sym("imm-i"), 7]], fx);
            let t1 = xa_air_opt_loop_emit(tail(b), "lv_t", "i64", "l.add", vec![rm.get(4), head(b)], fx);
            xa_air_opt_loop_emit(tail(t1), "lv_p", "i64", "l.add", vec![head(t1), n16k], fx)
        } }) });
        let comb = xa_air_opt_lv_add_acc(head(dr), nth(aidx, hvs), aval, tail(dr), fx);
        xa_air_opt_lv_u8m_fold(tail(items), rm, n128, n16k, xa_air_opt_l_fmm_put(hvs, aidx, head(comb), 0, None), tail(comb), fx)
    }
}

/// Compute 5-bit vector-accumulator mask across matched reduction items.
// local
fn xa_air_opt_lv_u8m_mask(items: Val, m: Val) -> Val {
    if items.is_none() {
        m
    } else {
        let kd = nth(0, head(items));
        xa_air_opt_lv_u8m_mask(tail(items), (m | (if al_eq(kd, sym("sum0")) { 1 } else { (if al_eq(kd, sym("sum1")) { 2 } else { (if al_eq(kd, sym("p00")) { 5 } else { (if al_eq(kd, sym("p11")) { 10 } else { 19 }) }) }) })))
    }
}

/// Build strip-mined chunk header, 16-wide `v.sdot` body, and chunk exit blocks for multi-acc `u8-vec` reduction.
// local
fn xa_air_opt_lv_u8m_blocks(lp: Val, iv: Val, fx: Val, items: Val, mask: Val, ta: Val, tb: Val, same_off: Val, vb: Val, v1: Val, vz: Val, lim_v: Val, vch_nm: Val, vh_nm: Val, vb_nm: Val, ve_nm: Val, tk1: Val) -> Val {
    let pval = iv[2];
    let vbty = vec![sym("vec"), "i8", 16];
    let vty = vec![sym("vec"), "i32", 4];
    let hps = xa_air_blk_params(al_vec_ref(fx[0], lp[0]));
    let ep = xa_air_opt_lv_u8m_eps(mask, 0, vty, "lv_va", fx, tk1, HashMap::new(), None);
    let rc = xa_air_opt_loop_name_vals(hps, fx, HashMap::new(), nth(2, ep));
    let cps = xa_air_opt_loop_ren_params(hps, head(rc), None);
    let cvs = xa_air_sroa_param_vars(cps, None);
    let msc0 = xa_air_opt_loop_ms(tail(rc));
    let iv0 = if al_truthy(&(pval)) {
        xa_air_opt_loop_emit(msc0, "lv_c0", "i64", "l.val.bits", vec![nth(iv[0], cvs)], fx)
    } else {
        cons(nth(iv[0], cvs), msc0)
    };
    let rem = xa_air_opt_loop_emit(tail(iv0), "lv_rm", "i64", "l.sub", vec![lim_v, head(iv0)], fx);
    let msp = vec![sym("imm-i"), (if al_truthy(&(pval)) { 4194048 } else { 524256 })];
    let cc = xa_air_opt_loop_emit(tail(rem), "lv_cp", "b1", "l.gt", vec![head(rem), msp], fx);
    let sp = xa_air_opt_loop_emit(tail(cc), "lv_sp", "i64", "l.select", vec![head(cc), msp, head(rem)], fx);
    let cl = xa_air_opt_loop_emit(tail(sp), "lv_cl", "i64", "l.add", vec![head(iv0), head(sp)], fx);
    let ch_blk = xa_air_mk_blk(
        -1,
        vch_nm,
        cps,
        xa_air_list_to_vec(reverse(tail(cl)[0])),
        xa_air_opt_loop_jump(vec![sym("blk-ref"), vh_nm, append(cvs, xa_air_opt_h_mkbs(xa_list_len(nth(1, ep)), vz, None))]),
        vec!["loop-header"]
    );
    let vh = xa_air_opt_lv_mk_vhdr(lp, iv, fx, head(cl), nth(1, ep), vb_nm, ve_nm, tail(cl)[1]);
    let vh_blk = xa_air_mk_blk(
        -1,
        vh_nm,
        xa_air_blk_params(nth(0, vh)),
        xa_air_blk_insts(nth(0, vh)),
        xa_air_blk_term(nth(0, vh)),
        xa_air_blk_attrs(nth(0, vh))
    );
    let msb0 = xa_air_opt_loop_ms(nth(5, vh));
    let xv = nth(4, vh);
    let u = if al_truthy(&(pval)) {
        xa_air_opt_loop_emit(msb0, "lv_vu", "i64", "l.sar", vec![xv, vec![sym("imm-i"), 3]], fx)
    } else {
        cons(xv, msb0)
    };
    let oa = xa_air_opt_loop_emit(
        tail(u),
        "lv_oa",
        "i64",
        "l.add",
        vec![head(u), (if (nth(1, ta)).is_none() { vec![sym("imm-i"), 11] } else { nth(1, ta) })],
        fx
    );
    let la = xa_air_opt_loop_emit(
        tail(oa),
        "lv_la",
        vbty,
        "v.load",
        vec![vec![sym("imm-type"), vbty], nth(0, ta), head(oa)],
        fx
    );
    let xa = xa_air_opt_loop_emit(tail(la), "lv_xa", vbty, "v.xor", vec![head(la), vb], fx);
    let xb = if tb.is_none() {
        cons(None, tail(xa))
    } else {
        {
            let ob = if al_truthy(&(same_off)) {
                cons(head(oa), tail(xa))
            } else {
                xa_air_opt_loop_emit(
                    tail(xa),
                    "lv_ob",
                    "i64",
                    "l.add",
                    vec![head(u), (if (nth(1, tb)).is_none() { vec![sym("imm-i"), 11] } else { nth(1, tb) })],
                    fx
                )
            };
            let lb = xa_air_opt_loop_emit(
                tail(ob),
                "lv_lb",
                vbty,
                "v.load",
                vec![vec![sym("imm-type"), vbty], nth(0, tb), head(ob)],
                fx
            );
            xa_air_opt_loop_emit(tail(lb), "lv_xb", vbty, "v.xor", vec![head(lb), vb], fx)
        }
    };
    let ds = xa_air_opt_lv_u8m_dots(mask, 0, nth(0, ep), head(xa), head(xb), v1, vty, tail(xb), fx, None);
    let in_ = xa_air_opt_lv_step_iv(xv, iv, 16, tail(ds), fx);
    let vb_blk = xa_air_mk_blk(
        -1,
        vb_nm,
        None,
        xa_air_list_to_vec(reverse(tail(in_)[0])),
        xa_air_opt_loop_jump(
            vec![
                sym("blk-ref"),
                vh_nm,
                append(xa_air_opt_l_fmm_put(nth(2, vh), iv[0], head(in_), 0, None), head(ds))
            ]
        ),
        None
    );
    let re = xa_air_opt_loop_name_vals(hps, fx, HashMap::new(), tail(in_)[1]);
    let eps0 = xa_air_opt_loop_ren_params(hps, head(re), None);
    let hvs = xa_air_sroa_param_vars(eps0, None);
    let epe = xa_air_opt_lv_u8m_eps(mask, 0, vty, "lv_ea", fx, tail(re), HashMap::new(), None);
    let mse0 = xa_air_opt_loop_ms(nth(2, epe));
    let xve = if al_truthy(&(pval)) {
        xa_air_opt_loop_emit(mse0, "lv_xe", "i64", "l.val.bits", vec![nth(iv[0], hvs)], fx)
    } else {
        cons(nth(iv[0], hvs), mse0)
    };
    let dx = xa_air_opt_loop_emit(tail(xve), "lv_dx", "i64", "l.sub", vec![head(xve), head(iv0)], fx);
    let nch = if al_truthy(&(pval)) {
        xa_air_opt_loop_emit(tail(dx), "lv_nc", "i64", "l.sar", vec![head(dx), vec![sym("imm-i"), 3]], fx)
    } else {
        dx
    };
    let n128 = if (!((mask & 3) == 0)) {
        xa_air_opt_loop_emit(tail(nch), "lv_n7", "i64", "l.shl", vec![head(nch), vec![sym("imm-i"), 7]], fx)
    } else {
        cons(None, tail(nch))
    };
    let n16k = if (!((mask & 28) == 0)) {
        xa_air_opt_loop_emit(
            tail(n128),
            "lv_n14",
            "i64",
            "l.shl",
            vec![head(nch), vec![sym("imm-i"), 14]],
            fx
        )
    } else {
        cons(None, tail(n128))
    };
    let rr = xa_air_opt_lv_u8m_red(mask, 0, nth(0, epe), tail(n16k), fx, HashMap::new());
    let fr = xa_air_opt_lv_u8m_fold(items, head(rr), head(n128), head(n16k), hvs, tail(rr), fx);
    let mr = xa_air_opt_loop_emit(tail(fr), "lv_mr", "b1", "l.le", vec![head(xve), lim_v], fx);
    let ve_blk = xa_air_mk_blk(
        -1,
        ve_nm,
        append(eps0, nth(1, epe)),
        xa_air_list_to_vec(reverse(tail(mr)[0])),
        xa_air_mk_term(
            "br",
            vec![head(mr), vec![sym("blk-ref"), vch_nm, head(fr)], vec![sym("blk-ref"), lp[5], head(fr)]],
            None,
            None
        ),
        None
    );
    vec![ch_blk, vh_blk, vb_blk, ve_blk]
}

/// Try 16-wide `v.sdot` vectorization of 1..5 unsigned `u8-vec` sum/square/dot accumulators over 1..2 sources.
pub fn xa_air_opt_lv_try_u8_mred(fn_: Val, fx: Val, lp: Val, iv: Val) -> Val {
    let blocks = fx[0];
    let tbid = fx[1].get(nth(1, iv[6]));
    let tblk = (if numberp(tbid) { al_vec_ref(blocks, tbid) } else { None });
    let mc = if tblk.is_none() {
        None
    } else {
        xa_air_opt_lv_mem_counts(xa_air_blk_insts(tblk), 0, xa_air_blk_insts(tblk).len(), 0, 0)
    };
    let m = if ((xa_list_len(lp[2]) == 2) &&
            numberp(tbid) &&
            (tbid == lp[3]) &&
            al_truthy(&(xa_air_opt_lv_pure_blk_p(tblk))) &&
            pairp(mc) &&
            (head(mc) >= 1) &&
            (head(mc) <= 2) &&
            (tail(mc) == 0)) {
        xa_air_opt_lv_u8m_params(xa_air_blk_params(al_vec_ref(blocks, lp[0])), lp[6], 0, 0, lp, iv, fx, None, None)
    } else {
        None
    };
    if m.is_none() {
        None
    } else {
        let srcs = nth(0, m);
        let items = nth(1, m);
        let mask = xa_air_opt_lv_u8m_mask(items, 0);
        let dk = xa_air_opt_loop_disp(lp, fx, HashMap::new());
        let am = dk[2];
        let pr = xa_air_opt_lv_pre_range(lp, iv, fx, dk, 16);
        let lim_c = (if pr.is_none() { None } else { xa_air_opt_loop_imm(pr[2]) });
        let leaf_skip = if numberp(lim_c) {
            if (lim_c <= (if al_truthy(&(iv[2])) { 16384 } else { 2048 })) {
                xa_air_v_has_attr_p(xa_air_fn_attrs(fn_), "ffi-lib")
            } else {
                None
            }
        } else {
            None
        };
        let b0 = if (pr.is_none() || al_truthy(&(leaf_skip))) {
            None
        } else {
            xa_air_opt_loop_b0(iv, dk, pr[4], fx)
        };
        let lm1 = if b0.is_none() {
            None
        } else {
            xa_air_opt_loop_emit(tail(b0), "lv_lm", "i64", "l.sub", vec![pr[2], vec![sym("imm-i"), 1]], fx)
        };
        let c_al = (if lm1.is_none() { None } else { (if al_truthy(&(iv[2])) { {
            let ba = xa_air_opt_loop_emit(tail(lm1), "lv_ba", "i64", "l.and", vec![head(b0), vec![sym("imm-i"), 7]], fx);
            xa_air_opt_loop_emit(tail(ba), "lv_bc", "b1", "l.eq", vec![head(ba), vec![sym("imm-i"), 0]], fx)
        } } else { cons(None, tail(lm1)) }) });
        let s0 = nth(0, srcs);
        let s1 = (if pairp(tail(srcs)) { nth(1, srcs) } else { None });
        let ta = if c_al.is_none() {
            None
        } else {
            xa_air_opt_lv_u8_chk_term(
                vec![sym("u8"), head(s0), tail(s0), None],
                pr,
                head(b0),
                head(lm1),
                iv,
                lp,
                fx,
                am,
                tail(c_al)
            )
        };
        let tb = (if ta.is_none() { None } else { (if s1.is_none() { vec![None, None, None, None, nth(4, ta)] } else { xa_air_opt_lv_u8_chk_term(
            vec![sym("u8"), head(s1), tail(s1), None],
            pr,
            head(b0),
            head(lm1),
            iv,
            lp,
            fx,
            am,
            nth(4, ta)
        ) }) });
        if tb.is_none() {
            None
        } else {
            let vbty = vec![sym("vec"), "i8", 16];
            let vty = vec![sym("vec"), "i32", 4];
            let vb = xa_air_opt_loop_emit(
                nth(4, tb),
                "lv_vb",
                vbty,
                "v.broadcast",
                vec![vec![sym("imm-type"), vbty], vec![sym("imm-i"), -128]],
                fx
            );
            let v1 = xa_air_opt_loop_emit(
                tail(vb),
                "lv_v1",
                vbty,
                "v.broadcast",
                vec![vec![sym("imm-type"), vbty], vec![sym("imm-i"), 1]],
                fx
            );
            let vz = xa_air_opt_loop_emit(
                tail(v1),
                "lv_vz",
                vty,
                "v.broadcast",
                vec![vec![sym("imm-type"), vty], vec![sym("imm-i"), 0]],
                fx
            );
            let cs0 = append(nth(3, ta), append(nth(3, tb), pr[0]));
            let all = xa_air_opt_loop_all((if head(c_al).is_none() { cs0 } else { cons(head(c_al), cs0) }), tail(vz), fx);
            let tk0 = tail(all)[1];
            let hn = lp[5];
            let vch_nm = xa_air_opt_loop_fresh_blk(hn, "_vc", 0, fx[1], tk0);
            let vb_nm = xa_air_opt_loop_fresh_blk(hn, "_vb", 0, fx[1], map_put(tk0, vch_nm, true));
            let ve_nm = xa_air_opt_loop_fresh_blk(hn, "_ve", 0, fx[1], map_put(map_put(tk0, vch_nm, true), vb_nm, true));
            let tk1 = map_put(map_put(map_put(tk0, vch_nm, true), vb_nm, true), ve_nm, true);
            let vh_nm = xa_air_opt_loop_fresh_blk(hn, "_vec", 0, fx[1], tk1);
            let bs = xa_air_opt_lv_u8m_blocks(lp, iv, fx, items, mask, ta, (if s1.is_none() { None } else { tb }), ((!s1.is_none()) && (tail(s0) == tail(s1))), head(vb), head(v1), head(vz), pr[1], vch_nm, vh_nm, vb_nm, ve_nm, map_put(tk1, vh_nm, true));
            let dps = xa_air_sroa_param_vars(dk[1], None);
            let dterm = xa_air_mk_term(
                "br",
                vec![head(all), vec![sym("blk-ref"), vch_nm, dps], vec![sym("blk-ref"), hn, dps]],
                None,
                None
            );
            cons(
                xa_air_opt_loop_assemble(
                    fn_,
                    fx,
                    lp,
                    HashMap::new(),
                    cons(xa_air_opt_loop_disp_blk(dk, tail(all), dterm), bs),
                    dk[0]
                ),
                vec![vch_nm, vh_nm]
            )
        }
    }
}

