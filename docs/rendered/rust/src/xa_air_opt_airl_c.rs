// [Alien pure view (rust) | 112 fns, 0 structs | 0 effectful]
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
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Mask limit 2^58 (strictly inside 61-bit positive fixnums so all mask ops stay fixnum-exact).
// local
fn xa_air_opt_l_dm_lim() -> Val {
    288230376151711744
}

/// Trailing-zero bitmask `(2^k - 1)` for non-negative `i64` constant `c` (`0 < c < 2^58`); 0 for odd, `2^58 - 1` for 0.
/// True when `v` is an unboxed Alien fixnum integer (never an f64 or bignum, safe for `fx*` ops).
// local
fn xa_air_opt_l_dm_fx_p(v: Val) -> Val {
    (if numberp(v) { (if (!f64p(v)) { xa_air_l_fixnum_fits(v) } else { None }) } else { None })
}

/// Bitmask of guaranteed trailing zeros of constant `c` within `[0, 2^58)`, or `0` otherwise.
// local
fn xa_air_opt_l_dm_tzm(c: Val) -> Val {
    if (!al_truthy(&(xa_air_opt_l_dm_fx_p(c)))) {
        0
    } else if (c == 0) {
        al_wrap((xa_air_opt_l_dm_lim() - 1))
    } else if ((c < 0) || (c >= xa_air_opt_l_dm_lim())) {
        0
    } else {
        al_wrap(((c & al_wrap((0 - c))) - 1))
    }
}

/// Fill all bits below MSB of positive mask `m < 2^58` -> `(2^(msb(m)+1) - 1)`, or `'all` if outside range.
// local
fn xa_air_opt_l_dm_fill_low(m: Val) -> Val {
    if al_eq(m, sym("all")) {
        sym("all")
    } else if (m == 0) {
        0
    } else if ((m < 0) || (m >= xa_air_opt_l_dm_lim())) {
        sym("all")
    } else {
        let x1 = (m | (m >> 1));
        let x2 = (x1 | (x1 >> 2));
        let x3 = (x2 | (x2 >> 4));
        let x4 = (x3 | (x3 >> 8));
        let x5 = (x4 | (x4 >> 16));
        (x5 | (x5 >> 32))
    }
}

/// Trailing-zero mask of operand `opnd` from `lzm`, or 0.
// local
fn xa_air_opt_l_dm_op_lz(opnd: Val, lzm: Val) -> Val {
    let tg = xa_air_v_op_tag(opnd);
    if al_eq(tg, sym("imm-i")) {
        xa_air_opt_l_dm_tzm(xa_air_v_op_arg1(opnd))
    } else if al_eq(tg, sym("var")) {
        let z = lzm.get(xa_air_v_op_arg1(opnd));
        if numberp(z) {
            z
        } else {
            0
        }
    } else {
        0
    }
}

/// True when fact list `fl` contains any `(range ...)` fact (so narrow demand must not drop high-bit masks).
// local
fn xa_air_opt_l_dm_has_range_p(fl: Val) -> Val {
    if fl.is_none() {
        None
    } else if (pairp(head(fl)) && (head(head(fl)) == "range")) {
        true
    } else {
        xa_air_opt_l_dm_has_range_p(tail(fl))
    }
}

/// Forward pass over instructions `i..n-1` recording guaranteed trailing-zero masks in `lzm`.
// local
fn xa_air_opt_l_dm_lz_insts(insts: Val, i: Val, n: Val, valtbl: Val, lzm: Val) -> Val {
    if (i >= n) {
        lzm
    } else {
        let ins = al_vec_ref(insts, i);
        let dsts = xa_air_inst_dsts(ins);
        let op0 = xa_air_inst_op(ins);
        let op = (if stringp(op0) { op0 } else { op0.to_string() });
        let args = xa_air_inst_args(ins);
        let d0 = (if (pairp(dsts) && tail(dsts).is_none()) { head(dsts) } else { None });
        let dnm = (if d0.is_none() { None } else { xa_air_v_dst_name(d0) });
        let dty = (if d0.is_none() { "" } else { xa_air_v_dst_type(d0).to_string() });
        let z = (if dnm.is_none() { 0 } else { (if ((op == "l.fix.word") && (dty == "val") && pairp(args)) { (xa_air_opt_l_dm_op_lz(head(args), lzm) | 7) } else { (if ((op == "l.select") &&
            ((dty == "i64") || (dty == "val")) &&
            pairp(args) &&
            pairp(tail(args)) &&
            pairp(tail(tail(args)))) { (xa_air_opt_l_dm_op_lz(nth(1, args), lzm) & xa_air_opt_l_dm_op_lz(nth(2, args), lzm)) } else { (if (!(dty == "i64")) { 0 } else { (if ((op == "l.val.bits") && pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("var"))) { {
            let z0 = xa_air_opt_l_dm_op_lz(head(args), lzm);
            let fxp = xa_air_v_has_fact_p(xa_air_v_val_facts(xa_air_v_op_arg1(head(args)), valtbl), "fix");
            if al_truthy(&(fxp)) {
                (z0 | 7)
            } else {
                z0
            }
        } } else { (if (((op == "l.add") || (op == "l.sub") || (op == "l.or") || (op == "l.xor")) &&
            pairp(args) &&
            pairp(tail(args))) { (xa_air_opt_l_dm_op_lz(nth(0, args), lzm) & xa_air_opt_l_dm_op_lz(nth(1, args), lzm)) } else { (if ((op == "l.mul") && pairp(args) && pairp(tail(args))) { (xa_air_opt_l_dm_op_lz(nth(0, args), lzm) | xa_air_opt_l_dm_op_lz(nth(1, args), lzm)) } else { (if ((op == "l.and") && pairp(args) && pairp(tail(args))) { (xa_air_opt_l_dm_op_lz(nth(0, args), lzm) | xa_air_opt_l_dm_op_lz(nth(1, args), lzm)) } else { (if ((op == "l.shl") &&
            pairp(args) &&
            pairp(tail(args)) &&
            al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-i"))) { {
            let k = xa_air_v_op_arg1(nth(1, args));
            if (al_truthy(&(xa_air_opt_l_dm_fx_p(k))) && (k >= 0) && (k < 57)) {
                let lim1 = al_wrap((xa_air_opt_l_dm_lim() - 1));
                let z0 = xa_air_opt_l_dm_op_lz(nth(0, args), lzm);
                let low = al_wrap((al_wrap((1 << (k & 63))) - 1));
                let hi = al_wrap(((z0 & (lim1 >> (k & 63))) << (k & 63)));
                (low | hi)
            } else {
                0
            }
        } } else { 0 }) }) }) }) }) }) }) }) });
        xa_air_opt_l_dm_lz_insts(insts, al_wrap((i + 1)), n, valtbl, (if (z > 0) { map_put(lzm, dnm, z) } else { lzm }))
    }
}

/// If block `blk` ends in a fixnum entry-guard (`l.and x 7 == 0` branching to `next` vs `trap`), record `x -> 7` in `lzm`.
// local
fn xa_air_opt_l_dm_lz_guard(blk: Val, blocks: Val, blkidx: Val, lzm: Val) -> Val {
    let g = xa_air_opt_l_sl_fix_guard(blk, blocks, blkidx);
    if g.is_none() {
        lzm
    } else {
        let d0 = head(xa_air_inst_dsts(nth(2, g)));
        map_put(lzm, xa_air_v_dst_name(d0), 7)
    }
}

/// Compute forward trailing-zero map across all blocks `b..nb-1`.
// local
fn xa_air_opt_l_dm_lz_blks(blocks: Val, b: Val, nb: Val, blkidx: Val, valtbl: Val, lzm: Val) -> Val {
    if (b >= nb) {
        lzm
    } else {
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let __th_1 = lzm;
        let __th_2 = xa_air_opt_l_dm_lz_insts(insts, 0, insts.len(), valtbl, __th_1);
        let __th_3 = xa_air_opt_l_dm_lz_guard(blk, blocks, blkidx, __th_2);
        xa_air_opt_l_dm_lz_blks(blocks, al_wrap((b + 1)), nb, blkidx, valtbl, __th_3)
    }
}

/// Merge demand `d` into demand map `dm` for SSA var `nm` (`'all` dominates); returns `(dm . changed)`.
// local
fn xa_air_opt_l_dm_add(dm: Val, nm: Val, d: Val, chg: Val) -> Val {
    let cur = dm.get(nm);
    if al_eq(cur, sym("all")) {
        cons(dm, chg)
    } else if al_eq(d, sym("all")) {
        cons(map_put(dm, nm, sym("all")), true)
    } else if (d == 0) {
        cons(dm, chg)
    } else if cur.is_none() {
        cons(map_put(dm, nm, d), true)
    } else {
        let nv = (cur | d);
        if (nv == cur) {
            cons(dm, chg)
        } else {
            cons(map_put(dm, nm, nv), true)
        }
    }
}

/// Merge demand `d` onto a flat list of `'var` operands `vs` (used inside `'blk-ref` args).
// local
fn xa_air_opt_l_dm_mark_vars(vs: Val, d: Val, dm: Val, chg: Val) -> Val {
    if vs.is_none() {
        cons(dm, chg)
    } else {
        let o = head(vs);
        if al_eq(xa_air_v_op_tag(o), sym("var")) {
            let r = xa_air_opt_l_dm_add(dm, xa_air_v_op_arg1(o), d, chg);
            xa_air_opt_l_dm_mark_vars(tail(vs), d, head(r), tail(r))
        } else {
            xa_air_opt_l_dm_mark_vars(tail(vs), d, dm, chg)
        }
    }
}

/// Merge demand `d` onto all `'var` operands in `ops`; returns `(dm . changed)`.
// local
fn xa_air_opt_l_dm_mark_ops(ops: Val, d: Val, dm: Val, chg: Val) -> Val {
    if ops.is_none() {
        cons(dm, chg)
    } else {
        let o = head(ops);
        let tg = xa_air_v_op_tag(o);
        if al_eq(tg, sym("var")) {
            let r = xa_air_opt_l_dm_add(dm, xa_air_v_op_arg1(o), d, chg);
            xa_air_opt_l_dm_mark_ops(tail(ops), d, head(r), tail(r))
        } else if al_eq(tg, sym("blk-ref")) {
            let r = xa_air_opt_l_dm_mark_vars(nth(2, o), d, dm, chg);
            xa_air_opt_l_dm_mark_ops(tail(ops), d, head(r), tail(r))
        } else if (al_eq(tg, sym("sw-arm")) && pairp(nth(2, o)) && al_eq(head(nth(2, o)), sym("blk-ref"))) {
            let r = xa_air_opt_l_dm_mark_vars(nth(2, nth(2, o)), d, dm, chg);
            xa_air_opt_l_dm_mark_ops(tail(ops), d, head(r), tail(r))
        } else {
            xa_air_opt_l_dm_mark_ops(tail(ops), d, dm, chg)
        }
    }
}

/// Propagate backward bit demand across one instruction `ins`; returns `(dm . changed)`.
// local
fn xa_air_opt_l_dm_back_inst(ins: Val, valtbl: Val, dm: Val, chg: Val) -> Val {
    let dsts = xa_air_inst_dsts(ins);
    let op0 = xa_air_inst_op(ins);
    let op = (if stringp(op0) { op0 } else { op0.to_string() });
    let args = xa_air_inst_args(ins);
    let d0 = (if (pairp(dsts) && tail(dsts).is_none()) { head(dsts) } else { None });
    let dnm = (if d0.is_none() { None } else { xa_air_v_dst_name(d0) });
    let dty = (if d0.is_none() { "" } else { xa_air_v_dst_type(d0).to_string() });
    let od0 = if dnm.is_none() {
        sym("all")
    } else {
        {
            let v = dm.get(dnm);
            if v.is_none() {
                0
            } else {
                v
            }
        }
    };
    let od = if (stringp(dnm) && al_truthy(&(xa_air_opt_l_dm_has_range_p(xa_air_v_val_facts(dnm, valtbl))))) {
        sym("all")
    } else {
        od0
    };
    if dnm.is_none() {
        xa_air_opt_l_dm_mark_ops(args, sym("all"), dm, chg)
    } else if ((op == "l.fix.word") && (dty == "val") && pairp(args)) {
        let nd = (if numberp(od) { (od | 7) } else { sym("all") });
        xa_air_opt_l_dm_mark_ops(vec![nth(0, args)], nd, dm, chg)
    } else if ((op == "l.val.bits") && (dty == "i64") && pairp(args)) {
        xa_air_opt_l_dm_mark_ops(vec![nth(0, args)], od, dm, chg)
    } else if ((op == "l.select") &&
        ((dty == "i64") || (dty == "val")) &&
        pairp(args) &&
        pairp(tail(args)) &&
        pairp(tail(tail(args)))) {
        let r1 = xa_air_opt_l_dm_mark_ops(vec![nth(0, args)], sym("all"), dm, chg);
        xa_air_opt_l_dm_mark_ops(tail(args), od, head(r1), tail(r1))
    } else if (!(dty == "i64")) {
        xa_air_opt_l_dm_mark_ops(args, sym("all"), dm, chg)
    } else if ((op == "l.and") &&
        pairp(args) &&
        pairp(tail(args)) &&
        al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-i"))) {
        let c = xa_air_v_op_arg1(nth(1, args));
        if (al_truthy(&(xa_air_opt_l_dm_fx_p(c))) && (c >= 0) && (c < xa_air_opt_l_dm_lim())) {
            let nd = (if al_eq(od, sym("all")) { c } else { (od & c) });
            xa_air_opt_l_dm_mark_ops(vec![nth(0, args)], nd, dm, chg)
        } else {
            xa_air_opt_l_dm_mark_ops(args, sym("all"), dm, chg)
        }
    } else if (((op == "l.or") || (op == "l.xor")) && pairp(args) && pairp(tail(args))) {
        xa_air_opt_l_dm_mark_ops(args, od, dm, chg)
    } else if (((op == "l.add") || (op == "l.sub") || (op == "l.mul") || (op == "l.neg")) && pairp(args)) {
        xa_air_opt_l_dm_mark_ops(args, xa_air_opt_l_dm_fill_low(od), dm, chg)
    } else if ((op == "l.shl") &&
        pairp(args) &&
        pairp(tail(args)) &&
        al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-i"))) {
        let k = xa_air_v_op_arg1(nth(1, args));
        if (al_truthy(&(xa_air_opt_l_dm_fx_p(k))) && (k >= 0) && (k < 58) && numberp(od)) {
            xa_air_opt_l_dm_mark_ops(vec![nth(0, args)], (od >> (k & 63)), dm, chg)
        } else {
            xa_air_opt_l_dm_mark_ops(args, sym("all"), dm, chg)
        }
    } else {
        xa_air_opt_l_dm_mark_ops(args, sym("all"), dm, chg)
    }
}

/// Backward pass over instructions `i` down to `0`; returns `(dm . changed)`.
// local
fn xa_air_opt_l_dm_back_insts(insts: Val, i: Val, valtbl: Val, dm: Val, chg: Val) -> Val {
    if (i < 0) {
        cons(dm, chg)
    } else {
        let r = xa_air_opt_l_dm_back_inst(al_vec_ref(insts, i), valtbl, dm, chg);
        xa_air_opt_l_dm_back_insts(insts, al_wrap((i - 1)), valtbl, head(r), tail(r))
    }
}

/// Backward pass over blocks `b` down to `0`; returns `(dm . changed)`.
// local
fn xa_air_opt_l_dm_back_blks(blocks: Val, b: Val, valtbl: Val, dm: Val, chg: Val) -> Val {
    if (b < 0) {
        cons(dm, chg)
    } else {
        let blk = al_vec_ref(blocks, b);
        let tm = xa_air_blk_term(blk);
        let r1 = if tm.is_none() {
            cons(dm, chg)
        } else {
            xa_air_opt_l_dm_mark_ops(xa_air_term_args(tm), sym("all"), dm, chg)
        };
        let insts = xa_air_blk_insts(blk);
        let r2 = xa_air_opt_l_dm_back_insts(insts, al_wrap((insts.len() - 1)), valtbl, head(r1), tail(r1));
        xa_air_opt_l_dm_back_blks(blocks, al_wrap((b - 1)), valtbl, head(r2), tail(r2))
    }
}

/// Run backward demand propagation to fixpoint (up to `left` sweeps); returns converged map or nil if unconverged.
// local
fn xa_air_opt_l_dm_back_fix(blocks: Val, nb: Val, valtbl: Val, dm: Val, left: Val) -> Val {
    if (left <= 0) {
        None
    } else {
        let r = xa_air_opt_l_dm_back_blks(blocks, al_wrap((nb - 1)), valtbl, dm, None);
        if tail(r).is_none() {
            head(r)
        } else {
            xa_air_opt_l_dm_back_fix(blocks, nb, valtbl, head(r), al_wrap((left - 1)))
        }
    }
}

