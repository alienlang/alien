// [Alien pure view (rust) | 24 fns, 0 structs | 3 effectful]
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

/// Classifies a dereferenced value into one of the six supported vector families, or nil otherwise.
// local
fn xaire_vecx_fam(v: Val) -> Option<Symbol> {
    if vecp(v) {
        sym("vec")
    } else if i64_vecp(v) {
        sym("i64")
    } else if f64_vecp(v) {
        sym("f64")
    } else if f32_vecp(v) {
        sym("f32")
    } else if i32_vecp(v) {
        sym("i32")
    } else if u8_vecp(v) {
        sym("u8")
    } else {
        None
    }
}

/// Returns the element count of a classified vector value.
// local
fn xaire_vecx_len(fam: Symbol, v: Val) -> i64 {
    let __xar_case_k = fam;
    if __xar_case_k == sym("vec") {
        v.len()
    } else if __xar_case_k == sym("i64") {
        v.len()
    } else if __xar_case_k == sym("f64") {
        v.len()
    } else if __xar_case_k == sym("f32") {
        v.len()
    } else if __xar_case_k == sym("i32") {
        v.len()
    } else {
        v.len()
    }
}

/// Returns the runtime maximum element count enforced for a vector family.
// local
fn xaire_vecx_max(fam: Symbol) -> i64 {
    let __xar_case_k = fam;
    if __xar_case_k == sym("vec") || __xar_case_k == sym("i64") || __xar_case_k == sym("f64") {
        33554432
    } else if __xar_case_k == sym("f32") || __xar_case_k == sym("i32") {
        134217724
    } else {
        268435456
    }
}

/// Returns a native-style type name for a value (virtual wrapper or host value) in f64 conversion errors.
// local
fn xaire_vecx_type_name(v: Val, mem: XaaeMemMap) -> String {
    let vn = xaire_virtual_type_name(v, mem);
    if (!vn.is_none()) {
        vn
    } else if v.is_none() {
        "nil"
    } else if al_eq(v, true) {
        "bool"
    } else if symbolp(v) {
        "symbol"
    } else if stringp(v) {
        "string"
    } else if vecp(v) {
        "vec"
    } else if i64_vecp(v) {
        "i64-vec"
    } else if f64_vecp(v) {
        "f64-vec"
    } else if f32_vecp(v) {
        "f32-vec"
    } else if i32_vecp(v) {
        "i32-vec"
    } else if u8_vecp(v) {
        "u8-vec"
    } else if mapp(v) {
        "map"
    } else if pairp(v) {
        "pair"
    } else if al_truthy(&(slicep(v))) {
        "slice"
    } else if al_truthy(&(pidp(v))) {
        "pid"
    } else if al_truthy(&(functionp(v))) {
        "function"
    } else {
        "object"
    }
}

/// Tail-recursively copies `cnt` boxed vector slots from `src[s-off..]` into unique `dst[d-off..]`.
// local
// !unique: dst: !vec, -> !vec
fn xaire_vecx_copy_vec(dst: Vec<Val>, src: Vec<Val>, s_off: i64, d_off: i64, cnt: i64) -> Vec<Val> {
    if (cnt <= 0) {
        dst
    } else {
        xaire_vecx_copy_vec(vec_set(dst, d_off, al_vec_ref(src, s_off)), src, al_wrap((s_off + 1)), al_wrap((d_off + 1)), al_wrap((cnt - 1)))
    }
}

/// Tail-recursively copies `cnt` i64-vec lanes from `src[s-off..]` into unique `dst[d-off..]`.
// local
// !unique: dst: !i64-vec, -> !i64-vec
fn xaire_vecx_copy_i64(dst: Vec<i64>, src: Vec<i64>, s_off: i64, d_off: i64, cnt: i64) -> Vec<i64> {
    if (cnt <= 0) {
        dst
    } else {
        xaire_vecx_copy_i64(i64_vec_set(dst, d_off, al_vec_ref(src, s_off)), src, al_wrap((s_off + 1)), al_wrap((d_off + 1)), al_wrap((cnt - 1)))
    }
}

