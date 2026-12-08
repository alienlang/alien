// [Alien pure view (rust) | 28 fns, 0 structs | 0 effectful]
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
fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } } // first non-nil operand
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Element kind name string for packed vector kind tag ('f64 'f32 'i64 'i32 'u8).
pub fn xa_air_h2l_tvec_kind_str(ek: Val) -> Val {
    if al_eq(ek, sym("f64")) {
        "f64-vec"
    } else if al_eq(ek, sym("f32")) {
        "f32-vec"
    } else if al_eq(ek, sym("i64")) {
        "i64-vec"
    } else if al_eq(ek, sym("i32")) {
        "i32-vec"
    } else if al_eq(ek, sym("u8")) {
        "u8-vec"
    } else {
        None
    }
}

/// Packed vector runtime subtag for element kind tag ('f64 'f32 'i64 'i32 'u8).
pub fn xa_air_h2l_tvec_subtag(ek: Val) -> Val {
    if al_eq(ek, sym("f64")) {
        56
    } else if al_eq(ek, sym("f32")) {
        88
    } else if al_eq(ek, sym("i64")) {
        136
    } else if al_eq(ek, sym("i32")) {
        184
    } else if al_eq(ek, sym("u8")) {
        248
    } else {
        0
    }
}

/// Packed vector element byte stride for element kind tag ('f64 'f32 'i64 'i32 'u8).
pub fn xa_air_h2l_tvec_scale(ek: Val) -> Val {
    if (al_eq(ek, sym("f64")) || al_eq(ek, sym("i64"))) {
        8
    } else if (al_eq(ek, sym("f32")) || al_eq(ek, sym("i32"))) {
        4
    } else {
        1
    }
}

/// Packed vector raw AIR element type string for element kind tag ('f64 'f32 'i64 'i32 'u8).
pub fn xa_air_h2l_tvec_ety(ek: Val) -> Val {
    if al_eq(ek, sym("f64")) {
        "f64"
    } else if al_eq(ek, sym("f32")) {
        "f32"
    } else if al_eq(ek, sym("i64")) {
        "i64"
    } else if al_eq(ek, sym("i32")) {
        "i32"
    } else {
        "i8"
    }
}

/// True when element kind tag produces a boxed/unboxed f64 result ('f64 or 'f32).
pub fn xa_air_h2l_tvec_float_p(ek: Val) -> Val {
    (al_eq(ek, sym("f64")) || al_eq(ek, sym("f32")))
}

/// Packed vector kind tag for certified affine FBIP setter routine name, else nil.
pub fn xa_air_h2l_packed_set_kind(cname: Val) -> Val {
    if (cname == "rt_fbip_i64_vec_set") {
        sym("i64")
    } else if (cname == "rt_fbip_f64_vec_set") {
        sym("f64")
    } else if (cname == "rt_fbip_i32_vec_set") {
        sym("i32")
    } else if (cname == "rt_fbip_f32_vec_set") {
        sym("f32")
    } else if (cname == "rt_fbip_u8_vec_set") {
        sym("u8")
    } else {
        None
    }
}

/// Packed vector kind name for explicit `rt_b_*_vec_len` routine name, else nil.
pub fn xa_air_h2l_tvec_len_kind(cname: Val) -> Val {
    if (cname == "rt_b_i64_vec_len") {
        "i64-vec"
    } else if (cname == "rt_b_f64_vec_len") {
        "f64-vec"
    } else if (cname == "rt_b_i32_vec_len") {
        "i32-vec"
    } else if (cname == "rt_b_f32_vec_len") {
        "f32-vec"
    } else if (cname == "rt_b_u8_vec_len") {
        "u8-vec"
    } else {
        None
    }
}

/// Typed element read lowered by `xa-air-h2l-emit-tvec-ref`: 'f64/'f32/'i64/'i32/'u8 for an explicit
/// typed vector reader or `at` on a vector of known typed-vector kind, else nil.
pub fn xa_air_h2l_tvec_ref_kind(cname: Val, args: Val, orig_args: Val, dsts: Val, attrs: Val, kmap: Val, valtbl: Val) -> Val {
    if (!(((cname == "rt_b_at") ||
            (cname == "rt_b_f64_vec_ref") ||
            (cname == "rt_b_i64_vec_ref") ||
            (cname == "rt_b_i32_vec_ref") ||
            (cname == "rt_b_f32_vec_ref") ||
            (cname == "rt_b_u8_vec_ref")) &&
        (xa_list_len(args) == 3) &&
        pairp(dsts) &&
        tail(dsts).is_none() &&
        (!(nth(0, head(dsts))).is_none()) &&
        al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")) &&
        (xa_air_v_op_type(nth(1, args), valtbl) == "val") &&
        (xa_air_v_op_type(nth(2, args), valtbl) == "val"))) {
        None
    } else if (cname == "rt_b_f64_vec_ref") {
        sym("f64")
    } else if (cname == "rt_b_f32_vec_ref") {
        sym("f32")
    } else if (cname == "rt_b_i64_vec_ref") {
        sym("i64")
    } else if (cname == "rt_b_i32_vec_ref") {
        sym("i32")
    } else if (cname == "rt_b_u8_vec_ref") {
        sym("u8")
    } else {
        let ak1h = xa_air_v_get_attr(attrs, "k1");
        let ak1 = (if ak1h.is_none() { None } else { tail(ak1h) });
        if al_truthy(&(xa_air_h2l_arg_kind_p(1, ak1, orig_args, args, kmap, "f64-vec"))) {
            sym("f64")
        } else if al_truthy(&(xa_air_h2l_arg_kind_p(1, ak1, orig_args, args, kmap, "f32-vec"))) {
            sym("f32")
        } else if al_truthy(&(xa_air_h2l_arg_kind_p(1, ak1, orig_args, args, kmap, "i64-vec"))) {
            sym("i64")
        } else if al_truthy(&(xa_air_h2l_arg_kind_p(1, ak1, orig_args, args, kmap, "i32-vec"))) {
            sym("i32")
        } else if al_truthy(&(xa_air_h2l_arg_kind_p(1, ak1, orig_args, args, kmap, "u8-vec"))) {
            sym("u8")
        } else {
            None
        }
    }
}

/// True for 8-byte lanes (f64/i64 and boxed `vec` slots): a tagged fixnum index's raw bits (`i << 3`) are already the
/// lane's byte offset, so the read indexes with scale 1 and needs no untagging `l.sar`.
pub fn xa_air_h2l_tvec_bits_idx_p(ek: Val) -> Val {
    (xa_air_h2l_tvec_scale(ek) == 8)
}

/// Emit the raw element load (constant offset or indexed SIB) for a packed typed vector read; an 8-byte lane takes
/// `ui-op` as the tagged index bits (byte offset, scale 1), narrower lanes the untagged index.
// local
fn xa_air_h2l_tvec_load_raw(ek: Val, x_op: Val, ui_op: Val, const_k: Val, st: Val) -> Val {
    let ety = xa_air_h2l_tvec_ety(ek);
    let sc = xa_air_h2l_tvec_scale(ek);
    if (!const_k.is_none()) {
        xa_air_h2l_emit_fresh(
            ety,
            "l.load",
            vec![vec![sym("imm-type"), ety], x_op, vec![sym("imm-i"), al_wrap((11 + al_wrap((sc * const_k))))]],
            st
        )
    } else {
        xa_air_h2l_emit_fresh(
            ety,
            "l.loadx",
            vec![
                vec![sym("imm-type"), ety],
                x_op,
                ui_op,
                vec![sym("imm-i"), (if (sc == 8) { 1 } else { sc })],
                vec![sym("imm-i"), 11]
            ],
            st
        )
    }
}

/// Lower an element read of a packed typed vector inline: fixnum index, unsigned bounds check
/// against count at +3, raw element load at +11. Float elements ('f64/'f32) join unboxed into
/// `f64-unbox-map`; narrow integers ('i32/'u8) sign/zero-extend directly to fixnums without an
/// overflow branch.
pub fn xa_air_h2l_emit_tvec_ref(ek: Val, rtn: Val, x_op: Val, i_op: Val, known: Val, const_k: Val, known_fix: Val, inb: Val, dst: Val, facts: Val, attrs: Val, st: Val) -> Val {
    if (al_truthy(&(inb)) && al_truthy(&(known)) && (!const_k.is_none()) && (!(al_eq(ek, sym("i64"))))) {
        let er = xa_air_h2l_tvec_load_raw(ek, x_op, None, const_k, st);
        if al_eq(ek, sym("f64")) {
            tail(xa_air_h2l_box_f64_to(head(er), dst, facts, attrs, tail(er)))
        } else if al_eq(ek, sym("f32")) {
            let wr = xa_air_h2l_emit_fresh("f64", "l.cvt.f64.f32", vec![vec![sym("var"), head(er)]], tail(er));
            tail(xa_air_h2l_box_f64_to(head(wr), dst, facts, attrs, tail(wr)))
        } else {
            let extop = (if al_eq(ek, sym("u8")) { "l.zext" } else { "l.sext" });
            let xr = xa_air_h2l_emit_fresh(
                "i64",
                extop,
                vec![vec![sym("imm-type"), "i64"], vec![sym("var"), head(er)]],
                tail(er)
            );
            let sr = xa_air_h2l_emit_fresh(
                "i64",
                "l.shl",
                vec![vec![sym("var"), head(xr)], vec![sym("imm-i"), 3]],
                tail(xr)
            );
            xa_air_h2l_emit_dst(
                dst,
                "val",
                "l.fix.word",
                vec![vec![sym("var"), head(sr)]],
                vec![vec!["tag0", true]],
                tail(sr)
            )
        }
    } else {
        xa_air_h2l_emit_tvec_ref_chk(ek, rtn, x_op, i_op, known, const_k, known_fix, inb, dst, facts, attrs, st)
    }
}

/// Finish the checked element read once the raw lane value `er` has been loaded.
// local
fn xa_air_h2l_tvec_ref_finish(ek: Val, rtn: Val, x_op: Val, i_op: Val, er: Val, sblk: Val, jblk: Val, src: Val, dst: Val, facts: Val, attrs: Val, st: Val) -> Val {
    if al_truthy(&(xa_air_h2l_tvec_float_p(ek))) {
        let fr = if al_eq(ek, sym("f32")) {
            xa_air_h2l_emit_fresh("f64", "l.cvt.f64.f32", vec![vec![sym("var"), head(er)]], st)
        } else {
            cons(head(er), st)
        };
        let st4 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(fr)], src), tail(fr));
        let st5 = xa_air_h2l_open_blk(sblk, None, vec!["cold"], st4);
        let svr = xa_air_h2l_emit_fresh("val", "call.rt", vec![vec![sym("imm-sym"), rtn], x_op, i_op], st5);
        let uvr = xa_air_h2l_emit_fresh(
            "f64",
            "call.rt",
            vec![vec![sym("imm-sym"), "rt_f64_unbox"], vec![sym("var"), head(svr)]],
            tail(svr)
        );
        let st6 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(uvr)], src), tail(uvr));
        let fvr = xa_air_h2l_fresh_val(st6);
        let st7 = xa_air_h2l_open_blk(jblk, vec![vec![head(fvr), "f64", None]], None, tail(fvr));
        tail(xa_air_h2l_box_f64_to(head(fvr), dst, facts, attrs, st7))
    } else if (al_eq(ek, sym("i32")) || al_eq(ek, sym("u8"))) {
        let extop = (if al_eq(ek, sym("u8")) { "l.zext" } else { "l.sext" });
        let xr = xa_air_h2l_emit_fresh(
            "i64",
            extop,
            vec![vec![sym("imm-type"), "i64"], vec![sym("var"), head(er)]],
            st
        );
        let sxr = xa_air_h2l_emit_fresh(
            "i64",
            "l.shl",
            vec![vec![sym("var"), head(xr)], vec![sym("imm-i"), 3]],
            tail(xr)
        );
        let fwr = xa_air_h2l_emit_fresh_attrs(
            "val",
            "l.fix.word",
            vec![vec![sym("var"), head(sxr)]],
            vec![vec!["tag0", true]],
            tail(sxr)
        );
        let st5 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(fwr)], src), tail(fwr));
        let st6 = xa_air_h2l_open_blk(sblk, None, vec!["cold"], st5);
        let svr = xa_air_h2l_emit_fresh("val", "call.rt", vec![vec![sym("imm-sym"), rtn], x_op, i_op], st6);
        let st7 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(svr)], src), tail(svr));
        xa_air_h2l_open_blk(jblk, vec![vec![dst, "val", None]], None, st7)
    } else {
        let sxv = xa_air_h2l_fresh_val(st);
        let ovv = xa_air_h2l_fresh_val(tail(sxv));
        let s1 = xa_air_h2l_emit(
            vec![vec![head(sxv), "i64"], vec![head(ovv), "b1"]],
            "l.mul.ovf",
            vec![vec![sym("var"), head(er)], vec![sym("imm-i"), 8]],
            None,
            tail(ovv)
        );
        let bro = xa_air_h2l_fresh_blk(s1);
        let st4 = {
            let __th_1 = tail(bro);
            let __th_2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(ovv), sblk, None, head(bro), None, src), __th_1);
            xa_air_h2l_open_blk(head(bro), None, None, __th_2)
        };
        let fwr = xa_air_h2l_emit_fresh_attrs(
            "val",
            "l.fix.word",
            vec![vec![sym("var"), head(sxv)]],
            vec![vec!["tag0", true]],
            st4
        );
        let st5 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(fwr)], src), tail(fwr));
        let st6 = xa_air_h2l_open_blk(sblk, None, vec!["cold"], st5);
        let svr = xa_air_h2l_emit_fresh("val", "call.rt", vec![vec![sym("imm-sym"), rtn], x_op, i_op], st6);
        let st7 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, vec![head(svr)], src), tail(svr));
        xa_air_h2l_open_blk(jblk, vec![vec![dst, "val", None]], None, st7)
    }
}

