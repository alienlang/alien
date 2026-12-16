// [Alien pure view (rust) | 279 fns, 0 structs | 0 effectful]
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
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// 2^63, 2^64 and the signed/unsigned word bounds.
pub fn xa_be_leaf_iv_p63() -> Val {
    9223372036854775808i128
}

pub fn xa_be_leaf_iv_p64() -> Val {
    18446744073709551616i128
}

pub fn xa_be_leaf_iv_smin() -> Val {
    -9223372036854775808
}

pub fn xa_be_leaf_iv_smax() -> Val {
    9223372036854775807
}

pub fn xa_be_leaf_iv_umax() -> Val {
    18446744073709551615i128
}

/// Exact integer minimum / maximum.
pub fn xa_be_leaf_iv_min(a: Val, b: Val) -> Val {
    if (a < b) {
        a
    } else {
        b
    }
}

pub fn xa_be_leaf_iv_max(a: Val, b: Val) -> Val {
    if (a < b) {
        b
    } else {
        a
    }
}

/// Exact 2^k for 0 <= k.
pub fn xa_be_leaf_iv_pow2(k: Val) -> Val {
    xa_be_leaf_iv_pow2_acc(k, 1)
}

pub fn xa_be_leaf_iv_pow2_acc(k: Val, acc: Val) -> Val {
    if (k <= 0) {
        acc
    } else {
        xa_be_leaf_iv_pow2_acc(al_wrap((k - 1)), (2 * acc))
    }
}

/// Floor division of exact integer x by positive d (exact for negative x too).
pub fn xa_be_leaf_iv_fdiv(x: Val, d: Val) -> Val {
    al_div((x - al_mod(x, d)), d)
}

/// Round x up / down to a multiple of 8.
pub fn xa_be_leaf_iv_ceil8(x: Val) -> Val {
    let r = al_mod(x, 8);
    if (r == 0) {
        x
    } else {
        (x + (8 - r))
    }
}

pub fn xa_be_leaf_iv_floor8(x: Val) -> Val {
    (x - al_mod(x, 8))
}

/// Smallest 2^k - 1 >= max(a, b) for non-negative a, b (`bit_ceil_mask`).
pub fn xa_be_leaf_iv_bcm(a: Val, b: Val) -> Val {
    xa_air_opt_kb_cover_loop(xa_be_leaf_iv_max(a, b), 0)
}

/// Put every `key value` pair of the flat list kvs into map m.
pub fn xa_be_leaf_iv_puts(m: Val, kvs: Val) -> Val {
    if (kvs.is_none() || tail(kvs).is_none()) {
        m
    } else {
        xa_be_leaf_iv_puts(map_put(m, head(kvs), nth(1, kvs)), tail(tail(kvs)))
    }
}

/// Field accessors.
pub fn xa_be_leaf_iv_lo(v: Val) -> Val {
    v[0]
}

pub fn xa_be_leaf_iv_hi(v: Val) -> Val {
    v[1]
}

pub fn xa_be_leaf_iv_ulo(v: Val) -> Val {
    v[2]
}

pub fn xa_be_leaf_iv_uhi(v: Val) -> Val {
    v[3]
}

pub fn xa_be_leaf_iv_z(v: Val) -> Val {
    v[4]
}

/// The top word `(top_s, top_u, Z = false)`.
pub fn xa_be_leaf_iv_top() -> Val {
    vec![xa_be_leaf_iv_smin(), xa_be_leaf_iv_smax(), 0, xa_be_leaf_iv_umax(), None]
}

/// One bridging + Z-rounding pass: `lo >= 0 -> U := U intersect S`, `uhi <= 2^63 - 1 -> S := S intersect U` (the ONLY
/// cross-view inference), and `Z` rounds both views inward to multiples of 8.
pub fn xa_be_leaf_iv_bridge(lo: Val, hi: Val, ulo: Val, uhi: Val, z: Val) -> Val {
    let p0 = (lo >= 0);
    let u1lo = (if al_truthy(&(p0)) { (if (ulo < lo) { lo } else { ulo }) } else { ulo });
    let u1hi = (if al_truthy(&(p0)) { (if (uhi < hi) { uhi } else { hi }) } else { uhi });
    let smax = xa_be_leaf_iv_smax();
    let p1 = (u1hi <= smax);
    let s1lo = (if al_truthy(&(p1)) { (if (lo < u1lo) { u1lo } else { lo }) } else { lo });
    let s1hi = (if al_truthy(&(p1)) { (if (hi < u1hi) { hi } else { u1hi }) } else { hi });
    if al_truthy(&(z)) {
        vec![
            xa_be_leaf_iv_ceil8(s1lo),
            xa_be_leaf_iv_floor8(s1hi),
            xa_be_leaf_iv_ceil8(u1lo),
            xa_be_leaf_iv_floor8(u1hi)
        ]
    } else {
        vec![s1lo, s1hi, u1lo, u1hi]
    }
}

/// Zero-cons helper for `xa-be-leaf-iv-norm`: runs 1 or 2 bridging+Z passes (skipping pass 2 when pass 1 is a fixed point).
// local
fn xa_be_leaf_iv_norm_step(lo: Val, hi: Val, ulo: Val, uhi: Val, z: Val, smax: Val, pass2: Val) -> Val {
    let p0 = (lo >= 0);
    let u1lo = (if al_truthy(&(p0)) { (if (ulo < lo) { lo } else { ulo }) } else { ulo });
    let u1hi = (if al_truthy(&(p0)) { (if (uhi < hi) { uhi } else { hi }) } else { uhi });
    let p1 = (u1hi <= smax);
    let s1lo = (if al_truthy(&(p1)) { (if (lo < u1lo) { u1lo } else { lo }) } else { lo });
    let s1hi = (if al_truthy(&(p1)) { (if (hi < u1hi) { hi } else { u1hi }) } else { hi });
    let r0 = (if al_truthy(&(z)) { xa_be_leaf_iv_ceil8(s1lo) } else { s1lo });
    let r1 = (if al_truthy(&(z)) { xa_be_leaf_iv_floor8(s1hi) } else { s1hi });
    let r2 = (if al_truthy(&(z)) { xa_be_leaf_iv_ceil8(u1lo) } else { u1lo });
    let r3 = (if al_truthy(&(z)) { xa_be_leaf_iv_floor8(u1hi) } else { u1hi });
    if (al_truthy(&(pass2)) || ((r0 == lo) && (r1 == hi) && (r2 == ulo) && (r3 == uhi))) {
        if ((r0 > r1) || (r2 > r3)) {
            sym("bot")
        } else {
            vec![r0, r1, r2, r3, (if al_truthy(&(z)) { true } else { None })]
        }
    } else {
        xa_be_leaf_iv_norm_step(r0, r1, r2, r3, z, smax, true)
    }
}

/// Normalize raw bounds into an AV: clamp to the word ranges, bridge twice, and return 'bot when any view is empty
/// (an inverted interval is never stored).
pub fn xa_be_leaf_iv_norm(lo: Val, hi: Val, ulo: Val, uhi: Val, z: Val) -> Val {
    let smin = xa_be_leaf_iv_smin();
    let smax = xa_be_leaf_iv_smax();
    let umax = xa_be_leaf_iv_umax();
    xa_be_leaf_iv_norm_step((if (lo < smin) { smin } else { lo }), (if (hi < smax) { hi } else { smax }), (if (ulo < 0) { 0 } else { ulo }), (if (uhi < umax) { uhi } else { umax }), z, smax, None)
}

/// An AV from a signed interval only (top unsigned view), or top_s when `ok` is false or the bounds leave the word.
pub fn xa_be_leaf_iv_sv(ok: Val, lo: Val, hi: Val, z: Val) -> Val {
    let smin = xa_be_leaf_iv_smin();
    let smax = xa_be_leaf_iv_smax();
    let umax = xa_be_leaf_iv_umax();
    if (al_truthy(&(ok)) && (lo >= smin) && (hi <= smax) && (lo <= hi)) {
        xa_be_leaf_iv_norm_step(lo, hi, 0, umax, z, smax, None)
    } else {
        xa_be_leaf_iv_norm_step(smin, smax, 0, umax, z, smax, None)
    }
}

/// Combine an S result `sv` and a U result `(uok ulo uhi)` into one AV (each view keeps its own proof).
pub fn xa_be_leaf_iv_su(sv: Val, uok: Val, ulo: Val, uhi: Val, z: Val) -> Val {
    if al_eq(sv, sym("bot")) {
        sym("bot")
    } else {
        let umax = xa_be_leaf_iv_umax();
        let u_ok = (if al_truthy(&(uok)) { ((ulo >= 0) && ((uhi <= umax) && (ulo <= uhi))) } else { None });
        xa_be_leaf_iv_norm(sv[0], sv[1], (if al_truthy(&(u_ok)) { ulo } else { 0 }), (if al_truthy(&(u_ok)) { uhi } else { umax }), z)
    }
}

/// Hull (non-loop block-parameter join); 'bot is the identity.
pub fn xa_be_leaf_iv_join(a: Val, b: Val) -> Val {
    if al_eq(a, b) {
        a
    } else if al_eq(a, sym("bot")) {
        b
    } else if al_eq(b, sym("bot")) {
        a
    } else {
        let al = a[0];
        let bl = b[0];
        let ah = a[1];
        let bh = b[1];
        let aul = a[2];
        let bul = b[2];
        let auh = a[3];
        let buh = b[3];
        xa_be_leaf_iv_norm((if (al < bl) { al } else { bl }), (if (ah < bh) { bh } else { ah }), (if (aul < bul) { aul } else { bul }), (if (auh < buh) { buh } else { auh }), (if al_truthy(&(a[4])) { b[4] } else { None }))
    }
}

/// Intersection (refinement); 'bot when empty.
pub fn xa_be_leaf_iv_meet(a: Val, b: Val) -> Val {
    if (al_eq(a, sym("bot")) || al_eq(b, sym("bot"))) {
        sym("bot")
    } else if a.is_none() {
        b
    } else if b.is_none() {
        a
    } else if al_eq(a, b) {
        a
    } else {
        let al = a[0];
        let bl = b[0];
        let ah = a[1];
        let bh = b[1];
        let aul = a[2];
        let bul = b[2];
        let auh = a[3];
        let buh = b[3];
        xa_be_leaf_iv_norm((if (al < bl) { bl } else { al }), (if (ah < bh) { ah } else { bh }), (if (aul < bul) { bul } else { aul }), (if (auh < buh) { auh } else { buh }), al_or(a[4], || b[4]))
    }
}