/// Tail-recursively copies `cnt` f64-vec lanes from `src[s-off..]` into unique `dst[d-off..]`.
// local
// !unique: dst: !f64-vec, -> !f64-vec
fn xaire_vecx_copy_f64(dst: Vec<f64>, src: Vec<f64>, s_off: i64, d_off: i64, cnt: i64) -> Vec<f64> {
    if (cnt <= 0) {
        dst
    } else {
        xaire_vecx_copy_f64(f64_vec_set(dst, d_off, al_vec_ref(src, s_off)), src, al_wrap((s_off + 1)), al_wrap((d_off + 1)), al_wrap((cnt - 1)))
    }
}

/// Tail-recursively copies `cnt` f32-vec lanes from `src[s-off..]` into unique `dst[d-off..]`.
// local
// !unique: dst: !f32-vec, -> !f32-vec
fn xaire_vecx_copy_f32(dst: Vec<f32>, src: Vec<f32>, s_off: i64, d_off: i64, cnt: i64) -> Vec<f32> {
    if (cnt <= 0) {
        dst
    } else {
        xaire_vecx_copy_f32(f32_vec_set(dst, d_off, al_vec_ref(src, s_off)), src, al_wrap((s_off + 1)), al_wrap((d_off + 1)), al_wrap((cnt - 1)))
    }
}

/// Tail-recursively copies `cnt` i32-vec lanes from `src[s-off..]` into unique `dst[d-off..]`.
// local
// !unique: dst: !i32-vec, -> !i32-vec
fn xaire_vecx_copy_i32(dst: Vec<i32>, src: Vec<i32>, s_off: i64, d_off: i64, cnt: i64) -> Vec<i32> {
    if (cnt <= 0) {
        dst
    } else {
        xaire_vecx_copy_i32(i32_vec_set(dst, d_off, al_vec_ref(src, s_off)), src, al_wrap((s_off + 1)), al_wrap((d_off + 1)), al_wrap((cnt - 1)))
    }
}

/// Tail-recursively copies `cnt` u8-vec lanes from `src[s-off..]` into unique `dst[d-off..]`.
// local
// !unique: dst: !u8-vec, -> !u8-vec
fn xaire_vecx_copy_u8(dst: Vec<u8>, src: Vec<u8>, s_off: i64, d_off: i64, cnt: i64) -> Vec<u8> {
    if (cnt <= 0) {
        dst
    } else {
        xaire_vecx_copy_u8(u8_vec_set(dst, d_off, al_vec_ref(src, s_off)), src, al_wrap((s_off + 1)), al_wrap((d_off + 1)), al_wrap((cnt - 1)))
    }
}

/// Allocates a fresh vector of `fam` containing `a[0..na)` followed by `b[0..nb)`.
// local
fn xaire_vecx_append_fam(fam: Symbol, a: Val, b: Val, na: i64, nb: i64) -> Val {
    let tot = al_wrap((na + nb));
    let __xar_case_k = fam;
    if __xar_case_k == sym("vec") {
        xaire_vecx_copy_vec(xaire_vecx_copy_vec(vec![None; (tot) as usize], a, 0, 0, na), b, 0, na, nb)
    } else if __xar_case_k == sym("i64") {
        xaire_vecx_copy_i64(xaire_vecx_copy_i64(vec![0; (tot) as usize], a, 0, 0, na), b, 0, na, nb)
    } else if __xar_case_k == sym("f64") {
        xaire_vecx_copy_f64(xaire_vecx_copy_f64(vec![(0.0) as f64; (tot) as usize], a, 0, 0, na), b, 0, na, nb)
    } else if __xar_case_k == sym("f32") {
        xaire_vecx_copy_f32(xaire_vecx_copy_f32(vec![0.0; (tot) as usize], a, 0, 0, na), b, 0, na, nb)
    } else if __xar_case_k == sym("i32") {
        xaire_vecx_copy_i32(xaire_vecx_copy_i32(vec![0; (tot) as usize], a, 0, 0, na), b, 0, na, nb)
    } else {
        xaire_vecx_copy_u8(xaire_vecx_copy_u8(vec![0; (tot) as usize], a, 0, 0, na), b, 0, na, nb)
    }
}