/// Emit the checked form of a typed element read (`xa-air-h2l-emit-tvec-ref`), skipping the bounds comparison when
/// `inb` proves the constant index in range; a read whose every failing check raises takes the call-free trap form.
pub fn xa_air_h2l_emit_tvec_ref_chk(ek: Val, rtn: Val, x_op: Val, i_op: Val, known: Val, const_k: Val, known_fix: Val, inb: Val, dst: Val, facts: Val, attrs: Val, st: Val) -> Val {
    if al_truthy(&(xa_air_h2l_tvec_trap_p(ek, rtn, known, attrs))) {
        xa_air_h2l_emit_tvec_ref_trap(ek, rtn, x_op, i_op, known, const_k, known_fix, inb, dst, facts, attrs, st)
    } else {
        xa_air_h2l_emit_tvec_ref_join(ek, rtn, x_op, i_op, known, const_k, known_fix, inb, dst, facts, attrs, st)
    }
}

/// True when every failing check of a typed element read raises (an explicit `rt_b_*_vec_ref`, or `at` on a proven
/// receiver) and no lane needs a returning call: an i64 lane outside the fixnum range boxes through `rtn` unless
/// `fxuse` proves the immediately following instruction is an `h.fx.*` op that traps `int` on any non-fixnum.
// local
fn xa_air_h2l_tvec_trap_p(ek: Val, rtn: Val, known: Val, attrs: Val) -> Val {
    if ((!(al_eq(ek, sym("i64")))) || (!(xa_air_v_get_attr(attrs, "fxuse")).is_none())) {
        (if al_truthy(&(known)) { known } else { (!(rtn == "rt_b_at")) })
    } else {
        None
    }
}