/// Find the FIRST redundant `(= (v i64) (l.and x (i M)))` in `insts[i..n-1]`; returns `(cons vnm x-op)` or nil.
/// Committing one mask removal per sweep and recomputing `lzm`/`dm` prevents simultaneous removals from invalidating each other.
// local
fn xa_air_opt_l_dm_find_one_insts(insts: Val, i: Val, n: Val, lzm: Val, dm: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let ins = al_vec_ref(insts, i);
        let dsts = xa_air_inst_dsts(ins);
        let op0 = xa_air_inst_op(ins);
        let op = (if stringp(op0) { op0 } else { op0.to_string() });
        let args = xa_air_inst_args(ins);
        if ((op == "l.and") &&
            pairp(dsts) &&
            tail(dsts).is_none() &&
            (xa_air_v_dst_type(head(dsts)).to_string() == "i64") &&
            pairp(args) &&
            pairp(tail(args)) &&
            al_eq(xa_air_v_op_tag(nth(0, args)), sym("var")) &&
            al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-i"))) {
            let vnm = xa_air_v_dst_name(head(dsts));
            let m = xa_air_v_op_arg1(nth(1, args));
            let d = dm.get(vnm);
            if (al_truthy(&(xa_air_opt_l_dm_fx_p(m))) &&
                (m > 0) &&
                (m < xa_air_opt_l_dm_lim()) &&
                numberp(d) &&
                (d > 0) &&
                (d < xa_air_opt_l_dm_lim())) {
                let cleared = al_wrap((d - (d & m)));
                let lzx = xa_air_opt_l_dm_op_lz(nth(0, args), lzm);
                if ((cleared & lzx) == cleared) {
                    cons(vnm, nth(0, args))
                } else {
                    xa_air_opt_l_dm_find_one_insts(insts, al_wrap((i + 1)), n, lzm, dm)
                }
            } else {
                xa_air_opt_l_dm_find_one_insts(insts, al_wrap((i + 1)), n, lzm, dm)
            }
        } else {
            xa_air_opt_l_dm_find_one_insts(insts, al_wrap((i + 1)), n, lzm, dm)
        }
    }
}

/// Find the FIRST redundant mask across blocks `b..nb-1`; returns `(cons vnm x-op)` or nil.
// local
fn xa_air_opt_l_dm_find_one_blks(blocks: Val, b: Val, nb: Val, lzm: Val, dm: Val) -> Val {
    if (b >= nb) {
        None
    } else {
        let insts = xa_air_blk_insts(al_vec_ref(blocks, b));
        let hit = xa_air_opt_l_dm_find_one_insts(insts, 0, insts.len(), lzm, dm);
        if (!hit.is_none()) {
            hit
        } else {
            xa_air_opt_l_dm_find_one_blks(blocks, al_wrap((b + 1)), nb, lzm, dm)
        }
    }
}

/// Drop the single dead `(= (vnm ...) ...)` definition across blocks `b..nb-1` immediately after substituting `vnm -> x`.
// local
fn xa_air_opt_l_dm_drop_def_insts(insts: Val, i: Val, n: Val, vnm: Val, acc: Val) -> Val {
    if (i >= n) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let ins = al_vec_ref(insts, i);
        let dsts = xa_air_inst_dsts(ins);
        let match_p = (pairp(dsts) && (tail(dsts).is_none() && (xa_air_v_dst_name(head(dsts)) == vnm)));
        xa_air_opt_l_dm_drop_def_insts(insts, al_wrap((i + 1)), n, vnm, (if al_truthy(&(match_p)) { acc } else { cons(ins, acc) }))
    }
}

// local
fn xa_air_opt_l_dm_drop_def_blks(blocks: Val, b: Val, nb: Val, vnm: Val, acc: Val) -> Val {
    if (b >= nb) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let blk = al_vec_ref(blocks, b);
        let ni = xa_air_opt_l_dm_drop_def_insts(xa_air_blk_insts(blk), 0, xa_air_blk_insts(blk).len(), vnm, None);
        xa_air_opt_l_dm_drop_def_blks(blocks, al_wrap((b + 1)), nb, vnm, cons(
            xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                ni,
                xa_air_blk_term(blk),
                xa_air_blk_attrs(blk)
            ),
            acc
        ))
    }
}

/// Iterate single-mask removals up to `rem` sweeps, recomputing `lzm` and `dm` fresh after every removal.
// local
fn xa_air_opt_l_dm_elim_iter(blocks: Val, nb: Val, blkidx: Val, vt: Val, rem: Val, chg: Val) -> Val {
    if (rem <= 0) {
        cons(blocks, chg)
    } else {
        let lzm = xa_air_opt_l_dm_lz_blks(blocks, 0, nb, blkidx, vt, HashMap::new());
        let dm1 = xa_air_opt_l_dm_back_fix(blocks, nb, vt, HashMap::new(), 8);
        let hit = (if dm1.is_none() { None } else { xa_air_opt_l_dm_find_one_blks(blocks, 0, nb, lzm, dm1) });
        if hit.is_none() {
            cons(blocks, chg)
        } else {
            let rep = map_put(HashMap::new(), head(hit), tail(hit));
            let b1 = xa_air_opt_l_sl_apply_sm(blocks, 0, nb, rep, None);
            let b2 = xa_air_opt_l_dm_drop_def_blks(b1, 0, nb, head(hit), None);
            xa_air_opt_l_dm_elim_iter(b2, nb, blkidx, vt, al_wrap((rem - 1)), true)
        }
    }
}

/// Stamp `(attr tag0 t)` onto any `(l.fix.word x)` lacking `tag0` whose input `x` has proven `lz >= 7` in `lzm`.
// local
fn xa_air_opt_l_dm_tag0_insts(insts: Val, i: Val, n: Val, lzm: Val, acc: Val, chg: Val) -> Val {
    if (i >= n) {
        cons((if al_truthy(&(chg)) { xa_air_list_to_vec(reverse(acc)) } else { insts }), chg)
    } else {
        let ins = al_vec_ref(insts, i);
        let op0 = xa_air_inst_op(ins);
        let op = (if stringp(op0) { op0 } else { op0.to_string() });
        let args = xa_air_inst_args(ins);
        let at = xa_air_inst_attrs(ins);
        let add_t0 = (
            (op == "l.fix.word") &&
            (
                pairp(args) &&
                (
                    (!(al_truthy(&(xa_air_v_has_attr_p(at, "tag0"))))) &&
                    ((xa_air_opt_l_dm_op_lz(head(args), lzm) & 7) == 7)
                )
            )
        );
        let nins = if al_truthy(&(add_t0)) {
            xa_air_mk_inst(
                xa_air_inst_dsts(ins),
                op0,
                args,
                xa_air_inst_facts(ins),
                xa_air_inst_src(ins),
                cons(vec!["tag0", true], at)
            )
        } else {
            ins
        };
        xa_air_opt_l_dm_tag0_insts(insts, al_wrap((i + 1)), n, lzm, cons(nins, acc), (if al_truthy(&(chg)) { chg } else { add_t0 }))
    }
}

/// Apply `xa-air-opt-l-dm-tag0-insts` across blocks `b..nb-1`; returns `(blocks1 . changed)`.
// local
fn xa_air_opt_l_dm_tag0_blks(blocks: Val, b: Val, nb: Val, lzm: Val, acc: Val, chg: Val) -> Val {
    if (b >= nb) {
        cons((if al_truthy(&(chg)) { xa_air_list_to_vec(reverse(acc)) } else { blocks }), chg)
    } else {
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let r = xa_air_opt_l_dm_tag0_insts(insts, 0, insts.len(), lzm, None, None);
        let nblk = if al_truthy(&(tail(r))) {
            xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                head(r),
                xa_air_blk_term(blk),
                xa_air_blk_attrs(blk)
            )
        } else {
            blk
        };
        xa_air_opt_l_dm_tag0_blks(blocks, al_wrap((b + 1)), nb, lzm, cons(nblk, acc), (if al_truthy(&(chg)) { chg } else { tail(r) }))
    }
}

/// Public AIR-L pass: eliminate `i64` `l.and x (i M)` masks one-at-a-time with fresh demand/known-zero recomputation,
/// then compute fresh `lzm` on the rewritten IR before re-stamping proven `(attr tag0 t)` on `l.fix.word`.
pub fn xa_air_opt_l_demanded_mask_fn(fn_: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let nb = blocks.len();
    if (nb <= 0) {
        fn_
    } else {
        let vt = xa_air_fn_valtbl(fn_);
        let bi = xa_air_fn_blkidx(fn_);
        let er = xa_air_opt_l_dm_elim_iter(blocks, nb, bi, vt, 64, None);
        let b1 = head(er);
        let lzm_final = xa_air_opt_l_dm_lz_blks(b1, 0, nb, bi, vt, HashMap::new());
        let t0r = xa_air_opt_l_dm_tag0_blks(b1, 0, nb, lzm_final, None, None);
        if (tail(er).is_none() && tail(t0r).is_none()) {
            fn_
        } else {
            xa_air_opt_dce_fn(xa_air_opt_rebuild_fn_bi(fn_, head(t0r), bi))
        }
    }
}

