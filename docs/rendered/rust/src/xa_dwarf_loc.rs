// [Alien pure view (rust) | 34 fns, 0 structs | 0 effectful]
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
impl<T> AlienTruthy for [T] { fn is_alien_truthy(&self) -> bool { true } }
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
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

/// True when a type-table parameter type is `f64` (aliases are already resolved there; a refinement keeps the base
/// type at its head).
pub fn xa_dwl_f64_type_p(ty: Val) -> Val {
    if stringp(ty) {
        (ty == "f64")
    } else if symbolp(ty) {
        (symbol_to_string(ty) == "f64")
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

/// Mask of the registers a call may change: rax, rcx, rdx, rsi, rdi and r8-r11 (rbx, r14 and r15 are preserved,
/// r12, r13, rbp and rsp pinned).
pub fn xa_dwl_call_mask() -> Val {
    4039
}

/// Bit of hardware register `r`.
pub fn xa_dwl_bit(r: Val) -> Val {
    al_wrap((1 << (r & 63)))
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

/// Initial states of `n` parameters: parameter k in the k-th argument register when k < 6.
pub fn xa_dwl_init(k: Val, n: Val, acc: Val) -> Val {
    if (k >= n) {
        reverse(acc)
    } else {
        let r = (if (k < 6) { nth(k, vec![7, 6, 2, 1, 8, 9]) } else { -1 });
        xa_dwl_init(al_wrap((k + 1)), n, cons(vec![(if (r < 0) { 0 } else { xa_dwl_bit(r) }), r, 0, None], acc))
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
pub fn xa_dwl_step(p: Val, eff: Val, i: Val, nxt: Val) -> Val {
    let mask = al_at(p, 0);
    let k = head(eff);
    let m2 = (if (k == 1) { (mask & xa_dwl_not(head(tail(eff)))) } else { (if (k == 2) { if ((mask & xa_dwl_bit(nth(2, eff))) == 0) {
        (mask & xa_dwl_not(xa_dwl_bit(head(tail(eff)))))
    } else {
        ((mask & xa_dwl_not(xa_dwl_bit(head(tail(eff))))) | xa_dwl_bit(head(tail(eff))))
    } } else { (if (k == 3) { (mask & xa_dwl_not(xa_dwl_call_mask())) } else { (if (k == 4) { 0 } else { mask }) }) }) });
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

/// Complement of `x` within the 16 register bits.
pub fn xa_dwl_not(x: Val) -> Val {
    ((x ^ 65535) & 65535)
}

/// States of all parameters after effect `eff` of the instruction `[i, nxt)`.
pub fn xa_dwl_step_all(ps: Val, eff: Val, i: Val, nxt: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else {
        xa_dwl_step_all(tail(ps), eff, i, nxt, cons(xa_dwl_step(head(ps), eff, i, nxt), acc))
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
pub fn xa_dwl_call_stub_p(s: Val, off: Val, fnlen: Val, nxt: Val, pk: Val, tcnt: Val) -> Val {
    if ((xa_dwc_pk_kind(pk) == 10) && (tcnt.get(nxt) == 1)) {
        let ctgt = al_wrap((nxt + xa_dwc_pk_arg(pk)));
        if ((ctgt >= 0) && (ctgt < fnlen) && (tcnt.get(ctgt) == 1)) {
            let pk1 = xa_dwc_decode(s, al_wrap((off + ctgt)), al_wrap((off + fnlen)));
            if ((!(pk1 == 0)) && (xa_dwc_pk_kind(pk1) == 18)) {
                let c2 = al_wrap((ctgt + xa_dwc_pk_len(pk1)));
                let pk2 = xa_dwc_decode(s, al_wrap((off + c2)), al_wrap((off + fnlen)));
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

/// Walk the entry region of the function `[off, off+fnlen)` of `s` from offset `i` (`tcnt` = internal target counts).
/// `skip-p` permits stepping into the single-predecessor resume offset of a verified out-of-line call stub.
pub fn xa_dwl_walk(s: Val, off: Val, fnlen: Val, i: Val, tcnt: Val, skip_p: Val, ps: Val) -> Val {
    if ((i >= fnlen) || ((!al_truthy(&(skip_p))) && (i > 0) && tcnt.contains_key(i))) {
        xa_dwl_close(ps, i, None)
    } else {
        let pk = xa_dwc_decode(s, al_wrap((off + i)), al_wrap((off + fnlen)));
        if (pk == 0) {
            xa_dwl_close(ps, i, None)
        } else {
            let nxt = al_wrap((i + xa_dwc_pk_len(pk)));
            let stub_p = xa_dwl_call_stub_p(s, off, fnlen, nxt, pk, tcnt);
            let eff = if al_truthy(&(stub_p)) {
                vec![3]
            } else {
                xa_dwl_effect(s, al_wrap((off + i)), al_wrap((off + nxt)))
            };
            let ps2 = xa_dwl_step_all(ps, eff, i, nxt, None);
            if (head(eff) == 0) {
                xa_dwl_close(ps2, nxt, None)
            } else {
                xa_dwl_walk(s, off, fnlen, nxt, tcnt, stub_p, ps2)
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
pub fn xa_dwl_fn_locs(s: Val, off: Val, fnlen: Val, n: Val) -> Val {
    let dec = xa_dwc_fn_decode(s, off, al_wrap((off + fnlen)), off, None, None);
    if (!al_truthy(&(head(dec)))) {
        None
    } else {
        xa_dwl_walk(s, off, fnlen, 0, xa_dwl_target_counts(xa_dwc_fn_targets(reverse(tail(dec)), fnlen, None), HashMap::new()), None, xa_dwl_init(0, n, None))
    }
}

/// DWARF number of x86-64 hardware register `r` (rax 0, rdx 1, rcx 2, rbx 3, rsi 4, rdi 5, rbp 6, rsp 7, r8-r15).
pub fn xa_dwl_dwreg(r: Val) -> Val {
    if (r >= 8) {
        r
    } else {
        nth(r, vec![0, 2, 1, 3, 7, 6, 4, 5])
    }
}

/// Location expression of a value in register `r`: the tagged word, shown untagged (`word >> 3`) when it is a fixnum
/// (low three bits clear), as a computed value.
pub fn xa_dwl_expr(r: Val) -> Val {
    xa_dwc_bytes(reverse(vec![al_wrap((112 + xa_dwl_dwreg(r))), 0, 18, 55, 26, 40, 2, 0, 51, 38, 159]))
}

/// Location-list bytes of ranges `rs` in a function at address `base`, terminated by the end-of-list entry.
pub fn xa_dwl_loclist(rs: Val, base: Val, acc: Val) -> Val {
    if rs.is_none() {
        xa_dw_join(reverse(cons(xa_dw_join(vec![xa_dw_u64(0), xa_dw_u64(0)]), acc)))
    } else {
        let r = head(rs);
        let e = xa_dwl_expr(nth(2, r));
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
        ))
    }
}

/// Parameter entries `(name . loclist-offset-or-nil)` of one function, appending its lists to `loc` (reversed byte
/// strings, `pos` bytes so far); returns `(entries pos . loc)`.
pub fn xa_dwl_fn_params(names: Val, ranges: Val, base: Val, pos: Val, loc: Val, acc: Val) -> Val {
    if names.is_none() {
        cons(reverse(acc), cons(pos, loc))
    } else {
        let rs = (if pairp(ranges) { head(ranges) } else { None });
        if rs.is_none() {
            xa_dwl_fn_params(tail(names), (if pairp(ranges) { tail(ranges) } else { None }), base, pos, loc, cons(cons(head(names), None), acc))
        } else {
            let ll = xa_dwl_loclist(rs, base, None);
            xa_dwl_fn_params(tail(names), tail(ranges), base, al_wrap((pos + ll.len())), cons(ll, loc), cons(cons(head(names), pos), acc))
        }
    }
}

/// Parameter information of the user records `fs` over the image `img` (mapped at `vb`), the function table `funs`
/// and the type table `ftypes`: `(start->entries . debug-loc-bytes)`.
pub fn xa_dwl_cu_params(fs: Val, funs: Val, ftypes: Val, img: Val, vb: Val, m: Val, pos: Val, loc: Val) -> Val {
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
            xa_dwl_cu_params(tail(fs), funs, ftypes, img, vb, m, pos, loc)
        } else {
            let rngs = xa_dwl_fn_locs(img, al_wrap((al_at(f, 0) - vb)), al_wrap((al_at(f, 1) - al_at(f, 0))), names.len());
            let r = xa_dwl_fn_params(names, rngs, al_at(f, 0), pos, loc, None);
            xa_dwl_cu_params(tail(fs), funs, ftypes, img, vb, map_put(m, al_at(f, 0), head(r)), head(tail(r)), tail(tail(r)))
        }
    }
}