/// Typed element read whose slow path only raises: a bad index reaches the shared `bounds` trap (the readers' own
/// error), a negative one is rebased in a cold block, and a wrong receiver re-runs `rtn` in a never-returning block.
/// An `inb` of `'var` (a variable index the vector shape facts proved within `[0, count)`) drops only the bounds
/// comparison: the receiver and fixnum index checks stay.
pub fn xa_air_h2l_emit_tvec_ref_trap(ek: Val, rtn: Val, x_op: Val, i_op: Val, known: Val, const_k: Val, known_fix: Val, inb: Val, dst: Val, facts: Val, attrs: Val, st: Val) -> Val {
    let src = xa_air_h2l_st_src(st);
    let brg = xa_air_h2l_fresh_blk(st);
    let gblk = head(brg);
    let bce = al_or(
        (if al_truthy(&(inb)) { (!const_k.is_none()) } else { None }),
        || (if al_eq(inb, sym("var")) { known_fix } else { None })
    );
    let brt = if al_truthy(&(bce)) {
        cons(None, tail(brg))
    } else {
        xa_air_h2l_ensure_type_trap_blk("bounds", src, tail(brg))
    };
    let tblk = head(brt);
    let st1 = if al_truthy(&(known)) {
        tail(brt)
    } else {
        xa_air_h2l_emit_subtag_guard(x_op, xa_air_h2l_tvec_subtag(ek), gblk, src, tail(brt))
    };
    let st2 = if ((!const_k.is_none()) || al_truthy(&(known_fix))) {
        st1
    } else {
        xa_air_h2l_emit_fix_guard(i_op, tblk, src, st1)
    };
    let cr = (if (const_k.is_none() && al_eq(inb, sym("var"))) { xa_air_h2l_tvec_vidx_inb(ek, i_op, src, st2) } else { (if const_k.is_none() { xa_air_h2l_tvec_vidx_chk(ek, x_op, i_op, tblk, src, st2) } else { (if (!al_truthy(&(inb))) { xa_air_h2l_tvec_cidx_chk(const_k, x_op, tblk, src, st2) } else { (if al_truthy(&(known)) { None } else { {
        let brl = xa_air_h2l_fresh_blk(st2);
        cons(
            head(brl),
            cons(None, xa_air_h2l_close_blk(xa_air_h2l_jump_term(head(brl), None, src), tail(brl)))
        )
    } }) }) }) });
    let st3 = if cr.is_none() {
        st2
    } else {
        {
            let s0 = if al_truthy(&(bce)) {
                tail(tail(cr))
            } else {
                xa_air_h2l_finish_local_trap_blk("bounds", tblk, src, tail(tail(cr)))
            };
            let s1 = if al_truthy(&(known)) {
                s0
            } else {
                xa_air_h2l_tvec_emit_trap_blk(gblk, rtn, x_op, i_op, src, s0)
            };
            xa_air_h2l_open_blk(
                head(cr),
                (if (nth(1, cr)).is_none() { None } else { vec![vec![nth(1, cr), "i64", None]] }),
                None,
                s1
            )
        }
    };
    let ui_op = if ((!cr.is_none()) && (!(nth(1, cr)).is_none())) {
        vec![sym("var"), nth(1, cr)]
    } else {
        None
    };
    let er = xa_air_h2l_tvec_load_raw(ek, x_op, ui_op, const_k, st3);
    xa_air_h2l_tvec_ref_finish_tr(ek, er, dst, facts, attrs, tail(er))
}

