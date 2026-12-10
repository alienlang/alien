// [Alien pure view (rust) | 78 fns, 0 structs | 0 effectful]
// effects: pmap=1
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
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Name of one parameter spec (a symbol, or `(name type ...)`), or nil for `&`-markers and destructuring patterns.
pub fn xa_dwl_param_name(p: Val) -> Val {
    if symbolp(p) {
        let n = symbol_to_string(p);
        if ((n.len() == 0) || (al_at(n, 0) == 38)) {
            None
        } else {
            n
        }
    } else if (pairp(p) && symbolp(head(p))) {
        xa_dwl_param_name(head(p))
    } else {
        None
    }
}

/// True when a type-table parameter type is an FP/SIMD type (passed in xmm/v0..v7 rather than GPRs; aliases are
/// already resolved there; a refinement keeps the base type at its head).
pub fn xa_dwl_f64_type_p(ty: Val) -> Val {
    if stringp(ty) {
        (
            (ty == "f64") ||
            (
                (ty == "f32") ||
                (
                    (ty == "f64x2") ||
                    (
                        (ty == "f32x4") ||
                        ((ty == "i64x2") || ((ty == "i32x4") || ((ty == "i16x8") || (ty == "i8x16"))))
                    )
                )
            )
        )
    } else if symbolp(ty) {
        xa_dwl_f64_type_p(symbol_to_string(ty))
    } else if pairp(ty) {
        xa_dwl_f64_type_p(head(ty))
    } else {
        None
    }
}

/// True when function `name` has an `f64` parameter according to the type table `ftypes` (name -> `(ptypes . rtype)`).
pub fn xa_dwl_f64_fn_p(name: Val, ftypes: Val) -> Val {
    let hit = (if ftypes.is_none() { None } else { xa_sb_get(name, ftypes) });
    if pairp(hit) {
        (if pairp(tail(hit)) { xa_dwl_any_f64_p(head(tail(hit))) } else { None })
    } else {
        None
    }
}

/// True when a parameter type list holds an `f64`.
pub fn xa_dwl_any_f64_p(tys: Val) -> Val {
    if (!pairp(tys)) {
        None
    } else if al_truthy(&(xa_dwl_f64_type_p(head(tys)))) {
        true
    } else {
        xa_dwl_any_f64_p(tail(tys))
    }
}

/// Parameter names of the function table entry `rec`, or nil (none, or not describable).
pub fn xa_dwl_params(rec: Val) -> Val {
    if (pairp(rec) && pairp(tail(rec)) && pairp(tail(tail(rec)))) {
        xa_dwl_params_loop(nth(2, rec), None)
    } else {
        None
    }
}

/// Collect the names of the parameter specs `ps`; nil as soon as one cannot be described.
pub fn xa_dwl_params_loop(ps: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else if (!pairp(ps)) {
        None
    } else {
        let n = xa_dwl_param_name(head(ps));
        if n.is_none() {
            None
        } else {
            xa_dwl_params_loop(tail(ps), cons(n, acc))
        }
    }
}

/// Mask of the x86-64 registers a call may change: rax, rcx, rdx, rsi, rdi and r8-r11 (rbx, r14 and r15 are
/// preserved, r12, r13, rbp and rsp pinned).
pub fn xa_dwl_call_mask() -> Val {
    4039
}

/// Mask of the AArch64 registers a call may change: x0..x18, x26, x27 and x30 (x19..x25, x28 and x29 survive calls).
pub fn xa_dwl_call_mask_a64() -> Val {
    1275592703
}

/// Bit of hardware register `r`.
pub fn xa_dwl_bit(r: Val) -> Val {
    al_wrap((1 << (r & 63)))
}

/// Bit of AArch64 GPR `r` (0 for xzr/sp = 31).
pub fn xa_dwl_a64_bit(r: Val) -> Val {
    if ((r < 0) || (r >= 31)) {
        0
    } else {
        al_wrap((1 << (r & 63)))
    }
}

/// Write-mask effect for a single AArch64 destination GPR `r` (xzr/sp writes no tracked register).
pub fn xa_dwl_a64_w1(r: Val) -> Val {
    vec![1, xa_dwl_a64_bit(r)]
}

/// ModRM reg field extended by REX.R.
pub fn xa_dwl_reg(m: Val, rex: Val) -> Val {
    (((m >> 3) & 7) | (if ((rex & 4) == 0) { 0 } else { 8 }))
}

/// ModRM rm field extended by REX.B.
pub fn xa_dwl_rm(m: Val, rex: Val) -> Val {
    ((m & 7) | (if ((rex & 1) == 0) { 0 } else { 8 }))
}

/// Register in the low three opcode bits, extended by REX.B.
pub fn xa_dwl_opreg(op: Val, rex: Val) -> Val {
    ((op & 7) | (if ((rex & 1) == 0) { 0 } else { 8 }))
}

/// Write effect on the rm operand: its register when the operand is a register (mod 3), nothing for memory.
pub fn xa_dwl_rm_write(m: Val, rex: Val) -> Val {
    vec![1, (if ((m >> 6) == 3) { xa_dwl_bit(xa_dwl_rm(m, rex)) } else { 0 })]
}

/// Effect of the instruction `[i, end)` of `s` (decoded length known).
pub fn xa_dwl_effect(s: Val, i: Val, end: Val) -> Val {
    xa_dwl_eff_pfx(s, i, end)
}

/// Skip legacy prefixes, then a REX byte, and classify the opcode.
pub fn xa_dwl_eff_pfx(s: Val, i: Val, end: Val) -> Val {
    if (i >= end) {
        vec![4]
    } else {
        let b = al_at(s, i);
        if al_truthy(&(xa_dwc_legacy_pfx_p(b))) {
            xa_dwl_eff_pfx(s, al_wrap((i + 1)), end)
        } else if ((b >= 64) && (b <= 79)) {
            xa_dwl_eff_op(s, al_wrap((i + 1)), end, b)
        } else {
            xa_dwl_eff_op(s, i, end, 0)
        }
    }
}

/// ALU block `00`-`3F`: rows 0-6 write their destination, `cmp` (row 7) writes nothing.
pub fn xa_dwl_eff_alu(op: Val, m: Val, rex: Val) -> Val {
    let lo = (op & 7);
    if (lo >= 6) {
        vec![4]
    } else if ((op & 56) == 56) {
        vec![1, 0]
    } else if (lo < 2) {
        xa_dwl_rm_write(m, rex)
    } else if (lo < 4) {
        vec![1, xa_dwl_bit(xa_dwl_reg(m, rex))]
    } else {
        vec![1, 1]
    }
}

/// Groups `F6`/`F7` (test, not, neg, mul/imul/div/idiv) and `FE`/`FF` (inc, dec, call, jmp, push) by ModRM reg `g`.
pub fn xa_dwl_eff_grp(op: Val, g: Val, m: Val, rex: Val) -> Val {
    if (op < 254) {
        if (g < 2) {
            vec![1, 0]
        } else if (g < 4) {
            xa_dwl_rm_write(m, rex)
        } else {
            vec![1, 5]
        }
    } else if (g < 2) {
        xa_dwl_rm_write(m, rex)
    } else if (g < 4) {
        vec![3]
    } else if (g < 6) {
        vec![0]
    } else if (g == 6) {
        vec![1, 0]
    } else {
        vec![4]
    }
}

/// One-byte opcodes `40`-`FF`.
pub fn xa_dwl_eff_1b(op: Val, m: Val, rex: Val) -> Val {
    let w = (!((rex & 8) == 0));
    let mod3 = ((m >> 6) == 3);
    let reg = xa_dwl_reg(m, rex);
    if ((op >= 80) && (op <= 87)) {
        vec![1, 0]
    } else if ((op >= 88) && (op <= 95)) {
        vec![1, xa_dwl_bit(xa_dwl_opreg(op, rex))]
    } else if ((op == 104) || (op == 106) || (op == 132) || (op == 133) || (op == 168) || (op == 169)) {
        vec![1, 0]
    } else if ((op == 105) || (op == 107) || (op == 138) || (op == 141)) {
        vec![1, xa_dwl_bit(reg)]
    } else if ((op >= 112) && (op <= 127)) {
        vec![1, 0]
    } else if ((op >= 128) && (op <= 131)) {
        if (((m >> 3) & 7) == 7) {
            vec![1, 0]
        } else {
            xa_dwl_rm_write(m, rex)
        }
    } else if ((op == 134) || (op == 135)) {
        vec![1, (xa_dwl_bit(reg) | (if al_truthy(&(mod3)) { xa_dwl_bit(xa_dwl_rm(m, rex)) } else { 0 }))]
    } else if (op == 136) {
        xa_dwl_rm_write(m, rex)
    } else if (op == 137) {
        if (al_truthy(&(mod3)) && al_truthy(&(w))) {
            vec![2, xa_dwl_rm(m, rex), reg]
        } else {
            xa_dwl_rm_write(m, rex)
        }
    } else if (op == 139) {
        if (al_truthy(&(mod3)) && al_truthy(&(w))) {
            vec![2, reg, xa_dwl_rm(m, rex)]
        } else {
            vec![1, xa_dwl_bit(reg)]
        }
    } else if ((op >= 144) && (op <= 151)) {
        let r = xa_dwl_opreg(op, rex);
        if (r == 0) {
            vec![1, 0]
        } else {
            vec![1, (1 | xa_dwl_bit(r))]
        }
    } else if (op == 152) {
        vec![1, 1]
    } else if (op == 153) {
        vec![1, 4]
    } else if ((op >= 176) && (op <= 191)) {
        vec![1, xa_dwl_bit(xa_dwl_opreg(op, rex))]
    } else if ((op == 192) || (op == 193) || ((op >= 208) && (op <= 211)) || (op == 198) || (op == 199)) {
        xa_dwl_rm_write(m, rex)
    } else if ((op == 194) || (op == 195) || (op == 204) || (op == 205) || (op == 233) || (op == 235)) {
        vec![0]
    } else if (op == 201) {
        vec![1, 48]
    } else if (op == 232) {
        vec![3]
    } else if ((op == 246) || (op == 247) || (op == 254) || (op == 255)) {
        xa_dwl_eff_grp(op, ((m >> 3) & 7), m, rex)
    } else {
        vec![4]
    }
}