/// Allocates a fresh vector of `fam` containing `v[0..n)` followed by validated element `x`.
// local
fn xaire_vecx_push_fam(fam: Symbol, v: Val, n: i64, x: Val) -> Val {
    let tot = al_wrap((n + 1));
    let __xar_case_k = fam;
    if __xar_case_k == sym("vec") {
        vec_set(xaire_vecx_copy_vec(vec![None; (tot) as usize], v, 0, 0, n), n, x)
    } else if __xar_case_k == sym("i64") {
        i64_vec_set(xaire_vecx_copy_i64(vec![0; (tot) as usize], v, 0, 0, n), n, x)
    } else if __xar_case_k == sym("f64") {
        f64_vec_set(xaire_vecx_copy_f64(vec![(0.0) as f64; (tot) as usize], v, 0, 0, n), n, x)
    } else if __xar_case_k == sym("f32") {
        f32_vec_set(xaire_vecx_copy_f32(vec![0.0; (tot) as usize], v, 0, 0, n), n, x)
    } else if __xar_case_k == sym("i32") {
        i32_vec_set(xaire_vecx_copy_i32(vec![0; (tot) as usize], v, 0, 0, n), n, x)
    } else {
        u8_vec_set(xaire_vecx_copy_u8(vec![0; (tot) as usize], v, 0, 0, n), n, x)
    }
}

/// Allocates a fresh vector of `fam` containing the slice `v[lo..lo+cnt)`.
// local
fn xaire_vecx_sub_fam(fam: Symbol, v: Val, lo: i64, cnt: i64) -> Val {
    let __xar_case_k = fam;
    if __xar_case_k == sym("vec") {
        xaire_vecx_copy_vec(vec![None; (cnt) as usize], v, lo, 0, cnt)
    } else if __xar_case_k == sym("i64") {
        xaire_vecx_copy_i64(vec![0; (cnt) as usize], v, lo, 0, cnt)
    } else if __xar_case_k == sym("f64") {
        xaire_vecx_copy_f64(vec![(0.0) as f64; (cnt) as usize], v, lo, 0, cnt)
    } else if __xar_case_k == sym("f32") {
        xaire_vecx_copy_f32(vec![0.0; (cnt) as usize], v, lo, 0, cnt)
    } else if __xar_case_k == sym("i32") {
        xaire_vecx_copy_i32(vec![0; (cnt) as usize], v, lo, 0, cnt)
    } else {
        xaire_vecx_copy_u8(vec![0; (cnt) as usize], v, lo, 0, cnt)
    }
}

/// Validates an element for `vec-push` according to the family's exact `<k>-set` conversion rules.
// local
fn xaire_vecx_chk_elem(fam: Symbol, raw_x: Val, dgen: XaaeGenSet, agen: XaaeIntMap, mem: XaaeMemMap) -> Val {
    if al_eq(fam, sym("vec")) {
        (true, raw_x)
    } else {
        xaire_ok_star_(
            (x(xaire_packed_deref(raw_x, dgen, agen, mem)))(),
            {
                let __xar_case_k = fam;
                if __xar_case_k == sym("i64") {
                    if ((!al_truthy(&(xaire_raw_p(x)))) &&
                        numberp(x) &&
                        (!f64p(x)) &&
                        (x >= -9223372036854775808) &&
                        (x <= 9223372036854775807)) {
                        (true, x)
                    } else {
                        xaire_trap("type", "Expected integer")
                    }
                } else if __xar_case_k == sym("f64") {
                    if ((!al_truthy(&(xaire_raw_p(x)))) && (f64p(x) || numberp(x))) {
                        (true, x)
                    } else {
                        xaire_trap("type", concat("expected an f64 value, got ", xaire_vecx_type_name(x, mem)))
                    }
                } else if __xar_case_k == sym("f32") {
                    if ((!al_truthy(&(xaire_raw_p(x)))) && (f64p(x) || numberp(x))) {
                        (true, x)
                    } else {
                        xaire_trap("type", "Expected integer")
                    }
                } else if __xar_case_k == sym("i32") {
                    if (al_truthy(&(xaire_raw_p(x))) || (!numberp(x)) || f64p(x)) {
                        xaire_trap("type", "Expected integer")
                    } else if ((x < -2147483648) || (x > 2147483647)) {
                        xaire_trap("type", "i32 element out of range (expected -2147483648..2147483647)")
                    } else {
                        (true, x)
                    }
                } else {
                    if (al_truthy(&(xaire_raw_p(x))) || (!numberp(x)) || f64p(x)) {
                        xaire_trap("type", "Expected integer")
                    } else if ((x < 0) || (x > 255)) {
                        xaire_trap("type", "u8 element out of range (expected 0..255)")
                    } else {
                        (true, x)
                    }
                }
            }
        )
    }
}