/// Bounds check of a variable fixnum index: below the count, or negative and rebased by `+ n` in a cold block, it
/// enters the load block, else the `bounds` trap `tblk`. An 8-byte lane compares the tagged bits against `n << 3` and
/// passes them on as the byte offset. Leaves no block open; returns `(load-blk index-param . st)`.
// local
fn xa_air_h2l_tvec_vidx_chk(ek: Val, x_op: Val, i_op: Val, tblk: Val, src: Val, st: Val) -> Val {
    let bits_p = xa_air_h2l_tvec_bits_idx_p(ek);
    let wir = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![i_op], st);
    let sr = if al_truthy(&(bits_p)) {
        wir
    } else {
        xa_air_h2l_emit_fresh(
            "i64",
            "l.sar",
            vec![vec![sym("var"), head(wir)], vec![sym("imm-i"), 3]],
            tail(wir)
        )
    };
    let lr = xa_air_h2l_emit_fresh(
        "i64",
        "l.load",
        vec![vec![sym("imm-type"), "i64"], x_op, vec![sym("imm-i"), 3]],
        tail(sr)
    );
    let l8r = if al_truthy(&(bits_p)) {
        xa_air_h2l_emit_fresh(
            "i64",
            "l.shl",
            vec![vec![sym("var"), head(lr)], vec![sym("imm-i"), 3]],
            tail(lr)
        )
    } else {
        lr
    };
    let cr = xa_air_h2l_emit_fresh(
        "b1",
        "l.ult",
        vec![vec![sym("var"), head(sr)], vec![sym("var"), head(l8r)]],
        tail(l8r)
    );
    let brl = xa_air_h2l_fresh_blk(tail(cr));
    let brn = xa_air_h2l_fresh_blk(tail(brl));
    let st1 = {
        let __th_1 = tail(brn);
        let __th_2 = xa_air_h2l_close_blk(
            xa_air_h2l_br_term(head(cr), head(brl), vec![head(sr)], head(brn), None, src),
            __th_1
        );
        xa_air_h2l_open_blk(head(brn), None, vec!["cold"], __th_2)
    };
    let ur = if al_truthy(&(bits_p)) {
        xa_air_h2l_emit_fresh("i64", "l.sar", vec![vec![sym("var"), head(wir)], vec![sym("imm-i"), 3]], st1)
    } else {
        cons(head(sr), st1)
    };
    let ar = xa_air_h2l_emit_fresh(
        "i64",
        "l.add",
        vec![vec![sym("var"), head(ur)], vec![sym("var"), head(lr)]],
        tail(ur)
    );
    let c2r = xa_air_h2l_emit_fresh(
        "b1",
        "l.ult",
        vec![vec![sym("var"), head(ar)], vec![sym("var"), head(lr)]],
        tail(ar)
    );
    let pxr = if al_truthy(&(bits_p)) {
        xa_air_h2l_emit_fresh(
            "i64",
            "l.shl",
            vec![vec![sym("var"), head(ar)], vec![sym("imm-i"), 3]],
            tail(c2r)
        )
    } else {
        cons(head(ar), tail(c2r))
    };
    let st2 = xa_air_h2l_close_blk(
        xa_air_h2l_br_term(head(c2r), head(brl), vec![head(pxr)], tblk, None, src),
        tail(pxr)
    );
    let pr = xa_air_h2l_fresh_val(st2);
    cons(head(brl), cons(head(pr), tail(pr)))
}