/// Opcode at `i` (after prefixes and REX `rex`).
pub fn xa_dwl_eff_op(s: Val, i: Val, end: Val, rex: Val) -> Val {
    if (i >= end) {
        vec![4]
    } else {
        let op = al_at(s, i);
        let m = (if (al_wrap((i + 1)) < end) { al_at(s, al_wrap((i + 1))) } else { 0 });
        if (op == 15) {
            xa_dwl_eff_0f(s, al_wrap((i + 1)), end, rex)
        } else if (op < 64) {
            xa_dwl_eff_alu(op, m, rex)
        } else {
            xa_dwl_eff_1b(op, m, rex)
        }
    }
}

/// Two-byte opcodes `0F xx`: the general-register forms used by the code generator and the SSE forms whose only
/// destination is a vector register (or memory or flags).
pub fn xa_dwl_eff_0f(s: Val, i: Val, end: Val, rex: Val) -> Val {
    if (i >= end) {
        vec![4]
    } else {
        let op = al_at(s, i);
        let m = (if (al_wrap((i + 1)) < end) { al_at(s, al_wrap((i + 1))) } else { 0 });
        let reg = xa_dwl_reg(m, rex);
        if (op == 5) {
            vec![1, 2051]
        } else if (op == 11) {
            vec![0]
        } else if ((op == 31) || (op == 163) || ((op >= 128) && (op <= 143))) {
            vec![1, 0]
        } else if (op == 49) {
            vec![1, 5]
        } else if (op == 162) {
            vec![1, 15]
        } else if (((op >= 64) && (op <= 79)) ||
            (op == 175) ||
            (op == 182) ||
            (op == 183) ||
            (op == 190) ||
            (op == 191) ||
            (op == 188) ||
            (op == 189) ||
            (op == 184) ||
            (op == 44) ||
            (op == 45) ||
            (op == 80) ||
            (op == 197) ||
            (op == 215)) {
            vec![1, xa_dwl_bit(reg)]
        } else if (((op >= 144) && (op <= 159)) ||
            (op == 171) ||
            (op == 179) ||
            (op == 187) ||
            (op == 164) ||
            (op == 165) ||
            (op == 172) ||
            (op == 173) ||
            (op == 126)) {
            xa_dwl_rm_write(m, rex)
        } else if (op == 186) {
            if (((m >> 3) & 7) == 4) {
                vec![1, 0]
            } else {
                xa_dwl_rm_write(m, rex)
            }
        } else if ((op >= 200) && (op <= 207)) {
            vec![1, xa_dwl_bit(xa_dwl_opreg(op, rex))]
        } else if ((op == 16) ||
            (op == 17) ||
            (op == 40) ||
            (op == 41) ||
            (op == 46) ||
            (op == 47) ||
            ((op >= 81) && (op <= 95)) ||
            (op == 110) ||
            (op == 194) ||
            (op == 198) ||
            (op == 214) ||
            (op == 127) ||
            (op == 111)) {
            vec![1, 0]
        } else {
            vec![4]
        }
    }
}

/// AArch64 branch, exception and system register effects.
pub fn xa_dwl_eff_a64_br(w: Val) -> Val {
    if ((w & 4227858432) == 335544320) {
        vec![0]
    } else if ((w & 4227858432) == 2483027968) {
        vec![3]
    } else if (((w & 4278190096) == 1409286144) ||
        ((w & 2113929216) == 872415232) ||
        ((w & 2113929216) == 905969664)) {
        vec![1, 0]
    } else if ((w & 4294966303) == 3592355840) {
        vec![0]
    } else if ((w & 4294966303) == 3594452992) {
        vec![3]
    } else if ((w & 4294966303) == 3596550144) {
        vec![0]
    } else if (((w & 4292870175) == 3558866944) || ((w >> 16) == 0)) {
        vec![0]
    } else if ((((w & 4294967071) == 3573751839) && (w <= 3573751999)) ||
        ((w & 4294967103) == 3573752863) ||
        (w == 3573752479) ||
        ((w & 4294963231) == 3573755935)) {
        vec![1, 0]
    } else if ((w & 4293918720) == 3576692736) {
        xa_dwl_a64_w1((w & 31))
    } else {
        vec![4]
    }
}

/// AArch64 data-processing immediate register effects.
pub fn xa_dwl_eff_a64_imm(w: Val) -> Val {
    let rd = (w & 31);
    let rn = ((w >> 5) & 31);
    if (((w & 4294966272) == 2432696320) && (rd < 31) && (rn < 31)) {
        vec![2, rd, rn]
    } else if (((w & 520093696) == 268435456) ||
        ((w & 520093696) == 285212672) ||
        ((w & 528482304) == 301989888) ||
        ((w & 528482304) == 310378496) ||
        ((w & 528482304) == 318767104) ||
        ((w & 528482304) == 327155712)) {
        xa_dwl_a64_w1(rd)
    } else {
        vec![4]
    }
}

/// AArch64 data-processing register effects (GPR instructions).
pub fn xa_dwl_eff_a64_reg(w: Val) -> Val {
    let rd = (w & 31);
    let rm = ((w >> 16) & 31);
    if ((w & 4292935648) == 2852127712) {
        if ((rd < 31) && (rm < 31)) {
            vec![2, rd, rm]
        } else {
            xa_dwl_a64_w1(rd)
        }
    } else if ((w & 534773760) == 440401920) {
        vec![1, 0]
    } else {
        xa_dwl_a64_w1(rd)
    }
}

/// AArch64 load/store register effects (pairs, single-reg unscaled/scaled/reg-offset, literals).
pub fn xa_dwl_eff_a64_ldst(w: Val) -> Val {
    let rt = (w & 31);
    let rn = ((w >> 5) & 31);
    let rt2 = ((w >> 10) & 31);
    let v = (!((w & 67108864) == 0));
    if ((w & 973078528) == 671088640) {
        let load = (!((w & 4194304) == 0));
        let idx = ((w >> 23) & 3);
        let wb = ((idx == 1) || (idx == 3));
        let m0 = if (al_truthy(&(load)) && (!al_truthy(&(v)))) {
            (xa_dwl_a64_bit(rt) | xa_dwl_a64_bit(rt2))
        } else {
            0
        };
        vec![1, (if al_truthy(&(wb)) { (m0 | xa_dwl_a64_bit(rn)) } else { m0 })]
    } else if (((w & 991952896) == 941621248) && (!((w & 3072) == 2048))) {
        vec![4]
    } else if (((w & 989855744) == 939524096) || ((w & 989855744) == 956301312)) {
        let opc = ((w >> 22) & 3);
        let wb = ((w & 18875392) == 1024);
        let m0 = (if ((!al_truthy(&(v))) && (!(opc == 0))) { xa_dwl_a64_bit(rt) } else { 0 });
        vec![1, (if al_truthy(&(wb)) { (m0 | xa_dwl_a64_bit(rn)) } else { m0 })]
    } else if ((w & 989855744) == 402653184) {
        if al_truthy(&(v)) {
            vec![1, 0]
        } else {
            xa_dwl_a64_w1(rt)
        }
    } else {
        vec![4]
    }
}

/// AArch64 scalar FP and Advanced SIMD register effects (vector-only ops write no GPR; FP/SIMD-to-GPR writes Rd).
pub fn xa_dwl_eff_a64_fp(w: Val) -> Val {
    if (((w & 1595935744) == 505415680) ||
        ((w & 1595964416) == 505430016) ||
        ((w & 1593835520) == 520093696) ||
        ((w & 1595935744) == 505416704) ||
        ((w & 1595939840) == 505417728) ||
        ((w & 1595948032) == 505421824)) {
        vec![1, 0]
    } else if ((w & 520093696) == 234881024) {
        if (((w & 3219192832) == 234892288) || ((w & 3219192832) == 234896384)) {
            xa_dwl_a64_w1((w & 31))
        } else {
            vec![1, 0]
        }
    } else {
        xa_dwl_a64_w1((w & 31))
    }
}

/// General-register effect of one 32-bit AArch64 instruction word `w`.
pub fn xa_dwl_effect_a64(w: Val) -> Val {
    let op0 = ((w >> 25) & 15);
    if ((op0 & 14) == 10) {
        xa_dwl_eff_a64_br(w)
    } else if ((op0 & 14) == 8) {
        xa_dwl_eff_a64_imm(w)
    } else if ((op0 & 5) == 4) {
        xa_dwl_eff_a64_ldst(w)
    } else if ((op0 & 7) == 5) {
        xa_dwl_eff_a64_reg(w)
    } else if ((op0 & 7) == 7) {
        xa_dwl_eff_a64_fp(w)
    } else {
        if ((w >> 16) == 0) {
            vec![0]
        } else {
            vec![4]
        }
    }
}

/// Initial states of `n` parameters: parameter k in the k-th ABI argument register (k < 6 on x86-64, k < 8 on AArch64).
pub fn xa_dwl_init(k: Val, n: Val, acc: Val, a64: Val) -> Val {
    if (k >= n) {
        reverse(acc)
    } else {
        let r = (if al_truthy(&(a64)) { (if (k < 8) { k } else { -1 }) } else { (if (k < 6) { nth(k, vec![7, 6, 2, 1, 8, 9]) } else { -1 }) });
        xa_dwl_init(al_wrap((k + 1)), n, cons(vec![(if (r < 0) { 0 } else { xa_dwl_bit(r) }), r, 0, None], acc), a64)
    }
}

/// Lowest register of a non-zero mask.
pub fn xa_dwl_low(mask: Val, r: Val) -> Val {
    if ((mask & xa_dwl_bit(r)) == 0) {
        xa_dwl_low(mask, al_wrap((r + 1)))
    } else {
        r
    }
}

