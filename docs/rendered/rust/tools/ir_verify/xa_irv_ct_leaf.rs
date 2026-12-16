// [Alien pure view (rust) | 154 fns, 0 structs | 5 effectful]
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

/// Public value with unsigned upper bound ub (-1 = unbounded; bounds past 2^32 widen to unbounded).
pub fn xcl_pv(ub: i64) -> i64 {
    if ((ub < 0) || (ub > 4294967296)) {
        1
    } else {
        al_wrap((1 + al_wrap((8 * al_wrap((ub + 1))))))
    }
}

/// Kind of an abstract value.
pub fn xcl_k(v: i64) -> i64 {
    (v & 7)
}

/// Upper bound of a public value, -1 when unbounded or not a public scalar.
pub fn xcl_ub(v: i64) -> i64 {
    if (xcl_k(v) == 1) {
        al_wrap(((v >> 3) - 1))
    } else {
        -1
    }
}

/// Stack pointer value with offset range [lo, hi] (X when out of range).
pub fn xcl_spv(lo: i64, hi: i64) -> i64 {
    if ((lo < -1000000) || (hi > 1000000) || (lo > hi)) {
        4
    } else {
        al_wrap((5 + al_wrap((8 * al_wrap((al_wrap((lo + 2097152)) + al_wrap((4194304 * al_wrap((hi + 2097152))))))))))
    }
}

/// Lowest offset of a stack pointer value.
pub fn xcl_splo(v: i64) -> i64 {
    al_wrap((((v >> 3) & 4194303) - 2097152))
}

/// Highest offset of a stack pointer value.
pub fn xcl_sphi(v: i64) -> i64 {
    al_wrap(((v >> 25) - 2097152))
}

/// True for stack pointer kinds (X or SP).
pub fn xcl_stk_p(v: i64) -> bool {
    ((xcl_k(v) == 4) || (xcl_k(v) == 5))
}

/// Smaller / larger of two integers.
pub fn xcl_min(a: i64, b: i64) -> i64 {
    if (a < b) {
        a
    } else {
        b
    }
}

pub fn xcl_max(a: i64, b: i64) -> i64 {
    if (a > b) {
        a
    } else {
        b
    }
}

/// Least upper bound of two abstract values (`2` secret > `15` undef/clobbered > `22/30` verdict > pointers/scalars).
pub fn xcl_join(a: i64, b: i64) -> i64 {
    if (a == b) {
        a
    } else if ((a == 2) || (b == 2)) {
        2
    } else if ((a == 15) || (b == 15)) {
        15
    } else if (al_truthy(&(xcl_verdict_p(a))) || al_truthy(&(xcl_verdict_p(b)))) {
        22
    } else if ((xcl_k(a) == 5) && (xcl_k(b) == 5)) {
        xcl_spv(xcl_min(xcl_splo(a), xcl_splo(b)), xcl_max(xcl_sphi(a), xcl_sphi(b)))
    } else if (al_truthy(&(xcl_stk_p(a))) || al_truthy(&(xcl_stk_p(b))) || (a == 7) || (b == 7)) {
        4
    } else if (al_truthy(&(xcl_global_p(a))) && al_truthy(&(xcl_global_p(b)))) {
        27
    } else if (al_truthy(&(xcl_tcb_hi_p(a))) && al_truthy(&(xcl_tcb_hi_p(b)))) {
        51
    } else if ((a == 0) || (b == 0) || (xcl_k(a) == 3) || (xcl_k(b) == 3)) {
        0
    } else if (((a == 6) || (a == 14)) && ((b == 6) || (b == 14))) {
        6
    } else if ((a == 14) && (xcl_k(b) == 1)) {
        xcl_join(xcl_pv(1), b)
    } else if ((b == 14) && (xcl_k(a) == 1)) {
        xcl_join(a, xcl_pv(1))
    } else if ((xcl_k(a) == 1) && (xcl_k(b) == 1)) {
        if ((xcl_ub(a) < 0) || (xcl_ub(b) < 0)) {
            1
        } else {
            xcl_pv(xcl_max(xcl_ub(a), xcl_ub(b)))
        }
    } else {
        1
    }
}

/// Join with widening: a growing stack range becomes X and a growing public bound becomes unbounded.
pub fn xcl_widen(old: i64, new: i64) -> i64 {
    let j = xcl_join(old, new);
    if (j == old) {
        old
    } else if (xcl_k(j) == 5) {
        4
    } else if (xcl_k(j) == 1) {
        1
    } else {
        j
    }
}

/// Result of an arithmetic instruction over value v: secret (2), clobbered (15), and verdict (22/30 -> 22) propagate;
/// stack pointers and upper sentinel (7) become X (4); context/global/TCB (`k == 3` or `M = 0`) becomes M (0); cs-id -> 1.
pub fn xcl_norm(v: i64) -> i64 {
    if (v == 2) {
        2
    } else if (v == 15) {
        15
    } else if al_truthy(&(xcl_verdict_p(v))) {
        22
    } else if (al_truthy(&(xcl_stk_p(v))) || (v == 7)) {
        4
    } else if ((v == 0) || (xcl_k(v) == 3)) {
        0
    } else {
        1
    }
}

/// Value of register key k.
pub fn xcl_rv(st: Val, k: i64) -> i64 {
    al_vec_ref(al_at(st, 0), k)
}

/// State with register key k set to v.
pub fn xcl_set(st: Val, k: i64, v: i64) -> Val {
    vec![i64_vec_set(al_at(st, 0), k, v), al_at(st, 1)]
}

/// Value of frame cell c (never-written cells are secret fail-closed).
pub fn xcl_cget(st: Val, c: i64) -> i64 {
    al_map_get_or(al_at(st, 1), c, 2)
}

/// State with frame cell c set to v.
pub fn xcl_cput(st: Val, c: i64, v: i64) -> Val {
    vec![al_at(st, 0), map_put(al_at(st, 1), c, v)]
}

/// Frame cell holding byte offset off (relative to the entry stack pointer).
pub fn xcl_ckey(off: i64) -> i64 {
    (al_wrap((off + 1048576)) >> 2)
}

/// Byte offset of the first byte of frame cell c.
pub fn xcl_coff(c: i64) -> i64 {
    al_wrap((al_wrap((c * 4)) - 1048576))
}

/// Entry state: every register public, the stack pointer at offset 0, argument registers from `args` (key . value).
/// Slots 85 (`gs-tcb-active` = 0), 86 (`active-catch-idx` = -1), 87 (`policy-progress` = 0), 88 (`tc-helper-last-load` = -1).
pub fn xcl_init_st(spk: i64, args: Val) -> Val {
    let st = xcl_set(vec![vec![1; (89) as usize], HashMap::new()], spk, xcl_spv(0, 0));
    xcl_set(xcl_set(xcl_set(xcl_set(xcl_set(xcl_set(xcl_set_args(st, args), 81, -1), 84, 0), 85, 0), 86, -1), 87, 0), 88, -1)
}

/// State with every (key . value) of args written.
pub fn xcl_set_args(st: Val, args: Val) -> Val {
    if args.is_none() {
        st
    } else {
        xcl_set_args(xcl_set(st, head(head(args)), tail(head(args))), tail(args))
    }
}

/// Pointwise join (widening when w) of frame cell maps `a` and `b` without `map-keys` sorting.
/// Enforce lattice: public < absent (unwritten -> secret on read) < 2 (secret-written -> must wipe on ret).
// local
fn xcl_cjoin_maps(a: Val, b: Val, w: bool) -> Val {
    if al_eq(a, b) {
        a
    } else {
        let s1 = al_map_fold((|acc, c: i64, x: i64| {
            if b.contains_key(c) {
                let y = b.get(c);
                map_put(acc, c, (if (x == y) { x } else { (if al_truthy(&(w)) { xcl_widen(x, y) } else { xcl_join(x, y) }) }))
            } else if (x == 2) {
                map_put(acc, c, 2)
            } else {
                acc
            }
        }), HashMap::new(), a);
        al_map_fold((|acc, c: i64, y: i64| {
            if (a.contains_key(c) || (!(y == 2))) {
                acc
            } else {
                map_put(acc, c, 2)
            }
        }), s1, b)
    }
}

/// Pointwise join of register keys i..80 into the i64-vec acc.
pub fn xcl_rjoin(acc: Val, ra: Val, rb: Val, i: i64, w: bool) -> Val {
    if (i > 80) {
        acc
    } else {
        let x = al_vec_ref(ra, i);
        let y = al_vec_ref(rb, i);
        let v = (if (x == y) { x } else { (if al_truthy(&(w)) { xcl_widen(x, y) } else { xcl_join(x, y) }) });
        xcl_rjoin((if (v == x) { acc } else { i64_vec_set(acc, i, v) }), ra, rb, al_wrap((i + 1)), w)
    }
}

/// Join of two states (widening when w); the compare tuple (81..83) survives only when all three slots match.
pub fn xcl_sjoin(a: Val, b: Val, w: bool) -> Val {
    let ra = al_at(a, 0);
    let rb = al_at(b, 0);
    let r0 = xcl_rjoin(ra, ra, rb, 0, w);
    let cmp_ok = ((ra[81] == rb[81]) && ((ra[82] == rb[82]) && (ra[83] == rb[83])));
    let r1 = if al_truthy(&(cmp_ok)) {
        r0
    } else {
        i64_vec_set(i64_vec_set(i64_vec_set(r0, 81, -1), 82, -1), 83, 0)
    };
    let va = ra[84];
    let vb = rb[84];
    let r2 = (if (va >= vb) { r1 } else { i64_vec_set(r1, 84, vb) });
    let ga = ra[85];
    let gb = rb[85];
    let r3 = i64_vec_set(r2, 85, (if (ga == gb) { ga } else { 2 }));
    let ca = ra[86];
    let cb = rb[86];
    let r4 = i64_vec_set(r3, 86, (if (ca == cb) { ca } else { -1 }));
    let pa = ra[87];
    let pb = rb[87];
    let r5 = i64_vec_set(r4, 87, (pa & pb));
    let la = ra[88];
    let lb = rb[88];
    let r6 = i64_vec_set(r5, 88, (if (la == lb) { la } else { -1 }));
    let cs = xcl_cjoin_maps(al_at(a, 1), al_at(b, 1), w);
    vec![r6, cs]
}

/// True when register vectors agree on keys i..88.
pub fn xcl_req(ra: Val, rb: Val, i: i64) -> bool {
    if (i > 88) {
        true
    } else if (al_vec_ref(ra, i) == al_vec_ref(rb, i)) {
        xcl_req(ra, rb, al_wrap((i + 1)))
    } else {
        None
    }
}

/// State equality without `map-keys` allocation/sorting.
pub fn xcl_seq(a: Val, b: Val) -> bool {
    let ma = al_at(a, 1);
    let mb = al_at(b, 1);
    if al_truthy(&(xcl_req(al_at(a, 0), al_at(b, 0), 0))) {
        if al_eq(ma, mb) {
            true
        } else {
            if (ma.len() == mb.len()) {
                al_map_fold((|ok: bool, k: i64, va: i64| -> bool {
                    (if al_truthy(&(ok)) { (mb.contains_key(k) && (va == mb.get(k))) } else { None })
                }), true, ma)
            } else {
                None
            }
        }
    } else {
        None
    }
}

/// Classify the address of mem: (vec kind lo hi) with kind 0 = stack bytes [lo, hi], 1 = stack at unknown offset,
/// 2 = context field lo, 3 = public pointer, 4 = pc-relative global, 5 = secret/verdict address, 7 = clobbered address.
pub fn xcl_ea(st: Val, mem: Val) -> Val {
    let b = al_at(mem, 0);
    let x = al_at(mem, 1);
    let d = al_at(mem, 2);
    let bv = (if (b >= 0) { xcl_rv(st, b) } else { 1 });
    let xv = (if (x >= 0) { xcl_rv(st, x) } else { xcl_pv(0) });
    if ((bv == 2) || (xv == 2) || al_truthy(&(xcl_verdict_p(bv))) || al_truthy(&(xcl_verdict_p(xv)))) {
        vec![5, 0, 0]
    } else if ((bv == 15) || (xv == 15)) {
        vec![7, 0, 0]
    } else if ((b == -2) || ((b == -1) && (x == -1))) {
        vec![4, 0, 0]
    } else if al_truthy(&(xcl_stk_p(xv))) {
        vec![1, 0, 0]
    } else if (xcl_k(bv) == 5) {
        let u = xcl_ub(xv);
        if ((u < 0) || (u > 1000000) || (al_wrap((xcl_sphi(bv) - xcl_splo(bv))) > 1000000)) {
            vec![1, 0, 0]
        } else {
            vec![
                0,
                al_wrap((xcl_splo(bv) + d)),
                al_wrap((al_wrap((xcl_sphi(bv) + d)) + al_wrap((u * al_at(mem, 5)))))
            ]
        }
    } else if (bv == 4) {
        vec![1, 0, 0]
    } else if ((bv == 83) && (x >= 0) && (!(xv == 0)) && (!(xcl_k(xv) == 3)) && (!(xv == 43))) {
        vec![2, d, 83]
    } else if ((bv == 0) || (xv == 0) || (bv == 43) || ((xcl_k(bv) == 3) && (x >= 0)) || (xcl_k(xv) == 3)) {
        vec![6, 0, 0]
    } else if ((xcl_k(bv) == 3) && (x < 0)) {
        vec![2, d, bv]
    } else {
        vec![3, 0, 0]
    }
}

/// Join of cells c..ce starting from acc.
pub fn xcl_cjoin_range(st: Val, c: i64, ce: i64, acc: i64) -> i64 {
    if (c > ce) {
        acc
    } else {
        xcl_cjoin_range(st, al_wrap((c + 1)), ce, xcl_join(acc, xcl_cget(st, c)))
    }
}

/// Join of every recorded frame cell starting from acc.
pub fn xcl_call_join(st: Val, ks: Val, acc: i64) -> i64 {
    if ks.is_none() {
        acc
    } else {
        xcl_call_join(st, tail(ks), xcl_join(acc, xcl_cget(st, head(ks))))
    }
}

/// Value loaded from address class ea with width w (pubm: every public pointer reads public data).
/// SP(lo, hi) and C survive only across an exact 4-byte-aligned 8-byte reload whose upper cell holds the
/// wide-pointer sentinel 7; all other loads normalize SP -> X and C/7 -> P.
pub fn xcl_load(st: Val, ea: Val, w: i64, pubm: bool) -> i64 {
    xcl_load_ex(st, ea, w, pubm, 0)
}

/// Policy-aware variant of `xcl-load`: enforces exact provenance subkinds for slow trampolines (`pk == 6`) and
/// AArch64 TC save/restore helpers (`pk == 7`) without changing HW leaf (`pk 0..3`) behavior (`sub == 3`).
pub fn xcl_load_ex(st: Val, ea: Val, w: i64, pubm: bool, pk: i64) -> i64 {
    let k = al_at(ea, 0);
    if (k == 0) {
        let lo = al_at(ea, 1);
        let exact = (lo == al_at(ea, 2));
        let al = ((lo & 3) == 0);
        let c0 = xcl_ckey(lo);
        let ce = xcl_ckey(al_wrap((al_at(ea, 2) + al_wrap((w - 1)))));
        let v0 = xcl_cget(st, c0);
        if (al_truthy(&(exact)) &&
            al_truthy(&(al)) &&
            (w == 8) &&
            ((xcl_k(v0) == 3) || (xcl_k(v0) == 5) || (xcl_k(v0) == 6) || al_truthy(&(xcl_cs_p(v0)))) &&
            (xcl_cget(st, al_wrap((c0 + 1))) == 7)) {
            v0
        } else {
            let v = xcl_cjoin_range(st, al_wrap((c0 + 1)), ce, v0);
            if (v == 2) {
                2
            } else if ((xcl_k(v) == 1) && (xcl_ub(v) >= 0)) {
                if (c0 == ce) {
                    v
                } else if (al_truthy(&(exact)) &&
                    al_truthy(&(al)) &&
                    (w <= 8) &&
                    (xcl_cjoin_range(st, al_wrap((c0 + 2)), ce, xcl_cget(st, al_wrap((c0 + 1)))) == xcl_pv(0))) {
                    v0
                } else {
                    1
                }
            } else {
                xcl_norm(v)
            }
        }
    } else if (k == 1) {
        2
    } else if (k == 2) {
        let d = al_at(ea, 1);
        let sub = al_at(ea, 2);
        if (sub == 3) {
            1
        } else if (sub == 67) {
            if ((d < 0) || (al_wrap((d + w)) > 40)) {
                2
            } else if ((d < 24) && (al_wrap((d + w)) > 16)) {
                2
            } else if ((d == 24) && (w == 8)) {
                83
            } else {
                1
            }
        } else if (sub == 75) {
            if ((d < 0) || (al_wrap((d + w)) > 56)) {
                2
            } else if ((d < 24) && (al_wrap((d + w)) > 16)) {
                2
            } else if ((d == 40) && (w == 8)) {
                83
            } else {
                1
            }
        } else if (sub == 83) {
            2
        } else if (sub == 11) {
            if (d == 0) {
                11
            } else if (d == 208) {
                19
            } else if (d == 344) {
                al_map_get_or(al_at(st, 1), -1, 1)
            } else if (d == 352) {
                al_map_get_or(al_at(st, 1), -2, 1)
            } else if (d == 360) {
                27
            } else if (d == 70032) {
                43
            } else {
                1
            }
        } else if al_truthy(&(xcl_tcb_hi_p(sub))) {
            1
        } else if al_truthy(&(xcl_global_p(sub))) {
            1
        } else if ((sub == 35) &&
            (((pk == 7) && (d >= 0) && (al_wrap((d + w)) <= 120)) ||
                ((pk == 8) && (d >= 0) && (al_wrap((d + w)) <= 136)))) {
            if ((d == 0) && (w == 8)) {
                19
            } else if ((d == 48) && (w == 8)) {
                27
            } else if ((pk == 8) && (d == 128) && (w == 8)) {
                38
            } else {
                1
            }
        } else {
            2
        }
    } else if ((k == 4) || al_truthy(&(pubm))) {
        1
    } else {
        2
    }
}

/// Part of a store of v that lands in the cell at byte o: SP(lo, hi), C subkinds, and NZ/EXACT1 stay only on exact
/// 4-byte-aligned 8-byte stores (low cell holds v, upper cell holds sentinel 7); bounds below 2^32 stay on the first
/// cell with P(0) above; unaligned or mismatched-width stores normalize SP -> X and C/bounds -> P.
pub fn xcl_cell_v(v: i64, o: i64, lo: i64, w: i64) -> i64 {
    let k = xcl_k(v);
    if ((k == 6) || al_truthy(&(xcl_cs_p(v)))) {
        if ((w == 8) && ((lo & 3) == 0)) {
            if (o == lo) {
                v
            } else {
                7
            }
        } else if al_truthy(&(xcl_verdict_p(v))) {
            22
        } else {
            1
        }
    } else if ((k == 3) || (k == 5)) {
        if ((w == 8) && ((lo & 3) == 0)) {
            if (o == lo) {
                v
            } else {
                7
            }
        } else {
            xcl_norm(v)
        }
    } else if ((w > 4) && (!((lo & 3) == 0))) {
        if (v == xcl_pv(0)) {
            v
        } else {
            xcl_norm(v)
        }
    } else if ((w <= 4) || (!(k == 1)) || (xcl_ub(v) < 0)) {
        v
    } else if (xcl_ub(v) >= 4294967296) {
        1
    } else if (o == lo) {
        v
    } else {
        xcl_pv(0)
    }
}

/// Store v over bytes [lo, hi + w): cells fully covered by an exact (lo = hi) store take v; weak stores join into
/// already-written cells and record only secrets into previously unwritten cells (preserving unwritten-read secrecy).
pub fn xcl_cstore(st: Val, c: i64, ce: i64, lo: i64, end: i64, v: i64, strong: bool) -> Val {
    if (c > ce) {
        st
    } else {
        let o = xcl_coff(c);
        let full = (if al_truthy(&(strong)) { ((o >= lo) && (al_wrap((o + 4)) <= end)) } else { None });
        let cv = xcl_cell_v(v, o, lo, al_wrap((end - lo)));
        let nv = xcl_norm(v);
        let st1 = (if al_truthy(&(full)) { xcl_cput(st, c, cv) } else { (if (al_at(st, 1)).contains_key(c) { xcl_cput(st, c, xcl_join(xcl_cget(st, c), nv)) } else { (if (nv == 2) { xcl_cput(st, c, 2) } else { st }) }) });
        xcl_cstore(st1, al_wrap((c + 1)), ce, lo, end, v, strong)
    }
}

/// Join v into every frame cell from the stack pointer value sp up to the entry stack pointer and every recorded cell.
pub fn xcl_smear(st: Val, sp: i64, v: i64) -> Val {
    let lo = (if (xcl_k(sp) == 5) { xcl_splo(sp) } else { 0 });
    let st1 = xcl_cstore(st, xcl_ckey(lo), al_wrap((xcl_ckey(0) - 1)), lo, 0, v, None);
    let cm = al_at(st1, 1);
    vec![
        al_at(st1, 0),
        al_map_fold((|acc, c: i64, cv: i64| {
            map_put(acc, c, xcl_join(cv, v))
        }), cm, cm)
    ]
}

/// Store v of width w at address class ea: (pair state error-or-nil).
pub fn xcl_store(st: Val, ea: Val, w: i64, v: i64, sp: i64) -> Val {
    xcl_store_ex(st, ea, w, v, sp, 0)
}

/// Policy-kind variant of `xcl-store`.
pub fn xcl_store_ex(st: Val, ea: Val, w: i64, v: i64, sp: i64, pk: i64) -> Val {
    xcl_store_pol(st, ea, w, v, sp, vec![pk, 0])
}

/// ChaCha20 HW leaf policy tag (`'cc-blk` = 40B ctx/outp@24, `'cc-xor` = 56B ctx/outp@40), or nil.
// local
fn xcl_cc_leaf_tag(pol: Val) -> Val {
    if ((!pol.is_none()) && (pol.len() > 3)) {
        al_at(pol, 3)
    } else {
        None
    }
}

/// Exact byte-range check for ChaCha20 HW leaf ctx loads (`67` = 40 B block ctx, `75` = 56 B xor ctx).
// local
fn xcl_cc_ctx_load_err(sub: i64, d: i64, w: i64) -> Option<String> {
    if ((sub == 67) && ((d < 0) || (al_wrap((d + w)) > 40))) {
        "ChaCha20 block ctx load out of 40B bounds"
    } else if ((sub == 75) && ((d < 0) || (al_wrap((d + w)) > 56))) {
        "ChaCha20 xor ctx load out of 56B bounds"
    } else {
        None
    }
}