/// Variable fixnum index proven within `[0, count)`: enter the load block with no comparison, passing the tagged bits
/// for an 8-byte lane (already the byte offset) or the untagged index otherwise. Leaves no block open; returns
/// `(load-blk index-param . st)` like `xa-air-h2l-tvec-vidx-chk`.
// local
fn xa_air_h2l_tvec_vidx_inb(ek: Val, i_op: Val, src: Val, st: Val) -> Val {
    let wir = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![i_op], st);
    let sr = if al_truthy(&(xa_air_h2l_tvec_bits_idx_p(ek))) {
        wir
    } else {
        xa_air_h2l_emit_fresh(
            "i64",
            "l.sar",
            vec![vec![sym("var"), head(wir)], vec![sym("imm-i"), 3]],
            tail(wir)
        )
    };
    let brl = xa_air_h2l_fresh_blk(tail(sr));
    let st1 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(head(brl), vec![head(sr)], src), tail(brl));
    let pr = xa_air_h2l_fresh_val(st1);
    cons(head(brl), cons(head(pr), tail(pr)))
}

/// Bounds check of a constant non-negative index (past the count it branches to `tblk`). Leaves no block open;
/// returns `(load-blk nil . st)`.
// local
fn xa_air_h2l_tvec_cidx_chk(const_k: Val, x_op: Val, tblk: Val, src: Val, st: Val) -> Val {
    let lr = xa_air_h2l_emit_fresh(
        "i64",
        "l.load",
        vec![vec![sym("imm-type"), "i64"], x_op, vec![sym("imm-i"), 3]],
        st
    );
    let cr = xa_air_h2l_emit_fresh(
        "b1",
        "l.ult",
        vec![vec![sym("imm-i"), const_k], vec![sym("var"), head(lr)]],
        tail(lr)
    );
    let brl = xa_air_h2l_fresh_blk(tail(cr));
    cons(
        head(brl),
        cons(
            None,
            xa_air_h2l_close_blk(xa_air_h2l_br_term(head(cr), head(brl), None, tblk, None, src), tail(brl))
        )
    )
}

/// Cold block `tblk` of a failed receiver guard: `rtn` on the original operands raises the exact type error.
// local
fn xa_air_h2l_tvec_emit_trap_blk(tblk: Val, rtn: Val, x_op: Val, i_op: Val, src: Val, st: Val) -> Val {
    xa_air_h2l_close_trap_call(rtn, x_op, i_op, src, xa_air_h2l_open_blk(tblk, None, vec!["cold"], st))
}

/// Close the open cold block with `rtn x i`, a runtime reader call on operands it rejects (it raises and never
/// returns), then `unreachable`. Shared by the typed-vector and string reads.
pub fn xa_air_h2l_close_trap_call(rtn: Val, x_op: Val, i_op: Val, src: Val, st: Val) -> Val {
    let cr = xa_air_h2l_emit_fresh("val", "call.rt", vec![vec![sym("imm-sym"), rtn], x_op, i_op], st);
    xa_air_h2l_close_blk(xa_air_mk_term("unreachable", None, src, None), tail(cr))
}