/// One parameter state after effect `eff` of the instruction `[i, nxt)`. A register that loses the value ends its
/// range at `nxt`, except across a call, where it ends at `i`: a debugger looks a caller frame up at its return
/// address - 1, inside the call, where the caller-saved registers already hold the callee's values. A surviving copy
/// (after a call, a callee-saved one) takes over from the same point.
pub fn xa_dwl_step(p: Val, eff: Val, i: Val, nxt: Val, a64: Val) -> Val {
    let mask = al_at(p, 0);
    let k = head(eff);
    let m2 = (if (k == 1) { (mask & xa_dwl_not(head(tail(eff)), a64)) } else { (if (k == 2) { if ((mask & xa_dwl_bit(nth(2, eff))) == 0) {
        (mask & xa_dwl_not(xa_dwl_bit(head(tail(eff))), a64))
    } else {
        ((mask & xa_dwl_not(xa_dwl_bit(head(tail(eff))), a64)) | xa_dwl_bit(head(tail(eff))))
    } } else { (if (k == 3) { (mask & xa_dwl_not((if al_truthy(&(a64)) { xa_dwl_call_mask_a64() } else { xa_dwl_call_mask() }), a64)) } else { (if (k == 4) { 0 } else { mask }) }) }) });
    let prim = al_at(p, 1);
    let cut = (if (k == 3) { i } else { nxt });
    if ((prim >= 0) && (!((m2 & xa_dwl_bit(prim)) == 0))) {
        vec![m2, prim, al_at(p, 2), al_at(p, 3)]
    } else {
        vec![
            m2,
            (if (m2 == 0) { -1 } else { xa_dwl_low(m2, 0) }),
            cut,
            if ((prim >= 0) && (al_at(p, 2) < cut)) {
                cons(vec![al_at(p, 2), cut, prim], al_at(p, 3))
            } else {
                al_at(p, 3)
            }
        ]
    }
}

/// Complement of `x` within the target's general-purpose register bits (16 on x86-64, 31 on AArch64).
pub fn xa_dwl_not(x: Val, a64: Val) -> Val {
    let all = (if al_truthy(&(a64)) { 2147483647 } else { 65535 });
    ((x ^ all) & all)
}

/// States of all parameters after effect `eff` of the instruction `[i, nxt)`.
pub fn xa_dwl_step_all(ps: Val, eff: Val, i: Val, nxt: Val, acc: Val, a64: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else {
        xa_dwl_step_all(tail(ps), eff, i, nxt, cons(xa_dwl_step(head(ps), eff, i, nxt, a64), acc), a64)
    }
}

/// Ranges of all parameters, closing every open range at `e`; each list ascending.
pub fn xa_dwl_close(ps: Val, e: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else {
        let p = head(ps);
        let rs = if ((al_at(p, 1) >= 0) && (al_at(p, 2) < e)) {
            cons(vec![al_at(p, 2), e, al_at(p, 1)], al_at(p, 3))
        } else {
            al_at(p, 3)
        };
        xa_dwl_close(tail(ps), e, cons(reverse(rs), acc))
    }
}