/// Requires a tagged 61-bit fixnum index for slicing forms, trapping with Runtime type error otherwise.
// local
fn xaire_vecx_req_fx(v: Val, dgen: XaaeGenSet, agen: XaaeIntMap, mem: XaaeMemMap) -> Val {
    xaire_ok_star_(
        (dv(xaire_packed_deref(v, dgen, agen, mem)))(),
        if ((!al_truthy(&(xaire_raw_p(dv)))) && (!f64p(dv)) && al_truthy(&(xaire_fixnum_p(dv)))) {
            (true, dv)
        } else {
            xaire_trap("type", "Runtime type error")
        }
    )
}

/// Executes `rt_b_vecx_append`: checks arg0 kind, arg1 matching family, and family size limit before copying.
// local
fn xaire_rt_vecx_append(vals: XaaeAnyList, st: XaaeState) -> Val {
    xaire_with_rt_ctx(
        xaire_req_arity(
            2,
            "rt_b_vecx_append",
            vals,
            xaire_ok_star_(
                (a(xaire_packed_deref(nth(0, vals), dgen, agen, mem)))(),
                {
                    let fa = xaire_vecx_fam(a);
                    if fa.is_none() {
                        xaire_trap("type", "Runtime type error")
                    } else {
                        xaire_ok_star_(
                            (b(xaire_packed_deref(nth(1, vals), dgen, agen, mem)))(),
                            {
                                let fb = xaire_vecx_fam(b);
                                if (!(al_eq(fa, fb))) {
                                    xaire_trap("type", "Runtime type error")
                                } else {
                                    let na = xaire_vecx_len(fa, a);
                                    let nb = xaire_vecx_len(fa, b);
                                    if ((na + nb) > xaire_vecx_max(fa)) {
                                        xaire_trap("bounds", "Index out of bounds")
                                    } else {
                                        (true, vec![xaire_wrap_arena(xaire_vecx_append_fam(fa, a, b, na, nb), astk)])
                                    }
                                }
                            }
                        )
                    }
                }
            )
        )
    )
}

/// Executes `rt_b_vecx_push`: checks arg0 kind, element conversion, and family size limit before copying.
// local
fn xaire_rt_vecx_push(vals: XaaeAnyList, st: XaaeState) -> Val {
    xaire_with_rt_ctx(
        xaire_req_arity(
            2,
            "rt_b_vecx_push",
            vals,
            xaire_ok_star_(
                (v(xaire_packed_deref(nth(0, vals), dgen, agen, mem)))(),
                {
                    let fam = xaire_vecx_fam(v);
                    if fam.is_none() {
                        xaire_trap("type", "Runtime type error")
                    } else {
                        xaire_ok_star_(
                            (x(xaire_vecx_chk_elem(fam, nth(1, vals), dgen, agen, mem)))(),
                            {
                                let n = xaire_vecx_len(fam, v);
                                if ((n + 1) > xaire_vecx_max(fam)) {
                                    xaire_trap("bounds", "Index out of bounds")
                                } else {
                                    (true, vec![xaire_wrap_arena(xaire_vecx_push_fam(fam, v, n, x), astk)])
                                }
                            }
                        )
                    }
                }
            )
        )
    )
}

/// Executes `rt_b_vecx_sub`: checks arg0 kind, fixnum lo/hi, and 0 <= lo <= hi <= len before copying.
// local
fn xaire_rt_vecx_sub(vals: XaaeAnyList, st: XaaeState) -> Val {
    xaire_with_rt_ctx(
        xaire_req_arity(
            3,
            "rt_b_vecx_sub",
            vals,
            xaire_ok_star_(
                (v(xaire_packed_deref(nth(0, vals), dgen, agen, mem)))(),
                {
                    let fam = xaire_vecx_fam(v);
                    if fam.is_none() {
                        xaire_trap("type", "Runtime type error")
                    } else {
                        xaire_ok_star_(
                            (lo(xaire_vecx_req_fx(nth(1, vals), dgen, agen, mem)))(hi(xaire_vecx_req_fx(nth(2, vals), dgen, agen, mem))),
                            {
                                let n = xaire_vecx_len(fam, v);
                                if ((lo < 0) || (hi < lo) || (hi > n)) {
                                    xaire_trap("bounds", "Index out of bounds")
                                } else {
                                    (true, vec![xaire_wrap_arena(xaire_vecx_sub_fam(fam, v, lo, al_wrap((hi - lo))), astk)])
                                }
                            }
                        )
                    }
                }
            )
        )
    )
}