/// Finish a trap-form read in its load block: floats join the unboxed-f64 map, i32/u8 lanes become `tag0`
/// fixnums directly in `dst`, and fixnum-consumed i64 lanes check 61-bit range with `l.mul.ovf` and trap `int`.
// local
fn xa_air_h2l_tvec_ref_finish_tr(ek: Val, er: Val, dst: Val, facts: Val, attrs: Val, st: Val) -> Val {
    if al_eq(ek, sym("f64")) {
        tail(xa_air_h2l_box_f64_to(head(er), dst, facts, attrs, st))
    } else if al_eq(ek, sym("f32")) {
        let wr = xa_air_h2l_emit_fresh("f64", "l.cvt.f64.f32", vec![vec![sym("var"), head(er)]], st);
        tail(xa_air_h2l_box_f64_to(head(wr), dst, facts, attrs, tail(wr)))
    } else if al_eq(ek, sym("i64")) {
        let src = xa_air_h2l_st_src(st);
        let brt = xa_air_h2l_ensure_type_trap_blk("int", src, st);
        let itblk = head(brt);
        let sxv = xa_air_h2l_fresh_val(tail(brt));
        let ovv = xa_air_h2l_fresh_val(tail(sxv));
        let s1 = xa_air_h2l_emit(
            vec![vec![head(sxv), "i64"], vec![head(ovv), "b1"]],
            "l.mul.ovf",
            vec![vec![sym("var"), head(er)], vec![sym("imm-i"), 8]],
            None,
            tail(ovv)
        );
        let bro = xa_air_h2l_fresh_blk(s1);
        let s2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(ovv), itblk, None, head(bro), None, src), tail(bro));
        let s3 = xa_air_h2l_finish_local_trap_blk("int", itblk, src, s2);
        let s4 = xa_air_h2l_open_blk(head(bro), None, None, s3);
        let s5 = xa_air_h2l_emit_dst(
            dst,
            "val",
            "l.fix.word",
            vec![vec![sym("var"), head(sxv)]],
            vec![vec!["tag0", true]],
            s4
        );
        xa_air_h2l_st_set_kinds(s5, xa_sb_put(dst, "fix", xa_air_h2l_st_kmap(s5)), xa_air_h2l_st_dkmap(s5))
    } else {
        let xr = xa_air_h2l_emit_fresh(
            "i64",
            (if al_eq(ek, sym("u8")) { "l.zext" } else { "l.sext" }),
            vec![vec![sym("imm-type"), "i64"], vec![sym("var"), head(er)]],
            st
        );
        let sr = xa_air_h2l_emit_fresh(
            "i64",
            "l.shl",
            vec![vec![sym("var"), head(xr)], vec![sym("imm-i"), 3]],
            tail(xr)
        );
        xa_air_h2l_emit_dst(
            dst,
            "val",
            "l.fix.word",
            vec![vec![sym("var"), head(sr)]],
            vec![vec!["tag0", true]],
            tail(sr)
        )
    }
}

/// Checked typed element read whose slow path may return (an i64 lane, or `at` on an unproven receiver): every
/// failing check calls `rtn` in one cold block that rejoins the fast path's result.
pub fn xa_air_h2l_emit_tvec_ref_join(ek: Val, rtn: Val, x_op: Val, i_op: Val, known: Val, const_k: Val, known_fix: Val, inb: Val, dst: Val, facts: Val, attrs: Val, st: Val) -> Val {
    let src = xa_air_h2l_st_src(st);
    let brs = xa_air_h2l_fresh_blk(st);
    let sblk = head(brs);
    let brj = xa_air_h2l_fresh_blk(tail(brs));
    let jblk = head(brj);
    let st1 = if al_truthy(&(known)) {
        tail(brj)
    } else {
        xa_air_h2l_emit_subtag_guard(x_op, xa_air_h2l_tvec_subtag(ek), sblk, src, tail(brj))
    };
    let st2 = if ((!const_k.is_none()) || al_truthy(&(known_fix))) {
        st1
    } else {
        xa_air_h2l_emit_fix_guard(i_op, sblk, src, st1)
    };
    let bits_p = (if const_k.is_none() { xa_air_h2l_tvec_bits_idx_p(ek) } else { None });
    let uir = if (!const_k.is_none()) {
        cons(vec![sym("imm-i"), const_k], st2)
    } else {
        {
            let wir = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![i_op], st2);
            let sr = if al_truthy(&(bits_p)) {
                wir
            } else {
                xa_air_h2l_emit_fresh(
                    "i64",
                    "l.sar",
                    vec![vec![sym("var"), head(wir)], vec![sym("imm-i"), 3]],
                    tail(wir)
                )
            };
            cons(vec![sym("var"), head(sr)], tail(sr))
        }
    };
    let ui_op = head(uir);
    let bce = al_or((if al_truthy(&(inb)) { (!const_k.is_none()) } else { None }), || al_eq(inb, sym("var")));
    let st3 = if al_truthy(&(bce)) {
        tail(uir)
    } else {
        {
            let lr0 = xa_air_h2l_emit_fresh(
                "i64",
                "l.load",
                vec![vec![sym("imm-type"), "i64"], x_op, vec![sym("imm-i"), 3]],
                tail(uir)
            );
            let lr = if al_truthy(&(bits_p)) {
                xa_air_h2l_emit_fresh(
                    "i64",
                    "l.shl",
                    vec![vec![sym("var"), head(lr0)], vec![sym("imm-i"), 3]],
                    tail(lr0)
                )
            } else {
                lr0
            };
            let bndr = xa_air_h2l_emit_fresh("b1", "l.ult", vec![ui_op, vec![sym("var"), head(lr)]], tail(lr));
            let brf = xa_air_h2l_fresh_blk(tail(bndr));
            let __th_1 = tail(brf);
            let __th_2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(bndr), head(brf), None, sblk, None, src), __th_1);
            xa_air_h2l_open_blk(head(brf), None, None, __th_2)
        }
    };
    let er = xa_air_h2l_tvec_load_raw(ek, x_op, ui_op, const_k, st3);
    xa_air_h2l_tvec_ref_finish(ek, rtn, x_op, i_op, er, sblk, jblk, src, dst, facts, attrs, tail(er))
}