/// Policy-aware variant of `xcl-store`: enforces strict provenance separation on TCB (`11`), TCB_HI (`51+`),
/// write-only CATCH_REC (`19`), read-only GLOBAL (`27`), bounded TC_SAVE_BUF (`35`), CALLER_FP (`59`),
/// ChaCha20 ctx (`67`/`75`) and declared `outp` role (`83`), clears stale trap FP/SP (`-1`/`-2`) and invalidated
/// save-buffer token (`-3`), enforces `pk == 8` entry `buf[128]`/`TCB[360]` pairing, and splits `st[84]` on `EXACT1 (14)`.
pub fn xcl_store_pol(st: Val, ea: Val, w: i64, v: i64, sp: i64, pol: Val) -> Val {
    let k = al_at(ea, 0);
    let vk = xcl_k(v);
    let pk = (if pol.is_none() { 0 } else { al_at(pol, 0) });
    let cc = xcl_cc_leaf_tag(pol);
    let sub_p = (if ((!pol.is_none()) && (pol.len() > 2)) { al_at(pol, 2) } else { None });
    if (k == 0) {
        let lo = al_at(ea, 1);
        let end = al_wrap((al_at(ea, 2) + w));
        if (end > 0) {
            cons(st, "stack store above the entry stack pointer")
        } else {
            let exact = (lo == al_at(ea, 2));
            let is_flag1 = if (pk == 6) {
                if al_truthy(&(exact)) {
                    (
                        (w == 8) &&
                        (
                            (v == 14) &&
                            ((xcl_rv(st, 84) == 0) && ((!(xcl_k(sp) == 5)) || (al_wrap((lo - xcl_splo(sp))) > 32)))
                        )
                    )
                } else {
                    None
                }
            } else {
                None
            };
            let st1 = xcl_cstore(st, xcl_ckey(lo), xcl_ckey(al_wrap((end - 1))), lo, end, v, exact);
            let st2 = xcl_shim_inval_sb_tok(st1, lo, end);
            cons((if al_truthy(&(is_flag1)) { xcl_set(st2, 84, 2) } else { st2 }), None)
        }
    } else if (k == 1) {
        cons(
            xcl_smear(st, sp, v),
            (if (!cc.is_none()) { "unbounded stack store in ChaCha20 HW leaf" } else { (if (v == 2) { "secret stored to the stack at an unbounded offset" } else { None }) })
        )
    } else if ((k == 2) && (!(al_at(ea, 2) == 3))) {
        let d = al_at(ea, 1);
        let sub = al_at(ea, 2);
        let pub_sc = if (vk == 1) {
            true
        } else {
            if (v == 6) {
                true
            } else {
                (if (v == 14) { true } else { (if (v == 38) { true } else { xcl_cs_p(v) }) })
            }
        };
        if (sub == 83) {
            if (d < 0) {
                cons(st, "negative offset store through ChaCha20 outp forbidden")
            } else if al_truthy(&(xcl_stk_p(v))) {
                cons(st, "stack pointer stored outside the frame")
            } else if ((vk == 3) || (v == 0)) {
                cons(st, "context/global pointer stored into output buffer")
            } else if (v == 15) {
                cons(st, "clobbered/undefined value stored into output buffer")
            } else if al_truthy(&(xcl_verdict_p(v))) {
                cons(st, "verdict value stored into output buffer")
            } else {
                cons(st, None)
            }
        } else if ((sub == 67) || (sub == 75)) {
            cons(st, "store into read-only ChaCha20 ctx forbidden")
        } else if ((v == 2) || al_truthy(&(xcl_verdict_p(v)))) {
            cons(st, "secret or verdict stored into TCB/context memory")
        } else if (v == 15) {
            cons(st, "clobbered/undefined value stored into TCB/context memory")
        } else if (sub == 11) {
            if (d == 0) {
                cons(st, "TCB self-pointer [TCB+0] is read-only")
            } else if (d == 208) {
                if ((v == 19) || (v == xcl_pv(0))) {
                    cons(st, None)
                } else {
                    cons(st, "invalid non-CATCH_REC value stored to TCB catch-stack head [TCB+208]")
                }
            } else if ((d == 344) || (d == 352)) {
                let ck = (if (d == 344) { -1 } else { -2 });
                if ((w == 8) && ((vk == 5) || ((pk == 8) && (d == 344) && (v == 59)))) {
                    cons(xcl_cput(st, ck, v), None)
                } else if al_truthy(&(pub_sc)) {
                    cons(xcl_cput(st, ck, 1), None)
                } else {
                    cons(st, "invalid value stored to TCB trap FP/SP")
                }
            } else if ((pk == 8) && al_eq(sub_p, sym("entry")) && (d < 368) && (al_wrap((d + w)) > 360)) {
                xcl_shim_p8_tcb360_store(st, d, w, v)
            } else if (d == 360) {
                if al_truthy(&(xcl_global_p(v))) {
                    let ci = xcl_global_ci(v);
                    cons((if ((pk == 6) && (ci >= 0)) { xcl_set(st, 86, ci) } else { st }), None)
                } else if al_truthy(&(pub_sc)) {
                    cons(st, None)
                } else {
                    cons(st, "invalid value stored to TCB trap IP [TCB+360]")
                }
            } else if (d == 70032) {
                if ((v == 43) || al_truthy(&(pub_sc))) {
                    cons(st, None)
                } else {
                    cons(st, "invalid value stored to TCB saved gs_base")
                }
            } else if al_truthy(&(pub_sc)) {
                cons(st, None)
            } else {
                cons(st, "pointer/SP value stored to scalar TCB slot")
            }
        } else if al_truthy(&(xcl_tcb_hi_p(sub))) {
            if al_truthy(&(pub_sc)) {
                cons(st, None)
            } else {
                cons(st, "non-scalar value stored to shifted TCB slot")
            }
        } else if (sub == 59) {
            if ((pk == 8) && (d == -8) && (w == 8) && (v == xcl_pv(0))) {
                cons(st, None)
            } else {
                cons(st, "invalid store through caller frame pointer")
            }
        } else if (sub == 19) {
            if ((d == 0) && ((v == 19) || (v == xcl_pv(0)))) {
                cons(st, None)
            } else if ((d == 8) && ((vk == 5) || ((pk == 8) && (v == 59)))) {
                cons(st, None)
            } else if ((d == 16) && (vk == 5)) {
                cons(st, None)
            } else if ((d == 24) && al_truthy(&(xcl_global_p(v)))) {
                cons(st, None)
            } else {
                cons(st, "invalid offset or value stored to CATCH_REC")
            }
        } else if ((sub == 35) && (pk == 8)) {
            xcl_shim_p8_buf_store(st, d, w, v, pub_sc, sub_p)
        } else if ((sub == 35) && (pk == 7)) {
            if (!((d >= 0) && (al_wrap((d + w)) <= 120))) {
                cons(st, "TC save buffer store outside valid range")
            } else if ((d == 0) && ((v == 19) || al_truthy(&(pub_sc)))) {
                cons(st, None)
            } else if ((d == 48) && (al_truthy(&(xcl_global_p(v))) || al_truthy(&(pub_sc)))) {
                cons(st, None)
            } else if al_truthy(&(pub_sc)) {
                cons(st, None)
            } else {
                cons(st, "invalid value stored to TC save buffer")
            }
        } else if al_truthy(&(xcl_global_p(sub))) {
            cons(st, "plain store to GLOBAL memory forbidden")
        } else {
            cons(st, "store through disallowed context subkind")
        }
    } else if (k == 5) {
        cons(st, "secret-indexed memory access")
    } else if (k == 7) {
        cons(st, "clobbered/undefined register used as memory address")
    } else if (!cc.is_none()) {
        cons(st, "ChaCha20 HW leaf store outside declared outp buffer")
    } else if al_truthy(&(xcl_stk_p(v))) {
        cons(st, "stack pointer stored outside the frame")
    } else if (((v == 2) || (v == 15) || al_truthy(&(xcl_verdict_p(v)))) && (k == 2)) {
        cons(st, "secret/clobbered/verdict stored into the public context struct")
    } else if (((v == 2) || (v == 15) || al_truthy(&(xcl_verdict_p(v)))) && (k == 4)) {
        cons(st, "secret/clobbered/verdict stored to pc-relative global memory")
    } else if (((v == 2) || (v == 15) || al_truthy(&(xcl_verdict_p(v)))) && (k == 6)) {
        cons(
            st,
            "secret/clobbered/verdict stored through a pointer that may alias context or global memory"
        )
    } else if (((vk == 3) || (v == 0)) && ((k == 2) || (k == 4) || (k == 6))) {
        cons(st, "context/global pointer stored into public-read memory")
    } else {
        cons(st, None)
    }
}

/// Join of the values of register keys ks starting from acc (-1 = no value yet).
pub fn xcl_jkeys(st: Val, ks: Val, acc: i64) -> i64 {
    if ks.is_none() {
        acc
    } else {
        xcl_jkeys(st, tail(ks), {
            let v = xcl_rv(st, head(ks));
            if (acc == -1) {
                v
            } else {
                xcl_join(acc, v)
            }
        })
    }
}

/// Write v to every key of ks (the flags key fk records public/secret/verdict/undef) and refresh the compare slots.
pub fn xcl_wkeys(st: Val, ks: Val, v: i64, fk: i64) -> Val {
    if ks.is_none() {
        st
    } else {
        let k = head(ks);
        let fv = (if (v == 2) { 2 } else { (if (v == 15) { 15 } else { (if al_truthy(&(xcl_verdict_p(v))) { 22 } else { 1 }) }) });
        let st1 = xcl_set(st, k, (if (k == fk) { fv } else { v }));
        let a = xcl_rv(st1, 81);
        xcl_wkeys(if ((a >= 0) && (!(k == fk)) && ((k == a) || (k == xcl_rv(st1, 82)))) {
            xcl_set(st1, 81, -1)
        } else {
            st1
        }, tail(ks), v, fk)
    }
}

/// Record the compare facts of ins (a b imm) or clear them when ins writes the flags without a compare.
pub fn xcl_cmp_slots(st: Val, ins: Val, fk: i64) -> Val {
    let c = al_at(ins, 10);
    if (!c.is_none()) {
        xcl_set(xcl_set(xcl_set(st, 81, al_at(c, 0)), 82, al_at(c, 1)), 83, al_at(c, 2))
    } else if al_truthy(&(xcl_int_in_p(fk, al_at(ins, 2)))) {
        xcl_set(st, 81, -1)
    } else {
        st
    }
}

/// Finish an instruction: write v to its destinations, zero its zero-destinations, store to memory when it writes
/// memory, refresh compare facts. Returns (pair state errors).
pub fn xcl_finish(st: Val, ins: Val, v: i64, av: Val, errs: Val) -> Val {
    let fk = al_at(av, 1);
    let pol = (if (av.len() > 4) { al_at(av, 4) } else { None });
    let st1 = xcl_wkeys(st, al_at(ins, 2), v, fk);
    let st2 = xcl_wkeys(st1, (if (al_at(ins, 8)).is_none() { None } else { al_at(ins, 8) }), 1, fk);
    let mem = al_at(ins, 4);
    let r = if ((!mem.is_none()) && (al_at(mem, 4) >= 2)) {
        xcl_store_pol(st2, xcl_ea(st, mem), al_at(mem, 3), v, xcl_rv(st, al_at(av, 0)), pol)
    } else {
        cons(st2, None)
    };
    cons(xcl_cmp_slots(head(r), ins, fk), (if tail(r).is_none() { errs } else { cons(tail(r), errs) }))
}

/// Value read through the load operand of ins (or `none` when it has none), failing closed on secret-indexed
/// addresses and (for secret-bearing leaves, pubm=nil) stack loads at or above the entry stack pointer
/// (except exact incoming caller stack-arg slots on 12-arg AEAD C-ABI shims).
pub fn xcl_mload(st: Val, ins: Val, pubm: bool) -> (i64, Val) {
    xcl_mload_ex(st, ins, pubm, None, "")
}

/// Policy-aware variant of `xcl-mload`.
pub fn xcl_mload_ex(st: Val, ins: Val, pubm: bool, pol: Val, arch: String) -> (i64, Val) {
    let mem = al_at(ins, 4);
    if (mem.is_none() || (al_at(mem, 4) == 2)) {
        cons(-1, None)
    } else {
        let ea = xcl_ea(st, mem);
        let pk = (if pol.is_none() { 0 } else { al_at(pol, 0) });
        if (al_at(ea, 0) == 5) {
            cons(2, "secret-indexed memory access")
        } else if (al_at(ea, 0) == 7) {
            cons(15, "clobbered/undefined register used as memory address")
        } else if ((pk >= 4) && (al_at(ea, 0) == 1)) {
            cons(2, "stack load at unbounded or unproved offset")
        } else if ((al_at(ea, 0) == 2) && (al_at(ea, 2) == 19) && (!(al_at(mem, 4) == 0))) {
            cons(2, "load from write-only CATCH_REC")
        } else if ((al_at(ea, 0) == 2) && (al_at(ea, 2) == 59) && (!(al_at(mem, 4) == 0))) {
            cons(2, "load through caller frame pointer forbidden")
        } else if ((al_at(ea, 0) == 2) &&
            (!(al_at(mem, 4) == 0)) &&
            (!((xcl_cc_ctx_load_err(al_at(ea, 2), al_at(ea, 1), al_at(mem, 3))).is_none()))) {
            cons(2, xcl_cc_ctx_load_err(al_at(ea, 2), al_at(ea, 1), al_at(mem, 3)))
        } else if ((!xcl_cc_leaf_tag(pol).is_none()) && (al_at(ea, 0) == 6) && (!(al_at(mem, 4) == 0))) {
            cons(2, "pointer arithmetic on ctx/outp in ChaCha20 HW leaf (fail closed)")
        } else if ((al_at(ea, 0) == 2) &&
            (al_at(ea, 2) == 35) &&
            (!((xcl_shim_p8_buf_load_err(st, pol, al_at(ea, 1), al_at(mem, 3))).is_none()))) {
            cons(2, xcl_shim_p8_buf_load_err(st, pol, al_at(ea, 1), al_at(mem, 3)))
        } else if ((!al_truthy(&(pubm))) && (al_at(ea, 0) == 0) && (al_wrap((al_at(ea, 2) + al_at(mem, 3))) > 0)) {
            if ((!pol.is_none()) &&
                (al_at(ea, 1) == al_at(ea, 2)) &&
                al_truthy(&(xcl_shim_stack_arg_ok_p(arch, pol, al_at(ea, 1), al_wrap((al_at(ea, 2) + al_at(mem, 3))))))) {
                cons(1, None)
            } else {
                cons(2, "stack load above the entry stack pointer")
            }
        } else {
            cons((if al_truthy(&(pubm)) { 1 } else { xcl_load_ex(st, ea, al_at(mem, 3), pubm, pk) }), None)
        }
    }
}

/// Store-address check for stores whose value is computed later: a secret or clobbered base/index is an error.
pub fn xcl_saddr_err(st: Val, ins: Val) -> Val {
    let mem = al_at(ins, 4);
    if ((!mem.is_none()) && (al_at(mem, 4) == 2)) {
        let ek = al_at(xcl_ea(st, mem), 0);
        if (ek == 5) {
            "secret-indexed memory access"
        } else if (ek == 7) {
            "clobbered/undefined register used as memory address"
        } else {
            None
        }
    } else {
        None
    }
}

/// Value of an add-immediate: stack offsets shift, context/global pointers downgrade to M (0) for HW leaves
/// (or stay C for slow trampolines/TC helpers `pk >= 6` so TCB+imm accesses remain classified as TCB).
pub fn xcl_addi_v(v: i64, imm: i64) -> i64 {
    xcl_addi_v_ex(v, imm, 0)
}

/// Policy-aware variant of `xcl-addi-v` with strict provenance transitions for TCB/CATCH_REC/GLOBAL/TCB_HI.
pub fn xcl_addi_v_ex(v: i64, imm: i64, pk: i64) -> i64 {
    if (xcl_k(v) == 5) {
        xcl_spv(al_wrap((xcl_splo(v) + imm)), al_wrap((xcl_sphi(v) + imm)))
    } else if (v == 2) {
        2
    } else if (v == 15) {
        15
    } else if al_truthy(&(xcl_verdict_p(v))) {
        22
    } else if al_truthy(&(xcl_stk_p(v))) {
        4
    } else if ((pk >= 6) && (v == 11)) {
        if ((imm == 8704) || (imm == 66624)) {
            19
        } else if ((imm >= 4096) && (imm <= 1048576)) {
            xcl_tcb_hi_with_off(imm)
        } else if (imm >= 4096) {
            51
        } else {
            0
        }
    } else if (((pk == 6) || (pk == 8)) && al_truthy(&(xcl_tcb_hi_p(v)))) {
        let bo = xcl_tcb_hi_off(v);
        if ((bo >= 0) && ((al_wrap((bo + imm)) == 8704) || (al_wrap((bo + imm)) == 66624))) {
            19
        } else if ((imm >= 0) && (bo >= 0) && (al_wrap((bo + imm)) <= 1048576)) {
            xcl_tcb_hi_with_off(al_wrap((bo + imm)))
        } else if (imm >= 0) {
            51
        } else {
            0
        }
    } else if (((pk == 6) || (pk == 8)) && (v == 19) && (imm == 32)) {
        19
    } else if ((pk >= 4) && al_truthy(&(xcl_global_p(v))) && (imm >= 0) && (imm < 4096)) {
        if ((pk == 8) && (!(imm == 0))) {
            27
        } else {
            v
        }
    } else if ((v == 83) && (imm >= 0)) {
        83
    } else if ((xcl_k(v) == 3) || (v == 0)) {
        0
    } else if ((imm >= 0) && (xcl_ub(v) >= 0)) {
        xcl_pv(al_wrap((xcl_ub(v) + imm)))
    } else {
        1
    }
}

/// Value of a register add a + b: a stack pointer plus a bounded public index widens its range.
pub fn xcl_add2_v(a: i64, b: i64) -> i64 {
    if ((a == 2) || (b == 2)) {
        2
    } else if ((a == 15) || (b == 15)) {
        15
    } else if (al_truthy(&(xcl_verdict_p(a))) || al_truthy(&(xcl_verdict_p(b)))) {
        22
    } else if ((xcl_k(a) == 5) && (xcl_ub(b) >= 0)) {
        xcl_spv(xcl_splo(a), al_wrap((xcl_sphi(a) + xcl_ub(b))))
    } else if ((xcl_k(b) == 5) && (xcl_ub(a) >= 0)) {
        xcl_spv(xcl_splo(b), al_wrap((xcl_sphi(b) + xcl_ub(a))))
    } else if ((xcl_ub(a) >= 0) && (xcl_ub(b) >= 0)) {
        xcl_pv(al_wrap((xcl_ub(a) + xcl_ub(b))))
    } else {
        xcl_norm(xcl_join(a, b))
    }
}

/// Value of `lea` of mem (materialized RIP-relative or context-derived addresses become M = 0 via xcl-norm/join;
/// for shims `pk >= 4`, RIP-relative becomes GLOBAL (27), and `[TCB + 0x2200/0x10440]` / `[CATCH_REC + 32]` become CATCH_REC (19)).
pub fn xcl_lea_v(st: Val, mem: Val) -> i64 {
    xcl_lea_v_ex(st, mem, 0)
}

/// Policy-aware variant of `xcl-lea-v`.
pub fn xcl_lea_v_ex(st: Val, mem: Val, pk: i64) -> i64 {
    let b = al_at(mem, 0);
    let x = al_at(mem, 1);
    let d = al_at(mem, 2);
    let bv = (if (b >= 0) { xcl_rv(st, b) } else { 1 });
    let xv = (if (x >= 0) { xcl_rv(st, x) } else { xcl_pv(0) });
    if ((bv == 2) || (xv == 2)) {
        2
    } else if ((bv == 15) || (xv == 15)) {
        15
    } else if (al_truthy(&(xcl_verdict_p(bv))) || al_truthy(&(xcl_verdict_p(xv)))) {
        22
    } else if ((pk >= 4) && (b == -2)) {
        27
    } else if (b == -2) {
        0
    } else if ((pk == 6) && (bv == 11) && (x < 0)) {
        if ((d == 8704) || (d == 66624)) {
            19
        } else if ((d >= 4096) && (d <= 1048576)) {
            xcl_tcb_hi_with_off(d)
        } else if (d >= 4096) {
            51
        } else {
            0
        }
    } else if ((pk == 6) && (bv == 19) && (x < 0) && (d == 32)) {
        19
    } else if ((xcl_k(bv) == 5) && (xcl_ub(xv) >= 0)) {
        xcl_spv(al_wrap((xcl_splo(bv) + d)), al_wrap((al_wrap((xcl_sphi(bv) + d)) + al_wrap((xcl_ub(xv) * al_at(mem, 5))))))
    } else {
        xcl_norm(xcl_join(bv, xv))
    }
}

/// Push/pop/stos transfer: (pair state errors); enforces caller-window bounds on `pop` (fail closed above entry_sp).
pub fn xcl_step_stack(st: Val, ins: Val, op: i64, av: Val) -> Val {
    let spk = al_at(av, 0);
    let sp = xcl_rv(st, spk);
    let pol = (if (av.len() > 4) { al_at(av, 4) } else { None });
    let pk = (if pol.is_none() { 0 } else { al_at(pol, 0) });
    let arch = (if (av.len() > 5) { al_at(av, 5) } else { "" });
    if ((op < 10) && (!((xcl_k(sp) == 5) && (xcl_splo(sp) == xcl_sphi(sp))))) {
        cons(st, vec!["push/pop with an untracked stack pointer"])
    } else if (op == 8) {
        let o = al_wrap((xcl_splo(sp) - 8));
        xcl_finish(xcl_set(st, spk, xcl_spv(o, o)), vec![0, 0, None, None, vec![spk, -1, 0, 8, 2, 1], -1, "", None, None, 0, None, 0], xcl_rv(st, head(al_at(ins, 3))), av, None)
    } else if (op == 9) {
        let o = xcl_splo(sp);
        if ((al_wrap((o + 8)) > 0) &&
            (!((!pol.is_none()) && al_truthy(&(xcl_shim_stack_arg_ok_p(arch, pol, o, al_wrap((o + 8)))))))) {
            cons(st, vec!["stack pop above the entry stack pointer"])
        } else {
            let lv = (if (al_wrap((o + 8)) > 0) { 1 } else { xcl_load_ex(st, vec![0, o, o], 8, None, pk) });
            cons(
                xcl_set(xcl_set(xcl_set(st, spk, xcl_spv(al_wrap((o + 8)), al_wrap((o + 8)))), head(al_at(ins, 2)), lv), 81, -1),
                None
            )
        }
    } else {
        let dv = xcl_rv(st, 7);
        let cv = xcl_rv(st, 1);
        if ((dv == 2) ||
            (cv == 2) ||
            (dv == 15) ||
            (cv == 15) ||
            al_truthy(&(xcl_verdict_p(dv))) ||
            al_truthy(&(xcl_verdict_p(cv)))) {
            cons(st, vec!["secret or clobbered memory access in stos"])
        } else {
            let r = xcl_store_pol(st, (if al_truthy(&(xcl_stk_p(dv))) { vec![1, 0, 0] } else { (if (dv == 0) { vec![6, 0, 0] } else { (if (xcl_k(dv) == 3) { vec![2, 0, dv] } else { vec![3, 0, 0] }) }) }), 1, xcl_rv(st, 0), xcl_rv(st, spk), pol);
            cons(
                xcl_set(xcl_set(xcl_set(head(r), 7, xcl_norm(dv)), 1, xcl_pv(0)), 81, -1),
                (if tail(r).is_none() { None } else { vec![tail(r)] })
            )
        }
    }
}

/// AArch64 has no red zone: tracked stack accesses must fit in the currently allocated frame
/// (except exact incoming caller stack-arg reads on 12-arg AEAD C-ABI shims).
pub fn xcl_a64_frame_err(st: Val, ins: Val, av: Val) -> Val {
    let mem = al_at(ins, 4);
    if (mem.is_none() || (!(al_at(av, 0) == 31))) {
        None
    } else {
        let ea = xcl_ea(st, mem);
        let k = al_at(ea, 0);
        let sp = xcl_rv(st, 31);
        let pol = (if (av.len() > 4) { al_at(av, 4) } else { None });
        if (k == 1) {
            "unbounded offset in AArch64 stack access"
        } else if ((k == 0) &&
            (al_at(mem, 4) == 1) &&
            (!pol.is_none()) &&
            (al_at(ea, 1) == al_at(ea, 2)) &&
            al_truthy(&(xcl_shim_stack_arg_ok_p("aarch64", pol, al_at(ea, 1), al_wrap((al_at(ea, 2) + al_at(mem, 3))))))) {
            None
        } else if ((k == 0) &&
            ((!(xcl_k(sp) == 5)) ||
                (al_at(ea, 1) < xcl_sphi(sp)) ||
                (al_wrap((al_at(ea, 2) + al_at(mem, 3))) > 0))) {
            "stack access outside the allocated frame"
        } else {
            None
        }
    }
}