/// Containment `a subset-of b` (every concretization of a is one of b).
pub fn xa_be_leaf_iv_leq(a: Val, b: Val) -> Val {
    if al_eq(a, b) {
        true
    } else if al_eq(a, sym("bot")) {
        true
    } else if al_eq(b, sym("bot")) {
        None
    } else {
        if (a[0] >= b[0]) {
            if (a[1] <= b[1]) {
                if (a[2] >= b[2]) {
                    (if (a[3] <= b[3]) { (if (!al_truthy(&(b[4]))) { true } else { a[4] }) } else { None })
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

/// Exact equality of two AVs.
pub fn xa_be_leaf_iv_eqv(a: Val, b: Val) -> Val {
    if al_eq(a, b) {
        true
    } else if (al_eq(a, sym("bot")) || al_eq(b, sym("bot"))) {
        None
    } else {
        (
            (a[0] == b[0]) &&
            (
                (a[1] == b[1]) &&
                (
                    (a[2] == b[2]) &&
                    (
                        (a[3] == b[3]) &&
                        al_eq((if al_truthy(&(a[4])) { true } else { None }), (if al_truthy(&(b[4])) { true } else { None }))
                    )
                )
            )
        )
    }
}

/// Raw `i64` immediate k normalized to its 64-bit machine word FIRST (Sol R4-1): `u = k mod 2^64`,
/// `s = u - 2^64` if `u >= 2^63`; returns `(s . u)`.
pub fn xa_be_leaf_iv_word(k: Val) -> Val {
    let u = al_mod(k, xa_be_leaf_iv_p64());
    cons((if (u >= xa_be_leaf_iv_p63()) { (u - xa_be_leaf_iv_p64()) } else { u }), u)
}

/// The singleton AV of raw immediate k: `S = [s, s]`, `U = [u, u]`, `Z = ((u & 7) == 0)`.
pub fn xa_be_leaf_iv_const(k: Val) -> Val {
    let w = xa_be_leaf_iv_word(k);
    vec![head(w), head(w), tail(w), tail(w), (al_mod(tail(w), 8) == 0)]
}

/// Signed 61-bit fixnum range check of a raw `h.const` integer (NO wrapping: an out-of-range n is a BigInt).
pub fn xa_be_leaf_iv_fix_p(n: Val) -> Val {
    (numberp(n) && ((n >= -1152921504606846976) && (n <= 1152921504606846975)))
}

/// Representation-tag seed of a packed parameter word (Section 3.3 Seeds), or nil for a tag with no word seed.
pub fn xa_be_leaf_iv_seed(tag: Val) -> Val {
    if (tag == "tagged-56-ptr") {
        xa_be_leaf_iv_norm(0, (xa_be_leaf_iv_pow2(59) - 8), 0, xa_be_leaf_iv_umax(), true)
    } else if (tag == "tagged-61-signed") {
        xa_be_leaf_iv_norm(xa_be_leaf_iv_smin(), (xa_be_leaf_iv_p63() - 8), 0, xa_be_leaf_iv_umax(), true)
    } else if (tag == "tagged-60-unsigned") {
        xa_be_leaf_iv_norm(0, (xa_be_leaf_iv_p63() - 8), 0, xa_be_leaf_iv_umax(), true)
    } else if (tag == "raw-i32") {
        xa_be_leaf_iv_norm((0 - xa_be_leaf_iv_pow2(34)), (xa_be_leaf_iv_pow2(34) - 8), 0, xa_be_leaf_iv_umax(), true)
    } else if (tag == "raw-u32") {
        xa_be_leaf_iv_norm(0, (xa_be_leaf_iv_pow2(35) - 8), 0, xa_be_leaf_iv_umax(), true)
    } else if (tag == "raw-u64-mod") {
        xa_be_leaf_iv_top()
    } else if (tag == "raw-ptr56") {
        xa_be_leaf_iv_norm(0, (xa_be_leaf_iv_pow2(56) - 1), 0, (xa_be_leaf_iv_pow2(56) - 1), None)
    } else if (tag == "raw-bool") {
        xa_be_leaf_iv_norm(0, 1, 0, 1, None)
    } else {
        None
    }
}

/// Normalized immediate shift count `u` when operand o is `(imm-i k)` with `0 <= u <= 63`, else nil (Sol R3-1).
pub fn xa_be_leaf_iv_shcnt(o: Val) -> Val {
    if (pairp(o) && al_eq(head(o), sym("imm-i")) && numberp(nth(1, o))) {
        let u = tail(xa_be_leaf_iv_word(nth(1, o)));
        if (u <= 63) {
            u
        } else {
            None
        }
    } else {
        None
    }
}

/// Normalized `(s . u)` word of operand o when it is an `(imm-i k)` immediate, else nil.
pub fn xa_be_leaf_iv_immw(o: Val) -> Val {
    if (pairp(o) && al_eq(head(o), sym("imm-i")) && numberp(nth(1, o))) {
        xa_be_leaf_iv_word(nth(1, o))
    } else {
        None
    }
}

/// Bit width of a raw integer AIR type string (b1 counts as 1), or nil.
pub fn xa_be_leaf_iv_width(ty: Val) -> Val {
    if (ty == "i8") {
        8
    } else if (ty == "i16") {
        16
    } else if (ty == "i32") {
        32
    } else if (ty == "i64") {
        64
    } else if (ty == "b1") {
        1
    } else {
        None
    }
}

/// `l.add` / `l.sub` exact S and U views with Z when both operands have Z.
pub fn xa_be_leaf_iv_addsub(sub_p: Val, a: Val, b: Val) -> Val {
    let lo = if al_truthy(&(sub_p)) {
        (xa_be_leaf_iv_lo(a) - xa_be_leaf_iv_hi(b))
    } else {
        (xa_be_leaf_iv_lo(a) + xa_be_leaf_iv_lo(b))
    };
    let hi = if al_truthy(&(sub_p)) {
        (xa_be_leaf_iv_hi(a) - xa_be_leaf_iv_lo(b))
    } else {
        (xa_be_leaf_iv_hi(a) + xa_be_leaf_iv_hi(b))
    };
    let z = (if al_truthy(&(xa_be_leaf_iv_z(a))) { xa_be_leaf_iv_z(b) } else { None });
    let sv = xa_be_leaf_iv_sv(true, lo, hi, z);
    if al_truthy(&(sub_p)) {
        xa_be_leaf_iv_su(sv, (xa_be_leaf_iv_ulo(a) >= xa_be_leaf_iv_uhi(b)), (xa_be_leaf_iv_ulo(a) - xa_be_leaf_iv_uhi(b)), (xa_be_leaf_iv_uhi(a) - xa_be_leaf_iv_ulo(b)), z)
    } else {
        xa_be_leaf_iv_su(sv, true, (xa_be_leaf_iv_ulo(a) + xa_be_leaf_iv_ulo(b)), (xa_be_leaf_iv_uhi(a) + xa_be_leaf_iv_uhi(b)), z)
    }
}

/// Singleton normalized `(s . u)` word of AV v when either view is a singleton, else nil.
pub fn xa_be_leaf_iv_singw(v: Val) -> Val {
    if v.is_none() {
        None
    } else if (xa_be_leaf_iv_lo(v) == xa_be_leaf_iv_hi(v)) {
        xa_be_leaf_iv_word(xa_be_leaf_iv_lo(v))
    } else if (xa_be_leaf_iv_ulo(v) == xa_be_leaf_iv_uhi(v)) {
        xa_be_leaf_iv_word(xa_be_leaf_iv_ulo(v))
    } else {
        None
    }
}

/// `l.mul` (d): constant/singleton factor (either operand order) or general 4-corner exact interval multiply; Z when either.
pub fn xa_be_leaf_iv_mul(a: Val, b: Val, oa: Val, ob: Val) -> Val {
    let wb = {
        let iw = xa_be_leaf_iv_immw(ob);
        if al_truthy(&(iw)) {
            iw
        } else {
            xa_be_leaf_iv_singw(b)
        }
    };
    let wa = {
        let iw = xa_be_leaf_iv_immw(oa);
        if al_truthy(&(iw)) {
            iw
        } else {
            xa_be_leaf_iv_singw(a)
        }
    };
    let x = (if wb.is_none() { b } else { a });
    let w = (if wb.is_none() { wa } else { wb });
    let z = al_or(xa_be_leaf_iv_z(a), || xa_be_leaf_iv_z(b));
    if w.is_none() {
        let la = xa_be_leaf_iv_lo(a);
        let ha = xa_be_leaf_iv_hi(a);
        let lb = xa_be_leaf_iv_lo(b);
        let hb = xa_be_leaf_iv_hi(b);
        let p1 = (la * lb);
        let p2 = (la * hb);
        let p3 = (ha * lb);
        let p4 = (ha * hb);
        let sv = xa_be_leaf_iv_sv(true, xa_be_leaf_iv_min(xa_be_leaf_iv_min(p1, p2), xa_be_leaf_iv_min(p3, p4)), xa_be_leaf_iv_max(xa_be_leaf_iv_max(p1, p2), xa_be_leaf_iv_max(p3, p4)), z);
        xa_be_leaf_iv_su(sv, true, (xa_be_leaf_iv_ulo(a) * xa_be_leaf_iv_ulo(b)), (xa_be_leaf_iv_uhi(a) * xa_be_leaf_iv_uhi(b)), z)
    } else {
        let c = head(w);
        let p1 = (xa_be_leaf_iv_lo(x) * c);
        let p2 = (xa_be_leaf_iv_hi(x) * c);
        let sv = xa_be_leaf_iv_sv(true, xa_be_leaf_iv_min(p1, p2), xa_be_leaf_iv_max(p1, p2), z);
        xa_be_leaf_iv_su(sv, (c >= 0), (xa_be_leaf_iv_ulo(x) * c), (xa_be_leaf_iv_uhi(x) * c), z)
    }
}

/// `l.and` with a constant/singleton mask (either order) or general intervals; Z(x) with mask in [0, 7] is 0.
/// Exact 64-bit unsigned bitwise AND of non-negative integers `u1`, `u2` (Stage-0 BigInt-safe, zero 61-bit fixnum truncation).
pub fn xa_be_leaf_iv_uand(u1: Val, u2: Val) -> Val {
    xa_be_leaf_iv_uand_acc(u1, u2, 1, 0)
}

pub fn xa_be_leaf_iv_uand_acc(u1: Val, u2: Val, bit: Val, acc: Val) -> Val {
    if ((u1 == 0) || (u2 == 0)) {
        acc
    } else {
        xa_be_leaf_iv_uand_acc(al_div(u1, 2), al_div(u2, 2), (bit * 2), (if ((al_mod(u1, 2) == 1) && (al_mod(u2, 2) == 1)) { (acc + bit) } else { acc }))
    }
}

pub fn xa_be_leaf_iv_and(a: Val, b: Val, oa: Val, ob: Val) -> Val {
    let wb = {
        let iw = xa_be_leaf_iv_immw(ob);
        if al_truthy(&(iw)) {
            iw
        } else {
            xa_be_leaf_iv_singw(b)
        }
    };
    let wa = {
        let iw = xa_be_leaf_iv_immw(oa);
        if al_truthy(&(iw)) {
            iw
        } else {
            xa_be_leaf_iv_singw(a)
        }
    };
    let x = (if wb.is_none() { b } else { a });
    let w = (if wb.is_none() { wa } else { wb });
    if (al_truthy(&(wa)) && al_truthy(&(wb))) {
        xa_be_leaf_iv_const(head(xa_be_leaf_iv_word(xa_be_leaf_iv_uand(tail(wa), tail(wb)))))
    } else if w.is_none() {
        let z = al_or(xa_be_leaf_iv_z(a), || xa_be_leaf_iv_z(b));
        let nn = ((xa_be_leaf_iv_lo(a) >= 0) && (xa_be_leaf_iv_lo(b) >= 0));
        let sv = xa_be_leaf_iv_sv(nn, 0, xa_be_leaf_iv_min(xa_be_leaf_iv_hi(a), xa_be_leaf_iv_hi(b)), z);
        xa_be_leaf_iv_su(sv, true, 0, xa_be_leaf_iv_min(xa_be_leaf_iv_uhi(a), xa_be_leaf_iv_uhi(b)), z)
    } else {
        let ms = head(w);
        let mu = tail(w);
        let z = al_or(xa_be_leaf_iv_z(x), || (al_mod(mu, 8) == 0));
        if (al_truthy(&(xa_be_leaf_iv_z(x))) && (ms >= 0) && (ms <= 7)) {
            xa_be_leaf_iv_const(0)
        } else {
            xa_be_leaf_iv_su(xa_be_leaf_iv_sv((ms >= 0), 0, (if (xa_be_leaf_iv_lo(x) >= 0) { xa_be_leaf_iv_min(xa_be_leaf_iv_hi(x), ms) } else { ms }), z), true, 0, xa_be_leaf_iv_min(xa_be_leaf_iv_uhi(x), mu), z)
        }
    }
}

/// `l.or` / `l.xor` of non-negative signed intervals; `l.or` also has an unsigned rule. Z when both.
pub fn xa_be_leaf_iv_orxor(xor_p: Val, a: Val, b: Val) -> Val {
    let z = (if al_truthy(&(xa_be_leaf_iv_z(a))) { xa_be_leaf_iv_z(b) } else { None });
    let nn = ((xa_be_leaf_iv_lo(a) >= 0) && (xa_be_leaf_iv_lo(b) >= 0));
    let sv = if al_truthy(&(nn)) {
        xa_be_leaf_iv_sv(true, if al_truthy(&(xor_p)) {
            0
        } else {
            xa_be_leaf_iv_max(xa_be_leaf_iv_lo(a), xa_be_leaf_iv_lo(b))
        }, xa_be_leaf_iv_bcm(xa_be_leaf_iv_hi(a), xa_be_leaf_iv_hi(b)), z)
    } else {
        xa_be_leaf_iv_sv(None, 0, 0, z)
    };
    xa_be_leaf_iv_su(sv, (!al_truthy(&(xor_p))), xa_be_leaf_iv_max(xa_be_leaf_iv_ulo(a), xa_be_leaf_iv_ulo(b)), xa_be_leaf_iv_bcm(xa_be_leaf_iv_uhi(a), xa_be_leaf_iv_uhi(b)), z)
}

/// `l.shl` / `l.shr` / `l.sar` by a normalized immediate count `0 <= k <= 63` or a variable count whose proven unsigned
/// interval lies inside `[0, 63]` (no mod-64 wrap); any out-of-range immediate count is top with NO Z (Sol R3-1).
pub fn xa_be_leaf_iv_shift(op: Val, a: Val, ob: Val) -> Val {
    xa_be_leaf_iv_shift2(op, a, None, ob)
}

pub fn xa_be_leaf_iv_shift2(op: Val, a: Val, b: Val, ob: Val) -> Val {
    let imm_p = (pairp(ob) && al_eq(head(ob), sym("imm-i")));
    let k = (if al_truthy(&(imm_p)) { xa_be_leaf_iv_shcnt(ob) } else { None });
    let var_ok = (
        (!al_truthy(&(imm_p))) &&
        (pairp(ob) && (al_eq(head(ob), sym("var")) && ((!b.is_none()) && (xa_be_leaf_iv_uhi(b) <= 63))))
    );
    if (!k.is_none()) {
        xa_be_leaf_iv_shift_rng(op, a, k, k)
    } else if al_truthy(&(var_ok)) {
        xa_be_leaf_iv_shift_rng(op, a, xa_be_leaf_iv_ulo(b), xa_be_leaf_iv_uhi(b))
    } else if ((op == "l.shl") &&
        pairp(ob) &&
        al_eq(head(ob), sym("var")) &&
        al_truthy(&(xa_be_leaf_iv_z(a)))) {
        xa_be_leaf_iv_norm(xa_be_leaf_iv_smin(), xa_be_leaf_iv_smax(), 0, xa_be_leaf_iv_umax(), true)
    } else {
        xa_be_leaf_iv_top()
    }
}

/// Exact `l.shl` / `l.shr` / `l.sar` over proven shift-count range `0 <= klo <= khi <= 63`.
pub fn xa_be_leaf_iv_shift_rng(op: Val, a: Val, klo: Val, khi: Val) -> Val {
    let plo = xa_be_leaf_iv_pow2(klo);
    let phi = xa_be_leaf_iv_pow2(khi);
    if (op == "l.shl") {
        let z = (if (klo >= 3) { true } else { xa_be_leaf_iv_z(a) });
        let alo = xa_be_leaf_iv_lo(a);
        let ahi = xa_be_leaf_iv_hi(a);
        let slo = (if (alo >= 0) { (alo * plo) } else { (alo * phi) });
        let shi = (if (ahi <= 0) { (ahi * plo) } else { (ahi * phi) });
        xa_be_leaf_iv_su(xa_be_leaf_iv_sv(true, slo, shi, z), true, (xa_be_leaf_iv_ulo(a) * plo), (xa_be_leaf_iv_uhi(a) * phi), z)
    } else if (op == "l.shr") {
        xa_be_leaf_iv_su(xa_be_leaf_iv_sv((xa_be_leaf_iv_lo(a) >= 0), xa_be_leaf_iv_fdiv(xa_be_leaf_iv_lo(a), phi), xa_be_leaf_iv_fdiv(xa_be_leaf_iv_hi(a), plo), None), true, xa_be_leaf_iv_fdiv(xa_be_leaf_iv_ulo(a), phi), xa_be_leaf_iv_fdiv(xa_be_leaf_iv_uhi(a), plo), None)
    } else {
        xa_be_leaf_iv_sv(true, xa_be_leaf_iv_min(xa_be_leaf_iv_fdiv(xa_be_leaf_iv_lo(a), plo), xa_be_leaf_iv_fdiv(xa_be_leaf_iv_lo(a), phi)), xa_be_leaf_iv_max(xa_be_leaf_iv_fdiv(xa_be_leaf_iv_hi(a), plo), xa_be_leaf_iv_fdiv(xa_be_leaf_iv_hi(a), phi)), None)
    }
}

/// Exact unbounded range of an overflow-checked op (c): `(lo . hi)`.
pub fn xa_be_leaf_iv_ovf_range(op: Val, a: Val, b: Val) -> Val {
    if (op == "l.add.ovf") {
        cons((xa_be_leaf_iv_lo(a) + xa_be_leaf_iv_lo(b)), (xa_be_leaf_iv_hi(a) + xa_be_leaf_iv_hi(b)))
    } else if (op == "l.sub.ovf") {
        cons((xa_be_leaf_iv_lo(a) - xa_be_leaf_iv_hi(b)), (xa_be_leaf_iv_hi(a) - xa_be_leaf_iv_lo(b)))
    } else {
        let p1 = (xa_be_leaf_iv_lo(a) * xa_be_leaf_iv_lo(b));
        let p2 = (xa_be_leaf_iv_lo(a) * xa_be_leaf_iv_hi(b));
        let p3 = (xa_be_leaf_iv_hi(a) * xa_be_leaf_iv_lo(b));
        let p4 = (xa_be_leaf_iv_hi(a) * xa_be_leaf_iv_hi(b));
        cons(
            xa_be_leaf_iv_min(xa_be_leaf_iv_min(p1, p2), xa_be_leaf_iv_min(p3, p4)),
            xa_be_leaf_iv_max(xa_be_leaf_iv_max(p1, p2), xa_be_leaf_iv_max(p3, p4))
        )
    }
}

/// True when the exact overflow-op range lies inside the signed word, so its flag is the constant false.
pub fn xa_be_leaf_iv_ovf_fits_p(op: Val, a: Val, b: Val) -> Val {
    let r = xa_be_leaf_iv_ovf_range(op, a, b);
    ((head(r) >= xa_be_leaf_iv_smin()) && (tail(r) <= xa_be_leaf_iv_smax()))
}

/// Result `r` of an overflow-checked op: the exact range when it fits, else top_s; Z per (e).
pub fn xa_be_leaf_iv_ovf_val(op: Val, a: Val, b: Val) -> Val {
    let r = xa_be_leaf_iv_ovf_range(op, a, b);
    let z = if (op == "l.mul.ovf") {
        al_or(xa_be_leaf_iv_z(a), || xa_be_leaf_iv_z(b))
    } else {
        (if al_truthy(&(xa_be_leaf_iv_z(a))) { xa_be_leaf_iv_z(b) } else { None })
    };
    xa_be_leaf_iv_sv(xa_be_leaf_iv_ovf_fits_p(op, a, b), head(r), tail(r), z)
}

/// Transfer of one `i64`-destination ALU op over operand AVs `a`, `b` (operands `oa`, `ob`, source type `sty` of the
/// first operand for `l.zext`/`l.sext`). Every op without an exact rule is top (Z false).
pub fn xa_be_leaf_iv_xfer(op: Val, a: Val, b: Val, oa: Val, ob: Val, sty: Val) -> Val {
    if (op == "l.add") {
        xa_be_leaf_iv_addsub(None, a, b)
    } else if (op == "l.sub") {
        xa_be_leaf_iv_addsub(true, a, b)
    } else if (op == "l.mul") {
        xa_be_leaf_iv_mul(a, b, oa, ob)
    } else if (op == "l.neg") {
        xa_be_leaf_iv_sv((xa_be_leaf_iv_lo(a) > xa_be_leaf_iv_smin()), (0 - xa_be_leaf_iv_hi(a)), (0 - xa_be_leaf_iv_lo(a)), xa_be_leaf_iv_z(a))
    } else if (op == "l.not") {
        xa_be_leaf_iv_norm((-1 - xa_be_leaf_iv_hi(a)), (-1 - xa_be_leaf_iv_lo(a)), (xa_be_leaf_iv_umax() - xa_be_leaf_iv_uhi(a)), (xa_be_leaf_iv_umax() - xa_be_leaf_iv_ulo(a)), None)
    } else if (op == "l.and") {
        xa_be_leaf_iv_and(a, b, oa, ob)
    } else if (op == "l.or") {
        xa_be_leaf_iv_orxor(None, a, b)
    } else if (op == "l.xor") {
        xa_be_leaf_iv_orxor(true, a, b)
    } else if ((op == "l.shl") || (op == "l.shr") || (op == "l.sar")) {
        xa_be_leaf_iv_shift2(op, a, b, ob)
    } else if (op == "l.urem") {
        if (al_truthy(&(b)) && (xa_be_leaf_iv_ulo(b) >= 1)) {
            xa_be_leaf_iv_norm(xa_be_leaf_iv_smin(), xa_be_leaf_iv_smax(), 0, xa_be_leaf_iv_min(xa_be_leaf_iv_uhi(a), (xa_be_leaf_iv_uhi(b) - 1)), None)
        } else {
            xa_be_leaf_iv_top()
        }
    } else if (op == "l.udiv") {
        if (al_truthy(&(b)) && (xa_be_leaf_iv_ulo(b) >= 1)) {
            xa_be_leaf_iv_norm(xa_be_leaf_iv_smin(), xa_be_leaf_iv_smax(), xa_be_leaf_iv_fdiv(xa_be_leaf_iv_ulo(a), xa_be_leaf_iv_uhi(b)), xa_be_leaf_iv_fdiv(xa_be_leaf_iv_uhi(a), xa_be_leaf_iv_ulo(b)), None)
        } else {
            xa_be_leaf_iv_top()
        }
    } else if (op == "l.srem") {
        if (al_truthy(&(b)) && (xa_be_leaf_iv_lo(b) >= 1)) {
            xa_be_leaf_iv_sv(true, if (xa_be_leaf_iv_lo(a) >= 0) {
                0
            } else {
                xa_be_leaf_iv_max(xa_be_leaf_iv_lo(a), (1 - xa_be_leaf_iv_hi(b)))
            }, if (xa_be_leaf_iv_hi(a) <= 0) {
                0
            } else {
                xa_be_leaf_iv_min(xa_be_leaf_iv_hi(a), (xa_be_leaf_iv_hi(b) - 1))
            }, None)
        } else {
            xa_be_leaf_iv_top()
        }
    } else if (op == "l.sdiv") {
        if (al_truthy(&(b)) && (xa_be_leaf_iv_lo(a) >= 0) && (xa_be_leaf_iv_lo(b) >= 1)) {
            xa_be_leaf_iv_sv(true, xa_be_leaf_iv_fdiv(xa_be_leaf_iv_lo(a), xa_be_leaf_iv_hi(b)), xa_be_leaf_iv_fdiv(xa_be_leaf_iv_hi(a), xa_be_leaf_iv_lo(b)), None)
        } else {
            xa_be_leaf_iv_top()
        }
    } else if (op == "l.umulh") {
        xa_be_leaf_iv_norm(xa_be_leaf_iv_smin(), xa_be_leaf_iv_smax(), 0, xa_be_leaf_iv_fdiv((xa_be_leaf_iv_uhi(a) * xa_be_leaf_iv_uhi(b)), xa_be_leaf_iv_p64()), None)
    } else if ((op == "l.ctz") || (op == "l.clz")) {
        if (!((sty == "i64") && vecp(a))) {
            xa_be_leaf_iv_top()
        } else if ((xa_be_leaf_iv_ulo(a) == 0) && (xa_be_leaf_iv_uhi(a) == 0)) {
            xa_be_leaf_iv_const(64)
        } else if ((xa_be_leaf_iv_ulo(a) >= 1) || (xa_be_leaf_iv_hi(a) < 0)) {
            xa_be_leaf_iv_norm(0, 63, 0, 63, None)
        } else {
            xa_be_leaf_iv_norm(0, 64, 0, 64, None)
        }
    } else if (op == "l.popcnt") {
        if (!((sty == "i64") && vecp(a))) {
            xa_be_leaf_iv_top()
        } else if ((xa_be_leaf_iv_ulo(a) == 0) && (xa_be_leaf_iv_uhi(a) == 0)) {
            xa_be_leaf_iv_const(0)
        } else if ((xa_be_leaf_iv_ulo(a) >= 1) || (xa_be_leaf_iv_hi(a) < 0)) {
            xa_be_leaf_iv_norm(1, 64, 1, 64, None)
        } else {
            xa_be_leaf_iv_norm(0, 64, 0, 64, None)
        }
    } else if (op == "l.zext") {
        let w = xa_be_leaf_iv_width(sty);
        if w.is_none() {
            xa_be_leaf_iv_top()
        } else if (w == 64) {
            a
        } else {
            xa_be_leaf_iv_norm(0, (xa_be_leaf_iv_pow2(w) - 1), 0, (xa_be_leaf_iv_pow2(w) - 1), None)
        }
    } else if (op == "l.sext") {
        let w = xa_be_leaf_iv_width(sty);
        if (w.is_none() || (w == 1)) {
            xa_be_leaf_iv_top()
        } else if (w == 64) {
            a
        } else {
            xa_be_leaf_iv_sv(true, (0 - xa_be_leaf_iv_pow2(al_wrap((w - 1)))), (xa_be_leaf_iv_pow2(al_wrap((w - 1))) - 1), None)
        }
    } else {
        xa_be_leaf_iv_top()
    }
}

/// Constrain the S (or U when `u-p`) view of v to [lo, hi].
pub fn xa_be_leaf_iv_cs(v: Val, u_p: Val, lo: Val, hi: Val) -> Val {
    if al_truthy(&(u_p)) {
        xa_be_leaf_iv_meet(v, xa_be_leaf_iv_norm(xa_be_leaf_iv_smin(), xa_be_leaf_iv_smax(), lo, hi, None))
    } else {
        xa_be_leaf_iv_meet(v, xa_be_leaf_iv_norm(lo, hi, 0, xa_be_leaf_iv_umax(), None))
    }
}

/// Refine `x < y` (strict) or `x <= y` on the S or U view: `(x' . y')`, or 'bot when infeasible.
pub fn xa_be_leaf_iv_rf_lt(x: Val, y: Val, strict: Val, u_p: Val) -> Val {
    let d = (if al_truthy(&(strict)) { 1 } else { 0 });
    let xhi = (if al_truthy(&(u_p)) { xa_be_leaf_iv_uhi(y) } else { xa_be_leaf_iv_hi(y) });
    let ylo = (if al_truthy(&(u_p)) { xa_be_leaf_iv_ulo(x) } else { xa_be_leaf_iv_lo(x) });
    let x1 = xa_be_leaf_iv_cs(x, u_p, (if al_truthy(&(u_p)) { 0 } else { xa_be_leaf_iv_smin() }), (xhi - d));
    let y1 = xa_be_leaf_iv_cs(y, u_p, (ylo + d), (if al_truthy(&(u_p)) { xa_be_leaf_iv_umax() } else { xa_be_leaf_iv_smax() }));
    if (al_eq(x1, sym("bot")) || al_eq(y1, sym("bot"))) {
        sym("bot")
    } else {
        cons(x1, y1)
    }
}

/// Remove the single word of y from x on both views when y is a singleton in either view and the point sits on a bound
/// (x != y). Both views name the SAME word, so a signed singleton c is the unsigned word `c mod 2^64` and an unsigned
/// singleton u is the signed word `u - 2^64` when `u >= 2^63`: the unsigned point is never read from a U view that a
/// transfer left at top_u (a computed negative singleton such as `(l.sub 0 8)` keeps `U = top_u`).
pub fn xa_be_leaf_iv_rf_ne1(x: Val, y: Val) -> Val {
    if ((xa_be_leaf_iv_lo(y) == xa_be_leaf_iv_hi(y)) || (xa_be_leaf_iv_ulo(y) == xa_be_leaf_iv_uhi(y))) {
        let s1 = (xa_be_leaf_iv_lo(y) == xa_be_leaf_iv_hi(y));
        let u1 = (xa_be_leaf_iv_ulo(y) == xa_be_leaf_iv_uhi(y));
        let c = if al_truthy(&(s1)) {
            xa_be_leaf_iv_lo(y)
        } else {
            head(xa_be_leaf_iv_word(xa_be_leaf_iv_ulo(y)))
        };
        let cu = if al_truthy(&(u1)) {
            xa_be_leaf_iv_ulo(y)
        } else {
            tail(xa_be_leaf_iv_word(xa_be_leaf_iv_lo(y)))
        };
        let lo = (if (xa_be_leaf_iv_lo(x) == c) { (c + 1) } else { xa_be_leaf_iv_lo(x) });
        let hi = (if (xa_be_leaf_iv_hi(x) == c) { (c - 1) } else { xa_be_leaf_iv_hi(x) });
        let ulo = (if (xa_be_leaf_iv_ulo(x) == cu) { (cu + 1) } else { xa_be_leaf_iv_ulo(x) });
        let uhi = (if (xa_be_leaf_iv_uhi(x) == cu) { (cu - 1) } else { xa_be_leaf_iv_uhi(x) });
        xa_be_leaf_iv_norm(lo, hi, ulo, uhi, xa_be_leaf_iv_z(x))
    } else {
        x
    }
}

/// Refine operand AVs `(x . y)` of compare op on edge truth `tv`: `(x' . y')`, 'bot when that edge is infeasible,
/// or nil when op is not a refinable compare.
pub fn xa_be_leaf_iv_refine(op: Val, x: Val, y: Val, tv: Val) -> Val {
    let u_p = ((op == "l.ult") || ((op == "l.ule") || ((op == "l.ugt") || (op == "l.uge"))));
    if ((op == "l.lt") || (op == "l.ult")) {
        if al_truthy(&(tv)) {
            xa_be_leaf_iv_rf_lt(x, y, true, u_p)
        } else {
            xa_be_leaf_iv_rf_swap(xa_be_leaf_iv_rf_lt(y, x, None, u_p))
        }
    } else if ((op == "l.le") || (op == "l.ule")) {
        if al_truthy(&(tv)) {
            xa_be_leaf_iv_rf_lt(x, y, None, u_p)
        } else {
            xa_be_leaf_iv_rf_swap(xa_be_leaf_iv_rf_lt(y, x, true, u_p))
        }
    } else if ((op == "l.gt") || (op == "l.ugt")) {
        if al_truthy(&(tv)) {
            xa_be_leaf_iv_rf_swap(xa_be_leaf_iv_rf_lt(y, x, true, u_p))
        } else {
            xa_be_leaf_iv_rf_lt(x, y, None, u_p)
        }
    } else if ((op == "l.ge") || (op == "l.uge")) {
        if al_truthy(&(tv)) {
            xa_be_leaf_iv_rf_swap(xa_be_leaf_iv_rf_lt(y, x, None, u_p))
        } else {
            xa_be_leaf_iv_rf_lt(x, y, true, u_p)
        }
    } else if (((op == "l.eq") && al_truthy(&(tv))) || ((op == "l.ne") && (!al_truthy(&(tv))))) {
        let m = xa_be_leaf_iv_meet(x, y);
        if al_eq(m, sym("bot")) {
            sym("bot")
        } else {
            cons(m, m)
        }
    } else if ((op == "l.eq") || (op == "l.ne")) {
        let x1 = xa_be_leaf_iv_rf_ne1(x, y);
        let y1 = xa_be_leaf_iv_rf_ne1(y, x);
        if (al_eq(x1, sym("bot")) || al_eq(y1, sym("bot"))) {
            sym("bot")
        } else {
            cons(x1, y1)
        }
    } else {
        None
    }
}

/// Swap a refinement pair (or pass 'bot through).
pub fn xa_be_leaf_iv_rf_swap(p: Val) -> Val {
    if al_eq(p, sym("bot")) {
        sym("bot")
    } else {
        cons(tail(p), head(p))
    }
}

/// True when AV v has no S->U cross-view gap for signed compares (`S` is single-sign, or `U` is full `[0, umax]`),
/// so single-view signed bound checks match `xa-be-leaf-iv-rf-lt` without allocating new AVs.
// local
fn xa_be_leaf_iv_no_gap_p(v: Val) -> Val {
    (
        (xa_be_leaf_iv_lo(v) >= 0) ||
        (
            (xa_be_leaf_iv_hi(v) < 0) ||
            ((xa_be_leaf_iv_ulo(v) == 0) && (xa_be_leaf_iv_uhi(v) == xa_be_leaf_iv_umax()))
        )
    )
}

/// True when AV v has no U->S cross-view gap for unsigned compares (`S >= 0` already bridges `S == U`, or `hi >= 0`
/// with full `U = [0, umax]` guarantees `[0, u1]` still intersects `S` at `0`).
// local
fn xa_be_leaf_iv_no_gap_u_p(v: Val) -> Val {
    (
        (xa_be_leaf_iv_lo(v) >= 0) ||
        (
            (xa_be_leaf_iv_hi(v) >= 0) &&
            ((xa_be_leaf_iv_ulo(v) == 0) && (xa_be_leaf_iv_uhi(v) == xa_be_leaf_iv_umax()))
        )
    )
}

/// Fast zero-alloc truth test for ordered compares `(l.lt/le/gt/ge/ult/ule/ugt/uge)` when both AVs are gap-free.
// local
fn xa_be_leaf_iv_cmp_ord_fast(op: Val, x: Val, y: Val) -> Val {
    if (op == "l.lt") {
        if (xa_be_leaf_iv_hi(x) < xa_be_leaf_iv_lo(y)) {
            sym("true")
        } else if (xa_be_leaf_iv_lo(x) >= xa_be_leaf_iv_hi(y)) {
            sym("false")
        } else {
            None
        }
    } else if (op == "l.le") {
        if (xa_be_leaf_iv_hi(x) <= xa_be_leaf_iv_lo(y)) {
            sym("true")
        } else if (xa_be_leaf_iv_lo(x) > xa_be_leaf_iv_hi(y)) {
            sym("false")
        } else {
            None
        }
    } else if (op == "l.gt") {
        if (xa_be_leaf_iv_lo(x) > xa_be_leaf_iv_hi(y)) {
            sym("true")
        } else if (xa_be_leaf_iv_hi(x) <= xa_be_leaf_iv_lo(y)) {
            sym("false")
        } else {
            None
        }
    } else if (op == "l.ge") {
        if (xa_be_leaf_iv_lo(x) >= xa_be_leaf_iv_hi(y)) {
            sym("true")
        } else if (xa_be_leaf_iv_hi(x) < xa_be_leaf_iv_lo(y)) {
            sym("false")
        } else {
            None
        }
    } else if (op == "l.ult") {
        if (xa_be_leaf_iv_uhi(x) < xa_be_leaf_iv_ulo(y)) {
            sym("true")
        } else if (xa_be_leaf_iv_ulo(x) >= xa_be_leaf_iv_uhi(y)) {
            sym("false")
        } else {
            None
        }
    } else if (op == "l.ule") {
        if (xa_be_leaf_iv_uhi(x) <= xa_be_leaf_iv_ulo(y)) {
            sym("true")
        } else if (xa_be_leaf_iv_ulo(x) > xa_be_leaf_iv_uhi(y)) {
            sym("false")
        } else {
            None
        }
    } else if (op == "l.ugt") {
        if (xa_be_leaf_iv_ulo(x) > xa_be_leaf_iv_uhi(y)) {
            sym("true")
        } else if (xa_be_leaf_iv_uhi(x) <= xa_be_leaf_iv_ulo(y)) {
            sym("false")
        } else {
            None
        }
    } else if (op == "l.uge") {
        if (xa_be_leaf_iv_ulo(x) >= xa_be_leaf_iv_uhi(y)) {
            sym("true")
        } else if (xa_be_leaf_iv_uhi(x) < xa_be_leaf_iv_ulo(y)) {
            sym("false")
        } else {
            None
        }
    } else {
        sym("slow")
    }
}

/// Evaluate a compare to 'true / 'false / nil: an infeasible true edge proves false, an infeasible false edge true.
pub fn xa_be_leaf_iv_cmp_eval(op: Val, x: Val, y: Val) -> Val {
    let u_p = ((op.len() >= 4) && (al_at(op, 2) == 117));
    let ok_fast = if al_truthy(&(u_p)) {
        (if al_truthy(&(xa_be_leaf_iv_no_gap_u_p(x))) { xa_be_leaf_iv_no_gap_u_p(y) } else { None })
    } else {
        (if al_truthy(&(xa_be_leaf_iv_no_gap_p(x))) { xa_be_leaf_iv_no_gap_p(y) } else { None })
    };
    let fast = (if al_truthy(&(ok_fast)) { xa_be_leaf_iv_cmp_ord_fast(op, x, y) } else { sym("slow") });
    if (!(al_eq(fast, sym("slow")))) {
        fast
    } else {
        let rt = xa_be_leaf_iv_refine(op, x, y, true);
        let rf = xa_be_leaf_iv_refine(op, x, y, None);
        if (rt.is_none() || rf.is_none()) {
            None
        } else if (al_eq(rt, sym("bot")) && al_eq(rf, sym("bot"))) {
            None
        } else if al_eq(rt, sym("bot")) {
            sym("false")
        } else if al_eq(rf, sym("bot")) {
            sym("true")
        } else {
            None
        }
    }
}

/// True when op is an integer compare the domain refines.
pub fn xa_be_leaf_iv_cmp_op_p(op: Val) -> Val {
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

/// Collect `(slot name args)` for every block reference of terminator `tm` (slot 0 jump, 1/2 br true/false, 3.. switch).
pub fn xa_be_leaf_iv_term_refs(tm: Val) -> Val {
    let op = xa_air_term_op(tm).to_string();
    let ta = xa_air_term_args(tm);
    if (op == "jump") {
        xa_be_leaf_iv_brefs(ta, 0, None)
    } else if (op == "br") {
        xa_be_leaf_iv_brefs(tail(ta), 1, None)
    } else if (op == "switch") {
        xa_be_leaf_iv_brefs(tail(ta), 3, None)
    } else {
        None
    }
}

/// Walk operands `os` from slot `k`, collecting blk-refs directly or one level inside a switch arm.
pub fn xa_be_leaf_iv_brefs(os: Val, k: Val, acc: Val) -> Val {
    if os.is_none() {
        reverse(acc)
    } else if (pairp(head(os)) && al_eq(head(head(os)), sym("blk-ref"))) {
        xa_be_leaf_iv_brefs(tail(os), al_wrap((k + 1)), cons(vec![k, nth(1, head(os)), nth(2, head(os))], acc))
    } else if (pairp(head(os)) &&
        al_eq(head(head(os)), sym("sw-arm")) &&
        pairp(tail(tail(head(os)))) &&
        pairp(nth(2, head(os))) &&
        al_eq(head(nth(2, head(os))), sym("blk-ref"))) {
        let r = nth(2, head(os));
        xa_be_leaf_iv_brefs(tail(os), al_wrap((k + 1)), cons(vec![k, nth(1, r), nth(2, r)], acc))
    } else {
        xa_be_leaf_iv_brefs(tail(os), k, acc)
    }
}

/// Index block names, instruction definitions, SSA types and use sites into a CFG map, or 'fail on an unknown target
/// or a duplicate block/SSA name.
pub fn xa_be_leaf_iv_cfg(fn_: Val) -> Val {
    let blks = xa_air_fn_blocks(fn_);
    let nb = xa_air_v_nblks(blks);
    let bi = xa_be_leaf_iv_cfg_names(blks, 0, nb, HashMap::new());
    if al_eq(bi, sym("fail")) {
        sym("fail")
    } else {
        let c = xa_be_leaf_iv_cfg_blks_fast(blks, 0, nb, bi, HashMap::new(), xa_be_leaf_iv_cfg_ptys(xa_air_fn_params(fn_), HashMap::new()), HashMap::new(), HashMap::new(), HashMap::new(), None);
        if al_eq(c, sym("fail")) {
            sym("fail")
        } else {
            let als = nth(5, c);
            let c0 = xa_be_leaf_iv_puts(HashMap::new(), vec![
                "nb",
                nb,
                "bidx",
                bi,
                "blks",
                blks,
                "ins",
                nth(0, c),
                "ty",
                nth(1, c),
                "pblk",
                nth(2, c),
                "succ",
                nth(3, c),
                "pred",
                nth(4, c)
            ]);
            let u0 = xa_be_leaf_iv_cfg_uses(blks, 0, nb, HashMap::new());
            let xu = xa_be_leaf_iv_cfg_xuses(c0, 0, nb, u0);
            let ckm = xa_be_leaf_iv_build_ckeys(c0, als, HashMap::new());
            map_put(map_put(c0, "uses", xu), "ckey", ckm)
        }
    }
}

/// Map block names to indices, rejecting duplicates.
pub fn xa_be_leaf_iv_cfg_names(blks: Val, b: Val, nb: Val, m: Val) -> Val {
    if (b >= nb) {
        m
    } else {
        let nm = xa_air_blk_name(xa_air_v_blk_at(blks, b));
        if m.contains_key(nm) {
            sym("fail")
        } else {
            xa_be_leaf_iv_cfg_names(blks, al_wrap((b + 1)), nb, map_put(m, nm, b))
        }
    }
}

/// Record function parameter types.
pub fn xa_be_leaf_iv_cfg_ptys(ps: Val, m: Val) -> Val {
    if ps.is_none() {
        m
    } else {
        xa_be_leaf_iv_cfg_ptys(tail(ps), map_put(m, xa_air_v_param_name(head(ps)), xa_air_v_param_type(head(ps)).to_string()))
    }
}

/// Thread `(im ty pblk sm pm als)` across blocks without per-block outer map updates, collecting only
/// `l.val.bits`/`h.refine` destination names in `als` for the sparse O(1) `"ckey"` table.
// local
fn xa_be_leaf_iv_cfg_blks_fast(blks: Val, b: Val, nb: Val, bi: Val, im: Val, ty: Val, pblk: Val, sm: Val, pm: Val, als: Val) -> Val {
    if (b >= nb) {
        vec![im, ty, pblk, sm, pm, als]
    } else {
        let blk = xa_air_v_blk_at(blks, b);
        let bps = xa_air_blk_params(blk);
        let ty1 = xa_be_leaf_iv_cfg_bp_tys(bps, ty, HashMap::new(), (b == 0));
        let pb1 = xa_air_opt_jt_params_put(bps, b, pblk);
        let insts = xa_air_blk_insts(blk);
        let ii = if al_eq(ty1, sym("fail")) {
            sym("fail")
        } else {
            xa_be_leaf_iv_cfg_insts_als(insts, 0, xa_air_v_ninsts(insts), b, im, ty1, als)
        };
        let refs = xa_be_leaf_iv_term_refs(xa_air_blk_term(blk));
        let e = if al_eq(ii, sym("fail")) {
            sym("fail")
        } else {
            xa_be_leaf_iv_cfg_edges(refs, b, bi, sm, pm)
        };
        if al_eq(e, sym("fail")) {
            sym("fail")
        } else {
            xa_be_leaf_iv_cfg_blks_fast(blks, al_wrap((b + 1)), nb, bi, nth(0, ii), nth(1, ii), pb1, head(e), tail(e), nth(2, ii))
        }
    }
}

/// Record instruction defs, types, and `l.val.bits`/`h.refine` alias names for instructions `i..n-1` of block `b`.
// local
fn xa_be_leaf_iv_cfg_insts_als(insts: Val, i: Val, n: Val, b: Val, im: Val, ty: Val, als: Val) -> Val {
    if (i >= n) {
        vec![im, ty, als]
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let r = xa_be_leaf_iv_cfg_dsts(xa_air_inst_dsts(ins), b, ins, im, ty);
        if al_eq(r, sym("fail")) {
            sym("fail")
        } else {
            let op = xa_air_inst_op(ins).to_string();
            let ds = xa_air_inst_dsts(ins);
            let als1 = if (pairp(ds) && ((op == "l.val.bits") || (op == "h.refine"))) {
                cons(xa_air_v_dst_name(head(ds)), als)
            } else {
                als
            };
            xa_be_leaf_iv_cfg_insts_als(insts, al_wrap((i + 1)), n, b, head(r), tail(r), als1)
        }
    }
}

/// Add one block's parameters, instructions and terminator edges to CFG map c.
pub fn xa_be_leaf_iv_cfg_blks(blks: Val, b: Val, nb: Val, bi: Val, c: Val) -> Val {
    if (b >= nb) {
        c
    } else {
        let blk = xa_air_v_blk_at(blks, b);
        let bps = xa_air_blk_params(blk);
        let ty1 = xa_be_leaf_iv_cfg_bp_tys(bps, c.get("ty"), HashMap::new(), (b == 0));
        let pb1 = xa_air_opt_jt_params_put(bps, b, c.get("pblk"));
        let ii = if al_eq(ty1, sym("fail")) {
            sym("fail")
        } else {
            xa_be_leaf_iv_cfg_insts(xa_air_blk_insts(blk), 0, xa_air_v_ninsts(xa_air_blk_insts(blk)), b, c.get("ins"), ty1)
        };
        let refs = xa_be_leaf_iv_term_refs(xa_air_blk_term(blk));
        let e = if al_eq(ii, sym("fail")) {
            sym("fail")
        } else {
            xa_be_leaf_iv_cfg_edges(refs, b, bi, c.get("succ"), c.get("pred"))
        };
        if al_eq(e, sym("fail")) {
            sym("fail")
        } else {
            xa_be_leaf_iv_cfg_blks(blks, al_wrap((b + 1)), nb, bi, map_put(map_put(map_put(map_put(map_put(c, "ins", head(ii)), "ty", tail(ii)), "pblk", pb1), "succ", head(e)), "pred", tail(e)))
        }
    }
}

/// Record block-parameter types (the entry block's parameters mirror the function parameters).
pub fn xa_be_leaf_iv_cfg_bp_tys(ps: Val, ty: Val, seen: Val, entry_p: Val) -> Val {
    if ps.is_none() {
        ty
    } else if ((!al_truthy(&(entry_p))) && ty.contains_key(xa_air_v_param_name(head(ps)))) {
        sym("fail")
    } else {
        xa_be_leaf_iv_cfg_bp_tys(tail(ps), map_put(ty, xa_air_v_param_name(head(ps)), xa_air_v_param_type(head(ps)).to_string()), seen, entry_p)
    }
}

/// Record `name -> (block . inst)` and destination types for instructions i..n-1 of block b.
pub fn xa_be_leaf_iv_cfg_insts(insts: Val, i: Val, n: Val, b: Val, im: Val, ty: Val) -> Val {
    if (i >= n) {
        cons(im, ty)
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let r = xa_be_leaf_iv_cfg_dsts(xa_air_inst_dsts(ins), b, ins, im, ty);
        if al_eq(r, sym("fail")) {
            sym("fail")
        } else {
            xa_be_leaf_iv_cfg_insts(insts, al_wrap((i + 1)), n, b, head(r), tail(r))
        }
    }
}

/// Record each destination of one instruction.
pub fn xa_be_leaf_iv_cfg_dsts(ds: Val, b: Val, ins: Val, im: Val, ty: Val) -> Val {
    if ds.is_none() {
        cons(im, ty)
    } else if (xa_air_v_dst_name(head(ds)).is_none() || ty.contains_key(xa_air_v_dst_name(head(ds)))) {
        sym("fail")
    } else {
        xa_be_leaf_iv_cfg_dsts(tail(ds), b, ins, map_put(im, xa_air_v_dst_name(head(ds)), cons(b, ins)), map_put(ty, xa_air_v_dst_name(head(ds)), xa_air_v_param_type(head(ds)).to_string()))
    }
}

/// Record successor refs `(slot tgt args)` of b and predecessor refs `(b slot args)` of each target.
pub fn xa_be_leaf_iv_cfg_edges(refs: Val, b: Val, bi: Val, sm: Val, pm: Val) -> Val {
    if refs.is_none() {
        cons((if sm.contains_key(b) { sm } else { map_put(sm, b, None) }), pm)
    } else {
        let r = head(refs);
        let tgt = (if bi.contains_key(nth(1, r)) { bi.get(nth(1, r)) } else { None });
        if tgt.is_none() {
            sym("fail")
        } else {
            xa_be_leaf_iv_cfg_edges(tail(refs), b, bi, map_put(sm, b, xa_append_fast(
                (if sm.contains_key(b) { sm.get(b) } else { None }),
                vec![vec![nth(0, r), tgt, nth(2, r)]]
            )), map_put(pm, tgt, xa_append_fast(
                (if pm.contains_key(tgt) { pm.get(tgt) } else { None }),
                vec![vec![b, nth(0, r), nth(2, r)]]
            )))
        }
    }
}

/// Map each SSA name to the list of block indices whose instructions or terminator read it.
pub fn xa_be_leaf_iv_cfg_uses(blks: Val, b: Val, nb: Val, um: Val) -> Val {
    if (b >= nb) {
        um
    } else {
        let blk = xa_air_v_blk_at(blks, b);
        let u1 = xa_be_leaf_iv_uses_insts(xa_air_blk_insts(blk), 0, xa_air_v_ninsts(xa_air_blk_insts(blk)), b, um);
        xa_be_leaf_iv_cfg_uses(blks, al_wrap((b + 1)), nb, xa_be_leaf_iv_uses_ops(xa_air_term_args(xa_air_blk_term(blk)), b, u1))
    }
}

/// Add the reads of instructions i..n-1 of block b.
pub fn xa_be_leaf_iv_uses_insts(insts: Val, i: Val, n: Val, b: Val, um: Val) -> Val {
    if (i >= n) {
        um
    } else {
        xa_be_leaf_iv_uses_insts(insts, al_wrap((i + 1)), n, b, xa_be_leaf_iv_uses_ops(xa_air_inst_args(xa_air_v_inst_at(insts, i)), b, um))
    }
}

/// Add every `(var x)` inside operand list os (block-ref arguments included) as a read in block b.
pub fn xa_be_leaf_iv_uses_ops(os: Val, b: Val, um: Val) -> Val {
    if os.is_none() {
        um
    } else if (!pairp(head(os))) {
        xa_be_leaf_iv_uses_ops(tail(os), b, um)
    } else if (al_eq(head(head(os)), sym("var")) && stringp(nth(1, head(os)))) {
        xa_be_leaf_iv_uses_ops(tail(os), b, xa_be_leaf_iv_uses_add(um, nth(1, head(os)), b))
    } else if al_eq(head(head(os)), sym("blk-ref")) {
        xa_be_leaf_iv_uses_ops(xa_append_fast(nth(2, head(os)), tail(os)), b, um)
    } else if al_eq(head(head(os)), sym("sw-arm")) {
        xa_be_leaf_iv_uses_ops(xa_append_fast(tail(tail(head(os))), tail(os)), b, um)
    } else {
        xa_be_leaf_iv_uses_ops(tail(os), b, um)
    }
}

/// Add indirect SSA reads in block b (compare operands of `br`/`l.select`, 3-hop `select-eval` operands, and `mid`
/// subtraction base) so the worklist always revisits dependent blocks.
pub fn xa_be_leaf_iv_cfg_xuses(cfg: Val, b: Val, nb: Val, um: Val) -> Val {
    if (b >= nb) {
        um
    } else {
        let blk = xa_air_v_blk_at(cfg.get("blks"), b);
        let tm = xa_air_blk_term(blk);
        let ta = xa_air_term_args(tm);
        let u1 = if ((xa_air_term_op(tm).to_string() == "br") && pairp(ta)) {
            xa_be_leaf_iv_xuses_cmp(cfg, head(ta), b, um)
        } else {
            um
        };
        let insts = xa_air_blk_insts(blk);
        xa_be_leaf_iv_cfg_xuses(cfg, al_wrap((b + 1)), nb, xa_be_leaf_iv_xuses_insts(cfg, insts, 0, xa_air_v_ninsts(insts), b, u1))
    }
}

/// Record block b as a reader of SSA name v without consecutive duplicates.
pub fn xa_be_leaf_iv_uses_add(um: Val, v: Val, b: Val) -> Val {
    let cur = (if um.contains_key(v) { um.get(v) } else { None });
    if (pairp(cur) && (head(cur) == b)) {
        um
    } else {
        map_put(um, v, cons(b, cur))
    }
}

/// Add operand o to block b's reader map when o is `(var x)`.
pub fn xa_be_leaf_iv_xuses_op(o: Val, b: Val, um: Val) -> Val {
    if (pairp(o) && al_eq(head(o), sym("var")) && stringp(nth(1, o))) {
        xa_be_leaf_iv_uses_add(um, nth(1, o), b)
    } else {
        um
    }
}

/// Unwrap up to `fuel` single-predecessor non-entry block parameters (fuel is charged per parameter followed) to reach
/// `(l.sar|l.shr (var w) (i 3))`: returns `(cons op wop)` or nil.
pub fn xa_be_leaf_iv_sar3_src(cfg: Val, vn: Val, fuel: Val) -> Val {
    if vn.is_none() {
        None
    } else {
        let ins = xa_be_leaf_iv_def(cfg, vn);
        if al_truthy(&(ins)) {
            let op = xa_air_inst_op(ins).to_string();
            let as_ = (if ((op == "l.sar") || (op == "l.shr")) { xa_be_leaf_iv_vargs(ins) } else { None });
            if (pairp(as_) &&
                pairp(tail(as_)) &&
                (xa_be_leaf_iv_shcnt(nth(1, as_)) == 3) &&
                pairp(head(as_)) &&
                al_eq(head(head(as_)), sym("var")) &&
                (xa_be_leaf_iv_oty(cfg, head(as_)) == "i64")) {
                cons(op, head(as_))
            } else {
                None
            }
        } else {
            let pb = xa_be_leaf_iv_def_blk(cfg, vn);
            let prs = (if (pb > 0) { xa_be_leaf_iv_preds(cfg, pb) } else { None });
            if (pairp(prs) && tail(prs).is_none() && (fuel > 0)) {
                let bps = xa_air_blk_params(xa_air_v_blk_at(cfg.get("blks"), pb));
                let j = xa_be_leaf_iv_pidx(bps, vn, 0);
                let a = if (al_truthy(&(j)) && (j < xa_list_len(nth(2, head(prs))))) {
                    nth(j, nth(2, head(prs)))
                } else {
                    None
                };
                if (pairp(a) && al_eq(head(a), sym("var"))) {
                    xa_be_leaf_iv_sar3_src(cfg, nth(1, a), al_wrap((fuel - 1)))
                } else {
                    None
                }
            } else {
                None
            }
        }
    }
}

pub fn xa_be_leaf_iv_pidx(ps: Val, vn: Val, i: Val) -> Val {
    if ps.is_none() {
        None
    } else if (xa_air_v_param_name(head(ps)) == vn) {
        i
    } else {
        xa_be_leaf_iv_pidx(tail(ps), vn, al_wrap((i + 1)))
    }
}

/// Return `(cons base-var c)` when SSA name `vn` is defined by `(l.sub (var x) (imm-i c))` with `0 <= c <= smax`,
/// else nil (used to back-propagate `-O2`-fused unsigned range tests `(x - c) <=u k` onto `x`).
pub fn xa_be_leaf_iv_sub_src(cfg: Val, vn: Val) -> Val {
    let k = xa_be_leaf_iv_ckey(cfg, vn);
    let ins = xa_be_leaf_iv_def(cfg, k);
    let as_ = if (al_truthy(&(ins)) && (xa_air_inst_op(ins).to_string() == "l.sub")) {
        xa_be_leaf_iv_vargs(ins)
    } else {
        None
    };
    let a0 = (if pairp(as_) { head(as_) } else { None });
    let w1 = (if (pairp(as_) && pairp(tail(as_))) { xa_be_leaf_iv_immw(nth(1, as_)) } else { None });
    let c = (if al_truthy(&(w1)) { head(w1) } else { None });
    if (pairp(a0) &&
        al_eq(head(a0), sym("var")) &&
        (!c.is_none()) &&
        (c >= 0) &&
        (c <= xa_be_leaf_iv_smax())) {
        cons(a0, c)
    } else {
        None
    }
}

/// Add compare operands of condition operand oc (when defined by a compare instruction) to block b's reader map,
/// including the base word of `(l.sar|l.shr w 3)` and `(l.sub x c)` so back-propagated refinements revisit b if they widen.
pub fn xa_be_leaf_iv_xuses_cmp_op(cfg: Val, o: Val, b: Val, um: Val) -> Val {
    let u1 = xa_be_leaf_iv_xuses_op(o, b, um);
    let vp = (pairp(o) && al_eq(head(o), sym("var")));
    let sr = (if al_truthy(&(vp)) { xa_be_leaf_iv_sar3_src(cfg, nth(1, o), 4) } else { None });
    if al_truthy(&(sr)) {
        xa_be_leaf_iv_xuses_op(tail(sr), b, u1)
    } else {
        let sb = (if al_truthy(&(vp)) { xa_be_leaf_iv_sub_src(cfg, nth(1, o)) } else { None });
        if al_truthy(&(sb)) {
            xa_be_leaf_iv_xuses_op(head(sb), b, u1)
        } else {
            u1
        }
    }
}

pub fn xa_be_leaf_iv_xuses_cmp(cfg: Val, oc: Val, b: Val, um: Val) -> Val {
    let cv = (if (pairp(oc) && al_eq(head(oc), sym("var"))) { nth(1, oc) } else { None });
    let ci = (if al_truthy(&(cv)) { xa_be_leaf_iv_def(cfg, cv) } else { None });
    let cop = (if al_truthy(&(ci)) { xa_air_inst_op(ci).to_string() } else { "" });
    let cas = (if al_truthy(&(ci)) { xa_be_leaf_iv_vargs(ci) } else { None });
    if (al_truthy(&(ci)) &&
        al_truthy(&(xa_be_leaf_iv_cmp_op_p(cop))) &&
        pairp(cas) &&
        pairp(tail(cas))) {
        xa_be_leaf_iv_xuses_cmp_op(cfg, nth(1, cas), b, xa_be_leaf_iv_xuses_cmp_op(cfg, head(cas), b, um))
    } else {
        um
    }
}

/// Tail-recursive 3-hop `select-eval` indirect-reader collector over worklist wl of `(operand . fuel)` pairs.
pub fn xa_be_leaf_iv_xuses_sel(cfg: Val, wl: Val, b: Val, um: Val) -> Val {
    if wl.is_none() {
        um
    } else {
        let o = head(head(wl));
        let fuel = tail(head(wl));
        let rest = tail(wl);
        if ((fuel <= 0) || (!(pairp(o) && al_eq(head(o), sym("var"))))) {
            xa_be_leaf_iv_xuses_sel(cfg, rest, b, um)
        } else {
            let k = xa_be_leaf_iv_ckey(cfg, nth(1, o));
            let ins = xa_be_leaf_iv_def(cfg, k);
            let op = (if al_truthy(&(ins)) { xa_air_inst_op(ins).to_string() } else { "" });
            let as_ = (if al_truthy(&(ins)) { xa_be_leaf_iv_vargs(ins) } else { None });
            let f1 = al_wrap((fuel - 1));
            if (((op == "l.fix.word") || (op == "l.sar") || (op == "l.shr") || (op == "l.shl")) && pairp(as_)) {
                xa_be_leaf_iv_xuses_sel(cfg, cons(cons(head(as_), f1), rest), b, xa_be_leaf_iv_xuses_op(head(as_), b, um))
            } else if (((op == "l.add") || (op == "l.sub")) && pairp(as_) && pairp(tail(as_))) {
                xa_be_leaf_iv_xuses_sel(cfg, cons(cons(head(as_), f1), cons(cons(nth(1, as_), f1), rest)), b, xa_be_leaf_iv_xuses_op(nth(1, as_), b, xa_be_leaf_iv_xuses_op(head(as_), b, um)))
            } else {
                xa_be_leaf_iv_xuses_sel(cfg, rest, b, um)
            }
        }
    }
}

/// Add the indirect `b` operand of `mid`'s `(l.sub b a)` under `l.and`/`l.shl` + `l.sar` to block b's reader map.
pub fn xa_be_leaf_iv_xuses_mid(cfg: Val, om: Val, b: Val, um: Val) -> Val {
    if (!(pairp(om) && al_eq(head(om), sym("var")))) {
        um
    } else {
        let mi = xa_be_leaf_iv_def(cfg, nth(1, om));
        let mop = (if al_truthy(&(mi)) { xa_air_inst_op(mi).to_string() } else { "" });
        let mas = (if al_truthy(&(mi)) { xa_air_inst_args(mi) } else { None });
        let hn = (if ((mop == "l.and") && pairp(mas) && pairp(tail(mas))) { (if (pairp(head(mas)) && al_eq(head(head(mas)), sym("var"))) { nth(1, head(mas)) } else { (if (pairp(nth(1, mas)) && al_eq(head(nth(1, mas)), sym("var"))) { nth(1, nth(1, mas)) } else { None }) }) } else { (if ((mop == "l.shl") && pairp(mas) && pairp(head(mas)) && al_eq(head(head(mas)), sym("var"))) { nth(1, head(mas)) } else { nth(1, om) }) });
        let hi = (if al_truthy(&(hn)) { xa_be_leaf_iv_def(cfg, hn) } else { None });
        let has = if (al_truthy(&(hi)) && (xa_air_inst_op(hi).to_string() == "l.sar")) {
            xa_air_inst_args(hi)
        } else {
            None
        };
        let di = if (pairp(has) && pairp(head(has)) && al_eq(head(head(has)), sym("var"))) {
            xa_be_leaf_iv_def(cfg, nth(1, head(has)))
        } else {
            None
        };
        let das = if (al_truthy(&(di)) && (xa_air_inst_op(di).to_string() == "l.sub")) {
            xa_air_inst_args(di)
        } else {
            None
        };
        if pairp(das) {
            xa_be_leaf_iv_xuses_op(head(das), b, um)
        } else {
            um
        }
    }
}

/// Add the indirect base operand `x` of a strength-reduced `(l.shl x (imm-i k))` operand to block b's reader map.
pub fn xa_be_leaf_iv_xuses_sr(cfg: Val, om: Val, b: Val, um: Val) -> Val {
    if (!(pairp(om) && al_eq(head(om), sym("var")))) {
        um
    } else {
        let si = xa_be_leaf_iv_def(cfg, nth(1, om));
        let sas = if (al_truthy(&(si)) && (xa_air_inst_op(si).to_string() == "l.shl")) {
            xa_air_inst_args(si)
        } else {
            None
        };
        if (pairp(sas) && pairp(tail(sas))) {
            xa_be_leaf_iv_xuses_op(head(sas), b, um)
        } else {
            um
        }
    }
}

/// Scan instructions i..n-1 of block b for `l.select`, `mid`, and strength-reduced linear-combination indirect SSA reads.
pub fn xa_be_leaf_iv_xuses_insts(cfg: Val, insts: Val, i: Val, n: Val, b: Val, um: Val) -> Val {
    if (i >= n) {
        um
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let op = xa_air_inst_op(ins).to_string();
        let as_ = xa_be_leaf_iv_vargs(ins);
        let u1 = (if ((op == "l.select") && pairp(as_) && pairp(tail(as_)) && pairp(tail(tail(as_)))) { {
            let u0 = xa_be_leaf_iv_xuses_cmp(cfg, head(as_), b, um);
            xa_be_leaf_iv_xuses_sel(cfg, vec![cons(nth(1, as_), 3), cons(nth(2, as_), 3)], b, u0)
        } } else { (if ((op == "l.add") && pairp(as_) && pairp(tail(as_))) { {
            let u0 = xa_be_leaf_iv_xuses_mid(cfg, head(as_), b, xa_be_leaf_iv_xuses_mid(cfg, nth(1, as_), b, um));
            xa_be_leaf_iv_xuses_sr(cfg, head(as_), b, xa_be_leaf_iv_xuses_sr(cfg, nth(1, as_), b, u0))
        } } else { (if ((op == "l.sub") && pairp(as_) && pairp(tail(as_))) { xa_be_leaf_iv_xuses_sr(cfg, head(as_), b, xa_be_leaf_iv_xuses_sr(cfg, nth(1, as_), b, um)) } else { um }) }) });
        xa_be_leaf_iv_xuses_insts(cfg, insts, al_wrap((i + 1)), n, b, u1)
    }
}

/// Successor refs / predecessor refs of block b.
pub fn xa_be_leaf_iv_succs(cfg: Val, b: Val) -> Val {
    let m = cfg.get("succ");
    if m.contains_key(b) {
        m.get(b)
    } else {
        None
    }
}

pub fn xa_be_leaf_iv_preds(cfg: Val, b: Val) -> Val {
    let m = cfg.get("pred");
    if m.contains_key(b) {
        m.get(b)
    } else {
        None
    }
}

/// Reverse postorder of the blocks reachable from entry (iterative DFS).
pub fn xa_be_leaf_iv_rpo(cfg: Val) -> Val {
    xa_be_leaf_iv_rpo_loop(cfg, vec![cons(0, xa_be_leaf_iv_succs(cfg, 0))], map_put(HashMap::new(), 0, true), None)
}

pub fn xa_be_leaf_iv_rpo_loop(cfg: Val, stk: Val, seen: Val, post: Val) -> Val {
    if stk.is_none() {
        post
    } else {
        let top = head(stk);
        let b = head(top);
        let rs = tail(top);
        if rs.is_none() {
            xa_be_leaf_iv_rpo_loop(cfg, tail(stk), seen, cons(b, post))
        } else if seen.contains_key(nth(1, head(rs))) {
            xa_be_leaf_iv_rpo_loop(cfg, cons(cons(b, tail(rs)), tail(stk)), seen, post)
        } else {
            let s = nth(1, head(rs));
            xa_be_leaf_iv_rpo_loop(cfg, cons(cons(s, xa_be_leaf_iv_succs(cfg, s)), cons(cons(b, tail(rs)), tail(stk))), map_put(seen, s, true), post)
        }
    }
}

/// Map block -> RPO position.
pub fn xa_be_leaf_iv_rpo_pos(rpo: Val, i: Val, m: Val) -> Val {
    if rpo.is_none() {
        m
    } else {
        xa_be_leaf_iv_rpo_pos(tail(rpo), al_wrap((i + 1)), map_put(m, head(rpo), i))
    }
}

/// Immediate dominators over the RPO (Cooper-Harvey-Kennedy), restricted to reachable predecessors.
pub fn xa_be_leaf_iv_idom(cfg: Val, rpo: Val, pos: Val) -> Val {
    xa_be_leaf_iv_idom_fix(cfg, tail(rpo), pos, map_put(HashMap::new(), 0, 0), 0)
}

pub fn xa_be_leaf_iv_idom_fix(cfg: Val, rest: Val, pos: Val, idom: Val, guard: Val) -> Val {
    let r = xa_be_leaf_iv_idom_pass(cfg, rest, pos, idom, None);
    if ((!al_truthy(&(tail(r)))) || (guard > 1024)) {
        head(r)
    } else {
        xa_be_leaf_iv_idom_fix(cfg, rest, pos, head(r), al_wrap((guard + 1)))
    }
}

pub fn xa_be_leaf_iv_idom_pass(cfg: Val, bs: Val, pos: Val, idom: Val, chg: Val) -> Val {
    if bs.is_none() {
        cons(idom, chg)
    } else {
        let b = head(bs);
        let nd = xa_be_leaf_iv_idom_preds(xa_be_leaf_iv_preds(cfg, b), pos, idom, None);
        if (nd.is_none() || (idom.contains_key(b) && (idom.get(b) == nd))) {
            xa_be_leaf_iv_idom_pass(cfg, tail(bs), pos, idom, chg)
        } else {
            xa_be_leaf_iv_idom_pass(cfg, tail(bs), pos, map_put(idom, b, nd), true)
        }
    }
}

pub fn xa_be_leaf_iv_idom_preds(ps: Val, pos: Val, idom: Val, acc: Val) -> Val {
    if ps.is_none() {
        acc
    } else if (!idom.contains_key(head(head(ps)))) {
        xa_be_leaf_iv_idom_preds(tail(ps), pos, idom, acc)
    } else if acc.is_none() {
        xa_be_leaf_iv_idom_preds(tail(ps), pos, idom, head(head(ps)))
    } else {
        xa_be_leaf_iv_idom_preds(tail(ps), pos, idom, xa_be_leaf_iv_isect(head(head(ps)), acc, pos, idom))
    }
}

pub fn xa_be_leaf_iv_isect(a: Val, b: Val, pos: Val, idom: Val) -> Val {
    if (a == b) {
        a
    } else if (pos.get(a) > pos.get(b)) {
        xa_be_leaf_iv_isect(idom.get(a), b, pos, idom)
    } else {
        xa_be_leaf_iv_isect(a, idom.get(b), pos, idom)
    }
}

/// True when block a dominates block b (both reachable).
pub fn xa_be_leaf_iv_dom_p(idom: Val, a: Val, b: Val) -> Val {
    if (a == b) {
        true
    } else if ((!idom.contains_key(b)) || (b == 0)) {
        None
    } else {
        xa_be_leaf_iv_dom_p(idom, a, idom.get(b))
    }
}

/// Reducibility gate (Sol R3-5): every RPO-retreating edge must target a dominator of its source, which is
/// equivalent to every cyclic SCC having a single dominating header at every nesting level.
pub fn xa_be_leaf_iv_reducible_p(cfg: Val, rpo: Val, pos: Val, idom: Val) -> Val {
    if rpo.is_none() {
        true
    } else if al_truthy(&(xa_be_leaf_iv_retreat_ok_p(xa_be_leaf_iv_succs(cfg, head(rpo)), head(rpo), pos, idom))) {
        xa_be_leaf_iv_reducible_p(cfg, tail(rpo), pos, idom)
    } else {
        None
    }
}

pub fn xa_be_leaf_iv_retreat_ok_p(rs: Val, b: Val, pos: Val, idom: Val) -> Val {
    if rs.is_none() {
        true
    } else if ((pos.get(nth(1, head(rs))) <= pos.get(b)) &&
        (!(al_truthy(&(xa_be_leaf_iv_dom_p(idom, nth(1, head(rs)), b)))))) {
        None
    } else {
        xa_be_leaf_iv_retreat_ok_p(tail(rs), b, pos, idom)
    }
}

/// Defining instruction of SSA name nm, or nil for a parameter.
pub fn xa_be_leaf_iv_def(cfg: Val, nm: Val) -> Val {
    let m = cfg.get("ins");
    if m.contains_key(nm) {
        tail(m.get(nm))
    } else {
        None
    }
}

/// Defining block of nm (instruction def or block/function parameter; -1 only for unknown names).
pub fn xa_be_leaf_iv_def_blk(cfg: Val, nm: Val) -> Val {
    let m = cfg.get("ins");
    let pm = cfg.get("pblk");
    if m.contains_key(nm) {
        head(m.get(nm))
    } else if (al_truthy(&(pm)) && pm.contains_key(nm)) {
        pm.get(nm)
    } else {
        -1
    }
}

/// AIR type string of SSA name nm, or "".
pub fn xa_be_leaf_iv_ty(cfg: Val, nm: Val) -> Val {
    let m = cfg.get("ty");
    if m.contains_key(nm) {
        m.get(nm)
    } else {
        ""
    }
}

/// Operand-1 SSA name of instruction ins when it is `(var x)`, else nil.
pub fn xa_be_leaf_iv_a0var(ins: Val) -> Val {
    let a = xa_air_inst_args(ins);
    if (pairp(a) && pairp(head(a)) && al_eq(head(head(a)), sym("var"))) {
        nth(1, head(a))
    } else {
        None
    }
}

/// vb-m key of an `i64` word: `(l.val.bits v)` shares the key of `v`; other names key themselves.
pub fn xa_be_leaf_iv_key(cfg: Val, nm: Val) -> Val {
    xa_be_leaf_iv_key_f(cfg, nm, 64)
}

pub fn xa_be_leaf_iv_key_f(cfg: Val, nm: Val, fuel: Val) -> Val {
    let ins = xa_be_leaf_iv_def(cfg, nm);
    if (al_truthy(&(ins)) &&
        (fuel > 0) &&
        (xa_air_inst_op(ins).to_string() == "l.val.bits") &&
        al_truthy(&(xa_be_leaf_iv_a0var(ins)))) {
        xa_be_leaf_iv_vkey_f(cfg, xa_be_leaf_iv_a0var(ins), al_wrap((fuel - 1)))
    } else {
        nm
    }
}

/// vb-m key of a `val`: `h.refine` is identity on the word; `l.fix.word` clears the low three bits and therefore
/// keeps its own key (evaluated by `xa-be-leaf-iv-mask8` in `inst-eval`, never conflated with an unmasked input).
pub fn xa_be_leaf_iv_vkey(cfg: Val, v: Val) -> Val {
    xa_be_leaf_iv_vkey_f(cfg, v, 64)
}

pub fn xa_be_leaf_iv_vkey_f(cfg: Val, v: Val, fuel: Val) -> Val {
    let ins = xa_be_leaf_iv_def(cfg, v);
    let op = (if al_truthy(&(ins)) { xa_air_inst_op(ins).to_string() } else { "" });
    if (ins.is_none() || (fuel <= 0) || xa_be_leaf_iv_a0var(ins).is_none()) {
        v
    } else if (op == "h.refine") {
        xa_be_leaf_iv_vkey_f(cfg, xa_be_leaf_iv_a0var(ins), al_wrap((fuel - 1)))
    } else {
        v
    }
}

/// Exact 64-bit `w & ~7` transfer for `l.fix.word`: Euclidean `floor8` matches two's-complement bit clearing on both
/// signed and unsigned bounds and sets `Z = true`.
pub fn xa_be_leaf_iv_mask8(a: Val) -> Val {
    xa_be_leaf_iv_norm(xa_be_leaf_iv_floor8(xa_be_leaf_iv_lo(a)), xa_be_leaf_iv_floor8(xa_be_leaf_iv_hi(a)), xa_be_leaf_iv_floor8(xa_be_leaf_iv_ulo(a)), xa_be_leaf_iv_floor8(xa_be_leaf_iv_uhi(a)), true)
}

/// Uncached canonical key of SSA name nm by its type (val names use the val congruence).
// local
fn xa_be_leaf_iv_ckey_raw(cfg: Val, nm: Val) -> Val {
    if (xa_be_leaf_iv_ty(cfg, nm) == "val") {
        xa_be_leaf_iv_vkey(cfg, nm)
    } else {
        xa_be_leaf_iv_key(cfg, nm)
    }
}

/// Pre-compute sparse static `nm -> ckey` table over `l.val.bits`/`h.refine` alias defs only (all other names self-key).
// local
fn xa_be_leaf_iv_build_ckeys(cfg: Val, ks: Val, m: Val) -> Val {
    if ks.is_none() {
        m
    } else {
        let nm = head(ks);
        let k = xa_be_leaf_iv_ckey_raw(cfg, nm);
        xa_be_leaf_iv_build_ckeys(cfg, tail(ks), (if (k == nm) { m } else { map_put(m, nm, k) }))
    }
}

/// Canonical key of any SSA name by its type (O(1) lookup from cfg's sparse `"ckey"` map).
pub fn xa_be_leaf_iv_ckey(cfg: Val, nm: Val) -> Val {
    let cm = cfg.get("ckey");
    if cm.is_none() {
        xa_be_leaf_iv_ckey_raw(cfg, nm)
    } else if cm.contains_key(nm) {
        cm.get(nm)
    } else {
        nm
    }
}

/// Stored base AV of key k (top when not yet computed).
pub fn xa_be_leaf_iv_base(st: Val, k: Val) -> Val {
    let vals = st.get("vals");
    if vals.contains_key(k) {
        vals.get(k)
    } else {
        xa_be_leaf_iv_top()
    }
}

/// AV of SSA variable name nm under refinement map env (zero-alloc fast path avoiding `(list 'var nm)`).
// local
fn xa_be_leaf_iv_var_av_env(st: Val, env: Val, nm: Val) -> Val {
    let cfg = st.get("cfg");
    let k = xa_be_leaf_iv_ckey(cfg, nm);
    let b = xa_be_leaf_iv_base(st, k);
    let r0 = (if (al_truthy(&(env)) && env.contains_key(k)) { xa_be_leaf_iv_meet(b, env.get(k)) } else { b });
    let ins = if (al_truthy(&(env)) && (!(al_eq(r0, sym("bot"))))) {
        xa_be_leaf_iv_def(cfg, nm)
    } else {
        None
    };
    let as_ = if (al_truthy(&(ins)) && (xa_air_inst_op(ins).to_string() == "l.shl")) {
        xa_air_inst_args(ins)
    } else {
        None
    };
    if (pairp(as_) &&
        pairp(tail(as_)) &&
        pairp(head(as_)) &&
        al_eq(head(head(as_)), sym("var")) &&
        (nth(1, as_) == vec![sym("imm-i"), 3])) {
        let xk = xa_be_leaf_iv_ckey(cfg, nth(1, head(as_)));
        if env.contains_key(xk) {
            let xv = xa_be_leaf_iv_meet(xa_be_leaf_iv_base(st, xk), env.get(xk));
            if al_eq(xv, sym("bot")) {
                sym("bot")
            } else {
                xa_be_leaf_iv_meet(r0, xa_be_leaf_iv_shift2("l.shl", xv, xa_be_leaf_iv_const(3), vec![sym("imm-i"), 3]))
            }
        } else {
            r0
        }
    } else {
        r0
    }
}

/// AV of operand o under refinement map env: immediates by their word, nil/val consts by their word.
pub fn xa_be_leaf_iv_opv_env(st: Val, env: Val, o: Val) -> Val {
    if (pairp(o) && al_eq(head(o), sym("imm-i")) && numberp(nth(1, o))) {
        xa_be_leaf_iv_const(nth(1, o))
    } else if (pairp(o) && al_eq(head(o), sym("var"))) {
        xa_be_leaf_iv_var_av_env(st, env, nth(1, o))
    } else {
        xa_be_leaf_iv_top()
    }
}

/// Stored refinement map at the entry of block b.
pub fn xa_be_leaf_iv_env(st: Val, b: Val) -> Val {
    let m = st.get("env");
    if m.contains_key(b) {
        m.get(b)
    } else {
        HashMap::new()
    }
}

/// AV of operand o used in block b (base value met with every refinement dominating b).
pub fn xa_be_leaf_iv_at(st: Val, b: Val, o: Val) -> Val {
    xa_be_leaf_iv_opv_env(st, xa_be_leaf_iv_env(st, b), o)
}

/// Operand type string (immediates are `i64`).
pub fn xa_be_leaf_iv_oty(cfg: Val, o: Val) -> Val {
    if (pairp(o) && al_eq(head(o), sym("imm-i"))) {
        "i64"
    } else if (pairp(o) && al_eq(head(o), sym("var"))) {
        xa_be_leaf_iv_ty(cfg, nth(1, o))
    } else {
        ""
    }
}

/// Meet one refinement into a refinement map.
pub fn xa_be_leaf_iv_env_add(env: Val, k: Val, v: Val) -> Val {
    if env.contains_key(k) {
        map_put(env, k, xa_be_leaf_iv_meet(env.get(k), v))
    } else {
        map_put(env, k, v)
    }
}

/// Meet every entry of refinement map b into a (either may be 'bot).
pub fn xa_be_leaf_iv_env_merge(a: Val, b: Val) -> Val {
    if (al_eq(a, sym("bot")) || al_eq(b, sym("bot"))) {
        sym("bot")
    } else {
        xa_be_leaf_iv_env_merge_ks(a, b, map_keys(b))
    }
}

pub fn xa_be_leaf_iv_env_merge_ks(a: Val, b: Val, ks: Val) -> Val {
    if ks.is_none() {
        a
    } else {
        let a1 = xa_be_leaf_iv_env_add(a, head(ks), b.get(head(ks)));
        if al_eq(a1.get(head(ks)), sym("bot")) {
            sym("bot")
        } else {
            xa_be_leaf_iv_env_merge_ks(a1, b, tail(ks))
        }
    }
}

/// Operand list of ins with a leading `(imm-type ...)` dropped.
pub fn xa_be_leaf_iv_vargs(ins: Val) -> Val {
    let a = xa_air_inst_args(ins);
    if (pairp(a) && pairp(head(a)) && al_eq(head(head(a)), sym("imm-type"))) {
        tail(a)
    } else {
        a
    }
}

/// Exact interval/sort transfer of a verified in-bounds, aligned read-only `l.load`/`l.loadx` on a LUT entry `re`, or nil.
pub fn xa_be_leaf_iv_ro_load(st: Val, env: Val, cfg: Val, op: Val, dty: Val, as_: Val) -> Val {
    let ro = st.get("ro");
    let o = (if pairp(as_) { head(as_) } else { None });
    let ins = if (mapp(ro) && (ro.len() > 0) && pairp(o) && al_eq(head(o), sym("var"))) {
        xa_be_leaf_iv_def(cfg, xa_be_leaf_iv_ckey(cfg, nth(1, o)))
    } else {
        None
    };
    let a0 = if (al_truthy(&(ins)) &&
            (xa_air_inst_op(ins).to_string() == "h.const") &&
            pairp(xa_air_inst_args(ins))) {
        head(xa_air_inst_args(ins))
    } else {
        None
    };
    let re = if (pairp(a0) && al_eq(head(a0), sym("imm-data")) && ro.contains_key((nth(1, a0)).to_string())) {
        ro.get((nth(1, a0)).to_string())
    } else {
        None
    };
    let k = (if al_truthy(&(re)) { head(re) } else { None });
    if re.is_none() {
        None
    } else if (op == "l.load") {
        let ow = (if pairp(tail(as_)) { xa_be_leaf_iv_immw(nth(1, as_)) } else { None });
        let off = (if al_truthy(&(ow)) { head(ow) } else { None });
        if off.is_none() {
            None
        } else if ((dty == "i64") && (off == (if al_eq(k, sym("str")) { 6 } else { 3 }))) {
            xa_be_leaf_iv_const(nth(1, re))
        } else if (al_eq(k, sym("vec")) &&
            (dty == "val") &&
            (off >= 11) &&
            (off < (11 + (8 * nth(1, re)))) &&
            (((off - 11) & 7) == 0)) {
            xa_be_leaf_iv_const((8 * nth(((off - 11) >> 3), nth(4, re))))
        } else {
            None
        }
    } else if ((op == "l.loadx") && al_eq(k, sym("vec")) && (dty == "val") && (xa_list_len(as_) >= 4)) {
        let sw = xa_be_leaf_iv_immw(nth(2, as_));
        let dw = xa_be_leaf_iv_immw(nth(3, as_));
        let iv = xa_be_leaf_iv_opv_env(st, env, nth(1, as_));
        let n = nth(1, re);
        if (al_truthy(&(sw)) &&
            al_truthy(&(dw)) &&
            vecp(iv) &&
            (head(dw) == 11) &&
            (xa_be_leaf_iv_lo(iv) >= 0) &&
            (((head(sw) == 8) && (xa_be_leaf_iv_hi(iv) < n)) ||
                ((head(sw) == 1) && al_truthy(&(xa_be_leaf_iv_z(iv))) && (xa_be_leaf_iv_hi(iv) < (8 * n))))) {
            xa_be_leaf_iv_norm((8 * nth(2, re)), (8 * nth(3, re)), 0, xa_be_leaf_iv_umax(), true)
        } else {
            None
        }
    } else {
        None
    }
}

/// Exact round-trip identity `(l.sext|l.zext i64 (l.trunc i8|i16|i32 x)) == x` when `x`'s proven interval fits width `w`.
pub fn xa_be_leaf_iv_trunc_id_p(st: Val, env: Val, cfg: Val, se: Val, x: Val) -> Val {
    let sn = (if (pairp(se) && al_eq(head(se), sym("var"))) { nth(1, se) } else { None });
    let xn = (if (pairp(x) && al_eq(head(x), sym("var"))) { nth(1, x) } else { None });
    let si = (if (al_truthy(&(sn)) && al_truthy(&(xn))) { xa_be_leaf_iv_def(cfg, sn) } else { None });
    let sop = (if al_truthy(&(si)) { xa_air_inst_op(si).to_string() } else { "" });
    let sas = (if al_truthy(&(si)) { xa_air_inst_args(si) } else { None });
    let tn = if (((sop == "l.sext") || (sop == "l.zext")) &&
            (xa_list_len(sas) == 2) &&
            pairp(nth(0, sas)) &&
            al_eq(head(nth(0, sas)), sym("imm-type")) &&
            ((nth(1, nth(0, sas))).to_string() == "i64") &&
            pairp(nth(1, sas)) &&
            al_eq(head(nth(1, sas)), sym("var"))) {
        nth(1, nth(1, sas))
    } else {
        None
    };
    let ti = (if al_truthy(&(tn)) { xa_be_leaf_iv_def(cfg, tn) } else { None });
    let tas = if (al_truthy(&(ti)) && (xa_air_inst_op(ti).to_string() == "l.trunc")) {
        xa_air_inst_args(ti)
    } else {
        None
    };
    let wty = if ((xa_list_len(tas) == 2) &&
            pairp(nth(0, tas)) &&
            al_eq(head(nth(0, tas)), sym("imm-type")) &&
            pairp(nth(1, tas)) &&
            al_eq(head(nth(1, tas)), sym("var")) &&
            (nth(1, nth(1, tas)) == xn)) {
        (nth(1, nth(0, tas))).to_string()
    } else {
        ""
    };
    let av = (if (wty.len() > 0) { xa_be_leaf_iv_opv_env(st, env, x) } else { None });
    if vecp(av) {
        (if (sop == "l.sext") { (if (wty == "i8") { ((xa_be_leaf_iv_lo(av) >= -128) && (xa_be_leaf_iv_hi(av) <= 127)) } else { (if (wty == "i16") { ((xa_be_leaf_iv_lo(av) >= -32768) && (xa_be_leaf_iv_hi(av) <= 32767)) } else { (if (wty == "i32") { ((xa_be_leaf_iv_lo(av) >= -2147483648) && (xa_be_leaf_iv_hi(av) <= 2147483647)) } else { None }) }) }) } else { (if (wty == "i8") { (xa_be_leaf_iv_uhi(av) <= 255) } else { (if (wty == "i16") { (xa_be_leaf_iv_uhi(av) <= 65535) } else { (if (wty == "i32") { (xa_be_leaf_iv_uhi(av) <= 4294967295) } else { None }) }) }) })
    } else {
        None
    }
}

/// Abstract result of one instruction under env: a list of `('av key AV)` / `('bc name const)` facts.
pub fn xa_be_leaf_iv_inst_eval(st: Val, env: Val, ins: Val) -> Val {
    let cfg = st.get("cfg");
    let op = xa_air_inst_op(ins).to_string();
    let ds = xa_air_inst_dsts(ins);
    let d0 = (if pairp(ds) { xa_air_v_dst_name(head(ds)) } else { None });
    let dty = (if pairp(ds) { xa_air_v_param_type(head(ds)).to_string() } else { "" });
    let as_ = xa_be_leaf_iv_vargs(ins);
    let oa = (if pairp(as_) { head(as_) } else { None });
    let ob = (if (pairp(as_) && pairp(tail(as_))) { nth(1, as_) } else { None });
    if d0.is_none() {
        None
    } else if ((op == "l.val.bits") || (op == "h.refine")) {
        None
    } else if (((op == "l.load") || (op == "l.loadx")) && mapp(st.get("ro")) && (st.get("ro").len() > 0)) {
        let rv = xa_be_leaf_iv_ro_load(st, env, cfg, op, dty, as_);
        vec![vec![sym("av"), d0, (if al_truthy(&(rv)) { rv } else { xa_be_leaf_iv_top() })]]
    } else if (op == "l.fix.word") {
        let a = xa_be_leaf_iv_opv_env(st, env, oa);
        let m = xa_be_leaf_iv_mask8(a);
        let t0 = xa_be_x64_attr_flag_p(xa_air_inst_attrs(ins), "tag0");
        vec![
            vec![
                sym("av"),
                d0,
                if (al_truthy(&(t0)) && (!al_truthy(&(xa_be_leaf_iv_z(a))))) {
                    xa_be_leaf_iv_join(a, m)
                } else {
                    m
                }
            ]
        ]
    } else if ((op == "l.add.ovf") || (op == "l.sub.ovf") || (op == "l.mul.ovf")) {
        let a = xa_be_leaf_iv_opv_env(st, env, oa);
        let b = xa_be_leaf_iv_opv_env(st, env, ob);
        if (pairp(tail(ds)) &&
            (xa_be_leaf_iv_oty(cfg, oa) == "i64") &&
            (xa_be_leaf_iv_oty(cfg, ob) == "i64")) {
            vec![
                vec![sym("av"), d0, xa_be_leaf_iv_ovf_val(op, a, b)],
                vec![
                    sym("bc"),
                    xa_air_v_dst_name(nth(1, ds)),
                    (if al_truthy(&(xa_be_leaf_iv_ovf_fits_p(op, a, b))) { sym("false") } else { None })
                ]
            ]
        } else {
            vec![vec![sym("av"), d0, xa_be_leaf_iv_top()]]
        }
    } else if (dty == "b1") {
        if (al_truthy(&(xa_be_leaf_iv_cmp_op_p(op))) &&
            (xa_be_leaf_iv_oty(cfg, oa) == "i64") &&
            (xa_be_leaf_iv_oty(cfg, ob) == "i64")) {
            let c0 = xa_be_leaf_iv_cmp_eval(op, xa_be_leaf_iv_opv_env(st, env, oa), xa_be_leaf_iv_opv_env(st, env, ob));
            vec![
                vec![
                    sym("bc"),
                    d0,
                    (if al_truthy(&(c0)) { c0 } else { (if (((op == "l.eq") || (op == "l.ne")) &&
                        (al_truthy(&(xa_be_leaf_iv_trunc_id_p(st, env, cfg, oa, ob))) ||
                            al_truthy(&(xa_be_leaf_iv_trunc_id_p(st, env, cfg, ob, oa))))) { (if (op == "l.eq") { sym("true") } else { sym("false") }) } else { None }) })
                ]
            ]
        } else {
            vec![vec![sym("bc"), d0, None]]
        }
    } else if (op == "h.const") {
        vec![vec![sym("av"), d0, xa_be_leaf_iv_hconst(oa, dty)]]
    } else if ((op == "call.rt") && (dty == "val") && pairp(oa) && al_eq(head(oa), sym("imm-sym"))) {
        let sym_2 = (nth(1, oa)).to_string();
        vec![
            vec![
                sym("av"),
                d0,
                (if ((sym_2 == "rt_ffi_find_byte") ||
                    (sym_2 == "rt_ffi_read_leb128_to") ||
                    (sym_2 == "rt_ffi_read_zigzag_to") ||
                    (sym_2 == "rt_ffi_write_leb128") ||
                    (sym_2 == "rt_ffi_write_zigzag")) { xa_be_leaf_iv_sv(true, -8, 2147483648, true) } else { (if ((sym_2 == "rt_ffi_crc32") || (sym_2 == "rt_ffi_crc32c")) { xa_be_leaf_iv_sv(true, 0, 34359738360, true) } else { (if ((sym_2 == "rt_ffi_memset") ||
                    (sym_2 == "rt_ffi_memcpy") ||
                    (sym_2 == "rt_ffi_copy_at") ||
                    (sym_2 == "rt_ffi_skip_json_ws") ||
                    (sym_2 == "rt_ffi_find_json_special")) { xa_be_leaf_iv_sv(true, 0, 2147483648, true) } else { xa_be_leaf_iv_top() }) }) })
            ]
        ]
    } else if ((op == "l.select") && (!((dty == "i64") || (dty == "val")))) {
        vec![vec![sym("av"), d0, xa_be_leaf_iv_top()]]
    } else if (op == "l.select") {
        let c = xa_be_leaf_iv_b1_of(st, oa);
        if al_eq(c, sym("true")) {
            vec![vec![sym("av"), d0, xa_be_leaf_iv_opv_env(st, env, ob)]]
        } else if al_eq(c, sym("false")) {
            vec![vec![sym("av"), d0, xa_be_leaf_iv_opv_env(st, env, nth(2, as_))]]
        } else {
            vec![vec![sym("av"), d0, xa_be_leaf_iv_select_eval(st, env, cfg, oa, ob, nth(2, as_))]]
        }
    } else if ((op == "l.zext") && (dty == "i64") && (xa_be_leaf_iv_oty(cfg, oa) == "b1")) {
        let c = xa_be_leaf_iv_b1_of(st, oa);
        vec![
            vec![
                sym("av"),
                d0,
                (if al_eq(c, sym("true")) { xa_be_leaf_iv_const(1) } else { (if al_eq(c, sym("false")) { xa_be_leaf_iv_const(0) } else { xa_be_leaf_iv_norm(0, 1, 0, 1, None) }) })
            ]
        ]
    } else if (dty == "i64") {
        let va = xa_be_leaf_iv_opv_env(st, env, oa);
        let vb = (if ob.is_none() { None } else { xa_be_leaf_iv_opv_env(st, env, ob) });
        let r0 = xa_be_leaf_iv_xfer(op, va, vb, oa, ob, xa_be_leaf_iv_oty(cfg, oa));
        let gm = (if (op == "l.sub") { xa_be_leaf_iv_gm_rem(cfg, oa, ob, va) } else { None });
        let mr = (if (op == "l.sub") { xa_be_leaf_iv_mask_rem(cfg, oa, ob, va) } else { None });
        let md = (if (op == "l.add") { xa_be_leaf_iv_mid(st, env, cfg, oa, ob) } else { None });
        let sr = if ((op == "l.add") || (op == "l.sub")) {
            xa_be_leaf_iv_sr_lin(st, env, cfg, (op == "l.sub"), oa, ob)
        } else {
            None
        };
        let r1 = (if al_truthy(&(gm)) { xa_be_leaf_iv_meet(r0, gm) } else { r0 });
        let r2 = (if al_truthy(&(mr)) { xa_be_leaf_iv_meet(r1, mr) } else { r1 });
        let r3 = (if al_truthy(&(md)) { xa_be_leaf_iv_meet(r2, md) } else { r2 });
        vec![vec![sym("av"), d0, (if al_truthy(&(sr)) { xa_be_leaf_iv_meet(r3, sr) } else { r3 })]]
    } else {
        vec![vec![sym("av"), d0, xa_be_leaf_iv_top()]]
    }
}

/// Decompose operand o as `(base-var-op . scale)` for strength-reduced `(l.shl x (imm-i k))` (`1 <= k <= 62`) or `x` (`scale = 1`).
pub fn xa_be_leaf_iv_shl_factor(cfg: Val, o: Val) -> Val {
    if (!(pairp(o) && al_eq(head(o), sym("var")))) {
        None
    } else {
        let si = xa_be_leaf_iv_def(cfg, nth(1, o));
        let sas = if (al_truthy(&(si)) && (xa_air_inst_op(si).to_string() == "l.shl")) {
            xa_air_inst_args(si)
        } else {
            None
        };
        let k = if (pairp(sas) && pairp(tail(sas)) && pairp(head(sas)) && al_eq(head(head(sas)), sym("var"))) {
            xa_be_leaf_iv_shcnt(nth(1, sas))
        } else {
            None
        };
        if ((!k.is_none()) && (k >= 1) && (k <= 62)) {
            cons(head(sas), xa_be_leaf_iv_pow2(k))
        } else {
            cons(o, 1)
        }
    }
}

/// Strength-reduced linear combination `(l.sub|l.add (l.shl x k1) (l.shl x k2))` / `(l.sub|l.add (l.shl x k) x)` / `(l.sub x x)`
/// on the same canonical `vb-m` base key `x`: in Z / 2^64 Z, `(ca * x mod 2^64) +/- (cb * x mod 2^64) == ((ca +/- cb) * x) mod 2^64`,
/// yielding exact signed and unsigned bounds whenever the combined product `c * x` does not wrap 64-bit bounds.
pub fn xa_be_leaf_iv_sr_lin(st: Val, env: Val, cfg: Val, sub_p: Val, oa: Val, ob: Val) -> Val {
    let fa = xa_be_leaf_iv_shl_factor(cfg, oa);
    let fb = xa_be_leaf_iv_shl_factor(cfg, ob);
    if (!(al_truthy(&(fa)) &&
        al_truthy(&(fb)) &&
        (xa_be_leaf_iv_ckey(cfg, nth(1, head(fa))) == xa_be_leaf_iv_ckey(cfg, nth(1, head(fb)))))) {
        None
    } else {
        let c = (if al_truthy(&(sub_p)) { (tail(fa) - tail(fb)) } else { (tail(fa) + tail(fb)) });
        if (c <= 0) {
            None
        } else {
            let vx = xa_be_leaf_iv_opv_env(st, env, head(fa));
            let z = al_or(xa_be_leaf_iv_z(vx), || (al_mod(c, 8) == 0));
            let sv = xa_be_leaf_iv_sv(true, (xa_be_leaf_iv_lo(vx) * c), (xa_be_leaf_iv_hi(vx) * c), z);
            xa_be_leaf_iv_su(sv, true, (xa_be_leaf_iv_ulo(vx) * c), (xa_be_leaf_iv_uhi(vx) * c), z)
        }
    }
}

/// Path-sensitive `l.select c x y`: when `c` is defined by an `i64` compare `(op a b)`, refine `env` for the true and
/// false arms and re-evaluate `x` under `et` and `y` under `ef` (including up to 3 hops of pure local `l.sar`/`l.sub`/
/// `l.add`/`l.fix.word` expressions so `(select (x >= 2^31) (x - 2^32) x)` and `(select (r < n) r 0)` keep exact bounds).
pub fn xa_be_leaf_iv_select_eval(st: Val, env: Val, cfg: Val, oc: Val, ox: Val, oy: Val) -> Val {
    let cv = (if (pairp(oc) && al_eq(head(oc), sym("var"))) { nth(1, oc) } else { None });
    let ci = (if al_truthy(&(cv)) { xa_be_leaf_iv_def(cfg, cv) } else { None });
    let cop = (if al_truthy(&(ci)) { xa_air_inst_op(ci).to_string() } else { "" });
    let cas = (if al_truthy(&(ci)) { xa_be_leaf_iv_vargs(ci) } else { None });
    let cmp_p = if al_truthy(&(ci)) {
        if al_truthy(&(xa_be_leaf_iv_cmp_op_p(cop))) {
            (
                pairp(cas) &&
                (
                    pairp(tail(cas)) &&
                    ((xa_be_leaf_iv_oty(cfg, head(cas)) == "i64") && (xa_be_leaf_iv_oty(cfg, nth(1, cas)) == "i64"))
                )
            )
        } else {
            None
        }
    } else {
        None
    };
    if (!al_truthy(&(cmp_p))) {
        xa_be_leaf_iv_join(xa_be_leaf_iv_opv_env(st, env, ox), xa_be_leaf_iv_opv_env(st, env, oy))
    } else {
        let xv = xa_be_leaf_iv_opv_env(st, env, head(cas));
        let yv = xa_be_leaf_iv_opv_env(st, env, nth(1, cas));
        let rt = if (al_eq(xv, sym("bot")) || al_eq(yv, sym("bot"))) {
            sym("bot")
        } else {
            xa_be_leaf_iv_rf_map(st, env, cfg, cas, xa_be_leaf_iv_refine(cop, xv, yv, true))
        };
        let rf = if (al_eq(xv, sym("bot")) || al_eq(yv, sym("bot"))) {
            sym("bot")
        } else {
            xa_be_leaf_iv_rf_map(st, env, cfg, cas, xa_be_leaf_iv_refine(cop, xv, yv, None))
        };
        let et = (if al_eq(rt, sym("bot")) { sym("bot") } else { xa_be_leaf_iv_env_merge(env, rt) });
        let ef = (if al_eq(rf, sym("bot")) { sym("bot") } else { xa_be_leaf_iv_env_merge(env, rf) });
        let vx = (if al_eq(et, sym("bot")) { sym("bot") } else { xa_be_leaf_iv_sel_op(st, et, cfg, ox, 3) });
        let vy = (if al_eq(ef, sym("bot")) { sym("bot") } else { xa_be_leaf_iv_sel_op(st, ef, cfg, oy, 3) });
        if al_eq(vx, sym("bot")) {
            if al_eq(vy, sym("bot")) {
                xa_be_leaf_iv_top()
            } else {
                vy
            }
        } else if al_eq(vy, sym("bot")) {
            vx
        } else {
            xa_be_leaf_iv_join(vx, vy)
        }
    }
}

pub fn xa_be_leaf_iv_sel_op(st: Val, env: Val, cfg: Val, o: Val, fuel: Val) -> Val {
    let base = xa_be_leaf_iv_opv_env(st, env, o);
    if (al_eq(base, sym("bot")) || (fuel <= 0) || (!(pairp(o) && al_eq(head(o), sym("var"))))) {
        base
    } else {
        let r = xa_be_leaf_iv_sel_op_step(st, env, cfg, xa_be_leaf_iv_ckey(cfg, nth(1, o)), al_wrap((fuel - 1)));
        if al_truthy(&(r)) {
            xa_be_leaf_iv_meet(base, r)
        } else {
            base
        }
    }
}

pub fn xa_be_leaf_iv_sel_op_step(st: Val, env: Val, cfg: Val, k: Val, fuel: Val) -> Val {
    let ins = xa_be_leaf_iv_def(cfg, k);
    let op = (if al_truthy(&(ins)) { xa_air_inst_op(ins).to_string() } else { "" });
    let as_ = (if al_truthy(&(ins)) { xa_be_leaf_iv_vargs(ins) } else { None });
    if ((op == "l.fix.word") && pairp(as_)) {
        let a = xa_be_leaf_iv_sel_op(st, env, cfg, head(as_), fuel);
        if al_eq(a, sym("bot")) {
            sym("bot")
        } else {
            let m = xa_be_leaf_iv_mask8(a);
            let t0 = xa_be_x64_attr_flag_p(xa_air_inst_attrs(ins), "tag0");
            if (al_truthy(&(t0)) && (!al_truthy(&(xa_be_leaf_iv_z(a))))) {
                xa_be_leaf_iv_join(a, m)
            } else {
                m
            }
        }
    } else if (((op == "l.sar") || (op == "l.shr") || (op == "l.shl")) && pairp(as_) && pairp(tail(as_))) {
        let a = xa_be_leaf_iv_sel_op(st, env, cfg, head(as_), fuel);
        if al_eq(a, sym("bot")) {
            sym("bot")
        } else {
            xa_be_leaf_iv_shift(op, a, nth(1, as_))
        }
    } else if (((op == "l.add") || (op == "l.sub")) && pairp(as_) && pairp(tail(as_))) {
        let a = xa_be_leaf_iv_sel_op(st, env, cfg, head(as_), fuel);
        let b = xa_be_leaf_iv_sel_op(st, env, cfg, nth(1, as_), fuel);
        if (al_eq(a, sym("bot")) || al_eq(b, sym("bot"))) {
            sym("bot")
        } else {
            xa_be_leaf_iv_addsub((op == "l.sub"), a, b)
        }
    } else {
        None
    }
}

/// Verify exact Granlund-Montgomery constant-divisor unsigned remainder `x - q * d` (from `-O2` strength reduction of
/// `l.urem` by constant d >= 2): checks exact arbitrary-precision bounds proving `q == floor(x / d)` for every unsigned
/// word x <= uhi(x) (this analysis's own bound, so bounded-dividend magics from `xa-air-opt-kd-div-rw` qualify),
/// returning `U = [0, min(uhi(x), d - 1)]`, or nil when the shape or inequality does not hold.
pub fn xa_be_leaf_iv_gm_rem(cfg: Val, oa: Val, ob: Val, va: Val) -> Val {
    let xk = if (pairp(oa) && al_eq(head(oa), sym("var"))) {
        xa_be_leaf_iv_ckey(cfg, nth(1, oa))
    } else {
        None
    };
    let qdi = if (al_truthy(&(xk)) && pairp(ob) && al_eq(head(ob), sym("var"))) {
        xa_be_leaf_iv_def(cfg, nth(1, ob))
    } else {
        None
    };
    let dw = xa_be_leaf_iv_gm_qd(cfg, qdi);
    let q = if (al_truthy(&(dw)) && (tail(dw) >= 2) && pairp(head(dw)) && al_eq(head(head(dw)), sym("var"))) {
        nth(1, head(dw))
    } else {
        None
    };
    let d = (if al_truthy(&(q)) { tail(dw) } else { None });
    if (al_truthy(&(q)) &&
        al_truthy(&(xa_be_leaf_iv_gm_q_ok_p(cfg, q, xk, d, (if vecp(va) { xa_be_leaf_iv_uhi(va) } else { None }))))) {
        xa_be_leaf_iv_norm(xa_be_leaf_iv_smin(), xa_be_leaf_iv_smax(), 0, xa_be_leaf_iv_min(xa_be_leaf_iv_uhi(va), (d - 1)), None)
    } else {
        None
    }
}

/// `(q-op . d)` when instruction `qdi` computes `q * d` (mod 2^64) for a constant d: `(l.mul q d)` (either order), or
/// the strength-reduced `(l.add (l.shl q k) q)` (d = 2^k + 1, either add order) or `(l.sub (l.shl q k) q)` (d = 2^k - 1).
/// Every matched product instruction must have one full-width `i64` destination (a narrow one would wrap).
pub fn xa_be_leaf_iv_gm_qd(cfg: Val, qdi: Val) -> Val {
    let op = (if al_truthy(&(qdi)) { xa_air_inst_op(qdi).to_string() } else { "" });
    let as_ = (if al_truthy(&(qdi)) { xa_air_inst_args(qdi) } else { None });
    if (!(pairp(as_) && pairp(tail(as_)) && al_truthy(&(xa_be_leaf_iv_gm_i64_dst_p(qdi))))) {
        None
    } else if (op == "l.mul") {
        if al_truthy(&(xa_be_leaf_iv_immw(nth(1, as_)))) {
            cons(head(as_), tail(xa_be_leaf_iv_immw(nth(1, as_))))
        } else if al_truthy(&(xa_be_leaf_iv_immw(head(as_)))) {
            cons(nth(1, as_), tail(xa_be_leaf_iv_immw(head(as_))))
        } else {
            None
        }
    } else if (op == "l.sub") {
        xa_be_leaf_iv_gm_shq(cfg, head(as_), nth(1, as_), true)
    } else if (op == "l.add") {
        let r = xa_be_leaf_iv_gm_shq(cfg, head(as_), nth(1, as_), None);
        if al_truthy(&(r)) {
            r
        } else {
            xa_be_leaf_iv_gm_shq(cfg, nth(1, as_), head(as_), None)
        }
    } else {
        None
    }
}

/// `(qop . 2^k -/+ 1)` when `sop` names `(l.shl q (imm k))` for the same SSA variable q as `qop` and 1 <= k <= 62.
pub fn xa_be_leaf_iv_gm_shq(cfg: Val, sop: Val, qop: Val, sub_p: Val) -> Val {
    let si = if (pairp(sop) && al_eq(head(sop), sym("var"))) {
        xa_be_leaf_iv_def(cfg, nth(1, sop))
    } else {
        None
    };
    let sas = if (al_truthy(&(si)) &&
            (xa_air_inst_op(si).to_string() == "l.shl") &&
            al_truthy(&(xa_be_leaf_iv_gm_i64_dst_p(si)))) {
        xa_air_inst_args(si)
    } else {
        None
    };
    let k = (if (pairp(sas) && pairp(tail(sas))) { xa_be_leaf_iv_shcnt(nth(1, sas)) } else { None });
    if (al_truthy(&(k)) &&
        (k >= 1) &&
        (k <= 62) &&
        pairp(qop) &&
        al_eq(head(qop), sym("var")) &&
        pairp(head(sas)) &&
        al_eq(head(head(sas)), sym("var")) &&
        (nth(1, head(sas)) == nth(1, qop))) {
        cons(
            qop,
            (if al_truthy(&(sub_p)) { (xa_be_leaf_iv_pow2(k) - 1) } else { (xa_be_leaf_iv_pow2(k) + 1) })
        )
    } else {
        None
    }
}

/// True when instruction `i` has exactly one destination and its type is `i64`.
pub fn xa_be_leaf_iv_gm_i64_dst_p(i: Val) -> Val {
    let ds = xa_air_inst_dsts(i);
    (pairp(ds) && (tail(ds).is_none() && (xa_air_v_param_type(head(ds)).to_string() == "i64")))
}

/// True when SSA name q computes exact `floor(x / d)` for every u64 word x <= xhi by either the simple
/// `(umulh x m) >> sh` or add-shift `(t1 + ((x - t1) >> 1)) >> sh` Granlund-Montgomery sequence, every step `i64`.
pub fn xa_be_leaf_iv_gm_q_ok_p(cfg: Val, q: Val, xk: Val, d: Val, xhi: Val) -> Val {
    let qi = xa_be_leaf_iv_def(cfg, q);
    let qop = (if al_truthy(&(qi)) { xa_air_inst_op(qi).to_string() } else { "" });
    let qas = (if al_truthy(&(qi)) { xa_air_inst_args(qi) } else { None });
    let sh = if ((qop == "l.shr") &&
            pairp(qas) &&
            pairp(tail(qas)) &&
            pairp(head(qas)) &&
            al_eq(head(head(qas)), sym("var"))) {
        xa_be_leaf_iv_shcnt(nth(1, qas))
    } else {
        None
    };
    let sh_ok = (if sh.is_none() { true } else { xa_be_leaf_iv_gm_i64_dst_p(qi) });
    let src = (if (!sh.is_none()) { nth(1, head(qas)) } else { q });
    let shn = (if (!sh.is_none()) { sh } else { 0 });
    let m1 = xa_be_leaf_iv_gm_umulh(cfg, src, xk);
    let m2 = (if al_truthy(&(m1)) { None } else { xa_be_leaf_iv_gm_addsh(cfg, src, xk) });
    if (!al_truthy(&(sh_ok))) {
        None
    } else if (!m1.is_none()) {
        xa_be_leaf_iv_gm_ineq(m1, xa_be_leaf_iv_pow2(al_wrap((64 + shn))), d, xhi)
    } else if (!m2.is_none()) {
        xa_be_leaf_iv_gm_ineq((xa_be_leaf_iv_p64() + m2), xa_be_leaf_iv_pow2(al_wrap((65 + shn))), d, xhi)
    } else {
        None
    }
}

/// Exact GM inequality for effective multiplier M and power P: `M * d >= P` and `kmax * (M * d - P) + (d - 1) * M < P`
/// with kmax = floor(min(xhi, 2^64 - 1) / d) for dividends x <= xhi (x = k*d + r, k <= kmax, r <= d - 1).
pub fn xa_be_leaf_iv_gm_ineq(m: Val, p: Val, d: Val, xhi: Val) -> Val {
    let md = (m * d);
    let xm = if (numberp(xhi) && (xhi >= 0) && (xhi < xa_be_leaf_iv_umax())) {
        xhi
    } else {
        xa_be_leaf_iv_umax()
    };
    ((md >= p) && (((xa_be_leaf_iv_fdiv(xm, d) * (md - p)) + ((d - 1) * m)) < p))
}

/// Match `src = (l.umulh x (imm-i m))` (either operand order) for key xk, returning unsigned m or nil.
pub fn xa_be_leaf_iv_gm_umulh(cfg: Val, src: Val, xk: Val) -> Val {
    let i = xa_be_leaf_iv_def(cfg, src);
    let as_ = if (al_truthy(&(i)) &&
            (xa_air_inst_op(i).to_string() == "l.umulh") &&
            al_truthy(&(xa_be_leaf_iv_gm_i64_dst_p(i)))) {
        xa_air_inst_args(i)
    } else {
        None
    };
    if (!(pairp(as_) && pairp(tail(as_)))) {
        None
    } else if (pairp(head(as_)) &&
        al_eq(head(head(as_)), sym("var")) &&
        (xa_be_leaf_iv_ckey(cfg, nth(1, head(as_))) == xk) &&
        al_truthy(&(xa_be_leaf_iv_immw(nth(1, as_))))) {
        tail(xa_be_leaf_iv_immw(nth(1, as_)))
    } else if (pairp(nth(1, as_)) &&
        al_eq(head(nth(1, as_)), sym("var")) &&
        (xa_be_leaf_iv_ckey(cfg, nth(1, nth(1, as_))) == xk) &&
        al_truthy(&(xa_be_leaf_iv_immw(head(as_))))) {
        tail(xa_be_leaf_iv_immw(head(as_)))
    } else {
        None
    }
}

/// Match `src = (l.add t1 (l.shr (l.sub x t1) (i 1)))` (either add order) where `t1 = (l.umulh x m)`, returning m or nil.
pub fn xa_be_leaf_iv_gm_addsh(cfg: Val, src: Val, xk: Val) -> Val {
    let i = xa_be_leaf_iv_def(cfg, src);
    let as_ = if (al_truthy(&(i)) &&
            (xa_air_inst_op(i).to_string() == "l.add") &&
            al_truthy(&(xa_be_leaf_iv_gm_i64_dst_p(i)))) {
        xa_air_inst_args(i)
    } else {
        None
    };
    if (pairp(as_) &&
        pairp(tail(as_)) &&
        pairp(head(as_)) &&
        al_eq(head(head(as_)), sym("var")) &&
        pairp(nth(1, as_)) &&
        al_eq(head(nth(1, as_)), sym("var"))) {
        let a = xa_be_leaf_iv_gm_addsh1(cfg, nth(1, head(as_)), nth(1, nth(1, as_)), xk);
        if al_truthy(&(a)) {
            a
        } else {
            xa_be_leaf_iv_gm_addsh1(cfg, nth(1, nth(1, as_)), nth(1, head(as_)), xk)
        }
    } else {
        None
    }
}

pub fn xa_be_leaf_iv_gm_addsh1(cfg: Val, t1: Val, t3: Val, xk: Val) -> Val {
    let m = xa_be_leaf_iv_gm_umulh(cfg, t1, xk);
    let i3 = (if al_truthy(&(m)) { xa_be_leaf_iv_def(cfg, t3) } else { None });
    let a3 = if (al_truthy(&(i3)) &&
            (xa_air_inst_op(i3).to_string() == "l.shr") &&
            al_truthy(&(xa_be_leaf_iv_gm_i64_dst_p(i3)))) {
        xa_air_inst_args(i3)
    } else {
        None
    };
    let t2 = if (pairp(a3) &&
            pairp(tail(a3)) &&
            pairp(head(a3)) &&
            al_eq(head(head(a3)), sym("var")) &&
            (xa_be_leaf_iv_shcnt(nth(1, a3)) == 1)) {
        nth(1, head(a3))
    } else {
        None
    };
    let i2 = (if al_truthy(&(t2)) { xa_be_leaf_iv_def(cfg, t2) } else { None });
    let a2 = if (al_truthy(&(i2)) &&
            (xa_air_inst_op(i2).to_string() == "l.sub") &&
            al_truthy(&(xa_be_leaf_iv_gm_i64_dst_p(i2)))) {
        xa_air_inst_args(i2)
    } else {
        None
    };
    if (pairp(a2) &&
        pairp(tail(a2)) &&
        pairp(head(a2)) &&
        al_eq(head(head(a2)), sym("var")) &&
        (xa_be_leaf_iv_ckey(cfg, nth(1, head(a2))) == xk) &&
        pairp(nth(1, a2)) &&
        al_eq(head(nth(1, a2)), sym("var")) &&
        (nth(1, nth(1, a2)) == t1)) {
        m
    } else {
        None
    }
}

/// Unwrap single-source non-entry block parameters and `l.val.bits`/`h.refine` congruence (up to `fuel` hops).
pub fn xa_be_leaf_iv_ssrc(cfg: Val, nm: Val, fuel: Val) -> Val {
    let k = xa_be_leaf_iv_ckey(cfg, nm);
    if (fuel <= 0) {
        k
    } else {
        let pb = cfg.get("pblk");
        let b = (if pb.contains_key(k) { pb.get(k) } else { None });
        if (b.is_none() || (b == 0)) {
            k
        } else {
            let ps = xa_air_blk_params(xa_air_v_blk_at(cfg.get("blks"), b));
            let j = xa_be_leaf_iv_pidx(ps, k, 0);
            let src = if al_truthy(&(j)) {
                xa_be_leaf_iv_single_edge_var(xa_be_leaf_iv_preds(cfg, b), j, None)
            } else {
                None
            };
            if (al_truthy(&(src)) && (!(src == k))) {
                xa_be_leaf_iv_ssrc(cfg, src, al_wrap((fuel - 1)))
            } else {
                k
            }
        }
    }
}

pub fn xa_be_leaf_iv_single_edge_var(pr: Val, j: Val, acc: Val) -> Val {
    if pr.is_none() {
        acc
    } else {
        let a = nth(j, nth(2, head(pr)));
        let vn = (if (pairp(a) && al_eq(head(a), sym("var"))) { nth(1, a) } else { None });
        if (al_truthy(&(vn)) && (acc.is_none() || (vn == acc))) {
            xa_be_leaf_iv_single_edge_var(tail(pr), j, vn)
        } else {
            None
        }
    }
}

/// Non-negative mask remainder `x - (x & m)` when `lo(x) >= 0`: since `0 <= (x & m) <= x` for every 64-bit mask `m`,
/// `0 <= x - (x & m) <= x` (preserving `Z` when `x` and `m` preserve low 3 zero bits, and capping `hi <= (-m) - 1`
/// when `m < 0` is `-2^k`, e.g. `m = -8` or `m = -64`). Follows single-source block parameters and `l.fix.word`.
pub fn xa_be_leaf_iv_mask_rem(cfg: Val, oa: Val, ob: Val, va: Val) -> Val {
    if (!((xa_be_leaf_iv_lo(va) >= 0) &&
        pairp(oa) &&
        al_eq(head(oa), sym("var")) &&
        pairp(ob) &&
        al_eq(head(ob), sym("var")))) {
        None
    } else {
        let xk = xa_be_leaf_iv_ssrc(cfg, nth(1, oa), 8);
        let bk0 = xa_be_leaf_iv_ssrc(cfg, nth(1, ob), 8);
        let bi0 = xa_be_leaf_iv_def(cfg, bk0);
        let fw_p = if al_truthy(&(bi0)) {
            if (xa_air_inst_op(bi0).to_string() == "l.fix.word") {
                xa_be_leaf_iv_a0var(bi0)
            } else {
                None
            }
        } else {
            None
        };
        let bk = (if al_truthy(&(fw_p)) { xa_be_leaf_iv_ssrc(cfg, xa_be_leaf_iv_a0var(bi0), 4) } else { bk0 });
        let bi = xa_be_leaf_iv_def(cfg, bk);
        let bas = if (al_truthy(&(bi)) && (xa_air_inst_op(bi).to_string() == "l.and")) {
            xa_air_inst_args(bi)
        } else {
            None
        };
        let mw0 = if (pairp(bas) && pairp(tail(bas))) {
            (if (pairp(head(bas)) &&
                al_eq(head(head(bas)), sym("var")) &&
                (xa_be_leaf_iv_ssrc(cfg, nth(1, head(bas)), 8) == xk) &&
                al_truthy(&(xa_be_leaf_iv_immw(nth(1, bas))))) { head(xa_be_leaf_iv_immw(nth(1, bas))) } else { (if (pairp(nth(1, bas)) &&
                al_eq(head(nth(1, bas)), sym("var")) &&
                (xa_be_leaf_iv_ssrc(cfg, nth(1, nth(1, bas)), 8) == xk) &&
                al_truthy(&(xa_be_leaf_iv_immw(head(bas))))) { head(xa_be_leaf_iv_immw(head(bas))) } else { None }) })
        } else {
            None
        };
        let mw = (if mw0.is_none() { None } else { (if al_truthy(&(fw_p)) { xa_be_leaf_iv_floor8(mw0) } else { mw0 }) });
        if mw.is_none() {
            None
        } else {
            let neg_p = ((mw < 0) && (mw > xa_be_leaf_iv_smin()));
            let p = (if al_truthy(&(neg_p)) { (0 - mw) } else { 0 });
            let pow2_p = if al_truthy(&(neg_p)) {
                ((p > 0) && (xa_be_leaf_iv_bcm((p - 1), 0) == (p - 1)))
            } else {
                None
            };
            let hi = if al_truthy(&(pow2_p)) {
                xa_be_leaf_iv_min(xa_be_leaf_iv_hi(va), (p - 1))
            } else {
                xa_be_leaf_iv_hi(va)
            };
            xa_be_leaf_iv_sv(true, 0, hi, (if al_truthy(&(xa_be_leaf_iv_z(va))) { (al_mod(mw, 8) == 0) } else { None }))
        }
    }
}

/// Binary-search midpoint convexity bound for `a + ((b - a) >>_arith k)`, `a + (((b - a) >>_arith k) & -8)`, or
/// `a + (((b - a) >>_arith k0) << 3)` (either operand order, `1 <= k <= 63`, `k0 > 3`): when `b - a` cannot overflow
/// signed 64-bit, the result stays within `[min(lo(a), lo(b)), max(hi(a), hi(b) - step)]` where `step = 8` for masked
/// or `<< 3` tag-0 words (`Z(a) && Z(b)`) and `1` otherwise (proven for both `a < b` and `a >= b`). Returns AV or nil.
pub fn xa_be_leaf_iv_mid(st: Val, env: Val, cfg: Val, oa: Val, ob: Val) -> Val {
    let r = xa_be_leaf_iv_mid1(st, env, cfg, oa, ob);
    if al_truthy(&(r)) {
        r
    } else {
        xa_be_leaf_iv_mid1(st, env, cfg, ob, oa)
    }
}

pub fn xa_be_leaf_iv_mid1(st: Val, env: Val, cfg: Val, oa: Val, om: Val) -> Val {
    if (!(pairp(oa) && al_eq(head(oa), sym("var")) && pairp(om) && al_eq(head(om), sym("var")))) {
        None
    } else {
        let ak = xa_be_leaf_iv_ckey(cfg, nth(1, oa));
        let mi = xa_be_leaf_iv_def(cfg, nth(1, om));
        let mop = (if al_truthy(&(mi)) { xa_air_inst_op(mi).to_string() } else { "" });
        let mas = (if al_truthy(&(mi)) { xa_air_inst_args(mi) } else { None });
        let m8_p = if (mop == "l.and") {
            if pairp(mas) {
                if pairp(tail(mas)) {
                    al_or(
                        if pairp(head(mas)) {
                            if al_eq(head(head(mas)), sym("var")) {
                                if al_truthy(&(xa_be_leaf_iv_immw(nth(1, mas)))) {
                                    (head(xa_be_leaf_iv_immw(nth(1, mas))) == -8)
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        },
                        || if pairp(nth(1, mas)) {
                            if al_eq(head(nth(1, mas)), sym("var")) {
                                if al_truthy(&(xa_be_leaf_iv_immw(head(mas)))) {
                                    (head(xa_be_leaf_iv_immw(head(mas))) == -8)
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
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        };
        let sh_s = if ((mop == "l.shl") &&
                pairp(mas) &&
                pairp(tail(mas)) &&
                pairp(head(mas)) &&
                al_eq(head(head(mas)), sym("var"))) {
            xa_be_leaf_iv_shcnt(nth(1, mas))
        } else {
            None
        };
        let sh_p = (if al_truthy(&(sh_s)) { ((sh_s >= 1) && (sh_s <= 62)) } else { None });
        let hn = (if al_truthy(&(m8_p)) { if (pairp(head(mas)) && al_eq(head(head(mas)), sym("var"))) {
            nth(1, head(mas))
        } else {
            nth(1, nth(1, mas))
        } } else { (if al_truthy(&(sh_p)) { nth(1, head(mas)) } else { nth(1, om) }) });
        let hi = xa_be_leaf_iv_def(cfg, hn);
        let has = if (al_truthy(&(hi)) && (xa_air_inst_op(hi).to_string() == "l.sar")) {
            xa_air_inst_args(hi)
        } else {
            None
        };
        let k0 = if (pairp(has) && pairp(tail(has)) && pairp(head(has)) && al_eq(head(head(has)), sym("var"))) {
            xa_be_leaf_iv_shcnt(nth(1, has))
        } else {
            None
        };
        let k = (if k0.is_none() { None } else { (if al_truthy(&(sh_p)) { (if (k0 > sh_s) { al_wrap((k0 - sh_s)) } else { None }) } else { k0 }) });
        let align8_p = (if al_truthy(&(m8_p)) { m8_p } else { (if al_truthy(&(sh_p)) { (sh_s == 3) } else { None }) });
        let di = if (al_truthy(&(k)) && (k >= 1) && (k <= 63)) {
            xa_be_leaf_iv_def(cfg, nth(1, head(has)))
        } else {
            None
        };
        let das = if (al_truthy(&(di)) && (xa_air_inst_op(di).to_string() == "l.sub")) {
            xa_air_inst_args(di)
        } else {
            None
        };
        if (pairp(das) &&
            pairp(tail(das)) &&
            pairp(nth(1, das)) &&
            al_eq(head(nth(1, das)), sym("var")) &&
            (xa_be_leaf_iv_ckey(cfg, nth(1, nth(1, das))) == ak)) {
            let va = xa_be_leaf_iv_opv_env(st, env, oa);
            let vb = xa_be_leaf_iv_opv_env(st, env, head(das));
            if (al_eq(va, sym("bot")) || al_eq(vb, sym("bot"))) {
                None
            } else {
                let alo = xa_be_leaf_iv_lo(va);
                let ahi = xa_be_leaf_iv_hi(va);
                let blo = xa_be_leaf_iv_lo(vb);
                let bhi = xa_be_leaf_iv_hi(vb);
                let za = xa_be_leaf_iv_z(va);
                let zb = xa_be_leaf_iv_z(vb);
                let no_ovf = (((bhi - alo) <= xa_be_leaf_iv_smax()) && ((blo - ahi) >= xa_be_leaf_iv_smin()));
                if (!al_truthy(&(no_ovf))) {
                    None
                } else if (al_truthy(&(align8_p)) && al_truthy(&(za)) && al_truthy(&(zb))) {
                    xa_be_leaf_iv_sv(true, xa_be_leaf_iv_min(alo, blo), xa_be_leaf_iv_max(ahi, (bhi - 8)), true)
                } else if (!(al_truthy(&(m8_p)) || al_truthy(&(sh_p)))) {
                    xa_be_leaf_iv_sv(true, xa_be_leaf_iv_min(alo, blo), xa_be_leaf_iv_max(ahi, (bhi - 1)), None)
                } else {
                    None
                }
            }
        } else {
            None
        }
    }
}

/// Word AV of an `h.const`: an in-range `val` fixnum is the word `8n` (Z), out-of-range `imm-i` is top (a BigInt),
/// `imm-nil` is the word 7, `imm-t` is the symbolic `sym-t` (top, Z false); an `i64` immediate is its word.
pub fn xa_be_leaf_iv_hconst(o: Val, dty: Val) -> Val {
    if (pairp(o) && al_eq(head(o), sym("imm-i")) && (dty == "val")) {
        if al_truthy(&(xa_be_leaf_iv_fix_p(nth(1, o)))) {
            xa_be_leaf_iv_const((8 * nth(1, o)))
        } else {
            xa_be_leaf_iv_top()
        }
    } else if (pairp(o) && al_eq(head(o), sym("imm-i")) && numberp(nth(1, o))) {
        xa_be_leaf_iv_const(nth(1, o))
    } else if (pairp(o) && al_eq(head(o), sym("imm-nil"))) {
        xa_be_leaf_iv_const(7)
    } else {
        xa_be_leaf_iv_top()
    }
}

/// Proven b1 constant of operand o ('true / 'false / nil).
pub fn xa_be_leaf_iv_b1_of(st: Val, o: Val) -> Val {
    if (pairp(o) && al_eq(head(o), sym("var"))) {
        let m = st.get("bc");
        if m.contains_key(nth(1, o)) {
            m.get(nth(1, o))
        } else {
            None
        }
    } else {
        None
    }
}

/// Branch facts of block p: `(decision rf-true rf-false)`; decision 'true / 'false / nil, each rf a refinement map
/// or 'bot. Rule (f) zero-trip continuation edges are 'bot and their continuation facts are met into their slot.
pub fn xa_be_leaf_iv_br_info(st: Val, p: Val) -> Val {
    let cfg = st.get("cfg");
    let tm = xa_air_blk_term(xa_air_v_blk_at(cfg.get("blks"), p));
    let ta = xa_air_term_args(tm);
    let cv = if ((xa_air_term_op(tm).to_string() == "br") &&
            pairp(ta) &&
            pairp(head(ta)) &&
            al_eq(head(head(ta)), sym("var"))) {
        nth(1, head(ta))
    } else {
        None
    };
    let ins = (if al_truthy(&(cv)) { xa_be_leaf_iv_def(cfg, cv) } else { None });
    let op = (if al_truthy(&(ins)) { xa_air_inst_op(ins).to_string() } else { "" });
    let as_ = (if al_truthy(&(ins)) { xa_be_leaf_iv_vargs(ins) } else { None });
    let cmp_p = if al_truthy(&(ins)) {
        if al_truthy(&(xa_be_leaf_iv_cmp_op_p(op))) {
            (
                pairp(as_) &&
                (
                    pairp(tail(as_)) &&
                    ((xa_be_leaf_iv_oty(cfg, head(as_)) == "i64") && (xa_be_leaf_iv_oty(cfg, nth(1, as_)) == "i64"))
                )
            )
        } else {
            None
        }
    } else {
        None
    };
    let env = xa_be_leaf_iv_env(st, p);
    let xv = (if al_truthy(&(cmp_p)) { xa_be_leaf_iv_opv_env(st, env, head(as_)) } else { None });
    let yv = (if al_truthy(&(cmp_p)) { xa_be_leaf_iv_opv_env(st, env, nth(1, as_)) } else { None });
    let rt = if al_truthy(&(cmp_p)) {
        xa_be_leaf_iv_rf_map(st, env, cfg, as_, xa_be_leaf_iv_refine(op, xv, yv, true))
    } else {
        HashMap::new()
    };
    let rf = if al_truthy(&(cmp_p)) {
        xa_be_leaf_iv_rf_map(st, env, cfg, as_, xa_be_leaf_iv_refine(op, xv, yv, None))
    } else {
        HashMap::new()
    };
    let b1 = (if cv.is_none() { None } else { xa_be_leaf_iv_b1_of(st, head(ta)) });
    let d0 = (if cv.is_none() { None } else { (if al_eq(rt, sym("bot")) { sym("false") } else { (if al_eq(rf, sym("bot")) { sym("true") } else { b1 }) }) });
    let ef = st.get("ef");
    let e1 = if ef.contains_key(concat(p.to_string(), ":1")) {
        ef.get(concat(p.to_string(), ":1"))
    } else {
        None
    };
    let e2 = if ef.contains_key(concat(p.to_string(), ":2")) {
        ef.get(concat(p.to_string(), ":2"))
    } else {
        None
    };
    let rt1 = (if al_eq(d0, sym("false")) { sym("bot") } else { (if e1.is_none() { rt } else { xa_be_leaf_iv_env_merge(rt, e1) }) });
    let rf1 = (if al_eq(d0, sym("true")) { sym("bot") } else { (if e2.is_none() { rf } else { xa_be_leaf_iv_env_merge(rf, e2) }) });
    vec![
        (if al_eq(rt1, sym("bot")) { (if al_eq(rf1, sym("bot")) { d0 } else { sym("false") }) } else { (if al_eq(rf1, sym("bot")) { sym("true") } else { d0 }) }),
        rt1,
        rf1
    ]
}

/// Add `(ckey o) -> av` to refinement map `m`; when `o = (var vn)` is `(l.sar|l.shr (var w) (i 3))` with `Z(w) = true`
/// under `(st, env)`, also back-propagate the exact 8x word bounds onto `ckey(w)`.
pub fn xa_be_leaf_iv_rf_add(st: Val, env: Val, cfg: Val, m: Val, o: Val, av: Val) -> Val {
    if (al_eq(m, sym("bot")) || al_eq(av, sym("bot"))) {
        sym("bot")
    } else if (!(pairp(o) && al_eq(head(o), sym("var")))) {
        m
    } else {
        let vn = nth(1, o);
        let k = xa_be_leaf_iv_ckey(cfg, vn);
        let m1 = xa_be_leaf_iv_env_add(m, k, av);
        if al_eq(m1.get(k), sym("bot")) {
            sym("bot")
        } else {
            let sr = xa_be_leaf_iv_sar3_src(cfg, vn, 4);
            let op = (if al_truthy(&(sr)) { head(sr) } else { "" });
            let wop = (if al_truthy(&(sr)) { tail(sr) } else { None });
            let wv = (if al_truthy(&(wop)) { xa_be_leaf_iv_opv_env(st, env, wop) } else { None });
            let m2 = if (vecp(wv) && al_truthy(&(xa_be_leaf_iv_z(wv)))) {
                {
                    let wav = if (op == "l.sar") {
                        xa_be_leaf_iv_norm((8 * xa_be_leaf_iv_lo(av)), (8 * xa_be_leaf_iv_hi(av)), 0, xa_be_leaf_iv_umax(), true)
                    } else {
                        xa_be_leaf_iv_norm(xa_be_leaf_iv_smin(), xa_be_leaf_iv_smax(), (8 * xa_be_leaf_iv_ulo(av)), (8 * xa_be_leaf_iv_uhi(av)), true)
                    };
                    let wk = xa_be_leaf_iv_ckey(cfg, nth(1, wop));
                    let ma = (if al_eq(wav, sym("bot")) { sym("bot") } else { xa_be_leaf_iv_env_add(m1, wk, wav) });
                    if (al_eq(ma, sym("bot")) || al_eq(ma.get(wk), sym("bot"))) {
                        sym("bot")
                    } else {
                        ma
                    }
                }
            } else {
                m1
            };
            let sb = if ((!(al_eq(m2, sym("bot")))) &&
                    (xa_be_leaf_iv_ulo(av) == 0) &&
                    (xa_be_leaf_iv_uhi(av) <= 1048576)) {
                xa_be_leaf_iv_sub_src(cfg, vn)
            } else {
                None
            };
            if (al_truthy(&(sb)) && ((tail(sb) + xa_be_leaf_iv_uhi(av)) <= xa_be_leaf_iv_smax())) {
                let lo2 = (tail(sb) + xa_be_leaf_iv_ulo(av));
                let hi2 = (tail(sb) + xa_be_leaf_iv_uhi(av));
                let xav = xa_be_leaf_iv_norm(lo2, hi2, lo2, hi2, None);
                let xk = xa_be_leaf_iv_ckey(cfg, nth(1, head(sb)));
                let m3 = (if al_eq(xav, sym("bot")) { sym("bot") } else { xa_be_leaf_iv_env_add(m2, xk, xav) });
                if (al_eq(m3, sym("bot")) || al_eq(m3.get(xk), sym("bot"))) {
                    sym("bot")
                } else {
                    m3
                }
            } else {
                m2
            }
        }
    }
}

/// Refinement map `key -> AV` for the variable operands of a refined compare pair (or 'bot when same-key meet is empty).
pub fn xa_be_leaf_iv_rf_map(st: Val, env: Val, cfg: Val, as_: Val, pr: Val) -> Val {
    if al_eq(pr, sym("bot")) {
        sym("bot")
    } else if pr.is_none() {
        HashMap::new()
    } else {
        xa_be_leaf_iv_rf_add(st, env, cfg, xa_be_leaf_iv_rf_add(st, env, cfg, HashMap::new(), head(as_), head(pr)), nth(1, as_), tail(pr))
    }
}

/// Refinement map of edge (p, slot), or 'bot when p is unreached or the edge is proven never taken.
pub fn xa_be_leaf_iv_edge_rf(st: Val, p: Val, slot: Val) -> Val {
    if (!st.get("reach").contains_key(p)) {
        sym("bot")
    } else if ((slot == 1) || (slot == 2)) {
        let bi = xa_be_leaf_iv_br_info(st, p);
        if (slot == 1) {
            nth(1, bi)
        } else {
            nth(2, bi)
        }
    } else {
        HashMap::new()
    }
}

/// Refinement map in force on edge (p, slot) at the end of p (p's entry env met with the edge's own refinement, then
/// closed under p's checked `n > 0 => ptr >= 8` implications).
pub fn xa_be_leaf_iv_edge_env(st: Val, p: Val, slot: Val) -> Val {
    let e0 = xa_be_leaf_iv_env_merge(xa_be_leaf_iv_env(st, p), xa_be_leaf_iv_edge_rf(st, p, slot));
    if al_eq(e0, sym("bot")) {
        sym("bot")
    } else {
        xa_be_leaf_iv_apply_imp(st, p, e0)
    }
}

/// Checked `n > 0 => p >= 8` implication map stored at block b (`n-ckey -> list of p-ckeys`).
pub fn xa_be_leaf_iv_imp_of(st: Val, b: Val) -> Val {
    let m = st.get("imp");
    if (al_truthy(&(m)) && m.contains_key(b)) {
        m.get(b)
    } else {
        HashMap::new()
    }
}

pub fn xa_be_leaf_iv_imp_has_p(im: Val, n: Val, pk: Val) -> Val {
    (if im.contains_key(n) { xa_be_x64_leaf_in_p(pk, im.get(n)) } else { None })
}

/// Modus ponens on edge env e0 at block p's exit using p's checked live-in implications `im`: tightens `pk` to
/// `lo >= 8` whenever `lo(n) > 0` directly for `n` in `im`, or when a refined key `rk` in `e0` with `lo(rk) > 0`
/// reaches a live-in parent `n` in `im` along a current-iteration non-negative sub-count chain.
pub fn xa_be_leaf_iv_apply_imp(st: Val, p: Val, e0: Val) -> Val {
    let im = xa_be_leaf_iv_imp_of(st, p);
    if (im.len() == 0) {
        e0
    } else {
        let e1 = xa_be_leaf_iv_apply_imp_ks(st, im, map_keys(im), e0);
        if al_eq(e1, sym("bot")) {
            sym("bot")
        } else {
            let cfg = st.get("cfg");
            let pm = xa_be_leaf_iv_imp_pidx(cfg, xa_air_blk_params(xa_air_v_blk_at(cfg.get("blks"), p)), 0, HashMap::new());
            xa_be_leaf_iv_apply_imp_e0(cfg, st, p, pm, im, map_keys(e1), e1)
        }
    }
}

pub fn xa_be_leaf_iv_apply_imp_ks(st: Val, im: Val, ks: Val, e0: Val) -> Val {
    if (ks.is_none() || al_eq(e0, sym("bot"))) {
        e0
    } else {
        let av = xa_be_leaf_iv_opv_env(st, e0, vec![sym("var"), head(ks)]);
        if al_eq(av, sym("bot")) {
            sym("bot")
        } else if (xa_be_leaf_iv_lo(av) > 0) {
            xa_be_leaf_iv_apply_imp_ks(st, im, tail(ks), xa_be_leaf_iv_apply_imp_ps(st, im.get(head(ks)), e0))
        } else {
            xa_be_leaf_iv_apply_imp_ks(st, im, tail(ks), e0)
        }
    }
}

pub fn xa_be_leaf_iv_apply_imp_e0(cfg: Val, st: Val, p: Val, pm: Val, im: Val, rks: Val, e0: Val) -> Val {
    if (rks.is_none() || al_eq(e0, sym("bot"))) {
        e0
    } else {
        let av = if im.contains_key(head(rks)) {
            None
        } else {
            xa_be_leaf_iv_opv_env(st, e0, vec![sym("var"), head(rks)])
        };
        if al_eq(av, sym("bot")) {
            sym("bot")
        } else if (al_truthy(&(av)) && (xa_be_leaf_iv_lo(av) > 0)) {
            let par = xa_be_leaf_iv_imp_chain_parent(cfg, st, p, pm, e0, im, head(rks), 4);
            xa_be_leaf_iv_apply_imp_e0(cfg, st, p, pm, im, tail(rks), (if al_truthy(&(par)) { xa_be_leaf_iv_apply_imp_ps(st, im.get(par), e0) } else { e0 }))
        } else {
            xa_be_leaf_iv_apply_imp_e0(cfg, st, p, pm, im, tail(rks), e0)
        }
    }
}

/// Find a live-in parent key `n` in `im` implied by `nk > 0` at block `p`'s exit under `e0`, or nil.
pub fn xa_be_leaf_iv_imp_chain_parent(cfg: Val, st: Val, p: Val, pm: Val, e0: Val, im: Val, nk: Val, fuel: Val) -> Val {
    if (al_truthy(&(xa_be_leaf_iv_imp_live_in_p(st, p, pm, nk))) && im.contains_key(nk)) {
        nk
    } else if (fuel <= 0) {
        None
    } else {
        let db = xa_be_leaf_iv_def_blk(cfg, nk);
        if ((db >= 0) && al_truthy(&(xa_be_leaf_iv_dom_p(st.get("idom"), db, p)))) {
            let par = xa_be_leaf_iv_imp_sub_src(cfg, st, e0, nk);
            if (al_truthy(&(par)) && (!(par == nk))) {
                xa_be_leaf_iv_imp_chain_parent(cfg, st, p, pm, e0, im, par, al_wrap((fuel - 1)))
            } else {
                None
            }
        } else {
            None
        }
    }
}

pub fn xa_be_leaf_iv_apply_imp_ps(st: Val, pks: Val, e0: Val) -> Val {
    if (pks.is_none() || al_eq(e0, sym("bot"))) {
        e0
    } else {
        let pk = head(pks);
        let av = xa_be_leaf_iv_opv_env(st, e0, vec![sym("var"), pk]);
        let nv = (if al_eq(av, sym("bot")) { sym("bot") } else { (if (xa_be_leaf_iv_lo(av) >= 8) { av } else { xa_be_leaf_iv_cs(av, None, 8, xa_be_leaf_iv_smax()) }) });
        if al_eq(nv, sym("bot")) {
            sym("bot")
        } else if al_truthy(&(xa_be_leaf_iv_eqv(nv, av))) {
            xa_be_leaf_iv_apply_imp_ps(st, tail(pks), e0)
        } else {
            xa_be_leaf_iv_apply_imp_ps(st, tail(pks), xa_be_leaf_iv_env_add(e0, pk, nv))
        }
    }
}

/// Candidate `tagged-56-ptr` pointer keys (entry `c-ptr` params plus pass-through block params receiving them).
pub fn xa_be_leaf_iv_imp_seed_ps(cfg: Val, seeds: Val) -> Val {
    let p0 = xa_be_leaf_iv_imp_entry_ps(cfg, xa_air_blk_params(xa_air_v_blk_at(cfg.get("blks"), 0)), seeds, None);
    if p0.is_none() {
        None
    } else {
        xa_be_leaf_iv_imp_grow_ps(cfg, p0, 8)
    }
}

pub fn xa_be_leaf_iv_imp_entry_ps(cfg: Val, ps: Val, seeds: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else {
        let pn = xa_air_v_param_name(head(ps));
        let sv = (if seeds.contains_key(pn) { seeds.get(pn) } else { None });
        let ptr_p = if al_truthy(&(sv)) {
            if al_truthy(&(xa_be_leaf_iv_z(sv))) {
                ((xa_be_leaf_iv_lo(sv) == 0) && (xa_be_leaf_iv_hi(sv) == 576460752303423480))
            } else {
                None
            }
        } else {
            None
        };
        xa_be_leaf_iv_imp_entry_ps(cfg, tail(ps), seeds, (if al_truthy(&(ptr_p)) { cons(xa_be_leaf_iv_ckey(cfg, pn), acc) } else { acc }))
    }
}

pub fn xa_be_leaf_iv_imp_grow_ps(cfg: Val, ks: Val, fuel: Val) -> Val {
    if ((fuel <= 0) || (xa_list_len(ks) >= 12)) {
        ks
    } else {
        let ks1 = xa_be_leaf_iv_imp_grow_blks(cfg, 1, cfg.get("nb"), ks, true);
        if (xa_list_len(ks1) == xa_list_len(ks)) {
            ks
        } else {
            xa_be_leaf_iv_imp_grow_ps(cfg, ks1, al_wrap((fuel - 1)))
        }
    }
}

pub fn xa_be_leaf_iv_imp_grow_blks(cfg: Val, b: Val, nb: Val, ks: Val, strict_p: Val) -> Val {
    if ((b >= nb) || (xa_list_len(ks) >= (if al_truthy(&(strict_p)) { 12 } else { 24 }))) {
        ks
    } else {
        let ps = xa_air_blk_params(xa_air_v_blk_at(cfg.get("blks"), b));
        let pr = xa_be_leaf_iv_preds(cfg, b);
        xa_be_leaf_iv_imp_grow_blks(cfg, al_wrap((b + 1)), nb, xa_be_leaf_iv_imp_grow_ps1(cfg, ps, 0, pr, ks, strict_p), strict_p)
    }
}

pub fn xa_be_leaf_iv_imp_grow_ps1(cfg: Val, ps: Val, j: Val, pr: Val, ks: Val, strict_p: Val) -> Val {
    if (ps.is_none() || (xa_list_len(ks) >= (if al_truthy(&(strict_p)) { 12 } else { 24 }))) {
        ks
    } else {
        let k = xa_be_leaf_iv_ckey(cfg, xa_air_v_param_name(head(ps)));
        let add_p = if pairp(pr) {
            if (!(al_truthy(&(xa_be_x64_leaf_in_p(k, ks))))) {
                xa_be_leaf_iv_imp_args_in_p(cfg, pr, j, ks, strict_p, None)
            } else {
                None
            }
        } else {
            None
        };
        xa_be_leaf_iv_imp_grow_ps1(cfg, tail(ps), al_wrap((j + 1)), pr, (if al_truthy(&(add_p)) { cons(k, ks) } else { ks }), strict_p)
    }
}

pub fn xa_be_leaf_iv_imp_args_in_p(cfg: Val, pr: Val, j: Val, ks: Val, strict_p: Val, hit: Val) -> Val {
    if pr.is_none() {
        hit
    } else {
        let a = nth(j, nth(2, head(pr)));
        let vn = (if (pairp(a) && al_eq(head(a), sym("var"))) { nth(1, a) } else { None });
        let ak = (if al_truthy(&(vn)) { xa_be_leaf_iv_ckey(cfg, vn) } else { None });
        let c0 = if (!al_truthy(&(strict_p))) {
            if al_truthy(&(vn)) {
                {
                    let di = xa_be_leaf_iv_def(cfg, vn);
                    if al_truthy(&(di)) {
                        (
                            (xa_air_inst_op(di).to_string() == "h.const") &&
                            (
                                pairp(head(xa_air_inst_args(di))) &&
                                (
                                    al_eq(head(head(xa_air_inst_args(di))), sym("imm-i")) &&
                                    (nth(1, head(xa_air_inst_args(di))) == 0)
                                )
                            )
                        )
                    } else {
                        None
                    }
                }
            } else {
                None
            }
        } else {
            None
        };
        if (al_truthy(&(ak)) && al_truthy(&(xa_be_x64_leaf_in_p(ak, ks)))) {
            xa_be_leaf_iv_imp_args_in_p(cfg, tail(pr), j, ks, strict_p, true)
        } else if al_truthy(&(c0)) {
            xa_be_leaf_iv_imp_args_in_p(cfg, tail(pr), j, ks, strict_p, hit)
        } else {
            None
        }
    }
}

/// Candidate length/count keys tested in `br` compares (plus pass-through copies, capped at 32).
pub fn xa_be_leaf_iv_imp_seed_ns(cfg: Val, pks: Val) -> Val {
    if pks.is_none() {
        None
    } else {
        let n0 = xa_be_leaf_iv_imp_br_ns(cfg, 0, cfg.get("nb"), pks, None);
        if n0.is_none() {
            None
        } else {
            xa_be_leaf_iv_imp_grow_ns(cfg, n0, 8)
        }
    }
}

pub fn xa_be_leaf_iv_imp_br_add(cfg: Val, o: Val, pks: Val, acc: Val) -> Val {
    if (pairp(o) && al_eq(head(o), sym("var")) && (xa_list_len(acc) < 24)) {
        let k = xa_be_leaf_iv_ckey(cfg, nth(1, o));
        if ((!(al_truthy(&(xa_be_x64_leaf_in_p(k, pks))))) &&
            (!(al_truthy(&(xa_be_x64_leaf_in_p(k, acc)))))) {
            cons(k, acc)
        } else {
            acc
        }
    } else {
        acc
    }
}

pub fn xa_be_leaf_iv_imp_br_ns(cfg: Val, b: Val, nb: Val, pks: Val, acc: Val) -> Val {
    if ((b >= nb) || (xa_list_len(acc) >= 24)) {
        acc
    } else {
        let tm = xa_air_blk_term(xa_air_v_blk_at(cfg.get("blks"), b));
        let ta = xa_air_term_args(tm);
        let cv = if ((xa_air_term_op(tm).to_string() == "br") &&
                pairp(ta) &&
                pairp(head(ta)) &&
                al_eq(head(head(ta)), sym("var"))) {
            nth(1, head(ta))
        } else {
            None
        };
        let ins = (if al_truthy(&(cv)) { xa_be_leaf_iv_def(cfg, cv) } else { None });
        let op = (if al_truthy(&(ins)) { xa_air_inst_op(ins).to_string() } else { "" });
        let as_ = (if al_truthy(&(ins)) { xa_be_leaf_iv_vargs(ins) } else { None });
        let acc1 = if (al_truthy(&(xa_be_leaf_iv_cmp_op_p(op))) && pairp(as_) && pairp(tail(as_))) {
            xa_be_leaf_iv_imp_br_add(cfg, nth(1, as_), pks, xa_be_leaf_iv_imp_br_add(cfg, head(as_), pks, acc))
        } else {
            acc
        };
        xa_be_leaf_iv_imp_br_ns(cfg, al_wrap((b + 1)), nb, pks, acc1)
    }
}

pub fn xa_be_leaf_iv_imp_grow_ns(cfg: Val, ks: Val, fuel: Val) -> Val {
    if ((fuel <= 0) || (xa_list_len(ks) >= 32)) {
        ks
    } else {
        let ks1 = xa_be_leaf_iv_imp_grow_blks(cfg, 1, cfg.get("nb"), ks, None);
        if (xa_list_len(ks1) == xa_list_len(ks)) {
            ks
        } else {
            xa_be_leaf_iv_imp_grow_ns(cfg, ks1, al_wrap((fuel - 1)))
        }
    }
}

/// True when AV `av` is non-bot with non-negative signed lower bound `lo(av) >= 0`.
pub fn xa_be_leaf_iv_nonneg_p(av: Val) -> Val {
    ((!(al_eq(av, sym("bot")))) && (xa_be_leaf_iv_lo(av) >= 0))
}

/// Parent key `x` of non-negative sub-count `nm` (`y > 0 => x > 0`): `l.and x imm`, `l.sub x (imm >= 0)`,
/// `l.shr`/`l.sar x imm`, `l.fix.word x` (Z), or non-wrapping `l.shl x imm` when `lo(x) >= 0` in `eenv`.
pub fn xa_be_leaf_iv_imp_sub_src(cfg: Val, st: Val, eenv: Val, nm: Val) -> Val {
    let ins = xa_be_leaf_iv_def(cfg, nm);
    let op = (if al_truthy(&(ins)) { xa_air_inst_op(ins).to_string() } else { "" });
    let as_ = (if al_truthy(&(ins)) { xa_air_inst_args(ins) } else { None });
    let a0 = (if pairp(as_) { head(as_) } else { None });
    let a1 = (if (pairp(as_) && pairp(tail(as_))) { nth(1, as_) } else { None });
    let xk = (if ((op == "l.fix.word") && pairp(a0) && al_eq(head(a0), sym("var"))) { {
        let av = xa_be_leaf_iv_opv_env(st, eenv, a0);
        if (al_truthy(&(xa_be_leaf_iv_nonneg_p(av))) && al_truthy(&(xa_be_leaf_iv_z(av)))) {
            xa_be_leaf_iv_ckey(cfg, nth(1, a0))
        } else {
            None
        }
    } } else { (if ((op == "l.and") &&
        pairp(a0) &&
        al_eq(head(a0), sym("var")) &&
        al_truthy(&(xa_be_leaf_iv_immw(a1)))) { if al_truthy(&(xa_be_leaf_iv_nonneg_p(xa_be_leaf_iv_opv_env(st, eenv, a0)))) {
        xa_be_leaf_iv_ckey(cfg, nth(1, a0))
    } else {
        None
    } } else { (if ((op == "l.and") &&
        pairp(a1) &&
        al_eq(head(a1), sym("var")) &&
        al_truthy(&(xa_be_leaf_iv_immw(a0)))) { if al_truthy(&(xa_be_leaf_iv_nonneg_p(xa_be_leaf_iv_opv_env(st, eenv, a1)))) {
        xa_be_leaf_iv_ckey(cfg, nth(1, a1))
    } else {
        None
    } } else { (if ((op == "l.sub") &&
        pairp(a0) &&
        al_eq(head(a0), sym("var")) &&
        al_truthy(&(xa_be_leaf_iv_immw(a1))) &&
        (head(xa_be_leaf_iv_immw(a1)) >= 0)) { if al_truthy(&(xa_be_leaf_iv_nonneg_p(xa_be_leaf_iv_opv_env(st, eenv, a0)))) {
        xa_be_leaf_iv_ckey(cfg, nth(1, a0))
    } else {
        None
    } } else { (if ((op == "l.sub") &&
        pairp(a0) &&
        al_eq(head(a0), sym("var")) &&
        pairp(a1) &&
        al_eq(head(a1), sym("var"))) { if (al_truthy(&(xa_be_leaf_iv_nonneg_p(xa_be_leaf_iv_opv_env(st, eenv, a0)))) &&
            al_truthy(&(xa_be_leaf_iv_nonneg_p(xa_be_leaf_iv_opv_env(st, eenv, a1))))) {
        xa_be_leaf_iv_ckey(cfg, nth(1, a0))
    } else {
        None
    } } else { (if (((op == "l.shr") || (op == "l.sar")) &&
        pairp(a0) &&
        al_eq(head(a0), sym("var")) &&
        al_truthy(&(xa_be_leaf_iv_shcnt(a1)))) { if al_truthy(&(xa_be_leaf_iv_nonneg_p(xa_be_leaf_iv_opv_env(st, eenv, a0)))) {
        xa_be_leaf_iv_ckey(cfg, nth(1, a0))
    } else {
        None
    } } else { (if ((op == "l.shl") &&
        pairp(a0) &&
        al_eq(head(a0), sym("var")) &&
        al_truthy(&(xa_be_leaf_iv_shcnt(a1)))) { {
        let av = xa_be_leaf_iv_opv_env(st, eenv, a0);
        let p2 = xa_be_leaf_iv_pow2(xa_be_leaf_iv_shcnt(a1));
        if (al_truthy(&(xa_be_leaf_iv_nonneg_p(av))) &&
            ((xa_be_leaf_iv_hi(av) * p2) <= xa_be_leaf_iv_smax())) {
            xa_be_leaf_iv_ckey(cfg, nth(1, a0))
        } else {
            None
        }
    } } else { None }) }) }) }) }) }) });
    xk
}

/// True when canonical key k is live-in at block b: either a block parameter of b (in pm) or defined in a block
/// that strictly dominates b (never defined in b's own body or reaching b only around a backedge).
pub fn xa_be_leaf_iv_imp_live_in_p(st: Val, b: Val, pm: Val, k: Val) -> Val {
    if pm.contains_key(k) {
        true
    } else {
        {
            let db = xa_be_leaf_iv_def_blk(st.get("cfg"), k);
            if (db >= 0) {
                (if (!(db == b)) { xa_be_leaf_iv_dom_p(st.get("idom"), db, b) } else { None })
            } else {
                None
            }
        }
    }
}

/// Follow derived non-negative sub-count parents from nk at src's exit; matches `im` (which describes src's entry)
/// ONLY when both the matched count key and pointer key pk are live-in at src.
pub fn xa_be_leaf_iv_imp_chain_has_p(cfg: Val, st: Val, src: Val, src_pm: Val, eenv: Val, im: Val, nk: Val, pk: Val, fuel: Val) -> Val {
    if (!(al_truthy(&(xa_be_leaf_iv_imp_live_in_p(st, src, src_pm, pk))))) {
        None
    } else if (al_truthy(&(xa_be_leaf_iv_imp_live_in_p(st, src, src_pm, nk))) &&
        al_truthy(&(xa_be_leaf_iv_imp_has_p(im, nk, pk)))) {
        true
    } else if (fuel <= 0) {
        None
    } else {
        let db = xa_be_leaf_iv_def_blk(cfg, nk);
        if ((db >= 0) && al_truthy(&(xa_be_leaf_iv_dom_p(st.get("idom"), db, src)))) {
            let p = xa_be_leaf_iv_imp_sub_src(cfg, st, eenv, nk);
            if (al_truthy(&(p)) && (!(p == nk))) {
                xa_be_leaf_iv_imp_chain_has_p(cfg, st, src, src_pm, eenv, im, p, pk, al_wrap((fuel - 1)))
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Map `ckey(param_j) -> j` for block b's parameter list.
pub fn xa_be_leaf_iv_imp_pidx(cfg: Val, ps: Val, j: Val, m: Val) -> Val {
    if ps.is_none() {
        m
    } else {
        xa_be_leaf_iv_imp_pidx(cfg, tail(ps), al_wrap((j + 1)), map_put(m, xa_be_leaf_iv_ckey(cfg, xa_air_v_param_name(head(ps))), j))
    }
}

/// True when `(n => pk)` holds on EVERY feasible incoming edge e in frs for block b (with param-index map pm).
pub fn xa_be_leaf_iv_imp_holds_p(st: Val, pm: Val, frs: Val, n: Val, pk: Val) -> Val {
    if frs.is_none() {
        true
    } else if al_truthy(&(xa_be_leaf_iv_imp_edge_ok_p(st, pm, head(frs), n, pk))) {
        xa_be_leaf_iv_imp_holds_p(st, pm, tail(frs), n, pk)
    } else {
        None
    }
}

pub fn xa_be_leaf_iv_imp_edge_ok_p(st: Val, pm: Val, e: Val, n: Val, pk: Val) -> Val {
    let cfg = st.get("cfg");
    let src = nth(0, e);
    let args = nth(2, e);
    let eenv = nth(3, e);
    let on = (if pm.contains_key(n) { nth(pm.get(n), args) } else { vec![sym("var"), n] });
    let op = (if pm.contains_key(pk) { nth(pm.get(pk), args) } else { vec![sym("var"), pk] });
    let avn = xa_be_leaf_iv_opv_env(st, eenv, on);
    let avp = xa_be_leaf_iv_opv_env(st, eenv, op);
    if al_eq(avn, sym("bot")) {
        true
    } else {
        if al_eq(avp, sym("bot")) {
            true
        } else {
            if (xa_be_leaf_iv_hi(avn) <= 0) {
                true
            } else {
                if (xa_be_leaf_iv_lo(avp) >= 8) {
                    true
                } else {
                    if pairp(on) {
                        if al_eq(head(on), sym("var")) {
                            if pairp(op) {
                                if al_eq(head(op), sym("var")) {
                                    {
                                        let src_pm = xa_be_leaf_iv_imp_pidx(cfg, xa_air_blk_params(xa_air_v_blk_at(cfg.get("blks"), src)), 0, HashMap::new());
                                        xa_be_leaf_iv_imp_chain_has_p(cfg, st, src, src_pm, eenv, xa_be_leaf_iv_imp_of(st, src), xa_be_leaf_iv_ckey(cfg, nth(1, on)), xa_be_leaf_iv_ckey(cfg, nth(1, op)), 4)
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
        }
    }
}

/// Pre-filter candidate pointer keys `pks` once per block to those live-in at `b` with `lo < 8` (or block param).
// local
fn xa_be_leaf_iv_blk_imp_live_pks(st: Val, b: Val, pm: Val, env: Val, pks: Val, acc: Val) -> Val {
    if pks.is_none() {
        reverse(acc)
    } else {
        let pk = head(pks);
        let ok = if al_truthy(&(xa_be_leaf_iv_imp_live_in_p(st, b, pm, pk))) {
            if pm.contains_key(pk) {
                true
            } else {
                {
                    let avp = xa_be_leaf_iv_var_av_env(st, env, pk);
                    ((!(al_eq(avp, sym("bot")))) && (xa_be_leaf_iv_lo(avp) < 8))
                }
            }
        } else {
            None
        };
        xa_be_leaf_iv_blk_imp_live_pks(st, b, pm, env, tail(pks), (if al_truthy(&(ok)) { cons(pk, acc) } else { acc }))
    }
}

/// Compute the checked `n > 0 => p >= 8` implication map for block b from its feasible incoming edges frs,
/// strictly admitting only live-in count and pointer keys at b.
pub fn xa_be_leaf_iv_blk_imp(st: Val, b: Val, frs: Val, env: Val) -> Val {
    let pks = st.get("imp-ps");
    let nks = st.get("imp-ns");
    if ((b == 0) || pks.is_none() || nks.is_none() || frs.is_none()) {
        HashMap::new()
    } else {
        let cfg = st.get("cfg");
        let pm = xa_be_leaf_iv_imp_pidx(cfg, xa_air_blk_params(xa_air_v_blk_at(cfg.get("blks"), b)), 0, HashMap::new());
        let pks1 = xa_be_leaf_iv_blk_imp_live_pks(st, b, pm, env, pks, None);
        if pks1.is_none() {
            HashMap::new()
        } else {
            xa_be_leaf_iv_blk_imp_ns(st, b, pm, frs, env, nks, pks1, HashMap::new())
        }
    }
}

pub fn xa_be_leaf_iv_blk_imp_ns(st: Val, b: Val, pm: Val, frs: Val, env: Val, nks: Val, pks: Val, acc: Val) -> Val {
    if nks.is_none() {
        acc
    } else {
        let n = head(nks);
        let live_p = xa_be_leaf_iv_imp_live_in_p(st, b, pm, n);
        let ps1 = if (!al_truthy(&(live_p))) {
            None
        } else {
            {
                let avn = (if pm.contains_key(n) { None } else { xa_be_leaf_iv_var_av_env(st, env, n) });
                if ((!pm.contains_key(n)) && (al_eq(avn, sym("bot")) || (xa_be_leaf_iv_hi(avn) <= 0))) {
                    None
                } else {
                    xa_be_leaf_iv_blk_imp_ps(st, b, pm, frs, env, n, pks, None)
                }
            }
        };
        xa_be_leaf_iv_blk_imp_ns(st, b, pm, frs, env, tail(nks), pks, (if pairp(ps1) { map_put(acc, n, ps1) } else { acc }))
    }
}

pub fn xa_be_leaf_iv_blk_imp_ps(st: Val, b: Val, pm: Val, frs: Val, env: Val, n: Val, pks: Val, acc: Val) -> Val {
    if pks.is_none() {
        reverse(acc)
    } else {
        let pk = head(pks);
        let ok = (if (!(n == pk)) { xa_be_leaf_iv_imp_holds_p(st, pm, frs, n, pk) } else { None });
        xa_be_leaf_iv_blk_imp_ps(st, b, pm, frs, env, n, tail(pks), (if al_truthy(&(ok)) { cons(pk, acc) } else { acc }))
    }
}

/// Equality and independent post-fixpoint soundness check for `imp` maps (independently enforcing live-in domination).
pub fn xa_be_leaf_iv_imp_eq(a: Val, b: Val) -> Val {
    (if (a.len() == b.len()) { xa_be_leaf_iv_imp_eq_ks(a, b, map_keys(a)) } else { None })
}

pub fn xa_be_leaf_iv_imp_eq_ks(a: Val, b: Val, ks: Val) -> Val {
    if ks.is_none() {
        true
    } else if (b.contains_key(head(ks)) && (a.get(head(ks)) == b.get(head(ks)))) {
        xa_be_leaf_iv_imp_eq_ks(a, b, tail(ks))
    } else {
        None
    }
}

pub fn xa_be_leaf_iv_imp_sound_p(st: Val, b: Val, frs: Val, im: Val) -> Val {
    if (im.len() == 0) {
        true
    } else if ((b == 0) || frs.is_none()) {
        None
    } else {
        let cfg = st.get("cfg");
        let pm = xa_be_leaf_iv_imp_pidx(cfg, xa_air_blk_params(xa_air_v_blk_at(cfg.get("blks"), b)), 0, HashMap::new());
        xa_be_leaf_iv_imp_sound_ks(st, b, pm, frs, im, map_keys(im))
    }
}

pub fn xa_be_leaf_iv_imp_sound_ks(st: Val, b: Val, pm: Val, frs: Val, im: Val, ks: Val) -> Val {
    if ks.is_none() {
        true
    } else if (al_truthy(&(xa_be_leaf_iv_imp_live_in_p(st, b, pm, head(ks)))) &&
        al_truthy(&(xa_be_leaf_iv_imp_sound_ps(st, b, pm, frs, head(ks), im.get(head(ks)))))) {
        xa_be_leaf_iv_imp_sound_ks(st, b, pm, frs, im, tail(ks))
    } else {
        None
    }
}

pub fn xa_be_leaf_iv_imp_sound_ps(st: Val, b: Val, pm: Val, frs: Val, n: Val, pks: Val) -> Val {
    if pks.is_none() {
        true
    } else if ((!(n == head(pks))) &&
        al_truthy(&(xa_be_leaf_iv_imp_live_in_p(st, b, pm, head(pks)))) &&
        al_truthy(&(xa_be_leaf_iv_imp_holds_p(st, pm, frs, n, head(pks))))) {
        xa_be_leaf_iv_imp_sound_ps(st, b, pm, frs, n, tail(pks))
    } else {
        None
    }
}

/// Classify predecessor refs of header h into `(backs . ents)` (a backedge source is dominated by h).
pub fn xa_be_leaf_iv_split_preds(ps: Val, h: Val, idom: Val, reach: Val, backs: Val, ents: Val) -> Val {
    if ps.is_none() {
        cons(reverse(backs), reverse(ents))
    } else if (!idom.contains_key(head(head(ps)))) {
        xa_be_leaf_iv_split_preds(tail(ps), h, idom, reach, backs, ents)
    } else if al_truthy(&(xa_be_leaf_iv_dom_p(idom, h, head(head(ps))))) {
        xa_be_leaf_iv_split_preds(tail(ps), h, idom, reach, cons(head(ps), backs), ents)
    } else {
        xa_be_leaf_iv_split_preds(tail(ps), h, idom, reach, backs, cons(head(ps), ents))
    }
}

/// True when every backedge ref passes `(var pn)` itself at parameter position j (a pass-through parameter).
pub fn xa_be_leaf_iv_pass_p(backs: Val, j: Val, pn: Val) -> Val {
    if backs.is_none() {
        true
    } else if al_truthy(&({
        let a = nth(j, nth(2, head(backs)));
        (pairp(a) && (al_eq(head(a), sym("var")) && (nth(1, a) == pn)))
    })) {
        xa_be_leaf_iv_pass_p(tail(backs), j, pn)
    } else {
        None
    }
}

/// Signed step of a backedge argument for loop header key xk: returns `(step . shl3-p)` or nil. Admits
/// `(l.fix.word (l.add|l.sub X' (imm-i s)))` (for `val`, strictly requiring `s mod 8 == 0` so the tag mask is
/// redundant once entry `Z` holds), `(l.add|l.sub X' (imm-i s))` (for `i64`), and the `-O2` `uiv2` unboxed-IV step
/// `(l.sar (l.add|l.sub (l.shl X' 3) (imm-i 8*s)) 3)` (for `i64`, `shl3-p = t` so `closed-f` also verifies `8*X`
/// never wraps). Any `l.add.ovf` join stays unmatched per Section 3.3 (f).
pub fn xa_be_leaf_iv_step_of(cfg: Val, a: Val, xk: Val, val_p: Val) -> Val {
    let y = (if (pairp(a) && al_eq(head(a), sym("var"))) { nth(1, a) } else { None });
    let yi = (if al_truthy(&(y)) { xa_be_leaf_iv_def(cfg, y) } else { None });
    let yop = (if al_truthy(&(yi)) { xa_air_inst_op(yi).to_string() } else { "" });
    let z = (if yi.is_none() { None } else { (if (!al_truthy(&(val_p))) { y } else { (if (yop == "l.fix.word") { xa_be_leaf_iv_a0var(yi) } else { None }) }) });
    let s0 = xa_be_leaf_iv_step_addsub(cfg, z, xk, None);
    if ((!s0.is_none()) && ((!al_truthy(&(val_p))) || (al_mod(s0, 8) == 0))) {
        cons(s0, None)
    } else if ((!al_truthy(&(val_p))) &&
        al_truthy(&(yi)) &&
        (yop == "l.sar") &&
        (xa_be_leaf_iv_ty(cfg, y) == "i64") &&
        pairp(xa_air_inst_args(yi)) &&
        pairp(tail(xa_air_inst_args(yi))) &&
        (xa_be_leaf_iv_shcnt(nth(1, xa_air_inst_args(yi))) == 3)) {
        let s1 = xa_be_leaf_iv_step_addsub(cfg, xa_be_leaf_iv_a0var(yi), xk, true);
        if (al_truthy(&(s1)) && (al_mod(s1, 8) == 0)) {
            cons(xa_be_leaf_iv_fdiv(s1, 8), true)
        } else {
            None
        }
    } else {
        None
    }
}

/// Extract signed immediate step from `z = (l.add|l.sub base (imm-i s))` where base is congruent to xk (or `(l.shl X' 3)`
/// when `shl3-p` is true).
pub fn xa_be_leaf_iv_step_addsub(cfg: Val, z: Val, xk: Val, shl3_p: Val) -> Val {
    let zi = (if al_truthy(&(z)) { xa_be_leaf_iv_def(cfg, z) } else { None });
    let zop = (if al_truthy(&(zi)) { xa_air_inst_op(zi).to_string() } else { "" });
    let as_ = (if al_truthy(&(zi)) { xa_air_inst_args(zi) } else { None });
    if (!(al_truthy(&(zi)) && (xa_be_leaf_iv_ty(cfg, z) == "i64") && pairp(as_) && pairp(tail(as_)))) {
        None
    } else if ((zop == "l.add") &&
        al_truthy(&(xa_be_leaf_iv_step_base_p(cfg, head(as_), xk, shl3_p))) &&
        al_truthy(&(xa_be_leaf_iv_immw(nth(1, as_))))) {
        head(xa_be_leaf_iv_immw(nth(1, as_)))
    } else if ((zop == "l.add") &&
        al_truthy(&(xa_be_leaf_iv_step_base_p(cfg, nth(1, as_), xk, shl3_p))) &&
        al_truthy(&(xa_be_leaf_iv_immw(head(as_))))) {
        head(xa_be_leaf_iv_immw(head(as_)))
    } else if ((zop == "l.sub") &&
        al_truthy(&(xa_be_leaf_iv_step_base_p(cfg, head(as_), xk, shl3_p))) &&
        al_truthy(&(xa_be_leaf_iv_immw(nth(1, as_))))) {
        (0 - head(xa_be_leaf_iv_immw(nth(1, as_))))
    } else {
        None
    }
}

pub fn xa_be_leaf_iv_step_base_p(cfg: Val, o: Val, xk: Val, shl3_p: Val) -> Val {
    if (!(pairp(o) && al_eq(head(o), sym("var")))) {
        None
    } else if (!al_truthy(&(shl3_p))) {
        (xa_be_leaf_iv_ckey(cfg, nth(1, o)) == xk)
    } else {
        let si = xa_be_leaf_iv_def(cfg, nth(1, o));
        let sas = if (al_truthy(&(si)) && (xa_air_inst_op(si).to_string() == "l.shl")) {
            xa_air_inst_args(si)
        } else {
            None
        };
        (
            pairp(sas) &&
            (
                pairp(tail(sas)) &&
                (
                    pairp(head(sas)) &&
                    (
                        al_eq(head(head(sas)), sym("var")) &&
                        ((xa_be_leaf_iv_ckey(cfg, nth(1, head(sas))) == xk) && (xa_be_leaf_iv_shcnt(nth(1, sas)) == 3))
                    )
                )
            )
        )
    }
}

/// Steps of every backedge at parameter j as `(steps . any-shl3-p)`, or nil when any backedge fails the step shape.
pub fn xa_be_leaf_iv_steps(cfg: Val, backs: Val, j: Val, xk: Val, val_p: Val, acc: Val, shl3: Val) -> Val {
    if backs.is_none() {
        cons(reverse(acc), shl3)
    } else {
        let sr = xa_be_leaf_iv_step_of(cfg, nth(j, nth(2, head(backs))), xk, val_p);
        if (sr.is_none() || (head(sr) == 0)) {
            None
        } else {
            xa_be_leaf_iv_steps(cfg, tail(backs), j, xk, val_p, cons(head(sr), acc), (if al_truthy(&(shl3)) { shl3 } else { tail(sr) }))
        }
    }
}

/// Canonical step operand of one rule (g) backedge argument `a` from latch block `lb` for parameter `qn` (`valp` when `val`):
/// returns `('imm . c)` for immediate `c >= 0` (`c mod 8 == 0` for `val`), `('var . k)` for a loop-invariant `i64` operand
/// whose `ckey` is `k`, or `('latch lb . sv)` for a loop-body `i64` operand `sv` (bounded at latch `lb`), else nil.
pub fn xa_be_leaf_iv_qstep_one(cfg: Val, idom: Val, h: Val, pass: Val, lb: Val, a: Val, qk: Val, valp: Val) -> Val {
    let y = (if (pairp(a) && al_eq(head(a), sym("var"))) { nth(1, a) } else { None });
    let yi = (if al_truthy(&(y)) { xa_be_leaf_iv_def(cfg, y) } else { None });
    let z = (if yi.is_none() { None } else { (if (!al_truthy(&(valp))) { y } else { (if (xa_air_inst_op(yi).to_string() == "l.fix.word") { xa_be_leaf_iv_a0var(yi) } else { None }) }) });
    let zi = (if al_truthy(&(z)) { xa_be_leaf_iv_def(cfg, z) } else { None });
    let as_ = if (al_truthy(&(zi)) &&
            (xa_air_inst_op(zi).to_string() == "l.add") &&
            (xa_be_leaf_iv_ty(cfg, z) == "i64")) {
        xa_air_inst_args(zi)
    } else {
        None
    };
    let other = (if (!(pairp(as_) && pairp(tail(as_)))) { None } else { (if (pairp(head(as_)) &&
        al_eq(head(head(as_)), sym("var")) &&
        (xa_be_leaf_iv_ckey(cfg, nth(1, head(as_))) == qk)) { nth(1, as_) } else { (if (pairp(nth(1, as_)) &&
        al_eq(head(nth(1, as_)), sym("var")) &&
        (xa_be_leaf_iv_ckey(cfg, nth(1, nth(1, as_))) == qk)) { head(as_) } else { None }) }) });
    if other.is_none() {
        None
    } else if al_truthy(&(xa_be_leaf_iv_immw(other))) {
        let c = head(xa_be_leaf_iv_immw(other));
        if ((c >= 0) && ((!al_truthy(&(valp))) || (al_mod(c, 8) == 0))) {
            cons(sym("imm"), c)
        } else {
            None
        }
    } else if (pairp(other) && al_eq(head(other), sym("var")) && (xa_be_leaf_iv_oty(cfg, other) == "i64")) {
        let k = xa_be_leaf_iv_ckey(cfg, nth(1, other));
        if al_truthy(&(xa_be_leaf_iv_invariant_p(cfg, idom, h, other, pass))) {
            cons(sym("var"), k)
        } else if (k == qk) {
            None
        } else {
            cons(sym("latch"), cons(lb, nth(1, other)))
        }
    } else {
        None
    }
}

pub fn xa_be_leaf_iv_qstep(cfg: Val, idom: Val, h: Val, pass: Val, backs: Val, j: Val, qk: Val, valp: Val, prev: Val, prev_lbs: Val) -> Val {
    if backs.is_none() {
        prev
    } else {
        let bk = head(backs);
        let lb = head(bk);
        let st = xa_be_leaf_iv_qstep_one(cfg, idom, h, pass, lb, nth(j, nth(2, bk)), qk, valp);
        if st.is_none() {
            None
        } else if prev.is_none() {
            xa_be_leaf_iv_qstep(cfg, idom, h, pass, tail(backs), j, qk, valp, (if al_eq(head(st), sym("latch")) { cons(sym("latches"), vec![tail(st)]) } else { st }), vec![lb])
        } else if ((!(al_eq(head(prev), sym("latches")))) && (prev == st)) {
            xa_be_leaf_iv_qstep(cfg, idom, h, pass, tail(backs), j, qk, valp, prev, cons(lb, prev_lbs))
        } else if al_eq(head(prev), sym("latches")) {
            let p1 = (if al_eq(head(st), sym("latch")) { tail(st) } else { cons(lb, st) });
            xa_be_leaf_iv_qstep(cfg, idom, h, pass, tail(backs), j, qk, valp, cons(sym("latches"), cons(p1, tail(prev))), None)
        } else {
            let p0 = (if al_eq(head(st), sym("latch")) { tail(st) } else { cons(lb, st) });
            xa_be_leaf_iv_qstep(cfg, idom, h, pass, tail(backs), j, qk, valp, cons(sym("latches"), cons(p0, xa_air_opt_kd_add_ref_aliases(prev_lbs, prev, None))), None)
        }
    }
}

/// Index of the header parameter whose congruence key is xk, or nil.
pub fn xa_be_leaf_iv_phi_idx(cfg: Val, ps: Val, xk: Val, i: Val) -> Val {
    if ps.is_none() {
        None
    } else if (xa_be_leaf_iv_ckey(cfg, xa_air_v_param_name(head(ps))) == xk) {
        i
    } else {
        xa_be_leaf_iv_phi_idx(cfg, tail(ps), xk, al_wrap((i + 1)))
    }
}

/// True when every element of xs satisfies the sign of `pos-p`.
pub fn xa_be_leaf_iv_all_sign_p(xs: Val, pos_p: Val) -> Val {
    if xs.is_none() {
        true
    } else if al_truthy(&((if al_truthy(&(pos_p)) { (head(xs) > 0) } else { (head(xs) < 0) }))) {
        xa_be_leaf_iv_all_sign_p(tail(xs), pos_p)
    } else {
        None
    }
}

/// True when every element of xs equals x.
pub fn xa_be_leaf_iv_all_eq_p(xs: Val, x: Val) -> Val {
    if xs.is_none() {
        true
    } else if (head(xs) == x) {
        xa_be_leaf_iv_all_eq_p(tail(xs), x)
    } else {
        None
    }
}

/// Loop invariance of bound operand o at header h: an immediate, a key defined outside the loop (not dominated by h),
/// or a pass-through parameter of h.
pub fn xa_be_leaf_iv_invariant_p(cfg: Val, idom: Val, h: Val, o: Val, pass_names: Val) -> Val {
    if (pairp(o) && al_eq(head(o), sym("imm-i"))) {
        true
    } else if (pairp(o) && al_eq(head(o), sym("var"))) {
        let k = xa_be_leaf_iv_ckey(cfg, nth(1, o));
        let d = xa_be_leaf_iv_def_blk(cfg, k);
        if al_truthy(&(xa_be_x64_leaf_in_p(k, pass_names))) {
            true
        } else if (d >= 0) {
            (!(al_truthy(&(xa_be_leaf_iv_dom_p(idom, h, d)))))
        } else {
            (if (h > 0) { xa_be_leaf_iv_entry_param_p(cfg, k) } else { None })
        }
    } else {
        None
    }
}

/// True when name k is a function (entry-block) parameter.
pub fn xa_be_leaf_iv_entry_param_p(cfg: Val, k: Val) -> Val {
    xa_be_x64_leaf_in_p(
        k,
        xa_be_x64_leaf_names(xa_air_blk_params(xa_air_v_blk_at(cfg.get("blks"), 0)), None)
    )
}

/// Names of the pass-through parameters of header params ps.
pub fn xa_be_leaf_iv_pass_names(ps: Val, backs: Val, j: Val, acc: Val) -> Val {
    if ps.is_none() {
        acc
    } else if al_truthy(&(xa_be_leaf_iv_pass_p(backs, j, xa_air_v_param_name(head(ps))))) {
        xa_be_leaf_iv_pass_names(tail(ps), backs, al_wrap((j + 1)), cons(xa_air_v_param_name(head(ps)), acc))
    } else {
        xa_be_leaf_iv_pass_names(tail(ps), backs, al_wrap((j + 1)), acc)
    }
}

/// Collect rule (g) parameters `(j qname step-spec valp)` of header params ps (`i64` or `val`, not the loop word itself).
pub fn xa_be_leaf_iv_gparams(cfg: Val, idom: Val, h: Val, pass: Val, ps: Val, backs: Val, j: Val, phi_j: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else {
        let p = head(ps);
        let pn = xa_air_v_param_name(p);
        let pty = xa_air_v_param_type(p).to_string();
        let valp = (pty == "val");
        let ok = if (!(j == phi_j)) {
            if (!(al_truthy(&(xa_be_x64_leaf_in_p(pn, pass))))) {
                (if al_truthy(&(valp)) { valp } else { (pty == "i64") })
            } else {
                None
            }
        } else {
            None
        };
        let sp = if al_truthy(&(ok)) {
            xa_be_leaf_iv_qstep(cfg, idom, h, pass, backs, j, xa_be_leaf_iv_ckey(cfg, pn), valp, None, None)
        } else {
            None
        };
        xa_be_leaf_iv_gparams(cfg, idom, h, pass, tail(ps), backs, al_wrap((j + 1)), phi_j, (if sp.is_none() { acc } else { cons(vec![j, pn, sp, valp], acc) }))
    }
}

/// Swap an ordered compare opcode when flipping operand order (`B op X` -> `X op' B`).
pub fn xa_be_leaf_iv_flip_cmp(op: Val) -> Val {
    if (op == "l.lt") {
        "l.gt"
    } else if (op == "l.le") {
        "l.ge"
    } else if (op == "l.gt") {
        "l.lt"
    } else if (op == "l.ge") {
        "l.le"
    } else {
        ""
    }
}

/// Match operand o as a non-pass-through header parameter `(j xk csh coff)`: direct phi `(j k nil 0)`, `-O2`
/// unboxed-IV scaled form `(l.shl phi (imm-i 3))` `(ju ku t 0)`, or constant-offset `(l.add|l.sub X (imm-i c))`
/// `(ja ka nil c)` / `(ja ka nil -c)` (chunked buffer loops `(<= (+ i k) n)`).
pub fn xa_be_leaf_iv_hdr_phi(cfg: Val, ps: Val, pass: Val, o: Val) -> Val {
    if (pairp(o) && al_eq(head(o), sym("var"))) {
        let v = nth(1, o);
        let k = xa_be_leaf_iv_ckey(cfg, v);
        let j = xa_be_leaf_iv_phi_idx(cfg, ps, k, 0);
        if (al_truthy(&(j)) &&
            (!(al_truthy(&(xa_be_x64_leaf_in_p(xa_air_v_param_name(nth(j, ps)), pass)))))) {
            vec![j, k, None, 0]
        } else {
            let si = xa_be_leaf_iv_def(cfg, v);
            let sop = (if al_truthy(&(si)) { xa_air_inst_op(si).to_string() } else { "" });
            let sas = if (al_truthy(&(si)) && (xa_be_leaf_iv_ty(cfg, v) == "i64")) {
                xa_air_inst_args(si)
            } else {
                None
            };
            if ((sop == "l.shl") &&
                pairp(sas) &&
                pairp(tail(sas)) &&
                pairp(head(sas)) &&
                al_eq(head(head(sas)), sym("var")) &&
                (xa_be_leaf_iv_shcnt(nth(1, sas)) == 3)) {
                let ku = xa_be_leaf_iv_ckey(cfg, nth(1, head(sas)));
                let ju = xa_be_leaf_iv_phi_idx(cfg, ps, ku, 0);
                if (al_truthy(&(ju)) &&
                    ((xa_air_v_param_type(nth(ju, ps))).to_string() == "i64") &&
                    (!(al_truthy(&(xa_be_x64_leaf_in_p(xa_air_v_param_name(nth(ju, ps)), pass)))))) {
                    vec![ju, ku, true, 0]
                } else {
                    None
                }
            } else if (((sop == "l.add") || (sop == "l.sub")) && pairp(sas) && pairp(tail(sas))) {
                xa_be_leaf_iv_hdr_off(cfg, ps, pass, sop, head(sas), nth(1, sas))
            } else {
                None
            }
        }
    } else {
        None
    }
}

/// Match constant-offset `(l.add|l.sub X (imm-i c))` (either order for `l.add`) against header phi list ps.
pub fn xa_be_leaf_iv_hdr_off(cfg: Val, ps: Val, pass: Val, op: Val, a: Val, b: Val) -> Val {
    let wb = xa_be_leaf_iv_immw(b);
    let wa = (if (wb.is_none() && (op == "l.add")) { xa_be_leaf_iv_immw(a) } else { None });
    let vo = (if al_truthy(&(wb)) { a } else { (if al_truthy(&(wa)) { b } else { None }) });
    let c = (if al_truthy(&(wb)) { (if (op == "l.sub") { (0 - head(wb)) } else { head(wb) }) } else { (if al_truthy(&(wa)) { head(wa) } else { None }) });
    let k = if (al_truthy(&(c)) && pairp(vo) && al_eq(head(vo), sym("var"))) {
        xa_be_leaf_iv_ckey(cfg, nth(1, vo))
    } else {
        None
    };
    let j = (if al_truthy(&(k)) { xa_be_leaf_iv_phi_idx(cfg, ps, k, 0) } else { None });
    if (al_truthy(&(j)) &&
        (!(al_truthy(&(xa_be_x64_leaf_in_p(xa_air_v_param_name(nth(j, ps)), pass)))))) {
        vec![j, k, None, c]
    } else {
        None
    }
}

/// Rule (f)/(g) shape match of header h: a map of the loop description, or a map with only "backs"/"pass" when the
/// counted-loop rule is unmatched (its parameters then widen). Accepts `(op X B)`, `(op (l.shl X 3) B)`,
/// `(op (l.add|l.sub X c) B)`, and symmetric forms.
pub fn xa_be_leaf_iv_match_loop(cfg: Val, idom: Val, h: Val, backs: Val, ents: Val) -> Val {
    let blk = xa_air_v_blk_at(cfg.get("blks"), h);
    let ps = xa_air_blk_params(blk);
    let pass = xa_be_leaf_iv_pass_names(ps, backs, 0, None);
    let base = map_put(map_put(map_put(HashMap::new(), "backs", backs), "ents", ents), "pass", pass);
    let tm = xa_air_blk_term(blk);
    let ta = xa_air_term_args(tm);
    let cv = if ((xa_air_term_op(tm).to_string() == "br") &&
            pairp(ta) &&
            pairp(head(ta)) &&
            al_eq(head(head(ta)), sym("var"))) {
        nth(1, head(ta))
    } else {
        None
    };
    let ci = (if al_truthy(&(cv)) { xa_be_leaf_iv_def(cfg, cv) } else { None });
    let op0 = (if al_truthy(&(ci)) { xa_air_inst_op(ci).to_string() } else { "" });
    let as_ = (if al_truthy(&(ci)) { xa_air_inst_args(ci) } else { None });
    let ord_p = (
        ((op0 == "l.lt") || ((op0 == "l.le") || ((op0 == "l.gt") || (op0 == "l.ge")))) &&
        (
            pairp(as_) &&
            (
                pairp(tail(as_)) &&
                ((xa_be_leaf_iv_oty(cfg, head(as_)) == "i64") && (xa_be_leaf_iv_oty(cfg, nth(1, as_)) == "i64"))
            )
        )
    );
    let m0 = (if al_truthy(&(ord_p)) { xa_be_leaf_iv_hdr_phi(cfg, ps, pass, head(as_)) } else { None });
    let m1 = if (al_truthy(&(ord_p)) && m0.is_none()) {
        xa_be_leaf_iv_hdr_phi(cfg, ps, pass, nth(1, as_))
    } else {
        None
    };
    let flip = (m0.is_none() && (!m1.is_none()));
    let mh = (if al_truthy(&(flip)) { m1 } else { m0 });
    let op = (if al_truthy(&(flip)) { xa_be_leaf_iv_flip_cmp(op0) } else { op0 });
    let j = (if al_truthy(&(mh)) { nth(0, mh) } else { None });
    let xk = (if al_truthy(&(mh)) { nth(1, mh) } else { None });
    let csh = (if al_truthy(&(mh)) { nth(2, mh) } else { None });
    let coff = (if al_truthy(&(mh)) { nth(3, mh) } else { 0 });
    let bop = if al_truthy(&(ord_p)) {
        (if al_truthy(&(flip)) { head(as_) } else { nth(1, as_) })
    } else {
        None
    };
    let pn = (if al_truthy(&(j)) { xa_air_v_param_name(nth(j, ps)) } else { None });
    let valp = (if al_truthy(&(j)) { ((xa_air_v_param_type(nth(j, ps))).to_string() == "val") } else { None });
    let sr = (if al_truthy(&(j)) { xa_be_leaf_iv_steps(cfg, backs, j, xk, valp, None, None) } else { None });
    let steps = (if al_truthy(&(sr)) { head(sr) } else { None });
    let shl3 = (if al_truthy(&(sr)) { tail(sr) } else { None });
    let inc = (if al_truthy(&(steps)) { xa_be_leaf_iv_all_sign_p(steps, true) } else { None });
    let dec = (if al_truthy(&(steps)) { xa_be_leaf_iv_all_sign_p(steps, None) } else { None });
    let slot = (if steps.is_none() { None } else { (if al_truthy(&(inc)) { (if ((op == "l.lt") || (op == "l.le")) { 1 } else { 2 }) } else { (if al_truthy(&(dec)) { (if ((op == "l.gt") || (op == "l.ge")) { 1 } else { 2 }) } else { None }) }) });
    let strict = if al_truthy(&(inc)) {
        ((op == "l.lt") || (op == "l.ge"))
    } else {
        ((op == "l.gt") || (op == "l.le"))
    };
    let cref = if al_truthy(&(slot)) {
        xa_be_leaf_iv_slot_ref(xa_be_leaf_iv_succs(cfg, h), slot)
    } else {
        None
    };
    let c = (if al_truthy(&(cref)) { nth(1, cref) } else { None });
    if (al_truthy(&(c)) &&
        (xa_list_len(xa_be_leaf_iv_preds(cfg, c)) == 1) &&
        (xa_list_len(backs) > 0) &&
        al_truthy(&(xa_be_leaf_iv_backs_dom_p(idom, c, backs))) &&
        al_truthy(&(xa_be_leaf_iv_invariant_p(cfg, idom, h, bop, pass))) &&
        (!(al_truthy(&(xa_be_x64_leaf_in_p(pn, pass)))))) {
        xa_be_leaf_iv_puts(base, vec![
            "f",
            true,
            "j",
            j,
            "pn",
            pn,
            "xk",
            xk,
            "bop",
            bop,
            "slot",
            slot,
            "strict",
            strict,
            "inc",
            inc,
            "steps",
            steps,
            "shl3",
            shl3,
            "csh",
            csh,
            "coff",
            coff,
            "valp",
            valp,
            "c",
            c,
            "g",
            if (al_truthy(&(inc)) && al_truthy(&(xa_be_leaf_iv_all_eq_p(steps, head(steps))))) {
                xa_be_leaf_iv_gparams(cfg, idom, h, pass, ps, backs, 0, j, None)
            } else {
                None
            }
        ])
    } else {
        base
    }
}

/// The successor ref of slot k.
pub fn xa_be_leaf_iv_slot_ref(rs: Val, k: Val) -> Val {
    if rs.is_none() {
        None
    } else if (nth(0, head(rs)) == k) {
        head(rs)
    } else {
        xa_be_leaf_iv_slot_ref(tail(rs), k)
    }
}

/// True when block c dominates every backedge source.
pub fn xa_be_leaf_iv_backs_dom_p(idom: Val, c: Val, backs: Val) -> Val {
    if backs.is_none() {
        true
    } else if al_truthy(&(xa_be_leaf_iv_dom_p(idom, c, head(head(backs))))) {
        xa_be_leaf_iv_backs_dom_p(idom, c, tail(backs))
    } else {
        None
    }
}

/// Map every loop header (a block with a backedge predecessor) to its loop description.
pub fn xa_be_leaf_iv_loops(cfg: Val, rpo: Val, idom: Val, acc: Val) -> Val {
    if rpo.is_none() {
        acc
    } else {
        let h = head(rpo);
        let sp = xa_be_leaf_iv_split_preds(xa_be_leaf_iv_preds(cfg, h), h, idom, None, None, None);
        xa_be_leaf_iv_loops(cfg, tail(rpo), idom, if head(sp).is_none() {
            acc
        } else {
            map_put(acc, h, xa_be_leaf_iv_match_loop(cfg, idom, h, head(sp), tail(sp)))
        })
    }
}

/// Hull of a list of AVs ('bot when empty).
pub fn xa_be_leaf_iv_hull(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        xa_be_leaf_iv_hull(tail(xs), xa_be_leaf_iv_join(acc, head(xs)))
    }
}

/// Join of a list of b1 constants: the common constant, or nil.
pub fn xa_be_leaf_iv_b1_join(xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if head(xs).is_none() {
        None
    } else if al_truthy(&(xa_be_leaf_iv_all_same_p(tail(xs), head(xs)))) {
        head(xs)
    } else {
        None
    }
}

pub fn xa_be_leaf_iv_all_same_p(xs: Val, x: Val) -> Val {
    if xs.is_none() {
        true
    } else if al_eq(head(xs), x) {
        xa_be_leaf_iv_all_same_p(tail(xs), x)
    } else {
        None
    }
}

/// Feasible incoming refs for worklist visits reading cached `st["eenv"][p]` in O(1) (falling back to live edge-env);
/// the independent post-fixpoint checker `xa-be-leaf-iv-chk-blk` still invokes live `xa-be-leaf-iv-feasible`.
// local
fn xa_be_leaf_iv_feasible_cached(st: Val, ps: Val, reach: Val, eem: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else {
        let r = head(ps);
        let p = nth(0, r);
        let slot = nth(1, r);
        let e = if (!reach.contains_key(p)) {
            sym("bot")
        } else {
            {
                let ee = (if eem.contains_key(p) { eem.get(p) } else { None });
                if ee.is_none() {
                    xa_be_leaf_iv_edge_env(st, p, slot)
                } else if pairp(tail(ee)) {
                    if (slot == 1) {
                        head(ee)
                    } else {
                        head(tail(ee))
                    }
                } else {
                    head(ee)
                }
            }
        };
        xa_be_leaf_iv_feasible_cached(st, tail(ps), reach, eem, (if al_eq(e, sym("bot")) { acc } else { cons(vec![p, slot, nth(2, r), e], acc) }))
    }
}

/// Feasible incoming refs of block b: `(p slot args env)` for every reached predecessor whose edge is not 'bot.
pub fn xa_be_leaf_iv_feasible(st: Val, ps: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else {
        let r = head(ps);
        let e = if st.get("reach").contains_key(nth(0, r)) {
            xa_be_leaf_iv_edge_env(st, nth(0, r), nth(1, r))
        } else {
            sym("bot")
        };
        xa_be_leaf_iv_feasible(st, tail(ps), (if al_eq(e, sym("bot")) { acc } else { cons(vec![nth(0, r), nth(1, r), nth(2, r), e], acc) }))
    }
}

/// Contribution of argument a (to a parameter of type pty) evaluated at the end of its predecessor under env e.
pub fn xa_be_leaf_iv_contrib(st: Val, pty: Val, a: Val, e: Val) -> Val {
    if (pty == "b1") {
        xa_be_leaf_iv_b1_of(st, a)
    } else {
        xa_be_leaf_iv_opv_env(st, e, a)
    }
}

/// Contributions at parameter position j from refs rs.
pub fn xa_be_leaf_iv_contribs(st: Val, rs: Val, j: Val, pty: Val, acc: Val) -> Val {
    if rs.is_none() {
        reverse(acc)
    } else {
        xa_be_leaf_iv_contribs(st, tail(rs), j, pty, cons(xa_be_leaf_iv_contrib(st, pty, nth(j, nth(2, head(rs))), nth(3, head(rs))), acc))
    }
}

/// Synthetic entry-edge seed of function parameter pn (Section 3.3): its representation-tag seed, top otherwise.
pub fn xa_be_leaf_iv_seed_of(st: Val, pn: Val, pty: Val) -> Val {
    let sd = st.get("seeds");
    if (pty == "b1") {
        None
    } else if (sd.contains_key(pn) && (!sd.get(pn).is_none())) {
        sd.get(pn)
    } else {
        xa_be_leaf_iv_top()
    }
}

/// Rule (f) closed form at header h from entry-side hull `eh` of the loop word and bound AV bv:
/// `(hdr cont cont-bot xmax ilo)` or nil when the overflow precondition fails (rule unmatched).
pub fn xa_be_leaf_iv_closed_f(lp: Val, eh: Val, bv: Val) -> Val {
    let steps = lp.get("steps");
    let shl3 = lp.get("shl3");
    let csh = lp.get("csh");
    let coff0 = lp.get("coff");
    let coff = (if numberp(coff0) { coff0 } else { 0 });
    let zs = xa_be_leaf_iv_steps_z8_p(steps);
    let zx = if (!al_truthy(&(shl3))) {
        (if al_truthy(&(xa_be_leaf_iv_z(eh))) { zs } else { None })
    } else {
        None
    };
    let zb = xa_be_leaf_iv_z(bv);
    let ilo = xa_be_leaf_iv_lo(eh);
    let ihi = xa_be_leaf_iv_hi(eh);
    let smin = xa_be_leaf_iv_smin();
    let smax = xa_be_leaf_iv_smax();
    if (al_truthy(&(lp.get("valp"))) && (!al_truthy(&(zx)))) {
        None
    } else if (al_truthy(&(csh)) && (((8 * ilo) < smin) || ((8 * ihi) > smax))) {
        None
    } else if ((!(coff == 0)) && (((ilo + coff) < smin) || ((ihi + coff) > smax))) {
        None
    } else if al_truthy(&(lp.get("inc"))) {
        let smx = xa_be_leaf_iv_list_max(steps);
        let bhi = xa_be_leaf_iv_hi(bv);
        let xmax = (if al_truthy(&(csh)) { xa_be_leaf_iv_fdiv((if al_truthy(&(lp.get("strict"))) { (bhi - 1) } else { bhi }), 8) } else { (if (!al_truthy(&(lp.get("strict")))) { (bhi - coff) } else { (if (al_truthy(&(zx)) && al_truthy(&(zb)) && (al_mod(coff, 8) == 0)) { ((bhi - 8) - coff) } else { ((bhi - 1) - coff) }) }) });
        let hhi = xa_be_leaf_iv_max(ihi, (xmax + smx));
        let coff_ok = ((coff == 0) || (((ilo + coff) >= smin) && ((hhi + coff) <= smax)));
        let sh_ok = (if al_truthy(&(csh)) { (((8 * ilo) >= smin) && ((8 * hhi) <= smax)) } else { (if al_truthy(&(shl3)) { (((8 * ilo) >= smin) && ((8 * (xmax + smx)) <= smax)) } else { true }) });
        if (xmax < ilo) {
            vec![xa_be_leaf_iv_sv(true, ilo, ihi, zx), sym("bot"), true, xmax, ilo]
        } else if (al_truthy(&(coff_ok)) && al_truthy(&(sh_ok)) && ((xmax + smx) <= smax)) {
            vec![xa_be_leaf_iv_sv(true, ilo, hhi, zx), xa_be_leaf_iv_sv(true, ilo, xmax, zx), None, xmax, ilo]
        } else {
            None
        }
    } else {
        let smn = xa_be_leaf_iv_list_min(steps);
        let blo = xa_be_leaf_iv_lo(bv);
        let xmin = (if al_truthy(&(csh)) { xa_be_leaf_iv_fdiv((blo + (if al_truthy(&(lp.get("strict"))) { 8 } else { 7 })), 8) } else { (if (!al_truthy(&(lp.get("strict")))) { (blo - coff) } else { (if (al_truthy(&(zx)) && al_truthy(&(zb)) && (al_mod(coff, 8) == 0)) { ((blo + 8) - coff) } else { ((blo + 1) - coff) }) }) });
        let hlo = xa_be_leaf_iv_min(ilo, (xmin + smn));
        let coff_ok = ((coff == 0) || (((hlo + coff) >= smin) && ((ihi + coff) <= smax)));
        let sh_ok = (if al_truthy(&(csh)) { (((8 * hlo) >= smin) && ((8 * ihi) <= smax)) } else { (if al_truthy(&(shl3)) { (((8 * (xmin + smn)) >= smin) && ((8 * ihi) <= smax)) } else { true }) });
        if (xmin > ihi) {
            vec![xa_be_leaf_iv_sv(true, ilo, ihi, zx), sym("bot"), true, xmin, ihi]
        } else if (al_truthy(&(coff_ok)) && al_truthy(&(sh_ok)) && ((xmin + smn) >= smin)) {
            vec![xa_be_leaf_iv_sv(true, hlo, ihi, zx), xa_be_leaf_iv_sv(true, xmin, ihi, zx), None, xmin, ihi]
        } else {
            None
        }
    }
}

/// True when every step is a multiple of 8.
pub fn xa_be_leaf_iv_steps_z8_p(xs: Val) -> Val {
    if xs.is_none() {
        true
    } else if (al_mod(head(xs), 8) == 0) {
        xa_be_leaf_iv_steps_z8_p(tail(xs))
    } else {
        None
    }
}

pub fn xa_be_leaf_iv_list_max(xs: Val) -> Val {
    xa_be_leaf_iv_list_ext(tail(xs), head(xs), true)
}

pub fn xa_be_leaf_iv_list_ext(xs: Val, acc: Val, max_p: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        xa_be_leaf_iv_list_ext(tail(xs), if al_truthy(&(max_p)) {
            xa_be_leaf_iv_max(acc, head(xs))
        } else {
            xa_be_leaf_iv_min(acc, head(xs))
        }, max_p)
    }
}

pub fn xa_be_leaf_iv_list_min(xs: Val) -> Val {
    xa_be_leaf_iv_list_ext(tail(xs), head(xs), None)
}

/// Rule (g) closed form of a lockstep `i64` parameter with entry hull qh, step c, loop step s, and rule (f) result fr:
/// `(hdr . cont)`, or nil when `qhi + c*(T + 1)` leaves the signed word (q then widens).
/// Rule (g) closed form for lockstep parameter with entry hull `qh`, non-negative step AV `cav` (`valp` requires Z),
/// loop step `s > 0`, and matched rule (f) result `fr`: `(hdr . cont)` or nil.
pub fn xa_be_leaf_iv_closed_g(qh: Val, cav: Val, valp: Val, s: Val, fr: Val) -> Val {
    let clo = xa_be_leaf_iv_lo(cav);
    let chi = xa_be_leaf_iv_hi(cav);
    let zq = (if al_truthy(&(xa_be_leaf_iv_z(qh))) { xa_be_leaf_iv_z(cav) } else { None });
    let qlo = xa_be_leaf_iv_lo(qh);
    let qhi = xa_be_leaf_iv_hi(qh);
    if ((clo < 0) || (al_truthy(&(valp)) && (!al_truthy(&(zq))))) {
        None
    } else if al_truthy(&(nth(2, fr))) {
        cons(xa_be_leaf_iv_sv(true, qlo, qhi, zq), sym("bot"))
    } else {
        let tt = xa_be_leaf_iv_fdiv((nth(3, fr) - nth(4, fr)), s);
        let top1 = (qhi + (chi * (tt + 1)));
        if (top1 <= xa_be_leaf_iv_smax()) {
            cons(xa_be_leaf_iv_sv(true, qlo, top1, zq), xa_be_leaf_iv_sv(true, qlo, (qhi + (chi * tt)), zq))
        } else {
            None
        }
    }
}

/// Entry refinement map of block b: single feasible ref's edge env, acyclic diamond join merged over idom, else idom.
/// O(1) fast-path: if any feasible incoming edge has `eenv == base` (unrefined relative to idom), the join is `base`.
pub fn xa_be_leaf_iv_blk_env(st: Val, b: Val, frs: Val) -> Val {
    if (b == 0) {
        HashMap::new()
    } else if (pairp(frs) && tail(frs).is_none()) {
        nth(3, head(frs))
    } else {
        let idom = st.get("idom");
        let base = (if idom.contains_key(b) { xa_be_leaf_iv_env(st, idom.get(b)) } else { HashMap::new() });
        if (pairp(frs) &&
            (!(al_eq(nth(3, head(frs)), base))) &&
            (!(al_truthy(&(xa_be_leaf_iv_has_back_or_base_p(idom, b, frs, base)))))) {
            xa_be_leaf_iv_env_jmerge(nth(3, head(frs)), tail(frs), base)
        } else {
            base
        }
    }
}

pub fn xa_be_leaf_iv_has_back_or_base_p(idom: Val, b: Val, frs: Val, base: Val) -> Val {
    if frs.is_none() {
        None
    } else if ((nth(1, head(frs)) == 0) ||
        al_eq(nth(3, head(frs)), base) ||
        al_truthy(&(xa_be_leaf_iv_dom_p(idom, b, nth(0, head(frs)))))) {
        true
    } else {
        xa_be_leaf_iv_has_back_or_base_p(idom, b, tail(frs), base)
    }
}

pub fn xa_be_leaf_iv_env_jmerge(e0: Val, rest: Val, base: Val) -> Val {
    if ((!mapp(e0)) || (e0.len() == 0)) {
        base
    } else if rest.is_none() {
        xa_be_leaf_iv_env_jks(e0, base, map_keys(e0), base, true)
    } else {
        xa_be_leaf_iv_env_jmerge(if mapp(nth(3, head(rest))) {
            xa_be_leaf_iv_env_jks(e0, nth(3, head(rest)), map_keys(e0), HashMap::new(), None)
        } else {
            HashMap::new()
        }, tail(rest), base)
    }
}

pub fn xa_be_leaf_iv_env_jks(a: Val, b: Val, ks: Val, acc: Val, meet_p: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        let k = head(ks);
        xa_be_leaf_iv_env_jks(a, b, tail(ks), (if al_truthy(&(meet_p)) { {
            let m = (if acc.contains_key(k) { xa_be_leaf_iv_meet(acc.get(k), a.get(k)) } else { a.get(k) });
            if al_eq(m, sym("bot")) {
                acc
            } else {
                map_put(acc, k, m)
            }
        } } else { (if b.contains_key(k) { map_put(acc, k, xa_be_leaf_iv_join(a.get(k), b.get(k))) } else { acc }) }), meet_p)
    }
}

/// Refs among frs whose source is NOT dominated by header h (entry-side contributions).
pub fn xa_be_leaf_iv_ents(st: Val, h: Val, frs: Val, acc: Val) -> Val {
    if frs.is_none() {
        reverse(acc)
    } else if al_truthy(&(xa_be_leaf_iv_dom_p(st.get("idom"), h, nth(0, head(frs))))) {
        xa_be_leaf_iv_ents(st, h, tail(frs), acc)
    } else {
        xa_be_leaf_iv_ents(st, h, tail(frs), cons(head(frs), acc))
    }
}

/// Parameter results of block b: `(plist efacts)` where plist holds `(name type kind value)` (kind 'join / 'cf /
/// 'widen) and efacts is nil or `(slot . refmap-or-bot)` for a matched counted loop's continuation edge.
pub fn xa_be_leaf_iv_params_eval(st: Val, b: Val, frs: Val, env: Val) -> Val {
    let cfg = st.get("cfg");
    let ps = xa_air_blk_params(xa_air_v_blk_at(cfg.get("blks"), b));
    let lps = st.get("loops");
    let lp = (if (lps.contains_key(b) && (!st.get("um").contains_key(b))) { lps.get(b) } else { None });
    let ents = (if al_truthy(&(lp)) { xa_be_leaf_iv_ents(st, b, frs, None) } else { frs });
    let fp = (if al_truthy(&(lp)) { lp.get("f") } else { None });
    let j0 = (if al_truthy(&(fp)) { lp.get("j") } else { -1 });
    let eh = if al_truthy(&(fp)) {
        xa_be_leaf_iv_hull(xa_be_leaf_iv_pcontribs(st, b, ents, j0, ps), sym("bot"))
    } else {
        sym("bot")
    };
    let fr = if (al_truthy(&(fp)) && (!(al_eq(eh, sym("bot"))))) {
        xa_be_leaf_iv_closed_f(lp, eh, xa_be_leaf_iv_opv_env(st, env, lp.get("bop")))
    } else {
        None
    };
    let gs = if al_truthy(&(fr)) {
        xa_be_leaf_iv_gvals(st, b, ents, env, ps, lp, fr, lp.get("g"), None)
    } else {
        None
    };
    vec![
        xa_be_leaf_iv_plist(st, b, frs, ents, ps, ps, 0, lp, fr, gs, None),
        if al_truthy(&(fr)) {
            cons(
                lp.get("slot"),
                if al_truthy(&(nth(2, fr))) {
                    sym("bot")
                } else {
                    xa_be_leaf_iv_gfacts(cfg, gs, xa_be_leaf_iv_shl3_facts(cfg, b, lp, nth(1, fr), map_put(HashMap::new(), lp.get("xk"), nth(1, fr))))
                }
            )
        } else {
            None
        }
    ]
}

/// Propagate exact 8x continuation-edge bounds onto any header-defined `i64` `(l.shl xk (i 3))` when rule (f)
/// proved `shl3` overflow-free (`smin <= 8 * cont-lo <= 8 * cont-hi <= smax`).
// local
fn xa_be_leaf_iv_shl3_facts(cfg: Val, b: Val, lp: Val, cont: Val, m: Val) -> Val {
    if (!(al_truthy(&(lp.get("shl3"))) && vecp(cont))) {
        m
    } else {
        let lo8 = (8 * xa_be_leaf_iv_lo(cont));
        let hi8 = (8 * xa_be_leaf_iv_hi(cont));
        if ((lo8 < xa_be_leaf_iv_smin()) || (hi8 > xa_be_leaf_iv_smax())) {
            m
        } else {
            let insts = xa_air_blk_insts(xa_air_v_blk_at(cfg.get("blks"), b));
            let av8 = xa_be_leaf_iv_sv(true, lo8, hi8, true);
            xa_be_leaf_iv_shl3_insts(cfg, insts, 0, xa_air_v_ninsts(insts), lp.get("xk"), av8, m)
        }
    }
}

/// Scan header instructions `insts[i..n)` for `(l.shl xk (i 3))` definitions to refine on the continuation edge.
// local
fn xa_be_leaf_iv_shl3_insts(cfg: Val, insts: Val, i: Val, n: Val, xk: Val, av8: Val, m: Val) -> Val {
    if (i >= n) {
        m
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let ds = xa_air_inst_dsts(ins);
        let as_ = xa_air_inst_args(ins);
        let m1 = if ((xa_air_inst_op(ins).to_string() == "l.shl") &&
                pairp(ds) &&
                tail(ds).is_none() &&
                (xa_air_v_param_type(head(ds)).to_string() == "i64") &&
                pairp(as_) &&
                pairp(tail(as_)) &&
                pairp(head(as_)) &&
                al_eq(head(head(as_)), sym("var")) &&
                (xa_be_leaf_iv_ckey(cfg, nth(1, head(as_))) == xk) &&
                (xa_be_leaf_iv_shcnt(nth(1, as_)) == 3)) {
            map_put(m, xa_be_leaf_iv_ckey(cfg, xa_air_v_dst_name(head(ds))), av8)
        } else {
            m
        };
        xa_be_leaf_iv_shl3_insts(cfg, insts, al_wrap((i + 1)), n, xk, av8, m1)
    }
}

/// Contributions at parameter j of block b from refs rs, plus the synthetic entry edge when b is the entry block.
pub fn xa_be_leaf_iv_pcontribs(st: Val, b: Val, rs: Val, j: Val, ps: Val) -> Val {
    let p = nth(j, ps);
    let pty = xa_air_v_param_type(p).to_string();
    let cs = xa_be_leaf_iv_contribs(st, rs, j, pty, None);
    if (b == 0) {
        cons(xa_be_leaf_iv_seed_of(st, xa_air_v_param_name(p), pty), cs)
    } else {
        cs
    }
}

/// Hull of step AVs across all latch entries `ps` (`(lb . sv-or-spec)`), or nil when any latch is unreachable yet.
pub fn xa_be_leaf_iv_gstep_latches(st: Val, env: Val, ps: Val, acc: Val) -> Val {
    if ps.is_none() {
        if al_eq(acc, sym("bot")) {
            None
        } else {
            acc
        }
    } else {
        let it = head(ps);
        let lb = head(it);
        let sv = tail(it);
        if (!st.get("reach").contains_key(lb)) {
            None
        } else {
            let av = (if stringp(sv) { xa_be_leaf_iv_opv_env(st, xa_be_leaf_iv_env(st, lb), vec![sym("var"), sv]) } else { (if (pairp(sv) && al_eq(head(sv), sym("imm"))) { xa_be_leaf_iv_const(tail(sv)) } else { (if (pairp(sv) && al_eq(head(sv), sym("var"))) { xa_be_leaf_iv_opv_env(st, env, vec![sym("var"), tail(sv)]) } else { xa_be_leaf_iv_top() }) }) });
            xa_be_leaf_iv_gstep_latches(st, env, tail(ps), xa_be_leaf_iv_join(acc, av))
        }
    }
}

/// Rule (g) values `(j qname hdr cont)` of the lockstep parameters gl whose closed form exists.
pub fn xa_be_leaf_iv_gvals(st: Val, b: Val, ents: Val, env: Val, ps: Val, lp: Val, fr: Val, gl: Val, acc: Val) -> Val {
    if gl.is_none() {
        reverse(acc)
    } else {
        let g = head(gl);
        let sp = nth(2, g);
        let cav = (if al_eq(head(sp), sym("imm")) { xa_be_leaf_iv_const(tail(sp)) } else { (if al_eq(head(sp), sym("var")) { xa_be_leaf_iv_opv_env(st, env, vec![sym("var"), tail(sp)]) } else { (if al_eq(head(sp), sym("latches")) { xa_be_leaf_iv_gstep_latches(st, env, tail(sp), sym("bot")) } else { None }) }) });
        let qh = xa_be_leaf_iv_hull(xa_be_leaf_iv_pcontribs(st, b, ents, nth(0, g), ps), sym("bot"));
        let cg = if (cav.is_none() || al_eq(qh, sym("bot"))) {
            None
        } else {
            xa_be_leaf_iv_closed_g(qh, cav, nth(3, g), head(lp.get("steps")), fr)
        };
        xa_be_leaf_iv_gvals(st, b, ents, env, ps, lp, fr, tail(gl), (if cg.is_none() { acc } else { cons(vec![nth(0, g), nth(1, g), head(cg), tail(cg)], acc) }))
    }
}

/// Add each rule (g) continuation fact to refinement map m.
pub fn xa_be_leaf_iv_gfacts(cfg: Val, gs: Val, m: Val) -> Val {
    if gs.is_none() {
        m
    } else {
        xa_be_leaf_iv_gfacts(cfg, tail(gs), map_put(m, xa_be_leaf_iv_ckey(cfg, nth(1, head(gs))), nth(3, head(gs))))
    }
}

/// Rule (g) entry for parameter index j, or nil.
pub fn xa_be_leaf_iv_gfind(gs: Val, j: Val) -> Val {
    if gs.is_none() {
        None
    } else if (nth(0, head(gs)) == j) {
        head(gs)
    } else {
        xa_be_leaf_iv_gfind(tail(gs), j)
    }
}

/// Per-parameter results in order (aps is the full parameter list, ps its unvisited tail at index j).
pub fn xa_be_leaf_iv_plist(st: Val, b: Val, frs: Val, ents: Val, aps: Val, ps: Val, j: Val, lp: Val, fr: Val, gs: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else {
        let p = head(ps);
        let pn = xa_air_v_param_name(p);
        let pty = xa_air_v_param_type(p).to_string();
        let g = xa_be_leaf_iv_gfind(gs, j);
        let r = (if (pty == "b1") { vec![sym("join"), xa_be_leaf_iv_b1_join(xa_be_leaf_iv_pcontribs(st, b, frs, j, aps))] } else { (if (al_truthy(&(fr)) && (j == lp.get("j"))) { vec![sym("cf"), nth(0, fr)] } else { (if al_truthy(&(g)) { vec![sym("cf"), nth(2, g)] } else { (if (al_truthy(&(lp)) && al_truthy(&(xa_be_x64_leaf_in_p(pn, lp.get("pass"))))) { vec![sym("join"), xa_be_leaf_iv_hull(xa_be_leaf_iv_pcontribs(st, b, ents, j, aps), sym("bot"))] } else { (if al_truthy(&(lp)) { vec![sym("widen"), xa_be_leaf_iv_hull(xa_be_leaf_iv_pcontribs(st, b, frs, j, aps), sym("bot"))] } else { vec![sym("join"), xa_be_leaf_iv_hull(xa_be_leaf_iv_pcontribs(st, b, frs, j, aps), sym("bot"))] }) }) }) }) });
        xa_be_leaf_iv_plist(st, b, frs, ents, aps, tail(ps), al_wrap((j + 1)), lp, fr, gs, cons(vec![pn, pty, nth(0, r), nth(1, r)], acc))
    }
}

/// Widening-with-thresholds helper: scan all integer comparisons against `ckey(pn)` for tightest constant threshold.
pub fn xa_be_leaf_iv_thresh(cfg: Val, pn: Val, tgt: Val, up_p: Val) -> Val {
    let b = xa_be_leaf_iv_thr(cfg, cfg.get("blks"), 0, 0, xa_be_leaf_iv_ckey(cfg, pn), tgt, up_p, None);
    if b.is_none() {
        if al_truthy(&(up_p)) {
            xa_be_leaf_iv_smax()
        } else {
            xa_be_leaf_iv_smin()
        }
    } else {
        b
    }
}

pub fn xa_be_leaf_iv_thr(cfg: Val, bs: Val, i: Val, k: Val, ck: Val, tgt: Val, up_p: Val, best: Val) -> Val {
    if (i >= xa_air_v_nblks(bs)) {
        best
    } else {
        let is = xa_air_blk_insts(xa_air_v_blk_at(bs, i));
        if (k >= xa_air_v_ninsts(is)) {
            xa_be_leaf_iv_thr(cfg, bs, al_wrap((i + 1)), 0, ck, tgt, up_p, best)
        } else {
            let ins = xa_air_v_inst_at(is, k);
            let as_ = if al_truthy(&(xa_be_leaf_iv_cmp_op_p(xa_air_inst_op(ins).to_string()))) {
                xa_air_inst_args(ins)
            } else {
                None
            };
            let a0 = (if (pairp(as_) && pairp(tail(as_))) { head(as_) } else { None });
            let a1 = (if al_truthy(&(a0)) { nth(1, as_) } else { None });
            let c = (if (pairp(a0) &&
                al_eq(head(a0), sym("var")) &&
                (xa_be_leaf_iv_ckey(cfg, nth(1, a0)) == ck) &&
                pairp(a1) &&
                al_eq(head(a1), sym("imm-i"))) { nth(1, a1) } else { (if (pairp(a1) &&
                al_eq(head(a1), sym("var")) &&
                (xa_be_leaf_iv_ckey(cfg, nth(1, a1)) == ck) &&
                pairp(a0) &&
                al_eq(head(a0), sym("imm-i"))) { nth(1, a0) } else { None }) });
            let nb = (if c.is_none() { best } else { (if (al_truthy(&(up_p)) && (c >= tgt) && (best.is_none() || (c < best))) { c } else { (if ((!al_truthy(&(up_p))) && (c <= tgt) && (best.is_none() || (c > best))) { c } else { best }) }) });
            xa_be_leaf_iv_thr(cfg, bs, i, al_wrap((k + 1)), ck, tgt, up_p, nb)
        }
    }
}

/// Store one block parameter result under the per-SSA widening budget (Neon R4-3): at most 4 `(S, U)` growths per
/// round (a 5th is absorbing top), unmatched loop-header parameters widen still-growing bounds after 2 visits.
/// Returns `(st . changed-p)`.
pub fn xa_be_leaf_iv_put_param(st: Val, pe: Val) -> Val {
    let pn = nth(0, pe);
    let pty = nth(1, pe);
    let kind = nth(2, pe);
    let val = nth(3, pe);
    if (pty == "b1") {
        let bc = st.get("bc");
        let old = (if bc.contains_key(pn) { bc.get(pn) } else { sym("none") });
        let v = (if al_eq(old, sym("none")) { val } else { (if al_eq(old, val) { val } else { None }) });
        cons(map_put(st, "bc", map_put(bc, pn, v)), (!(al_eq(old, v))))
    } else {
        let vals = st.get("vals");
        let old = (if vals.contains_key(pn) { vals.get(pn) } else { sym("bot") });
        let nv = (if al_eq(val, sym("bot")) { xa_be_leaf_iv_top() } else { val });
        let v0 = (if al_eq(kind, sym("cf")) { nv } else { xa_be_leaf_iv_join(old, nv) });
        let sug = (
            (!(al_eq(old, sym("bot")))) &&
            (!(al_truthy(&(xa_be_leaf_iv_leq(xa_be_leaf_iv_norm(xa_be_leaf_iv_lo(v0), xa_be_leaf_iv_hi(v0), xa_be_leaf_iv_ulo(v0), xa_be_leaf_iv_uhi(v0), None), xa_be_leaf_iv_norm(xa_be_leaf_iv_lo(old), xa_be_leaf_iv_hi(old), xa_be_leaf_iv_ulo(old), xa_be_leaf_iv_uhi(old), None))))))
        );
        let gm = st.get("grow");
        let gn = (if al_truthy(&(sug)) { al_wrap(((if gm.contains_key(pn) { gm.get(pn) } else { 0 }) + 1)) } else { (if gm.contains_key(pn) { gm.get(pn) } else { 0 }) });
        let vm = st.get("vis");
        let vn = al_wrap(((if vm.contains_key(pn) { vm.get(pn) } else { 0 }) + 1));
        let v = (if (gn > 4) { xa_be_leaf_iv_top() } else { (if (al_eq(kind, sym("widen")) && al_truthy(&(sug)) && (gn > 1)) { if al_truthy(&(xa_be_leaf_iv_z(v0))) {
            {
                let cfg = st.get("cfg");
                let wlo = (if (!(xa_be_leaf_iv_lo(v0) < xa_be_leaf_iv_lo(old))) { xa_be_leaf_iv_lo(old) } else { (if (gn == 2) { xa_be_leaf_iv_thresh(cfg, pn, xa_be_leaf_iv_lo(v0), None) } else { xa_be_leaf_iv_smin() }) });
                let whi = (if (!(xa_be_leaf_iv_hi(v0) > xa_be_leaf_iv_hi(old))) { xa_be_leaf_iv_hi(old) } else { (if (gn == 2) { xa_be_leaf_iv_thresh(cfg, pn, xa_be_leaf_iv_hi(v0), true) } else { xa_be_leaf_iv_smax() }) });
                xa_be_leaf_iv_sv(true, wlo, whi, true)
            }
        } else {
            xa_be_leaf_iv_norm(xa_be_leaf_iv_smin(), xa_be_leaf_iv_smax(), 0, xa_be_leaf_iv_umax(), None)
        } } else { v0 }) });
        cons(
            map_put(map_put(map_put(st, "vals", map_put(vals, pn, v)), "grow", map_put(gm, pn, gn)), "vis", map_put(vm, pn, vn)),
            (!((!(al_eq(old, sym("bot")))) && al_truthy(&(xa_be_leaf_iv_eqv(v, old)))))
        )
    }
}

/// Store all parameter results; `(st . changed-keys)`.
pub fn xa_be_leaf_iv_put_params(st: Val, pl: Val, chg: Val) -> Val {
    if pl.is_none() {
        cons(st, chg)
    } else {
        let r = xa_be_leaf_iv_put_param(st, head(pl));
        xa_be_leaf_iv_put_params(head(r), tail(pl), (if al_truthy(&(tail(r))) { cons(nth(0, head(pl)), chg) } else { chg }))
    }
}

/// Store instruction facts monotonically (AVs join, a b1 constant that changes becomes unknown); `(st . changed-keys)`.
pub fn xa_be_leaf_iv_put_facts(st: Val, fs: Val, chg: Val) -> Val {
    if fs.is_none() {
        cons(st, chg)
    } else {
        let f = head(fs);
        if al_eq(nth(0, f), sym("bc")) {
            let k = nth(1, f);
            let bc = st.get("bc");
            let old = (if bc.contains_key(k) { bc.get(k) } else { sym("none") });
            let v = (if al_eq(old, sym("none")) { nth(2, f) } else { (if al_eq(old, nth(2, f)) { old } else { None }) });
            if ((!(al_eq(old, sym("none")))) && al_eq(old, v)) {
                xa_be_leaf_iv_put_facts(st, tail(fs), chg)
            } else {
                xa_be_leaf_iv_put_facts(map_put(st, "bc", map_put(bc, k, v)), tail(fs), cons(k, chg))
            }
        } else {
            let k = nth(1, f);
            let vals = st.get("vals");
            let old = (if vals.contains_key(k) { vals.get(k) } else { sym("bot") });
            let v = (if al_eq(old, sym("bot")) { nth(2, f) } else { xa_be_leaf_iv_join(old, nth(2, f)) });
            if ((!(al_eq(old, sym("bot")))) && al_truthy(&(xa_be_leaf_iv_eqv(v, old)))) {
                xa_be_leaf_iv_put_facts(st, tail(fs), chg)
            } else {
                xa_be_leaf_iv_put_facts(map_put(st, "vals", map_put(vals, k, v)), tail(fs), cons(k, chg))
            }
        }
    }
}

/// Evaluate and store instructions i..n-1 of a block under env; `(st . changed-keys)`.
pub fn xa_be_leaf_iv_put_insts(st: Val, env: Val, insts: Val, i: Val, n: Val, chg: Val) -> Val {
    if (i >= n) {
        cons(st, chg)
    } else {
        let r = xa_be_leaf_iv_put_facts(st, xa_be_leaf_iv_inst_eval(st, env, xa_air_v_inst_at(insts, i)), chg);
        xa_be_leaf_iv_put_insts(head(r), env, insts, al_wrap((i + 1)), n, tail(r))
    }
}

/// Equality of two refinement maps (or 'bot).
pub fn xa_be_leaf_iv_env_eq(a: Val, b: Val) -> Val {
    if (al_eq(a, sym("bot")) || al_eq(b, sym("bot"))) {
        al_eq(a, b)
    } else if (a.is_none() || b.is_none()) {
        (a.is_none() && b.is_none())
    } else if (!(a.len() == b.len())) {
        None
    } else {
        xa_be_leaf_iv_env_eq_ks(a, b, map_keys(a))
    }
}

pub fn xa_be_leaf_iv_env_eq_ks(a: Val, b: Val, ks: Val) -> Val {
    if ks.is_none() {
        true
    } else if (b.contains_key(head(ks)) && al_truthy(&(xa_be_leaf_iv_eqv(a.get(head(ks)), b.get(head(ks)))))) {
        xa_be_leaf_iv_env_eq_ks(a, b, tail(ks))
    } else {
        None
    }
}

/// Merge entry `env` with edge refinement `rf` and close under block `b`'s checked implications.
// local
fn xa_be_leaf_iv_rf_to_eenv(st: Val, b: Val, env: Val, rf: Val) -> Val {
    let e0 = xa_be_leaf_iv_env_merge(env, rf);
    if al_eq(e0, sym("bot")) {
        sym("bot")
    } else {
        xa_be_leaf_iv_apply_imp(st, b, e0)
    }
}

/// Published outgoing edge-env list for block b (computes `br-info` once for both `br` arms).
pub fn xa_be_leaf_iv_out_eenvs(st: Val, b: Val) -> Val {
    let cfg = st.get("cfg");
    let tm = xa_air_blk_term(xa_air_v_blk_at(cfg.get("blks"), b));
    if (xa_air_term_op(tm).to_string() == "br") {
        let bi = xa_be_leaf_iv_br_info(st, b);
        let env = xa_be_leaf_iv_env(st, b);
        vec![
            xa_be_leaf_iv_rf_to_eenv(st, b, env, nth(1, bi)),
            xa_be_leaf_iv_rf_to_eenv(st, b, env, nth(2, bi))
        ]
    } else if pairp(xa_be_leaf_iv_succs(cfg, b)) {
        vec![xa_be_leaf_iv_rf_to_eenv(st, b, xa_be_leaf_iv_env(st, b), HashMap::new())]
    } else {
        None
    }
}

pub fn xa_be_leaf_iv_eenvs_eq(a: Val, b: Val) -> Val {
    if (a.is_none() && b.is_none()) {
        true
    } else if (a.is_none() || b.is_none()) {
        None
    } else if al_truthy(&(xa_be_leaf_iv_env_eq(head(a), head(b)))) {
        xa_be_leaf_iv_eenvs_eq(tail(a), tail(b))
    } else {
        None
    }
}

/// Visit block b: recompute its env, parameters (joins, closed forms, budget), instruction facts, counted-loop
/// continuation facts, and outgoing edge-envs. Returns `(st . blocks-to-enqueue)`.
pub fn xa_be_leaf_iv_visit(st: Val, b: Val) -> Val {
    let cfg = st.get("cfg");
    let frs = xa_be_leaf_iv_feasible_cached(st, xa_be_leaf_iv_preds(cfg, b), st.get("reach"), st.get("eenv"), None);
    if ((!(b == 0)) && frs.is_none()) {
        cons(st, None)
    } else {
        let first = (!st.get("reach").contains_key(b));
        let env = xa_be_leaf_iv_blk_env(st, b, frs);
        let env_chg = if al_truthy(&(first)) {
            first
        } else {
            (!(al_truthy(&(xa_be_leaf_iv_env_eq(env, xa_be_leaf_iv_env(st, b))))))
        };
        let imp1 = xa_be_leaf_iv_blk_imp(st, b, frs, env);
        let imp_chg = if al_truthy(&(first)) {
            first
        } else {
            (!(al_truthy(&(xa_be_leaf_iv_imp_eq(imp1, xa_be_leaf_iv_imp_of(st, b))))))
        };
        let st0a = (if al_truthy(&(first)) { map_put(st, "reach", map_put(st.get("reach"), b, true)) } else { st });
        let st0b = if al_truthy(&(env_chg)) {
            map_put(st0a, "env", map_put(st0a.get("env"), b, env))
        } else {
            st0a
        };
        let st1 = if al_truthy(&(imp_chg)) {
            map_put(st0b, "imp", map_put(st0b.get("imp"), b, imp1))
        } else {
            st0b
        };
        let pe = xa_be_leaf_iv_params_eval(st1, b, frs, env);
        let r2 = xa_be_leaf_iv_put_params(st1, nth(0, pe), None);
        let efk = if al_truthy(&(nth(1, pe))) {
            concat(b.to_string(), ":", (head(nth(1, pe))).to_string())
        } else {
            None
        };
        let ef0 = head(r2).get("ef");
        let stale = xa_be_leaf_iv_ef_stale(ef0, b, efk);
        let ef = xa_be_leaf_iv_ef_drop(ef0, stale);
        let ef_chg = if pairp(stale) {
            true
        } else {
            if al_truthy(&(efk)) {
                (
                    (!ef.contains_key(efk)) ||
                    (!(al_truthy(&(xa_be_leaf_iv_env_eq(ef.get(efk), tail(nth(1, pe)))))))
                )
            } else {
                None
            }
        };
        let st3 = map_put(head(r2), "ef", (if al_truthy(&(efk)) { map_put(ef, efk, tail(nth(1, pe))) } else { ef }));
        let insts = xa_air_blk_insts(xa_air_v_blk_at(cfg.get("blks"), b));
        let r4 = xa_be_leaf_iv_put_insts(st3, env, insts, 0, xa_air_v_ninsts(insts), None);
        let st4 = head(r4);
        let ee = xa_be_leaf_iv_out_eenvs(st4, b);
        let eem = st4.get("eenv");
        let ee_chg = if al_truthy(&(first)) {
            first
        } else {
            ((!eem.contains_key(b)) || (!(al_truthy(&(xa_be_leaf_iv_eenvs_eq(ee, eem.get(b)))))))
        };
        let st5 = (if al_truthy(&(ee_chg)) { map_put(st4, "eenv", map_put(eem, b, ee)) } else { st4 });
        let ck = xa_append_fast(tail(r2), tail(r4));
        if (al_truthy(&(first)) ||
            al_truthy(&(env_chg)) ||
            al_truthy(&(imp_chg)) ||
            al_truthy(&(ef_chg)) ||
            al_truthy(&(ee_chg)) ||
            pairp(ck)) {
            cons(st5, xa_be_leaf_iv_dependents_ck(st5, b, ck))
        } else {
            cons(st5, None)
        }
    }
}

/// Keys of the continuation-edge facts `b:1` / `b:2` stored in ef for header b other than efk (the slot the current
/// visit matched, nil when rule (f) is unmatched or its closed form failed): every such fact is stale and must go.
pub fn xa_be_leaf_iv_ef_stale(ef: Val, b: Val, efk: Val) -> Val {
    let k1 = concat(b.to_string(), ":1");
    let k2 = concat(b.to_string(), ":2");
    xa_append_fast(
        (if (ef.contains_key(k1) && (!(k1 == efk))) { vec![k1] } else { None }),
        (if (ef.contains_key(k2) && (!(k2 == efk))) { vec![k2] } else { None })
    )
}

/// ef without the keys ks.
pub fn xa_be_leaf_iv_ef_drop(ef: Val, ks: Val) -> Val {
    if ks.is_none() {
        ef
    } else {
        xa_be_leaf_iv_ef_drop(map_del(ef, head(ks)), tail(ks))
    }
}

/// Blocks to revisit after block b changed: CFG successors, dominator children (inheriting env/imp from b), readers
/// of only the keys `ck` whose stored `vals`/`bc` entry actually changed (preventing O(V^2) wakeups from unchanged
/// `l.val.bits`/`h.refine` aliases), and the blocks into which some edge forwards such a key defined outside the edge's
/// source (`ktgts`): that source (a latch forwarding rotated header parameters, `(jump h b a)`, a preheader forwarding an
/// outer parameter) has no state of its own that changes, so it would otherwise never re-queue the target, leaving the
/// stored state short of a fixpoint.
pub fn xa_be_leaf_iv_dependents_ck(st: Val, b: Val, ck: Val) -> Val {
    let cfg = st.get("cfg");
    let s1 = xa_be_leaf_iv_ref_tgts(xa_be_leaf_iv_succs(cfg, b), None);
    let s2 = if ck.is_none() {
        s1
    } else {
        xa_be_leaf_iv_arg_tgts(st, ck, xa_be_leaf_iv_readers(st, ck, s1))
    };
    let kids = st.get("kids");
    xa_append_fast((if kids.contains_key(b) { kids.get(b) } else { None }), s2)
}

/// acc plus every block indexed (`ktgts`) under a key of ck (changed keys are canonical: parameters by name, facts by
/// their destination, and alias instructions record no facts).
pub fn xa_be_leaf_iv_arg_tgts(st: Val, ck: Val, acc: Val) -> Val {
    let kt = st.get("ktgts");
    if (kt.len() == 0) {
        acc
    } else {
        xa_be_leaf_iv_arg_tgts_k(kt, ck, acc)
    }
}

pub fn xa_be_leaf_iv_arg_tgts_k(kt: Val, ck: Val, acc: Val) -> Val {
    if ck.is_none() {
        acc
    } else {
        xa_be_leaf_iv_arg_tgts_k(kt, tail(ck), (if kt.contains_key(head(ck)) { xa_append_fast(kt.get(head(ck)), acc) } else { acc }))
    }
}

/// Nonlocal edge-forwarding index: for every reachable block t with parameters (in RPO rpo, positions pos) and every
/// reachable incoming edge (src slot args), each `var` argument whose congruence key k (`xa-be-leaf-iv-ckey`, so
/// `h.refine` / `l.val.bits` aliases share their source's key) is defined outside src maps k to t. A value defined in
/// src changes only with src's own facts, whose change re-queues src's successors; a nonlocal value (a dominator's,
/// an outer loop header's parameter, a body value forwarded by a separate latch, a rotated header parameter) can grow
/// while src's own state stays unchanged, so t must be re-queued directly. A back edge passing a parameter straight
/// back into its own slot adds nothing and is skipped.
pub fn xa_be_leaf_iv_ktgts(cfg: Val, pos: Val, rpo: Val, acc: Val) -> Val {
    if rpo.is_none() {
        acc
    } else {
        let tb = head(rpo);
        let ps = xa_air_blk_params(xa_air_v_blk_at(cfg.get("blks"), tb));
        xa_be_leaf_iv_ktgts(cfg, pos, tail(rpo), if ps.is_none() {
            acc
        } else {
            xa_be_leaf_iv_ktgts_rs(cfg, pos, tb, ps, xa_be_leaf_iv_preds(cfg, tb), acc)
        })
    }
}

pub fn xa_be_leaf_iv_ktgts_rs(cfg: Val, pos: Val, tb: Val, ps: Val, rs: Val, acc: Val) -> Val {
    if rs.is_none() {
        acc
    } else if pos.contains_key(nth(0, head(rs))) {
        xa_be_leaf_iv_ktgts_rs(cfg, pos, tb, ps, tail(rs), xa_be_leaf_iv_ktgts_as(cfg, nth(0, head(rs)), tb, nth(2, head(rs)), ps, acc))
    } else {
        xa_be_leaf_iv_ktgts_rs(cfg, pos, tb, ps, tail(rs), acc)
    }
}

pub fn xa_be_leaf_iv_ktgts_as(cfg: Val, src: Val, tb: Val, as_: Val, ps: Val, acc: Val) -> Val {
    if (as_.is_none() || ps.is_none()) {
        acc
    } else {
        let o = head(as_);
        let k = if (pairp(o) && al_eq(head(o), sym("var")) && stringp(nth(1, o))) {
            xa_be_leaf_iv_ckey(cfg, nth(1, o))
        } else {
            None
        };
        let d = (if al_truthy(&(k)) { xa_be_leaf_iv_def_blk(cfg, k) } else { src });
        let cur = (if (al_truthy(&(k)) && acc.contains_key(k)) { acc.get(k) } else { None });
        let add = if al_truthy(&(k)) {
            (
                (!(d == src)) &&
                ((!((d == tb) && (k == xa_air_v_param_name(head(ps))))) && (!(pairp(cur) && (head(cur) == tb))))
            )
        } else {
            None
        };
        xa_be_leaf_iv_ktgts_as(cfg, src, tb, tail(as_), tail(ps), (if al_truthy(&(add)) { map_put(acc, k, cons(tb, cur)) } else { acc }))
    }
}

/// Targets of successor refs rs.
pub fn xa_be_leaf_iv_ref_tgts(rs: Val, acc: Val) -> Val {
    if rs.is_none() {
        acc
    } else {
        xa_be_leaf_iv_ref_tgts(tail(rs), cons(nth(1, head(rs)), acc))
    }
}

/// Blocks reading any name congruent (same key) to a name of nms (including blocks whose `imp` map mentions key k).
pub fn xa_be_leaf_iv_readers(st: Val, nms: Val, acc: Val) -> Val {
    if nms.is_none() {
        acc
    } else {
        let ku = st.get("kuses");
        let k = xa_be_leaf_iv_ckey(st.get("cfg"), head(nms));
        let a1 = xa_append_fast((if ku.contains_key(k) { ku.get(k) } else { None }), acc);
        let a2 = if (al_truthy(&(xa_be_x64_leaf_in_p(k, st.get("imp-ns")))) ||
                al_truthy(&(xa_be_x64_leaf_in_p(k, st.get("imp-ps"))))) {
            xa_be_leaf_iv_imp_readers(st.get("imp"), map_keys(st.get("imp")), k, a1)
        } else {
            a1
        };
        xa_be_leaf_iv_readers(st, tail(nms), a2)
    }
}

pub fn xa_be_leaf_iv_imp_readers(imp: Val, bs: Val, k: Val, acc: Val) -> Val {
    if bs.is_none() {
        acc
    } else {
        let im = imp.get(head(bs));
        xa_be_leaf_iv_imp_readers(imp, tail(bs), k, if ((im.len() > 0) && al_truthy(&(xa_be_leaf_iv_imp_mentions_p(im, map_keys(im), k)))) {
            cons(head(bs), acc)
        } else {
            acc
        })
    }
}

pub fn xa_be_leaf_iv_imp_mentions_p(im: Val, ks: Val, k: Val) -> Val {
    if ks.is_none() {
        None
    } else if ((head(ks) == k) || al_truthy(&(xa_be_x64_leaf_in_p(k, im.get(head(ks)))))) {
        true
    } else {
        xa_be_leaf_iv_imp_mentions_p(im, tail(ks), k)
    }
}

/// Insert the blocks of bs into the RPO-sorted, deduplicated worklist wl.
pub fn xa_be_leaf_iv_wl_add(wl: Val, bs: Val, pos: Val) -> Val {
    if bs.is_none() {
        wl
    } else {
        xa_be_leaf_iv_wl_add(xa_be_leaf_iv_wl_ins(wl, head(bs), pos), tail(bs), pos)
    }
}

pub fn xa_be_leaf_iv_wl_ins(wl: Val, b: Val, pos: Val) -> Val {
    xa_be_leaf_iv_wl_ins_acc(wl, b, pos, None)
}

pub fn xa_be_leaf_iv_wl_ins_acc(wl: Val, b: Val, pos: Val, acc: Val) -> Val {
    if (!pos.contains_key(b)) {
        xa_rev_prepend(acc, wl)
    } else if wl.is_none() {
        reverse(cons(b, acc))
    } else if (head(wl) == b) {
        xa_rev_prepend(acc, wl)
    } else if (pos.get(b) < pos.get(head(wl))) {
        xa_rev_prepend(acc, cons(b, wl))
    } else {
        xa_be_leaf_iv_wl_ins_acc(tail(wl), b, pos, cons(head(wl), acc))
    }
}

/// Deduplicated worklist that always pops the earliest queued block in RPO, hard-capped at `fuel` visits
/// (reaching the cap is an implementation fault: 'fail declines cloning).
pub fn xa_be_leaf_iv_wl(st: Val, wl: Val, fuel: Val) -> Val {
    if wl.is_none() {
        st
    } else if (fuel <= 0) {
        sym("fail")
    } else {
        let r = xa_be_leaf_iv_visit(st, head(wl));
        xa_be_leaf_iv_wl(head(r), xa_be_leaf_iv_wl_add(tail(wl), tail(r), st.get("pos")), al_wrap((fuel - 1)))
    }
}

/// True when every key of the stored env `se` is refined at least as tightly by the recomputed env `re`.
pub fn xa_be_leaf_iv_env_sound_p(re: Val, se: Val, ks: Val) -> Val {
    if ks.is_none() {
        true
    } else if al_eq(re, sym("bot")) {
        true
    } else if (re.contains_key(head(ks)) &&
        al_truthy(&(xa_be_leaf_iv_leq(re.get(head(ks)), se.get(head(ks)))))) {
        xa_be_leaf_iv_env_sound_p(re, se, tail(ks))
    } else {
        None
    }
}

/// True when every AV of xs is contained in stored AV s.
pub fn xa_be_leaf_iv_all_leq_p(xs: Val, s: Val) -> Val {
    if xs.is_none() {
        true
    } else if al_truthy(&(xa_be_leaf_iv_leq(head(xs), s))) {
        xa_be_leaf_iv_all_leq_p(tail(xs), s)
    } else {
        None
    }
}

/// Check one recomputed parameter result against the stored state (closed forms must equal and contain every latch).
pub fn xa_be_leaf_iv_chk_param(st: Val, b: Val, frs: Val, ents: Val, ps: Val, j: Val, pe: Val) -> Val {
    let pn = nth(0, pe);
    let pty = nth(1, pe);
    let kind = nth(2, pe);
    let val = nth(3, pe);
    if (pty == "b1") {
        let bc = st.get("bc");
        (bc.contains_key(pn) && (bc.get(pn).is_none() || al_eq(bc.get(pn), val)))
    } else {
        let vals = st.get("vals");
        if vals.contains_key(pn) {
            if (!(al_eq(vals.get(pn), sym("bot")))) {
                if al_eq(kind, sym("cf")) {
                    if al_truthy(&(xa_be_leaf_iv_eqv(val, vals.get(pn)))) {
                        xa_be_leaf_iv_all_leq_p(xa_be_leaf_iv_contribs(st, xa_be_leaf_iv_minus_refs(frs, ents), j, pty, None), vals.get(pn))
                    } else {
                        None
                    }
                } else {
                    xa_be_leaf_iv_leq(val, vals.get(pn))
                }
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Refs of frs not in ents (by identity).
pub fn xa_be_leaf_iv_minus_refs(frs: Val, ents: Val) -> Val {
    xa_be_leaf_iv_minus_refs_acc(frs, ents, None)
}

pub fn xa_be_leaf_iv_minus_refs_acc(frs: Val, ents: Val, acc: Val) -> Val {
    if frs.is_none() {
        reverse(acc)
    } else if al_truthy(&(member(head(frs), ents))) {
        xa_be_leaf_iv_minus_refs_acc(tail(frs), ents, acc)
    } else {
        xa_be_leaf_iv_minus_refs_acc(tail(frs), ents, cons(head(frs), acc))
    }
}

/// Check every parameter result of block b.
pub fn xa_be_leaf_iv_chk_params(st: Val, b: Val, frs: Val, ents: Val, ps: Val, j: Val, pl: Val) -> Val {
    if pl.is_none() {
        true
    } else if al_truthy(&(xa_be_leaf_iv_chk_param(st, b, frs, ents, ps, j, head(pl)))) {
        xa_be_leaf_iv_chk_params(st, b, frs, ents, ps, al_wrap((j + 1)), tail(pl))
    } else {
        None
    }
}

/// Check recomputed instruction facts of insts i..n-1 against the stored ones.
pub fn xa_be_leaf_iv_chk_insts(st: Val, env: Val, insts: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        true
    } else if al_truthy(&(xa_be_leaf_iv_chk_facts(st, xa_be_leaf_iv_inst_eval(st, env, xa_air_v_inst_at(insts, i))))) {
        xa_be_leaf_iv_chk_insts(st, env, insts, al_wrap((i + 1)), n)
    } else {
        None
    }
}

pub fn xa_be_leaf_iv_chk_facts(st: Val, fs: Val) -> Val {
    if fs.is_none() {
        true
    } else if al_eq(nth(0, head(fs)), sym("bc")) {
        let bc = st.get("bc");
        let f = head(fs);
        if bc.contains_key(nth(1, f)) {
            if ((bc.get(nth(1, f))).is_none() || al_eq(bc.get(nth(1, f)), nth(2, f))) {
                xa_be_leaf_iv_chk_facts(st, tail(fs))
            } else {
                None
            }
        } else {
            None
        }
    } else {
        let vals = st.get("vals");
        let f = head(fs);
        if vals.contains_key(nth(1, f)) {
            if al_truthy(&(xa_be_leaf_iv_leq(nth(2, f), vals.get(nth(1, f))))) {
                xa_be_leaf_iv_chk_facts(st, tail(fs))
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Checked post-fixpoint for block b (Opus R4-1, Neon R4-1, Sol R3-5): reachability agrees with stored facts, the
/// stored env is sound, every parameter contains each reachable incoming contribution (closed forms equal), counted
/// loop continuation facts equal their closed forms, and every transfer is contained in the stored value.
pub fn xa_be_leaf_iv_chk_blk(st: Val, b: Val) -> Val {
    let cfg = st.get("cfg");
    let frs = xa_be_leaf_iv_feasible(st, xa_be_leaf_iv_preds(cfg, b), None);
    let now = ((b == 0) || pairp(frs));
    let stored = st.get("reach").contains_key(b);
    if (al_truthy(&(now)) && (!al_truthy(&(stored)))) {
        None
    } else if (!al_truthy(&(stored))) {
        true
    } else {
        let env = xa_be_leaf_iv_blk_env(st, b, frs);
        let senv = xa_be_leaf_iv_env(st, b);
        let pe = xa_be_leaf_iv_params_eval(st, b, frs, senv);
        let lps = st.get("loops");
        let lp = (if (lps.contains_key(b) && (!st.get("um").contains_key(b))) { lps.get(b) } else { None });
        let ents = (if al_truthy(&(lp)) { xa_be_leaf_iv_ents(st, b, frs, None) } else { frs });
        let ps = xa_air_blk_params(xa_air_v_blk_at(cfg.get("blks"), b));
        let efk = if al_truthy(&(nth(1, pe))) {
            concat(b.to_string(), ":", (head(nth(1, pe))).to_string())
        } else {
            None
        };
        let insts = xa_air_blk_insts(xa_air_v_blk_at(cfg.get("blks"), b));
        if al_truthy(&(xa_be_leaf_iv_env_sound_p(env, senv, map_keys(senv)))) {
            if al_truthy(&(xa_be_leaf_iv_imp_sound_p(st, b, frs, xa_be_leaf_iv_imp_of(st, b)))) {
                if al_truthy(&(xa_be_leaf_iv_chk_params(st, b, frs, ents, ps, 0, nth(0, pe)))) {
                    if (xa_be_leaf_iv_ef_stale(st.get("ef"), b, efk)).is_none() {
                        if al_truthy(&(if efk.is_none() {
                                true
                            } else {
                                if st.get("ef").contains_key(efk) {
                                    xa_be_leaf_iv_env_eq(st.get("ef").get(efk), tail(nth(1, pe)))
                                } else {
                                    None
                                }
                            })) {
                            xa_be_leaf_iv_chk_insts(st, senv, insts, 0, xa_air_v_ninsts(insts))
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

/// Check every block of the RPO.
pub fn xa_be_leaf_iv_chk_all(st: Val, rpo: Val) -> Val {
    if rpo.is_none() {
        true
    } else if al_truthy(&(xa_be_leaf_iv_chk_blk(st, head(rpo)))) {
        xa_be_leaf_iv_chk_all(st, tail(rpo))
    } else {
        None
    }
}

/// Map every key to the blocks reading any congruent name.
pub fn xa_be_leaf_iv_kuses(cfg: Val, ks: Val, um: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        let k = xa_be_leaf_iv_ckey(cfg, head(ks));
        xa_be_leaf_iv_kuses(cfg, tail(ks), um, map_put(acc, k, xa_append_fast(um.get(head(ks)), (if acc.contains_key(k) { acc.get(k) } else { None }))))
    }
}

/// Map every block to its dominator-tree children.
pub fn xa_be_leaf_iv_kids(rpo: Val, idom: Val, acc: Val) -> Val {
    if rpo.is_none() {
        acc
    } else {
        let b = head(rpo);
        xa_be_leaf_iv_kids(tail(rpo), idom, if (b == 0) {
            acc
        } else {
            map_put(acc, idom.get(b), cons(b, (if acc.contains_key(idom.get(b)) { acc.get(idom.get(b)) } else { None })))
        })
    }
}

/// Total block-parameter count of blks.
pub fn xa_be_leaf_iv_nparams(blks: Val, b: Val, nb: Val, n: Val) -> Val {
    if (b >= nb) {
        n
    } else {
        xa_be_leaf_iv_nparams(blks, al_wrap((b + 1)), nb, al_wrap((n + xa_list_len(xa_air_blk_params(xa_air_v_blk_at(blks, b))))))
    }
}

/// One round of the Section 3.3 abstract interpretation on fn with parameter seeds `seeds` (optional symbol key
/// `'xa-leaf-ro` carries immutable `.rodata` LUT map `ro`): reducibility, deduplicated RPO worklist, checked fixpoint.
pub fn xa_be_leaf_iv_analyze(fn_: Val, seeds: Val) -> Val {
    let ro = if (mapp(seeds) && seeds.contains_key(sym("xa-leaf-ro"))) {
        seeds.get(sym("xa-leaf-ro"))
    } else {
        HashMap::new()
    };
    let seeds1 = if (mapp(seeds) && seeds.contains_key(sym("xa-leaf-ro"))) {
        map_del(seeds, sym("xa-leaf-ro"))
    } else {
        seeds
    };
    let cfg = xa_be_leaf_iv_cfg(fn_);
    if al_eq(cfg, sym("fail")) {
        sym("fail")
    } else {
        let rpo = xa_be_leaf_iv_rpo(cfg);
        let pos = xa_be_leaf_iv_rpo_pos(rpo, 0, HashMap::new());
        let idom = xa_be_leaf_iv_idom(cfg, rpo, pos);
        if (!(al_truthy(&(xa_be_leaf_iv_reducible_p(cfg, rpo, pos, idom))))) {
            sym("fail")
        } else {
            let nb = cfg.get("nb");
            let cap = al_wrap((nb * al_wrap((al_wrap((7 * xa_be_leaf_iv_nparams(cfg.get("blks"), 0, nb, 0))) + 1))));
            let ips = xa_be_leaf_iv_imp_seed_ps(cfg, seeds1);
            let ins = xa_be_leaf_iv_imp_seed_ns(cfg, ips);
            let lps = xa_be_leaf_iv_loops(cfg, rpo, idom, HashMap::new());
            let st0 = xa_be_leaf_iv_puts(HashMap::new(), vec![
                "cfg",
                cfg,
                "rpo",
                rpo,
                "pos",
                pos,
                "idom",
                idom,
                "seeds",
                seeds1,
                "ro",
                (if mapp(ro) { ro } else { HashMap::new() }),
                "loops",
                lps,
                "um",
                HashMap::new(),
                "kuses",
                xa_be_leaf_iv_kuses(cfg, map_keys(cfg.get("uses")), cfg.get("uses"), HashMap::new()),
                "ktgts",
                xa_be_leaf_iv_ktgts(cfg, pos, rpo, HashMap::new()),
                "kids",
                xa_be_leaf_iv_kids(rpo, idom, HashMap::new()),
                "imp-ps",
                ips,
                "imp-ns",
                ins,
                "imp",
                HashMap::new(),
                "vals",
                HashMap::new(),
                "bc",
                HashMap::new(),
                "env",
                HashMap::new(),
                "eenv",
                HashMap::new(),
                "reach",
                HashMap::new(),
                "grow",
                HashMap::new(),
                "vis",
                HashMap::new(),
                "ef",
                HashMap::new()
            ]);
            let st1 = xa_be_leaf_iv_wl(st0, vec![0], cap);
            if (al_eq(st1, sym("fail")) || (!(al_truthy(&(xa_be_leaf_iv_chk_all(st1, rpo)))))) {
                sym("fail")
            } else {
                st1
            }
        }
    }
}

/// True when block b is reachable in analysis state st.
pub fn xa_be_leaf_iv_reached_p(st: Val, b: Val) -> Val {
    st.get("reach").contains_key(b)
}

/// Proven branch decision of reachable block b ('true / 'false / nil): an infeasible or rule (f) 'bot edge is never
/// taken.
pub fn xa_be_leaf_iv_decision(st: Val, b: Val) -> Val {
    if al_truthy(&(xa_be_leaf_iv_reached_p(st, b))) {
        nth(0, xa_be_leaf_iv_br_info(st, b))
    } else {
        None
    }
}

/// Block index of block name nm in analysis state st, or nil.
pub fn xa_be_leaf_iv_bidx(st: Val, nm: Val) -> Val {
    let bi = st.get("cfg").get("bidx");
    if bi.contains_key(nm) {
        bi.get(nm)
    } else {
        None
    }
}