/// Unbox/validate lane value `x` for packed setter of kind `ek` and emit `l.storex`. For 8-byte lanes (`f64`/`i64`),
/// `i-var` holds the tagged fixnum bits (byte offset, scale 1) matching `xa-air-h2l-tvec-load-raw`.
// local
fn xa_air_h2l_emit_packed_set_store(ek: Val, v: Val, i_var: Val, x: Val, known_x: Val, fail: Val, src: Val, st: Val) -> Val {
    let ty = xa_air_h2l_tvec_ety(ek);
    let sc0 = xa_air_h2l_tvec_scale(ek);
    let sc = (if (sc0 == 8) { 1 } else { sc0 });
    if al_truthy(&(xa_air_h2l_tvec_float_p(ek))) {
        let fr = xa_air_h2l_unbox_f64_chk(x, known_x, fail, src, st);
        let lane = if al_eq(ek, sym("f32")) {
            xa_air_h2l_emit_fresh("f32", "l.cvt.f32.f64", vec![vec![sym("var"), head(fr)]], tail(fr))
        } else {
            fr
        };
        xa_air_h2l_emit_facts(
            None,
            "l.storex",
            vec![
                vec![sym("imm-type"), ty],
                v,
                vec![sym("var"), i_var],
                vec![sym("imm-i"), sc],
                vec![sym("imm-i"), 11],
                vec![sym("var"), head(lane)]
            ],
            None,
            None,
            tail(lane)
        )
    } else {
        let s6 = (if al_truthy(&(known_x)) { st } else { xa_air_h2l_emit_fix_guard(x, fail, src, st) });
        let xw = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![x], s6);
        let raw = xa_air_h2l_emit_fresh(
            "i64",
            "l.sar",
            vec![vec![sym("var"), head(xw)], vec![sym("imm-i"), 3]],
            tail(xw)
        );
        let lane = (if al_eq(ek, sym("u8")) { {
            let ok = xa_air_h2l_guard(
                "l.ule",
                vec![vec![sym("var"), head(raw)], vec![sym("imm-i"), 255]],
                fail,
                src,
                tail(raw)
            );
            xa_air_h2l_emit_fresh(
                "i8",
                "l.trunc",
                vec![vec![sym("imm-type"), "i8"], vec![sym("var"), head(raw)]],
                ok
            )
        } } else { (if al_eq(ek, sym("i32")) { {
            let __th_1 = xa_air_h2l_guard(
                "l.ge",
                vec![vec![sym("var"), head(raw)], vec![sym("imm-i"), -2147483648]],
                fail,
                src,
                tail(raw)
            );
            let __th_2 = xa_air_h2l_guard(
                "l.le",
                vec![vec![sym("var"), head(raw)], vec![sym("imm-i"), 2147483647]],
                fail,
                src,
                __th_1
            );
            xa_air_h2l_emit_fresh(
                "i32",
                "l.trunc",
                vec![vec![sym("imm-type"), "i32"], vec![sym("var"), head(raw)]],
                __th_2
            )
        } } else { raw }) });
        xa_air_h2l_emit_facts(
            None,
            "l.storex",
            vec![
                vec![sym("imm-type"), ty],
                v,
                vec![sym("var"), i_var],
                vec![sym("imm-i"), sc],
                vec![sym("imm-i"), 11],
                vec![sym("var"), head(lane)]
            ],
            None,
            None,
            tail(lane)
        )
    }
}