/// Execute an AArch64 8B-element non-writeback `ldp`/`stp` pair (`wd == 8`, `(vec k1 k2)` in `ins[10]`)
/// by splitting into two exact 8-byte loads/stores so callee-saved GPR (`x19..x30`) and SIMD (`v8..v15`)
/// identities survive exact frame spill/reload while preserving full secret/address checks.
// local
fn xcl_step_a64_ldpstp(st: Val, ins: Val, av: Val, pubm: bool, pk: i64, arch: String, e0: Val) -> Val {
    let mem = al_at(ins, 4);
    let dir = al_at(mem, 4);
    let pair = al_at(ins, 10);
    let k1 = al_at(pair, 0);
    let k2 = al_at(pair, 1);
    let ea = xcl_ea(st, mem);
    let ek = al_at(ea, 0);
    let sp = xcl_rv(st, al_at(av, 0));
    if (ek == 5) {
        cons(st, cons("secret-indexed memory access", e0))
    } else if (ek == 7) {
        cons(st, cons("clobbered/undefined register used as memory address", e0))
    } else if ((pk >= 4) && (ek == 1)) {
        cons(st, cons("stack load at unbounded or unproved offset", e0))
    } else if (dir == 2) {
        let v1 = (if (k1 < 0) { xcl_pv(0) } else { xcl_rv(st, k1) });
        let v2 = (if (k2 < 0) { xcl_pv(0) } else { xcl_rv(st, k2) });
        let pol = (if (av.len() > 4) { al_at(av, 4) } else { None });
        let ea2 = if ((ek == 0) || (ek == 2)) {
            vec![
                ek,
                al_wrap((al_at(ea, 1) + 8)),
                (if (ek == 0) { al_wrap((al_at(ea, 2) + 8)) } else { al_at(ea, 2) })
            ]
        } else {
            ea
        };
        let r1 = xcl_store_pol(st, ea, 8, v1, sp, pol);
        let r2 = xcl_store_pol(head(r1), ea2, 8, v2, sp, pol);
        let e1 = (if tail(r1).is_none() { e0 } else { cons(tail(r1), e0) });
        let e2 = (if tail(r2).is_none() { e1 } else { cons(tail(r2), e1) });
        cons(head(r2), e2)
    } else {
        let ea2 = if ((ek == 0) || (ek == 2)) {
            vec![
                ek,
                al_wrap((al_at(ea, 1) + 8)),
                (if (ek == 0) { al_wrap((al_at(ea, 2) + 8)) } else { al_at(ea, 2) })
            ]
        } else {
            ea
        };
        let pol = (if (av.len() > 4) { al_at(av, 4) } else { None });
        let bad_c = (if ((ek == 2) && (al_at(ea, 2) == 19)) { "load from write-only CATCH_REC" } else { (if ((ek == 2) && (al_at(ea, 2) == 59)) { "load through caller frame pointer forbidden" } else { (if ((ek == 2) && (!((xcl_cc_ctx_load_err(al_at(ea, 2), al_at(ea, 1), 16)).is_none()))) { xcl_cc_ctx_load_err(al_at(ea, 2), al_at(ea, 1), 16) } else { (if ((!xcl_cc_leaf_tag(pol).is_none()) && (ek == 6)) { "pointer arithmetic on ctx/outp in ChaCha20 HW leaf (fail closed)" } else { (if ((ek == 2) && (al_at(ea, 2) == 35)) { xcl_shim_p8_buf_load_err(st, pol, al_at(ea, 1), 16) } else { None }) }) }) }) });
        let above = ((!al_truthy(&(pubm))) && ((ek == 0) && (al_wrap((al_at(ea, 2) + 16)) > 0)));
        let arg_ok = if al_truthy(&(above)) {
            if (!pol.is_none()) {
                if (al_at(ea, 1) == al_at(ea, 2)) {
                    xcl_shim_stack_arg_ok_p(arch, pol, al_at(ea, 1), al_wrap((al_at(ea, 2) + 16)))
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        };
        let e1 = (if (!bad_c.is_none()) { cons(bad_c, e0) } else { (if (al_truthy(&(above)) && (!al_truthy(&(arg_ok)))) { cons("stack load above the entry stack pointer", e0) } else { e0 }) });
        let v1 = (if ((!bad_c.is_none()) || (al_truthy(&(above)) && (!al_truthy(&(arg_ok))))) { 2 } else { (if (al_truthy(&(pubm)) || al_truthy(&(arg_ok))) { 1 } else { xcl_load_ex(st, ea, 8, pubm, pk) }) });
        let v2 = (if ((!bad_c.is_none()) || (al_truthy(&(above)) && (!al_truthy(&(arg_ok))))) { 2 } else { (if (al_truthy(&(pubm)) || al_truthy(&(arg_ok))) { 1 } else { xcl_load_ex(st, ea2, 8, pubm, pk) }) });
        let st1 = (if (k1 < 0) { st } else { xcl_set(st, k1, v1) });
        let st2 = (if (k2 < 0) { st1 } else { xcl_set(st1, k2, v2) });
        cons(xcl_set(st2, 81, -1), e1)
    }
}

/// Transfer of one non-branch instruction under arch info av (vec spk fk vkeys pubm [pol arch]): (pair state errors).
pub fn xcl_step(st: Val, ins: Val, av: Val) -> Val {
    let op = al_at(ins, 1);
    let fk = al_at(av, 1);
    let pubm = al_at(av, 3);
    let pol = (if (av.len() > 4) { al_at(av, 4) } else { None });
    let pk = (if pol.is_none() { 0 } else { al_at(pol, 0) });
    let arch = (if (av.len() > 5) { al_at(av, 5) } else { "" });
    let is_pair = (
        (op == 0) &&
        ((al_at(ins, 6) == "ldp/stp") && (vecp(al_at(ins, 10)) && (!((al_at(ins, 4)).is_none()))))
    );
    let tc_err = xcl_shim_tc_reg_err(arch, pk, ins);
    let fe = xcl_a64_frame_err(st, ins, av);
    if al_truthy(&(is_pair)) {
        let err = (if al_truthy(&(tc_err)) { tc_err } else { fe });
        let e0 = (if err.is_none() { None } else { vec![err] });
        xcl_step_a64_ldpstp(st, ins, av, pubm, pk, arch, e0)
    } else {
        let ml = xcl_mload_ex(st, ins, pubm, pol, arch);
        let lv = head(ml);
        let err = if al_truthy(&(tc_err)) {
            tc_err
        } else {
            (if al_truthy(&(fe)) { fe } else { al_or(tail(ml), || xcl_saddr_err(st, ins)) })
        };
        let e0 = (if err.is_none() { None } else { vec![err] });
        let sv = xcl_jkeys(st, al_at(ins, 3), (if (lv == -1) { -1 } else { lv }));
        let gv = (if (sv == -1) { 1 } else { sv });
        if (op == 14) {
            cons(st, None)
        } else if (op >= 8) {
            if (op <= 10) {
                xcl_step_stack(st, ins, op, av)
            } else if (op == 11) {
                xcl_finish(st, ins, xcl_addi_v_ex(xcl_rv(st, head(al_at(ins, 3))), al_at(ins, 9), pk), av, e0)
            } else if (op == 12) {
                let lv_2 = xcl_lea_v_ex(st, al_at(ins, 4), pk);
                xcl_finish(st, ins, if (al_at(ins, 3)).is_none() {
                    lv_2
                } else {
                    xcl_join(xcl_jkeys(st, al_at(ins, 3), -1), lv_2)
                }, av, e0)
            } else if (op == 13) {
                xcl_finish(st, ins, xcl_norm(gv), av, (if (gv == 2) { cons("bit scan of a secret operand", e0) } else { (if ((gv == 15) || al_truthy(&(xcl_verdict_p(gv)))) { cons("bit scan of a clobbered/verdict operand", e0) } else { e0 }) }))
            } else if (op == 16) {
                xcl_finish(st, ins, (if (xcl_k(gv) == 1) { xcl_pv(al_at(ins, 9)) } else { xcl_norm(gv) }), av, e0)
            } else if (op == 17) {
                let sc = xcl_rv(st, al_at(ins, 9));
                xcl_finish(st, ins, xcl_norm(gv), av, (if (sc == 2) { cons("secret variable shift count", e0) } else { (if ((sc == 15) || al_truthy(&(xcl_verdict_p(sc)))) { cons("clobbered/verdict variable shift count", e0) } else { e0 }) }))
            } else {
                xcl_finish(st, ins, xcl_add2_v(xcl_rv(st, head(al_at(ins, 3))), xcl_rv(st, nth(1, al_at(ins, 3)))), av, e0)
            }
        } else if (op == 2) {
            xcl_finish(st, ins, if (((pk == 6) || (pk == 8) || (!xcl_cc_leaf_tag(pol).is_none())) && (al_at(ins, 9) == 1)) {
                14
            } else {
                xcl_pv(al_at(ins, 9))
            }, av, e0)
        } else if (op == 1) {
            xcl_finish(st, ins, {
                let v = (if (lv == -1) { xcl_rv(st, head(al_at(ins, 3))) } else { lv });
                if ((v == 6) && (!(pk == 6))) {
                    1
                } else {
                    v
                }
            }, av, e0)
        } else if ((pk == 6) &&
            (al_at(ins, 6) == "test") &&
            (al_at(ins, 4)).is_none() &&
            (xav_list_len(al_at(ins, 3)) == 1) &&
            (al_at(ins, 9) >= 1) &&
            (al_at(ins, 9) <= 7) &&
            (xcl_rv(st, head(al_at(ins, 3))) == 30)) {
            xcl_finish(st, ins, 1, av, e0)
        } else {
            let res = xcl_finish(st, ins, xcl_norm(gv), av, e0);
            if ((al_at(ins, 6) == "shift") && (al_at(ins, 9) == -2)) {
                cons(xcl_wkeys(head(res), vec![fk], xcl_join(xcl_rv(st, fk), xcl_norm(gv)), fk), tail(res))
            } else {
                res
            }
        }
    }
}

/// Refine the last unsigned compare a < b / a <= b on a branch edge (taken = t): class 1 jb/lo, 2 jae/hs, 3 jbe/ls,
/// 4 ja/hi.
pub fn xcl_refine(st: Val, ins: Val, taken: bool) -> Val {
    let cls = al_at(ins, 9);
    let a = xcl_rv(st, 81);
    let lt = (if al_truthy(&(taken)) { (cls == 1) } else { (cls == 2) });
    let le = (if al_truthy(&(taken)) { (cls == 3) } else { (cls == 4) });
    if ((a < 0) || (!(al_truthy(&(lt)) || al_truthy(&(le)))) || (!(xcl_k(xcl_rv(st, a)) == 1))) {
        st
    } else {
        let b = xcl_rv(st, 82);
        let bound = (if (b < 0) { xcl_rv(st, 83) } else { xcl_ub(xcl_rv(st, b)) });
        let nb = (if al_truthy(&(lt)) { al_wrap((bound - 1)) } else { bound });
        let ua = xcl_ub(xcl_rv(st, a));
        if (bound < 0) {
            st
        } else {
            xcl_set(st, a, xcl_pv((if (ua < 0) { xcl_max(nb, 0) } else { xcl_min(ua, xcl_max(nb, 0)) })))
        }
    }
}

/// Record error msg at instruction i under category key k: a later message of the same instruction and category
/// (from a larger fixpoint state) replaces the earlier one.
pub fn xcl_err_k(cx: Val, i: i64, k: String, msg: String) -> Val {
    let ins = cx.get("ins").get(i);
    let key = concat(i.to_string(), ":", k);
    let m = concat("+0x", xcl_hex((if ins.is_none() { cx.get("size") } else { al_at(ins, 11) })), (if ins.is_none() { "" } else { concat(" ", al_at(ins, 6)) }), ": ", msg);
    if cx.get("eset").contains_key(key) {
        map_put(cx, "eset", map_put(cx.get("eset"), key, m))
    } else {
        map_put(map_put(cx, "eset", map_put(cx.get("eset"), key, m)), "errs", cons(key, cx.get("errs")))
    }
}

/// Record error msg at instruction i (deduplicated by message).
pub fn xcl_err(cx: Val, i: i64, msg: String) -> Val {
    xcl_err_k(cx, i, msg, msg)
}

/// Record every message of errs at instruction i.
pub fn xcl_errs(cx: Val, i: i64, errs: Val) -> Val {
    if errs.is_none() {
        cx
    } else {
        xcl_errs(xcl_err(cx, i, head(errs)), i, tail(errs))
    }
}

/// Join st into the state of leader j0 with st's verdict count (widening after 64 visits) and queue that key when it
/// changed; a nil st (infeasible edge) is dropped.
pub fn xcl_prop(cx: Val, j0: i64, st: Val) -> Val {
    if st.is_none() {
        cx
    } else {
        let j = al_wrap((al_wrap((j0 * 8)) + xcl_rv(st, 84)));
        let sts = cx.get("st");
        let old = sts.get(j);
        let vis = al_wrap((1 + al_map_get_or(cx.get("vis"), j, 0)));
        let cx1 = map_put(cx, "vis", map_put(cx.get("vis"), j, vis));
        if old.is_none() {
            map_put(map_put(cx1, "st", map_put(sts, j, st)), "wl", cons(j, cx1.get("wl")))
        } else {
            let nw = xcl_sjoin(old, st, (vis > 64));
            if al_truthy(&(xcl_seq(nw, old))) {
                cx1
            } else {
                map_put(map_put(cx1, "st", map_put(sts, j, nw)), "wl", cons(j, cx1.get("wl")))
            }
        }
    }
}

/// Check that no branch can enter a verdict sequence after its first instruction.
pub fn xcl_verdict_linear(lo: i64, hi: i64, leaders: Val) -> Val {
    if (lo > hi) {
        true
    } else {
        if (!leaders.contains_key(lo)) {
            xcl_verdict_linear(al_wrap((lo + 1)), hi, leaders)
        } else {
            None
        }
    }
}

/// The AArch64 ChaCha verdict must test both tag words from ctx+56. Pin the contiguous six-word sequence
/// (tag pointer load, two tag loads, two XORs, ORR); the only variable encoding is the CBZ target.
pub fn xcl_cc_verdict(cx: Val, i: i64, ins: Val, st: Val, key: i64) -> Val {
    let sig = cx.get("cc-verdict");
    let off = al_wrap((al_at(ins, 11) - 24));
    if sig.is_none() {
        true
    } else {
        if (off >= 0) {
            if (key == 8) {
                if (al_at(ins, 9) == 10) {
                    if (xcl_rv(st, 15) == 3) {
                        if al_truthy(&(xcl_verdict_linear(al_wrap((i - 5)), i, cx.get("lead")))) {
                            string_eq_at(cx.get("code"), al_wrap((cx.get("base") + off)), sig)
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
}

/// Check that a conditional branch tests public data, or directly tests a declared OR fold / vptest verdict.
/// Rejects secret (2), call-clobbered/undefined (15), and secret verdict (22/30) operands fail-closed.
pub fn xcl_cond_chk(cx: Val, i: i64, ins: Val, st: Val, prev: Val) -> Val {
    let fk = al_at(cx.get("av"), 1);
    let key = (if (al_at(ins, 1) == 3) { fk } else { head(al_at(ins, 3)) });
    let kv = xcl_rv(st, key);
    if (kv == 15) {
        cons(xcl_err(cx, i, "conditional branch on call-clobbered/undefined register or flags"), None)
    } else if al_truthy(&(xcl_verdict_p(kv))) {
        cons(xcl_err(cx, i, "conditional branch on secret verdict"), None)
    } else if (!(kv == 2)) {
        cons(cx, None)
    } else if ((!prev.is_none()) &&
        al_truthy(&(al_at(prev, 7))) &&
        al_truthy(&(xcl_int_in_p(key, al_at(prev, 2)))) &&
        (al_at(cx.get("pol"), 1) > 0) &&
        al_truthy(&({
            let cls = al_at(ins, 9);
            if (!cx.get("lead").contains_key(i)) {
                if (cx.get("arch") == "aarch64") {
                    ((cls == 10) || (cls == 11))
                } else {
                    ((cls == 5) || (cls == 6))
                }
            } else {
                None
            }
        })) &&
        al_truthy(&(xcl_cc_verdict(cx, i, ins, st, key)))) {
        cons(map_put(cx, "vd", map_put(cx.get("vd"), i, true)), true)
    } else {
        cons(xcl_err(cx, i, "conditional branch on secret data"), None)
    }
}

/// Conditional branch at i: count a verdict on this path (failing when one path takes more than the declared number,
/// e.g. a verdict inside an early-exit compare loop), then propagate both refined edges (or check external shim edge).
pub fn xcl_walk_cbr(cx: Val, i: i64, ins: Val, st: Val, prev: Val) -> Val {
    let r = xcl_cond_chk(cx, i, ins, st, prev);
    let cx1 = head(r);
    let st1 = (if al_truthy(&(tail(r))) { xcl_set(st, 84, al_wrap((1 + xcl_rv(st, 84)))) } else { st });
    let mx = al_at(cx.get("pol"), 1);
    let tgt = al_at(ins, 5);
    if (al_truthy(&(tail(r))) && (xcl_rv(st1, 84) > mx)) {
        xcl_err(cx1, i, concat("verdict branch inside a loop or taken more than the declared ", mx.to_string(), " time(s) on one path"))
    } else {
        let st_t = xcl_zref(xcl_refine(st1, ins, true), ins, true);
        let st_f = xcl_zref(xcl_refine(st1, ins, None), ins, None);
        let cx2 = (if (tgt == -2) { (if st_t.is_none() { cx1 } else { xcl_ret_ext(xcl_mark_exit(cx1, 2), i, st_t) }) } else { (if (tgt == -3) { (if st_t.is_none() { cx1 } else { xcl_ret_trap(cx1, i, st_t) }) } else { xcl_prop(cx1, tgt, st_t) }) });
        xcl_prop(cx2, al_wrap((i + 1)), st_f)
    }
}

/// Zero/nonzero refinement of a public register on a cbz/cbnz edge (slot 9: 10..13), tbz/tbnz edge (14..15),
/// x86-64 `test r, r; je/jne` edge (5..6, `st[83] == -2`), or AArch64 `cmp xR, #0; b.eq/b.ne` (5..6, `st[83] == 0`)
/// for `REENT_FLAG (38)` (`TC_SAVE_BUF[128]`): returns nil when the edge is infeasible.
pub fn xcl_zref(st: Val, ins: Val, taken: bool) -> Val {
    let cls = al_at(ins, 9);
    if (((cls == 5) || (cls == 6)) &&
        (xcl_rv(st, 81) >= 0) &&
        (xcl_rv(st, 82) == -1) &&
        (xcl_rv(st, 83) == -2)) {
        let r = xcl_rv(st, 81);
        let v = xcl_rv(st, r);
        let zero = (if (cls == 5) { taken } else { (!al_truthy(&(taken))) });
        if (al_truthy(&(zero)) && ((v == 6) || (v == 14))) {
            None
        } else if ((!al_truthy(&(zero))) && (xcl_ub(v) == 0)) {
            None
        } else {
            st
        }
    } else if (((cls == 5) || (cls == 6)) &&
        (xcl_rv(st, 81) >= 0) &&
        (xcl_rv(st, 82) == -1) &&
        (xcl_rv(st, 83) == 0)) {
        let r = xcl_rv(st, 81);
        let v = xcl_rv(st, r);
        let zero = (if (cls == 5) { taken } else { (!al_truthy(&(taken))) });
        let fl = xcl_rv(st, 85);
        if (!(v == 38)) {
            st
        } else if al_truthy(&(zero)) {
            if (fl == 1) {
                None
            } else {
                xcl_set(xcl_set(st, r, xcl_pv(0)), 85, 3)
            }
        } else if (fl == 3) {
            None
        } else {
            xcl_set(xcl_set(st, r, 6), 85, 1)
        }
    } else if ((cls == 14) || (cls == 15)) {
        let r = head(al_at(ins, 3));
        let v = xcl_rv(st, r);
        let bit_nz = (if (cls == 14) { (!al_truthy(&(taken))) } else { taken });
        if ((v == 38) && al_truthy(&(bit_nz))) {
            if (xcl_rv(st, 85) == 3) {
                None
            } else {
                xcl_set(xcl_set(st, r, 6), 85, 1)
            }
        } else {
            st
        }
    } else if ((cls < 10) || (cls > 13)) {
        st
    } else {
        let r = head(al_at(ins, 3));
        let v = xcl_rv(st, r);
        let zero = (if ((cls & 1) == 0) { taken } else { (!al_truthy(&(taken))) });
        let fl = xcl_rv(st, 85);
        if ((v == 38) && al_truthy(&(zero))) {
            if (cls >= 12) {
                st
            } else if (fl == 1) {
                None
            } else {
                xcl_set(xcl_set(st, r, xcl_pv(0)), 85, 3)
            }
        } else if (v == 38) {
            if (fl == 3) {
                None
            } else {
                xcl_set(xcl_set(st, r, 6), 85, 1)
            }
        } else if (al_truthy(&(zero)) && (cls >= 12)) {
            st
        } else if (al_truthy(&(zero)) && ((v == 6) || (v == 14))) {
            None
        } else if (al_truthy(&(zero)) && (xcl_k(v) == 1)) {
            xcl_set(st, r, xcl_pv(0))
        } else if al_truthy(&(zero)) {
            st
        } else if (xcl_ub(v) == 0) {
            None
        } else if (v == 1) {
            xcl_set(st, r, 6)
        } else {
            st
        }
    }
}

/// Register name of key k for diagnostics.
pub fn xcl_kname(cx: Val, k: i64) -> String {
    if (k == 80) {
        "flags"
    } else if (cx.get("arch") == "aarch64") {
        if (k >= 32) {
            concat("v", (al_wrap((k - 32))).to_string())
        } else {
            concat("x", k.to_string())
        }
    } else if (k < 16) {
        concat("r", k.to_string())
    } else if (k < 48) {
        concat("xmm", (al_wrap((k - 16))).to_string())
    } else {
        concat("ymm", (al_wrap((k - 48))).to_string(), ".hi")
    }
}

/// Secret-holding keys among ks.
pub fn xcl_sec_keys(st: Val, ks: Val, acc: Val) -> Val {
    if ks.is_none() {
        reverse(acc)
    } else {
        xcl_sec_keys(st, tail(ks), (if (xcl_rv(st, head(ks)) == 2) { cons(head(ks), acc) } else { acc }))
    }
}

/// ECC arithmetic leaves (`pk == 3`) and AArch64 TC helpers (`pk == 7`) must leave GPRs and flags free of secrets.
pub fn xcl_ret_ecc(cx: Val, i: i64, st: Val) -> Val {
    let pk = al_at(cx.get("pol"), 0);
    if (pk == 3) {
        let lim = (if (cx.get("arch") == "aarch64") { 31 } else { 16 });
        let ks = xcl_sec_keys(st, xcl_range(0, lim, vec![80]), None);
        if ks.is_none() {
            cx
        } else {
            xcl_err_k(cx, i, "gpr", "missing zeroization: secret left in ECC registers or flags at ret")
        }
    } else if (pk == 7) {
        let ks = xcl_sec_keys(st, vec![16, 17, 80], None);
        if ks.is_none() {
            cx
        } else {
            xcl_err_k(cx, i, "gpr", "missing zeroization: secret left in TC helper scratch registers or flags at ret")
        }
    } else {
        cx
    }
}

/// Noreturn trap exit (`rt_err_catch_depth`, `tgt == -3`): enforces tracked non-positive `sp` and zero secret
/// registers, flags, vectors, or stack cells before trapping.
pub fn xcl_ret_trap(cx: Val, i: i64, st: Val) -> Val {
    let av = cx.get("av");
    let sp = xcl_rv(st, al_at(av, 0));
    let cx0 = if ((xcl_k(sp) == 5) && (xcl_sphi(sp) <= 0)) {
        cx
    } else {
        xcl_err(cx, i, "untracked or positive stack pointer at trap")
    };
    let lim = (if (cx.get("arch") == "aarch64") { 31 } else { 16 });
    let gs = xcl_sec_keys(st, xcl_range(0, lim, vec![80]), None);
    let vs = xcl_sec_keys(st, al_at(av, 2), None);
    let cs = xcl_sec_cells(st);
    let cx1 = if gs.is_none() {
        cx0
    } else {
        xcl_err_k(cx0, i, "trap-gpr", "secret left in GPR or flags at trap")
    };
    let cx2 = if vs.is_none() {
        cx1
    } else {
        xcl_err_k(cx1, i, "trap-vec", "secret left in vector register at trap")
    };
    if cs.is_none() {
        cx2
    } else {
        xcl_err_k(cx2, i, "trap-stk", "secret left on stack at trap")
    }
}

/// External transfer check (tail-jump `tgt == -2` or `alien_<op>` fallthrough): enforces `xcl-ret-base`, exact
/// callee-saved/x30 identity preservation, and zero secrets/clobbered values in ALL GPRs and flags.
pub fn xcl_ret_ext(cx: Val, i: i64, st: Val) -> Val {
    let cx1 = xcl_ret_base(cx, i, st);
    let lim = (if (cx.get("arch") == "aarch64") { 31 } else { 16 });
    let ks = xcl_sec_keys(st, xcl_range(0, lim, vec![80]), None);
    if ks.is_none() {
        cx1
    } else {
        xcl_err_k(cx1, i, "ext-gpr", "secret left in GPR or flags across external shim transfer")
    }
}

/// Core exit checks shared by `ret` and external shim transfers: stack balance, callee-saved/x30 identity, and wipe.
pub fn xcl_ret_base(cx: Val, i: i64, st: Val) -> Val {
    let av = cx.get("av");
    let sp = xcl_rv(st, al_at(av, 0));
    let cx0 = (if (sp == xcl_spv(0, 0)) { cx } else { xcl_err(cx, i, "unbalanced stack pointer at ret") });
    let cx1 = if (cx.get("arch") == "aarch64") {
        {
            let xv = xcl_rv(st, 30);
            if (xv == 2) {
                xcl_err(cx0, i, "secret link register x30 at ret")
            } else if ((xv == 15) || al_truthy(&(xcl_verdict_p(xv)))) {
                xcl_err(cx0, i, "clobbered/verdict link register x30 at ret")
            } else {
                cx0
            }
        }
    } else {
        cx0
    };
    let cx1_2 = xcl_shim_cs_check(xcl_ret_ecc(cx1, i, st), i, st);
    let vs = xcl_sec_keys(st, al_at(av, 2), xcl_sec_keys(st, cx.get("wipe-gprs"), None));
    let cx2 = if vs.is_none() {
        cx1_2
    } else {
        xcl_err_k(cx1_2, i, "vec", concat("missing zeroization: secret left in ", string_join(
            xcl_mapl((|k| {
                xcl_kname(cx, k)
            }), vs),
            ","
        ), " at ret"))
    };
    let cs = xcl_sec_cells(st);
    if cs.is_none() {
        cx2
    } else {
        xcl_err_k(cx2, i, "stack", concat("missing zeroization: ", xav_list_len(cs).to_string(), " stack cells hold secret data at ret (", xcl_cell_span(cs), ")"))
    }
}

/// Record a reachable exit kind bit in `cx["exits"]` (1 = ret, 2 = external branch/tail-jump, 4 = fallthrough).
// local
fn xcl_mark_exit(cx: Val, bit: i64) -> Val {
    map_put(cx, "exits", (al_map_get_or(cx, "exits", 0) | bit))
}

/// Check `ret` instruction (`op == 6`): enforces per-policy required exit kind (`pk 4..8`), non-secret/non-clobbered
/// return value (permitting raw verdict `22` only on AEAD open shims), and all `xcl-ret-base` invariants.
pub fn xcl_ret(cx: Val, i: i64, st: Val) -> Val {
    let pol = cx.get("pol");
    let pk = al_at(pol, 0);
    let cc = xcl_cc_leaf_tag(pol);
    let rv = xcl_rv(st, 0);
    let open_ok = if ((pk == 5) || (pk == 6)) {
        if (pol.len() > 2) {
            if (!((al_at(pol, 2)).is_none())) {
                {
                    let enm = nth(2, al_at(pol, 2));
                    al_or(xav_str_ends_with_p(enm, "-open"), || xav_str_ends_with_p(enm, "-open-noclobb"))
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
    let cx0 = xcl_ret_base(xcl_mark_exit(cx, 1), i, st);
    let cx1 = (if ((((pk >= 4) && (pk <= 6)) || (!cc.is_none())) && (rv == 15)) { xcl_err(cx0, i, "call-clobbered/undefined value returned in rax/x0") } else { (if (((pk >= 4) || (!cc.is_none())) && (rv == 2)) { xcl_err(cx0, i, "secret value returned in rax/x0") } else { (if ((pk >= 4) && al_truthy(&(xcl_verdict_p(rv))) && (!(al_truthy(&(open_ok)) && (rv == 22)))) { xcl_err(cx0, i, "secret verdict returned in rax/x0 outside open-shim policy") } else { (if ((!cc.is_none()) && (!(rv == 14))) { xcl_err(cx0, i, "ChaCha20 HW leaf must return exact public constant 1 in rax/x0") } else { cx0 }) }) }) });
    if (pk == 4) {
        xcl_err(cx1, i, "entry shim must dispatch to slow/fast paths, not ret")
    } else if ((pk == 5) && (xcl_shim_nargs(pol) <= 6)) {
        xcl_err(cx1, i, "fast hash shim must tail-jump to paired rt_zc_* kernel, not ret")
    } else if ((pk == 5) && (!(xcl_rv(st, 87) == 1))) {
        xcl_err(cx1, i, "fast AEAD shim returned without calling paired rt_zc_* kernel")
    } else if ((pk == 6) && (!(xcl_rv(st, 87) == 1))) {
        xcl_err(cx1, i, "slow shim returned without calling rt_lib_enter/rt_lib_attach_tc")
    } else if ((pk == 7) && (!(xcl_rv(st, 87) == 32767))) {
        xcl_err(cx1, i, "TC save/restore helper did not save/restore all 15 TC slots (120 B)")
    } else if ((pk == 8) &&
        al_truthy(&({
            let req = xcl_shim_p8_req_mask(al_at(pol, 2));
            ((req < 0) || (!((xcl_rv(st, 87) & req) == req)))
        }))) {
        xcl_err(cx1, i, "outlined trampoline helper returned without performing required TC/save/cleanup work")
    } else {
        cx1
    }
}

/// Secret frame cells in `st`'s cell map via `map-fold` (zero `map-keys` sort).
pub fn xcl_sec_cells(st: Val) -> Val {
    al_map_fold((|acc, c: i64, v: i64| {
        if (v == 2) {
            cons(c, acc)
        } else {
            acc
        }
    }), None, al_at(st, 1))
}

/// "entry_sp-0x..+0x.." span of cells cs.
pub fn xcl_cell_span(cs: Val) -> String {
    let lo = xcl_lmin(cs, head(cs));
    let hi = al_wrap((0 - xcl_lmin(xcl_mapl((|c| {
        al_wrap((0 - c))
    }), cs), al_wrap((0 - head(cs))))));
    concat("entry_sp-0x", xcl_hex(al_wrap((0 - xcl_coff(lo)))), " .. entry_sp-0x", xcl_hex(al_wrap((0 - xcl_coff(hi)))))
}

/// Walk from instruction i with state st (prev = previous instruction of this walk).
pub fn xcl_walk(cx: Val, i: i64, st: Val, prev: Val) -> Val {
    if (i >= cx.get("n")) {
        if al_truthy(&(xcl_shim_fallthrough_ok_p(cx))) {
            xcl_ret_ext(xcl_mark_exit(cx, 4), i, st)
        } else {
            xcl_err(cx, i, "execution falls off the end of the leaf")
        }
    } else {
        let ins = cx.get("ins").get(i);
        let op = al_at(ins, 1);
        let pol = cx.get("pol");
        let pk = al_at(pol, 0);
        let arch = cx.get("arch");
        let tc_e = xcl_shim_tc_reg_err(arch, pk, ins);
        let th_e = xcl_shim_tc_helper_err(pol, ins);
        let cx0 = map_put(cx, "seen", map_put(cx.get("seen"), i, true));
        let cx1 = (if tc_e.is_none() { cx0 } else { xcl_err(cx0, i, tc_e) });
        let cx_2 = (if th_e.is_none() { cx1 } else { xcl_err(cx1, i, th_e) });
        if (op == 7) {
            xcl_err(cx_2, i, concat("forbidden or unmodeled instruction: ", al_at(ins, 6)))
        } else if (op == 6) {
            xcl_ret(cx_2, i, st)
        } else if (op == 5) {
            let tgt = al_at(ins, 5);
            if (tgt == -2) {
                xcl_ret_ext(xcl_mark_exit(cx_2, 2), i, st)
            } else if (tgt == -3) {
                xcl_ret_trap(cx_2, i, st)
            } else {
                xcl_prop(cx_2, tgt, st)
            }
        } else if ((op == 3) || (op == 4)) {
            xcl_walk_cbr(cx_2, i, ins, st, prev)
        } else {
            let r = (if (op == 18) { xcl_shim_step_call(st, ins, cx_2) } else { (if (op >= 19) { xcl_shim_step_op(st, ins, i, cx_2) } else { xcl_step(st, ins, cx_2.get("av")) }) });
            let cm = cx_2.get("catch-map");
            let ci = (if cm.is_none() { None } else { cm.get(i) });
            let st0 = (if (pk == 7) { xcl_shim_tc_helper_track(st, head(r), ins, cx_2.get("sym")) } else { (if (pk == 8) { xcl_shim_p8_track(st, head(r), ins, al_at(pol, 2)) } else { head(r) }) });
            let st_nxt = if ((pk == 6) && (op == 12) && (!ci.is_none()) && pairp(al_at(ins, 2))) {
                xcl_set(st0, head(al_at(ins, 2)), xcl_global_with_ci(ci))
            } else {
                st0
            };
            let cx1_2 = xcl_errs(cx_2, i, tail(r));
            let cx2 = (if (op == 18) { xcl_shim_prop_catch(cx1_2, i, ins, st_nxt) } else { cx1_2 });
            let j = al_wrap((i + 1));
            if cx2.get("lead").contains_key(j) {
                xcl_prop(cx2, j, st_nxt)
            } else {
                xcl_walk(cx2, j, st_nxt, ins)
            }
        }
    }
}

/// Run the worklist to a fixpoint (fails closed after `fuel` walks).
pub fn xcl_fix(cx: Val, fuel: i64) -> Val {
    let wl = cx.get("wl");
    if wl.is_none() {
        cx
    } else if (fuel <= 0) {
        xcl_err(map_put(cx, "wl", None), 0, "taint fixpoint did not converge")
    } else {
        let cx1 = map_put(cx, "wl", tail(wl));
        xcl_fix(xcl_walk(cx1, (head(wl) >> 3), cx1.get("st").get(head(wl)), None), al_wrap((fuel - 1)))
    }
}

/// Instruction record constructor.
pub fn xcl_ins(n: i64, op: i64, dsts: Val, srcs: Val, mem: Val, tgt: i64, txt: String) -> Val {
    vec![n, op, dsts, srcs, mem, tgt, txt, None, None, 0, None, 0]
}

/// Forbidden / undecodable instruction of length n.
pub fn xcl_bad(n: i64, txt: String) -> Val {
    xcl_ins(n, 7, None, None, None, -1, txt)
}

/// Public-constant instruction writing keys ds with constant imm (-1 = unknown).
pub fn xcl_pub(n: i64, ds: Val, imm: i64, txt: String) -> Val {
    vec_set(xcl_ins(n, 2, ds, None, None, -1, txt), 9, imm)
}

/// Mem operand with width w and direction dir.
pub fn xcl_memw(m: Val, w: i64, dir: i64) -> Val {
    vec![al_at(m, 0), al_at(m, 1), al_at(m, 2), w, dir, al_at(m, 5)]
}

/// Decode loop: records (map idx -> ins), offsets (map off -> idx), errors; stops at the first undecodable byte.
pub fn xcl_dec_loop(code: String, p: i64, end: i64, base: i64, addr: i64, arch: String, i: i64, im: Val, om: Val, errs: Val) -> Val {
    if (p >= end) {
        vec![im, om, i, errs]
    } else {
        let ins0 = if (arch == "aarch64") {
            xcl_a64_dec(code, p, end, al_wrap((addr + al_wrap((p - base)))))
        } else {
            xcl_x86_dec(code, p, end, al_wrap((addr + al_wrap((p - base)))))
        };
        let n = al_at(ins0, 0);
        let off = al_wrap((p - base));
        let ins = vec_set(ins0, 11, off);
        let e = (if ((n <= 0) || (al_wrap((p + n)) > end)) { concat("+0x", xcl_hex(off), ": truncated or undecodable instruction bytes") } else { (if (al_at(ins, 1) == 7) { concat("+0x", xcl_hex(off), " ", al_at(ins, 6), ": forbidden or unmodeled instruction") } else { None }) });
        if ((n <= 0) || (al_wrap((p + n)) > end)) {
            vec![im, om, i, cons(e, errs)]
        } else {
            xcl_dec_loop(code, al_wrap((p + n)), end, base, addr, arch, al_wrap((i + 1)), map_put(im, i, ins), map_put(om, off, i), (if e.is_none() { errs } else { cons(e, errs) }))
        }
    }
}

/// Resolve branch targets (absolute addresses -> instruction indices) and the leader set: (vec im lead errs).
/// For C-ABI shims (`pk >= 4`), also validates exact-allowlisted external branches and direct `call`/`bl` targets.
pub fn xcl_resolve(im: Val, om: Val, n: i64, addr: i64, i: i64, lead: Val, errs: Val) -> Val {
    xcl_resolve_ex(im, om, n, addr, i, lead, errs, "", vec![2, 0], None)
}

/// Policy- and symbol-aware branch/call resolver.
pub fn xcl_resolve_ex(im: Val, om: Val, n: i64, addr: i64, i: i64, lead: Val, errs: Val, arch: String, pol: Val, asym: Val) -> Val {
    if (i >= n) {
        vec![im, lead, errs]
    } else {
        let ins = im.get(i);
        let op = al_at(ins, 1);
        let pk = al_at(pol, 0);
        let br = ((op == 3) || ((op == 4) || (op == 5)));
        let ti = (if al_truthy(&(br)) { om.get(al_wrap((al_at(ins, 5) - addr))) } else { None });
        let lead1 = (if (al_truthy(&(br)) || (op == 6)) { map_put(lead, al_wrap((i + 1)), true) } else { lead });
        if ((pk < 4) && (op >= 19)) {
            xcl_resolve_ex(im, om, n, addr, al_wrap((i + 1)), lead1, cons(
                concat("+0x", xcl_hex(al_at(ins, 11)), " ", al_at(ins, 6), ": forbidden or unmodeled instruction"),
                errs
            ), arch, pol, asym)
        } else if (op == 18) {
            let tnm = (if asym.is_none() { None } else { asym.get(al_at(ins, 5)) });
            let ck = (if (pk >= 4) { xcl_shim_call_kind(arch, pol, tnm) } else { None });
            if ck.is_none() {
                xcl_resolve_ex(im, om, n, addr, al_wrap((i + 1)), lead1, cons(
                    concat("+0x", xcl_hex(al_at(ins, 11)), " ", al_at(ins, 6), if (pk < 4) {
                        " (leaves must not call out): forbidden or unmodeled instruction"
                    } else {
                        concat(": unallowlisted call target ", (if tnm.is_none() { concat("0x", xcl_hex(al_at(ins, 5))) } else { tnm }))
                    }),
                    errs
                ), arch, pol, asym)
            } else {
                xcl_resolve_ex(map_put(im, i, vec_set(ins, 10, ck)), om, n, addr, al_wrap((i + 1)), lead1, errs, arch, pol, asym)
            }
        } else if (!al_truthy(&(br))) {
            xcl_resolve_ex(im, om, n, addr, al_wrap((i + 1)), lead1, errs, arch, pol, asym)
        } else if ti.is_none() {
            let tnm = (if asym.is_none() { None } else { asym.get(al_at(ins, 5)) });
            let ek = (if (pk >= 4) { xcl_shim_ext_branch_kind(pol, op, tnm) } else { -1 });
            if (ek < -1) {
                xcl_resolve_ex(map_put(im, i, vec_set(ins, 5, ek)), om, n, addr, al_wrap((i + 1)), lead1, errs, arch, pol, asym)
            } else {
                xcl_resolve_ex(im, om, n, addr, al_wrap((i + 1)), lead1, cons(
                    concat("+0x", xcl_hex(al_at(ins, 11)), " ", al_at(ins, 6), ": branch target outside the leaf or inside an instruction"),
                    errs
                ), arch, pol, asym)
            }
        } else {
            xcl_resolve_ex(map_put(im, i, vec_set(ins, 5, ti)), om, n, addr, al_wrap((i + 1)), map_put(lead1, ti, true), errs, arch, pol, asym)
        }
    }
}

/// The x86-64 ECC arithmetic leaves share the stricter register scrub policy and allow no verdict branches.
pub fn xcl_x64_ecc_leaves() -> Val {
    vec![
        "rt_fe25519_mul_hw",
        "rt_fe25519_sq_hw",
        "rt_fe25519_add_hw",
        "rt_fe25519_sub_hw",
        "rt_p256_mont_mul_hw",
        "rt_p256_mont_sq_hw",
        "rt_p256_add_hw",
        "rt_p256_sub_hw",
        "rt_p256_dbl_hw",
        "rt_p256_madd_hw",
        "rt_fe25519_ed_dbl_hw",
        "rt_fe25519_ed_add_hw",
        "rt_ecc_lookup_hw",
        "rt_p384_mont_mul_hw",
        "rt_p384_mont_sq_hw",
        "rt_p384_add_hw",
        "rt_p384_sub_hw",
        "rt_p384_lookup_hw",
        "rt_mont_mul_hw",
        "rt_mont_sqr_hw",
        "rt_mont_gather_hw",
        "rt_mont_rmodn_hw"
    ]
}

/// Build single-source-of-truth HAMT set directly from `xcl-x64-ecc-leaves` (O(1) membership, zero duplication).
pub fn xcl_x64_ecc_map() -> XaiStrSet {
    xav_list_fold(
        (|m: XaiStrSet, s: String| -> XaiStrSet {
            map_put(m, s, true)
        }),
        HashMap::new(),
        xcl_x64_ecc_leaves()
    )
}

/// True when `name` is in `xcl-x64-ecc-leaves` (O(1) via precomputed `emap` when non-nil, else single-source list scan).
// local
fn xcl_x64_ecc_leaf_p(name: String, emap: Val) -> bool {
    if mapp(emap) {
        emap.contains_key(name)
    } else {
        (!((member(name, xcl_x64_ecc_leaves())).is_none()))
    }
}

/// Policy of a known leaf using precomputed single-source maps `(emap, smap)` when non-nil, or nil for unknown symbols.
pub fn xcl_policy_with(arch: String, name: String, emap: Val, smap: Val) -> Val {
    let tbl = if (arch == "aarch64") {
        vec![
            vec!["rt_aead_hw_probe", 0, 0],
            vec!["rt_sha512_hw_probe", 0, 0],
            vec!["rt_pqc_hw_probe", 0, 0],
            vec!["rt_aead_aes128_ecb_hw", 1, 0, vec![1, 2, 3, 4, 9, 14]],
            vec!["rt_aead_aes256_ecb_hw", 1, 0, vec![1, 2, 3, 4, 5, 6, 7, 8, 9, 14]],
            vec!["rt_aead_aes_ecb_hw", 1, 0, vec![1, 2, 3, 4, 5, 6, 7, 8, 9]],
            vec!["rt_aead_aes128_cbcmac_hw", 1, 0, vec![1, 2, 3, 4, 9]],
            vec!["rt_aead_aes128_ctr_hw", 1, 0, vec![1, 2, 3, 4, 9, 13, 14]],
            vec![
                "rt_aead_chacha20_block_hw",
                1,
                0,
                vec![1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 80],
                sym("cc-blk")
            ],
            vec![
                "rt_aead_chacha20_xor_hw",
                1,
                0,
                vec![1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 80],
                sym("cc-xor")
            ],
            vec!["rt_aead_aes128_gcm_hw", 1, 1],
            vec!["rt_aead_aes256_gcm_hw", 1, 1],
            vec!["rt_aead_chacha20_avx2", 1, 1, sym("strict-cc")],
            vec!["rt_sha512_blocks_hw", 2, 0],
            vec!["rt_keccak1x_hw", 2, 0],
            vec!["rt_sha256_blocks_shani", 2, 0],
            vec!["rt_sha1_blocks_shani", 2, 0],
            vec!["rt_ntt_a64", 2, 0],
            vec!["rt_pqmul_a64", 2, 0]
        ]
    } else {
        vec![
            vec!["rt_aead_hw_probe", 0, 0],
            vec!["rt_sha512_hw_probe", 0, 0],
            vec!["rt_pqc_hw_probe", 0, 0],
            vec!["rt_aead_aes128_ecb_hw", 1, 0],
            vec!["rt_aead_aes256_ecb_hw", 1, 0],
            vec!["rt_aead_aes_ecb_hw", 1, 0],
            vec!["rt_aead_aes128_cbcmac_hw", 1, 0],
            vec!["rt_aead_aes128_ctr_hw", 1, 0],
            vec!["rt_aead_chacha20_block_hw", 1, 0, vec![0, 1, 2, 6, 7, 8, 9, 10, 11, 80], sym("cc-blk")],
            vec!["rt_aead_chacha20_xor_hw", 1, 0, vec![0, 1, 2, 6, 7, 8, 9, 10, 11, 80], sym("cc-xor")],
            vec!["rt_aead_aes128_gcm_hw", 1, 1],
            vec!["rt_aead_aes256_gcm_hw", 1, 1],
            vec!["rt_aead_aes128_gcm_fast_hw", 1, 1],
            vec!["rt_aead_aes256_gcm_fast_hw", 1, 1],
            vec!["rt_aead_chacha20_avx2", 1, 1],
            vec!["rt_aead_chacha20_avx512", 1, 1],
            vec!["rt_aead_aes256_gcm_siv_hw", 1, 1],
            vec!["rt_argon2_fill_block_avx512", 2, 0],
            vec!["rt_argon2_fill_block_avx2", 2, 0],
            vec!["rt_sha512_blocks_hw", 2, 0],
            vec!["rt_sha512_blocks_avx512", 2, 0],
            vec!["rt_keccak1x_hw", 2, 0],
            vec!["rt_keccak1x_avx512", 2, 0],
            vec!["rt_keccak1x_absorb_avx512", 2, 0],
            vec!["rt_keccak4x_hw", 2, 0],
            vec!["rt_ntt_avx2", 2, 4],
            vec!["rt_pqmul_avx2", 2, 2],
            vec!["rt_sha256_blocks_shani", 2, 0],
            vec!["rt_sha1_blocks_shani", 2, 0]
        ]
    };
    if ((arch == "x86-64") && ((name == "rt_ecc_hw_probe") || (name == "rt_modexp_hw_probe"))) {
        vec![0, 0]
    } else if ((arch == "x86-64") && al_truthy(&(xcl_x64_ecc_leaf_p(name, emap)))) {
        vec![3, 0]
    } else {
        let p = xcl_policy_find(tbl, name);
        if p.is_none() {
            xcl_shim_policy_with(arch, name, smap)
        } else {
            p
        }
    }
}

/// Policy of a known leaf: (vec kind max-verdicts [strict-cc or GPR wipe list]), or nil for unknown symbols. Kind 0 is a
/// probe (public inputs only), 1 is a context pointer in the first argument, 2 is pointer arguments, and 3 is
/// pointer arguments with the ECC register and flag scrub.
pub fn xcl_policy(arch: String, name: String) -> Val {
    xcl_policy_with(arch, name, None, None)
}

/// Linear lookup in a policy table.
pub fn xcl_policy_find(tbl: Val, name: String) -> Val {
    if tbl.is_none() {
        None
    } else if (caar(tbl) == name) {
        let row = cdar(tbl);
        if tail(tail(row)).is_none() {
            vec![head(row), nth(1, row)]
        } else if tail(tail(tail(row))).is_none() {
            vec![head(row), nth(1, row), nth(2, row)]
        } else {
            vec![head(row), nth(1, row), nth(2, row), nth(3, row)]
        }
    } else {
        xcl_policy_find(tail(tbl), name)
    }
}

/// Every known leaf (and C-ABI crypto shim) name of arch.
pub fn xcl_known_leaves(arch: String) -> Val {
    xav_append_fast(
        if (arch == "aarch64") {
            vec![
                "rt_aead_hw_probe",
                "rt_sha512_hw_probe",
                "rt_pqc_hw_probe",
                "rt_aead_aes128_ecb_hw",
                "rt_aead_aes256_ecb_hw",
                "rt_aead_aes_ecb_hw",
                "rt_aead_aes128_cbcmac_hw",
                "rt_aead_aes128_ctr_hw",
                "rt_aead_chacha20_block_hw",
                "rt_aead_chacha20_xor_hw",
                "rt_aead_aes128_gcm_hw",
                "rt_aead_aes256_gcm_hw",
                "rt_aead_chacha20_avx2",
                "rt_sha512_blocks_hw",
                "rt_keccak1x_hw",
                "rt_sha256_blocks_shani",
                "rt_sha1_blocks_shani",
                "rt_ntt_a64",
                "rt_pqmul_a64"
            ]
        } else {
            xav_append_fast(
                vec![
                    "rt_aead_hw_probe",
                    "rt_sha512_hw_probe",
                    "rt_pqc_hw_probe",
                    "rt_aead_aes128_ecb_hw",
                    "rt_aead_aes256_ecb_hw",
                    "rt_aead_aes_ecb_hw",
                    "rt_aead_aes128_cbcmac_hw",
                    "rt_aead_aes128_ctr_hw",
                    "rt_aead_chacha20_block_hw",
                    "rt_aead_chacha20_xor_hw",
                    "rt_aead_aes128_gcm_hw",
                    "rt_aead_aes256_gcm_hw",
                    "rt_aead_aes128_gcm_fast_hw",
                    "rt_aead_aes256_gcm_fast_hw",
                    "rt_aead_chacha20_avx2",
                    "rt_aead_chacha20_avx512",
                    "rt_aead_aes256_gcm_siv_hw",
                    "rt_argon2_fill_block_avx512",
                    "rt_argon2_fill_block_avx2",
                    "rt_sha512_blocks_hw",
                    "rt_sha512_blocks_avx512",
                    "rt_keccak1x_hw",
                    "rt_keccak1x_avx512",
                    "rt_keccak1x_absorb_avx512",
                    "rt_keccak4x_hw",
                    "rt_ntt_avx2",
                    "rt_pqmul_avx2",
                    "rt_sha256_blocks_shani",
                    "rt_sha1_blocks_shani",
                    "rt_ecc_hw_probe",
                    "rt_modexp_hw_probe"
                ],
                xcl_x64_ecc_leaves()
            )
        },
        xcl_shim_known_names(arch)
    )
}

/// Arch info (vec sp-key flags-key vector-keys pubm [pol arch]) for policy kind pk.
pub fn xcl_av(arch: String, pk: i64) -> Val {
    if (arch == "aarch64") {
        vec![31, 80, xcl_range(32, 64, None), (pk == 0)]
    } else {
        vec![4, 80, xcl_range(16, 80, None), (pk == 0)]
    }
}

/// Policy-carrying variant of `xcl-av` used inside `xcl-audit-ex`.
// local
fn xcl_av_pol(arch: String, pol: Val) -> Val {
    let pk = al_at(pol, 0);
    if (arch == "aarch64") {
        vec![31, 80, xcl_range(32, 64, None), (pk == 0), pol, arch]
    } else {
        vec![4, 80, xcl_range(16, 80, None), (pk == 0), pol, arch]
    }
}

/// List of (f x) for every x of xs.
pub fn xcl_mapl(f: Val, xs: Val) -> Val {
    xcl_mapl_loop(f, xs, None)
}

/// Accumulating loop of `xcl-mapl`.
pub fn xcl_mapl_loop(f: Val, xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xcl_mapl_loop(f, tail(xs), cons(f(head(xs)), acc))
    }
}

/// Minimum of the integers xs and m.
pub fn xcl_lmin(xs: Val, m: i64) -> i64 {
    if xs.is_none() {
        m
    } else {
        xcl_lmin(tail(xs), xcl_min(m, head(xs)))
    }
}

/// Print every string of xs indented.
// !caps: !io
pub fn xcl_print_all(xs: Val) -> Val {
    if xs.is_none() {
        0
    } else {
        print(concat("  ", head(xs)));
        xcl_print_all(tail(xs))
    }
}

/// Integers lo..hi-1.
pub fn xcl_range(lo: i64, hi: i64, acc: Val) -> Val {
    if (lo >= hi) {
        reverse(acc)
    } else {
        xcl_range(al_wrap((lo + 1)), hi, cons(lo, acc))
    }
}

/// Fail closed on instructions that no path reaches (other than nop padding): they may be inline data.
pub fn xcl_unreached(cx: Val, i: i64, n: i64, acc: Val) -> Val {
    if (i < n) {
        xcl_unreached(cx, al_wrap((i + 1)), n, if (cx.get("seen").contains_key(i) || (al_at(cx.get("ins").get(i), 1) == 14)) {
            acc
        } else {
            cons(i, acc)
        })
    } else if acc.is_none() {
        cx
    } else {
        xcl_err(cx, head(reverse(acc)), concat(xav_list_len(acc).to_string(), " unreachable non-padding instruction(s) (possible inline data)"))
    }
}

/// Context map from a flat key/value list.
pub fn xcl_cx_new(kv: Val, m: Val) -> Val {
    if kv.is_none() {
        m
    } else {
        xcl_cx_new(tail(tail(kv)), map_put(m, head(kv), head(tail(kv))))
    }
}

/// Insert every leader index of `xs` into leader map `m`.
// local
fn xcl_add_leaders(m: Val, xs: Val) -> Val {
    if xs.is_none() {
        m
    } else {
        xcl_add_leaders(map_put(m, head(xs), true), tail(xs))
    }
}

/// Audit the leaf bytes code[p, p + size) at address addr: (vec ok-p errors n-insns n-verdicts need-helpers).
pub fn xcl_audit(code: String, p: i64, size: i64, addr: i64, arch: String, sym_2: String, pol: Val) -> Val {
    xcl_audit_ex(code, p, size, addr, arch, sym_2, pol, None, None, -1)
}

/// Symbol- and relocation-aware leaf/shim audit: `asym` maps address -> ELF symbol name, `relas` carries `SHT_RELA` map,
/// and `sym-shndx` is the audited symbol's ELF section index (`-1` for raw hex or linked ELFs).
pub fn xcl_audit_ex(code: String, p: i64, size: i64, addr: i64, arch: String, sym_2: String, pol: Val, asym: Val, relas: Val, sym_shndx: i64) -> Val {
    let d = xcl_dec_loop(code, p, al_wrap((p + size)), p, addr, arch, 0, HashMap::new(), HashMap::new(), None);
    let n = al_at(d, 2);
    let pk = al_at(pol, 0);
    let r = xcl_resolve_ex(al_at(d, 0), al_at(d, 1), n, addr, 0, map_put(HashMap::new(), 0, true), al_at(d, 3), arch, pol, asym);
    let rc = xcl_shim_check_relas(relas, sym_shndx, al_at(r, 0), al_at(d, 1), n, addr, size, arch, pk, asym);
    let r_errs = xav_append_fast(al_at(rc, 2), al_at(r, 2));
    let lead = xcl_add_leaders(al_at(r, 1), al_at(rc, 1));
    let av = xcl_av_pol(arch, pol);
    let ctxk = (if (arch == "aarch64") { 0 } else { 7 });
    let cs_init = xcl_shim_cs_init(arch, pol);
    let init_regs = xav_append_fast(
        cs_init,
        (if (pk == 1) { vec![
            cons(
                ctxk,
                (if (sym_2 == "rt_aead_chacha20_block_hw") { 67 } else { (if (sym_2 == "rt_aead_chacha20_xor_hw") { 75 } else { 3 }) })
            )
        ] } else { (if (pk == 7) { vec![cons(28, 11), cons(9, 35)] } else { (if ((pk == 8) && al_eq(al_at(pol, 2), sym("entry"))) { vec![cons(28, 11), cons(9, 35), cons(11, 155), cons(12, 219), cons(29, 59)] } else { (if (pk == 8) { vec![cons(28, 11), cons(9, 35), cons(11, 27), cons(12, 27), cons(29, 59)] } else { (if ((arch == "x86-64") &&
            ((sym_2 == "rt_p256_madd_hw") ||
                (sym_2 == "rt_fe25519_ed_add_hw") ||
                (sym_2 == "rt_mont_gather_hw") ||
                (sym_2 == "rt_p384_lookup_hw"))) { vec![cons(2, 2)] } else { (if ((arch == "x86-64") && (sym_2 == "rt_ecc_lookup_hw")) { vec![cons(8, 2)] } else { None }) }) }) }) }) })
    );
    let st0 = xcl_init_st(al_at(av, 0), init_regs);
    let extra = (if ((pk < 4) && (pol.len() > 2)) { al_at(pol, 2) } else { None });
    let strict_cc = al_eq(extra, sym("strict-cc"));
    let cc_sig = if al_truthy(&(strict_cc)) {
        xcl_unhex("ee1d40f9 c60140f9 c70540f9 080106ca 290107ca 080109aa", 0, None)
    } else {
        None
    };
    let cx0 = xcl_cx_new(vec![
        "cc-verdict",
        cc_sig,
        "wipe-gprs",
        (if al_truthy(&(strict_cc)) { None } else { extra }),
        "code",
        code,
        "base",
        p,
        "addr",
        addr,
        "asym",
        asym,
        "catch-map",
        al_at(rc, 0),
        "ins",
        al_at(r, 0),
        "n",
        n,
        "lead",
        lead,
        "st",
        map_put(HashMap::new(), 0, st0),
        "vis",
        HashMap::new(),
        "wl",
        vec![0],
        "errs",
        None,
        "eset",
        HashMap::new(),
        "vd",
        HashMap::new(),
        "seen",
        HashMap::new(),
        "exits",
        0,
        "pol",
        pol,
        "av",
        av,
        "arch",
        arch,
        "sym",
        sym_2,
        "size",
        size
    ], HashMap::new());
    let cx = (if ((n == 0) || (!r_errs.is_none())) { cx0 } else { xcl_fix(cx0, 400000) });
    let cx_2 = (if ((n == 0) || (!r_errs.is_none())) { cx } else { xcl_unreached(cx, 0, n, None) });
    let exm = cx_2.get("exits");
    let exit_err = (if ((n == 0) || (!r_errs.is_none())) { None } else { (if (pk == 4) { if ((!((exm & 4) == 0)) && (asym.is_none() || (!((exm & 2) == 0)))) {
        None
    } else {
        concat(sym_2, ": entry shim has no reachable slow/fast dispatch exit")
    } } else { (if ((pk == 5) && (xcl_shim_nargs(pol) <= 6)) { if (!((exm & 2) == 0)) {
        None
    } else {
        concat(sym_2, ": fast hash shim has no reachable tail-jump exit to paired rt_zc_* kernel")
    } } else { if (!((exm & 1) == 0)) {
        None
    } else {
        concat(sym_2, ": no reachable valid return exit (infinite loop or trap-only leaf)")
    } }) }) });
    let nv = cx_2.get("vd").len();
    let errs0 = xcl_mapl((|e| {
        concat(sym_2, e)
    }), xav_append_fast(
        reverse(r_errs),
        xcl_mapl((|k| {
            cx_2.get("eset").get(k)
        }), reverse(cx_2.get("errs")))
    ));
    let errs = (if exit_err.is_none() { errs0 } else { cons(exit_err, errs0) });
    let errs2 = (if (n == 0) { cons(concat(sym_2, ": empty leaf"), errs) } else { (if (nv > al_at(pol, 1)) { cons(
        concat(sym_2, ": ", nv.to_string(), " verdict branches exceed the declared ", (al_at(pol, 1)).to_string()),
        errs
    ) } else { errs }) });
    let need_h = if (((pk == 6) || (pk == 8)) && (arch == "aarch64")) {
        xav_append_fast(
            if al_truthy(&(xcl_shim_has_call_kind_p(al_at(r, 0), 0, n, sym("tc-save")))) {
                vec!["__xa_a64_tramp_tc_save"]
            } else {
                None
            },
            xav_append_fast(
                if al_truthy(&(xcl_shim_has_call_kind_p(al_at(r, 0), 0, n, sym("tc-rest")))) {
                    vec!["__xa_a64_tramp_tc_rest"]
                } else {
                    None
                },
                xav_append_fast(
                    if al_truthy(&(xcl_shim_has_call_kind_p(al_at(r, 0), 0, n, sym("tramp-entry")))) {
                        vec!["__xa_a64_tramp_entry"]
                    } else {
                        None
                    },
                    xav_append_fast(
                        if al_truthy(&(xcl_shim_has_call_kind_p(al_at(r, 0), 0, n, sym("tramp-exit")))) {
                            vec!["__xa_a64_tramp_exit"]
                        } else {
                            None
                        },
                        xav_append_fast(
                            if al_truthy(&(xcl_shim_has_call_kind_p(al_at(r, 0), 0, n, sym("tramp-catch-f")))) {
                                vec!["__xa_a64_tramp_catch_f"]
                            } else {
                                None
                            },
                            if al_truthy(&(xcl_shim_has_call_kind_p(al_at(r, 0), 0, n, sym("tramp-catch-r")))) {
                                vec!["__xa_a64_tramp_catch_r"]
                            } else {
                                None
                            }
                        )
                    )
                )
            )
        )
    } else {
        None
    };
    vec![errs2.is_none(), errs2, n, nv, need_h]
}

/// Signed 8-bit and 32-bit immediates at byte q.
pub fn xcl_s8(code: String, q: i64) -> i64 {
    let b = al_at(code, q);
    if (b >= 128) {
        al_wrap((b - 256))
    } else {
        b
    }
}

pub fn xcl_s32(code: String, q: i64) -> i64 {
    let u = bytes_u32_at(code, q);
    if (u >= 2147483648) {
        al_wrap((u - 4294967296))
    } else {
        u
    }
}

/// ModRM displacement tail: (vec nbytes mod reg rmreg mem) with mem (vec base index disp 0 0 scale).
pub fn xcl_disp(code: String, p: i64, end: i64, md: i64, rg: i64, base: i64, idx: i64, sc: i64, nb: i64) -> Val {
    if (md == 0) {
        vec![nb, md, rg, -1, vec![base, idx, 0, 0, 0, sc]]
    } else if (md == 1) {
        if (p >= end) {
            None
        } else {
            vec![al_wrap((nb + 1)), md, rg, -1, vec![base, idx, xcl_s8(code, p), 0, 0, sc]]
        }
    } else {
        if (al_wrap((p + 4)) > end) {
            None
        } else {
            vec![al_wrap((nb + 4)), md, rg, -1, vec![base, idx, xcl_s32(code, p), 0, 0, sc]]
        }
    }
}

/// SIB byte at p.
pub fn xcl_sib(code: String, p: i64, end: i64, md: i64, rg: i64, bx: i64, xx: i64) -> Val {
    if (p >= end) {
        None
    } else {
        let s = al_at(code, p);
        let sc = al_wrap((1 << ((s >> 6) & 63)));
        let ix = (((s >> 3) & 7) | xx);
        let bs = (s & 7);
        let idx = (if (ix == 4) { -1 } else { ix });
        if ((md == 0) && (bs == 5)) {
            if (al_wrap((p + 5)) > end) {
                None
            } else {
                vec![6, 0, rg, -1, vec![-1, idx, xcl_s32(code, al_wrap((p + 1))), 0, 0, sc]]
            }
        } else {
            xcl_disp(code, al_wrap((p + 1)), end, md, rg, (bs | bx), idx, sc, 2)
        }
    }
}

/// ModRM (+ SIB + displacement) at q under REX bits rex: (vec nbytes mod reg rmreg mem), nil when truncated.
pub fn xcl_modrm(code: String, q: i64, end: i64, rex: i64) -> Val {
    if (q >= end) {
        None
    } else {
        let m = al_at(code, q);
        let md = (m >> 6);
        let rg = (((m >> 3) & 7) | (if ((rex & 4) == 0) { 0 } else { 8 }));
        let rm = (m & 7);
        let bx = (if ((rex & 1) == 0) { 0 } else { 8 });
        let xx = (if ((rex & 2) == 0) { 0 } else { 8 });
        if (md == 3) {
            vec![1, 3, rg, (rm | bx), None]
        } else if (rm == 4) {
            xcl_sib(code, al_wrap((q + 1)), end, md, rg, bx, xx)
        } else if ((md == 0) && (rm == 5)) {
            if (al_wrap((q + 5)) > end) {
                None
            } else {
                vec![5, 0, rg, -1, vec![-2, -1, xcl_s32(code, al_wrap((q + 1))), 0, 0, 1]]
            }
        } else {
            xcl_disp(code, al_wrap((q + 1)), end, md, rg, (rm | bx), -1, 1, 1)
        }
    }
}

/// Byte register key: without any REX prefix, 4..7 name ah..bh (parts of rax..rbx).
pub fn xcl_b8(r: i64, rex: i64) -> i64 {
    if ((rex == 0) && (r >= 4) && (r < 8)) {
        al_wrap((r - 4))
    } else {
        r
    }
}

/// GPR operand width from prefixes.
pub fn xcl_ow(pf: i64, rex: i64) -> i64 {
    if (!((rex & 8) == 0)) {
        8
    } else if (!((pf & 1) == 0)) {
        2
    } else {
        4
    }
}

/// Instruction over ModRM operand E (register keys ekl in register form): E is read when er and written when ew,
/// plus destination keys ds and source keys ss.
pub fn xcl_eop(n: i64, op: i64, mr: Val, ekl: Val, w: i64, er: Val, ew: Val, ds: Val, ss: Val, txt: String) -> Val {
    if (al_at(mr, 1) == 3) {
        xcl_ins(n, op, (if al_truthy(&(ew)) { xav_append_fast(ekl, ds) } else { ds }), (if al_truthy(&(er)) { xav_append_fast(ekl, ss) } else { ss }), None, -1, txt)
    } else {
        xcl_ins(n, op, ds, ss, xcl_memw(al_at(mr, 4), w, (if (al_truthy(&(er)) && al_truthy(&(ew))) { 3 } else { (if al_truthy(&(ew)) { 2 } else { 1 }) })), -1, txt)
    }
}

/// Base and index register keys of mem (pc-relative and absent ones dropped).
pub fn xcl_mregs(m: Val) -> Val {
    xav_append_fast(
        (if (al_at(m, 0) >= 0) { vec![al_at(m, 0)] } else { None }),
        (if (al_at(m, 1) >= 0) { vec![al_at(m, 1)] } else { None })
    )
}

/// Mark ins as a verdict-capable OR fold / vptest.
pub fn xcl_vd(ins: Val) -> Val {
    vec_set(ins, 7, true)
}

/// Condition class of x86 condition code cc for compare refinement (1..4) and verdict zero-test (5=jz, 6=jnz).
pub fn xcl_x86_cls(cc: i64) -> i64 {
    if (cc == 2) {
        1
    } else if (cc == 3) {
        2
    } else if (cc == 6) {
        3
    } else if (cc == 7) {
        4
    } else if (cc == 4) {
        5
    } else if (cc == 5) {
        6
    } else {
        0
    }
}

/// Conditional branch record.
pub fn xcl_jcc(n: i64, tgt: i64, cls: i64, txt: String) -> Val {
    vec_set(xcl_ins(n, 3, None, vec![80], None, tgt, txt), 9, cls)
}

/// Prefix scanner: pf bits 1 = 66, 2 = F2, 4 = F3, 8 = GS (0x65), 16 = LOCK (0xF0); rex = 256 | REX byte.
pub fn xcl_x86_pfx(code: String, p0: i64, q: i64, end: i64, addr: i64, pf: i64, rex: i64) -> Val {
    if ((q >= end) || (al_wrap((q - p0)) > 14)) {
        xcl_bad(0, "truncated")
    } else {
        let b = al_at(code, q);
        if (b == 102) {
            xcl_x86_pfx(code, p0, al_wrap((q + 1)), end, addr, (pf | 1), 0)
        } else if (b == 242) {
            xcl_x86_pfx(code, p0, al_wrap((q + 1)), end, addr, (pf | 2), 0)
        } else if (b == 243) {
            xcl_x86_pfx(code, p0, al_wrap((q + 1)), end, addr, (pf | 4), 0)
        } else if (b == 101) {
            xcl_x86_pfx(code, p0, al_wrap((q + 1)), end, addr, (pf | 8), 0)
        } else if (b == 240) {
            xcl_x86_pfx(code, p0, al_wrap((q + 1)), end, addr, (pf | 16), 0)
        } else if ((b >= 64) && (b <= 79)) {
            xcl_x86_pfx(code, p0, al_wrap((q + 1)), end, addr, pf, (256 | b))
        } else if (!((pf & 8) == 0)) {
            xcl_x86_gs_dec(code, p0, q, end, pf, rex, b)
        } else if (!((pf & 16) == 0)) {
            xcl_x86_lock_dec(code, p0, q, end, pf, rex)
        } else if ((b == 196) || (b == 197)) {
            if ((!(pf == 0)) || (!(rex == 0))) {
                xcl_bad(1, "prefixed VEX")
            } else {
                xcl_x86_vex(code, p0, q, end)
            }
        } else if (b == 98) {
            if ((!(pf == 0)) || (!(rex == 0))) {
                xcl_bad(1, "prefixed EVEX")
            } else {
                xcl_x86_evex(code, p0, q, end)
            }
        } else if (b == 15) {
            xcl_x86_0f(code, p0, al_wrap((q + 1)), end, addr, pf, rex)
        } else {
            xcl_x86_1b(code, p0, q, end, addr, pf, rex, b)
        }
    }
}

/// Decode one x86-64 instruction at p (virtual address addr).
pub fn xcl_x86_dec(code: String, p: i64, end: i64, addr: i64) -> Val {
    xcl_x86_pfx(code, p, p, end, addr, 0, 0)
}

/// Integer ALU source keys: adc / sbb (k = 2, 3) also read the flags.
pub fn xcl_alu_ss(k: i64, ss: Val) -> Val {
    if ((k == 2) || (k == 3)) {
        cons(80, ss)
    } else {
        ss
    }
}

/// Mnemonic of ALU group index k.
pub fn xcl_alu_name(k: i64) -> String {
    nth(k, vec!["add", "or", "adc", "sbb", "and", "sub", "xor", "cmp"])
}

/// ALU opcodes 00..3D (forms E,G / G,E / AL|eAX,imm).
pub fn xcl_x86_alu(code: String, p0: i64, q: i64, end: i64, pf: i64, rex: i64, b: i64) -> Val {
    let k = (b >> 3);
    let form = (b & 7);
    let byte = ((form & 1) == 0);
    let nm = xcl_alu_name(k);
    if (form >= 4) {
        let isz = (if al_truthy(&(byte)) { 1 } else { (if (xcl_ow(pf, rex) == 2) { 2 } else { 4 }) });
        let n = al_wrap((al_wrap((q - p0)) + al_wrap((1 + isz))));
        if (al_wrap((p0 + n)) > end) {
            xcl_bad(0, "truncated")
        } else if (k == 7) {
            xcl_ins(n, 0, vec![80], vec![0], None, -1, nm)
        } else {
            xcl_ins(n, 0, vec![0, 80], xcl_alu_ss(k, vec![0]), None, -1, nm)
        }
    } else {
        let mr = xcl_modrm(code, al_wrap((q + 1)), end, rex);
        if mr.is_none() {
            xcl_bad(0, "truncated")
        } else {
            let n = al_wrap((al_wrap((q - p0)) + al_wrap((1 + al_at(mr, 0)))));
            let w = (if al_truthy(&(byte)) { 1 } else { xcl_ow(pf, rex) });
            let gk = (if al_truthy(&(byte)) { xcl_b8(al_at(mr, 2), rex) } else { al_at(mr, 2) });
            let ek = (if al_truthy(&(byte)) { xcl_b8(al_at(mr, 3), rex) } else { al_at(mr, 3) });
            let edst = (form < 2);
            let r3 = (al_at(mr, 1) == 3);
            if (al_truthy(&(r3)) && ((k == 5) || (k == 6)) && (gk == ek) && (w >= 4)) {
                xcl_pub(n, vec![ek, 80], 0, nm)
            } else if (al_truthy(&(r3)) && (k == 0) && (w == 8)) {
                xcl_ins(n, 15, vec![(if al_truthy(&(edst)) { ek } else { gk }), 80], vec![ek, gk], None, -1, nm)
            } else if (k == 7) {
                let ins = xcl_eop(n, 0, mr, vec![ek], w, true, None, vec![80], vec![gk], nm);
                if (al_truthy(&(r3)) && (w == 8)) {
                    vec_set(
                        ins,
                        10,
                        vec![(if al_truthy(&(edst)) { ek } else { gk }), (if al_truthy(&(edst)) { gk } else { ek }), 0]
                    )
                } else {
                    ins
                }
            } else {
                let ins = if al_truthy(&(edst)) {
                    xcl_eop(n, 0, mr, vec![ek], w, true, true, vec![80], xcl_alu_ss(k, vec![gk]), nm)
                } else {
                    xcl_eop(n, 0, mr, vec![ek], w, true, None, vec![gk, 80], xcl_alu_ss(k, vec![gk]), nm)
                };
                if (al_truthy(&(r3)) && (k == 1) && (w == 8) && (!(gk == ek))) {
                    xcl_vd(ins)
                } else {
                    ins
                }
            }
        }
    }
}

/// Group 1 (80, 81, 83): ALU E, imm; add/sub of a register is an add-immediate (tracks stack offsets and bounds).
pub fn xcl_x86_grp1(code: String, p0: i64, q: i64, end: i64, pf: i64, rex: i64, b: i64) -> Val {
    let mr = xcl_modrm(code, al_wrap((q + 1)), end, rex);
    if (mr.is_none() || (b == 130)) {
        xcl_bad(0, "truncated or invalid group 1")
    } else {
        let byte = (b == 128);
        let isz = (if (b == 129) { (if (xcl_ow(pf, rex) == 2) { 2 } else { 4 }) } else { 1 });
        let ip = al_wrap((al_wrap((q + 1)) + al_at(mr, 0)));
        let n = al_wrap((al_wrap((ip - p0)) + isz));
        let imm = (if (al_wrap((ip + isz)) > end) { 0 } else { (if (isz == 4) { xcl_s32(code, ip) } else { (if (isz == 1) { xcl_s8(code, ip) } else { {
            let u = bytes_u16_at(code, ip);
            if (u >= 32768) {
                al_wrap((u - 65536))
            } else {
                u
            }
        } }) }) });
        let k = (al_at(mr, 2) & 7);
        let w = (if al_truthy(&(byte)) { 1 } else { xcl_ow(pf, rex) });
        let r3 = (al_at(mr, 1) == 3);
        let ek = (if al_truthy(&(byte)) { xcl_b8(al_at(mr, 3), rex) } else { al_at(mr, 3) });
        let nm = xcl_alu_name(k);
        if (al_wrap((ip + isz)) > end) {
            xcl_bad(0, "truncated")
        } else if (k == 7) {
            let ins = xcl_eop(n, 0, mr, vec![ek], w, true, None, vec![80], None, nm);
            if (al_truthy(&(r3)) && (w == 8) && (imm >= 0)) {
                vec_set(ins, 10, vec![ek, -1, imm])
            } else {
                ins
            }
        } else if (al_truthy(&(r3)) && (w == 8) && ((k == 0) || (k == 5))) {
            vec_set(
                xcl_ins(n, 11, vec![ek, 80], vec![ek], None, -1, nm),
                9,
                (if (k == 5) { al_wrap((0 - imm)) } else { imm })
            )
        } else {
            xcl_eop(n, 0, mr, vec![ek], w, true, true, vec![80], xcl_alu_ss(k, None), nm)
        }
    }
}

/// Shift group 2 (C0, C1, D0..D3): E <- shift(E) (D2/D3 count in cl); flags are read because a zero count keeps them.
pub fn xcl_x86_grp2(code: String, p0: i64, q: i64, end: i64, pf: i64, rex: i64, b: i64) -> Val {
    let mr = xcl_modrm(code, al_wrap((q + 1)), end, rex);
    if mr.is_none() {
        xcl_bad(0, "truncated")
    } else {
        let byte = ((b == 192) || ((b == 208) || (b == 210)));
        let isz = (if (b < 194) { 1 } else { 0 });
        let n = al_wrap((al_wrap((q - p0)) + al_wrap((1 + al_wrap((al_at(mr, 0) + isz))))));
        let w = (if al_truthy(&(byte)) { 1 } else { xcl_ow(pf, rex) });
        let rg = (al_at(mr, 2) & 7);
        let ek = (if al_truthy(&(byte)) { xcl_b8(al_at(mr, 3), rex) } else { al_at(mr, 3) });
        if (al_wrap((p0 + n)) > end) {
            xcl_bad(0, "truncated")
        } else {
            let cnt = (if ((b == 208) || (b == 209)) { 1 } else { (if (b < 194) { (al_at(code, al_wrap((al_wrap((q + 1)) + al_at(mr, 0)))) & (if (w == 8) { 63 } else { 31 })) } else { -1 }) });
            let sh_pure = ((rg == 4) || ((rg == 5) || (rg == 7)));
            let ss = (if (b >= 210) { vec![1, 80] } else { (if (al_truthy(&(sh_pure)) && (cnt >= 1)) { None } else { vec![80] }) });
            let ins = xcl_eop(n, (if (b >= 210) { 17 } else { 0 }), mr, vec![ek], w, true, true, vec![80], ss, "shift");
            if (b >= 210) {
                vec_set(ins, 9, 1)
            } else if (al_truthy(&(sh_pure)) && (cnt >= 2)) {
                vec_set(ins, 9, -2)
            } else {
                ins
            }
        }
    }
}

/// Group 3 (F6, F7): test imm / not / neg / mul / imul; div and idiv are forbidden (variable latency).
pub fn xcl_x86_grp3(code: String, p0: i64, q: i64, end: i64, pf: i64, rex: i64, b: i64) -> Val {
    let mr = xcl_modrm(code, al_wrap((q + 1)), end, rex);
    if mr.is_none() {
        xcl_bad(0, "truncated")
    } else {
        let byte = (b == 246);
        let k = (al_at(mr, 2) & 7);
        let isz = if (k < 2) {
            (if al_truthy(&(byte)) { 1 } else { (if (xcl_ow(pf, rex) == 2) { 2 } else { 4 }) })
        } else {
            0
        };
        let n = al_wrap((al_wrap((q - p0)) + al_wrap((1 + al_wrap((al_at(mr, 0) + isz))))));
        let w = (if al_truthy(&(byte)) { 1 } else { xcl_ow(pf, rex) });
        let ek = vec![(if al_truthy(&(byte)) { xcl_b8(al_at(mr, 3), rex) } else { al_at(mr, 3) })];
        if (al_wrap((p0 + n)) > end) {
            xcl_bad(0, "truncated")
        } else if (k < 2) {
            let ins = xcl_eop(n, 0, mr, ek, w, true, None, vec![80], None, "test");
            let ip = al_wrap((al_wrap((q + 1)) + al_at(mr, 0)));
            let hi8 = if al_truthy(&(byte)) {
                ((rex == 0) && ((al_at(mr, 3) >= 4) && (al_at(mr, 3) < 8)))
            } else {
                None
            };
            let iv = (if al_truthy(&(hi8)) { 0 } else { (if ((al_at(mr, 1) == 3) && (isz == 1)) { al_at(code, ip) } else { (if ((al_at(mr, 1) == 3) && (isz == 4)) { xcl_s32(code, ip) } else { 0 }) }) });
            if ((iv >= 1) && (iv <= 7)) {
                vec_set(ins, 9, iv)
            } else {
                ins
            }
        } else if (k == 2) {
            xcl_eop(n, 0, mr, ek, w, true, true, None, None, "not")
        } else if (k == 3) {
            xcl_eop(n, 0, mr, ek, w, true, true, vec![80], None, "neg")
        } else if (k < 6) {
            xcl_eop(n, 0, mr, ek, w, true, None, (if al_truthy(&(byte)) { vec![0, 80] } else { vec![0, 2, 80] }), (if (w == 2) { vec![0, 2] } else { vec![0] }), "mul")
        } else {
            xcl_bad(n, (if (k == 6) { "div (variable-latency divide)" } else { "idiv (variable-latency divide)" }))
        }
    }
}

/// Groups 4/5 (FE, FF): inc / dec / push; call and jmp through registers or memory are forbidden.
pub fn xcl_x86_grp5(code: String, p0: i64, q: i64, end: i64, pf: i64, rex: i64, b: i64) -> Val {
    let mr = xcl_modrm(code, al_wrap((q + 1)), end, rex);
    if mr.is_none() {
        xcl_bad(0, "truncated")
    } else {
        let k = (al_at(mr, 2) & 7);
        let n = al_wrap((al_wrap((q - p0)) + al_wrap((1 + al_at(mr, 0)))));
        let byte = (b == 254);
        let ek = (if al_truthy(&(byte)) { xcl_b8(al_at(mr, 3), rex) } else { al_at(mr, 3) });
        if (k < 2) {
            xcl_eop(n, 0, mr, vec![ek], (if al_truthy(&(byte)) { 1 } else { xcl_ow(pf, rex) }), true, true, vec![80], vec![80], (if (k == 0) { "inc" } else { "dec" }))
        } else if ((k == 6) && (!al_truthy(&(byte))) && (al_at(mr, 1) == 3)) {
            if (xcl_ow(pf, rex) == 2) {
                xcl_bad(n, "16-bit push")
            } else {
                xcl_ins(n, 8, None, vec![ek], None, -1, "push")
            }
        } else {
            xcl_bad(n, "indirect call/jmp or unmodeled group 5")
        }
    }
}

/// MOV / LEA / TEST forms with a ModRM operand (84, 85, 88..8B, 8D, C6, C7).
pub fn xcl_x86_movs(code: String, p0: i64, q: i64, end: i64, pf: i64, rex: i64, b: i64) -> Val {
    let mr = xcl_modrm(code, al_wrap((q + 1)), end, rex);
    if mr.is_none() {
        xcl_bad(0, "truncated")
    } else {
        let byte = ((b == 132) || ((b == 136) || ((b == 138) || (b == 198))));
        let w = (if al_truthy(&(byte)) { 1 } else { xcl_ow(pf, rex) });
        let gk = (if al_truthy(&(byte)) { xcl_b8(al_at(mr, 2), rex) } else { al_at(mr, 2) });
        let ek = vec![(if al_truthy(&(byte)) { xcl_b8(al_at(mr, 3), rex) } else { al_at(mr, 3) })];
        let isz = (if (b == 198) { 1 } else { (if (b == 199) { (if (xcl_ow(pf, rex) == 2) { 2 } else { 4 }) } else { 0 }) });
        let ip = al_wrap((al_wrap((q + 1)) + al_at(mr, 0)));
        let n = al_wrap((al_wrap((ip - p0)) + isz));
        if (al_wrap((ip + isz)) > end) {
            xcl_bad(0, "truncated")
        } else if (b < 134) {
            let ins = xcl_eop(n, 0, mr, ek, w, true, None, vec![80], vec![gk], "test");
            if ((al_at(mr, 1) == 3) && (w == 8) && (gk == head(ek))) {
                vec_set(ins, 10, vec![gk, -1, -2])
            } else {
                ins
            }
        } else if ((b < 138) && (w < 4)) {
            xcl_eop(n, 0, mr, ek, w, true, true, None, vec![gk], "mov")
        } else if ((b < 138) && (w == 8)) {
            xcl_eop(n, 1, mr, ek, w, None, true, None, vec![gk], "mov")
        } else if (b < 138) {
            xcl_eop(n, 0, mr, ek, w, None, true, None, vec![gk], "mov")
        } else if ((b < 140) && (w < 4)) {
            xcl_eop(n, 0, mr, ek, w, true, None, vec![gk], vec![gk], "mov")
        } else if ((b < 140) && (w == 8)) {
            xcl_eop(n, 1, mr, ek, w, true, None, vec![gk], None, "mov")
        } else if (b < 140) {
            xcl_eop(n, 0, mr, ek, w, true, None, vec![gk], None, "mov")
        } else if (b == 141) {
            if (al_at(mr, 1) == 3) {
                xcl_bad(n, "lea with a register operand")
            } else if ((w == 8) || (al_at(al_at(mr, 4), 0) == -2)) {
                xcl_ins(n, 12, vec![gk], (if (w == 2) { vec![gk] } else { None }), xcl_memw(al_at(mr, 4), 0, 0), -1, "lea")
            } else if (w == 2) {
                xcl_ins(n, 0, vec![gk], cons(gk, xcl_mregs(al_at(mr, 4))), None, -1, "lea")
            } else {
                xcl_ins(n, 0, vec![gk], xcl_mregs(al_at(mr, 4)), None, -1, "lea")
            }
        } else if (!((al_at(mr, 2) & 7) == 0)) {
            xcl_bad(n, "unmodeled C6/C7")
        } else if ((al_at(mr, 1) == 3) && (w < 4)) {
            xcl_ins(n, 0, ek, ek, None, -1, "mov")
        } else if (al_at(mr, 1) == 3) {
            xcl_pub(n, ek, xcl_s32(code, ip), "mov")
        } else {
            vec_set(
                xcl_eop(n, 2, mr, ek, w, None, true, None, None, "mov"),
                9,
                (if (isz == 1) { al_at(code, ip) } else { (if (isz == 2) { bytes_u16_at(code, ip) } else { (if (w == 4) { bytes_u32_at(code, ip) } else { xcl_s32(code, ip) }) }) })
            )
        }
    }
}

/// One-byte opcode map.
pub fn xcl_x86_1b(code: String, p0: i64, q: i64, end: i64, addr: i64, pf: i64, rex: i64, b: i64) -> Val {
    let bx = (if ((rex & 1) == 0) { 0 } else { 8 });
    let n1 = al_wrap((al_wrap((q - p0)) + 1));
    if ((b < 64) && ((b & 7) < 6)) {
        xcl_x86_alu(code, p0, q, end, pf, rex, b)
    } else if ((b >= 80) && (b < 88)) {
        if (xcl_ow(pf, rex) == 2) {
            xcl_bad(n1, "16-bit push")
        } else {
            xcl_ins(n1, 8, None, vec![(al_wrap((b - 80)) | bx)], None, -1, "push")
        }
    } else if ((b >= 88) && (b < 96)) {
        if (xcl_ow(pf, rex) == 2) {
            xcl_bad(n1, "16-bit pop")
        } else {
            xcl_ins(n1, 9, vec![(al_wrap((b - 88)) | bx)], None, None, -1, "pop")
        }
    } else if (b == 106) {
        if (xcl_ow(pf, rex) == 2) {
            xcl_bad(n1, "16-bit push imm8")
        } else if (al_wrap((q + 1)) >= end) {
            xcl_bad(0, "truncated")
        } else {
            vec_set(
                xcl_ins(al_wrap((n1 + 1)), 19, None, None, None, -1, "push imm8"),
                9,
                xcl_s8(code, al_wrap((q + 1)))
            )
        }
    } else if ((!((pf & 1) == 0)) &&
        (((b >= 112) && (b < 128)) || (b == 195) || (b == 232) || (b == 233) || (b == 235))) {
        xcl_bad(n1, "operand-size prefixed near branch or return (vendor-dependent width)")
    } else if ((b >= 112) && (b < 128)) {
        if (al_wrap((q + 1)) >= end) {
            xcl_bad(0, "truncated")
        } else {
            xcl_jcc(al_wrap((n1 + 1)), al_wrap((al_wrap((addr + al_wrap((n1 + 1)))) + xcl_s8(code, al_wrap((q + 1))))), xcl_x86_cls(al_wrap((b - 112))), "jcc")
        }
    } else if ((b >= 128) && (b <= 131)) {
        xcl_x86_grp1(code, p0, q, end, pf, rex, b)
    } else if ((b == 132) ||
        (b == 133) ||
        ((b >= 136) && (b <= 139)) ||
        (b == 141) ||
        (b == 198) ||
        (b == 199)) {
        xcl_x86_movs(code, p0, q, end, pf, rex, b)
    } else if ((b == 144) && (bx == 0)) {
        xcl_ins(n1, 14, None, None, None, -1, "nop")
    } else if ((b == 46) &&
        (pf == 1) &&
        (rex == 0) &&
        (al_wrap((q + 9)) <= end) &&
        (al_at(code, al_wrap((q + 1))) == 15) &&
        (al_at(code, al_wrap((q + 2))) == 31) &&
        (al_at(code, al_wrap((q + 3))) == 132) &&
        (al_at(code, al_wrap((q + 4))) == 0) &&
        (al_at(code, al_wrap((q + 5))) == 0) &&
        (al_at(code, al_wrap((q + 6))) == 0) &&
        (al_at(code, al_wrap((q + 7))) == 0) &&
        (al_at(code, al_wrap((q + 8))) == 0)) {
        xcl_ins(al_wrap((n1 + 8)), 14, None, None, None, -1, "nop")
    } else if (b == 168) {
        if (al_wrap((q + 1)) >= end) {
            xcl_bad(0, "truncated")
        } else {
            let iv = al_at(code, al_wrap((q + 1)));
            vec_set(
                xcl_ins(al_wrap((n1 + 1)), 0, vec![80], vec![0], None, -1, "test"),
                9,
                (if ((iv >= 1) && (iv <= 7)) { iv } else { 0 })
            )
        }
    } else if (b == 169) {
        let iw = (if (xcl_ow(pf, rex) == 2) { 2 } else { 4 });
        let n = al_wrap((n1 + iw));
        if (al_wrap((p0 + n)) > end) {
            xcl_bad(0, "truncated")
        } else {
            let iv = (if (iw == 4) { xcl_s32(code, al_wrap((q + 1))) } else { 0 });
            vec_set(
                xcl_ins(n, 0, vec![80], vec![0], None, -1, "test"),
                9,
                (if ((iv >= 1) && (iv <= 7)) { iv } else { 0 })
            )
        }
    } else if (((b == 170) || (b == 171)) && ((pf & 4) == 0)) {
        xcl_bad(n1, "stos without rep (unmodeled)")
    } else if ((b == 170) || (b == 171)) {
        xcl_ins(n1, 10, vec![7, 1], vec![0, 7, 1], None, -1, "rep stos")
    } else if ((b >= 176) && (b < 184)) {
        if (al_wrap((q + 1)) >= end) {
            xcl_bad(0, "truncated")
        } else {
            let r = vec![xcl_b8((al_wrap((b - 176)) | bx), rex)];
            xcl_ins(al_wrap((n1 + 1)), 0, r, r, None, -1, "mov")
        }
    } else if ((b >= 184) && (b < 192)) {
        let isz = (if (!((rex & 8) == 0)) { 8 } else { (if (!((pf & 1) == 0)) { 2 } else { 4 }) });
        let n = al_wrap((n1 + isz));
        if (al_wrap((p0 + n)) > end) {
            xcl_bad(0, "truncated")
        } else if (isz == 2) {
            let r = vec![(al_wrap((b - 184)) | bx)];
            xcl_ins(n, 0, r, r, None, -1, "mov")
        } else {
            xcl_pub(n, vec![(al_wrap((b - 184)) | bx)], (if (isz == 4) { bytes_u32_at(code, al_wrap((q + 1))) } else { -1 }), "mov")
        }
    } else if ((b == 192) || (b == 193) || ((b >= 208) && (b <= 211))) {
        xcl_x86_grp2(code, p0, q, end, pf, rex, b)
    } else if (b == 195) {
        xcl_ins(n1, 6, None, None, None, -1, "ret")
    } else if ((b == 233) || (b == 235)) {
        let n = al_wrap((n1 + (if (b == 233) { 4 } else { 1 })));
        if (al_wrap((p0 + n)) > end) {
            xcl_bad(0, "truncated")
        } else {
            xcl_ins(n, 5, None, None, None, al_wrap((al_wrap((addr + n)) + (if (b == 233) { xcl_s32(code, al_wrap((q + 1))) } else { xcl_s8(code, al_wrap((q + 1))) }))), "jmp")
        }
    } else if ((b == 246) || (b == 247)) {
        xcl_x86_grp3(code, p0, q, end, pf, rex, b)
    } else if ((b == 254) || (b == 255)) {
        xcl_x86_grp5(code, p0, q, end, pf, rex, b)
    } else if (b == 232) {
        let n = al_wrap((n1 + 4));
        if (al_wrap((p0 + n)) > end) {
            xcl_bad(0, "truncated")
        } else {
            xcl_ins(n, 18, None, None, None, al_wrap((al_wrap((addr + n)) + xcl_s32(code, al_wrap((q + 1))))), "call")
        }
    } else {
        xcl_bad(n1, concat("unknown opcode 0x", xcl_hex(b)))
    }
}

/// Two-byte opcode map (q = byte after 0F).
pub fn xcl_x86_0f(code: String, p0: i64, q: i64, end: i64, addr: i64, pf: i64, rex: i64) -> Val {
    if (q >= end) {
        xcl_bad(0, "truncated")
    } else {
        let b = al_at(code, q);
        let n1 = al_wrap((al_wrap((q - p0)) + 1));
        if (b == 5) {
            xcl_ins(n1, 21, vec![0, 1, 11, 80], vec![0, 7, 6, 2, 10, 8, 9], None, -1, "syscall")
        } else if ((b == 174) &&
            (pf == 4) &&
            (al_wrap((q + 1)) < end) &&
            al_truthy(&({
                let mb = al_at(code, al_wrap((q + 1)));
                ((mb >= 192) && ((((mb >> 3) & 7) == 1) || (((mb >> 3) & 7) == 3)))
            }))) {
            if ((rex & 8) == 0) {
                xcl_bad(al_wrap((n1 + 1)), "non-64-bit rdgsbase/wrgsbase (REX.W required)")
            } else {
                let mb = al_at(code, al_wrap((q + 1)));
                let rg = ((mb >> 3) & 7);
                let rm = ((mb & 7) | (if ((rex & 1) == 0) { 0 } else { 8 }));
                if (rg == 1) {
                    xcl_ins(al_wrap((n1 + 1)), 21, vec![rm], None, None, -1, "rdgsbase")
                } else {
                    xcl_ins(al_wrap((n1 + 1)), 21, None, vec![rm], None, -1, "wrgsbase")
                }
            }
        } else if (b == 31) {
            let mr = xcl_modrm(code, al_wrap((q + 1)), end, rex);
            if (mr.is_none() || (!((al_at(mr, 2) & 7) == 0))) {
                xcl_bad(n1, "unmodeled 0x0f 0x1f")
            } else {
                xcl_ins(al_wrap((n1 + al_at(mr, 0))), 14, None, None, None, -1, "nop")
            }
        } else if (b == 56) {
            xcl_x86_0f38(code, p0, al_wrap((q + 1)), end, pf, rex)
        } else if (b == 58) {
            xcl_x86_0f3a(code, p0, al_wrap((q + 1)), end, pf, rex)
        } else if (b == 162) {
            xcl_ins(n1, 0, vec![0, 1, 2, 3], vec![0, 1], None, -1, "cpuid")
        } else if ((b == 1) && (al_wrap((q + 1)) < end) && (al_at(code, al_wrap((q + 1))) == 208)) {
            xcl_ins(al_wrap((n1 + 1)), 0, vec![0, 2], vec![1], None, -1, "xgetbv")
        } else if ((b >= 128) && (b < 144) && (!((pf & 1) == 0))) {
            xcl_bad(n1, "operand-size prefixed near branch or return (vendor-dependent width)")
        } else if ((b >= 128) && (b < 144)) {
            if (al_wrap((q + 5)) > end) {
                xcl_bad(0, "truncated")
            } else {
                xcl_jcc(al_wrap((n1 + 4)), al_wrap((al_wrap((addr + al_wrap((n1 + 4)))) + xcl_s32(code, al_wrap((q + 1))))), xcl_x86_cls(al_wrap((b - 128))), "jcc")
            }
        } else if ((b >= 200) && (b < 208)) {
            let r = (al_wrap((b - 200)) | (if ((rex & 1) == 0) { 0 } else { 8 }));
            xcl_ins(n1, 0, vec![r], vec![r], None, -1, "bswap")
        } else {
            xcl_x86_gpr0f(code, p0, q, end, pf, rex, b)
        }
    }
}

/// Two-byte map GPR forms with ModRM (nop, cmov, setcc, imul, movzx/movsx, bsf/bsr/tzcnt/lzcnt, popcnt), else SSE.
pub fn xcl_x86_gpr0f(code: String, p0: i64, q: i64, end: i64, pf: i64, rex: i64, b: i64) -> Val {
    let mr = xcl_modrm(code, al_wrap((q + 1)), end, rex);
    if mr.is_none() {
        xcl_bad(0, "truncated")
    } else {
        let n = al_wrap((al_wrap((q - p0)) + al_wrap((1 + al_at(mr, 0)))));
        let w = xcl_ow(pf, rex);
        let gk = al_at(mr, 2);
        let ek = vec![al_at(mr, 3)];
        let bk = vec![xcl_b8(al_at(mr, 3), rex)];
        let gs = (if (w == 2) { vec![gk] } else { None });
        if ((b == 31) && ((gk & 7) == 0)) {
            xcl_ins(n, 14, None, None, None, -1, "nop")
        } else if ((b >= 64) && (b < 80)) {
            xcl_eop(n, 0, mr, ek, w, true, None, vec![gk], vec![gk, 80], "cmov")
        } else if ((b >= 144) && (b < 160)) {
            xcl_eop(n, 0, mr, bk, 1, true, true, None, vec![80], "setcc")
        } else if (b == 175) {
            xcl_eop(n, 0, mr, ek, w, true, None, vec![gk, 80], vec![gk], "imul")
        } else if ((b == 182) || (b == 190)) {
            xcl_eop(n, 0, mr, bk, 1, true, None, vec![gk], gs, "movzx")
        } else if ((b == 183) || (b == 191)) {
            xcl_eop(n, 0, mr, ek, 2, true, None, vec![gk], gs, "movzx")
        } else if ((b == 188) || (b == 189)) {
            xcl_eop(n, 13, mr, ek, w, true, None, vec![gk, 80], vec![gk], "bit scan")
        } else if ((b == 184) && (pf == 4)) {
            xcl_eop(n, 0, mr, ek, w, true, None, vec![gk, 80], gs, "popcnt")
        } else {
            xcl_x86_sse(code, p0, q, end, pf, rex, b)
        }
    }
}

/// Legacy SSE operation at opcode byte q (ModRM at q + 1) in mode 0 = G op= E, 1 = G <- E, 2 = E <- G, 3 = flags,
/// 4 = shift E by imm; eg / gg select GPR (else xmm) operands; isz immediate bytes; xs extra sources.
pub fn xcl_xop(code: String, p0: i64, q: i64, end: i64, rex: i64, mode: i64, w: i64, isz: i64, txt: String, eg: bool, gg: bool, xs: Val) -> Val {
    let mr = xcl_modrm(code, al_wrap((q + 1)), end, rex);
    if mr.is_none() {
        xcl_bad(0, "truncated")
    } else {
        let n = al_wrap((al_wrap((q - p0)) + al_wrap((1 + al_wrap((al_at(mr, 0) + isz))))));
        let gk = (if al_truthy(&(gg)) { al_at(mr, 2) } else { al_wrap((16 + al_at(mr, 2))) });
        let ek = (if al_truthy(&(eg)) { al_at(mr, 3) } else { al_wrap((16 + al_at(mr, 3))) });
        let r3 = (al_at(mr, 1) == 3);
        if (al_wrap((p0 + n)) > end) {
            xcl_bad(0, "truncated")
        } else if (mode == 0) {
            xcl_eop(n, 0, mr, vec![ek], w, true, None, vec![gk], cons(gk, xs), txt)
        } else if (mode == 1) {
            xcl_eop(n, 0, mr, vec![ek], w, true, None, vec![gk], xs, txt)
        } else if (mode == 2) {
            xcl_eop(n, 0, mr, vec![ek], w, None, true, None, vec![gk], txt)
        } else if (mode == 3) {
            let ins = xcl_eop(n, 0, mr, vec![ek], w, true, None, vec![80], vec![gk], txt);
            if (al_truthy(&(r3)) && (gk == ek)) {
                xcl_vd(ins)
            } else {
                ins
            }
        } else if al_truthy(&(r3)) {
            xcl_ins(n, 0, vec![ek], vec![ek], None, -1, txt)
        } else {
            xcl_bad(n, "shift with a memory operand")
        }
    }
}

/// True when the ModRM at q + 1 is a register form whose reg and rm fields name the same register.
pub fn xcl_same_rr(code: String, q: i64, end: i64) -> bool {
    if (al_wrap((q + 1)) < end) {
        {
            let m = al_at(code, al_wrap((q + 1)));
            (((m >> 6) == 3) && (((m >> 3) & 7) == (m & 7)))
        }
    } else {
        None
    }
}

/// Legacy SSE two-byte map (pxor/pand/por/padd*/punpck*, movdqa/movdqu, pshufd, shifts, movd/movq, movups/movaps).
pub fn xcl_x86_sse(code: String, p0: i64, q: i64, end: i64, pf: i64, rex: i64, b: i64) -> Val {
    let wq = (if ((rex & 8) == 0) { 4 } else { 8 });
    let rb = ((rex & 4) == al_wrap(((rex & 1) << 2)));
    if ((pf == 1) && (b == 239) && al_truthy(&(xcl_same_rr(code, q, end))) && al_truthy(&(rb))) {
        xcl_pub(al_wrap((al_wrap((q - p0)) + 2)), vec![al_wrap((16 + (((al_at(code, al_wrap((q + 1))) >> 3) & 7) | (if ((rex & 4) == 0) { 0 } else { 8 }))))], 0, "pxor")
    } else if ((pf == 1) &&
        al_truthy(&({
            match b {
                212 | 219 | 223 | 235 | 239 | 254 | 250 | 251 | 108 | 109 | 98 | 106 | 97 | 105 | 244 | 118 | 102 => {
                    true
                }
                _ => {
                    None
                }
            }
        }))) {
        xcl_xop(code, p0, q, end, rex, 0, 16, 0, "sse", None, None, None)
    } else if (((pf == 1) || (pf == 4)) && (b == 111)) {
        xcl_xop(code, p0, q, end, rex, 1, 16, 0, "movdqu", None, None, None)
    } else if (((pf == 1) || (pf == 4)) && (b == 127)) {
        xcl_xop(code, p0, q, end, rex, 2, 16, 0, "movdqu", None, None, None)
    } else if ((!(pf == 0)) && (b == 112)) {
        xcl_xop(code, p0, q, end, rex, 1, 16, 1, "pshufd", None, None, None)
    } else if ((pf == 1) && ((b == 113) || (b == 114) || (b == 115))) {
        xcl_xop(code, p0, q, end, rex, 4, 16, 1, "psh", None, None, None)
    } else if ((pf == 1) && (b == 110)) {
        xcl_xop(code, p0, q, end, rex, 1, wq, 0, "movd", true, None, None)
    } else if ((pf == 1) && (b == 126)) {
        xcl_xop(code, p0, q, end, rex, 2, wq, 0, "movd", true, None, None)
    } else if ((pf == 4) && (b == 126)) {
        xcl_xop(code, p0, q, end, rex, 1, 8, 0, "movq", None, None, None)
    } else if ((pf == 1) && (b == 214)) {
        xcl_xop(code, p0, q, end, rex, 2, 8, 0, "movq", None, None, None)
    } else if ((pf == 0) && ((b == 16) || (b == 40))) {
        xcl_xop(code, p0, q, end, rex, 1, 16, 0, "movups", None, None, None)
    } else if ((pf == 0) && ((b == 17) || (b == 41))) {
        xcl_xop(code, p0, q, end, rex, 2, 16, 0, "movups", None, None, None)
    } else {
        xcl_bad(al_wrap((al_wrap((q - p0)) + 1)), concat("unknown opcode 0x0f 0x", xcl_hex(b)))
    }
}

/// ADX preserves every flag except its own carry bit. The shared flags key joins all flags, so it is both read
/// and written, even when the two explicit operands are public.
pub fn xcl_x86_adx(code: String, p0: i64, q: i64, end: i64, pf: i64, rex: i64) -> Val {
    let mr = xcl_modrm(code, al_wrap((q + 1)), end, rex);
    if mr.is_none() {
        xcl_bad(0, "truncated ADX operand")
    } else {
        let g = al_at(mr, 2);
        let n = al_wrap((al_wrap((al_wrap((q - p0)) + 1)) + al_at(mr, 0)));
        xcl_eop(n, 0, mr, vec![al_at(mr, 3)], (if ((rex & 8) == 0) { 4 } else { 8 }), true, None, vec![g, 80], vec![g, 80], (if (pf == 1) { "adcx" } else { "adox" }))
    }
}

/// Three-byte map 0F 38 (ADX, pshufb, aesenc*, aesimc, ptest, sha1nexte/msg1/msg2, sha256rnds2/msg1/msg2).
pub fn xcl_x86_0f38(code: String, p0: i64, q: i64, end: i64, pf: i64, rex: i64) -> Val {
    if (q >= end) {
        xcl_bad(0, "truncated")
    } else {
        let b = al_at(code, q);
        if ((b == 246) && ((pf == 1) || (pf == 4))) {
            xcl_x86_adx(code, p0, q, end, pf, rex)
        } else if ((pf == 1) &&
            al_truthy(&({
                match b {
                    0 | 220 | 221 | 222 | 223 | 4 | 11 | 28 | 29 | 30 => {
                        true
                    }
                    _ => {
                        None
                    }
                }
            }))) {
            xcl_xop(code, p0, q, end, rex, 0, 16, 0, "sse38", None, None, None)
        } else if ((pf == 1) && (b == 219)) {
            xcl_xop(code, p0, q, end, rex, 1, 16, 0, "aesimc", None, None, None)
        } else if ((pf == 1) && (b == 23)) {
            xcl_xop(code, p0, q, end, rex, 3, 16, 0, "ptest", None, None, None)
        } else if ((pf == 0) && ((b == 200) || (b == 201) || (b == 202))) {
            xcl_xop(code, p0, q, end, rex, 0, 16, 0, "sha1", None, None, None)
        } else if ((pf == 0) && (b == 203)) {
            xcl_xop(code, p0, q, end, rex, 0, 16, 0, "sha256rnds2", None, None, vec![16])
        } else if ((pf == 0) && ((b == 204) || (b == 205))) {
            xcl_xop(code, p0, q, end, rex, 0, 16, 0, "sha256msg", None, None, None)
        } else {
            xcl_bad(al_wrap((al_wrap((q - p0)) + 1)), concat("unknown opcode 0x0f 0x38 0x", xcl_hex(b)))
        }
    }
}

/// Three-byte map 0F 3A (palignr, pclmulqdq, aeskeygenassist, pblendw, sha1rnds4).
pub fn xcl_x86_0f3a(code: String, p0: i64, q: i64, end: i64, pf: i64, rex: i64) -> Val {
    if (q >= end) {
        xcl_bad(0, "truncated")
    } else {
        let b = al_at(code, q);
        if ((pf == 1) &&
            al_truthy(&({
                match b {
                    15 | 68 | 14 => {
                        true
                    }
                    _ => {
                        None
                    }
                }
            }))) {
            xcl_xop(code, p0, q, end, rex, 0, 16, 1, "sse3a", None, None, None)
        } else if ((pf == 1) && (b == 223)) {
            xcl_xop(code, p0, q, end, rex, 1, 16, 1, "aeskeygenassist", None, None, None)
        } else if ((pf == 0) && (b == 204)) {
            xcl_xop(code, p0, q, end, rex, 0, 16, 1, "sha1rnds4", None, None, None)
        } else {
            xcl_bad(al_wrap((al_wrap((q - p0)) + 1)), concat("unknown opcode 0x0f 0x3a 0x", xcl_hex(b)))
        }
    }
}

/// VEX prefix (C4 / C5 at q): decode the fields and dispatch the opcode.
pub fn xcl_x86_vex(code: String, p0: i64, q: i64, end: i64) -> Val {
    let three = (al_at(code, q) == 196);
    if (al_wrap((q + (if al_truthy(&(three)) { 4 } else { 3 }))) >= end) {
        xcl_bad(0, "truncated")
    } else {
        let b1 = al_at(code, al_wrap((q + 1)));
        let b2 = (if al_truthy(&(three)) { al_at(code, al_wrap((q + 2))) } else { b1 });
        let r = (if ((b1 & 128) == 0) { 4 } else { 0 });
        let x = (if (al_truthy(&(three)) && ((b1 & 64) == 0)) { 2 } else { 0 });
        let bb = (if (al_truthy(&(three)) && ((b1 & 32) == 0)) { 1 } else { 0 });
        let mm = (if al_truthy(&(three)) { (b1 & 31) } else { 1 });
        let w = (if (al_truthy(&(three)) && (b2 >= 128)) { 8 } else { 0 });
        let vvvv = (((b2 >> 3) & 15) ^ 15);
        let l = ((b2 >> 2) & 1);
        let pp = (b2 & 3);
        xcl_vex_op(code, p0, al_wrap((q + (if al_truthy(&(three)) { 3 } else { 2 }))), end, (320 | (w | (r | (x | bb)))), mm, pp, l, vvvv)
    }
}

/// Vector operand keys of register n (both halves when l = 1).
pub fn xcl_vk(n: i64, l: i64) -> Val {
    if (l == 1) {
        vec![al_wrap((16 + n)), al_wrap((48 + n))]
    } else {
        vec![al_wrap((16 + n))]
    }
}

/// VEX operand form of (map, pp, opcode): 1 rvm, 2 rm, 3 vmi (shift imm), 4 mr (store / extract), 5 vptest,
/// 6 rorx, 7 andn, 8 mulx, 9 vmovd/q xmm <- gpr, 10 vmovd/q gpr <- xmm; 0 unmodeled.
pub fn xcl_vex_form(mm: i64, pp: i64, o: i64) -> i64 {
    if ((mm == 1) && (pp == 1)) {
        match o {
            212 | 219 | 223 | 235 | 239 | 254 | 250 | 251 | 108 | 109 | 98 | 106 | 97 | 105 | 244 | 118 | 102 | 252 | 213 => {
                1
            }
            214 | 127 => {
                4
            }
            111 | 112 => {
                2
            }
            113 | 114 | 115 => {
                3
            }
            110 => {
                9
            }
            126 => {
                10
            }
            _ => {
                0
            }
        }
    } else if ((mm == 1) && (pp == 2)) {
        if ((o == 111) || (o == 126)) {
            2
        } else if (o == 127) {
            4
        } else {
            0
        }
    } else if ((mm == 1) && (pp == 0)) {
        if (o == 87) {
            1
        } else if ((o == 16) || (o == 40)) {
            2
        } else if ((o == 17) || (o == 41)) {
            4
        } else {
            0
        }
    } else if ((mm == 2) && (pp == 1)) {
        match o {
            0 | 220 | 221 | 222 | 223 | 40 | 64 | 54 | 69 | 70 | 71 | 11 | 43 | 57 | 59 | 61 | 63 | 62 | 4 | 28 | 29 | 30 => {
                1
            }
            88 | 89 | 90 | 37 | 24 | 25 | 32 | 33 | 35 | 36 => {
                2
            }
            23 => {
                5
            }
            _ => {
                0
            }
        }
    } else if ((mm == 2) && (pp == 0) && (o == 242)) {
        7
    } else if ((mm == 2) && (pp == 3) && (o == 246)) {
        8
    } else if ((mm == 3) && (pp == 1)) {
        match o {
            0 | 1 => {
                2
            }
            15 | 68 | 70 | 56 | 2 | 14 => {
                1
            }
            57 => {
                4
            }
            _ => {
                0
            }
        }
    } else if ((mm == 3) && (pp == 3) && (o == 240)) {
        6
    } else {
        0
    }
}

/// VEX instruction at opcode byte q (rexlike carries W/R/X/B), length-checked.
pub fn xcl_vex_op(code: String, p0: i64, q: i64, end: i64, rx: i64, mm: i64, pp: i64, l: i64, v: i64) -> Val {
    let o = al_at(code, q);
    let n1 = al_wrap((al_wrap((q - p0)) + 1));
    if ((mm == 1) && (o == 119)) {
        xcl_pub(n1, if (l == 1) {
            xcl_range(16, 32, reverse(xcl_range(48, 64, None)))
        } else {
            xcl_range(48, 64, None)
        }, 0, (if (l == 1) { "vzeroall" } else { "vzeroupper" }))
    } else {
        let f = xcl_vex_form(mm, pp, o);
        let mr = xcl_modrm(code, al_wrap((q + 1)), end, rx);
        if ((f == 0) || mr.is_none() || ((f == 8) && (!(l == 0)))) {
            xcl_bad(n1, concat("unmodeled VEX opcode map ", mm.to_string(), " 0x", xcl_hex(o)))
        } else {
            let isz = (if ((mm == 3) || ((mm == 1) && (o >= 112) && (o <= 115))) { 1 } else { 0 });
            let n = al_wrap((n1 + al_wrap((al_at(mr, 0) + isz))));
            if (al_wrap((p0 + n)) > end) {
                xcl_bad(0, "truncated")
            } else {
                xcl_vex_build(n, f, mr, o, l, v, (if ((rx & 8) == 0) { 4 } else { 8 }), ((f == 1) && ((mm == 1) && ((o == 239) || (o == 87)))))
            }
        }
    }
}

/// Build the record of a decoded VEX instruction of form f (see `xcl-vex-form`).
pub fn xcl_vex_build(n: i64, f: i64, mr: Val, o: i64, l: i64, v: i64, wq: i64, zp: bool) -> Val {
    let g = al_at(mr, 2);
    let e = al_at(mr, 3);
    let r3 = (al_at(mr, 1) == 3);
    let vw = (if (l == 1) { 32 } else { 16 });
    let zd = (if (l == 1) { None } else { vec![al_wrap((48 + g))] });
    let ek = (if al_truthy(&(r3)) { xcl_vk(e, l) } else { None });
    if (al_truthy(&(zp)) && al_truthy(&(r3)) && (v == e)) {
        xcl_pub(n, vec![al_wrap((16 + g)), al_wrap((48 + g))], 0, "vpxor")
    } else if (f == 1) {
        vec_set(xcl_eop(n, 0, mr, ek, vw, true, None, xcl_vk(g, l), xcl_vk(v, l), "vex"), 8, zd)
    } else if (f == 2) {
        vec_set(
            xcl_eop(n, 0, mr, ek, (if (o == 126) { 8 } else { vw }), true, None, xcl_vk(g, l), None, "vex"),
            8,
            zd
        )
    } else if (f == 3) {
        if al_truthy(&(r3)) {
            vec_set(
                xcl_ins(n, 0, xcl_vk(v, l), ek, None, -1, "vshift"),
                8,
                (if (l == 1) { None } else { vec![al_wrap((48 + v))] })
            )
        } else {
            xcl_bad(n, "vex shift with memory")
        }
    } else if (f == 4) {
        if (o == 57) {
            vec_set(
                xcl_eop(n, 0, mr, (if al_truthy(&(r3)) { vec![al_wrap((16 + e))] } else { None }), 16, None, true, None, xcl_vk(g, 1), "vextracti128"),
                8,
                (if al_truthy(&(r3)) { vec![al_wrap((48 + e))] } else { None })
            )
        } else {
            vec_set(
                xcl_eop(n, 0, mr, ek, (if (o == 214) { 8 } else { vw }), None, true, None, xcl_vk(g, l), "vmov"),
                8,
                (if (al_truthy(&(r3)) && (l == 0)) { vec![al_wrap((48 + e))] } else { None })
            )
        }
    } else if (f == 5) {
        let ins = xcl_eop(n, 0, mr, ek, vw, true, None, vec![80], xcl_vk(g, l), "vptest");
        if (al_truthy(&(r3)) && (g == e)) {
            xcl_vd(ins)
        } else {
            ins
        }
    } else if (f == 6) {
        xcl_eop(n, 0, mr, vec![e], wq, true, None, vec![g], None, "rorx")
    } else if (f == 7) {
        xcl_eop(n, 0, mr, vec![e], wq, true, None, vec![g, 80], vec![v], "andn")
    } else if (f == 8) {
        xcl_eop(n, 0, mr, vec![e], wq, true, None, vec![g, v], vec![2], "mulx")
    } else if (f == 9) {
        vec_set(
            xcl_eop(n, 0, mr, vec![e], wq, true, None, vec![al_wrap((16 + g))], None, "vmovd"),
            8,
            vec![al_wrap((48 + g))]
        )
    } else {
        xcl_eop(n, 0, mr, vec![e], wq, None, true, None, vec![al_wrap((16 + g))], "vmovd")
    }
}

/// EVEX (62 at q): unmasked, no broadcast / rounding, L'L <= 2 (xmm, ymm, zmm) and registers 0..31; the high key of a
/// vector register covers all of its bits above 127. Only the opcodes of `xcl-evex-form` are modeled (fail closed).
pub fn xcl_x86_evex(code: String, p0: i64, q: i64, end: i64) -> Val {
    if (al_wrap((q + 5)) >= end) {
        xcl_bad(0, "truncated")
    } else {
        let e0 = al_at(code, al_wrap((q + 1)));
        let e1 = al_at(code, al_wrap((q + 2)));
        let e2 = al_at(code, al_wrap((q + 3)));
        let w = (e1 >> 7);
        let ll = ((e2 >> 5) & 3);
        let v = ((((e1 >> 3) & 15) ^ 15) | (if ((e2 & 8) == 0) { 16 } else { 0 }));
        let rx = (320 | (al_wrap((w << 3)) | ((if ((e0 & 128) == 0) { 4 } else { 0 }) | ((if ((e0 & 64) == 0) { 2 } else { 0 }) | (if ((e0 & 32) == 0) { 1 } else { 0 })))));
        if ((!((e0 & 12) == 0)) || ((e1 & 4) == 0) || (!((e2 & 151) == 0)) || (ll > 2)) {
            xcl_bad(al_wrap((al_wrap((q - p0)) + 5)), "unmodeled EVEX instruction (masking, broadcast, rounding or reserved bits)")
        } else {
            xcl_evex_op(code, p0, al_wrap((q + 4)), end, rx, (e0 & 3), (e1 & 3), ll, v, e0)
        }
    }
}

/// EVEX operand form of (map, pp, opcode, w) as in `xcl-vex-form` (1 rvm, 2 rm, 3 vmi shift, 4 mr) and the memory operand
/// size for vector length ll: (pair form size), form 0 = unmodeled. Full-vector operands have size 16 << ll; the
/// 128 / 256-bit broadcast, insert and extract forms have their fixed tuple size, and W-sensitive T1S forms validate W.
pub fn xcl_evex_form(mm: i64, pp: i64, o: i64, ll: i64, w: i64) -> (i64, i64) {
    let fv = al_wrap((16 << (ll & 63)));
    let w1 = (!(w == 0));
    if ((mm == 1) && (pp == 1)) {
        match o {
            239 | 254 | 212 | 219 | 235 | 223 | 108 | 109 | 98 | 106 | 244 | 250 | 251 => {
                cons(1, fv)
            }
            111 | 112 => {
                cons(2, fv)
            }
            113 | 114 | 115 => {
                cons(3, fv)
            }
            127 => {
                cons(4, fv)
            }
            214 => {
                if ((ll == 0) && al_truthy(&(w1))) {
                    cons(4, 8)
                } else {
                    cons(0, 0)
                }
            }
            110 => {
                if (ll == 0) {
                    cons(9, (if al_truthy(&(w1)) { 8 } else { 4 }))
                } else {
                    cons(0, 0)
                }
            }
            126 => {
                if (ll == 0) {
                    cons(10, (if al_truthy(&(w1)) { 8 } else { 4 }))
                } else {
                    cons(0, 0)
                }
            }
            _ => {
                cons(0, 0)
            }
        }
    } else if ((mm == 1) && (pp == 2)) {
        if (o == 111) {
            cons(2, fv)
        } else if ((o == 126) && (ll == 0) && al_truthy(&(w1))) {
            cons(2, 8)
        } else if (o == 127) {
            cons(4, fv)
        } else {
            cons(0, 0)
        }
    } else if ((mm == 2) && (pp == 1)) {
        match o {
            0 | 220 | 221 | 222 | 223 | 64 | 180 | 181 => {
                cons(1, fv)
            }
            88 => {
                if (!al_truthy(&(w1))) {
                    cons(2, 4)
                } else {
                    cons(0, 0)
                }
            }
            89 => {
                if al_truthy(&(w1)) {
                    cons(2, 8)
                } else {
                    cons(0, 0)
                }
            }
            90 => {
                if (ll > 0) {
                    cons(2, 16)
                } else {
                    cons(0, 0)
                }
            }
            _ => {
                cons(0, 0)
            }
        }
    } else if ((mm == 3) && (pp == 1)) {
        match o {
            68 | 37 | 67 | 3 | 15 => {
                cons(1, fv)
            }
            0 => {
                if ((ll > 0) && al_truthy(&(w1))) {
                    cons(2, fv)
                } else {
                    cons(0, 0)
                }
            }
            56 => {
                cons(1, 16)
            }
            58 => {
                cons(1, 32)
            }
            57 => {
                cons(4, 16)
            }
            59 => {
                cons(4, 32)
            }
            _ => {
                cons(0, 0)
            }
        }
    } else {
        cons(0, 0)
    }
}

/// EVEX instruction at opcode byte q: extend ModRM.reg by EVEX.R' and a register rm by EVEX.X (rejecting EVEX.X == 0
/// on GPR rm forms 9/10), scale a disp8 by the memory operand size, build through `xcl-vex-build`, then set the exact
/// memory width; vpternlog and vpmadd52 also read their destination.
pub fn xcl_evex_op(code: String, p0: i64, q: i64, end: i64, rx: i64, mm: i64, pp: i64, ll: i64, v: i64, e0: i64) -> Val {
    let o = al_at(code, q);
    let n1 = al_wrap((al_wrap((q - p0)) + 1));
    let fs = xcl_evex_form(mm, pp, o, ll, ((rx >> 3) & 1));
    let f = head(fs);
    let nm = tail(fs);
    let mr0 = xcl_modrm(code, al_wrap((q + 1)), end, rx);
    if ((f == 0) ||
        mr0.is_none() ||
        ((mm == 2) && (o == 90) && (al_at(mr0, 1) == 3)) ||
        (((f == 9) || (f == 10)) && (al_at(mr0, 1) == 3) && ((e0 & 64) == 0))) {
        xcl_bad(n1, concat("unmodeled EVEX opcode map ", mm.to_string(), " 0x", xcl_hex(o)))
    } else {
        let r3 = (al_at(mr0, 1) == 3);
        let m0 = al_at(mr0, 4);
        let l = (if (ll > 0) { 1 } else { 0 });
        let g = (al_at(mr0, 2) | (if ((e0 & 16) == 0) { 16 } else { 0 }));
        let e = if (al_truthy(&(r3)) && (!((f == 9) || (f == 10)))) {
            (al_at(mr0, 3) | (if ((e0 & 64) == 0) { 16 } else { 0 }))
        } else {
            al_at(mr0, 3)
        };
        let mem = if ((!al_truthy(&(r3))) && (al_at(mr0, 1) == 1)) {
            vec_set(m0, 2, al_wrap((al_at(m0, 2) * nm)))
        } else {
            m0
        };
        let isz = (if ((mm == 3) || ((mm == 1) && (o >= 112) && (o <= 115))) { 1 } else { 0 });
        let n = al_wrap((n1 + al_wrap((al_at(mr0, 0) + isz))));
        if (al_wrap((p0 + n)) > end) {
            xcl_bad(0, "truncated")
        } else {
            let ins = xcl_vex_build(n, f, vec![al_at(mr0, 0), al_at(mr0, 1), g, e, mem], o, l, v, 4, ((f == 1) && ((mm == 1) && (o == 239))));
            let im = al_at(ins, 4);
            let ins1 = (if im.is_none() { ins } else { vec_set(ins, 4, xcl_memw(im, nm, al_at(im, 4))) });
            if (((mm == 3) && (o == 37)) || ((mm == 2) && ((o == 180) || (o == 181)))) {
                vec_set(ins1, 3, xav_append_fast(xcl_vk(g, l), al_at(ins1, 3)))
            } else {
                ins1
            }
        }
    }
}

/// Lowercase hexadecimal rendering of a non-negative integer.
pub fn xcl_hex(n: i64) -> String {
    if (n < 16) {
        (&"0123456789abcdef"[n..al_wrap((n + 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    } else {
        concat(xcl_hex((n >> 4)), xcl_hex((n & 15)))
    }
}

/// Bytes of an even-length hex string (whitespace ignored), nil when malformed.
pub fn xcl_unhex(s: String, i: i64, acc: Val) -> Val {
    if (i >= s.len()) {
        bytes_concat(reverse(acc))
    } else if al_truthy(&(xav_is_ws(al_at(s, i)))) {
        xcl_unhex(s, al_wrap((i + 1)), acc)
    } else if ((al_wrap((i + 1)) < s.len()) &&
        al_truthy(&(xav_is_hex_char_p(al_at(s, i)))) &&
        al_truthy(&(xav_is_hex_char_p(al_at(s, al_wrap((i + 1))))))) {
        xcl_unhex(s, al_wrap((i + 2)), cons(
            bytes_byte(al_wrap((al_wrap((16 * xav_hex_val(al_at(s, i)))) + xav_hex_val(al_at(s, al_wrap((i + 1))))))),
            acc
        ))
    } else {
        None
    }
}

/// NUL-terminated string at offset o.
pub fn xcl_cstr(s: String, o: i64) -> String {
    let e = string_find(s, bytes_byte(0), o);
    if (e < 0) {
        ""
    } else {
        (&s[o..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }
}

/// Section header field reader: (vec type flags addr off size link info entsize) of section i.
pub fn xcl_shdr(s: String, shoff: i64, i: i64) -> Val {
    let h = al_wrap((shoff + al_wrap((i * 64))));
    vec![
        bytes_u32_at(s, al_wrap((h + 4))),
        bytes_u64_at(s, al_wrap((h + 8))),
        bytes_u64_at(s, al_wrap((h + 16))),
        bytes_u64_at(s, al_wrap((h + 24))),
        bytes_u64_at(s, al_wrap((h + 32))),
        bytes_u32_at(s, al_wrap((h + 40))),
        bytes_u32_at(s, al_wrap((h + 44))),
        bytes_u64_at(s, al_wrap((h + 56)))
    ]
}

/// Index of the first SYMTAB section at or after i, or -1.
pub fn xcl_find_symtab(s: String, shoff: i64, i: i64, n: i64) -> i64 {
    if (i >= n) {
        -1
    } else if (al_at(xcl_shdr(s, shoff, i), 0) == 2) {
        i
    } else {
        xcl_find_symtab(s, shoff, al_wrap((i + 1)), n)
    }
}

/// Verify that virtual range [va, va + sz) maps uniquely into one executable file-backed PT_LOAD at file offset foff
/// with no other PT_LOAD overlapping any 4 KiB loader page intersecting [va, va + sz).
pub fn xcl_ptload_ok(s: String, phoff: i64, phent: i64, phnum: i64, i: i64, va: i64, sz: i64, foff: i64, hits: i64) -> bool {
    if (i >= phnum) {
        (hits == 1)
    } else {
        let p = al_wrap((phoff + al_wrap((i * phent))));
        let pt = bytes_u32_at(s, p);
        if (!(pt == 1)) {
            xcl_ptload_ok(s, phoff, phent, phnum, al_wrap((i + 1)), va, sz, foff, hits)
        } else {
            let pf = bytes_u32_at(s, al_wrap((p + 4)));
            let po = bytes_u64_at(s, al_wrap((p + 8)));
            let pv = bytes_u64_at(s, al_wrap((p + 16)));
            let pfsz = bytes_u64_at(s, al_wrap((p + 32)));
            let pmsz = bytes_u64_at(s, al_wrap((p + 40)));
            let end = al_wrap((va + sz));
            let pve = al_wrap((pv + pmsz));
            let pfe = al_wrap((po + pfsz));
            let va_pg = (va & -4096);
            let end_pg = (al_wrap((end + 4095)) & -4096);
            let pv_pg = (pv & -4096);
            let pve_pg = (al_wrap((pve + 4095)) & -4096);
            if ((po < 0) ||
                (pv < 0) ||
                (pfsz < 0) ||
                (pmsz < 0) ||
                (pfsz > pmsz) ||
                (pve < pv) ||
                (pfe < po) ||
                (pfe > s.len()) ||
                (va < 0) ||
                (end < va) ||
                (end_pg < va_pg) ||
                (pve_pg < pv_pg)) {
                None
            } else if ((end_pg <= pv_pg) || (va_pg >= pve_pg)) {
                xcl_ptload_ok(s, phoff, phent, phnum, al_wrap((i + 1)), va, sz, foff, hits)
            } else if ((!((pf & 1) == 0)) &&
                (va >= 0) &&
                (end >= va) &&
                (va >= pv) &&
                (end <= al_wrap((pv + pfsz))) &&
                (al_wrap((po + al_wrap((va - pv)))) == foff)) {
                xcl_ptload_ok(s, phoff, phent, phnum, al_wrap((i + 1)), va, sz, foff, al_wrap((hits + 1)))
            } else {
                None
            }
        }
    }
}

/// Collect executable STT_FUNC symbols: map name -> (vec file-offset address size), or 'dup if distinct ranges share a name.
pub fn xcl_syms(s: String, shoff: i64, shnum: i64, so: i64, stro: i64, phoff: i64, phent: i64, phnum: i64, i: i64, n: i64, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        let e = al_wrap((so + al_wrap((i * 24))));
        let shndx = bytes_u16_at(s, al_wrap((e + 6)));
        let val = bytes_u64_at(s, al_wrap((e + 8)));
        let sz = bytes_u64_at(s, al_wrap((e + 16)));
        let ok = (((al_at(s, al_wrap((e + 4))) & 15) == 2) && ((shndx > 0) && (shndx < shnum)));
        let sh = (if al_truthy(&(ok)) { xcl_shdr(s, shoff, shndx) } else { None });
        let foff = (if al_truthy(&(ok)) { al_wrap((al_at(sh, 3) + al_wrap((val - al_at(sh, 2))))) } else { 0 });
        let good = if al_truthy(&(ok)) {
            if (!((al_at(sh, 1) & 4) == 0)) {
                if (sz > 0) {
                    if (val >= al_at(sh, 2)) {
                        if (al_wrap((val + sz)) <= al_wrap((al_at(sh, 2) + al_at(sh, 4)))) {
                            if (al_wrap((foff + sz)) <= s.len()) {
                                (if (phnum == 0) { true } else { xcl_ptload_ok(s, phoff, phent, phnum, 0, val, sz, foff, 0) })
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
        let nm = (if al_truthy(&(ok)) { xcl_cstr(s, al_wrap((stro + bytes_u32_at(s, e)))) } else { "" });
        let rec = (if al_truthy(&(good)) { vec![foff, val, sz, shndx] } else { sym("bad") });
        let prev = (if al_truthy(&(ok)) { acc.get(nm) } else { None });
        let next_v = (if (!al_truthy(&(good))) { sym("bad") } else { (if al_eq(prev, sym("bad")) { sym("bad") } else { (if (prev.is_none() || (prev == rec)) { rec } else { sym("dup") }) }) });
        xcl_syms(s, shoff, shnum, so, stro, phoff, phent, phnum, al_wrap((i + 1)), n, (if (al_truthy(&(ok)) && (nm.len() > 0)) { map_put(acc, nm, next_v) } else { acc }))
    }
}

/// Parse an ELF64 little-endian image: (vec arch syms) or an error string.
pub fn xcl_elf(s: String) -> Val {
    if ((s.len() < 64) ||
        (!((&s[0..4] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == concat(bytes_byte(127), "ELF"))) ||
        (!(al_at(s, 4) == 2)) ||
        (!(al_at(s, 5) == 1))) {
        "not an ELF64 little-endian file"
    } else {
        let etype = bytes_u16_at(s, 16);
        let mach = bytes_u16_at(s, 18);
        let phoff = bytes_u64_at(s, 32);
        let phent = bytes_u16_at(s, 54);
        let phnum = bytes_u16_at(s, 56);
        let shoff = bytes_u64_at(s, 40);
        let shnum = bytes_u16_at(s, 60);
        let arch = (if (mach == 62) { "x86-64" } else { (if (mach == 183) { "aarch64" } else { None }) });
        if arch.is_none() {
            "unsupported ELF machine (expected x86-64 or AArch64)"
        } else if ((!(etype == 1)) &&
            ((phnum == 0) ||
                (phent < 56) ||
                (phoff < 0) ||
                (al_wrap((phnum * phent)) > al_wrap((s.len() - phoff))))) {
            "missing or truncated ELF program headers"
        } else if (shnum == 0) {
            "no section headers and no .symtab (build the binary with -g)"
        } else if (al_wrap((shoff + al_wrap((shnum * 64)))) > s.len()) {
            "truncated section headers"
        } else {
            let si = xcl_find_symtab(s, shoff, 0, shnum);
            if (si < 0) {
                "no .symtab (build the binary with -g)"
            } else {
                let sh = xcl_shdr(s, shoff, si);
                let lk = al_at(sh, 5);
                if ((lk >= shnum) ||
                    (!(al_at(sh, 7) == 24)) ||
                    (!(al_mod(al_at(sh, 4), 24) == 0)) ||
                    (al_wrap((al_at(sh, 3) + al_at(sh, 4))) > s.len())) {
                    "corrupt .symtab"
                } else {
                    vec![
                        arch,
                        xcl_syms(s, shoff, shnum, al_at(sh, 3), al_at(xcl_shdr(s, shoff, lk), 3), phoff, phent, (if (etype == 1) { 0 } else { phnum }), 0, al_wrap(al_div(al_at(sh, 4), 24)), HashMap::new()),
                        xcl_elf_text_relas(s, shoff, shnum, etype)
                    ]
                }
            }
        }
    }
}

/// Print one leaf verdict line (and its errors); returns ok-p.
// !caps: !io
pub fn xcl_report(arch: String, sym_2: String, r: Val, size: i64) -> bool {
    if al_truthy(&(al_at(r, 0))) {
        print(concat("CT-LEAF PASS ", arch, " ", sym_2, ": ", (al_at(r, 2)).to_string(), " insns, ", size.to_string(), " B, ", (al_at(r, 3)).to_string(), " verdict branch(es)"));
    } else {
        print(concat("CT-LEAF FAIL ", arch, " ", sym_2, ": ", (xav_list_len(al_at(r, 1))).to_string(), " violation(s)"));
        xcl_print_all(al_at(r, 1));
    }
    al_at(r, 0)
}

/// Verify every required AArch64 TC/outlined trampoline helper in `hs` against its policy (`pk 7` or `pk 8`,
/// transitively) before trusting its summary. Reuses `asym-all` on non-`ET_REL` ELFs.
// local
fn xcl_check_tc_helpers(s: String, arch: String, syms: Val, relas: Val, et_rel: bool, sym_2: String, hs: Val, acc: Val, emap: Val, smap: Val, asym_all: Val) -> Val {
    if hs.is_none() {
        reverse(acc)
    } else {
        let hnm = head(hs);
        let he = syms.get(hnm);
        let hpol = xcl_policy_with(arch, hnm, emap, smap);
        if (he.is_none() || (!vecp(he)) || hpol.is_none()) {
            xcl_check_tc_helpers(s, arch, syms, relas, et_rel, sym_2, tail(hs), cons(
                concat(sym_2, ": required helper ", hnm, " missing or invalid in ELF (cannot trust summary)"),
                acc
            ), emap, smap, asym_all)
        } else {
            let hsh = (if (he.len() > 3) { al_at(he, 3) } else { -1 });
            let hasym = (if al_truthy(&(et_rel)) { xcl_addr_sym_map_sec(syms, hsh) } else { asym_all });
            let hr = xcl_audit_ex(s, al_at(he, 0), al_at(he, 2), al_at(he, 1), arch, hnm, hpol, hasym, relas, hsh);
            let sub = if (al_truthy(&(al_at(hr, 0))) && (hr.len() > 4) && pairp(al_at(hr, 4))) {
                xcl_check_tc_helpers(s, arch, syms, relas, et_rel, hnm, al_at(hr, 4), None, emap, smap, asym_all)
            } else {
                None
            };
            let acc1 = if al_truthy(&(al_at(hr, 0))) {
                if sub.is_none() {
                    acc
                } else {
                    cons(concat(sym_2, ": nested helper of ", hnm, " failed verification (fail closed)"), acc)
                }
            } else {
                cons(concat(sym_2, ": called helper ", hnm, " failed helper verification (fail closed)"), acc)
            };
            xcl_check_tc_helpers(s, arch, syms, relas, et_rel, sym_2, tail(hs), acc1, emap, smap, asym_all)
        }
    }
}

/// Audit each name of names found in syms; missing names fail when required.
// !caps: !io
pub fn xcl_run_syms(s: String, arch: String, syms: Val, relas: Val, et_rel: bool, names: Val, req: bool, ok: bool, cnt: i64, emap: Val, smap: Val, asym_all: Val) -> (bool, i64) {
    if names.is_none() {
        cons(ok, cnt)
    } else {
        let nm = head(names);
        let e = syms.get(head(names));
        if e.is_none() {
            if al_truthy(&(req)) {
                print(concat("CT-LEAF FAIL ", arch, " ", nm, ": symbol not found"));
                xcl_run_syms(s, arch, syms, relas, et_rel, tail(names), req, None, cnt, emap, smap, asym_all)
            } else {
                xcl_run_syms(s, arch, syms, relas, et_rel, tail(names), req, ok, cnt, emap, smap, asym_all)
            }
        } else if al_eq(e, sym("dup")) {
            print(concat("CT-LEAF FAIL ", arch, " ", nm, ": duplicate executable symbol definitions"));
            xcl_run_syms(s, arch, syms, relas, et_rel, tail(names), req, None, al_wrap((cnt + 1)), emap, smap, asym_all)
        } else if al_eq(e, sym("bad")) {
            print(concat("CT-LEAF FAIL ", arch, " ", nm, ": symbol failed executable PT_LOAD/section validation"));
            xcl_run_syms(s, arch, syms, relas, et_rel, tail(names), req, None, al_wrap((cnt + 1)), emap, smap, asym_all)
        } else {
            let pol = {
                let p = xcl_policy_with(arch, nm, emap, smap);
                if p.is_none() {
                    vec![2, 0]
                } else {
                    p
                }
            };
            let shndx = (if (e.len() > 3) { al_at(e, 3) } else { -1 });
            let asym = (if al_truthy(&(et_rel)) { xcl_addr_sym_map_sec(syms, shndx) } else { asym_all });
            let r0 = xcl_audit_ex(s, al_at(e, 0), al_at(e, 2), al_at(e, 1), arch, nm, pol, asym, relas, shndx);
            let herrs = if ((r0.len() > 4) && pairp(al_at(r0, 4))) {
                xcl_check_tc_helpers(s, arch, syms, relas, et_rel, nm, al_at(r0, 4), None, emap, smap, asym_all)
            } else {
                None
            };
            let r = if herrs.is_none() {
                r0
            } else {
                vec![None, xav_append_fast(al_at(r0, 1), herrs), al_at(r0, 2), al_at(r0, 3)]
            };
            xcl_run_syms(s, arch, syms, relas, et_rel, tail(names), req, (if al_truthy(&(xcl_report(arch, nm, r, al_at(e, 2)))) { ok } else { None }), al_wrap((cnt + 1)), emap, smap, asym_all)
        }
    }
}

/// --ct-leaf <elf>: audit every known leaf present (and every --leaf name, which must be present). True on success.
// !caps: (!io !fs-ro !try)
pub fn xcl_run_elf(path: String, want: Val) -> bool {
    let rf = xa_try(
        (|| -> String {
            read_file(path)
        })
    );
    if (!(vecp(rf) && al_eq(al_at(rf, 0), sym("ok")))) {
        print(concat("CT-LEAF FAIL ", path, ": read error: ", (if vecp(rf) { al_at(rf, 1) } else { rf }).to_string()));
        None
    } else {
        let s = al_at(rf, 1);
        let pe = xcl_elf(s);
        if stringp(pe) {
            print(concat("CT-LEAF FAIL ", path, ": ", pe));
            None
        } else {
            let arch = al_at(pe, 0);
            let syms = al_at(pe, 1);
            let relas = al_at(pe, 2);
            let et_rel = (vecp(relas) && (al_at(relas, 0) == 1));
            let emap = xcl_x64_ecc_map();
            let smap = xcl_shim_ops_map();
            let asym_all = (if al_truthy(&(et_rel)) { None } else { xcl_addr_sym_map_sec(syms, -1) });
            let r = if want.is_none() {
                xcl_run_syms(s, arch, syms, relas, et_rel, xcl_known_leaves(arch), None, true, 0, emap, smap, asym_all)
            } else {
                xcl_run_syms(s, arch, syms, relas, et_rel, want, true, true, 0, emap, smap, asym_all)
            };
            print(concat("CT-LEAF SUMMARY ", arch, " ", path, ": ", tail(r).to_string(), " leaves audited, ", (if al_truthy(&(head(r))) { "all pass" } else { "FAIL" })));
            (if al_truthy(&(head(r))) { (tail(r) > 0) } else { None })
        }
    }
}

/// --ct-leaf-hex <hex>: audit a raw instruction stream for arch under the policy of leaf name nm (default: pointer
/// arguments, no verdict branches). True on success.
// !caps: !io
pub fn xcl_run_hex(hex: String, arch: String, nm: Val) -> bool {
    let code = xcl_unhex(hex, 0, None);
    if (code.is_none() || (code.len() == 0)) {
        print("CT-LEAF FAIL hex: malformed or empty hex stream");
        None
    } else {
        let name = (if nm.is_none() { "hex" } else { nm });
        let pol = {
            let p = (if nm.is_none() { None } else { xcl_policy(arch, nm) });
            if p.is_none() {
                vec![2, 0]
            } else {
                p
            }
        };
        xcl_report(arch, name, xcl_audit(code, 0, code.len(), 4194304, arch, name, pol), code.len())
    }
}