/// True when conditional branch `pk` at `[i, nxt)` targets an out-of-line single-call stub `(call; jmp nxt)`
/// that is the sole internal branch to `nxt` (tcnt[nxt] == 1, tcnt[ctgt] == 1), as emitted by ACR inline polls.
pub fn xa_dwl_call_stub_p(s: Val, off: Val, fnlen: Val, nxt: Val, pk: Val, tcnt: Val, a64: Val) -> Val {
    if ((xa_dwc_pk_kind(pk) == 10) && (tcnt.get(nxt) == 1)) {
        let ctgt = al_wrap((nxt + xa_dwc_pk_arg(pk)));
        if ((ctgt >= 0) && (ctgt < fnlen) && (tcnt.get(ctgt) == 1)) {
            let pk1 = if al_truthy(&(a64)) {
                xa_dwa_decode(s, al_wrap((off + ctgt)), al_wrap((off + fnlen)))
            } else {
                xa_dwc_decode(s, al_wrap((off + ctgt)), al_wrap((off + fnlen)))
            };
            if ((!(pk1 == 0)) && (xa_dwc_pk_kind(pk1) == 18)) {
                let c2 = al_wrap((ctgt + xa_dwc_pk_len(pk1)));
                let pk2 = if al_truthy(&(a64)) {
                    xa_dwa_decode(s, al_wrap((off + c2)), al_wrap((off + fnlen)))
                } else {
                    xa_dwc_decode(s, al_wrap((off + c2)), al_wrap((off + fnlen)))
                };
                (
                    (!(pk2 == 0)) &&
                    (
                        (xa_dwc_pk_kind(pk2) == 9) &&
                        (al_wrap((al_wrap((c2 + xa_dwc_pk_len(pk2))) + xa_dwc_pk_arg(pk2))) == nxt)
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
}

/// True when an AArch64 conditional branch `pk` at `[i, nxt)` is a widened external branch `(b.cond i+8; b external)`
/// whose resume offset `i+8` has no other internal predecessor (`tcnt[i+8] == 1`), as emitted by the stack guard.
pub fn xa_dwl_a64_far_trap_p(s: Val, off: Val, fnlen: Val, nxt: Val, pk: Val, tcnt: Val, a64: Val) -> Val {
    if (al_truthy(&(a64)) &&
        (xa_dwc_pk_kind(pk) == 10) &&
        (xa_dwc_pk_arg(pk) == 4) &&
        (al_wrap((nxt + 4)) < fnlen) &&
        (tcnt.get(al_wrap((nxt + 4))) == 1)) {
        let pk1 = xa_dwa_decode(s, al_wrap((off + nxt)), al_wrap((off + fnlen)));
        if (!(pk1 == 0)) {
            if (xa_dwc_pk_kind(pk1) == 12) {
                true
            } else {
                if (xa_dwc_pk_kind(pk1) == 9) {
                    {
                        let tg = al_wrap((al_wrap((nxt + 4)) + xa_dwc_pk_arg(pk1)));
                        ((tg < 0) || (tg >= fnlen))
                    }
                } else {
                    None
                }
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Walk the entry region of the function `[off, off+fnlen)` of `s` from offset `i` (`tcnt` = internal target counts).
/// `skip-p` permits stepping into the single-predecessor resume offset of a verified out-of-line call stub or AArch64
/// widened external trap branch.
pub fn xa_dwl_walk(s: Val, off: Val, fnlen: Val, i: Val, tcnt: Val, skip_p: Val, ps: Val, a64: Val) -> Val {
    if ((i >= fnlen) || ((!al_truthy(&(skip_p))) && (i > 0) && tcnt.contains_key(i))) {
        xa_dwl_close(ps, i, None)
    } else {
        let pk = if al_truthy(&(a64)) {
            xa_dwa_decode(s, al_wrap((off + i)), al_wrap((off + fnlen)))
        } else {
            xa_dwc_decode(s, al_wrap((off + i)), al_wrap((off + fnlen)))
        };
        if (pk == 0) {
            xa_dwl_close(ps, i, None)
        } else {
            let nxt = al_wrap((i + xa_dwc_pk_len(pk)));
            let far_p = xa_dwl_a64_far_trap_p(s, off, fnlen, nxt, pk, tcnt, a64);
            if al_truthy(&(far_p)) {
                xa_dwl_walk(s, off, fnlen, al_wrap((nxt + 4)), tcnt, true, ps, a64)
            } else {
                let stub_p = xa_dwl_call_stub_p(s, off, fnlen, nxt, pk, tcnt, a64);
                let eff = (if al_truthy(&(stub_p)) { vec![3] } else { (if al_truthy(&(a64)) { xa_dwl_effect_a64(xa_dwa_word(s, al_wrap((off + i)))) } else { xa_dwl_effect(s, al_wrap((off + i)), al_wrap((off + nxt))) }) });
                let ps2 = xa_dwl_step_all(ps, eff, i, nxt, None, a64);
                if (head(eff) == 0) {
                    xa_dwl_close(ps2, nxt, None)
                } else {
                    xa_dwl_walk(s, off, fnlen, nxt, tcnt, stub_p, ps2, a64)
                }
            }
        }
    }
}

/// Count occurrences of each internal branch target offset in `xs`.
pub fn xa_dwl_target_counts(xs: Val, m: Val) -> Val {
    if xs.is_none() {
        m
    } else {
        let k = head(xs);
        let c = m.get(k);
        xa_dwl_target_counts(tail(xs), map_put(m, k, (if c.is_none() { 1 } else { al_wrap((c + 1)) })))
    }
}

/// Per-parameter ascending `(begin end hardware-register)` ranges (offsets in the function) of `n` parameters of the
/// function `[off, off+fnlen)` of `s`, or nil when its code does not decode.
pub fn xa_dwl_fn_locs(s: Val, off: Val, fnlen: Val, n: Val, a64: Val) -> Val {
    let dec = xa_dwc_fn_decode(s, off, al_wrap((off + fnlen)), off, None, a64);
    if (!al_truthy(&(head(dec)))) {
        None
    } else {
        xa_dwl_walk(s, off, fnlen, 0, xa_dwl_target_counts(xa_dwc_fn_targets(reverse(tail(dec)), fnlen, None, a64), HashMap::new()), None, xa_dwl_init(0, n, None, a64), a64)
    }
}

/// DWARF register number of hardware register `r`: on AArch64 x0..x30 map directly to 0..30; on x86-64
/// rax 0, rdx 1, rcx 2, rbx 3, rsi 4, rdi 5, rbp 6, rsp 7, r8-r15.
pub fn xa_dwl_dwreg(r: Val, a64: Val) -> Val {
    if al_truthy(&(a64)) {
        r
    } else if (r >= 8) {
        r
    } else {
        nth(r, vec![0, 2, 1, 3, 7, 6, 4, 5])
    }
}

/// True when DWARF type key `ty` names a tagged heap struct/ADT pointer (`struct:*` or `data:*`).
pub fn xa_dwl_ptr_type_p(ty: Val) -> Val {
    if stringp(ty) {
        al_or(xa_dw_prefix_p(ty, "struct:"), || xa_dw_prefix_p(ty, "data:"))
    } else {
        None
    }
}

/// Location expression of a value in register `r`: the tagged word, shown untagged (`word >> 3`) when it is a fixnum
/// (low three bits clear), as a computed value.
pub fn xa_dwl_expr(r: Val, a64: Val) -> Val {
    xa_dwc_bytes(reverse(vec![al_wrap((112 + xa_dwl_dwreg(r, a64))), 0, 18, 55, 26, 40, 2, 0, 51, 38, 159]))
}

/// Location expression of a tagged heap pointer in register `r`: clears the 3-bit low heap tag (`word & ~7`)
/// before `DW_OP_stack_value` so `DW_TAG_pointer_type` dereferences (`p *p`) read the real heap object.
pub fn xa_dwl_expr_ptr(r: Val, a64: Val) -> Val {
    xa_dwc_bytes(reverse(vec![al_wrap((112 + xa_dwl_dwreg(r, a64))), 0, 55, 32, 26, 159]))
}

/// Location-list bytes of ranges `rs` in a function at address `base`, terminated by the end-of-list entry.
pub fn xa_dwl_loclist(rs: Val, base: Val, acc: Val, a64: Val, ptr_p: Val) -> Val {
    if rs.is_none() {
        xa_dw_join(reverse(cons(xa_dw_join(vec![xa_dw_u64(0), xa_dw_u64(0)]), acc)))
    } else {
        let r = head(rs);
        let e = if al_truthy(&(ptr_p)) {
            xa_dwl_expr_ptr(nth(2, r), a64)
        } else {
            xa_dwl_expr(nth(2, r), a64)
        };
        xa_dwl_loclist(tail(rs), base, cons(
            xa_dw_join(
                vec![
                    xa_dw_u64(al_wrap((base + nth(0, r)))),
                    xa_dw_u64(al_wrap((base + nth(1, r)))),
                    xa_dw_u16(e.len()),
                    e
                ]
            ),
            acc
        ), a64, ptr_p)
    }
}

/// Parameter entries `(name . loclist-offset-or-nil)` of one function, appending its lists to `loc` (reversed byte
/// strings, `pos` bytes so far); returns `(entries pos . loc)`.
pub fn xa_dwl_fn_params(names: Val, ranges: Val, base: Val, pos: Val, loc: Val, acc: Val, a64: Val) -> Val {
    if names.is_none() {
        cons(reverse(acc), cons(pos, loc))
    } else {
        let rs = (if pairp(ranges) { head(ranges) } else { None });
        if rs.is_none() {
            xa_dwl_fn_params(tail(names), (if pairp(ranges) { tail(ranges) } else { None }), base, pos, loc, cons(cons(head(names), None), acc), a64)
        } else {
            let ll = xa_dwl_loclist(rs, base, None, a64, None);
            xa_dwl_fn_params(tail(names), tail(ranges), base, al_wrap((pos + ll.len())), cons(ll, loc), cons(cons(head(names), pos), acc), a64)
        }
    }
}

/// Parameter information of the user records `fs` over the image `img` (mapped at `vb`), the function table `funs`
/// and the type table `ftypes`: `(start->entries . debug-loc-bytes)`.
pub fn xa_dwl_cu_params(fs: Val, funs: Val, ftypes: Val, img: Val, vb: Val, m: Val, pos: Val, loc: Val, a64: Val) -> Val {
    if fs.is_none() {
        cons(m, xa_dw_join(reverse(loc)))
    } else {
        let f = head(fs);
        let names = if (al_truthy(&(al_at(f, 3))) &&
                (al_at(f, 6) == 0) &&
                (!(al_truthy(&(xa_dwl_f64_fn_p(al_at(f, 2), ftypes)))))) {
            xa_dwl_params(xa_sb_get_val(al_at(f, 2), funs))
        } else {
            None
        };
        if names.is_none() {
            xa_dwl_cu_params(tail(fs), funs, ftypes, img, vb, m, pos, loc, a64)
        } else {
            let rngs = xa_dwl_fn_locs(img, al_wrap((al_at(f, 0) - vb)), al_wrap((al_at(f, 1) - al_at(f, 0))), names.len(), a64);
            let r = xa_dwl_fn_params(names, rngs, al_at(f, 0), pos, loc, None, a64);
            xa_dwl_cu_params(tail(fs), funs, ftypes, img, vb, map_put(m, al_at(f, 0), head(r)), head(tail(r)), tail(tail(r)), a64)
        }
    }
}

/// DWARF 4 location expression bytes for local variable type `vty` (`"val"`, `"i64"`, `"f64"`, `"b1"`, or
/// `"struct:*"`/`"data:*"`) at resolved location `xloc` (`(gpr . r)`, `(xmm . r)`, `(fpr . r)`, or `(mem . fp-off)`).
pub fn xa_dwl_local_expr(vty: Val, xloc: Val, a64: Val) -> Val {
    let tag = head(xloc);
    let val = tail(xloc);
    let ptr_p = xa_dwl_ptr_type_p(vty);
    if al_eq(tag, sym("gpr")) {
        if al_truthy(&(ptr_p)) {
            xa_dwl_expr_ptr(val, a64)
        } else if (vty == "val") {
            xa_dwl_expr(val, a64)
        } else {
            xa_dw_u8(al_wrap((80 + xa_dwl_dwreg(val, a64))))
        }
    } else if (al_eq(tag, sym("xmm")) || al_eq(tag, sym("fpr"))) {
        let dwr = (if al_truthy(&(a64)) { al_wrap((64 + val)) } else { al_wrap((17 + val)) });
        if (dwr < 32) {
            xa_dw_u8(al_wrap((80 + dwr)))
        } else {
            concat(xa_dw_u8(144), xa_dw_uleb(dwr))
        }
    } else if al_eq(tag, sym("mem")) {
        let fb = concat(xa_dw_u8(145), xa_dw_sleb(al_wrap((val - 16))));
        if al_truthy(&(ptr_p)) {
            concat(fb, xa_dwc_bytes(reverse(vec![6, 55, 32, 26, 159])))
        } else if (vty == "val") {
            concat(fb, xa_dwc_bytes(reverse(vec![6, 18, 55, 26, 40, 2, 0, 51, 38, 159])))
        } else {
            fb
        }
    } else {
        ""
    }
}

/// Sign-extend an 8-bit unsigned byte `b`.
pub fn xa_dwl_s8(b: Val) -> Val {
    if (b >= 128) {
        al_wrap((b - 256))
    } else {
        b
    }
}

/// Read a signed 32-bit little-endian integer at byte offset `i` of `s`.
pub fn xa_dwl_s32(s: Val, i: Val) -> Val {
    let u = (al_at(s, i) | (al_wrap((al_at(s, al_wrap((i + 1))) << 8)) | (al_wrap((al_at(s, al_wrap((i + 2))) << 16)) | al_wrap((al_at(s, al_wrap((i + 3))) << 24)))));
    if (u >= 2147483648) {
        al_wrap((u - 4294967296))
    } else {
        u
    }
}

/// Skip x86-64 legacy prefixes and optional REX byte: returns `#(op-idx rex has-f2f3)`.
pub fn xa_dwl_x64_pfx(s: Val, i: Val, end: Val, f2f3: Val) -> Val {
    if (i >= end) {
        vec![i, 0, f2f3]
    } else {
        let b = al_at(s, i);
        if al_truthy(&(xa_dwc_legacy_pfx_p(b))) {
            xa_dwl_x64_pfx(s, al_wrap((i + 1)), end, (if al_truthy(&(f2f3)) { f2f3 } else { ((b == 242) || (b == 243)) }))
        } else if ((b >= 64) && (b <= 79)) {
            vec![al_wrap((i + 1)), b, f2f3]
        } else {
            vec![i, 0, f2f3]
        }
    }
}

/// True when x86-64 instruction `[i, end)` of `s` may store to frame slot `[rbp + val, rbp + val + 8)`.
/// When `def-p` is nil (clobber check), unknown/VEX/indexed stores fail closed as t; when `def-p` is t
/// (defining-store check), only proven overlapping stores to `[rbp + disp]` return t.
pub fn xa_dwl_x64_fp_store_p(s: Val, i: Val, end: Val, val: Val, def_p: Val) -> Val {
    let pf = xa_dwl_x64_pfx(s, i, end, None);
    let oi = al_at(pf, 0);
    let rex = al_at(pf, 1);
    let f2f3 = al_at(pf, 2);
    if (oi >= end) {
        None
    } else {
        let op = al_at(s, oi);
        if ((op == 196) || (op == 197)) {
            (!al_truthy(&(def_p)))
        } else if (op == 15) {
            if (al_wrap((oi + 2)) >= end) {
                None
            } else {
                let op2 = al_at(s, al_wrap((oi + 1)));
                let mi = al_wrap((oi + 2));
                let m = al_at(s, mi);
                if ((op2 == 56) || (op2 == 58)) {
                    (!al_truthy(&(def_p)))
                } else {
                    let is_w = (
                        (op2 == 17) ||
                        (
                            (op2 == 19) ||
                            (
                                (op2 == 23) ||
                                (
                                    (op2 == 41) ||
                                    (
                                        (op2 == 43) ||
                                        (
                                            (op2 == 126) ||
                                            (
                                                (op2 == 127) ||
                                                (
                                                    (op2 == 214) ||
                                                    (
                                                        (op2 == 231) ||
                                                        (
                                                            (op2 == 171) ||
                                                            (
                                                                (op2 == 179) ||
                                                                (
                                                                    (op2 == 187) ||
                                                                    (
                                                                        (op2 == 186) ||
                                                                        (
                                                                            (op2 == 164) ||
                                                                            (
                                                                                (op2 == 165) ||
                                                                                (
                                                                                    (op2 == 172) ||
                                                                                    (
                                                                                        (op2 == 173) ||
                                                                                        (
                                                                                            (op2 == 176) ||
                                                                                            (
                                                                                                (op2 == 177) ||
                                                                                                ((op2 == 192) || ((op2 == 193) || ((op2 == 199) || ((op2 >= 144) && (op2 <= 159)))))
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
                    );
                    let sz = if ((op2 == 41) ||
                            (op2 == 43) ||
                            (op2 == 127) ||
                            (op2 == 231) ||
                            ((op2 == 17) && (!al_truthy(&(f2f3))))) {
                        16
                    } else {
                        8
                    };
                    if al_truthy(&(is_w)) {
                        xa_dwl_x64_rbp_hit_p(s, mi, end, m, rex, val, sz, def_p)
                    } else {
                        None
                    }
                }
            }
        } else {
            if (al_wrap((oi + 1)) >= end) {
                None
            } else {
                let mi = al_wrap((oi + 1));
                let m = al_at(s, mi);
                let g = ((m >> 3) & 7);
                let is_w = (
                    ((op < 56) && ((op & 7) < 2)) ||
                    (
                        ((op >= 128) && ((op <= 131) && (!(g == 7)))) ||
                        (
                            (op == 134) ||
                            (
                                (op == 135) ||
                                (
                                    (op == 136) ||
                                    (
                                        (op == 137) ||
                                        (
                                            ((op == 143) && (g == 0)) ||
                                            (
                                                (op == 192) ||
                                                (
                                                    (op == 193) ||
                                                    (
                                                        (op == 198) ||
                                                        (
                                                            (op == 199) ||
                                                            (
                                                                ((op >= 208) && (op <= 211)) ||
                                                                (
                                                                    (((op == 246) || (op == 247)) && ((g == 2) || (g == 3))) ||
                                                                    (((op == 254) || (op == 255)) && (g < 2))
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
                );
                if al_truthy(&(is_w)) {
                    xa_dwl_x64_rbp_hit_p(s, mi, end, m, rex, val, 8, def_p)
                } else {
                    None
                }
            }
        }
    }
}

/// True when ModRM `m` at `mi` targets `[rbp + disp]` overlapping `[rbp + val, rbp + val + 8)` with store width `sz`.
pub fn xa_dwl_x64_rbp_hit_p(s: Val, mi: Val, end: Val, m: Val, rex: Val, val: Val, sz: Val, def_p: Val) -> Val {
    let md = (m >> 6);
    let rm = (m & 7);
    if (!((rex & 1) == 0)) {
        None
    } else if (rm == 5) {
        if ((md == 1) && (al_wrap((mi + 1)) < end)) {
            let d = xa_dwl_s8(al_at(s, al_wrap((mi + 1))));
            ((d < al_wrap((val + 8))) && (al_wrap((d + sz)) > val))
        } else if ((md == 2) && (al_wrap((mi + 4)) < end)) {
            let d = xa_dwl_s32(s, al_wrap((mi + 1)));
            ((d < al_wrap((val + 8))) && (al_wrap((d + sz)) > val))
        } else {
            None
        }
    } else if ((rm == 4) && ((md == 1) || (md == 2)) && (al_wrap((mi + 1)) < end)) {
        let sib = al_at(s, al_wrap((mi + 1)));
        if (!((sib & 7) == 5)) {
            None
        } else if (!(((rex & 2) == 0) && (((sib >> 3) & 7) == 4))) {
            (!al_truthy(&(def_p)))
        } else if ((md == 1) && (al_wrap((mi + 2)) < end)) {
            let d = xa_dwl_s8(al_at(s, al_wrap((mi + 2))));
            ((d < al_wrap((val + 8))) && (al_wrap((d + sz)) > val))
        } else if ((md == 2) && (al_wrap((mi + 5)) < end)) {
            let d = xa_dwl_s32(s, al_wrap((mi + 2)));
            ((d < al_wrap((val + 8))) && (al_wrap((d + sz)) > val))
        } else {
            None
        }
    } else {
        None
    }
}

/// True when 32-bit AArch64 instruction `w` may store to frame slot `[x29 + val, x29 + val + 8)`.
/// Tracks `x16`/`x17` relative to `x29` via `x16o`/`x17o`; fails closed as `(not def-p)` on untracked base or writeback.
pub fn xa_dwl_a64_fp_store_p(w: Val, val: Val, x16o: Val, x17o: Val, def_p: Val) -> Val {
    let op0 = ((w >> 25) & 15);
    if (!((op0 & 5) == 4)) {
        None
    } else {
        let rn = ((w >> 5) & 31);
        let v = (!((w & 67108864) == 0));
        let has_b = ((rn == 29) || ((rn == 16) || (rn == 17)));
        let boff = (if (rn == 29) { 0 } else { (if (rn == 16) { x16o } else { (if (rn == 17) { x17o } else { None }) }) });
        if (!al_truthy(&(has_b))) {
            None
        } else if ((w & 973078528) == 671088640) {
            if (!((w & 4194304) == 0)) {
                None
            } else if boff.is_none() {
                (!al_truthy(&(def_p)))
            } else {
                let imm7 = ((w >> 15) & 127);
                let si7 = (if (imm7 >= 64) { al_wrap((imm7 - 128)) } else { imm7 });
                let opc = ((w >> 30) & 3);
                let sc = (if al_truthy(&(v)) { al_wrap((4 << (opc & 63))) } else { (if (opc == 2) { 8 } else { 4 }) });
                let d = al_wrap((boff + al_wrap((si7 * sc))));
                ((d < al_wrap((val + 8))) && (al_wrap((d + al_wrap((2 * sc)))) > val))
            }
        } else if ((w & 989855744) == 939524096) {
            let opc = ((w >> 22) & 3);
            if (!((opc == 0) || (al_truthy(&(v)) && (opc == 2)))) {
                None
            } else if (boff.is_none() || (!((w & 3072) == 0))) {
                (!al_truthy(&(def_p)))
            } else {
                let imm9 = ((w >> 12) & 511);
                let d = al_wrap((boff + (if (imm9 >= 256) { al_wrap((imm9 - 512)) } else { imm9 })));
                let sz = (if (al_truthy(&(v)) && (opc == 2)) { 16 } else { al_wrap((1 << (((w >> 30) & 3) & 63))) });
                ((d < al_wrap((val + 8))) && (al_wrap((d + sz)) > val))
            }
        } else if ((w & 989855744) == 956301312) {
            let opc = ((w >> 22) & 3);
            if (!((opc == 0) || (al_truthy(&(v)) && (opc == 2)))) {
                None
            } else if boff.is_none() {
                (!al_truthy(&(def_p)))
            } else {
                let imm12 = ((w >> 10) & 4095);
                let sz = (if (al_truthy(&(v)) && (opc == 2)) { 16 } else { al_wrap((1 << (((w >> 30) & 3) & 63))) });
                let d = al_wrap((boff + al_wrap((imm12 * sz))));
                ((d < al_wrap((val + 8))) && (al_wrap((d + sz)) > val))
            }
        } else {
            None
        }
    }
}

/// Update tracked `(x16-off . x17-off)` offsets relative to `x29` after 32-bit AArch64 instruction `w` with `eff`.
pub fn xa_dwl_a64_track_x1617(w: Val, eff: Val, x16o: Val, x17o: Val) -> Val {
    let k = head(eff);
    let wm = (if (k == 1) { head(tail(eff)) } else { (if (k == 2) { xa_dwl_a64_bit(head(tail(eff))) } else { -1 }) });
    let n16 = (if ((wm < 0) || (!((wm & 65536) == 0))) { None } else { x16o });
    let n17 = (if ((wm < 0) || (!((wm & 131072) == 0))) { None } else { x17o });
    let hi9 = (w & 4286578688);
    let is_add = (hi9 == 2432696320);
    let is_sub = (hi9 == 3506438144);
    if (!(al_truthy(&(is_add)) || al_truthy(&(is_sub)))) {
        cons(n16, n17)
    } else {
        let rd = (w & 31);
        let rn = ((w >> 5) & 31);
        if (!((rd == 16) || (rd == 17))) {
            cons(n16, n17)
        } else {
            let base = (if (rn == 29) { 0 } else { (if (rn == 16) { x16o } else { (if (rn == 17) { x17o } else { None }) }) });
            let imm12 = ((w >> 10) & 4095);
            let sh = ((w >> 22) & 1);
            let mag = (if (sh == 1) { al_wrap((imm12 << 12)) } else { imm12 });
            let nv = (if base.is_none() { None } else { (if al_truthy(&(is_add)) { al_wrap((base + mag)) } else { al_wrap((base - mag)) }) });
            if (rd == 16) {
                cons(nv, n17)
            } else {
                cons(n16, nv)
            }
        }
    }
}

/// Bitmask of XMM registers written by x86-64 instruction `[i, end)` of `s`, or -1 when unknown/VEX.
pub fn xa_dwl_fp_write_mask_x64(s: Val, i: Val, end: Val) -> Val {
    let pf = xa_dwl_x64_pfx(s, i, end, None);
    let oi = al_at(pf, 0);
    let rex = al_at(pf, 1);
    let f2f3 = al_at(pf, 2);
    if (oi >= end) {
        0
    } else {
        let op = al_at(s, oi);
        if ((op == 196) || (op == 197)) {
            -1
        } else if (!(op == 15)) {
            0
        } else if (al_wrap((oi + 2)) >= end) {
            0
        } else {
            let op2 = al_at(s, al_wrap((oi + 1)));
            let m = al_at(s, al_wrap((oi + 2)));
            let reg = xa_dwl_reg(m, rex);
            let mod3 = ((m >> 6) == 3);
            if ((op2 == 16) ||
                ((op2 >= 18) && (op2 <= 22)) ||
                (op2 == 40) ||
                (op2 == 42) ||
                ((op2 >= 81) && (op2 <= 95)) ||
                (op2 == 110) ||
                (op2 == 111) ||
                ((op2 == 126) && al_truthy(&(f2f3))) ||
                (op2 == 194) ||
                (op2 == 198) ||
                ((op2 >= 208) && (op2 <= 213)) ||
                ((op2 >= 216) && (op2 <= 255))) {
                xa_dwl_bit(reg)
            } else if ((op2 == 17) || (op2 == 41) || (op2 == 127) || (op2 == 214)) {
                if al_truthy(&(mod3)) {
                    xa_dwl_bit(xa_dwl_rm(m, rex))
                } else {
                    0
                }
            } else if (op2 == 126) {
                0
            } else if ((op2 == 46) ||
                (op2 == 47) ||
                (op2 == 44) ||
                (op2 == 45) ||
                (op2 == 80) ||
                (op2 == 197) ||
                (op2 == 215) ||
                (op2 == 5) ||
                (op2 == 11) ||
                (op2 == 31) ||
                (op2 == 49) ||
                (op2 == 162) ||
                (op2 == 163) ||
                ((op2 >= 64) && (op2 <= 79)) ||
                ((op2 >= 128) && (op2 <= 159)) ||
                (op2 == 164) ||
                (op2 == 165) ||
                (op2 == 171) ||
                (op2 == 172) ||
                (op2 == 173) ||
                (op2 == 175) ||
                (op2 == 179) ||
                (op2 == 182) ||
                (op2 == 183) ||
                (op2 == 184) ||
                (op2 == 186) ||
                (op2 == 187) ||
                (op2 == 188) ||
                (op2 == 189) ||
                (op2 == 190) ||
                (op2 == 191) ||
                ((op2 >= 200) && (op2 <= 207))) {
                0
            } else {
                -1
            }
        }
    }
}

/// Bitmask of AArch64 FP/SIMD registers `v0..v31` written by 32-bit instruction `w`, or -1 when unknown.
pub fn xa_dwl_fp_write_mask_a64(w: Val) -> Val {
    let op0 = ((w >> 25) & 15);
    if ((op0 & 7) == 7) {
        if (((w & 4280351751) == 505421824) || ((w & 4280290304) == 505414656)) {
            0
        } else {
            al_wrap((1 << ((w & 31) & 63)))
        }
    } else if ((op0 & 5) == 4) {
        if ((w & 67108864) == 0) {
            0
        } else {
            let rt = (w & 31);
            let rt2 = ((w >> 10) & 31);
            if ((w & 973078528) == 671088640) {
                if (!((w & 4194304) == 0)) {
                    (al_wrap((1 << (rt & 63))) | al_wrap((1 << (rt2 & 63))))
                } else {
                    0
                }
            } else if (((w & 989855744) == 939524096) || ((w & 989855744) == 956301312)) {
                let opc = ((w >> 22) & 3);
                if ((opc == 0) || (opc == 2)) {
                    0
                } else {
                    al_wrap((1 << (rt & 63)))
                }
            } else if ((w & 989855744) == 402653184) {
                al_wrap((1 << (rt & 63)))
            } else {
                -1
            }
        }
    } else {
        0
    }
}

/// Map each instruction's end offset `nxt` to its start offset `rel` across `[off, off + fnlen)`.
pub fn xa_dwl_prev_map(s: Val, off: Val, fnlen: Val, rel: Val, m: Val, a64: Val) -> Val {
    if (rel >= fnlen) {
        m
    } else {
        let pk = if al_truthy(&(a64)) {
            xa_dwa_decode(s, al_wrap((off + rel)), al_wrap((off + fnlen)))
        } else {
            xa_dwc_decode(s, al_wrap((off + rel)), al_wrap((off + fnlen)))
        };
        if (pk == 0) {
            m
        } else {
            let nxt = al_wrap((rel + xa_dwc_pk_len(pk)));
            xa_dwl_prev_map(s, off, fnlen, nxt, map_put(m, nxt, rel), a64)
        }
    }
}

/// True when the single machine instruction `[i, end)` of `s` writes the register in `xloc` (`gpr`/`xmm`/`fpr`),
/// or unconditionally true for `mem` locations.
pub fn xa_dwl_inst_writes_loc_p(s: Val, i: Val, end: Val, xloc: Val, a64: Val) -> Val {
    let tag = head(xloc);
    if al_eq(tag, sym("mem")) {
        true
    } else if al_eq(tag, sym("gpr")) {
        let r = tail(xloc);
        let bit = (if al_truthy(&(a64)) { xa_dwl_a64_bit(r) } else { xa_dwl_bit(r) });
        let eff = if al_truthy(&(a64)) {
            xa_dwl_effect_a64(xa_dwa_word(s, i))
        } else {
            xa_dwl_effect(s, i, end)
        };
        let k = head(eff);
        if (k == 1) {
            (!((head(tail(eff)) & bit) == 0))
        } else if (k == 2) {
            (head(tail(eff)) == r)
        } else if (k == 3) {
            (if (r == 0) { true } else { (if al_truthy(&(a64)) { (r == 1) } else { (r == 2) }) })
        } else {
            None
        }
    } else {
        let r = tail(xloc);
        let w = (if al_truthy(&(a64)) { xa_dwa_word(s, i) } else { 0 });
        let eff = (if al_truthy(&(a64)) { xa_dwl_effect_a64(w) } else { xa_dwl_effect(s, i, end) });
        let fpm = if al_truthy(&(a64)) {
            xa_dwl_fp_write_mask_a64(w)
        } else {
            xa_dwl_fp_write_mask_x64(s, i, end)
        };
        if (head(eff) == 3) {
            (r == 0)
        } else if (fpm < 0) {
            None
        } else {
            (!((fpm & al_wrap((1 << (r & 63)))) == 0))
        }
    }
}

/// Collect sorted addresses of jump-table landing labels (`xjta_`/`xjtd_`/`xjtb_`) in `tbl` within `[lo, hi)`.
pub fn xa_dwl_jt_addrs(lbls: Val, tbl: Val, lo: Val, hi: Val, acc: Val) -> Val {
    if lbls.is_none() {
        xa_dwc_isort(acc)
    } else {
        let l = head(lbls);
        if (stringp(l) &&
            (al_truthy(&(xa_dw_prefix_p(l, "xjta_"))) ||
                al_truthy(&(xa_dw_prefix_p(l, "xjtd_"))) ||
                al_truthy(&(xa_dw_prefix_p(l, "xjtb_"))))) {
            let a = xa_dw_lbl_addr(tbl.get(l));
            xa_dwl_jt_addrs(tail(lbls), tbl, lo, hi, (if (numberp(a) && (a >= lo) && (a < hi)) { cons(a, acc) } else { acc }))
        } else {
            xa_dwl_jt_addrs(tail(lbls), tbl, lo, hi, acc)
        }
    }
}

/// Mark any jump-table landing addresses in `jts` falling within `[flo, fhi)` as internal branch targets in `tcnt`.
pub fn xa_dwl_add_jt_targets(jts: Val, flo: Val, fhi: Val, tcnt: Val) -> Val {
    if (jts.is_none() || (head(jts) >= fhi)) {
        tcnt
    } else if (head(jts) < flo) {
        xa_dwl_add_jt_targets(tail(jts), flo, fhi, tcnt)
    } else {
        let rel = al_wrap((head(jts) - flo));
        xa_dwl_add_jt_targets(tail(jts), flo, fhi, map_put(tcnt, rel, al_wrap(((if tcnt.contains_key(rel) { tcnt.get(rel) } else { 0 }) + 1))))
    }
}

/// Collect offsets immediately following no-fall-through instructions in decoded list `decs` of `[off, off+fnlen)`.
pub fn xa_dwl_nofall_set(s: Val, off: Val, decs: Val, m: Val, a64: Val) -> Val {
    if decs.is_none() {
        m
    } else {
        let d = head(decs);
        let rel = head(d);
        let pk = tail(d);
        let nxt = al_wrap((rel + xa_dwc_pk_len(pk)));
        let eff = if al_truthy(&(a64)) {
            xa_dwl_effect_a64(xa_dwa_word(s, al_wrap((off + rel))))
        } else {
            xa_dwl_effect(s, al_wrap((off + rel)), al_wrap((off + nxt)))
        };
        xa_dwl_nofall_set(s, off, tail(decs), (if (head(eff) == 0) { map_put(m, nxt, true) } else { m }), a64)
    }
}

/// True when decoded instruction `pk` tears down or modifies the frame pointer (`rbp`/`x29`).
pub fn xa_dwl_frame_teardown_p(pk: Val, a64: Val) -> Val {
    let kind = xa_dwc_pk_kind(pk);
    if al_truthy(&(a64)) {
        ((kind == 5) || ((kind == 6) || ((kind == 14) || ((kind == 15) || (kind == 20)))))
    } else {
        (
            (kind == 5) ||
            (
                (kind == 6) ||
                (
                    (kind == 7) ||
                    ((kind == 14) || ((kind == 15) || ((kind == 17) || ((kind == 2) && (xa_dwc_pk_arg(pk) == 5)))))
                )
            )
        )
    }
}

/// Walk final machine code `[off + i, off + fnlen)` to find the sound end offset of a local variable at `xloc`,
/// stopping at overwrites (GPR/FPR/frame-slot), calls, frame teardown, unknown ops, terminators, and branch targets.
pub fn xa_dwl_local_end_off(s: Val, off: Val, fnlen: Val, i: Val, start_off: Val, tcnt: Val, xloc: Val, x16o: Val, x17o: Val, a64: Val) -> Val {
    if ((i >= fnlen) || ((i > start_off) && mapp(tcnt) && tcnt.contains_key(i))) {
        i
    } else {
        let pk = if al_truthy(&(a64)) {
            xa_dwa_decode(s, al_wrap((off + i)), al_wrap((off + fnlen)))
        } else {
            xa_dwc_decode(s, al_wrap((off + i)), al_wrap((off + fnlen)))
        };
        if (pk == 0) {
            i
        } else {
            let nxt = al_wrap((i + xa_dwc_pk_len(pk)));
            let tag = head(xloc);
            let w = (if al_truthy(&(a64)) { xa_dwa_word(s, al_wrap((off + i))) } else { 0 });
            let eff = if al_truthy(&(a64)) {
                xa_dwl_effect_a64(w)
            } else {
                xa_dwl_effect(s, al_wrap((off + i)), al_wrap((off + nxt)))
            };
            let k = head(eff);
            if al_eq(tag, sym("mem")) {
                let td = xa_dwl_frame_teardown_p(pk, a64);
                if (al_truthy(&(td)) || (k == 4)) {
                    i
                } else if (k == 0) {
                    nxt
                } else if al_truthy(&(if al_truthy(&(a64)) {
                    xa_dwl_a64_fp_store_p(w, tail(xloc), x16o, x17o, None)
                } else {
                    xa_dwl_x64_fp_store_p(s, al_wrap((off + i)), al_wrap((off + nxt)), tail(xloc), None)
                })) {
                    i
                } else {
                    let nx = (if al_truthy(&(a64)) { xa_dwl_a64_track_x1617(w, eff, x16o, x17o) } else { None });
                    xa_dwl_local_end_off(s, off, fnlen, nxt, start_off, tcnt, xloc, (if al_truthy(&(a64)) { head(nx) } else { None }), (if al_truthy(&(a64)) { tail(nx) } else { None }), a64)
                }
            } else if (k == 4) {
                i
            } else if (k == 0) {
                nxt
            } else if al_eq(tag, sym("gpr")) {
                let r = tail(xloc);
                let bit = (if al_truthy(&(a64)) { xa_dwl_a64_bit(r) } else { xa_dwl_bit(r) });
                let cs = xa_dws_cs_gpr_p(r, a64);
                if ((k == 3) && (!al_truthy(&(cs)))) {
                    i
                } else if ((k == 1) && (!((head(tail(eff)) & bit) == 0))) {
                    i
                } else if ((k == 2) && (head(tail(eff)) == r)) {
                    i
                } else {
                    xa_dwl_local_end_off(s, off, fnlen, nxt, start_off, tcnt, xloc, x16o, x17o, a64)
                }
            } else {
                let r = tail(xloc);
                let cs_fp = (if al_truthy(&(a64)) { ((r >= 8) && (r <= 15)) } else { None });
                let fpm = if al_truthy(&(a64)) {
                    xa_dwl_fp_write_mask_a64(w)
                } else {
                    xa_dwl_fp_write_mask_x64(s, al_wrap((off + i)), al_wrap((off + nxt)))
                };
                if ((k == 3) && (!al_truthy(&(cs_fp)))) {
                    i
                } else if ((fpm < 0) || (!((fpm & al_wrap((1 << (r & 63)))) == 0))) {
                    i
                } else {
                    xa_dwl_local_end_off(s, off, fnlen, nxt, start_off, tcnt, xloc, x16o, x17o, a64)
                }
            }
        }
    }
}

/// Recover `(x16o . x17o)` offsets relative to `x29` from up to two straight-line AArch64 instructions before `rel`.
pub fn xa_dwl_a64_prev_x1617(s: Val, off: Val, rel: Val, tcnt: Val, nofall: Val, pmap: Val) -> Val {
    let p1 = if (mapp(pmap) &&
            (!(mapp(tcnt) && tcnt.contains_key(rel))) &&
            (!(mapp(nofall) && nofall.contains_key(rel)))) {
        pmap.get(rel)
    } else {
        None
    };
    if (!numberp(p1)) {
        cons(None, None)
    } else {
        let p2 = if ((!(mapp(tcnt) && tcnt.contains_key(p1))) && (!(mapp(nofall) && nofall.contains_key(p1)))) {
            pmap.get(p1)
        } else {
            None
        };
        let st0 = if numberp(p2) {
            {
                let w2 = xa_dwa_word(s, al_wrap((off + p2)));
                xa_dwl_a64_track_x1617(w2, xa_dwl_effect_a64(w2), None, None)
            }
        } else {
            cons(None, None)
        };
        let w1 = xa_dwa_word(s, al_wrap((off + p1)));
        xa_dwl_a64_track_x1617(w1, xa_dwl_effect_a64(w1), head(st0), tail(st0))
    }
}

/// True when a proven straight-line store to frame slot `[fp + val, fp + val + 8)` precedes `cur` within `steps`
/// instructions without crossing a branch target, call, frame teardown, or unknown instruction.
pub fn xa_dwl_mem_written_p(s: Val, off: Val, fnlen: Val, cur: Val, soff: Val, val: Val, tcnt: Val, nofall: Val, pmap: Val, a64: Val, steps: Val) -> Val {
    if ((steps <= 0) ||
        ((cur < soff) &&
            ((mapp(tcnt) && tcnt.contains_key(cur)) || (mapp(nofall) && nofall.contains_key(cur))))) {
        None
    } else {
        let prel = (if mapp(pmap) { pmap.get(cur) } else { None });
        if (!numberp(prel)) {
            None
        } else {
            let pk = if al_truthy(&(a64)) {
                xa_dwa_decode(s, al_wrap((off + prel)), al_wrap((off + fnlen)))
            } else {
                xa_dwc_decode(s, al_wrap((off + prel)), al_wrap((off + fnlen)))
            };
            if ((pk == 0) || al_truthy(&(xa_dwl_frame_teardown_p(pk, a64)))) {
                None
            } else {
                let w = (if al_truthy(&(a64)) { xa_dwa_word(s, al_wrap((off + prel))) } else { 0 });
                let eff = if al_truthy(&(a64)) {
                    xa_dwl_effect_a64(w)
                } else {
                    xa_dwl_effect(s, al_wrap((off + prel)), al_wrap((off + cur)))
                };
                let k = head(eff);
                if ((k == 0) || (k == 3) || (k == 4)) {
                    None
                } else if al_truthy(&(if al_truthy(&(a64)) {
                    {
                        let xo = xa_dwl_a64_prev_x1617(s, off, prel, tcnt, nofall, pmap);
                        xa_dwl_a64_fp_store_p(w, val, head(xo), tail(xo), true)
                    }
                } else {
                    xa_dwl_x64_fp_store_p(s, al_wrap((off + prel)), al_wrap((off + cur)), val, true)
                })) {
                    true
                } else {
                    xa_dwl_mem_written_p(s, off, fnlen, prel, soff, val, tcnt, nofall, pmap, a64, al_wrap((steps - 1)))
                }
            }
        }
    }
}

/// Find the first label in `lbls` that has an entry in `m`, returning `(lbl . val)` or nil.
pub fn xa_dwl_find_fn_entry(lbls: Val, m: Val) -> Val {
    if (lbls.is_none() || (!mapp(m))) {
        None
    } else if m.contains_key(head(lbls)) {
        cons(head(lbls), m.get(head(lbls)))
    } else {
        xa_dwl_find_fn_entry(tail(lbls), m)
    }
}

/// Append one `.debug_loc` single-range list `(saddr, eaddr, expr)` at offset `pos`, returning `(bytes . relocs)`.
pub fn xa_dwl_one_loclist(saddr: Val, eaddr: Val, expr: Val, pos: Val, rel1: Val) -> Val {
    let bytes = xa_dw_join(vec![xa_dw_u64(saddr), xa_dw_u64(eaddr), xa_dw_u16(expr.len()), expr, xa_dw_u64(0), xa_dw_u64(0)]);
    let rels = (if rel1.is_none() { None } else { vec![cons(al_wrap((pos + 8)), rel1), cons(pos, rel1)] });
    cons(bytes, rels)
}

/// Validate one local record `rec` at its `xdbg_vs_*` start address, verifying branch-target, no-fall-through, and
/// preceding-instruction register/frame-slot write checks; returns `#(nm file line vty saddr eaddr expr nil)` or nil.
pub fn xa_dwl_try_one_var(rec: Val, fstarts: Val, flo: Val, fhi: Val, img: Val, vb: Val, tcnt: Val, nofall: Val, pmap: Val, a64: Val) -> Val {
    let idx = al_at(rec, 0);
    let saddr = (if mapp(fstarts) { fstarts.get(idx) } else { None });
    if ((!numberp(saddr)) || (saddr < flo) || (saddr >= fhi)) {
        None
    } else {
        let soff = al_wrap((saddr - flo));
        if ((mapp(tcnt) && tcnt.contains_key(soff)) || (mapp(nofall) && nofall.contains_key(soff))) {
            None
        } else {
            let xloc = al_at(rec, 5);
            let off = al_wrap((flo - vb));
            let fnlen = al_wrap((fhi - flo));
            let prel = (if mapp(pmap) { pmap.get(soff) } else { None });
            let w_ok = if al_eq(head(xloc), sym("mem")) {
                xa_dwl_mem_written_p(img, off, fnlen, soff, soff, tail(xloc), tcnt, nofall, pmap, a64, 4)
            } else {
                if numberp(prel) {
                    xa_dwl_inst_writes_loc_p(img, al_wrap((off + prel)), al_wrap((off + soff)), xloc, a64)
                } else {
                    None
                }
            };
            if (!al_truthy(&(w_ok))) {
                None
            } else {
                let eoff = xa_dwl_local_end_off(img, off, fnlen, soff, soff, tcnt, xloc, None, None, a64);
                let eaddr = al_wrap((flo + eoff));
                let expr = xa_dwl_local_expr(al_at(rec, 4), xloc, a64);
                if ((eaddr <= saddr) || (eaddr > fhi) || (expr.len() == 0)) {
                    None
                } else {
                    vec![al_at(rec, 1), al_at(rec, 2), al_at(rec, 3), al_at(rec, 4), saddr, eaddr, expr, None]
                }
            }
        }
    }
}

/// Collect raw local variable records for one function, falling back to the boxed `val` record (slot 7) if an
/// unboxed candidate fails machine-byte verification.
pub fn xa_dwl_collect_raw_vars(recs: Val, fstarts: Val, flo: Val, fhi: Val, img: Val, vb: Val, tcnt: Val, nofall: Val, pmap: Val, a64: Val, acc: Val) -> Val {
    if recs.is_none() {
        reverse(acc)
    } else {
        let rec = head(recs);
        let hit0 = xa_dwl_try_one_var(rec, fstarts, flo, fhi, img, vb, tcnt, nofall, pmap, a64);
        let fb = (if (hit0.is_none() && (rec.len() > 7)) { al_at(rec, 7) } else { None });
        let hit = (if (!hit0.is_none()) { hit0 } else { (if vecp(fb) { xa_dwl_try_one_var(fb, fstarts, flo, fhi, img, vb, tcnt, nofall, pmap, a64) } else { None }) });
        xa_dwl_collect_raw_vars(tail(recs), fstarts, flo, fhi, img, vb, tcnt, nofall, pmap, a64, (if hit.is_none() { acc } else { cons(hit, acc) }))
    }
}

/// Clip any earlier local record in `done` with the same name as `nm` that overlaps `[inner-s, inner-e)`.
pub fn xa_dwl_clip_outer(done: Val, nm: Val, inner_s: Val, inner_e: Val, acc: Val) -> Val {
    if done.is_none() {
        reverse(acc)
    } else {
        let it = head(done);
        if ((al_at(it, 0) == nm) && (al_at(it, 4) < inner_e) && (al_at(it, 5) > inner_s)) {
            xa_dwl_clip_outer(tail(done), nm, inner_s, inner_e, (if (al_at(it, 4) < inner_s) { cons(
                vec![
                    al_at(it, 0),
                    al_at(it, 1),
                    al_at(it, 2),
                    al_at(it, 3),
                    al_at(it, 4),
                    inner_s,
                    al_at(it, 6),
                    al_at(it, 7)
                ],
                acc
            ) } else { (if (al_at(it, 5) > inner_e) { cons(
                vec![
                    al_at(it, 0),
                    al_at(it, 1),
                    al_at(it, 2),
                    al_at(it, 3),
                    inner_e,
                    al_at(it, 5),
                    al_at(it, 6),
                    al_at(it, 7)
                ],
                acc
            ) } else { acc }) }))
        } else {
            xa_dwl_clip_outer(tail(done), nm, inner_s, inner_e, cons(it, acc))
        }
    }
}

/// Resolve shadowed `let` bindings in `raws`: mark each shadowed inner binding for `DW_TAG_lexical_block` and clip
/// any overlapping earlier binding of the same name while preserving disjoint sibling-branch bindings.
pub fn xa_dwl_resolve_shadows(raws: Val, seen: Val, done: Val) -> Val {
    if raws.is_none() {
        done
    } else {
        let it = head(raws);
        let nm = al_at(it, 0);
        if seen.contains_key(nm) {
            let done1 = xa_dwl_clip_outer(done, nm, al_at(it, 4), al_at(it, 5), None);
            let nit = vec![
                al_at(it, 0),
                al_at(it, 1),
                al_at(it, 2),
                al_at(it, 3),
                al_at(it, 4),
                al_at(it, 5),
                al_at(it, 6),
                true
            ];
            xa_dwl_resolve_shadows(tail(raws), seen, append(done1, vec![nit]))
        } else {
            xa_dwl_resolve_shadows(tail(raws), map_put(seen, nm, true), append(done, vec![it]))
        }
    }
}

/// Emit `.debug_loc` entries for shadow-resolved local records, producing
/// `#(nm file line vty loc-off expr-or-nil block-p saddr eaddr)`: `(entries pos loc rels)`.
pub fn xa_dwl_emit_var_locs(items: Val, pos: Val, loc: Val, rels: Val, rel1: Val, acc: Val) -> Val {
    if items.is_none() {
        vec![reverse(acc), pos, loc, rels]
    } else {
        let it = head(items);
        let saddr = al_at(it, 4);
        let eaddr = al_at(it, 5);
        let ll = xa_dwl_one_loclist(saddr, eaddr, al_at(it, 6), pos, rel1);
        xa_dwl_emit_var_locs(tail(items), al_wrap((pos + head(ll).len())), cons(head(ll), loc), append(tail(ll), rels), rel1, cons(
            vec![al_at(it, 0), al_at(it, 1), al_at(it, 2), al_at(it, 3), pos, None, al_at(it, 7), saddr, eaddr],
            acc
        ))
    }
}

/// Build `DW_TAG_variable` entries for one function's resolved locals using branch-target, no-fall-through, and
/// preceding-instruction write guards. Fails closed (drops locals) when instruction decoding fails.
pub fn xa_dwl_fn_vars(recs: Val, fstarts: Val, flo: Val, fhi: Val, img: Val, vb: Val, pos: Val, loc: Val, rels: Val, a64: Val, rel1: Val, jts: Val, acc: Val) -> Val {
    let off = al_wrap((flo - vb));
    let fnlen = al_wrap((fhi - flo));
    let dec = xa_dwc_fn_decode(img, off, al_wrap((off + fnlen)), off, None, a64);
    if (!al_truthy(&(head(dec)))) {
        vec![None, pos, loc, rels]
    } else {
        let decs = reverse(tail(dec));
        let tcnt0 = xa_dwl_target_counts(xa_dwc_fn_targets(decs, fnlen, None, a64), HashMap::new());
        let tcnt = xa_dwl_add_jt_targets(jts, flo, fhi, tcnt0);
        let nofall = xa_dwl_nofall_set(img, off, decs, HashMap::new(), a64);
        let pmap = xa_dwl_prev_map(img, off, fnlen, 0, HashMap::new(), a64);
        let raws = xa_dwl_collect_raw_vars(recs, fstarts, flo, fhi, img, vb, tcnt, nofall, pmap, a64, None);
        let resolved = xa_dwl_resolve_shadows(raws, HashMap::new(), None);
        xa_dwl_emit_var_locs(resolved, pos, loc, rels, rel1, acc)
    }
}

/// Parameter location-list relocations for Mach-O 64 (`rel1` non-nil) across ranges `rs` starting at `pos`.
pub fn xa_dwl_param_loc_rels(rs: Val, pos: Val, rel1: Val, ptr_p: Val, acc: Val) -> Val {
    if (rs.is_none() || rel1.is_none()) {
        acc
    } else {
        let r = head(rs);
        let e = if al_truthy(&(ptr_p)) {
            xa_dwl_expr_ptr(nth(2, r), true)
        } else {
            xa_dwl_expr(nth(2, r), true)
        };
        let esz = al_wrap((18 + e.len()));
        xa_dwl_param_loc_rels(tail(rs), al_wrap((pos + esz)), rel1, ptr_p, cons(cons(al_wrap((pos + 8)), rel1), cons(cons(pos, rel1), acc)))
    }
}

/// Normalize a type-table parameter type into a DWARF type-map key (`"struct:<name>"`, `"data:<name>"`, or `"val"`).
pub fn xa_dwl_param_type_key(ty: Val) -> Val {
    if stringp(ty) {
        let s = string_downcase(ty);
        if (al_truthy(&(xa_dw_prefix_p(s, "struct:"))) || al_truthy(&(xa_dw_prefix_p(s, "data:")))) {
            s
        } else {
            "val"
        }
    } else if symbolp(ty) {
        xa_dwl_param_type_key(symbol_to_string(ty))
    } else if pairp(ty) {
        xa_dwl_param_type_key(head(ty))
    } else {
        "val"
    }
}

/// Parameter type-key list for function `name` from `ftypes` (nil when unavailable).
pub fn xa_dwl_fn_ptypes(name: Val, ftypes: Val) -> Val {
    let hit = (if ftypes.is_none() { None } else { xa_sb_get(name, ftypes) });
    if (pairp(hit) && pairp(tail(hit)) && pairp(head(tail(hit)))) {
        head(tail(hit))
    } else {
        None
    }
}

/// Like `xa-dwl-fn-params`, also collecting Mach-O 64 `rel1` relocations on `.debug_loc` range entries and
/// carrying per-parameter type keys `(list name loc-off-or-nil ty-key)`.
pub fn xa_dwl_fn_params_rel(names: Val, ptys: Val, ranges: Val, base: Val, pos: Val, loc: Val, rels: Val, acc: Val, a64: Val, rel1: Val) -> Val {
    if names.is_none() {
        vec![reverse(acc), pos, loc, rels]
    } else {
        let rs = (if pairp(ranges) { head(ranges) } else { None });
        let tk = (if pairp(ptys) { xa_dwl_param_type_key(head(ptys)) } else { "val" });
        let pt1 = (if pairp(ptys) { tail(ptys) } else { None });
        if rs.is_none() {
            xa_dwl_fn_params_rel(tail(names), pt1, (if pairp(ranges) { tail(ranges) } else { None }), base, pos, loc, rels, cons(vec![head(names), None, tk], acc), a64, rel1)
        } else {
            let ptr_p = xa_dwl_ptr_type_p(tk);
            let ll = xa_dwl_loclist(rs, base, None, a64, ptr_p);
            let pr = xa_dwl_param_loc_rels(rs, pos, rel1, ptr_p, rels);
            xa_dwl_fn_params_rel(tail(names), pt1, tail(ranges), base, al_wrap((pos + ll.len())), cons(ll, loc), pr, cons(vec![head(names), pos, tk], acc), a64, rel1)
        }
    }
}

/// Compute both formal parameters and local variables for all user records `fs`:
/// returns `#(param-map var-map debug-loc-bytes loc-rels)`.
pub fn xa_dwl_cu_all(fs: Val, funs: Val, ftypes: Val, img: Val, vb: Val, fn_locals_map: Val, var_starts: Val, jts: Val, a64: Val, rel1: Val, pm: Val, vm: Val, pos: Val, loc: Val, rels: Val) -> Val {
    if fs.is_none() {
        vec![pm, vm, xa_dw_join(reverse(loc)), rels]
    } else {
        let f = head(fs);
        let flo = al_at(f, 0);
        let fhi = al_at(f, 1);
        let jts1 = xa_dws_skip_below(jts, flo);
        let pnames = if ((!funs.is_none()) &&
                al_truthy(&(al_at(f, 3))) &&
                (al_at(f, 6) == 0) &&
                (!(al_truthy(&(xa_dwl_f64_fn_p(al_at(f, 2), ftypes)))))) {
            xa_dwl_params(xa_sb_get_val(al_at(f, 2), funs))
        } else {
            None
        };
        let ptys = (if pnames.is_none() { None } else { xa_dwl_fn_ptypes(al_at(f, 2), ftypes) });
        let pr = if pnames.is_none() {
            vec![None, pos, loc, rels]
        } else {
            xa_dwl_fn_params_rel(pnames, ptys, xa_dwl_fn_locs(img, al_wrap((flo - vb)), al_wrap((fhi - flo)), pnames.len(), a64), flo, pos, loc, rels, None, a64, rel1)
        };
        let pm1 = (if (nth(0, pr)).is_none() { pm } else { map_put(pm, flo, nth(0, pr)) });
        let lhit = if (al_truthy(&(al_at(f, 3))) && mapp(fn_locals_map)) {
            xa_dwl_find_fn_entry(al_at(f, 7), fn_locals_map)
        } else {
            None
        };
        let vr = if lhit.is_none() {
            vec![None, nth(1, pr), nth(2, pr), nth(3, pr)]
        } else {
            xa_dwl_fn_vars(tail(lhit), (if mapp(var_starts) { var_starts.get(head(lhit)) } else { None }), flo, fhi, img, vb, nth(1, pr), nth(2, pr), nth(3, pr), a64, rel1, jts1, None)
        };
        let vm1 = (if (nth(0, vr)).is_none() { vm } else { map_put(vm, flo, nth(0, vr)) });
        xa_dwl_cu_all(tail(fs), funs, ftypes, img, vb, fn_locals_map, var_starts, jts1, a64, rel1, pm1, vm1, nth(1, vr), nth(2, vr), nth(3, vr))
    }
}