/// Inline certified affine packed vector setters (`rt_fbip_{i64,f64,i32,f32,u8}_vec_set`).
/// Checks sandbox != 2, subtag (skipped if `known-v`), in-place ownership via `rt_w1d_vec_writable` (the nursery or
/// current arena, or old space outside arenas: the exact test the FBIP routines apply, so large vectors stay inline;
/// expanded inline on x86-64, zero privileged TC slot reads in user AIR!), non-negative in-bounds fixnum index, and raw
/// lane value (consuming `f64-unbox-map` directly for f64/f32 so box allocation is elided). For 8-byte lanes (`i64`/`f64`),
/// checks the tagged fixnum bits directly against `len << 3` and stores with scale 1, sharing the exact bounds expression
/// and byte offset with `i64-vec-ref`/`f64-vec-ref`. Cold slow path re-boxes elided f64 if needed and delegates to the
/// full FBIP routine for frozen/sandboxed/negative-index/fixnum-to-f64/error cases.
pub fn xa_air_h2l_emit_packed_set(ek: Val, args: Val, known_v: Val, known_i: Val, known_x: Val, dst: Val, st: Val) -> Val {
    let v = nth(1, args);
    let idx = nth(2, args);
    let x = nth(3, args);
    let uv_x = if al_truthy(&(xa_air_h2l_tvec_float_p(ek))) {
        xa_air_h2l_lookup_unboxed_f64(x, st)
    } else {
        None
    };
    let bits_p = xa_air_h2l_tvec_bits_idx_p(ek);
    let src = xa_air_h2l_st_src(st);
    let slow = xa_air_h2l_fresh_blk(st);
    let fail = head(slow);
    let join = xa_air_h2l_fresh_blk(tail(slow));
    let sb = xa_air_h2l_emit_fresh(
        "i64",
        "l.tc.load",
        vec![vec![sym("imm-type"), "i64"], vec![sym("imm-sym"), "sandbox"]],
        tail(join)
    );
    let s0 = xa_air_h2l_guard(
        "l.ne",
        vec![vec![sym("var"), head(sb)], vec![sym("imm-i"), 2]],
        fail,
        src,
        tail(sb)
    );
    let s1 = if al_truthy(&(known_v)) {
        s0
    } else {
        xa_air_h2l_emit_subtag_guard(v, xa_air_h2l_tvec_subtag(ek), fail, src, s0)
    };
    let vw = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![v], s1);
    let obj = xa_air_h2l_emit_fresh(
        "i64",
        "l.sub",
        vec![vec![sym("var"), head(vw)], vec![sym("imm-i"), 5]],
        tail(vw)
    );
    let owner = xa_air_h2l_emit_fresh(
        "i64",
        "call.rt",
        vec![vec![sym("imm-sym"), "rt_w1d_vec_writable"], vec![sym("var"), head(obj)]],
        tail(obj)
    );
    let s3 = xa_air_h2l_guard(
        "l.ne",
        vec![vec![sym("var"), head(owner)], vec![sym("imm-i"), 0]],
        fail,
        src,
        tail(owner)
    );
    let s4 = (if al_truthy(&(known_i)) { s3 } else { xa_air_h2l_emit_fix_guard(idx, fail, src, s3) });
    let iw = xa_air_h2l_emit_fresh("i64", "l.val.bits", vec![idx], s4);
    let i = if al_truthy(&(bits_p)) {
        iw
    } else {
        xa_air_h2l_emit_fresh(
            "i64",
            "l.sar",
            vec![vec![sym("var"), head(iw)], vec![sym("imm-i"), 3]],
            tail(iw)
        )
    };
    let lenr0 = xa_air_h2l_emit_fresh(
        "i64",
        "l.load",
        vec![vec![sym("imm-type"), "i64"], v, vec![sym("imm-i"), 3]],
        tail(i)
    );
    let lenr = if al_truthy(&(bits_p)) {
        xa_air_h2l_emit_fresh(
            "i64",
            "l.shl",
            vec![vec![sym("var"), head(lenr0)], vec![sym("imm-i"), 3]],
            tail(lenr0)
        )
    } else {
        lenr0
    };
    let s5 = xa_air_h2l_guard(
        "l.ult",
        vec![vec![sym("var"), head(i)], vec![sym("var"), head(lenr)]],
        fail,
        src,
        tail(lenr)
    );
    let s7 = xa_air_h2l_emit_packed_set_store(ek, v, head(i), x, (if al_truthy(&(known_x)) { known_x } else { (!uv_x.is_none()) }), fail, src, s5);
    let s8 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(head(join), vec![xa_air_v_op_arg1(v)], src), s7);
    let s9 = xa_air_h2l_open_blk(fail, None, vec!["cold"], s8);
    let ret = if (!uv_x.is_none()) {
        {
            let bx = xa_air_h2l_box_f64_to(uv_x, None, None, None, s9);
            xa_air_h2l_emit_fresh(
                "val",
                "call.rt",
                vec![nth(0, args), v, idx, vec![sym("var"), head(bx)]],
                tail(bx)
            )
        }
    } else {
        xa_air_h2l_emit_fresh("val", "call.rt", args, s9)
    };
    let s10 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(head(join), vec![head(ret)], src), tail(ret));
    xa_air_h2l_open_blk(head(join), vec![vec![dst, "val", None]], None, s10)
}

/// Drop the entry guards a guard-eliding worker may skip; B calls this where `__air_lam_<name>_f64` is built.
/// The stub drops nothing and returns the function unchanged.
pub fn xa_air_l_worker_drop_guards(fn_: Val) -> Val {
    fn_
}

/// Module-wide certifier on final AIR-H, run before any chunk split; returns `(fns . data-kinds)`. With no
/// proposals in the module (always, until W13-C) both inputs come back unchanged.
pub fn xa_air_wproof_certify_fns(fns: Val, data_kinds: Val) -> Val {
    cons(fns, data_kinds)
}

/// AIR-L revalidation of `wproof` call sites at the end of `xa-air-opt-l-fn`; the stub returns the function.
pub fn xa_air_wproof_l_check(lfn: Val) -> Val {
    lfn
}

/// Sound over-approximation of "this module may carry W13-C proof proposals", which keeps chunk-local workers
/// (that never see a certificate table) off such modules. The stub reports none.
pub fn xa_air_wproof_module_proposals_p(cmod: Val) -> Val {
    None
}