/// Executes `rt_b_vecx_take` or `rt_b_vecx_drop`: checks arg0 kind, fixnum k, and 0 <= k <= len before slicing.
// local
fn xaire_rt_vecx_take_drop(is_take: bool, rname: String, vals: XaaeAnyList, st: XaaeState) -> Val {
    xaire_with_rt_ctx(
        xaire_req_arity(
            2,
            rname,
            vals,
            xaire_ok_star_(
                (v(xaire_packed_deref(nth(0, vals), dgen, agen, mem)))(),
                {
                    let fam = xaire_vecx_fam(v);
                    if fam.is_none() {
                        xaire_trap("type", "Runtime type error")
                    } else {
                        xaire_ok_star_(
                            (k(xaire_vecx_req_fx(nth(1, vals), dgen, agen, mem)))(),
                            {
                                let n = xaire_vecx_len(fam, v);
                                if ((k < 0) || (k > n)) {
                                    xaire_trap("bounds", "Index out of bounds")
                                } else {
                                    let lo = (if al_truthy(&(is_take)) { 0 } else { k });
                                    let cnt = (if al_truthy(&(is_take)) { k } else { al_wrap((n - k)) });
                                    (true, vec![xaire_wrap_arena(xaire_vecx_sub_fam(fam, v, lo, cnt), astk)])
                                }
                            }
                        )
                    }
                }
            )
        )
    )
}

/// Executes `rt_b_vecx_tail`: checks arg0 kind and 1 <= len before returning slice [1, len).
// local
fn xaire_rt_vecx_tail(vals: XaaeAnyList, st: XaaeState) -> Val {
    xaire_with_rt_ctx(
        xaire_req_arity(
            1,
            "rt_b_vecx_tail",
            vals,
            xaire_ok_star_(
                (v(xaire_packed_deref(nth(0, vals), dgen, agen, mem)))(),
                {
                    let fam = xaire_vecx_fam(v);
                    if fam.is_none() {
                        xaire_trap("type", "Runtime type error")
                    } else {
                        let n = xaire_vecx_len(fam, v);
                        if (n < 1) {
                            xaire_trap("bounds", "Index out of bounds")
                        } else {
                            (true, vec![xaire_wrap_arena(xaire_vecx_sub_fam(fam, v, 1, al_wrap((n - 1))), astk)])
                        }
                    }
                }
            )
        )
    )
}

/// Dispatches the six Wave-T21 Pillar C vector runtime labels for direct and first-class calls.
pub fn xaire_rt_vecx(rname: String, vals: XaaeAnyList, st: XaaeState) -> Val {
    match rname {
        "rt_b_vecx_append" => {
            xaire_rt_vecx_append(vals, st)
        }
        "rt_b_vecx_push" => {
            xaire_rt_vecx_push(vals, st)
        }
        "rt_b_vecx_sub" => {
            xaire_rt_vecx_sub(vals, st)
        }
        "rt_b_vecx_take" => {
            xaire_rt_vecx_take_drop(true, rname, vals, st)
        }
        "rt_b_vecx_drop" => {
            xaire_rt_vecx_take_drop(None, rname, vals, st)
        }
        "rt_b_vecx_tail" => {
            xaire_rt_vecx_tail(vals, st)
        }
        _ => {
            xaire_trap("user", concat("unknown runtime routine: ", rname))
        }
    }
}