/// Check if block `blk` is a pure 3-inst fixnum type-guard (`l.val.bits p; l.and 7; l.eq 0; br c next trap`).
/// Returns `(list pnm next-id bits-inst m1-nm c2-nm)` or nil.
// local
fn xa_air_opt_l_sl_fix_guard(blk: Val, blks: Val, blkidx: Val) -> Val {
    let insts = xa_air_blk_insts(blk);
    let tm = xa_air_blk_term(blk);
    if ((!(insts.len() == 3)) ||
        tm.is_none() ||
        al_truthy(&(xa_air_opt_tags_has_p(xa_air_blk_attrs(blk), "handler"))) ||
        (!(xa_air_term_op(tm).to_string() == "br"))) {
        None
    } else {
        let i0 = insts[0];
        let i1 = insts[1];
        let i2 = insts[2];
        let targs = xa_air_term_args(tm);
        if ((xa_air_inst_op(i0).to_string() == "l.val.bits") &&
            (xa_air_inst_op(i1).to_string() == "l.and") &&
            (xa_air_inst_op(i2).to_string() == "l.eq") &&
            (xa_list_len(targs) == 3) &&
            al_eq(xa_air_v_op_tag(nth(1, targs)), sym("blk-ref")) &&
            (nth(2, nth(1, targs))).is_none() &&
            al_eq(xa_air_v_op_tag(nth(2, targs)), sym("blk-ref")) &&
            (nth(2, nth(2, targs))).is_none() &&
            pairp(xa_air_inst_args(i0)) &&
            al_eq(xa_air_v_op_tag(head(xa_air_inst_args(i0))), sym("var"))) {
            let b0 = xa_air_v_dst_name(head(xa_air_inst_dsts(i0)));
            let a1 = xa_air_inst_args(i1);
            let m1 = xa_air_v_dst_name(head(xa_air_inst_dsts(i1)));
            let a2 = xa_air_inst_args(i2);
            let c2 = xa_air_v_dst_name(head(xa_air_inst_dsts(i2)));
            let tid = blkidx.get(nth(1, nth(1, targs)));
            let fid = blkidx.get(nth(1, nth(2, targs)));
            if (pairp(a1) &&
                pairp(tail(a1)) &&
                (nth(0, a1) == vec![sym("var"), b0]) &&
                (nth(1, a1) == vec![sym("imm-i"), 7]) &&
                pairp(a2) &&
                pairp(tail(a2)) &&
                (nth(0, a2) == vec![sym("var"), m1]) &&
                (nth(1, a2) == vec![sym("imm-i"), 0]) &&
                (nth(0, targs) == vec![sym("var"), c2]) &&
                numberp(tid) &&
                numberp(fid) &&
                al_truthy(&({
                    let fb = al_vec_ref(blks, fid);
                    let ft = xa_air_blk_term(fb);
                    (
                        (xa_air_blk_insts(fb).len() == 0) &&
                        ((!ft.is_none()) && (xa_air_term_op(ft).to_string() == "trap"))
                    )
                }))) {
                vec![xa_air_v_op_arg1(head(xa_air_inst_args(i0))), tid, i0, m1, c2]
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// True when none of the dropped peeled-guard temporary SSA names in `drops` are referenced by `insts` or `rv`.
// local
fn xa_air_opt_l_sl_drops_unused_p(drops: Val, insts: Val, rv: Val) -> Val {
    if drops.is_none() {
        true
    } else if (al_truthy(&(xa_air_opt_l_ic_ops_use_p(vec![rv], head(drops)))) ||
        al_truthy(&(xa_air_opt_l_ic_vec_uses_p(insts, 0, insts.len(), head(drops))))) {
        None
    } else {
        xa_air_opt_l_sl_drops_unused_p(tail(drops), insts, rv)
    }
}

/// Walk linear fixnum entry-guard blocks from `bid` to a single pure straight-line body block.
/// Returns `(list body-blk guarded-pnames-set hoisted-bits-insts-fwd)` or nil.
// local
fn xa_air_opt_l_sl_peel_guards(bid: Val, blks: Val, blkidx: Val, left: Val, gp_m: Val, bits_acc: Val, drops: Val) -> Val {
    if (left <= 0) {
        None
    } else {
        let blk = al_vec_ref(blks, bid);
        let rv = xa_air_opt_l_ic_ret1(blk);
        if (!rv.is_none()) {
            let insts = xa_air_blk_insts(blk);
            if ((insts.len() <= 280) &&
                al_eq(xa_air_v_op_tag(rv), sym("var")) &&
                (!(al_truthy(&(xa_air_opt_tags_has_p(xa_air_blk_attrs(blk), "handler"))))) &&
                al_truthy(&(xa_air_opt_l_ic_arm_ok_p(insts, 0, insts.len()))) &&
                al_truthy(&(xa_air_opt_l_sl_drops_unused_p(drops, insts, rv)))) {
                vec![blk, gp_m, reverse(bits_acc)]
            } else {
                None
            }
        } else {
            let g = xa_air_opt_l_sl_fix_guard(blk, blks, blkidx);
            if g.is_none() {
                None
            } else {
                xa_air_opt_l_sl_peel_guards(nth(1, g), blks, blkidx, al_wrap((left - 1)), map_put(gp_m, nth(0, g), true), cons(nth(2, g), bits_acc), cons(nth(3, g), cons(nth(4, g), drops)))
            }
        }
    }
}

/// True when fact list `fs` contains only `"fix"` and/or `("range" lo hi)` facts (never var-referencing facts like `len-of`).
// local
fn xa_air_opt_l_sl_facts_ok_p(fs: Val) -> Val {
    if fs.is_none() {
        true
    } else if (head(fs).to_string() == "fix") {
        xa_air_opt_l_sl_facts_ok_p(tail(fs))
    } else if (pairp(head(fs)) &&
        (head(head(fs)).to_string() == "range") &&
        pairp(tail(head(fs))) &&
        pairp(tail(tail(head(fs)))) &&
        numberp(nth(1, head(fs))) &&
        numberp(nth(2, head(fs)))) {
        xa_air_opt_l_sl_facts_ok_p(tail(fs))
    } else {
        None
    }
}

/// Seed `gp-m` with every parameter in `ps` that carries `"fix"`, returning `'reject` on any non-fix/non-range fact.
// local
fn xa_air_opt_l_sl_seed_param_fix(ps: Val, gp_m: Val) -> Val {
    if ps.is_none() {
        gp_m
    } else {
        let p = head(ps);
        let fs = xa_air_v_param_facts(p);
        if fs.is_none() {
            xa_air_opt_l_sl_seed_param_fix(tail(ps), gp_m)
        } else if al_truthy(&(xa_air_opt_l_sl_facts_ok_p(fs))) {
            xa_air_opt_l_sl_seed_param_fix(tail(ps), if al_truthy(&(xa_air_v_has_fact_p(fs, "fix"))) {
                map_put(gp_m, xa_air_v_param_name(p), true)
            } else {
                gp_m
            })
        } else {
            sym("reject")
        }
    }
}

/// True when every parameter in `ps` carries only plain, `(fix)`, or `(range lo hi)` facts.
// local
fn xa_air_opt_l_sl_params_fix_only_p(ps: Val) -> Val {
    (!(al_eq(xa_air_opt_l_sl_seed_param_fix(ps, HashMap::new()), sym("reject"))))
}

/// Collect `l.fix.word` and fixnum `h.const` definitions across `insts[i..n-1]` into `gp`.
// local
fn xa_air_opt_l_sl_fix_insts(insts: Val, i: Val, n: Val, gp: Val) -> Val {
    if (i >= n) {
        gp
    } else {
        let ins = al_vec_ref(insts, i);
        let op0 = xa_air_inst_op(ins);
        let op = (if stringp(op0) { op0 } else { op0.to_string() });
        let dsts = xa_air_inst_dsts(ins);
        let args = xa_air_inst_args(ins);
        let d0 = (if (pairp(dsts) && tail(dsts).is_none()) { head(dsts) } else { None });
        let dnm = (if d0.is_none() { None } else { xa_air_v_dst_name(d0) });
        let is_fx = if stringp(dnm) {
            if (op == "l.fix.word") {
                true
            } else {
                if (op == "h.const") {
                    if pairp(args) {
                        if al_eq(xa_air_v_op_tag(head(args)), sym("imm-i")) {
                            if numberp(xa_air_v_op_arg1(head(args))) {
                                xa_air_l_fixnum_fits(xa_air_v_op_arg1(head(args)))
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
        } else {
            None
        };
        xa_air_opt_l_sl_fix_insts(insts, al_wrap((i + 1)), n, (if al_truthy(&(is_fx)) { map_put(gp, dnm, true) } else { gp }))
    }
}

/// Collect `l.fix.word` and fixnum `h.const` definitions across `blks[b..nb-1]` into `gp`.
// local
fn xa_air_opt_l_sl_fix_blks(blks: Val, b: Val, nb: Val, gp: Val) -> Val {
    if (b >= nb) {
        gp
    } else {
        let insts = xa_air_blk_insts(al_vec_ref(blks, b));
        xa_air_opt_l_sl_fix_blks(blks, al_wrap((b + 1)), nb, xa_air_opt_l_sl_fix_insts(insts, 0, insts.len(), gp))
    }
}

/// Candidate descriptor `(list fn body-blk gp-m bits-insts)` for a straight-line pure helper, or nil.
// local
fn xa_air_opt_l_sl_cand_desc(fn_: Val) -> Val {
    let blks = xa_air_fn_blocks(fn_);
    let nb = blks.len();
    let vt = xa_air_fn_valtbl(fn_);
    if ((nb <= 0) ||
        (!mapp(xa_air_fn_blkidx(fn_))) ||
        (!mapp(vt)) ||
        (!(xa_air_fn_caps(fn_) == 0)) ||
        al_truthy(&(xa_air_opt_h_inline_fn_forbidden_attr_p(fn_))) ||
        (!(al_truthy(&(xa_air_opt_h_inline_params_ok_p(xa_air_fn_params(fn_), vt))))) ||
        (!(xa_list_len(xa_air_fn_rets(fn_)) == 1))) {
        None
    } else {
        let ep = xa_air_blk_params(blks[0]);
        let bps = (if ep.is_none() { xa_air_fn_params(fn_) } else { ep });
        let gp0 = xa_air_opt_l_sl_seed_param_fix(bps, HashMap::new());
        if al_eq(gp0, sym("reject")) {
            None
        } else {
            let r = xa_air_opt_l_sl_peel_guards(0, blks, xa_air_fn_blkidx(fn_), 8, gp0, None, None);
            if r.is_none() {
                None
            } else {
                vec![fn_, nth(0, r), nth(1, r), nth(2, r)]
            }
        }
    }
}

/// Index pure straight-line helpers (incl. guarded `ffi-export` helpers) by function name.
// local
fn xa_air_opt_l_sl_collect(fns: Val, m: Val) -> Val {
    if fns.is_none() {
        m
    } else {
        let d = xa_air_opt_l_sl_cand_desc(head(fns));
        xa_air_opt_l_sl_collect(tail(fns), (if d.is_none() { m } else { map_put(m, xa_air_fn_name(head(fns)).to_string(), d) }))
    }
}

/// Check that every caller argument's type in `caller-vt` matches its corresponding callee parameter type.
// local
fn xa_air_opt_l_sl_args_ty_ok_p(ps: Val, args: Val, caller_vt: Val) -> Val {
    if (ps.is_none() && args.is_none()) {
        true
    } else if (ps.is_none() || args.is_none()) {
        None
    } else {
        let aty = xa_air_v_op_type(head(args), caller_vt);
        if ((!aty.is_none()) && (aty.to_string() == xa_air_v_param_type(head(ps)).to_string())) {
            xa_air_opt_l_sl_args_ty_ok_p(tail(ps), tail(args), caller_vt)
        } else {
            None
        }
    }
}

/// Walk linear fixnum entry-guard prefix from `bid` in a caller; returns map of guarded parameter names (proven `fix` at every non-guard call site).
// local
fn xa_air_opt_l_sl_caller_guards(bid: Val, blks: Val, blkidx: Val, left: Val, gp_m: Val) -> Val {
    if (left <= 0) {
        gp_m
    } else {
        let g = xa_air_opt_l_sl_fix_guard(al_vec_ref(blks, bid), blks, blkidx);
        if g.is_none() {
            gp_m
        } else {
            xa_air_opt_l_sl_caller_guards(nth(1, g), blks, blkidx, al_wrap((left - 1)), map_put(gp_m, nth(0, g), true))
        }
    }
}

/// Check that every guarded or `(fix)`-annotated parameter in `gp-m` receives a caller argument proven `fix` in `caller-vt` or `caller-gp`.
// local
fn xa_air_opt_l_sl_args_fix_p(ps: Val, args: Val, gp_m: Val, caller_vt: Val, caller_gp: Val) -> Val {
    if (ps.is_none() || args.is_none()) {
        true
    } else if gp_m.contains_key(xa_air_v_param_name(head(ps))) {
        if (al_eq(xa_air_v_op_tag(head(args)), sym("var")) &&
            al_truthy(&({
                let anm = xa_air_v_op_arg1(head(args));
                if caller_gp.contains_key(anm) {
                    true
                } else {
                    xa_air_v_has_fact_p(xa_air_v_val_facts(anm, caller_vt), "fix")
                }
            }))) {
            xa_air_opt_l_sl_args_fix_p(tail(ps), tail(args), gp_m, caller_vt, caller_gp)
        } else {
            None
        }
    } else {
        xa_air_opt_l_sl_args_fix_p(tail(ps), tail(args), gp_m, caller_vt, caller_gp)
    }
}

/// Substitute one AIR operand through var-replacement map `sm` (var-name -> operand).
// local
fn xa_air_opt_l_sl_sub_op(o: Val, sm: Val) -> Val {
    let tg = xa_air_v_op_tag(o);
    if al_eq(tg, sym("var")) {
        let h = sm.get(xa_air_v_op_arg1(o));
        if h.is_none() {
            o
        } else {
            h
        }
    } else if al_eq(tg, sym("blk-ref")) {
        vec![sym("blk-ref"), nth(1, o), xa_air_opt_l_sl_sub_ops(nth(2, o), sm, None)]
    } else if (al_eq(tg, sym("sw-arm")) && pairp(nth(2, o)) && al_eq(head(nth(2, o)), sym("blk-ref"))) {
        let br = nth(2, o);
        vec![
            sym("sw-arm"),
            nth(1, o),
            vec![sym("blk-ref"), nth(1, br), xa_air_opt_l_sl_sub_ops(nth(2, br), sm, None)]
        ]
    } else {
        o
    }
}

/// Substitute an operand list through `sm`.
// local
fn xa_air_opt_l_sl_sub_ops(ops: Val, sm: Val, acc: Val) -> Val {
    if ops.is_none() {
        reverse(acc)
    } else {
        xa_air_opt_l_sl_sub_ops(tail(ops), sm, cons(xa_air_opt_l_sl_sub_op(head(ops), sm), acc))
    }
}

/// Seed parameter substitution map `p_i -> arg_i`.
// local
fn xa_air_opt_l_sl_bind_params(ps: Val, args: Val, sm: Val) -> Val {
    if (ps.is_none() || args.is_none()) {
        sm
    } else {
        xa_air_opt_l_sl_bind_params(tail(ps), tail(args), map_put(sm, xa_air_v_param_name(head(ps)), head(args)))
    }
}

/// Splice renamed callee instructions `i..n-1` onto `acc`, extending local rename map `lm`.
// local
fn xa_air_opt_l_sl_splice(cinsts: Val, i: Val, n: Val, pfx: Val, lm: Val, acc: Val) -> Val {
    if (i >= n) {
        cons(acc, lm)
    } else {
        let ins = al_vec_ref(cinsts, i);
        let d0 = head(xa_air_inst_dsts(ins));
        let onm = xa_air_v_dst_name(d0);
        let nnm = concat(pfx, onm);
        let nargs = xa_air_opt_l_sl_sub_ops(xa_air_inst_args(ins), lm, None);
        let nins = xa_air_mk_inst(
            vec![vec![nnm, xa_air_v_dst_type(d0)]],
            xa_air_inst_op(ins),
            nargs,
            xa_air_inst_facts(ins),
            xa_air_inst_src(ins),
            xa_air_inst_attrs(ins)
        );
        xa_air_opt_l_sl_splice(cinsts, al_wrap((i + 1)), n, pfx, map_put(lm, onm, vec![sym("var"), nnm]), cons(nins, acc))
    }
}

/// Splice renamed callee list instructions onto `acc`, extending local rename map `lm`.
// local
fn xa_air_opt_l_sl_splice_list(xs: Val, pfx: Val, lm: Val, acc: Val) -> Val {
    if xs.is_none() {
        cons(acc, lm)
    } else {
        let ins = head(xs);
        let d0 = head(xa_air_inst_dsts(ins));
        let onm = xa_air_v_dst_name(d0);
        let nnm = concat(pfx, onm);
        let nargs = xa_air_opt_l_sl_sub_ops(xa_air_inst_args(ins), lm, None);
        let nins = xa_air_mk_inst(
            vec![vec![nnm, xa_air_v_dst_type(d0)]],
            xa_air_inst_op(ins),
            nargs,
            xa_air_inst_facts(ins),
            xa_air_inst_src(ins),
            xa_air_inst_attrs(ins)
        );
        xa_air_opt_l_sl_splice_list(tail(xs), pfx, map_put(lm, onm, vec![sym("var"), nnm]), cons(nins, acc))
    }
}

/// True when no key in `ks` starts with string prefix `pfx`.
// local
fn xa_air_opt_l_sl_pfx_free_keys_p(ks: Val, pfx: Val, plen: Val) -> Val {
    if ks.is_none() {
        true
    } else if al_truthy(&({
        let k = head(ks);
        if stringp(k) {
            (if (k.len() >= plen) { string_eq_at(k, 0, pfx) } else { None })
        } else {
            None
        }
    })) {
        None
    } else {
        xa_air_opt_l_sl_pfx_free_keys_p(tail(ks), pfx, plen)
    }
}

/// Choose a fresh prefix `<base><k>_` guaranteed unused as a prefix of any SSA var or block label in `fn`.
// local
fn xa_air_opt_l_sl_fresh_pfx(base: Val, vks: Val, bks: Val, k: Val) -> Val {
    let pfx = concat(base, concat(k.to_string(), "_"));
    if (al_truthy(&(xa_air_opt_l_sl_pfx_free_keys_p(vks, pfx, pfx.len()))) &&
        al_truthy(&(xa_air_opt_l_sl_pfx_free_keys_p(bks, pfx, pfx.len())))) {
        pfx
    } else {
        xa_air_opt_l_sl_fresh_pfx(base, vks, bks, al_wrap((k + 1)))
    }
}

/// True when a direct `call`/`call.u` instruction has no attributes or ownership facts blocking AIR-L splicing.
// local
fn xa_air_opt_l_sl_call_attrs_ok_p(ins: Val, caller_vt: Val) -> Val {
    let attrs = xa_air_inst_attrs(ins);
    if al_truthy(&(xa_air_ipa_call_ok_p(ins, caller_vt))) {
        (
            (!(al_truthy(&(xa_air_v_has_attr_p(attrs, "abi"))))) &&
            (
                (!(al_truthy(&(xa_air_v_has_attr_p(attrs, "handler"))))) &&
                (!(al_truthy(&(xa_air_v_has_attr_p(attrs, "safepoint")))))
            )
        )
    } else {
        None
    }
}

/// True when any parameter in `ps` carries declared AIR facts that caller arguments must cover.
// local
fn xa_air_opt_l_sl_params_have_facts_p(ps: Val) -> Val {
    if ps.is_none() {
        None
    } else if (!xa_air_v_param_facts(head(ps)).is_none()) {
        true
    } else {
        xa_air_opt_l_sl_params_have_facts_p(tail(ps))
    }
}

/// Proven AIR facts for call-site argument `a`: `ll-arg-facts` plus `caller-gp` `"fix"` and fixnum `h.const` `(range k k)`.
// local
fn xa_air_opt_l_sl_arg_facts(a: Val, caller_vt: Val, caller_blks: Val, caller_gp: Val) -> Val {
    let fs0 = xa_air_opt_ll_arg_facts(a, caller_vt, caller_blks);
    let tg = xa_air_v_op_tag(a);
    if (!(al_eq(tg, sym("var")))) {
        fs0
    } else {
        let anm = xa_air_v_op_arg1(a);
        let fs1 = (if caller_gp.contains_key(anm) { xa_air_opt_facts_add(fs0, "fix") } else { fs0 });
        let ve = xa_air_v_val_entry(anm, caller_vt);
        let b = (if ve.is_none() { -1 } else { nth(3, ve) });
        let idx = (if ve.is_none() { -1 } else { nth(4, ve) });
        if (numberp(b) && (b >= 0) && numberp(idx) && (idx >= 0)) {
            let ins = al_vec_ref(xa_air_blk_insts(al_vec_ref(caller_blks, b)), idx);
            let op = xa_air_opt_licm_opstr(xa_air_inst_op(ins));
            let ias = xa_air_inst_args(ins);
            if ((op == "h.const") &&
                pairp(ias) &&
                al_eq(xa_air_v_op_tag(head(ias)), sym("imm-i")) &&
                numberp(xa_air_v_op_arg1(head(ias))) &&
                al_truthy(&(xa_air_l_fixnum_fits(xa_air_v_op_arg1(head(ias)))))) {
                let k = xa_air_v_op_arg1(head(ias));
                xa_air_opt_facts_add(xa_air_opt_facts_add(fs1, "fix"), vec!["range", k, k])
            } else {
                fs1
            }
        } else {
            fs1
        }
    }
}

/// Verify caller arguments cover every declared callee parameter fact (including `caller-gp` fixnum proofs).
// local
fn xa_air_opt_l_sl_pfs_ok_loop(bps: Val, cargs: Val, caller_vt: Val, caller_blks: Val, caller_gp: Val) -> Val {
    if (bps.is_none() && cargs.is_none()) {
        true
    } else if (bps.is_none() || cargs.is_none()) {
        None
    } else {
        let pfs = xa_air_v_param_facts(head(bps));
        if (pfs.is_none() ||
            al_truthy(&(xa_air_opt_licm_facts_sub_p(
                pfs,
                xa_air_opt_l_sl_arg_facts(head(cargs), caller_vt, caller_blks, caller_gp)
            )))) {
            xa_air_opt_l_sl_pfs_ok_loop(tail(bps), tail(cargs), caller_vt, caller_blks, caller_gp)
        } else {
            None
        }
    }
}

/// Verify caller arguments cover callee parameter facts (when any parameter declares facts).
// local
fn xa_air_opt_l_sl_pfs_ok_p(bps: Val, cargs: Val, caller_vt: Val, caller_blks: Val, caller_gp: Val) -> Val {
    if (!al_truthy(&(xa_air_opt_l_sl_params_have_facts_p(bps)))) {
        true
    } else {
        xa_air_opt_l_sl_pfs_ok_loop(bps, cargs, caller_vt, caller_blks, caller_gp)
    }
}

/// True when `need` destination facts on a call are covered by the callee's return operand or its substituted caller var.
// local
fn xa_air_opt_l_sl_ret_facts_ok_p(need: Val, rv_cal: Val, rv_sub: Val, callee_vt: Val, caller_vt: Val) -> Val {
    if need.is_none() {
        true
    } else if (al_eq(xa_air_v_op_tag(rv_cal), sym("var")) &&
        al_truthy(&(xa_air_opt_licm_facts_sub_p(need, xa_air_v_val_facts(xa_air_v_op_arg1(rv_cal), callee_vt))))) {
        true
    } else if (al_eq(xa_air_v_op_tag(rv_sub), sym("var")) &&
        al_truthy(&(xa_air_opt_licm_facts_sub_p(need, xa_air_v_val_facts(xa_air_v_op_arg1(rv_sub), caller_vt))))) {
        true
    } else {
        None
    }
}

/// Scan one block's instructions `i..n-1`, splicing calls to straight-line pure helpers in `cands`.
// local
fn xa_air_opt_l_sl_blk_insts(insts: Val, i: Val, n: Val, cands: Val, self_nm: Val, caller_vt: Val, caller_blks: Val, caller_gp0: Val, caller_gp: Val, compact_p: Val, pfx0: Val, sm: Val, cnt: Val, acc: Val, chg: Val) -> Val {
    if (i >= n) {
        vec![xa_air_list_to_vec(reverse(acc)), sm, cnt, chg]
    } else {
        let ins = al_vec_ref(insts, i);
        let op0 = xa_air_inst_op(ins);
        let op = (if stringp(op0) { op0 } else { op0.to_string() });
        let dsts = xa_air_inst_dsts(ins);
        let args = xa_air_inst_args(ins);
        let cal_nm = if (((op == "call") || (op == "call.u")) &&
                pairp(dsts) &&
                tail(dsts).is_none() &&
                pairp(args) &&
                al_truthy(&(xa_air_opt_l_sl_call_attrs_ok_p(ins, caller_vt)))) {
            xa_air_v_callee_name(args)
        } else {
            None
        };
        let desc = (if (stringp(cal_nm) && (!(cal_nm == self_nm))) { cands.get(cal_nm) } else { None });
        let callee = (if desc.is_none() { None } else { nth(0, desc) });
        let cargs = (if desc.is_none() { None } else { xa_air_opt_l_sl_sub_ops(tail(args), sm, None) });
        let bps = if desc.is_none() {
            None
        } else {
            {
                let cb0 = xa_air_fn_blocks(callee)[0];
                let ep = xa_air_blk_params(cb0);
                if ep.is_none() {
                    xa_air_fn_params(callee)
                } else {
                    ep
                }
            }
        };
        let body_b = (if desc.is_none() { None } else { nth(1, desc) });
        let rv0 = (if body_b.is_none() { None } else { xa_air_opt_l_ic_ret1(body_b) });
        let need_f = xa_air_inst_facts(ins);
        let use_gp = if (al_truthy(&(compact_p)) && (!desc.is_none()) && pairp(nth(3, desc))) {
            caller_gp0
        } else {
            caller_gp
        };
        if ((!desc.is_none()) &&
            (xa_list_len(cargs) == xa_list_len(bps)) &&
            (xa_air_v_dst_type(head(dsts)).to_string() == head(xa_air_fn_rets(callee)).to_string()) &&
            al_truthy(&(xa_air_opt_l_sl_args_ty_ok_p(bps, tail(args), caller_vt))) &&
            al_truthy(&(xa_air_opt_l_sl_args_fix_p(bps, cargs, nth(2, desc), caller_vt, use_gp))) &&
            al_truthy(&(xa_air_opt_l_sl_pfs_ok_p(bps, cargs, caller_vt, caller_blks, use_gp))) &&
            al_truthy(&(xa_air_opt_l_sl_ret_facts_ok_p(need_f, rv0, xa_air_opt_l_sl_sub_op(rv0, xa_air_opt_l_sl_bind_params(bps, cargs, HashMap::new())), xa_air_fn_valtbl(callee), caller_vt)))) {
            let lm0 = xa_air_opt_l_sl_bind_params(bps, cargs, HashMap::new());
            let pfx = concat(pfx0, concat(cnt.to_string(), "_"));
            let sp0 = xa_air_opt_l_sl_splice_list(nth(3, desc), pfx, lm0, acc);
            let sp = xa_air_opt_l_sl_splice(xa_air_blk_insts(body_b), 0, xa_air_blk_insts(body_b).len(), pfx, tail(sp0), head(sp0));
            let rv = xa_air_opt_l_sl_sub_op(rv0, tail(sp));
            if al_eq(xa_air_v_op_tag(rv), sym("var")) {
                xa_air_opt_l_sl_blk_insts(insts, al_wrap((i + 1)), n, cands, self_nm, caller_vt, caller_blks, caller_gp0, caller_gp, compact_p, pfx0, map_put(sm, xa_air_v_dst_name(head(dsts)), rv), al_wrap((cnt + 1)), head(sp), true)
            } else {
                let nins = if (sm.len() == 0) {
                    ins
                } else {
                    xa_air_mk_inst(
                        dsts,
                        op0,
                        xa_air_opt_l_sl_sub_ops(args, sm, None),
                        need_f,
                        xa_air_inst_src(ins),
                        xa_air_inst_attrs(ins)
                    )
                };
                xa_air_opt_l_sl_blk_insts(insts, al_wrap((i + 1)), n, cands, self_nm, caller_vt, caller_blks, caller_gp0, caller_gp, compact_p, pfx0, sm, cnt, cons(nins, acc), chg)
            }
        } else {
            let nins = if (sm.len() == 0) {
                ins
            } else {
                xa_air_mk_inst(
                    dsts,
                    op0,
                    xa_air_opt_l_sl_sub_ops(args, sm, None),
                    need_f,
                    xa_air_inst_src(ins),
                    xa_air_inst_attrs(ins)
                )
            };
            xa_air_opt_l_sl_blk_insts(insts, al_wrap((i + 1)), n, cands, self_nm, caller_vt, caller_blks, caller_gp0, caller_gp, compact_p, pfx0, sm, cnt, cons(nins, acc), chg)
        }
    }
}

/// Apply accumulated substitution `sm` across all blocks of `fn` when any splice occurred.
// local
fn xa_air_opt_l_sl_apply_sm(blocks: Val, b: Val, nb: Val, sm: Val, acc: Val) -> Val {
    if (b >= nb) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let ni = insts.len();
        let ninsts = xa_air_opt_l_sl_apply_insts(insts, 0, ni, sm, None);
        let tm = xa_air_blk_term(blk);
        let ntm = if tm.is_none() {
            None
        } else {
            xa_air_mk_term(
                xa_air_term_op(tm),
                xa_air_opt_l_sl_sub_ops(xa_air_term_args(tm), sm, None),
                xa_air_term_src(tm),
                xa_air_term_attrs(tm)
            )
        };
        xa_air_opt_l_sl_apply_sm(blocks, al_wrap((b + 1)), nb, sm, cons(
            xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                ninsts,
                ntm,
                xa_air_blk_attrs(blk)
            ),
            acc
        ))
    }
}

/// Helper for `xa-air-opt-l-sl-apply-sm` over one block's instructions.
// local
fn xa_air_opt_l_sl_apply_insts(insts: Val, i: Val, n: Val, sm: Val, acc: Val) -> Val {
    if (i >= n) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let ins = al_vec_ref(insts, i);
        xa_air_opt_l_sl_apply_insts(insts, al_wrap((i + 1)), n, sm, cons(
            xa_air_mk_inst(
                xa_air_inst_dsts(ins),
                xa_air_inst_op(ins),
                xa_air_opt_l_sl_sub_ops(xa_air_inst_args(ins), sm, None),
                xa_air_inst_facts(ins),
                xa_air_inst_src(ins),
                xa_air_inst_attrs(ins)
            ),
            acc
        ))
    }
}

/// Inline a plain `tailcall`/`tailcall.u` terminator (no `ret-guard`/ABI/handler attrs) into `blk` if its callee is in `cands`.
// local
fn xa_air_opt_l_sl_try_tail(blk: Val, cands: Val, self_nm: Val, caller_vt: Val, caller_blks: Val, caller_gp0: Val, caller_gp: Val, compact_p: Val, caller_ret: Val, pfx0: Val, sm: Val, cnt: Val) -> Val {
    let tm = xa_air_blk_term(blk);
    let top = if tm.is_none() {
        ""
    } else {
        {
            let o = xa_air_term_op(tm);
            if stringp(o) {
                o
            } else {
                o.to_string()
            }
        }
    };
    let targs = (if tm.is_none() { None } else { xa_air_term_args(tm) });
    if (!(((top == "tailcall") || (top == "tailcall.u")) &&
        xa_air_term_attrs(tm).is_none() &&
        pairp(targs) &&
        stringp(caller_ret))) {
        None
    } else {
        let cal_nm = xa_air_v_callee_name(targs);
        let desc = (if (stringp(cal_nm) && (!(cal_nm == self_nm))) { cands.get(cal_nm) } else { None });
        let callee = (if desc.is_none() { None } else { nth(0, desc) });
        let cargs = (if desc.is_none() { None } else { xa_air_opt_l_sl_sub_ops(tail(targs), sm, None) });
        let bps = if desc.is_none() {
            None
        } else {
            {
                let cb0 = xa_air_fn_blocks(callee)[0];
                let ep = xa_air_blk_params(cb0);
                if ep.is_none() {
                    xa_air_fn_params(callee)
                } else {
                    ep
                }
            }
        };
        let use_gp = if (al_truthy(&(compact_p)) && (!desc.is_none()) && pairp(nth(3, desc))) {
            caller_gp0
        } else {
            caller_gp
        };
        if ((!desc.is_none()) &&
            (xa_list_len(cargs) == xa_list_len(bps)) &&
            (caller_ret == head(xa_air_fn_rets(callee)).to_string()) &&
            al_truthy(&(xa_air_opt_l_sl_args_ty_ok_p(bps, tail(targs), caller_vt))) &&
            al_truthy(&(xa_air_opt_l_sl_args_fix_p(bps, cargs, nth(2, desc), caller_vt, use_gp))) &&
            al_truthy(&(xa_air_opt_l_sl_pfs_ok_p(bps, cargs, caller_vt, caller_blks, use_gp)))) {
            let body_b = nth(1, desc);
            let lm0 = xa_air_opt_l_sl_bind_params(bps, cargs, HashMap::new());
            let pfx = concat(pfx0, concat(cnt.to_string(), "_"));
            let cur_i = xa_air_blk_insts(blk);
            let acc0 = xa_air_opt_l_ic_push_vec(cur_i, 0, cur_i.len(), None);
            let sp0 = xa_air_opt_l_sl_splice_list(nth(3, desc), pfx, lm0, acc0);
            let sp = xa_air_opt_l_sl_splice(xa_air_blk_insts(body_b), 0, xa_air_blk_insts(body_b).len(), pfx, tail(sp0), head(sp0));
            let rv = xa_air_opt_l_sl_sub_op(xa_air_opt_l_ic_ret1(body_b), tail(sp));
            let nblk = xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                xa_air_list_to_vec(reverse(head(sp))),
                xa_air_mk_term("ret", vec![rv], xa_air_term_src(tm), None),
                xa_air_blk_attrs(blk)
            );
            vec![nblk, al_wrap((cnt + 1)), true]
        } else {
            None
        }
    }
}

/// Transitively resolve variable substitution chain `sm` (so out-of-order block vectors `[entry, use, def]` never leave dangling deleted defs).
// local
fn xa_air_opt_l_sl_res_op(o: Val, sm: Val, left: Val) -> Val {
    if (!(al_eq(xa_air_v_op_tag(o), sym("var")))) {
        o
    } else {
        let h = sm.get(xa_air_v_op_arg1(o));
        if h.is_none() {
            o
        } else if (left <= 0) {
            None
        } else {
            xa_air_opt_l_sl_res_op(h, sm, al_wrap((left - 1)))
        }
    }
}

/// Flatten `sm` so every mapped key resolves directly to its final non-deleted operand.
// local
fn xa_air_opt_l_sl_flatten_sm(ks: Val, sm: Val, lim: Val, out: Val) -> Val {
    if ks.is_none() {
        out
    } else {
        let rv = xa_air_opt_l_sl_res_op(sm.get(head(ks)), sm, lim);
        if rv.is_none() {
            None
        } else {
            xa_air_opt_l_sl_flatten_sm(tail(ks), sm, lim, map_put(out, head(ks), rv))
        }
    }
}

/// Inline straight-line pure-ALU helpers across one caller function, then run demanded-mask cleanup.
// local
fn xa_air_opt_l_sl_inline_fn(fn_: Val, cands: Val) -> Val {
    if ((!(al_truthy(&(xa_air_v_has_attr_p(xa_air_fn_attrs(fn_), "loop-opt"))))) ||
        (!mapp(xa_air_fn_valtbl(fn_))) ||
        (!mapp(xa_air_fn_blkidx(fn_)))) {
        fn_
    } else {
        let blks = xa_air_fn_blocks(fn_);
        let nb = blks.len();
        let self_nm = xa_air_fn_name(fn_).to_string();
        let caller_vt = xa_air_fn_valtbl(fn_);
        let caller_bi = xa_air_fn_blkidx(fn_);
        let compact_p = xa_air_v_has_attr_p(xa_air_fn_attrs(fn_), "wasm-compact");
        let caller_gp0 = if (nb > 0) {
            xa_air_opt_l_sl_caller_guards(0, blks, caller_bi, 8, HashMap::new())
        } else {
            HashMap::new()
        };
        let caller_gp = xa_air_opt_l_sl_fix_blks(blks, 0, nb, caller_gp0);
        let rets = xa_air_fn_rets(fn_);
        let caller_ret = (if (pairp(rets) && tail(rets).is_none()) { head(rets).to_string() } else { None });
        let pfx0 = xa_air_opt_l_sl_fresh_pfx("_sl", map_keys(caller_vt), map_keys(caller_bi), 0);
        let r = xa_air_opt_l_sl_blks(blks, 0, nb, cands, self_nm, caller_vt, caller_gp0, caller_gp, compact_p, caller_ret, pfx0, HashMap::new(), 0, None, None);
        if (nth(2, r)).is_none() {
            fn_
        } else {
            let b1 = xa_air_list_to_vec(reverse(nth(0, r)));
            let sm0 = nth(1, r);
            let sm_n = sm0.len();
            let sm1 = if (sm_n == 0) {
                sm0
            } else {
                xa_air_opt_l_sl_flatten_sm(map_keys(sm0), sm0, al_wrap((sm_n + 1)), HashMap::new())
            };
            if sm1.is_none() {
                fn_
            } else {
                let b2 = (if (sm_n == 0) { b1 } else { xa_air_opt_l_sl_apply_sm(b1, 0, nb, sm1, None) });
                xa_air_opt_l_demanded_mask_fn(xa_air_opt_l_fn_core(xa_air_opt_rebuild_fn_bi(fn_, b2, caller_bi)))
            }
        }
    }
}

/// Loop over blocks `b..nb-1` splicing calls and tailcalls to straight-line pure helpers.
// local
fn xa_air_opt_l_sl_blks(blks: Val, b: Val, nb: Val, cands: Val, self_nm: Val, caller_vt: Val, caller_gp0: Val, caller_gp: Val, compact_p: Val, caller_ret: Val, pfx0: Val, sm: Val, cnt: Val, acc: Val, chg: Val) -> Val {
    if (b >= nb) {
        vec![acc, sm, chg]
    } else {
        let blk = al_vec_ref(blks, b);
        let r = xa_air_opt_l_sl_blk_insts(xa_air_blk_insts(blk), 0, xa_air_blk_insts(blk).len(), cands, self_nm, caller_vt, blks, caller_gp0, caller_gp, compact_p, pfx0, sm, cnt, None, None);
        let nblk0 = xa_air_mk_blk(
            xa_air_blk_id(blk),
            xa_air_blk_name(blk),
            xa_air_blk_params(blk),
            nth(0, r),
            xa_air_blk_term(blk),
            xa_air_blk_attrs(blk)
        );
        let tr = xa_air_opt_l_sl_try_tail(nblk0, cands, self_nm, caller_vt, blks, caller_gp0, caller_gp, compact_p, caller_ret, pfx0, nth(1, r), nth(2, r));
        let nblk = (if tr.is_none() { nblk0 } else { nth(0, tr) });
        let cnt1 = (if tr.is_none() { nth(2, r) } else { nth(1, tr) });
        let chg1 = (if al_truthy(&(chg)) { chg } else { al_or(nth(3, r), || (!tr.is_none())) });
        xa_air_opt_l_sl_blks(blks, al_wrap((b + 1)), nb, cands, self_nm, caller_vt, caller_gp0, caller_gp, compact_p, caller_ret, pfx0, nth(1, r), cnt1, cons(nblk, acc), chg1)
    }
}

/// One sweep of straight-line pure-ALU helper inlining across `fns`; returns `(fns1 . changed)`.
// local
fn xa_air_opt_l_sl_mod_sweep(fns: Val, cands: Val, acc: Val, chg: Val) -> Val {
    if fns.is_none() {
        cons(reverse(acc), chg)
    } else {
        let f0 = head(fns);
        let f1 = xa_air_opt_l_sl_inline_fn(f0, cands);
        xa_air_opt_l_sl_mod_sweep(tail(fns), cands, cons(f1, acc), (if al_truthy(&(chg)) { chg } else { (!(al_eq(f1, f0))) }))
    }
}

/// Verify all blocks `bi..nb-1` of a pure-scalar loop candidate contain only pure ALU ops, plain/fix params, and `jump`/`br`/`ret1` terms.
// local
fn xa_air_opt_l_sl_loop_blks_ok_p(blks: Val, bi: Val, nb: Val, tot: Val, max_ins: Val) -> Val {
    if (bi >= nb) {
        (tot <= max_ins)
    } else {
        let blk = al_vec_ref(blks, bi);
        let insts = xa_air_blk_insts(blk);
        let ni = insts.len();
        let tm = xa_air_blk_term(blk);
        let top = if tm.is_none() {
            ""
        } else {
            {
                let o = xa_air_term_op(tm);
                if stringp(o) {
                    o
                } else {
                    o.to_string()
                }
            }
        };
        let targs = (if tm.is_none() { None } else { xa_air_term_args(tm) });
        let tok = (
            ((top == "ret") && (pairp(targs) && tail(targs).is_none())) ||
            (
                (
                    (top == "jump") &&
                    (pairp(targs) && (tail(targs).is_none() && al_eq(xa_air_v_op_tag(head(targs)), sym("blk-ref"))))
                ) ||
                (
                    (top == "br") &&
                    (
                        (xa_list_len(targs) == 3) &&
                        (
                            al_eq(xa_air_v_op_tag(nth(1, targs)), sym("blk-ref")) &&
                            al_eq(xa_air_v_op_tag(nth(2, targs)), sym("blk-ref"))
                        )
                    )
                )
            )
        );
        if (al_truthy(&(tok)) &&
            al_truthy(&(xa_air_opt_l_ic_arm_ok_p(insts, 0, ni))) &&
            al_truthy(&(xa_air_opt_l_sl_params_fix_only_p(xa_air_blk_params(blk)))) &&
            (!(al_truthy(&(xa_air_opt_tags_has_p(xa_air_blk_attrs(blk), "handler")))))) {
            xa_air_opt_l_sl_loop_blks_ok_p(blks, al_wrap((bi + 1)), nb, al_wrap((tot + ni)), max_ins)
        } else {
            None
        }
    }
}

/// Increment call-site count for `nm` in `cm`.
// local
fn xa_air_opt_l_sl_cc_inc(cm: Val, nm: Val) -> Val {
    if (!stringp(nm)) {
        cm
    } else {
        let v = cm.get(nm);
        map_put(cm, nm, (if v.is_none() { 1 } else { al_wrap((v + 1)) }))
    }
}

/// Count direct calls across `insts[i..n-1]`.
// local
fn xa_air_opt_l_sl_cc_insts(insts: Val, i: Val, n: Val, cm: Val) -> Val {
    if (i >= n) {
        cm
    } else {
        let ins = al_vec_ref(insts, i);
        let op0 = xa_air_inst_op(ins);
        let op = (if stringp(op0) { op0 } else { op0.to_string() });
        let cm1 = if ((op == "call") || (op == "call.u")) {
            xa_air_opt_l_sl_cc_inc(cm, xa_air_v_callee_name(xa_air_inst_args(ins)))
        } else {
            cm
        };
        xa_air_opt_l_sl_cc_insts(insts, al_wrap((i + 1)), n, cm1)
    }
}

/// Count direct calls and tailcalls across `blks[b..nb-1]`.
// local
fn xa_air_opt_l_sl_cc_blks(blks: Val, b: Val, nb: Val, cm: Val) -> Val {
    if (b >= nb) {
        cm
    } else {
        let blk = al_vec_ref(blks, b);
        let insts = xa_air_blk_insts(blk);
        let cm1 = xa_air_opt_l_sl_cc_insts(insts, 0, insts.len(), cm);
        let tm = xa_air_blk_term(blk);
        let top = if tm.is_none() {
            ""
        } else {
            {
                let o = xa_air_term_op(tm);
                if stringp(o) {
                    o
                } else {
                    o.to_string()
                }
            }
        };
        let cm2 = if ((top == "tailcall") || (top == "tailcall.u")) {
            xa_air_opt_l_sl_cc_inc(cm1, xa_air_v_callee_name(xa_air_term_args(tm)))
        } else {
            cm1
        };
        xa_air_opt_l_sl_cc_blks(blks, al_wrap((b + 1)), nb, cm2)
    }
}

/// Count total direct call/tailcall sites per callee across `fns`.
// local
fn xa_air_opt_l_sl_call_counts(fns: Val, cm: Val) -> Val {
    if fns.is_none() {
        cm
    } else {
        let blks = xa_air_fn_blocks(head(fns));
        xa_air_opt_l_sl_call_counts(tail(fns), xa_air_opt_l_sl_cc_blks(blks, 0, blks.len(), cm))
    }
}

/// Collect pure-scalar multi-block loop helpers for tail/single-site splicing (`<= 36` blks for single-site, `<= 16` otherwise).
// local
fn xa_air_opt_l_sl_loop_collect(fns: Val, cc: Val, m: Val) -> Val {
    if fns.is_none() {
        m
    } else {
        let f = head(fns);
        let nm = xa_air_fn_name(f).to_string();
        let blks = xa_air_fn_blocks(f);
        let nb = blks.len();
        let at = xa_air_fn_attrs(f);
        let vt = xa_air_fn_valtbl(f);
        let cnt = {
            let v = cc.get(nm);
            if v.is_none() {
                0
            } else {
                v
            }
        };
        let single_p = (cnt == 1);
        let max_b = (if al_truthy(&(single_p)) { 36 } else { 16 });
        let max_i = (if al_truthy(&(single_p)) { 280 } else { 140 });
        let bps = (if (nb <= 0) { None } else { xa_air_opt_l_sl_callee_bps(f) });
        let gp_m = (if (nb >= 2) { xa_air_opt_l_sl_seed_param_fix(bps, HashMap::new()) } else { sym("reject") });
        let ok = if (nb >= 2) {
            if (nb <= max_b) {
                if mapp(vt) {
                    if (!(al_eq(gp_m, sym("reject")))) {
                        if (xa_air_fn_caps(f) == 0) {
                            if (!al_truthy(&(xa_air_opt_h_inline_fn_forbidden_attr_p(f)))) {
                                if (!(al_truthy(&(xa_air_v_has_attr_p(at, "ffi-export"))))) {
                                    if al_truthy(&(xa_air_opt_h_inline_params_ok_p(xa_air_fn_params(f), vt))) {
                                        if (xa_list_len(xa_air_fn_rets(f)) == 1) {
                                            xa_air_opt_l_sl_loop_blks_ok_p(blks, 0, nb, 0, max_i)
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
        xa_air_opt_l_sl_loop_collect(tail(fns), cc, (if al_truthy(&(ok)) { map_put(m, nm, vec![f, single_p, bps, gp_m]) } else { m }))
    }
}

/// Prefix block-ref target names (with disjoint `"b_"` namespace) and SSA var names across an operand for loop splicing.
// local
fn xa_air_opt_l_sl_ren_op(o: Val, pfx: Val) -> Val {
    let tg = xa_air_v_op_tag(o);
    if al_eq(tg, sym("var")) {
        vec![sym("var"), concat(pfx, xa_air_v_op_arg1(o))]
    } else if al_eq(tg, sym("blk-ref")) {
        vec![
            sym("blk-ref"),
            concat(pfx, concat("b_", nth(1, o))),
            xa_air_opt_l_sl_ren_ops(nth(2, o), pfx, None)
        ]
    } else {
        o
    }
}

/// Prefix all operands in `ops` with `pfx`.
// local
fn xa_air_opt_l_sl_ren_ops(ops: Val, pfx: Val, acc: Val) -> Val {
    if ops.is_none() {
        reverse(acc)
    } else {
        xa_air_opt_l_sl_ren_ops(tail(ops), pfx, cons(xa_air_opt_l_sl_ren_op(head(ops), pfx), acc))
    }
}

/// Prefix all parameter names in `ps` with `pfx`, preserving only verified `"fix"` facts (never unverified `(range ...)`).
// local
fn xa_air_opt_l_sl_ren_params(ps: Val, pfx: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else {
        let p = head(ps);
        let nnm = concat(pfx, xa_air_v_param_name(p));
        let ty = xa_air_v_param_type(p);
        let fs = xa_air_v_param_facts(p);
        let np = if al_truthy(&(xa_air_v_has_fact_p(fs, "fix"))) {
            vec![nnm, ty, vec!["fix"]]
        } else {
            vec![nnm, ty]
        };
        xa_air_opt_l_sl_ren_params(tail(ps), pfx, cons(np, acc))
    }
}

/// Prefix dst names and operand names across `insts[i..n-1]`.
// local
fn xa_air_opt_l_sl_ren_insts(insts: Val, i: Val, n: Val, pfx: Val, acc: Val) -> Val {
    if (i >= n) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let ins = al_vec_ref(insts, i);
        let d0 = head(xa_air_inst_dsts(ins));
        let nins = xa_air_mk_inst(
            vec![vec![concat(pfx, xa_air_v_dst_name(d0)), xa_air_v_dst_type(d0)]],
            xa_air_inst_op(ins),
            xa_air_opt_l_sl_ren_ops(xa_air_inst_args(ins), pfx, None),
            xa_air_inst_facts(ins),
            xa_air_inst_src(ins),
            xa_air_inst_attrs(ins)
        );
        xa_air_opt_l_sl_ren_insts(insts, al_wrap((i + 1)), n, pfx, cons(nins, acc))
    }
}

/// Clone callee blocks `bi..nb-1` with prefix `pfx` and IDs from `next-id`; if `ret-cont` is non-nil, rewrite `ret v` -> `jump ret-cont v`.
// local
fn xa_air_opt_l_sl_clone_loop_blks(cblks: Val, bi: Val, nb: Val, pfx: Val, fn_ps: Val, ret_cont: Val, next_id: Val, acc: Val) -> Val {
    if (bi >= nb) {
        reverse(acc)
    } else {
        let b = al_vec_ref(cblks, bi);
        let bps0 = (if ((bi == 0) && xa_air_blk_params(b).is_none()) { fn_ps } else { xa_air_blk_params(b) });
        let nbps = xa_air_opt_l_sl_ren_params(bps0, pfx, None);
        let ninsts = xa_air_opt_l_sl_ren_insts(xa_air_blk_insts(b), 0, xa_air_blk_insts(b).len(), pfx, None);
        let tm = xa_air_blk_term(b);
        let top0 = xa_air_term_op(tm);
        let top = (if stringp(top0) { top0 } else { top0.to_string() });
        let rargs = xa_air_opt_l_sl_ren_ops(xa_air_term_args(tm), pfx, None);
        let ntm = if (stringp(ret_cont) && (top == "ret")) {
            xa_air_mk_term("jump", vec![vec![sym("blk-ref"), ret_cont, rargs]], xa_air_term_src(tm), None)
        } else {
            xa_air_mk_term(top0, rargs, xa_air_term_src(tm), xa_air_term_attrs(tm))
        };
        let nb1 = xa_air_mk_blk(
            next_id,
            concat(pfx, concat("b_", xa_air_blk_name(b))),
            nbps,
            ninsts,
            ntm,
            xa_air_blk_attrs(b)
        );
        xa_air_opt_l_sl_clone_loop_blks(cblks, al_wrap((bi + 1)), nb, pfx, fn_ps, ret_cont, al_wrap((next_id + 1)), cons(nb1, acc))
    }
}

/// Copy slice `insts[i..end-1]` into a vector.
// local
fn xa_air_opt_l_sl_slice_insts(insts: Val, i: Val, end: Val, acc: Val) -> Val {
    if (i >= end) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        xa_air_opt_l_sl_slice_insts(insts, al_wrap((i + 1)), end, cons(al_vec_ref(insts, i), acc))
    }
}

/// True when any instruction in `insts[i..n-1]` opens/closes a catch/arena region or is an `h.case`.
// local
fn xa_air_opt_l_sl_insts_region_p(insts: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else if al_truthy(&({
        let o = xa_air_inst_op(al_vec_ref(insts, i));
        let s = (if stringp(o) { o } else { o.to_string() });
        if (s == "h.case") {
            true
        } else {
            al_or(string_eq_at(s, 0, "h.catch"), || string_eq_at(s, 0, "h.arena"))
        }
    })) {
        true
    } else {
        xa_air_opt_l_sl_insts_region_p(insts, al_wrap((i + 1)), n)
    }
}

/// True when any block in `blks[b..nb-1]` contains a catch/arena region or `h.case` instruction.
// local
fn xa_air_opt_l_sl_has_region_p(blks: Val, b: Val, nb: Val) -> Val {
    if (b >= nb) {
        None
    } else {
        let insts = xa_air_blk_insts(al_vec_ref(blks, b));
        if al_truthy(&(xa_air_opt_l_sl_insts_region_p(insts, 0, insts.len()))) {
            true
        } else {
            xa_air_opt_l_sl_has_region_p(blks, al_wrap((b + 1)), nb)
        }
    }
}

/// Return entry block parameters of `callee`, falling back to function-level parameters when entry block omits them.
// local
fn xa_air_opt_l_sl_callee_bps(callee: Val) -> Val {
    let ep = xa_air_blk_params(xa_air_fn_blocks(callee)[0]);
    if ep.is_none() {
        xa_air_fn_params(callee)
    } else {
        ep
    }
}

/// Verify every `ret` operand across `cblks[bi..cnb-1]` covers `need` facts after `ren-params` cloning.
// local
fn xa_air_opt_l_sl_loop_rets_ok_p(cblks: Val, bi: Val, cnb: Val, callee_vt: Val, need: Val) -> Val {
    if (need.is_none() || (bi >= cnb)) {
        true
    } else {
        let rv = xa_air_opt_l_ic_ret1(al_vec_ref(cblks, bi));
        if rv.is_none() {
            xa_air_opt_l_sl_loop_rets_ok_p(cblks, al_wrap((bi + 1)), cnb, callee_vt, need)
        } else if al_eq(xa_air_v_op_tag(rv), sym("var")) {
            let ve = xa_air_v_val_entry(xa_air_v_op_arg1(rv), callee_vt);
            let fs = (if ve.is_none() { None } else { nth(2, ve) });
            let idx = (if ve.is_none() { -1 } else { nth(4, ve) });
            let pfs = (if (numberp(idx) && (idx >= 0)) { fs } else { (if al_truthy(&(xa_air_v_has_fact_p(fs, "fix"))) { vec!["fix"] } else { None }) });
            if al_truthy(&(xa_air_opt_licm_facts_sub_p(need, pfs))) {
                xa_air_opt_l_sl_loop_rets_ok_p(cblks, al_wrap((bi + 1)), cnb, callee_vt, need)
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Find the first non-tail `(call (sym single-site-loop) ...)` in `insts[i..n-1]`; returns `(list i callee dst args facts)` or nil.
// local
fn xa_air_opt_l_sl_find_nt_loop(insts: Val, i: Val, n: Val, lcands: Val, self_nm: Val, caller_vt: Val, caller_blks: Val, caller_gp: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let ins = al_vec_ref(insts, i);
        let op0 = xa_air_inst_op(ins);
        let op = (if stringp(op0) { op0 } else { op0.to_string() });
        let dsts = xa_air_inst_dsts(ins);
        let args = xa_air_inst_args(ins);
        if (((op == "call") || (op == "call.u")) &&
            pairp(dsts) &&
            tail(dsts).is_none() &&
            pairp(args) &&
            al_truthy(&(xa_air_opt_l_sl_call_attrs_ok_p(ins, caller_vt)))) {
            let cnm = xa_air_v_callee_name(args);
            let ent = (if (stringp(cnm) && (!(cnm == self_nm))) { lcands.get(cnm) } else { None });
            let d0 = head(dsts);
            if (pairp(ent) &&
                (!(nth(1, ent)).is_none()) &&
                al_truthy(&({
                    let cfn = nth(0, ent);
                    let bps = nth(2, ent);
                    let gp_m = nth(3, ent);
                    let cblks = xa_air_fn_blocks(cfn);
                    if (xa_list_len(tail(args)) == xa_list_len(bps)) {
                        if (xa_air_v_dst_type(d0).to_string() == head(xa_air_fn_rets(cfn)).to_string()) {
                            if al_truthy(&(xa_air_opt_l_sl_args_ty_ok_p(bps, tail(args), caller_vt))) {
                                if al_truthy(&(xa_air_opt_l_sl_args_fix_p(bps, tail(args), gp_m, caller_vt, caller_gp))) {
                                    if al_truthy(&(xa_air_opt_l_sl_pfs_ok_p(bps, tail(args), caller_vt, caller_blks, caller_gp))) {
                                        xa_air_opt_l_sl_loop_rets_ok_p(cblks, 0, cblks.len(), xa_air_fn_valtbl(cfn), xa_air_inst_facts(ins))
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
                }))) {
                vec![i, nth(0, ent), d0, tail(args), xa_air_inst_facts(ins)]
            } else {
                xa_air_opt_l_sl_find_nt_loop(insts, al_wrap((i + 1)), n, lcands, self_nm, caller_vt, caller_blks, caller_gp)
            }
        } else {
            xa_air_opt_l_sl_find_nt_loop(insts, al_wrap((i + 1)), n, lcands, self_nm, caller_vt, caller_blks, caller_gp)
        }
    }
}

/// Merge effects of all spliced cyclic callees in `cfns` onto `fn` (including `div` bit 64 unless `fn` is `total`).
// local
fn xa_air_opt_l_sl_merge_effs(fn_: Val, cfns: Val) -> Val {
    if cfns.is_none() {
        fn_
    } else {
        xa_air_opt_l_sl_merge_effs(xa_air_opt_ll_merge_eff(fn_, head(cfns)), tail(cfns))
    }
}

/// Splice pure-scalar multi-block loop tailcalls and single-site non-tail loop calls into `fn`.
// local
fn xa_air_opt_l_sl_tail_loop_fn(fn_: Val, lcands: Val) -> Val {
    let blks = xa_air_fn_blocks(fn_);
    let nb = blks.len();
    if ((!(al_truthy(&(xa_air_v_has_attr_p(xa_air_fn_attrs(fn_), "loop-opt"))))) ||
        (!mapp(xa_air_fn_valtbl(fn_))) ||
        (!mapp(xa_air_fn_blkidx(fn_))) ||
        (nb > 56) ||
        al_truthy(&(xa_air_opt_has_handler_p(blks, 0, nb))) ||
        al_truthy(&(xa_air_opt_l_sl_has_region_p(blks, 0, nb)))) {
        fn_
    } else {
        let self_nm = xa_air_fn_name(fn_).to_string();
        let caller_vt = xa_air_fn_valtbl(fn_);
        let caller_bi = xa_air_fn_blkidx(fn_);
        let caller_gp = xa_air_opt_l_sl_fix_blks(blks, 0, nb, if (nb > 0) {
            xa_air_opt_l_sl_caller_guards(0, blks, caller_bi, 8, HashMap::new())
        } else {
            HashMap::new()
        });
        let rets = xa_air_fn_rets(fn_);
        let cret = (if (pairp(rets) && tail(rets).is_none()) { head(rets).to_string() } else { None });
        let pfx0 = xa_air_opt_l_sl_fresh_pfx("_lp", map_keys(caller_vt), map_keys(caller_bi), 0);
        let r = xa_air_opt_l_sl_tl_scan(blks, 0, nb, lcands, self_nm, caller_vt, caller_gp, cret, pfx0, nb, 0, None, None, None);
        if (nth(2, r)).is_none() {
            fn_
        } else {
            let all_b = xa_air_list_to_vec(xa_append_fast(reverse(nth(0, r)), nth(1, r)));
            let fn1 = xa_air_opt_l_sl_merge_effs(xa_air_opt_rebuild_fn(fn_, all_b), nth(2, r));
            xa_air_opt_l_demanded_mask_fn(xa_air_opt_l_fn_core(fn1))
        }
    }
}

/// Scan blocks `b..nb-1` for single-site non-tail loop calls or plain tailcall loops; returns `(list upd-blks-rev appended-blks-fwd spliced-callees)`.
// local
fn xa_air_opt_l_sl_tl_scan(blks: Val, b: Val, nb: Val, lcands: Val, self_nm: Val, caller_vt: Val, caller_gp: Val, cret: Val, pfx0: Val, next_id: Val, cnt: Val, bacc: Val, app_acc: Val, cfns: Val) -> Val {
    if (b >= nb) {
        vec![bacc, app_acc, cfns]
    } else {
        let blk = al_vec_ref(blks, b);
        let insts = xa_air_blk_insts(blk);
        let ni = insts.len();
        let nt = if (next_id < 60) {
            xa_air_opt_l_sl_find_nt_loop(insts, 0, ni, lcands, self_nm, caller_vt, blks, caller_gp)
        } else {
            None
        };
        if (!nt.is_none()) {
            let ci = nth(0, nt);
            let callee = nth(1, nt);
            let d0 = nth(2, nt);
            let cargs = nth(3, nt);
            let dfacts = nth(4, nt);
            let cblks = xa_air_fn_blocks(callee);
            let cnb = cblks.len();
            let pfx = concat(pfx0, concat(cnt.to_string(), "_"));
            let cont_nm = concat(pfx, "_cont");
            let cloned = xa_air_opt_l_sl_clone_loop_blks(cblks, 0, cnb, pfx, xa_air_fn_params(callee), cont_nm, next_id, None);
            let b0_nm = concat(pfx, concat("b_", xa_air_blk_name(cblks[0])));
            let b_pre = xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                xa_air_opt_l_sl_slice_insts(insts, 0, ci, None),
                xa_air_mk_term("jump", vec![vec![sym("blk-ref"), b0_nm, cargs]], None, None),
                xa_air_blk_attrs(blk)
            );
            let cparam = if dfacts.is_none() {
                vec![xa_air_v_dst_name(d0), xa_air_v_dst_type(d0)]
            } else {
                vec![xa_air_v_dst_name(d0), xa_air_v_dst_type(d0), dfacts]
            };
            let b_cont = xa_air_mk_blk(
                al_wrap((next_id + cnb)),
                cont_nm,
                vec![cparam],
                xa_air_opt_l_sl_slice_insts(insts, al_wrap((ci + 1)), ni, None),
                xa_air_blk_term(blk),
                None
            );
            xa_air_opt_l_sl_tl_scan(blks, al_wrap((b + 1)), nb, lcands, self_nm, caller_vt, caller_gp, cret, pfx0, al_wrap((al_wrap((next_id + cnb)) + 1)), al_wrap((cnt + 1)), cons(b_pre, bacc), xa_append_fast(app_acc, xa_append_fast(cloned, vec![b_cont])), cons(callee, cfns))
        } else {
            let tm = xa_air_blk_term(blk);
            let top = if tm.is_none() {
                ""
            } else {
                {
                    let o = xa_air_term_op(tm);
                    if stringp(o) {
                        o
                    } else {
                        o.to_string()
                    }
                }
            };
            let targs = (if tm.is_none() { None } else { xa_air_term_args(tm) });
            let cal_nm = if (((top == "tailcall") || (top == "tailcall.u")) &&
                    xa_air_term_attrs(tm).is_none() &&
                    pairp(targs) &&
                    stringp(cret)) {
                xa_air_v_callee_name(targs)
            } else {
                None
            };
            let ent = if (stringp(cal_nm) && (!(cal_nm == self_nm)) && (next_id < 60)) {
                lcands.get(cal_nm)
            } else {
                None
            };
            let callee = (if pairp(ent) { nth(0, ent) } else { None });
            let bps = (if pairp(ent) { nth(2, ent) } else { None });
            let gp_m = (if pairp(ent) { nth(3, ent) } else { None });
            if ((!callee.is_none()) &&
                (xa_list_len(tail(targs)) == xa_list_len(bps)) &&
                (cret == head(xa_air_fn_rets(callee)).to_string()) &&
                al_truthy(&(xa_air_opt_l_sl_args_ty_ok_p(bps, tail(targs), caller_vt))) &&
                al_truthy(&(xa_air_opt_l_sl_args_fix_p(bps, tail(targs), gp_m, caller_vt, caller_gp))) &&
                al_truthy(&(xa_air_opt_l_sl_pfs_ok_p(bps, tail(targs), caller_vt, blks, caller_gp)))) {
                let cblks = xa_air_fn_blocks(callee);
                let cnb = cblks.len();
                let pfx = concat(pfx0, concat(cnt.to_string(), "_"));
                let cloned = xa_air_opt_l_sl_clone_loop_blks(cblks, 0, cnb, pfx, xa_air_fn_params(callee), None, next_id, None);
                let b0_nm = concat(pfx, concat("b_", xa_air_blk_name(cblks[0])));
                let nblk = xa_air_mk_blk(
                    xa_air_blk_id(blk),
                    xa_air_blk_name(blk),
                    xa_air_blk_params(blk),
                    insts,
                    xa_air_mk_term("jump", vec![vec![sym("blk-ref"), b0_nm, tail(targs)]], xa_air_term_src(tm), None),
                    xa_air_blk_attrs(blk)
                );
                xa_air_opt_l_sl_tl_scan(blks, al_wrap((b + 1)), nb, lcands, self_nm, caller_vt, caller_gp, cret, pfx0, al_wrap((next_id + cnb)), al_wrap((cnt + 1)), cons(nblk, bacc), xa_append_fast(app_acc, cloned), cons(callee, cfns))
            } else {
                xa_air_opt_l_sl_tl_scan(blks, al_wrap((b + 1)), nb, lcands, self_nm, caller_vt, caller_gp, cret, pfx0, next_id, cnt, cons(blk, bacc), app_acc, cfns)
            }
        }
    }
}

/// One sweep of loop splicing across `fns`.
// local
fn xa_air_opt_l_sl_tl_sweep(fns: Val, lcands: Val, acc: Val, chg: Val) -> Val {
    if fns.is_none() {
        cons(reverse(acc), chg)
    } else {
        let f0 = head(fns);
        let f1 = xa_air_opt_l_sl_tail_loop_fn(f0, lcands);
        xa_air_opt_l_sl_tl_sweep(tail(fns), lcands, cons(f1, acc), (if al_truthy(&(chg)) { chg } else { (!(al_eq(f1, f0))) }))
    }
}

/// Bounded loop splice fixpoint (up to `rem` sweeps so nested pure loops collapse into their entry export).
// local
fn xa_air_opt_l_sl_tl_iter(fns: Val, rem: Val) -> Val {
    if (rem <= 0) {
        fns
    } else {
        let cc = xa_air_opt_l_sl_call_counts(fns, HashMap::new());
        let lc = xa_air_opt_l_sl_loop_collect(fns, cc, HashMap::new());
        if (lc.len() == 0) {
            fns
        } else {
            let r = xa_air_opt_l_sl_tl_sweep(fns, lc, None, None);
            if tail(r).is_none() {
                head(r)
            } else {
                xa_air_opt_l_sl_tl_iter(head(r), al_wrap((rem - 1)))
            }
        }
    }
}

/// Module pass: inline pure-ALU straight-line helpers (up to 2 sweeps) and pure-scalar loops (up to 4 sweeps).
pub fn xa_air_opt_l_inline_straight_mod(fns: Val) -> Val {
    let cands0 = xa_air_opt_l_sl_collect(fns, HashMap::new());
    let fns1 = if (cands0.len() == 0) {
        fns
    } else {
        {
            let s1 = xa_air_opt_l_sl_mod_sweep(fns, cands0, None, None);
            if tail(s1).is_none() {
                head(s1)
            } else {
                let cands1 = xa_air_opt_l_sl_collect(head(s1), HashMap::new());
                if (cands1.len() == 0) {
                    head(s1)
                } else {
                    head(xa_air_opt_l_sl_mod_sweep(head(s1), cands1, None, None))
                }
            }
        }
    };
    xa_air_opt_l_sl_tl_iter(fns1, 4)
}

/// Whitelist of pure, trap-free, cheap scalar ALU opcodes safe to speculate across a branch into `l.select`.
// local
fn xa_air_opt_l_ic_op_ok_p(op: Val) -> Val {
    (
        (op == "h.const") ||
        (
            (op == "l.val.bits") ||
            (
                (op == "l.fix.word") ||
                (
                    (op == "l.select") ||
                    (
                        (op == "l.add") ||
                        (
                            (op == "l.sub") ||
                            (
                                (op == "l.mul") ||
                                (
                                    (op == "l.and") ||
                                    (
                                        (op == "l.or") ||
                                        (
                                            (op == "l.xor") ||
                                            (
                                                (op == "l.shl") ||
                                                (
                                                    (op == "l.shr") ||
                                                    (
                                                        (op == "l.sar") ||
                                                        (
                                                            (op == "l.neg") ||
                                                            (
                                                                (op == "l.not") ||
                                                                (
                                                                    (op == "l.eq") ||
                                                                    (
                                                                        (op == "l.ne") ||
                                                                        (
                                                                            (op == "l.lt") ||
                                                                            (
                                                                                (op == "l.le") ||
                                                                                (
                                                                                    (op == "l.gt") ||
                                                                                    (
                                                                                        (op == "l.ge") ||
                                                                                        (
                                                                                            (op == "l.ult") ||
                                                                                            (
                                                                                                (op == "l.ule") ||
                                                                                                (
                                                                                                    (op == "l.ugt") ||
                                                                                                    ((op == "l.uge") || ((op == "l.zext") || ((op == "l.sext") || (op == "l.trunc"))))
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

/// Scalar value types accepted by `l.select` across x86-64, AArch64, and Wasm32 backends.
// local
fn xa_air_opt_l_ic_sel_ty_p(ty: Val) -> Val {
    let ts = (if stringp(ty) { ty } else { ty.to_string() });
    (
        (ts == "i64") ||
        (
            (ts == "i32") ||
            (
                (ts == "i16") ||
                (
                    (ts == "i8") ||
                    ((ts == "b1") || ((ts == "val") || ((ts == "ptr") || ((ts == "f64") || (ts == "f32")))))
                )
            )
        )
    )
}

/// True when `op` is an integer comparison whose output fuses with an immediately following `l.select`.
// local
fn xa_air_opt_l_ic_cmp_op_p(op: Val) -> Val {
    (
        (op == "l.eq") ||
        (
            (op == "l.ne") ||
            (
                (op == "l.lt") ||
                (
                    (op == "l.le") ||
                    (
                        (op == "l.gt") ||
                        (
                            (op == "l.ge") ||
                            ((op == "l.ult") || ((op == "l.ule") || ((op == "l.ugt") || (op == "l.uge"))))
                        )
                    )
                )
            )
        )
    )
}

/// Verify all instructions `i..n-1` of a candidate arm are pure, single-dst, trap-free scalar ALU ops.
// local
fn xa_air_opt_l_ic_arm_ok_p(insts: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        true
    } else {
        let ins = al_vec_ref(insts, i);
        let op0 = xa_air_inst_op(ins);
        let op = (if stringp(op0) { op0 } else { op0.to_string() });
        let dsts = xa_air_inst_dsts(ins);
        let args = xa_air_inst_args(ins);
        if (!(pairp(dsts) && tail(dsts).is_none())) {
            None
        } else if (!al_truthy(&(xa_air_opt_l_ic_op_ok_p(op)))) {
            None
        } else if (op == "h.const") {
            let a0 = (if pairp(args) { head(args) } else { None });
            if (pairp(a0) &&
                (al_eq(head(a0), sym("imm-i")) ||
                    al_eq(head(a0), sym("imm-nil")) ||
                    al_eq(head(a0), sym("imm-t")))) {
                xa_air_opt_l_ic_arm_ok_p(insts, al_wrap((i + 1)), n)
            } else {
                None
            }
        } else if ((op == "l.shl") || (op == "l.shr") || (op == "l.sar")) {
            let a1 = (if (pairp(args) && pairp(tail(args))) { nth(1, args) } else { None });
            if (pairp(a1) &&
                al_eq(head(a1), sym("imm-i")) &&
                al_truthy(&(xa_air_opt_l_dm_fx_p(nth(1, a1)))) &&
                (nth(1, a1) >= 0) &&
                (nth(1, a1) < 64)) {
                xa_air_opt_l_ic_arm_ok_p(insts, al_wrap((i + 1)), n)
            } else {
                None
            }
        } else {
            xa_air_opt_l_ic_arm_ok_p(insts, al_wrap((i + 1)), n)
        }
    }
}

/// Strip branch-predicated facts/attrs from hoisted instructions (except unconditional `h.const` facts).
// local
fn xa_air_opt_l_ic_strip_inst(ins: Val) -> Val {
    let op0 = xa_air_inst_op(ins);
    let op = (if stringp(op0) { op0 } else { op0.to_string() });
    if (op == "h.const") {
        ins
    } else {
        xa_air_mk_inst(xa_air_inst_dsts(ins), op0, xa_air_inst_args(ins), None, xa_air_inst_src(ins), None)
    }
}

/// True when any operand in `ops` is `(var nm)`.
// local
fn xa_air_opt_l_ic_ops_use_p(ops: Val, nm: Val) -> Val {
    if ops.is_none() {
        None
    } else if (al_eq(xa_air_v_op_tag(head(ops)), sym("var")) && (xa_air_v_op_arg1(head(ops)) == nm)) {
        true
    } else {
        xa_air_opt_l_ic_ops_use_p(tail(ops), nm)
    }
}

/// True when any instruction in `insts[i..n-1]` uses `(var nm)`.
// local
fn xa_air_opt_l_ic_vec_uses_p(insts: Val, i: Val, n: Val, nm: Val) -> Val {
    if (i >= n) {
        None
    } else if al_truthy(&(xa_air_opt_l_ic_ops_use_p(xa_air_inst_args(al_vec_ref(insts, i)), nm))) {
        true
    } else {
        xa_air_opt_l_ic_vec_uses_p(insts, al_wrap((i + 1)), n, nm)
    }
}

/// Collect single-dst type bindings from an arm instruction vector into `tm`.
// local
fn xa_air_opt_l_ic_arm_types(insts: Val, i: Val, n: Val, tm: Val) -> Val {
    if (i >= n) {
        tm
    } else {
        let d0 = head(xa_air_inst_dsts(al_vec_ref(insts, i)));
        xa_air_opt_l_ic_arm_types(insts, al_wrap((i + 1)), n, map_put(tm, xa_air_v_dst_name(d0), xa_air_v_dst_type(d0).to_string()))
    }
}

/// Resolve type string of `'var` operand `opnd` from `valtbl` or hoisted-arm type map `tm`, else nil.
// local
fn xa_air_opt_l_ic_var_ty(opnd: Val, valtbl: Val, tm: Val) -> Val {
    if (!(al_eq(xa_air_v_op_tag(opnd), sym("var")))) {
        None
    } else {
        let nm = xa_air_v_op_arg1(opnd);
        let t0 = tm.get(nm);
        if stringp(t0) {
            t0
        } else {
            let ty = xa_air_v_op_type(opnd, valtbl);
            if ty.is_none() {
                None
            } else if stringp(ty) {
                ty
            } else {
                ty.to_string()
            }
        }
    }
}

/// First fresh SSA name `ic_s_<n>` absent from `valtbl`, `blkidx`, and `used`.
// local
fn xa_air_opt_l_ic_fresh(n: Val, valtbl: Val, blkidx: Val, used: Val) -> Val {
    let nm = concat("ic_s_", n.to_string());
    if ((!valtbl.get(nm).is_none()) || (!blkidx.get(nm).is_none()) || used.contains_key(nm)) {
        xa_air_opt_l_ic_fresh(al_wrap((n + 1)), valtbl, blkidx, used)
    } else {
        cons(nm, al_wrap((n + 1)))
    }
}

/// True when `opnd` is proven `fix` in `valtbl` or `fm` (from `l.fix.word` / integer `h.const`).
// local
fn xa_air_opt_l_ic_fix_p(opnd: Val, valtbl: Val, fm: Val) -> Val {
    if al_eq(xa_air_v_op_tag(opnd), sym("var")) {
        {
            let nm = xa_air_v_op_arg1(opnd);
            if fm.contains_key(nm) {
                true
            } else {
                xa_air_v_has_fact_p(xa_air_v_val_facts(nm, valtbl), "fix")
            }
        }
    } else {
        None
    }
}

/// Collect proven-`fix` dst names from pure arm instructions `i..n-1` into `fm`.
// local
fn xa_air_opt_l_ic_arm_fix(insts: Val, i: Val, n: Val, valtbl: Val, fm: Val) -> Val {
    if (i >= n) {
        fm
    } else {
        let ins = al_vec_ref(insts, i);
        let op0 = xa_air_inst_op(ins);
        let op = (if stringp(op0) { op0 } else { op0.to_string() });
        let dnm = xa_air_v_dst_name(head(xa_air_inst_dsts(ins)));
        let args = xa_air_inst_args(ins);
        let is_fx = if (op == "l.fix.word") {
            true
        } else {
            al_or(
                if (op == "h.const") {
                    if pairp(args) {
                        if al_eq(xa_air_v_op_tag(head(args)), sym("imm-i")) {
                            xa_air_l_fixnum_fits(xa_air_v_op_arg1(head(args)))
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                },
                || if (op == "l.select") {
                    if pairp(args) {
                        if pairp(tail(args)) {
                            if pairp(tail(tail(args))) {
                                if al_truthy(&(xa_air_opt_l_ic_fix_p(nth(1, args), valtbl, fm))) {
                                    xa_air_opt_l_ic_fix_p(nth(2, args), valtbl, fm)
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
            )
        };
        xa_air_opt_l_ic_arm_fix(insts, al_wrap((i + 1)), n, valtbl, (if al_truthy(&(is_fx)) { map_put(fm, dnm, true) } else { fm }))
    }
}

/// Build select instructions and final arg list for join parameters `jps`, true-args `tas`, false-args `fas`.
/// Returns `(list sel-insts-fwd final-args next-n used1)` or nil if any operand pair is incompatible.
// local
fn xa_air_opt_l_ic_build_sels(c_op: Val, jps: Val, tas: Val, fas: Val, src: Val, valtbl: Val, blkidx: Val, tm: Val, fm: Val, n: Val, used: Val, sels: Val, args: Val) -> Val {
    if jps.is_none() {
        vec![reverse(sels), reverse(args), n, used]
    } else if (tas.is_none() || fas.is_none()) {
        None
    } else {
        let ta = head(tas);
        let fa = head(fas);
        let pty = (if stringp(head(jps)) { head(jps) } else { xa_air_v_param_type(head(jps)).to_string() });
        if (ta == fa) {
            xa_air_opt_l_ic_build_sels(c_op, tail(jps), tail(tas), tail(fas), src, valtbl, blkidx, tm, fm, n, used, sels, cons(ta, args))
        } else {
            let tt = xa_air_opt_l_ic_var_ty(ta, valtbl, tm);
            let ft = xa_air_opt_l_ic_var_ty(fa, valtbl, tm);
            if (stringp(tt) &&
                stringp(ft) &&
                (tt == pty) &&
                (ft == pty) &&
                al_truthy(&(xa_air_opt_l_ic_sel_ty_p(pty)))) {
                let fr = xa_air_opt_l_ic_fresh(n, valtbl, blkidx, used);
                let snm = head(fr);
                let fcts = if ((pty == "val") &&
                        al_truthy(&(xa_air_opt_l_ic_fix_p(ta, valtbl, fm))) &&
                        al_truthy(&(xa_air_opt_l_ic_fix_p(fa, valtbl, fm)))) {
                    vec!["fix"]
                } else {
                    None
                };
                let si = xa_air_mk_inst(vec![vec![snm, pty]], "l.select", vec![c_op, ta, fa], fcts, src, None);
                xa_air_opt_l_ic_build_sels(c_op, tail(jps), tail(tas), tail(fas), src, valtbl, blkidx, tm, (if pairp(fcts) { map_put(fm, snm, true) } else { fm }), tail(fr), map_put(used, snm, true), cons(si, sels), cons(vec![sym("var"), snm], args))
            } else {
                None
            }
        }
    }
}

/// Append stripped instructions from `vec[i..n-1]` onto reversed accumulator `acc`.
// local
fn xa_air_opt_l_ic_push_arm(v: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        xa_air_opt_l_ic_push_arm(v, al_wrap((i + 1)), n, cons(xa_air_opt_l_ic_strip_inst(al_vec_ref(v, i)), acc))
    }
}

/// Push list `xs` in order onto reversed accumulator `acc`.
// local
fn xa_air_opt_l_ic_push_list(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        xa_air_opt_l_ic_push_list(tail(xs), cons(head(xs), acc))
    }
}

/// Push vector slice `v[i..n-1]` verbatim onto reversed accumulator `acc`.
// local
fn xa_air_opt_l_ic_push_vec(v: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        xa_air_opt_l_ic_push_vec(v, al_wrap((i + 1)), n, cons(al_vec_ref(v, i), acc))
    }
}

/// Combine `p-insts` with hoisted `t-insts`/`e-insts` and `sel-insts`, placing arms before a trailing `c = l.<cmp>`
/// when neither arm references `c` so backends fuse `cmp` + `cmovcc`/`csel` directly.
// local
fn xa_air_opt_l_ic_splice_insts(p_insts: Val, c_name: Val, t_insts: Val, e_insts: Val, sel_insts: Val) -> Val {
    let np = p_insts.len();
    let nt = (if t_insts.is_none() { 0 } else { t_insts.len() });
    let ne = (if e_insts.is_none() { 0 } else { e_insts.len() });
    let last_i = (if (np > 0) { al_vec_ref(p_insts, al_wrap((np - 1))) } else { None });
    let l_dsts = (if last_i.is_none() { None } else { xa_air_inst_dsts(last_i) });
    let l_op = if last_i.is_none() {
        ""
    } else {
        {
            let o = xa_air_inst_op(last_i);
            if stringp(o) {
                o
            } else {
                o.to_string()
            }
        }
    };
    let hoist_before_cmp = if (np > 0) {
        if pairp(l_dsts) {
            if tail(l_dsts).is_none() {
                if (xa_air_v_dst_name(head(l_dsts)) == c_name) {
                    if al_truthy(&(xa_air_opt_l_ic_cmp_op_p(l_op))) {
                        (
                            ((nt == 0) || (!(al_truthy(&(xa_air_opt_l_ic_vec_uses_p(t_insts, 0, nt, c_name)))))) &&
                            ((ne == 0) || (!(al_truthy(&(xa_air_opt_l_ic_vec_uses_p(e_insts, 0, ne, c_name))))))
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
    };
    if al_truthy(&(hoist_before_cmp)) {
        let a0 = xa_air_opt_l_ic_push_vec(p_insts, 0, al_wrap((np - 1)), None);
        let a1 = (if (nt == 0) { a0 } else { xa_air_opt_l_ic_push_arm(t_insts, 0, nt, a0) });
        let __th_1 = (if (ne == 0) { a1 } else { xa_air_opt_l_ic_push_arm(e_insts, 0, ne, a1) });
        let __th_2 = cons(last_i, __th_1);
        let __th_3 = xa_air_opt_l_ic_push_list(sel_insts, __th_2);
        let __th_4 = reverse(__th_3);
        xa_air_list_to_vec(__th_4)
    } else {
        let a0 = xa_air_opt_l_ic_push_vec(p_insts, 0, np, None);
        let a1 = (if (nt == 0) { a0 } else { xa_air_opt_l_ic_push_arm(t_insts, 0, nt, a0) });
        let __th_1 = (if (ne == 0) { a1 } else { xa_air_opt_l_ic_push_arm(e_insts, 0, ne, a1) });
        let __th_2 = xa_air_opt_l_ic_push_list(sel_insts, __th_1);
        let __th_3 = reverse(__th_2);
        xa_air_list_to_vec(__th_3)
    }
}

/// True when block `blk` (id `bid`) is a valid single-predecessor pure-ALU arm (`<= 5` insts, no params/attrs).
// local
fn xa_air_opt_l_ic_valid_arm_p(blk: Val, bid: Val, p_id: Val, ic: Val, dead: Val, mod_m: Val) -> Val {
    if (!(bid == p_id)) {
        if (!(bid == 0)) {
            if (!dead.contains_key(bid)) {
                if (!mod_m.contains_key(bid)) {
                    if (ic.get(bid) == 1) {
                        if xa_air_blk_params(blk).is_none() {
                            if al_truthy(&(xa_air_opt_l_fd_plain_blk_p(blk))) {
                                {
                                    let ni = xa_air_blk_insts(blk).len();
                                    (if (ni <= 18) { xa_air_opt_l_ic_arm_ok_p(xa_air_blk_insts(blk), 0, ni) } else { None })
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

/// If `blk` is a shared (`ic > 1`) plain 0-param block whose sole instruction is `(= (d val) (h.const (i K)))`
/// ending in `(ret d)`, clone that single const instruction with a fresh SSA name; returns `(list insts-vec ret-op next-n used1)` or nil.
// local
fn xa_air_opt_l_ic_shared_cret(blk: Val, bid: Val, p_id: Val, dead: Val, mod_m: Val, valtbl: Val, blkidx: Val, n: Val, used: Val) -> Val {
    if ((bid == p_id) ||
        (bid == 0) ||
        dead.contains_key(bid) ||
        mod_m.contains_key(bid) ||
        (!xa_air_blk_params(blk).is_none()) ||
        (!al_truthy(&(xa_air_opt_l_fd_plain_blk_p(blk))))) {
        None
    } else {
        let rv = xa_air_opt_l_ic_ret1(blk);
        let insts = xa_air_blk_insts(blk);
        if ((!rv.is_none()) && al_eq(xa_air_v_op_tag(rv), sym("var")) && (insts.len() == 1)) {
            let ins = insts[0];
            let dsts = xa_air_inst_dsts(ins);
            let op0 = xa_air_inst_op(ins);
            let op = (if stringp(op0) { op0 } else { op0.to_string() });
            let args = xa_air_inst_args(ins);
            if ((op == "h.const") &&
                pairp(dsts) &&
                tail(dsts).is_none() &&
                (xa_air_v_dst_name(head(dsts)) == xa_air_v_op_arg1(rv)) &&
                pairp(args) &&
                al_eq(head(head(args)), sym("imm-i"))) {
                let fr = xa_air_opt_l_ic_fresh(n, valtbl, blkidx, used);
                let fnm = head(fr);
                let nins = xa_air_mk_inst(
                    vec![vec![fnm, xa_air_v_dst_type(head(dsts))]],
                    xa_air_inst_op(ins),
                    args,
                    xa_air_inst_facts(ins),
                    xa_air_inst_src(ins),
                    xa_air_inst_attrs(ins)
                );
                vec![xa_air_list_to_vec(vec![nins]), vec![sym("var"), fnm], tail(fr), map_put(used, fnm, true)]
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Handle 2-ret if-conversion where at least one arm is a shared 1-inst `h.const` ret block (cloned with a fresh SSA name).
// local
fn xa_air_opt_l_ic_try_ret2_shared(blk: Val, b: Val, bt: Val, be: Val, t_id: Val, e_id: Val, t_ok: Val, e_ok: Val, c_op: Val, c_name: Val, src: Val, valtbl: Val, blkidx: Val, dead: Val, mod_m: Val, n: Val, used: Val) -> Val {
    let vt0 = (if al_truthy(&(t_ok)) { xa_air_opt_l_ic_ret1(bt) } else { None });
    let ve0 = (if al_truthy(&(e_ok)) { xa_air_opt_l_ic_ret1(be) } else { None });
    let ct = if (!vt0.is_none()) {
        None
    } else {
        xa_air_opt_l_ic_shared_cret(bt, t_id, b, dead, mod_m, valtbl, blkidx, n, used)
    };
    let n1 = (if ct.is_none() { n } else { nth(2, ct) });
    let u1 = (if ct.is_none() { used } else { nth(3, ct) });
    let ce = if (!ve0.is_none()) {
        None
    } else {
        xa_air_opt_l_ic_shared_cret(be, e_id, b, dead, mod_m, valtbl, blkidx, n1, u1)
    };
    if ((t_id == e_id) || (vt0.is_none() && ct.is_none()) || (ve0.is_none() && ce.is_none())) {
        None
    } else {
        let ti = (if ct.is_none() { xa_air_blk_insts(bt) } else { nth(0, ct) });
        let ei = (if ce.is_none() { xa_air_blk_insts(be) } else { nth(0, ce) });
        let vt = (if ct.is_none() { vt0 } else { nth(1, ct) });
        let ve = (if ce.is_none() { ve0 } else { nth(1, ce) });
        let n2 = (if ce.is_none() { n1 } else { nth(2, ce) });
        let u2 = (if ce.is_none() { u1 } else { nth(3, ce) });
        let dids = xa_append_fast(
            (if ct.is_none() { vec![t_id] } else { None }),
            (if ce.is_none() { vec![e_id] } else { None })
        );
        if (al_wrap((ti.len() + ei.len())) > 28) {
            None
        } else {
            let tm1 = xa_air_opt_l_ic_arm_types(ei, 0, ei.len(), xa_air_opt_l_ic_arm_types(ti, 0, ti.len(), HashMap::new()));
            let fm1 = xa_air_opt_l_ic_arm_fix(ei, 0, ei.len(), valtbl, xa_air_opt_l_ic_arm_fix(ti, 0, ti.len(), valtbl, HashMap::new()));
            let rty = xa_air_opt_l_ic_var_ty(vt, valtbl, tm1);
            let sr = if stringp(rty) {
                xa_air_opt_l_ic_build_sels(c_op, vec![rty], vec![vt], vec![ve], src, valtbl, blkidx, tm1, fm1, n2, u2, None, None)
            } else {
                None
            };
            if sr.is_none() {
                None
            } else {
                let ninsts = xa_air_opt_l_ic_splice_insts(xa_air_blk_insts(blk), c_name, ti, ei, nth(0, sr));
                let nterm = xa_air_mk_term("ret", nth(1, sr), src, None);
                vec![
                    xa_air_mk_blk(
                        xa_air_blk_id(blk),
                        xa_air_blk_name(blk),
                        xa_air_blk_params(blk),
                        ninsts,
                        nterm,
                        xa_air_blk_attrs(blk)
                    ),
                    dids,
                    nth(2, sr),
                    nth(3, sr)
                ]
            }
        }
    }
}

/// Single-value `ret` operand of `blk`, or nil.
// local
fn xa_air_opt_l_ic_ret1(blk: Val) -> Val {
    let tm = xa_air_blk_term(blk);
    let op = if tm.is_none() {
        ""
    } else {
        {
            let o = xa_air_term_op(tm);
            if stringp(o) {
                o
            } else {
                o.to_string()
            }
        }
    };
    let args = (if tm.is_none() { None } else { xa_air_term_args(tm) });
    if ((op == "ret") && pairp(args) && tail(args).is_none()) {
        head(args)
    } else {
        None
    }
}

/// Attempt to if-convert block `b` into straight-line `l.select` (diamond to J, triangle to J, or 2-ret diamond).
/// Returns `(list new-blk dead-ids next-n used1)` or nil.
// local
fn xa_air_opt_l_ic_try_blk(blk: Val, b: Val, blocks: Val, blkidx: Val, valtbl: Val, ic: Val, dead: Val, mod_m: Val, n: Val, used: Val) -> Val {
    let tm = xa_air_blk_term(blk);
    let op = if tm.is_none() {
        ""
    } else {
        {
            let o = xa_air_term_op(tm);
            if stringp(o) {
                o
            } else {
                o.to_string()
            }
        }
    };
    let targs = (if (op == "br") { xa_air_term_args(tm) } else { None });
    if (!(pairp(targs) &&
        (xa_list_len(targs) == 3) &&
        al_eq(xa_air_v_op_tag(nth(0, targs)), sym("var")) &&
        al_eq(xa_air_v_op_tag(nth(1, targs)), sym("blk-ref")) &&
        al_eq(xa_air_v_op_tag(nth(2, targs)), sym("blk-ref")))) {
        None
    } else {
        let c_op = nth(0, targs);
        let c_name = xa_air_v_op_arg1(c_op);
        let t_ref = nth(1, targs);
        let e_ref = nth(2, targs);
        let t_id = blkidx.get(nth(1, t_ref));
        let e_id = blkidx.get(nth(1, e_ref));
        let t_ea = nth(2, t_ref);
        let e_ea = nth(2, e_ref);
        let src = xa_air_term_src(tm);
        if (t_id.is_none() || e_id.is_none() || (t_id == b) || (e_id == b)) {
            None
        } else {
            let bt = al_vec_ref(blocks, t_id);
            let be = al_vec_ref(blocks, e_id);
            let t_ok = (if t_ea.is_none() { xa_air_opt_l_ic_valid_arm_p(bt, t_id, b, ic, dead, mod_m) } else { None });
            let e_ok = (if e_ea.is_none() { xa_air_opt_l_ic_valid_arm_p(be, e_id, b, ic, dead, mod_m) } else { None });
            let tj = (if al_truthy(&(t_ok)) { xa_air_opt_l_fd_jump(bt, blkidx) } else { None });
            let ej = (if al_truthy(&(e_ok)) { xa_air_opt_l_fd_jump(be, blkidx) } else { None });
            if (al_truthy(&(t_ok)) &&
                al_truthy(&(e_ok)) &&
                (!(t_id == e_id)) &&
                (!tj.is_none()) &&
                (!ej.is_none()) &&
                (head(tj) == head(ej))) {
                let j_id = head(tj);
                let bj = al_vec_ref(blocks, j_id);
                let jps = xa_air_blk_params(bj);
                let ti = xa_air_blk_insts(bt);
                let ei = xa_air_blk_insts(be);
                if ((!(j_id == b)) &&
                    (!(j_id == 0)) &&
                    (!(j_id == t_id)) &&
                    (!(j_id == e_id)) &&
                    pairp(jps) &&
                    (xa_list_len(jps) <= 2) &&
                    (al_wrap((ti.len() + ei.len())) <= 14)) {
                    let tm1 = xa_air_opt_l_ic_arm_types(ei, 0, ei.len(), xa_air_opt_l_ic_arm_types(ti, 0, ti.len(), HashMap::new()));
                    let fm1 = xa_air_opt_l_ic_arm_fix(ei, 0, ei.len(), valtbl, xa_air_opt_l_ic_arm_fix(ti, 0, ti.len(), valtbl, HashMap::new()));
                    let sr = xa_air_opt_l_ic_build_sels(c_op, jps, tail(tj), tail(ej), src, valtbl, blkidx, tm1, fm1, n, used, None, None);
                    if sr.is_none() {
                        None
                    } else {
                        let ninsts = xa_air_opt_l_ic_splice_insts(xa_air_blk_insts(blk), c_name, ti, ei, nth(0, sr));
                        let nterm = xa_air_mk_term("jump", vec![vec![sym("blk-ref"), xa_air_blk_name(bj), nth(1, sr)]], src, None);
                        vec![
                            xa_air_mk_blk(
                                xa_air_blk_id(blk),
                                xa_air_blk_name(blk),
                                xa_air_blk_params(blk),
                                ninsts,
                                nterm,
                                xa_air_blk_attrs(blk)
                            ),
                            vec![t_id, e_id],
                            nth(2, sr),
                            nth(3, sr)
                        ]
                    }
                } else {
                    None
                }
            } else if (t_ea.is_none() &&
                e_ea.is_none() &&
                (!(t_id == e_id)) &&
                (!xa_air_opt_l_ic_ret1(bt).is_none()) &&
                (!xa_air_opt_l_ic_ret1(be).is_none())) {
                xa_air_opt_l_ic_try_ret2_shared(blk, b, bt, be, t_id, e_id, t_ok, e_ok, c_op, c_name, src, valtbl, blkidx, dead, mod_m, n, used)
            } else if (al_truthy(&(t_ok)) && (!tj.is_none()) && (head(tj) == e_id) && (!(e_id == 0))) {
                let bj = be;
                let jps = xa_air_blk_params(bj);
                let ti = xa_air_blk_insts(bt);
                if (pairp(jps) && (xa_list_len(jps) <= 2)) {
                    let tm1 = xa_air_opt_l_ic_arm_types(ti, 0, ti.len(), HashMap::new());
                    let fm1 = xa_air_opt_l_ic_arm_fix(ti, 0, ti.len(), valtbl, HashMap::new());
                    let sr = xa_air_opt_l_ic_build_sels(c_op, jps, tail(tj), e_ea, src, valtbl, blkidx, tm1, fm1, n, used, None, None);
                    if sr.is_none() {
                        None
                    } else {
                        let ninsts = xa_air_opt_l_ic_splice_insts(xa_air_blk_insts(blk), c_name, ti, None, nth(0, sr));
                        let nterm = xa_air_mk_term("jump", vec![vec![sym("blk-ref"), xa_air_blk_name(bj), nth(1, sr)]], src, None);
                        vec![
                            xa_air_mk_blk(
                                xa_air_blk_id(blk),
                                xa_air_blk_name(blk),
                                xa_air_blk_params(blk),
                                ninsts,
                                nterm,
                                xa_air_blk_attrs(blk)
                            ),
                            vec![t_id],
                            nth(2, sr),
                            nth(3, sr)
                        ]
                    }
                } else {
                    None
                }
            } else if (al_truthy(&(e_ok)) && (!ej.is_none()) && (head(ej) == t_id) && (!(t_id == 0))) {
                let bj = bt;
                let jps = xa_air_blk_params(bj);
                let ei = xa_air_blk_insts(be);
                if (pairp(jps) && (xa_list_len(jps) <= 2)) {
                    let tm1 = xa_air_opt_l_ic_arm_types(ei, 0, ei.len(), HashMap::new());
                    let fm1 = xa_air_opt_l_ic_arm_fix(ei, 0, ei.len(), valtbl, HashMap::new());
                    let sr = xa_air_opt_l_ic_build_sels(c_op, jps, t_ea, tail(ej), src, valtbl, blkidx, tm1, fm1, n, used, None, None);
                    if sr.is_none() {
                        None
                    } else {
                        let ninsts = xa_air_opt_l_ic_splice_insts(xa_air_blk_insts(blk), c_name, None, ei, nth(0, sr));
                        let nterm = xa_air_mk_term("jump", vec![vec![sym("blk-ref"), xa_air_blk_name(bj), nth(1, sr)]], src, None);
                        vec![
                            xa_air_mk_blk(
                                xa_air_blk_id(blk),
                                xa_air_blk_name(blk),
                                xa_air_blk_params(blk),
                                ninsts,
                                nterm,
                                xa_air_blk_attrs(blk)
                            ),
                            vec![e_id],
                            nth(2, sr),
                            nth(3, sr)
                        ]
                    }
                } else {
                    None
                }
            } else if ((t_id == e_id) && (!(t_id == 0))) {
                let bj = bt;
                let jps = xa_air_blk_params(bj);
                if (pairp(jps) && (xa_list_len(jps) <= 2)) {
                    let sr = xa_air_opt_l_ic_build_sels(c_op, jps, t_ea, e_ea, src, valtbl, blkidx, HashMap::new(), HashMap::new(), n, used, None, None);
                    if sr.is_none() {
                        None
                    } else {
                        let ninsts = xa_air_opt_l_ic_splice_insts(xa_air_blk_insts(blk), c_name, None, None, nth(0, sr));
                        let nterm = xa_air_mk_term("jump", vec![vec![sym("blk-ref"), xa_air_blk_name(bj), nth(1, sr)]], src, None);
                        vec![
                            xa_air_mk_blk(
                                xa_air_blk_id(blk),
                                xa_air_blk_name(blk),
                                xa_air_blk_params(blk),
                                ninsts,
                                nterm,
                                xa_air_blk_attrs(blk)
                            ),
                            None,
                            nth(2, sr),
                            nth(3, sr)
                        ]
                    }
                } else {
                    None
                }
            } else {
                None
            }
        }
    }
}

/// Add block IDs in `ids` to map `m`.
// local
fn xa_air_opt_l_ic_mark_dead(ids: Val, m: Val) -> Val {
    if ids.is_none() {
        m
    } else {
        xa_air_opt_l_ic_mark_dead(tail(ids), map_put(m, head(ids), true))
    }
}

/// Compute incoming edge count map across all blocks `b..nb-1`.
// local
fn xa_air_opt_l_ic_incnts(blocks: Val, b: Val, nb: Val, blkidx: Val, ic: Val) -> Val {
    if (b >= nb) {
        ic
    } else {
        let tm = xa_air_blk_term(al_vec_ref(blocks, b));
        xa_air_opt_l_ic_incnts(blocks, al_wrap((b + 1)), nb, blkidx, (if tm.is_none() { ic } else { xa_air_opt_l_fd_incnt_ops(xa_air_term_args(tm), blkidx, ic) }))
    }
}

/// Scan all blocks for one if-conversion pass: `(list blks-m changed)`.
// local
fn xa_air_opt_l_ic_scan(blocks: Val, b: Val, nb: Val, blkidx: Val, valtbl: Val, ic: Val, dead: Val, mod_m: Val, n: Val, used: Val, chg: Val) -> Val {
    if (b >= nb) {
        cons(mod_m, chg)
    } else if dead.contains_key(b) {
        xa_air_opt_l_ic_scan(blocks, al_wrap((b + 1)), nb, blkidx, valtbl, ic, dead, mod_m, n, used, chg)
    } else {
        let r = xa_air_opt_l_ic_try_blk(al_vec_ref(blocks, b), b, blocks, blkidx, valtbl, ic, dead, mod_m, n, used);
        if r.is_none() {
            xa_air_opt_l_ic_scan(blocks, al_wrap((b + 1)), nb, blkidx, valtbl, ic, dead, mod_m, n, used, chg)
        } else {
            xa_air_opt_l_ic_scan(blocks, al_wrap((b + 1)), nb, blkidx, valtbl, ic, xa_air_opt_l_ic_mark_dead(nth(1, r), dead), map_put(mod_m, b, nth(0, r)), nth(2, r), nth(3, r), true)
        }
    }
}

/// One bounded fixpoint iteration of pure-ALU diamond/triangle/2-ret if-conversion on `fn`.
/// True when any block in `blocks[b..nb-1]` contains an `h.case` body-edge instruction.
// local
fn xa_air_opt_l_ic_insts_hcase_p(insts: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else if al_truthy(&({
        let o = xa_air_inst_op(al_vec_ref(insts, i));
        ((if stringp(o) { o } else { o.to_string() }) == "h.case")
    })) {
        true
    } else {
        xa_air_opt_l_ic_insts_hcase_p(insts, al_wrap((i + 1)), n)
    }
}

// local
fn xa_air_opt_l_ic_has_hcase_p(blocks: Val, b: Val, nb: Val) -> Val {
    if (b >= nb) {
        None
    } else {
        let insts = xa_air_blk_insts(al_vec_ref(blocks, b));
        if al_truthy(&(xa_air_opt_l_ic_insts_hcase_p(insts, 0, insts.len()))) {
            true
        } else {
            xa_air_opt_l_ic_has_hcase_p(blocks, al_wrap((b + 1)), nb)
        }
    }
}

// local
fn xa_air_opt_l_ifconv_iter(fn_: Val, left: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let nb = blocks.len();
    if ((left <= 0) ||
        (nb < 3) ||
        al_truthy(&(xa_air_opt_has_handler_p(blocks, 0, nb))) ||
        al_truthy(&(xa_air_opt_l_ic_has_hcase_p(blocks, 0, nb)))) {
        fn_
    } else {
        let blkidx = xa_air_fn_blkidx(fn_);
        let valtbl = xa_air_fn_valtbl(fn_);
        let ic = xa_air_opt_l_ic_incnts(blocks, 0, nb, blkidx, HashMap::new());
        let r = xa_air_opt_l_ic_scan(blocks, 0, nb, blkidx, valtbl, ic, HashMap::new(), HashMap::new(), 0, HashMap::new(), None);
        if tail(r).is_none() {
            fn_
        } else {
            let nblks = xa_air_opt_l_fd_rebuild(blocks, 0, nb, head(r), None);
            let fn1 = xa_air_opt_l_fn_core(xa_air_opt_prune_unreachable(xa_air_opt_rebuild_fn_bi(fn_, nblks, blkidx)));
            xa_air_opt_l_ifconv_iter(fn1, al_wrap((left - 1)))
        }
    }
}

/// Public AIR-L pass: convert small pure-ALU diamonds, triangles, and 2-ret diamonds into branchless `l.select`.
pub fn xa_air_opt_l_ifconv_fn(fn_: Val) -> Val {
    if (!(al_truthy(&(xa_air_v_has_attr_p(xa_air_fn_attrs(fn_), "loop-opt"))))) {
        fn_
    } else {
        xa_air_opt_l_ifconv_iter(fn_, 6)
    }
}

/// Self-test Cycle 3 AIR-L straight-line/loop-splice guards: forged `(fix)` param facts and immediate-return identity calls stay sound.
pub fn xa_air_opt_l_c3_selftest() -> Val {
    let s1 = concat("(air-module c3_sl_fix\n", "  (func h_fix ((x val (fix))) -> (val) (attrs loop-opt)\n", "    (block e ((x val (fix))) (= (b i64) (l.val.bits x)) (= (r val) (l.fix.word b) (attr tag0 t)) (ret r)))\n", "  (func id_i ((x i64)) -> (i64) (attrs loop-opt)\n", "    (block e ((x i64)) (ret x)))\n", "  (func lp_fix ((x val (fix)) (n i64)) -> (val) (attrs (effects div) loop-opt)\n", "    (block e ((x val (fix)) (n i64)) (jump (h x n)))\n", "    (block h ((px val (fix)) (pn i64)) (attrs loop-header) (= (c b1) (l.le pn (i 0))) (br c d s))\n", "    (block s () (= (nn i64) (l.sub pn (i 1))) (jump (h px nn)))\n", "    (block d () (ret px)))\n", "  (func caller ((v val) (c b1) (y i64) (n i64)) -> (val) (attrs (effects trap div) loop-opt)\n", "    (block e ((v val) (c b1) (y i64) (n i64))\n", "      (= (a val) (call (sym h_fix) v))\n", "      (= (k i64) (call (sym id_i) (i 42)))\n", "      (= (z i64) (l.select c k y))\n", "      (= (b val) (call (sym lp_fix) a z))\n", "      (ret b))))\n");
    let p1 = xa_air_parse_str(s1);
    let fns1 = if al_truthy(&(xa_air_err_p(p1))) {
        None
    } else {
        xa_air_opt_l_inline_straight_mod(xa_air_mod_funcs(tail(p1)))
    };
    let fc = (if fns1.is_none() { None } else { xa_air_opt_st_find_fn_loop(fns1, "caller") });
    let vr = if fns1.is_none() {
        None
    } else {
        xa_air_verify_mod(xa_air_mk_mod("c3_sl_fix", None, fns1, None))
    };
    let ok = (
        (!fc.is_none()) &&
        (
            (!vr.is_none()) &&
            (
                (!head(vr).is_none()) &&
                (
                    (xa_air_opt_st_count_callee(fc, "h_fix") == 1) &&
                    (
                        (xa_air_opt_st_count_callee(fc, "id_i") == 1) &&
                        (xa_air_opt_st_count_callee(fc, "lp_fix") == 1)
                    )
                )
            )
        )
    );
    xa_air_opt_licm_st_fails(vec![xa_air_opt_licm_st_check(ok, "c3-sl-fix-imm-loop-guards")], None)
}