/// Self-test group 20a: six-family value parity, fresh empty results, tailcall.rt, and first-class closures.
// local
// !caps: (!io !try)
fn xaire_tests_20a_values(acc: XaaeStList) -> XaaeStList {
    let m_vec = "(air-module m_t21a\n                   (func tail_wrap ((v val)) -> (val)\n                     (block entry ((v val))\n                       (tailcall.rt (sym rt_b_vecx_tail) v)))\n                   (func xa_main () -> (val)\n                     (block entry ()\n                       (= c1 (h.const 1)) (= c2 (h.const 2)) (= c3 (h.const 3)) (= c4 (h.const 4))\n                       (= c0 (h.const 0))\n                       (= va (call.rt (sym rt_b_vec) c1 c2))\n                       (= vb (call.rt (sym rt_b_vec) c3))\n                       (= ap (call.rt (sym rt_b_vecx_append) va vb))\n                       (= pu (call.rt (sym rt_b_vecx_push) ap c4))\n                       (= su (call.rt (sym rt_b_vecx_sub) pu c1 c3))\n                       (= tk (call.rt (sym rt_b_vecx_take) pu c2))\n                       (= dr (call.rt (sym rt_b_vecx_drop) pu c2))\n                       (= tl (call tail_wrap pu))\n                       (= e1 (call.rt (sym rt_b_vecx_sub) va c0 c0))\n                       (= e2 (call.rt (sym rt_b_vecx_sub) va c0 c0))\n                       (= clo_ap (h.clo.new __xa_b_vec-append))\n                       (= ap2 (call.clo clo_ap va vb))\n                       (= clo_pu (h.clo.new vec-push))\n                       (= pu2 (call.clo clo_pu ap2 c4))\n                       (= clo_eq (h.clo.new __xa_b_eq))\n                       (= fresh (call.clo clo_eq e1 e2))\n                       (= r (call.rt (sym rt_b_vec) ap pu su tk dr tl pu2 fresh))\n                       (ret r))))";
    let m_packed_ok = "(air-module m_t21b\n                         (func xa_main () -> (val)\n                           (block entry ()\n                             (= c0 (h.const 0)) (= c1 (h.const 1)) (= c2 (h.const 2))\n                             (= c10 (h.const 10)) (= c20 (h.const 20)) (= c255 (h.const 255))\n                             (= f1 (call.rt (sym rt_b_f64) c1)) (= f2 (call.rt (sym rt_b_f64) c2))\n                             (= i64a (call.rt (sym rt_b_i64_vec_make) c1 c10))\n                             (= i64p (call.rt (sym rt_b_vecx_push) i64a c20))\n                             (= i64t (call.rt (sym rt_b_vecx_tail) i64p))\n                             (= f64a (call.rt (sym rt_b_f64_vec_make) c1 f1))\n                             (= f64b (call.rt (sym rt_b_vecx_append) f64a f64a))\n                             (= f64p (call.rt (sym rt_b_vecx_push) f64b f2))\n                             (= f32a (call.rt (sym rt_b_f32_vec_make) c1 f1))\n                             (= f32p (call.rt (sym rt_b_vecx_push) f32a f2))\n                             (= i32a (call.rt (sym rt_b_i32_vec_make) c1 c10))\n                             (= i32p (call.rt (sym rt_b_vecx_push) i32a c20))\n                             (= u8a (call.rt (sym rt_b_u8_vec_make) c1 c10))\n                             (= u8p (call.rt (sym rt_b_vecx_push) u8a c255))\n                             (= clo_tk (h.clo.new __xa_b_vec-take))\n                             (= u8tk (call.clo clo_tk u8p c1))\n                             (= clo_dr (h.clo.new __xa_b_vec-drop))\n                             (= u8dr (call.clo clo_dr u8p c1))\n                             (= clo_su (h.clo.new __xa_b_vec-sub))\n                             (= i32su (call.clo clo_su i32p c1 c2))\n                             (= clo_tl (h.clo.new __xa_b_vec-tail))\n                             (= f32tl (call.clo clo_tl f32p))\n                             (= i64_v (call.rt (sym rt_b_i64_vec_ref) i64t c0))\n                             (= f64_v (call.rt (sym rt_b_f64_vec_ref) f64p c2))\n                             (= f32_v (call.rt (sym rt_b_f32_vec_ref) f32tl c0))\n                             (= i32_v (call.rt (sym rt_b_i32_vec_ref) i32su c0))\n                             (= u8_0 (call.rt (sym rt_b_u8_vec_ref) u8tk c0))\n                             (= u8_1 (call.rt (sym rt_b_u8_vec_ref) u8dr c0))\n                             (= r (call.rt (sym rt_b_vec) i64_v f64_v f32_v i32_v u8_0 u8_1))\n                             (ret r))))";
    let __th_1 = acc;
    let __th_2 = xaire_st_check(
        "65a.t21c_vecx_vec_ops_and_fresh",
        m_vec,
        "xa_main",
        None,
        20000,
        None,
        sym("done"),
        "#(#(1 2 3) #(1 2 3 4) #(2 3) #(1 2) #(3 4) #(2 3 4) #(1 2 3 4) nil)",
        __th_1
    );
    xaire_st_check(
        "65b.t21c_vecx_packed_six_families",
        m_packed_ok,
        "xa_main",
        None,
        20000,
        None,
        sym("done"),
        "#(20 2.0 2.0 20 10 255)",
        __th_2
    )
}

/// Self-test group 20b: exact signed 64-bit i64-vec lane bounds and all five error precedence levels.
// local
// !caps: (!io !try)
fn xaire_tests_20b_signed64_and_errors(acc: XaaeStList) -> XaaeStList {
    let m_s64 = "(air-module m_t21c\n                   (func th_hi () -> (val)\n                     (block entry ()\n                       (= c0 (h.const 0)) (= iv (call.rt (sym rt_b_i64_vec_make) c0 c0))\n                       (= hi (call.rt (sym rt_b_string_to_number) (str \"9223372036854775808\")))\n                       (= r (call.rt (sym rt_b_vecx_push) iv hi)) (ret r)))\n                   (func th_lo () -> (val)\n                     (block entry ()\n                       (= c0 (h.const 0)) (= iv (call.rt (sym rt_b_i64_vec_make) c0 c0))\n                       (= lo (call.rt (sym rt_b_string_to_number) (str \"-9223372036854775809\")))\n                       (= r (call.rt (sym rt_b_vecx_push) iv lo)) (ret r)))\n                   (func xa_main () -> (val)\n                     (block entry ()\n                       (= c0 (h.const 0)) (= c1 (h.const 1))\n                       (= iv0 (call.rt (sym rt_b_i64_vec_make) c0 c0))\n                       (= mx (call.rt (sym rt_b_string_to_number) (str \"9223372036854775807\")))\n                       (= mn (call.rt (sym rt_b_string_to_number) (str \"-9223372036854775808\")))\n                       (= iv1 (call.rt (sym rt_b_vecx_push) iv0 mx))\n                       (= iv2 (call.rt (sym rt_b_vecx_push) iv1 mn))\n                       (= v0 (call.rt (sym rt_b_i64_vec_ref) iv2 c0))\n                       (= v1 (call.rt (sym rt_b_i64_vec_ref) iv2 c1))\n                       (= c_hi (h.clo.new th_hi)) (= e_hi (call.rt (sym rt_b_xa_try) c_hi))\n                       (= c_lo (h.clo.new th_lo)) (= e_lo (call.rt (sym rt_b_xa_try) c_lo))\n                       (= r (call.rt (sym rt_b_vec) v0 v1 e_hi e_lo))\n                       (ret r))))";
    let m_prec = "(air-module m_t21d\n                    (func th_kind () -> (val)\n                      (block entry () (= c1 (h.const 1)) (= r (call.rt (sym rt_b_vecx_append) c1 c1)) (ret r)))\n                    (func th_fam () -> (val)\n                      (block entry ()\n                        (= c0 (h.const 0))\n                        (= v (call.rt (sym rt_b_vec)))\n                        (= iv (call.rt (sym rt_b_i64_vec_make) c0 c0))\n                        (= r (call.rt (sym rt_b_vecx_append) v iv)) (ret r)))\n                    (func th_sub_prec () -> (val)\n                      (block entry ()\n                        (= c1 (h.const 1)) (= cm1 (h.const -1)) (= s (h.const (str \"bad\")))\n                        (= v (call.rt (sym rt_b_vec) c1))\n                        (= r (call.rt (sym rt_b_vecx_sub) v cm1 s)) (ret r)))\n                    (func th_take_big () -> (val)\n                      (block entry ()\n                        (= c1 (h.const 1)) (= v (call.rt (sym rt_b_vec) c1))\n                        (= big (call.rt (sym rt_b_string_to_number) (str \"1152921504606846976\")))\n                        (= r (call.rt (sym rt_b_vecx_take) v big)) (ret r)))\n                    (func th_oob () -> (val)\n                      (block entry ()\n                        (= c1 (h.const 1)) (= cm1 (h.const -1))\n                        (= v (call.rt (sym rt_b_vec) c1))\n                        (= r (call.rt (sym rt_b_vecx_sub) v cm1 c1)) (ret r)))\n                    (func th_tail_empty () -> (val)\n                      (block entry ()\n                        (= v (call.rt (sym rt_b_vec)))\n                        (= r (call.rt (sym rt_b_vecx_tail) v)) (ret r)))\n                    (func th_u8_rng () -> (val)\n                      (block entry ()\n                        (= c0 (h.const 0)) (= c256 (h.const 256))\n                        (= v (call.rt (sym rt_b_u8_vec_make) c0 c0))\n                        (= r (call.rt (sym rt_b_vecx_push) v c256)) (ret r)))\n                    (func th_i32_rng () -> (val)\n                      (block entry ()\n                        (= c0 (h.const 0))\n                        (= big (call.rt (sym rt_b_string_to_number) (str \"2147483648\")))\n                        (= v (call.rt (sym rt_b_i32_vec_make) c0 c0))\n                        (= r (call.rt (sym rt_b_vecx_push) v big)) (ret r)))\n                    (func th_f64_conv () -> (val)\n                      (block entry ()\n                        (= c0 (h.const 0)) (= f0 (call.rt (sym rt_b_f64) c0))\n                        (= v (call.rt (sym rt_b_f64_vec_make) c0 f0))\n                        (= s (h.const (str \"no\")))\n                        (= r (call.rt (sym rt_b_vecx_push) v s)) (ret r)))\n                    (func th_f32_conv () -> (val)\n                      (block entry ()\n                        (= c0 (h.const 0)) (= f0 (call.rt (sym rt_b_f64) c0))\n                        (= v (call.rt (sym rt_b_f32_vec_make) c0 f0))\n                        (= s (h.const (str \"no\")))\n                        (= r (call.rt (sym rt_b_vecx_push) v s)) (ret r)))\n                    (func xa_main () -> (val)\n                      (block entry ()\n                        (= t0 (h.clo.new th_kind)) (= r0 (call.rt (sym rt_b_xa_try) t0))\n                        (= t1 (h.clo.new th_fam)) (= r1 (call.rt (sym rt_b_xa_try) t1))\n                        (= t2 (h.clo.new th_sub_prec)) (= r2 (call.rt (sym rt_b_xa_try) t2))\n                        (= t3 (h.clo.new th_take_big)) (= r3 (call.rt (sym rt_b_xa_try) t3))\n                        (= t4 (h.clo.new th_oob)) (= r4 (call.rt (sym rt_b_xa_try) t4))\n                        (= t5 (h.clo.new th_tail_empty)) (= r5 (call.rt (sym rt_b_xa_try) t5))\n                        (= t6 (h.clo.new th_u8_rng)) (= r6 (call.rt (sym rt_b_xa_try) t6))\n                        (= t7 (h.clo.new th_i32_rng)) (= r7 (call.rt (sym rt_b_xa_try) t7))\n                        (= t8 (h.clo.new th_f64_conv)) (= r8 (call.rt (sym rt_b_xa_try) t8))\n                        (= t9 (h.clo.new th_f32_conv)) (= r9 (call.rt (sym rt_b_xa_try) t9))\n                        (= out (call.rt (sym rt_b_vec) r0 r1 r2 r3 r4 r5 r6 r7 r8 r9))\n                        (ret out))))";
    let __th_1 = acc;
    let __th_2 = xaire_st_check(
        "65c.t21c_vecx_signed64_exact",
        m_s64,
        "xa_main",
        None,
        20000,
        None,
        sym("done"),
        "#(9223372036854775807 -9223372036854775808 #(err \"Expected integer\") #(err \"Expected integer\"))",
        __th_1
    );
    xaire_st_check(
        "65d.t21c_vecx_error_precedence",
        m_prec,
        "xa_main",
        None,
        30000,
        None,
        sym("done"),
        "#(#(err \"Runtime type error\") #(err \"Runtime type error\") #(err \"Runtime type error\") #(err \"Runtime type error\") #(err \"Index out of bounds\") #(err \"Index out of bounds\") #(err \"u8 element out of range (expected 0..255)\") #(err \"i32 element out of range (expected -2147483648..2147483647)\") #(err \"expected an f64 value, got string\") #(err \"Expected integer\"))",
        __th_2
    )
}

/// Runs the Wave-T21 Pillar C AIR-eval self-test group (part 20).
// !caps: (!io !try)
pub fn xaire_tests_20_t21(acc: XaaeStList) -> XaaeStList {
    let __th_1 = acc;
    let __th_2 = xaire_tests_20a_values(__th_1);
    xaire_tests_20b_signed64_and_errors(__th_2)
}

