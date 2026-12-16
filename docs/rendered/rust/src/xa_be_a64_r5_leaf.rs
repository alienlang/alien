// [Alien pure view (rust) | 116 fns, 0 structs | 0 effectful]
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
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Parse unsigned decimal integer in `s[i..e)`.
pub fn xa_sba_du(s: Val, i: Val, e: Val, acc: Val) -> Val {
    if (i >= e) {
        acc
    } else {
        xa_sba_du(s, al_wrap((i + 1)), e, al_wrap((al_wrap((acc * 10)) + al_wrap((al_at(s, i) - 48)))))
    }
}

/// Parse one AArch64 IR token (signed/unsigned int, `.label`, `:str`, quoted string, or symbol) from `s[i..nx)`.
// local
fn xa_sba_tok(s: Val, i: Val, nx: Val) -> Val {
    let b0 = al_at(s, i);
    if ((b0 >= 48) && (b0 <= 57)) {
        xa_sba_du(s, i, nx, 0)
    } else if ((b0 == 45) &&
        (al_wrap((i + 1)) < nx) &&
        (al_at(s, al_wrap((i + 1))) >= 48) &&
        (al_at(s, al_wrap((i + 1))) <= 57)) {
        al_wrap((0 - xa_sba_du(s, al_wrap((i + 1)), nx, 0)))
    } else if (b0 == 46) {
        (&s[i..nx] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    } else if (b0 == 58) {
        (&s[al_wrap((i + 1))..nx] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    } else if (b0 == 34) {
        (&s[al_wrap((i + 1))..al_wrap((nx - 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    } else {
        string_to_symbol((&s[i..nx] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    }
}

/// Split one space-delimited AArch64 instruction in `s[i..e)` into an IR list.
// local
fn xa_sba_ins(s: Val, i: Val, e: Val, acc: Val) -> Val {
    if (i >= e) {
        reverse(acc)
    } else {
        let sp = string_find(s, " ", i);
        let nx = (if ((sp < 0) || (sp > e)) { e } else { sp });
        xa_sba_ins(s, al_wrap((nx + 1)), e, cons(xa_sba_tok(s, i, nx), acc))
    }
}

/// Decode semicolon-delimited AArch64 IR and compact NEON shorthands (`a/s/m/u/o/e/n/r2/r3`) onto `acc`.
// local
fn xa_sba_slp(s: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        let sc = string_find(s, ";", i);
        let e = (if (sc < 0) { n } else { sc });
        let ins = xa_sba_ins(s, i, e, None);
        let op = head(ins);
        let r = tail(ins);
        xa_sba_slp(s, al_wrap((e + 1)), n, cons(
            {
                let __xar_case_k = op;
                if __xar_case_k == sym("r2") {
                    xa_r4a_r2(head(r), head(tail(r)), nth(2, r))
                } else if __xar_case_k == sym("r3") {
                    xa_r4a_r3(head(r), head(tail(r)), nth(2, r), nth(3, r))
                } else if __xar_case_k == sym("a") {
                    cons(sym("v-add"), cons(sym("s4"), r))
                } else if __xar_case_k == sym("s") {
                    cons(sym("v-sub"), cons(sym("s4"), r))
                } else if __xar_case_k == sym("m") {
                    cons(sym("v-mul"), cons(sym("s4"), r))
                } else if __xar_case_k == sym("u") {
                    cons(sym("v-ushr"), cons(sym("s4"), r))
                } else if __xar_case_k == sym("o") {
                    cons(sym("v-orr"), cons(sym("b16"), r))
                } else if __xar_case_k == sym("e") {
                    cons(sym("v-eor"), cons(sym("b16"), r))
                } else if __xar_case_k == sym("n") {
                    cons(sym("v-and"), cons(sym("b16"), r))
                } else if __xar_case_k == sym("l") {
                    cons(sym("lbl"), r)
                } else if __xar_case_k == sym("bc") {
                    vec![sym("bcond"), head(r).to_string(), head(tail(r))]
                } else if __xar_case_k == sym("sx") {
                    cons(sym("str-x"), r)
                } else if __xar_case_k == sym("lx") {
                    cons(sym("ldr-x"), r)
                } else if __xar_case_k == sym("sw") {
                    cons(sym("str-w"), r)
                } else if __xar_case_k == sym("lw") {
                    cons(sym("ldr-w"), r)
                } else if __xar_case_k == sym("lb") {
                    cons(sym("ldr-b"), r)
                } else if __xar_case_k == sym("ai") {
                    cons(sym("add-i"), r)
                } else if __xar_case_k == sym("si") {
                    cons(sym("sub-i"), r)
                } else if __xar_case_k == sym("ar") {
                    cons(sym("add-r"), r)
                } else if __xar_case_k == sym("sr") {
                    cons(sym("sub-r"), r)
                } else if __xar_case_k == sym("al") {
                    cons(sym("add-r-lsl"), r)
                } else if __xar_case_k == sym("ci") {
                    cons(sym("cmp-i"), r)
                } else if __xar_case_k == sym("cr") {
                    cons(sym("cmp-r"), r)
                } else if __xar_case_k == sym("mz") {
                    cons(sym("movz"), r)
                } else if __xar_case_k == sym("mr") {
                    cons(sym("mov-rr"), r)
                } else if __xar_case_k == sym("ub") {
                    cons(sym("ubfm"), r)
                } else if __xar_case_k == sym("sb") {
                    cons(sym("sbfm"), r)
                } else if __xar_case_k == sym("ru") {
                    cons(sym("raw-u32"), r)
                } else if __xar_case_k == sym("lq") {
                    cons(sym("ldr-q"), r)
                } else if __xar_case_k == sym("sq") {
                    cons(sym("str-q"), r)
                } else if __xar_case_k == sym("cz") {
                    cons(sym("cbz"), r)
                } else if __xar_case_k == sym("nz") {
                    cons(sym("cbnz"), r)
                } else if __xar_case_k == sym("lv") {
                    cons(sym("lslv"), r)
                } else if __xar_case_k == sym("or") {
                    cons(sym("orr-r"), r)
                } else if __xar_case_k == sym("q0") {
                    xa_r4a_r2(3175088128, head(r), head(tail(r)))
                } else if __xar_case_k == sym("q1") {
                    xa_r4a_r2(789095424, head(r), head(tail(r)))
                } else if __xar_case_k == sym("q2") {
                    xa_r4a_r2(773924864, head(r), head(tail(r)))
                } else if __xar_case_k == sym("q3") {
                    xa_r4a_r2(1308756992, head(r), head(tail(r)))
                } else if __xar_case_k == sym("q4") {
                    xa_r4a_r2(4248829952, head(r), head(tail(r)))
                } else if __xar_case_k == sym("q5") {
                    xa_r4a_r2(1862837248, head(r), head(tail(r)))
                } else if __xar_case_k == sym("q6") {
                    xa_r4a_r2(1847666688, head(r), head(tail(r)))
                } else if __xar_case_k == sym("q7") {
                    xa_r4a_r2(1019282432, head(r), head(tail(r)))
                } else if __xar_case_k == sym("q8") {
                    xa_r4a_r2(1308691456, head(r), head(tail(r)))
                } else if __xar_case_k == sym("q9") {
                    xa_r4a_r2(1308888064, head(r), head(tail(r)))
                } else if __xar_case_k == sym("qa") {
                    xa_r4a_r2(1015088128, head(r), head(tail(r)))
                } else if __xar_case_k == sym("qb") {
                    xa_r4a_r2(252748800, head(r), head(tail(r)))
                } else if __xar_case_k == sym("qc") {
                    xa_r4a_r2(1326490624, head(r), head(tail(r)))
                } else if __xar_case_k == sym("qd") {
                    xa_r4a_r2(3170893824, head(r), head(tail(r)))
                } else if __xar_case_k == sym("qe") {
                    xa_r4a_r2(1309162496, head(r), head(tail(r)))
                } else if __xar_case_k == sym("qf") {
                    xa_r4a_r2(4244635648, head(r), head(tail(r)))
                } else if __xar_case_k == sym("p0") {
                    xa_r4a_r3(1319146496, head(r), head(tail(r)), nth(2, r))
                } else if __xar_case_k == sym("p1") {
                    xa_r4a_r3(1314954240, head(r), head(tail(r)), nth(2, r))
                } else if __xar_case_k == sym("p2") {
                    xa_r4a_r3(1847591936, head(r), head(tail(r)), nth(2, r))
                } else if __xar_case_k == sym("p3") {
                    xa_r4a_r3(1847620608, head(r), head(tail(r)), nth(2, r))
                } else if __xar_case_k == sym("p4") {
                    xa_r4a_r3(1317021696, head(r), head(tail(r)), nth(2, r))
                } else if __xar_case_k == sym("p5") {
                    xa_r4a_r3(1317038080, head(r), head(tail(r)), nth(2, r))
                } else if __xar_case_k == sym("p6") {
                    xa_r4a_r3(1319115776, head(r), head(tail(r)), nth(2, r))
                } else if __xar_case_k == sym("p7") {
                    xa_r4a_r3(1319148544, head(r), head(tail(r)), nth(2, r))
                } else {
                    ins
                }
            },
            acc
        ))
    }
}

/// Emit semicolon-delimited AArch64 instruction string `s` onto `acc`.
pub fn xa_sba_s(s: Val, acc: Val) -> Val {
    if (s == "") {
        acc
    } else {
        xa_sba_slp(s, 0, s.len(), acc)
    }
}

/// Emit exact 2-byte (bpp==2), 3-byte (bpp==3), or 4-byte (bpp==4) store of w12 to [x1], advance by x5 (bpp).
// local
fn xa_r5a_png_st_px(l23: Val, lnext: Val, lloop: Val, acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = xa_sba_s("ci 5 4", __th_1);
    let __th_3 = cons(vec![sym("bcond"), "ne", l23], __th_2);
    let __th_4 = xa_sba_s("sw 12 1 0", __th_3);
    let __th_5 = cons(vec![sym("b"), lnext], __th_4);
    let __th_6 = cons(vec![sym("lbl"), l23], __th_5);
    let __th_7 = xa_sba_s("str-h 12 1 0;ci 5 2", __th_6);
    let __th_8 = cons(vec![sym("bcond"), "eq", lnext], __th_7);
    let __th_9 = xa_sba_s("ub 13 12 16 23;str-b 13 1 2", __th_8);
    let __th_10 = cons(vec![sym("lbl"), lnext], __th_9);
    let __th_11 = xa_sba_s("ar 1 1 5;ar 2 2 5;ar 3 3 5;ar 6 6 5;ai 7 6 4;cr 7 4", __th_10);
    cons(vec![sym("bcond"), "ls", lloop], __th_11)
}

/// Emit PNG bpp=1 tight register loops for Sub/FirstPaeth (1/6), Avg (3), FirstRowAvg (5, never loads pp), Paeth (4).
// local
fn xa_r5a_png_bpp1_onto(acc: Val) -> Val {
    let __th_1 = acc;
    xa_sba_s("l .Lq0m;cz 4 .Lqc;ci 0 1;bc eq .LqC;ci 0 6;bc eq .LqC;ci 0 3;bc eq .Lq0n;ci 0 5;bc eq .Lq0o;ci 0 4;bc ne .Lqc;mz 6 0 0;mz 7 0 0;mr 8 4;l .Lq0p;lb 9 3 0;sr 10 9 7;sr 11 6 7;ar 12 10 11;ci 10 0;bc ge .Lq0q;sr 10 31 10;l .Lq0q;ci 11 0;bc ge .Lq0r;sr 11 31 11;l .Lq0r;ci 12 0;bc ge .Lq0s;sr 12 31 12;l .Lq0s;mr 13 6;cr 11 10;bc ge .Lq0t;mr 10 11;mr 13 9;l .Lq0t;cr 12 10;bc ge .Lq0u;mr 13 7;l .Lq0u;lb 14 2 0;ar 13 13 14;ub 6 13 0 7;str-b 6 1 0;mr 7 9;ai 1 1 1;ai 2 2 1;ai 3 3 1;si 8 8 1;nz 8 .Lq0p;mr 0 4;b .Lq4;l .LqC;mz 6 0 0;mr 7 4;l .Lq0v;lb 8 2 0;ar 6 6 8;ub 6 6 0 7;str-b 6 1 0;ai 1 1 1;ai 2 2 1;si 7 7 1;nz 7 .Lq0v;mr 0 4;b .Lq4;l .Lq0n;mz 6 0 0;mr 7 4;l .Lq0w;lb 8 2 0;lb 9 3 0;ar 6 6 9;ub 6 6 1 63;ar 6 6 8;ub 6 6 0 7;str-b 6 1 0;ai 1 1 1;ai 2 2 1;ai 3 3 1;si 7 7 1;nz 7 .Lq0w;mr 0 4;b .Lq4;l .Lq0o;mz 6 0 0;mr 7 4;l .Lq0x;lb 8 2 0;ub 6 6 1 63;ar 6 6 8;ub 6 6 0 7;str-b 6 1 0;ai 1 1 1;ai 2 2 1;si 7 7 1;nz 7 .Lq0x;mr 0 4;b .Lq4", __th_1)
}

/// Emit AArch64 `flt 7` (pal8 RGB24 single/multi-row, nrows=x15), `flt 8` (pal8 RGBA32), `flt 12` (i32->u8 + bpp=3 2-lit pack).
/// Entry: x1=dp, x2=rp, x3=pp, x4=rb, x5=bpp, x15=nrows (for flt 7). Uses only caller-saved x0..x17 + v0..v1!
// local
fn xa_r5a_png_ext_onto(acc: Val) -> Val {
    let __th_1 = acc;
    xa_sba_s("l .Lq0y;mz 10 0 0;l .Lq0z;cz 15 .Lq0A;lb 6 2 0;nz 6 .LqE;ai 2 2 1;l .Lq0A;mr 9 4;l .Lq0B;ci 9 5;bc lo .LqF;lb 11 2 0;ldr-rw 12 3 11 1;or 10 10 12;sw 12 1 0;lb 11 2 1;ldr-rw 12 3 11 1;or 10 10 12;ai 6 1 3;sw 12 6 0;lb 11 2 2;ldr-rw 12 3 11 1;or 10 10 12;ai 6 1 6;sw 12 6 0;lb 11 2 3;ldr-rw 12 3 11 1;or 10 10 12;ai 6 1 9;sw 12 6 0;ai 2 2 4;ai 1 1 12;si 9 9 4;b .Lq0B;l .LqF;cz 9 .Lq0C;lb 11 2 0;ldr-rw 12 3 11 1;or 10 10 12;str-h 12 1 0;ub 13 12 16 23;str-b 13 1 2;ai 2 2 1;ai 1 1 3;si 9 9 1;b .LqF;l .Lq0C;ci 15 1;bc le .Lq0D;si 15 15 1;b .Lq0z;l .Lq0D;sb 10 10 0 31;ci 10 0;bc lt .LqE;mr 0 4;b .Lqk;l .LqE;mz 0 1 0;sr 0 31 0;b .Lqk;l .Lq0E;mr 9 4;l .Lq0F;ci 9 4;bc lo .LqG;lb 11 2 0;ldr-rw 12 3 11 1;sw 12 1 0;lb 11 2 1;ldr-rw 12 3 11 1;sw 12 1 4;lb 11 2 2;ldr-rw 12 3 11 1;sw 12 1 8;lb 11 2 3;ldr-rw 12 3 11 1;sw 12 1 12;ai 2 2 4;ai 1 1 16;si 9 9 4;b .Lq0F;l .LqG;cz 9 .Lq0G;lb 11 2 0;ldr-rw 12 3 11 1;sw 12 1 0;ai 2 2 1;ai 1 1 4;si 9 9 1;b .LqG;l .Lq0G;mr 0 4;b .Lqk;l .Lq0H;ci 5 0;bc eq .Lq0I;ci 5 3;bc ne .Lq0J;l .Lq0I;mr 7 1;mr 9 4;l .Lq0K;ci 9 4;bc lo .LqH;q7 0 2;qa 0 1;si 9 9 4;b .Lq0K;l .LqH;cz 9 .Lq0L;lw 11 2 0;sw 11 1 0;ai 2 2 4;ai 1 1 4;si 9 9 1;b .LqH;l .Lq0L;ci 5 3;bc ne .LqI;mz 9 2047 0;mz 14 256 1;mz 15 512 1;l .Lq0M;ldr-rw 11 7 9 1;sr 12 11 14;cr 12 14;bc hs .Lql;ub 12 11 0 3;ci 12 10;bc hi .Lql;lsrv 13 9 12;ldr-rw 13 7 13 1;sr 16 13 14;cr 16 14;bc hs .Lql;ub 16 13 0 3;ar 12 12 16;ci 12 11;bc hi .Lql;ub 11 11 8 15;orr-r-lsl 12 12 11 8;ub 13 13 8 15;orr-r-lsl 12 12 13 16;or 12 12 15;str-rw 12 7 9 1;l .Lql;si 9 9 1;ci 9 0;bc ge .Lq0M;l .LqI;mr 0 4;b .Lqk;l .Lq0J;mr 9 4;l .Lq0N;cz 9 .LqI;lw 11 2 0;ub 12 11 0 7;ub 13 11 8 15;ub 14 11 16 23;ub 15 11 24 31;ci 5 2;bc ne .Lq0O;ar 12 12 13;ub 12 12 0 7;ar 14 14 13;ub 14 14 0 7;l .Lq0O;orr-r-lsl 14 14 13 8;orr-r-lsl 14 14 12 16;orr-r-lsl 14 14 15 24;sw 14 1 0;ai 2 2 4;ai 1 1 4;si 9 9 1;b .Lq0N", __th_1)
}

/// Emit one unrolled branchless 1-lit/2-lit 11-bit lookup step for AArch64 flt 13 (x9=bb, x10=bc, x3=lt, x7=out).
/// Uses x11=entry, x12/x13 scratch, x17=0x01000000, x16=0x02000000 (hoisted once per call!).
// local
fn xa_r5a_inf_lit_step(mlbl: Val, acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = xa_sba_s("ub 11 9 0 10;ldr-rw 11 3 11 1;sr 12 11 17;cr 12 16", __th_1);
    let __th_3 = cons(vec![sym("bcond"), "hs", mlbl], __th_2);
    xa_sba_s("ub 12 11 0 3;lsrv 9 9 12;sr 10 10 12;ub 12 11 8 23;str-h 12 7 0;ub 12 11 24 31;ar 7 7 12", __th_3)
}

/// Emit AArch64 `flt 13` (R5 DEFLATE fast inflate): zero stack frame (uses x0..x17 + v0), branchless 64b refill,
/// 3x unrolled 1/2-lit 11-bit lt, 2-level sec, 10-bit dt, 16B NEON match copy + dup.16b/8h/4s dist=1/2/3/4 RLE!
/// Entry: x1=dp, x2=rp(s_base), x3=pp(lt 16384B), x4=ocap. State at [x1+x4]: bp, olen, lb, ol.
// local
fn xa_r5a_inflate_onto(acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = xa_sba_s("l .Lq5q;ar 4 1 4;lx 11 4 0;lx 7 4 8;lx 6 4 16;lx 8 4 24;ar 7 1 7;ar 8 1 8;ub 6 6 3 63;ar 6 2 6;ub 5 11 3 63;ar 5 2 5;mz 9 0 0;mz 10 0 0;ub 12 11 0 2;cz 12 .Lq0P;lb 9 5 0;lsrv 9 9 12;mz 10 8 0;sr 10 10 12;ai 5 5 1;l .Lq0P;mz 17 256 1;mz 16 512 1;l .Lq5;cr 5 6;bc hi .Lq0;cr 7 8;bc hi .Lq0;lx 12 5 0;lv 12 12 10;or 9 9 12;mz 12 63 0;sr 12 12 10;ub 12 12 3 63;ar 5 5 12;mz 12 56 0;or 10 10 12", __th_1);
    let __th_3 = xa_r5a_inf_lit_step(".Lq0Q", __th_2);
    let __th_4 = xa_r5a_inf_lit_step(".LqK", __th_3);
    let __th_5 = xa_r5a_inf_lit_step(".LqK", __th_4);
    xa_sba_s("b .Lq5;l .LqK;mz 12 2048 1;cr 11 12;bc lo .Lq0;ci 10 44;bc hs .LqL;cr 5 6;bc hi .Lq0;lx 12 5 0;lv 12 12 10;or 9 9 12;mz 12 63 0;sr 12 12 10;ub 12 12 3 63;ar 5 5 12;mz 12 56 0;or 10 10 12;b .LqL;l .Lq0Q;mz 12 2048 1;cr 11 12;bc lo .Lq0;l .LqL;mz 12 8192 1;cr 11 12;bc lo .LqM;ub 12 11 0 3;ci 12 1;bc lo .Lq0;ci 12 4;bc hi .Lq0;ub 13 11 4 15;mz 14 1 0;lv 14 14 12;si 14 14 1;ub 15 9 11 63;and-r 15 15 14;ar 13 13 15;ci 13 3072;bc hs .Lq0;ldr-rw 11 3 13 1;mz 12 2048 1;cr 11 12;bc hs .LqM;sr 12 11 17;cr 12 17;bc hs .Lq0;ub 12 11 0 3;ci 12 12;bc lo .Lq0;ub 13 11 8 15;str-b 13 7 0;ai 7 7 1;lsrv 9 9 12;sr 10 10 12;b .Lq5;l .LqM;mz 12 4096 1;cr 11 12;bc hs .Lq0;ub 12 11 0 3;cz 12 .Lq0;ub 13 11 22 24;lsrv 14 9 12;ar 15 12 13;mz 0 1 0;lv 0 0 13;si 0 0 1;and-r 14 14 0;ub 11 11 13 21;ar 11 11 14;si 12 11 1;ci 12 257;bc hi .Lq0;lsrv 14 9 15;ub 12 14 0 9;add-i12 13 3 3;ldr-rw 12 13 12 1;si 13 12 1;mz 0 4096 1;si 0 0 1;cr 13 0;bc hs .Lq0;ub 13 12 0 3;cz 13 .Lq0;lsrv 14 14 13;ub 0 12 24 27;ar 15 15 13;ar 15 15 0;cr 15 10;bc hi .Lq0;mz 13 1 0;lv 13 13 0;si 13 13 1;and-r 14 14 13;ub 12 12 9 23;ar 12 12 14;cz 12 .Lq0;sr 13 7 1;cr 12 13;bc hi .Lq0;lsrv 9 9 15;sr 10 10 15;mr 14 7;ar 7 7 11;sr 13 14 12;ci 12 16;bc lo .Lq0R;q7 0 13;qa 0 14;ci 11 16;bc le .Lq5;l .Lq0S;si 11 11 16;q7 0 13;qa 0 14;ci 11 16;bc gt .Lq0S;b .Lq5;l .Lq0R;ci 12 1;bc ne .Lq0T;lb 15 13 0;q8 0 15;b .LqN;l .Lq0T;ci 12 2;bc ne .Lq0U;ldr-h 15 13 0;q3 0 15;b .LqN;l .Lq0U;ci 12 4;bc ne .Lq0V;lw 15 13 0;q9 0 15;l .LqN;qa 0 14;ci 11 16;bc le .Lq5;l .Lq0W;si 11 11 16;qa 0 14;ci 11 16;bc gt .Lq0W;b .Lq5;l .Lq0V;ci 12 3;bc ne .Lq0X;lw 15 13 0;ub 15 15 0 23;orr-r-lsl 15 15 15 24;l .Lq0Y;sx 15 14 0;ai 14 14 6;si 11 11 6;ci 11 0;bc gt .Lq0Y;b .Lq5;l .Lq0X;ci 12 8;bc lo .LqP;l .Lq0Z;lx 15 13 0;sx 15 14 0;ai 13 13 8;ai 14 14 8;si 11 11 8;ci 11 0;bc gt .Lq0Z;b .Lq5;l .LqP;lb 15 13 0;str-b 15 14 0;ai 13 13 1;ai 14 14 1;si 11 11 1;ci 11 0;bc gt .LqP;b .Lq5;l .Lq0;sr 5 5 2;ub 5 5 61 60;sr 5 5 10;sx 5 4 0;sr 7 7 1;sx 7 4 8;mz 0 1 0;b .Lq10", __th_5)
}

/// Broadcast 32-bit signed constant `c` into NEON `vd.4s` using x14 (`movz`/`movk` + `dup.4s`).
// local
fn xa_r5a_dup_s4_full(vd: Val, c: Val, acc: Val) -> Val {
    let u = (c & 4294967295);
    let lo = (u & 65535);
    let hi = (u >> 16);
    let a0 = if (hi == 0) {
        cons(vec![sym("movz"), 14, lo, 0], acc)
    } else {
        cons(vec![sym("movk"), 14, hi, 1], cons(vec![sym("movz"), 14, lo, 0], acc))
    };
    cons(xa_r4a_r2(1308888064, vd, 14), a0)
}

/// Hoist exact 16-bit JPEG BT.601 constants into v20..v23 (.8h): 13172 (R), -7471 (B), -22554 (G cb), 18734 (G cr).
// local
fn xa_r5a_hoist_jpeg_ycc(acc: Val) -> Val {
    xa_sba_s("mz 14 13172 0;q3 20 14;movn 14 7470 0;q3 21 14;movn 14 22553 0;q3 22 14;mz 14 18734 0;q3 23 14", acc)
}

/// Fancy 4:2:0 chroma upsample (8+2 bytes at [r0] & [r1] -> 16 u16/s16 pixels in v_lo.8h & v_hi.8h; optional -128 if sub128).
/// When sub128 is true (JPEG), uses hoisted v26.8b=3, v25.8h=3, v27.8h=-2040/-2041, v24.8h=-1/+1 and post-indexes r0,r1 by +8.
// local
fn xa_r5a_fancy_ch(r0: Val, r1: Val, v_lo: Val, v_hi: Val, sub128: Val, acc: Val) -> Val {
    if al_truthy(&(sub128)) {
        let __th_1 = acc;
        let __th_2 = cons(xa_r4a_r2(4232060928, 0, r0), __th_1);
        let __th_3 = cons(xa_r4a_r2(4232060928, 1, r1), __th_2);
        let __th_4 = xa_sba_s("r3 773898240 30 0 26;r3 773853184 30 30 1", __th_3);
        let __th_5 = cons(xa_r4a_r2(4232086528, 0, r0), __th_4);
        let __th_6 = cons(xa_r4a_r2(4232086528, 1, r1), __th_5);
        let __th_7 = xa_sba_s("r3 773898240 28 0 26;r3 773853184 28 28 1;v-ext 29 28 30 2;ru 1847486429;v-mov 31 27;r3 1314952192 31 29 25;v-add h8 28 31 28;r2 1327236096 28 28;v-add h8 30 31 30;v-add h8 30 30 24;r2 1327236096 30 30", __th_6);
        let __th_8 = cons(xa_r4a_r3(1312831488, v_lo, 28, 30), __th_7);
        cons(xa_r4a_r3(1312847872, v_hi, 28, 30), __th_8)
    } else {
        let __th_1 = acc;
        let __th_2 = cons(vec![sym("ldr-d"), 0, r0, 0], __th_1);
        let __th_3 = cons(vec![sym("ldr-d"), 1, r1, 0], __th_2);
        let __th_4 = xa_sba_s("q1 0 0;q1 1 1;v-add h8 28 0 0;v-add h8 28 28 0;v-add h8 28 28 1", __th_3);
        let __th_5 = cons(vec![sym("add-i"), 14, r0, 2], __th_4);
        let __th_6 = cons(vec![sym("add-i"), 15, r1, 2], __th_5);
        let __th_7 = xa_sba_s("ldr-d 0 14 0;ldr-d 1 15 0;q1 0 0;q1 1 1;v-add h8 30 0 0;v-add h8 30 30 0;v-add h8 30 30 1;v-ext 29 28 30 2;ru 1847486429;v-add h8 31 29 29;v-add h8 31 31 29;v-add h8 31 31 27;v-add h8 28 31 28;r2 1864107008 28 28;v-add h8 30 31 30;r2 1864107008 30 30", __th_6);
        let __th_8 = cons(xa_r4a_r3(1312831488, v_lo, 28, 30), __th_7);
        cons(xa_r4a_r3(1312847872, v_hi, 28, 30), __th_8)
    }
}

/// Convert 8 pixels (vy.8h, vcb.8h signed, vcr.8h signed) -> R/G/B in v28/v29/v30 (.8h), bit-exact across all 256^3 triples!
/// Uses 8-wide sqrdmulh.8h for R/B and smull/smlal+rshrn #16 for G; hoisted .8h: v20=13172, v21=-7471, v22=-22554, v23=18734.
// local
fn xa_r5a_jpeg_ycc8(vy: Val, vcb: Val, vcr: Val, acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = cons(xa_r4a_r3(1851831296, 28, vcr, 20), __th_1);
    let __th_3 = cons(vec![sym("v-add"), sym("h8"), 28, 28, vcr], __th_2);
    let __th_4 = cons(vec![sym("v-add"), sym("h8"), 28, 28, vy], __th_3);
    let __th_5 = cons(xa_r4a_r3(1851831296, 30, vcb, 21), __th_4);
    let __th_6 = cons(vec![sym("v-add"), sym("h8"), 30, 30, vcb], __th_5);
    let __th_7 = cons(vec![sym("v-add"), sym("h8"), 30, 30, vcb], __th_6);
    let __th_8 = cons(vec![sym("v-add"), sym("h8"), 30, 30, vy], __th_7);
    let __th_9 = cons(xa_r4a_r3(241221632, 2, vcb, 22), __th_8);
    let __th_10 = cons(xa_r4a_r3(241205248, 2, vcr, 23), __th_9);
    let __th_11 = xa_sba_s("r2 252742656 29 2", __th_10);
    let __th_12 = cons(xa_r4a_r3(1314963456, 2, vcb, 22), __th_11);
    let __th_13 = cons(xa_r4a_r3(1314947072, 2, vcr, 23), __th_12);
    let __th_14 = xa_sba_s("r2 1326484480 29 2", __th_13);
    let __th_15 = cons(vec![sym("v-sub"), sym("h8"), 29, 29, vcr], __th_14);
    cons(vec![sym("v-add"), sym("h8"), 29, 29, vy], __th_15)
}

/// Convert 8 pixels (vy.8h, vu.8h, vv.8h unsigned) -> R/G/B in v28/v29/v30 (8h) using exact 32b VP8 ITU-R BT.601!
/// Hoisted constants: v20=19077, v21=26149, v22=6419, v23=13320, v24=33050, v25=-14234, v26=8708, v19=255(16b).
// local
fn xa_r5a_vp8_yuv8(vy: Val, vu: Val, vv: Val, acc: Val) -> Val {
    let half = (|a, is_hi| {
        let uop = (if al_truthy(&(is_hi)) { 1863361536 } else { 789619712 });
        let nop = (if al_truthy(&(is_hi)) { 1314998272 } else { 241256448 });
        let __th_1 = a;
        let __th_2 = cons(xa_r4a_r2(uop, 2, vy), __th_1);
        let __th_3 = xa_sba_s("p7 2 2 20;r2 1329071104 2 2", __th_2);
        let __th_4 = cons(xa_r4a_r2(uop, 3, vu), __th_3);
        let __th_5 = cons(xa_r4a_r2(uop, 31, vv), __th_4);
        let __th_6 = xa_sba_s("p7 16 31 21;r2 1329071104 16 16;a 16 16 2;a 16 16 25;r2 1329202176 16 16", __th_5);
        let __th_7 = cons(xa_r4a_r2(nop, 28, 16), __th_6);
        let __th_8 = xa_sba_s("p7 16 3 22;r2 1329071104 16 16;p7 17 31 23;r2 1329071104 17 17;s 16 2 16;s 16 16 17;a 16 16 26;r2 1329202176 16 16", __th_7);
        let __th_9 = cons(xa_r4a_r2(nop, 29, 16), __th_8);
        let __th_10 = xa_sba_s("p7 16 3 24;r2 1329071104 16 16;a 16 16 2;a 16 16 18;r2 1329202176 16 16", __th_9);
        cons(xa_r4a_r2(nop, 30, 16), __th_10)
    });
    half(half(acc, None), true)
}

/// Convert 8 pixels (vy/vu/vv in 8h) -> R/G/B u8 directly into v16/v17/v18 (lo8 if !is-hi, hi8 if is-hi) via 8-wide 16-bit sqdmulh.8h!
/// Bit-exact across all 256^3 (Y,U,V) triples. Hoisted 8h: v20=19077, v21=26149, v22=6419, v23=13320, v24=282, v25=-14234, v26=8708, v2=-17685.
// local
fn xa_r5a_vp8_yuv8_h8(vy: Val, vu: Val, vv: Val, is_hi: Val, acc: Val) -> Val {
    let qop = (if al_truthy(&(is_hi)) { 1847666688 } else { 773924864 });
    let __th_1 = acc;
    let __th_2 = cons(xa_r4a_r2(1326928896, 28, vy), __th_1);
    let __th_3 = cons(xa_r4a_r2(1326928896, 29, vu), __th_2);
    let __th_4 = cons(xa_r4a_r2(1326928896, 30, vv), __th_3);
    let __th_5 = xa_sba_s("r3 1314960384 28 28 20;r3 1314960384 31 30 21;v-add h8 3 28 25;v-add h8 31 3 31;r2 1327105024 31 31", __th_4);
    let __th_6 = cons(xa_r4a_r2(qop, 16, 31), __th_5);
    let __th_7 = xa_sba_s("r3 1314960384 31 29 22;r3 1314960384 3 30 23;v-sub h8 31 28 31;v-sub h8 31 31 3;v-add h8 31 31 26;r2 1327105024 31 31", __th_6);
    let __th_8 = cons(xa_r4a_r2(qop, 17, 31), __th_7);
    let __th_9 = xa_sba_s("r3 1314960384 31 29 24;v-add h8 3 28 2;v-add h8 31 3 31;r3 1314917376 31 31 29;r2 1327105024 31 31", __th_8);
    cons(xa_r4a_r2(qop, 18, 31), __th_9)
}

/// Emit AArch64 NEON `flt 10` color kernels: bpp=11/12 (JPEG 4:2:0 RGB24 st3.16b) & bpp=14/15 (VP8 fancy RGBA32 st4.16b)!
/// bpp=12/14 accept a 32B pointer descriptor pp={u0p, u1p, v0p, v1p} for direct zero-copy planar I420 conversion!
/// Entry: x1=dp, x2=yp, x3=c0p/pp, x4=rb, x5=bpp, x15=fbm>>12. Uses only x0..x17, v0..v7, v16..v31!
// local
fn xa_r5a_color_onto(acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = xa_sba_s("l .Lq11;ci 4 20;bc lo .Lq2;si 6 4 4;ub 6 6 4 63;ub 6 6 60 59;cz 6 .Lq2;ub 7 15 0 3;ub 8 15 4 27;ci 5 11;bc eq .Lq12;ci 5 12;bc eq .Lq13;ci 5 15;bc eq .Lq14;ci 5 14;bc eq .Lq15;b .Lq2;l .Lq13;lx 9 3 8;lx 10 3 16;lx 11 3 24;lx 3 3 0;b .Lq16;l .Lq12;mr 9 3;ci 7 1;bc ne .Lq17;ar 9 3 8;b .LqQ;l .Lq17;ci 7 2;bc ne .LqQ;sr 9 3 8;l .LqQ;al 10 3 8 3;al 11 9 8 3;l .Lq16;ai 1 1 6;ai 2 2 2;mr 12 6", __th_1);
    let __th_3 = xa_r5a_hoist_jpeg_ycc(__th_2);
    let __th_4 = xa_sba_s("mz 14 3 0;q8 26 14;q3 25 14;movn 14 2039 0;movn 13 0 0;ci 7 3;bc ne .Lq18;movn 14 2040 0;mz 13 1 0;l .Lq18;q3 27 14;q3 24 13;l .Lq19", __th_3);
    let __th_5 = xa_r5a_fancy_ch(3, 9, 4, 5, true, __th_4);
    let __th_6 = xa_r5a_fancy_ch(10, 11, 6, 7, true, __th_5);
    let __th_7 = xa_sba_s("q7 0 2;q5 1 0;q1 0 0", __th_6);
    let __th_8 = xa_r5a_jpeg_ycc8(0, 4, 6, __th_7);
    let __th_9 = xa_sba_s("q2 16 28;q2 17 29;q2 18 30", __th_8);
    let __th_10 = xa_r5a_jpeg_ycc8(1, 5, 7, __th_9);
    let __th_11 = xa_sba_s("q6 16 28;q6 17 29;q6 18 30;ru 1285505072;si 12 12 16;nz 12 .Lq19;mr 0 6;b .Lq9;l .Lq15;lx 9 3 8;lx 10 3 16;lx 11 3 24;lx 3 3 0;b .Lq1a;l .Lq14;mr 9 3;ci 7 1;bc ne .Lq1b;ar 9 3 8;b .LqR;l .Lq1b;ci 7 2;bc ne .LqR;sr 9 3 8;l .LqR;al 14 8 8 2;ar 14 14 14;ar 10 3 14;ar 11 9 14;l .Lq1a;ai 1 1 8;ai 2 2 2;mr 12 6;mz 14 19077 0;v-dup-gpr h8 20 14;mz 14 26149 0;v-dup-gpr h8 21 14;mz 14 6419 0;v-dup-gpr h8 22 14;mz 14 13320 0;v-dup-gpr h8 23 14;mz 14 282 0;v-dup-gpr h8 24 14;mz 14 51302 0;v-dup-gpr h8 25 14;mz 14 8708 0;v-dup-gpr h8 26 14;mz 14 47851 0;v-dup-gpr h8 2 14;mz 14 8 0;v-dup-gpr h8 27 14;ru 1325918195;l .Lq1c;ci 7 3;bc eq .Lq1d", __th_10);
    let __th_12 = xa_r5a_fancy_ch(3, 9, 4, 5, None, __th_11);
    let __th_13 = xa_r5a_fancy_ch(10, 11, 6, 7, None, __th_12);
    let __th_14 = xa_sba_s("b .Lq1e;l .Lq1d;ai 14 3 1;ldr-d 4 14 0;ai 15 10 1;ldr-d 6 15 0;ru 1308899460;ru 1309030598;q5 5 4;q1 4 4;q5 7 6;q1 6 6;l .Lq1e;q7 0 2;q5 1 0;q1 0 0", __th_13);
    let __th_15 = xa_r5a_vp8_yuv8_h8(0, 4, 6, None, __th_14);
    let __th_16 = xa_r5a_vp8_yuv8_h8(1, 5, 7, true, __th_15);
    xa_sba_s("ru 1285488688;ai 3 3 8;ai 9 9 8;ai 10 10 8;ai 11 11 8;si 12 12 16;nz 12 .Lq1c;mr 0 6;b .Lq9", __th_16)
}

/// Emit inline AArch64 MSB-aligned SWAR big-endian 32-bit JPEG refill into (x24=bb_msb, x25=bc) from x22=src (x23=safe_end).
/// Uses hoisted SWAR 0xFF constants x12=0x01010101, x13=0x80808080 and calls shared `.Lqm`. Clobbers x0, x1, x2, x6 (and x30 on slow path).
// local
fn xa_r5a_jdec_refill_ex(pfx: Val, send_off: Val, acc: Val) -> Val {
    let lok = concat(pfx, "_ok");
    let lsl = concat(pfx, "_sl");
    let a0 = {
        let __th_1 = acc;
        let __th_2 = xa_sba_s("ci 25 29", __th_1);
        let __th_3 = cons(vec![sym("bcond"), "hs", lok], __th_2);
        let __th_4 = xa_sba_s("cr 22 23", __th_3);
        let __th_5 = cons(vec![sym("bcond"), "hi", lsl], __th_4);
        let __th_6 = xa_sba_s("lw 0 22 0;ru 1522534400;mvn-r 6 0;sr 6 6 12;and-r 6 6 0;and-r 6 6 13", __th_5);
        let __th_7 = cons(vec![sym("cbnz"), 6, lsl], __th_6);
        let __th_8 = xa_sba_s("mz 1 32 0;sr 1 1 25;lv 0 0 1;or 24 24 0;ai 25 25 32;ai 22 22 4", __th_7);
        let __th_9 = cons(vec![sym("b"), lok], __th_8);
        cons(vec![sym("lbl"), lsl], __th_9)
    };
    let a1 = if (send_off >= 0) {
        cons(vec![sym("ldr-x"), 2, 31, send_off], a0)
    } else {
        xa_sba_s("mr 2 21", a0)
    };
    let __th_1 = a1;
    let __th_2 = xa_sba_s("bl .Lqm", __th_1);
    cons(vec![sym("lbl"), lok], __th_2)
}

/// Emit inline 48-bit (6-byte) 64-bit-SWAR JPEG refill for `.Lq1f` (`x23 = send - 8`, `x12 = 0x0101..01`, `x13 = 0x8080..80`).
/// Callers trigger at `bc <= 12` so `bc_new <= 60` (lossless 61-bit fixnum; 6B loaded via 8B `ldr x0`, strictly within `x22 <= send - 8`).
// local
fn xa_r5a_jdec_refill_48_body(lsl: Val, lok: Val, acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = xa_sba_s("cr 22 23", __th_1);
    let __th_3 = cons(vec![sym("bcond"), "hi", lsl], __th_2);
    let __th_4 = xa_sba_s("lx 0 22 0;ru 3670019072;ub 0 0 16 63;mvn-r 6 0;sr 6 6 12;and-r 6 6 0;and-r 6 6 13", __th_3);
    let __th_5 = cons(vec![sym("cbnz"), 6, lsl], __th_4);
    let __th_6 = xa_sba_s("mz 1 16 0;sr 1 1 25;lv 0 0 1;or 24 24 0;ai 25 25 48;ai 22 22 6", __th_5);
    let __th_7 = cons(vec![sym("b"), lok], __th_6);
    let __th_8 = cons(vec![sym("lbl"), lsl], __th_7);
    xa_sba_s("lx 2 31 536;bl .Lqm", __th_8)
}

/// Emit inline 48-bit SWAR JPEG refill for `.Lq1f` (send_ptr at [sp+536], triggers when `bc <= 12` so `bc_new <= 60`).
// local
fn xa_r5a_jdec_refill(pfx: Val, acc: Val) -> Val {
    let lok = concat(pfx, "_ok");
    let lsl = concat(pfx, "_sl");
    let __th_1 = acc;
    let __th_2 = xa_sba_s("ci 25 12", __th_1);
    let __th_3 = cons(vec![sym("bcond"), "hi", lok], __th_2);
    let __th_4 = xa_r5a_jdec_refill_48_body(lsl, lok, __th_3);
    cons(vec![sym("lbl"), lok], __th_4)
}

/// Emit inline 1..16-bit canonical JPEG Huffman slow decode from MSB-aligned x24 (tbl-off=0 for DC, 512 for AC).
/// Refills when `bc < 16` (48-bit SWAR if `bc <= 12`, byte-wise `.Lqm` otherwise, preserving `bc <= 60`) and computes `slow_ptr` from `x21` + `[sp+624]`.
// local
fn xa_r5a_jdec_slow(tbl_off: Val, pfx: Val, lgot: Val, acc: Val) -> Val {
    let llp = concat(pfx, "_lp");
    let lnx = concat(pfx, "_nx");
    let lok = concat(pfx, "_rok");
    let lsl = concat(pfx, "_rsl");
    let lcy = concat(pfx, "_cy");
    let __th_1 = acc;
    let __th_2 = xa_sba_s("ci 25 16", __th_1);
    let __th_3 = cons(vec![sym("bcond"), "hs", lok], __th_2);
    let __th_4 = xa_sba_s("ci 25 12", __th_3);
    let __th_5 = cons(vec![sym("bcond"), "hi", lsl], __th_4);
    let __th_6 = xa_r5a_jdec_refill_48_body(lsl, lok, __th_5);
    let __th_7 = cons(vec![sym("lbl"), lok], __th_6);
    let __th_8 = xa_sba_s("add-i12 11 21 4;lx 2 31 624", __th_7);
    let __th_9 = cons(vec![sym("cbz"), 2, lcy], __th_8);
    let __th_10 = xa_sba_s("ai 11 11 1024", __th_9);
    let __th_11 = cons(vec![sym("lbl"), lcy], __th_10);
    let __th_12 = cons(vec![sym("add-i"), 11, 11, (512 + tbl_off)], __th_11);
    let __th_13 = xa_sba_s("mz 6 1 0", __th_12);
    let __th_14 = cons(vec![sym("lbl"), llp], __th_13);
    let __th_15 = xa_sba_s("ci 6 16;bc hi .Lq1;cr 6 25;bc hi .Lq1;si 2 6 1;al 2 11 2 2;lw 9 2 0;sb 9 9 0 31;neg-r 1 6;lsrv 0 24 1;cr 0 9", __th_14);
    let __th_16 = cons(vec![sym("bcond"), "ge", lnx], __th_15);
    let __th_17 = xa_sba_s("lv 24 24 6;sr 25 25 6;lw 9 2 64;sb 9 9 0 31;ar 0 0 9;ci 0 0;bc lt .Lq1;ci 0 255;bc hi .Lq1;ar 0 11 0;lb 0 0 128", __th_16);
    let __th_18 = cons(vec![sym("b"), lgot], __th_17);
    let __th_19 = cons(vec![sym("lbl"), lnx], __th_18);
    let __th_20 = xa_sba_s("ai 6 6 1", __th_19);
    cons(vec![sym("b"), llp], __th_20)
}

/// Emit compact `bs == 1` (1/8 thumbnail) AC skip loop (`x16 = k - 64`) so full/1/2/1/4 AC hot path never checks `x14 == 1`.
// local
fn xa_r5a_jdec_ac_skip1(acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = xa_sba_s("l .Lq6k", __th_1);
    let __th_3 = xa_r5a_jdec_refill(".Lq6l", __th_2);
    let __th_4 = xa_sba_s("ci 25 10;bc lo .Lq6m;ub 0 24 54 63;ldr-rw 0 10 0 1;ub 1 0 0 4;subs-r 25 25 1;bc lo .Lq1;lv 24 24 1;tbz 0 5 .Lq6n;ub 6 0 6 9;adds-r 16 16 6;bc ge .Lq1;b .Lq6o;l .Lq6m", __th_3);
    let __th_5 = xa_r5a_jdec_slow(512, ".Lq6p", ".Lq6q", __th_4);
    let __th_6 = xa_sba_s("l .Lq6n;cz 0 .Lq6m;ub 0 0 6 31;l .Lq6q;cz 0 .Lqp;ci 0 240;bc ne .Lq6r;adds-i 16 16 16;bc gt .Lq1;bc eq .Lqp;b .Lq6k;l .Lq6r;ub 9 0 0 3;cz 9 .Lq1;ci 9 11;bc hi .Lq1;ub 6 0 4 7;adds-r 16 16 6;bc ge .Lq1", __th_5);
    let __th_7 = xa_r5a_jdec_refill(".Lq6s", __th_6);
    xa_sba_s("cr 9 25;bc hi .Lq1;lv 24 24 9;sr 25 25 9;l .Lq6o;adds-i 16 16 1;bc lt .Lq6k;b .Lqp", __th_7)
}

/// Emit AArch64 Baseline JPEG DC + AC Huffman decode into s16[64] at [x8+0..127] (entry: x14=bs, x15=qzz, x10=htab_dc).
/// Sets x17=sparsity mask (bit 6=row>=4, bit 3=col>=4, bit 0=any AC stored), x27=dc0, x16=k-64; 26-insn hot AC loop with 48-bit refill.
// local
fn xa_r5a_jdec_huff(acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = xa_sba_s("mz 17 0 0", __th_1);
    let __th_3 = xa_r5a_jdec_refill(".Lq5r", __th_2);
    let __th_4 = xa_sba_s("ci 25 10;bc lo .LqS;ub 0 24 54 63;ldr-rw 0 10 0 1;ub 1 0 0 4;subs-r 25 25 1;bc lo .Lq1;lv 24 24 1;tbz 0 5 .Lq1h;ub 0 0 10 31;si 0 0 2048;b .LqT;l .LqS", __th_3);
    let __th_5 = xa_r5a_jdec_slow(0, ".Lq5s", ".Lq1i", __th_4);
    let __th_6 = xa_sba_s("l .Lq1h;cz 0 .LqS;ub 0 0 6 31;l .Lq1i;ci 0 11;bc hi .Lq1;cz 0 .LqT;mr 9 0", __th_5);
    let __th_7 = xa_r5a_jdec_refill(".Lq5t", __th_6);
    let __th_8 = xa_sba_s("cr 9 25;bc hi .Lq1;neg-r 1 9;lsrv 0 24 1;mvn-r 2 24;lsrv 2 2 1;ci 24 0;csneg 0 0 2 \"lt\";lv 24 24 9;sr 25 25 9;l .LqT;lx 7 31 624;ai 11 31 592;al 11 11 7 3;lx 2 11 0;ar 0 0 2;sx 0 11 0;ldr-h 2 15 2;sb 2 2 0 15;mul 27 0 2;str-h 27 8 0;ai 15 15 256;movn 16 62 0;add-i12 10 10 1;ci 14 1;bc eq .Lq6k;l .LqU;ci 25 12;bc ls .Lq6f;l .Lq6g;ub 0 24 54 63;ldr-rw 0 10 0 1;ub 1 0 0 4;subs-r 25 25 1;bc lo .Lq1;lv 24 24 1;tbz 0 5 .Lq1k;ub 6 0 6 9;adds-r 16 16 6;bc ge .Lq1;ub 0 0 10 31;si 0 0 2048;l .Lq1l;ldr-rw 2 15 16 1;ub 6 2 0 15;sb 2 2 16 31;mul 0 0 2;ai 11 0 1024;ci 11 2047;bc hi .Lq1;str-rh 0 8 6 0;or 17 17 6;orr-bm 17 17 0 0;adds-i 16 16 1;bc lt .LqU;b .Lqp;l .Lq6f", __th_7);
    let __th_9 = xa_r5a_jdec_refill_48_body(".Lq6i", ".Lq6g", __th_8);
    let __th_10 = xa_sba_s("ci 25 10;bc hs .Lq6g;l .LqV", __th_9);
    let __th_11 = xa_r5a_jdec_slow(512, ".Lq5v", ".Lq1m", __th_10);
    let __th_12 = xa_sba_s("l .Lq1k;cz 0 .LqV;ub 0 0 6 31;l .Lq1m;cz 0 .Lqp;ci 0 240;bc ne .Lq1n;adds-i 16 16 16;bc gt .Lq1;bc eq .Lqp;b .LqU;l .Lq1n;ub 9 0 0 3;cz 9 .Lq1;ci 9 11;bc hi .Lq1;ub 6 0 4 7;adds-r 16 16 6;bc ge .Lq1", __th_11);
    let __th_13 = xa_r5a_jdec_refill(".Lq5w", __th_12);
    let __th_14 = xa_sba_s("cr 9 25;bc hi .Lq1;neg-r 1 9;lsrv 0 24 1;mvn-r 2 24;lsrv 2 2 1;ci 24 0;csneg 0 0 2 \"lt\";lv 24 24 9;sr 25 25 9;b .Lq1l", __th_13);
    let __th_15 = xa_r5a_jdec_ac_skip1(__th_14);
    xa_sba_s("l .Lqp", __th_15)
}

/// Emit one NEON exact s4 4x4 scaled IDCT pass (IJG jidctred) from [sp+256] to [sp+0] (ncol_b=32 for Pass 1, 16 for Pass 2).
// local
fn xa_r5a_idct4_pass_onto(acc: Val, pfx: Val, ncol_b: Val, bias: Val, shift: Val) -> Val {
    let sshr_base = (1327498240 | al_wrap((al_wrap((32 - shift)) << 16)));
    let lhead = concat(pfx, "_h");
    let a0 = {
        let __th_1 = acc;
        let __th_2 = xa_sba_s("mz 6 0 0", __th_1);
        let __th_3 = cons(vec![sym("lbl"), lhead], __th_2);
        let __th_4 = xa_sba_s("ai 7 31 256;ar 7 7 6;lq 0 7 0;lq 1 7 32;lq 2 7 64;lq 3 7 96;lq 5 7 160;lq 6 7 192;lq 7 7 224", __th_3);
        let __th_5 = xa_r5a_dup_s4(28, 16384, __th_4);
        let __th_6 = xa_sba_s("m 16 0 28", __th_5);
        let __th_7 = xa_r5a_dup_s4(28, 15137, __th_6);
        let __th_8 = xa_sba_s("m 18 2 28", __th_7);
        let __th_9 = xa_r5a_dup_s4(28, -6270, __th_8);
        xa_sba_s("v-mla s4 18 6 28;a 20 16 18;s 22 16 18", __th_9)
    };
    let a1 = xa_r5a_s4_dot4(a0, 24, 7, -1730, 5, 11893, 3, -17799, 1, 8697);
    let a2 = xa_r5a_s4_dot4(a1, 25, 7, -4176, 5, -4926, 3, 7373, 1, 20995);
    let a3 = {
        let b0 = if (bias <= 65535) {
            cons(vec![sym("movz"), 14, bias, 0], a2)
        } else {
            cons(vec![sym("movz"), 14, (bias >> 16), 1], a2)
        };
        let __th_1 = b0;
        xa_sba_s("q9 28 14;a 20 20 28;a 22 22 28", __th_1)
    };
    let __th_1 = a3;
    let __th_2 = xa_sba_s("ai 7 31 0;ar 7 7 6;a 0 20 25", __th_1);
    let __th_3 = cons(xa_r4a_r2(sshr_base, 0, 0), __th_2);
    let __th_4 = xa_sba_s("sq 0 7 0;a 0 22 24", __th_3);
    let __th_5 = cons(xa_r4a_r2(sshr_base, 0, 0), __th_4);
    let __th_6 = xa_sba_s("sq 0 7 32;s 0 22 24", __th_5);
    let __th_7 = cons(xa_r4a_r2(sshr_base, 0, 0), __th_6);
    let __th_8 = xa_sba_s("sq 0 7 64;s 0 20 25", __th_7);
    let __th_9 = cons(xa_r4a_r2(sshr_base, 0, 0), __th_8);
    let __th_10 = xa_sba_s("sq 0 7 96;ai 6 6 16", __th_9);
    let __th_11 = cons(vec![sym("cmp-i"), 6, ncol_b], __th_10);
    cons(vec![sym("bcond"), "lo", lhead], __th_11)
}

/// Emit one NEON exact s4 2x2 scaled IDCT pass (IJG jidctred) from [sp+256] to [sp+0] (ncol_b=32 for Pass 1, 16 for Pass 2).
// local
fn xa_r5a_idct2_pass_onto(acc: Val, pfx: Val, ncol_b: Val, bias: Val, shift: Val) -> Val {
    let sshr_base = (1327498240 | al_wrap((al_wrap((32 - shift)) << 16)));
    let lhead = concat(pfx, "_h");
    let a0 = {
        let __th_1 = acc;
        let __th_2 = xa_sba_s("mz 6 0 0", __th_1);
        let __th_3 = cons(vec![sym("lbl"), lhead], __th_2);
        let __th_4 = xa_sba_s("ai 7 31 256;ar 7 7 6;lq 0 7 0;lq 1 7 32;lq 3 7 96;lq 5 7 160;lq 7 7 224", __th_3);
        let __th_5 = xa_r5a_dup_s4(28, 32768, __th_4);
        xa_sba_s("m 20 0 28", __th_5)
    };
    let a1 = xa_r5a_s4_dot4(a0, 24, 7, -5906, 5, 6967, 3, -10426, 1, 29692);
    let a2 = {
        let b0 = if (bias <= 65535) {
            cons(vec![sym("movz"), 14, bias, 0], a1)
        } else {
            cons(vec![sym("movz"), 14, (bias >> 16), 1], a1)
        };
        let __th_1 = b0;
        xa_sba_s("q9 28 14;a 20 20 28", __th_1)
    };
    let __th_1 = a2;
    let __th_2 = xa_sba_s("ai 7 31 0;ar 7 7 6;a 0 20 24", __th_1);
    let __th_3 = cons(xa_r4a_r2(sshr_base, 0, 0), __th_2);
    let __th_4 = xa_sba_s("sq 0 7 0;s 0 20 24", __th_3);
    let __th_5 = cons(xa_r4a_r2(sshr_base, 0, 0), __th_4);
    let __th_6 = xa_sba_s("sq 0 7 32;ai 6 6 16", __th_5);
    let __th_7 = cons(vec![sym("cmp-i"), 6, ncol_b], __th_6);
    cons(vec![sym("bcond"), "lo", lhead], __th_7)
}

/// Emit AArch64 64-bit JPEG Huffman bit-packer `put64` (x0=bits, x1=nbits 1..27 -> x24=bb, x25=bc, x22=out_ptr).
/// Uses SWAR 8-byte zero-0xFF fast path (`rev x0, x24` + 1x `str-x`), falling back to byte-stuffing on any 0xFF!
// local
fn xa_r5a_jenc_put64(pfx: Val, acc: Val) -> Val {
    let lfl = concat(pfx, "_fl");
    let lnf = concat(pfx, "_nf");
    let lsl = concat(pfx, "_sl");
    let llp = concat(pfx, "_lp");
    let lff = concat(pfx, "_ff");
    let __th_1 = acc;
    let __th_2 = xa_sba_s("ar 2 25 1;ci 2 64", __th_1);
    let __th_3 = cons(vec![sym("bcond"), "hs", lfl], __th_2);
    let __th_4 = xa_sba_s("lv 24 24 1;or 24 24 0;mr 25 2", __th_3);
    let __th_5 = cons(vec![sym("b"), lnf], __th_4);
    let __th_6 = cons(vec![sym("lbl"), lfl], __th_5);
    let __th_7 = xa_sba_s("si 2 2 64;mz 6 64 0;sr 6 6 25;lv 24 24 6;lsrv 6 0 2;or 24 24 6;ru 3670019840;mz 6 65535 0;movk 6 65535 1;movk 6 65535 2;movk 6 65535 3;eor-r 6 0 6;mz 7 257 0;movk 7 257 1;movk 7 257 2;movk 7 257 3;sr 6 6 7;and-r 6 6 0;mz 7 32896 0;movk 7 32896 1;movk 7 32896 2;movk 7 32896 3;and-r 6 6 7", __th_6);
    let __th_8 = cons(vec![sym("cbnz"), 6, lsl], __th_7);
    let __th_9 = xa_sba_s("sx 0 22 0;ai 22 22 8", __th_8);
    let __th_10 = cons(vec![sym("b"), lff], __th_9);
    let __th_11 = cons(vec![sym("lbl"), lsl], __th_10);
    let __th_12 = xa_sba_s("mz 6 8 0", __th_11);
    let __th_13 = cons(vec![sym("lbl"), llp], __th_12);
    let __th_14 = xa_sba_s("ub 7 0 0 7;str-b 7 22 0;ai 22 22 1;ci 7 255", __th_13);
    let __th_15 = cons(vec![sym("bcond"), "ne", concat(pfx, "_n0")], __th_14);
    let __th_16 = xa_sba_s("str-b 31 22 0;ai 22 22 1", __th_15);
    let __th_17 = cons(vec![sym("lbl"), concat(pfx, "_n0")], __th_16);
    let __th_18 = xa_sba_s("ub 0 0 8 63;si 6 6 1", __th_17);
    let __th_19 = cons(vec![sym("cbnz"), 6, llp], __th_18);
    let __th_20 = cons(vec![sym("lbl"), lff], __th_19);
    let __th_21 = xa_sba_s("mr 25 2", __th_20);
    let __th_22 = cons(vec![sym("cbz"), 2, concat(pfx, "_zr")], __th_21);
    let __th_23 = xa_sba_s("mz 6 64 0;sr 6 6 2;lv 24 15 6;lsrv 24 24 6", __th_22);
    let __th_24 = cons(vec![sym("b"), lnf], __th_23);
    let __th_25 = cons(vec![sym("lbl"), concat(pfx, "_zr")], __th_24);
    let __th_26 = xa_sba_s("mz 24 0 0", __th_25);
    cons(vec![sym("lbl"), lnf], __th_26)
}

/// Emit AArch64 NEON 16x16 RGB24 -> Y420 into [sp+640..1023] (Y 256B + Cb 64B + Cr 64B) using ld3.16b!
/// Emit direct DC+AC Huffman encoding from zigzag s16[64] at [sp+512..639] + 64-bit nz_mask in x27.
// local
fn xa_r5a_jenc_huff(acc: Val) -> Val {
    let a0 = {
        let __th_1 = acc;
        xa_sba_s("mz 0 0 0;ub 11 27 0 0;cz 11 .Lq1q;ldr-h 0 31 512;sb 0 0 0 15;l .Lq1q;lx 7 31 1064;ai 11 31 1072;al 11 11 7 3;lx 2 11 0;sx 0 11 0;sr 0 0 2;ai 6 0 1023;ci 6 2046;bc hi .Lq1r;add-i12 11 21 1;ai 11 11 2052;ldr-rw 2 11 6 1;ub 1 2 16 31;ub 2 2 0 15;b .Lq1s;l .Lq1r;ai 6 0 2047;ci 6 4094;bc hi .Lqn;mz 1 11 0;sb 6 0 63 63;ar 2 0 6;ub 2 2 0 10;l .Lq1s;mz 11 0 0;cz 7 .Lq1t;mz 11 16 0;l .Lq1t;ar 11 11 1;ai 6 21 1792;al 6 6 11 3;lw 0 6 0;lw 1 6 4;or 0 0 2;mr 15 0", __th_1)
    };
    let a1 = xa_r5a_jenc_put64(".Lq5x", a0);
    let a2 = {
        let __th_1 = a1;
        xa_sba_s("lx 7 31 1064;add-i12 10 21 3;ai 10 10 2048;cz 7 .Lq1u;ai 10 10 2048;l .Lq1u;add-i12 12 21 2;ai 12 12 2048;ub 27 27 1 63;mz 13 0 0;cz 27 .Lq1v;l .Lq1w;ru 3670016872;ru 3670020360;si 11 27 1;and-r 27 27 11;sr 9 8 13;ai 13 8 1;ai 11 31 514;al 11 11 8 1;ldr-h 14 11 0;sb 14 14 0 15;l .Lq1x;ci 9 16;bc lo .Lq1y;si 9 9 16;lw 0 10 1920;lw 1 10 1924;mr 15 0", __th_1)
    };
    let a3 = xa_r5a_jenc_put64(".Lq5y", a2);
    let a4 = {
        let __th_1 = a3;
        xa_sba_s("b .Lq1x;l .Lq1y;ai 6 14 1023;ci 6 2046;bc hi .Lqn;al 11 12 14 2;lw 2 11 0;ub 1 2 16 31;ub 2 2 0 15;orr-r-lsl 11 1 9 4;al 11 10 11 3;lw 0 11 0;lw 1 11 4;or 0 0 2;mr 15 0", __th_1)
    };
    let a5 = xa_r5a_jenc_put64(".Lq5z", a4);
    let a6 = {
        let __th_1 = a5;
        xa_sba_s("nz 27 .Lq1w;l .Lq1v;ci 13 63;bc ge .Lqq;lw 0 10 0;lw 1 10 4;mr 15 0", __th_1)
    };
    xa_r5a_jenc_put64(".Lq5A", a6)
}

/// Emit the AArch64 JPEG encoder epilogue: MCU loop advance, fast-mode bit-buffer drain, state storeback, and restore.
// local
fn xa_r5a_jenc_row_epilogue(acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = xa_sba_s("l .Lqq;lx 5 31 1024;cz 5 .LqW;ci 5 4;bc eq .LqW;mz 0 3 0;ci 5 12;bc eq .LqX;ci 5 13;bc eq .LqX;mz 0 6 0;l .LqX;lx 7 31 1056;ai 7 7 1;sx 7 31 1056;cr 7 0;bc lo .Lq1z;l .LqW;ai 26 26 1;b .Lq1A;l .Lqn;mz 0 2 0;sw 0 19 24;l .LqY;lx 0 31 1048;nz 0 .Lq1B;l .LqZ;ci 25 8;bc lo .Lq1C;si 25 25 8;lsrv 0 24 25;ub 0 0 0 7;str-b 0 22 0;ai 22 22 1;ci 0 255;bc ne .LqZ;str-b 31 22 0;ai 22 22 1;b .LqZ;l .Lq1C;mz 0 1 0;lv 0 0 25;si 0 0 1;and-r 24 24 0;l .Lq1B;sr 22 22 19;sw 22 19 0;stur-x 24 19 12;sw 25 19 20;lx 0 31 1072;ai 0 0 2048;sw 0 19 28;lx 0 31 1080;ai 0 0 2048;sw 0 19 32;lx 0 31 1088;ai 0 0 2048;sw 0 19 36;sw 26 19 56;lx 19 31 1120;lx 20 31 1128;lx 21 31 1136;lx 22 31 1144;lx 23 31 1152;lx 24 31 1160;lx 25 31 1168;lx 26 31 1176;lx 27 31 1184", __th_1);
    let __th_3 = xa_r5a_ldst_d8(sym("ldr-d"), 1200, 0, __th_2);
    xa_sba_s("ai 31 31 1280;mz 0 1 0;b .Lq00", __th_3)
}

/// NEON Up (16B/iter), bpp=1 tight loops, bpp in {2,3,4} Sub/Avg/FirstAvg/Paeth, plus flt 7/8/10/12/13/15 ARM64 kernels!
// local
fn xa_r5a_png_unfilter_ir(lbl: Val) -> Val {
    reverse(
        {
            let __th_1 = vec![vec![sym("lbl"), lbl]];
            let __th_2 = xa_sba_s("ub 15 0 12 63;ub 5 0 4 7;ub 0 0 0 3;ci 0 2;bc eq .Lq1D;ci 5 1;bc eq .Lq0m;ci 4 4;bc lo .Lqc;ci 5 2;bc eq .Lq01;ci 5 3;bc eq .Lq01;ci 5 4;bc ne .Lqc;l .Lq01;ci 0 4;bc eq .Lq1E;ci 0 1;bc eq .Lq02;ci 0 6;bc eq .Lq02;ci 0 3;bc eq .Lq1F;ci 0 5;bc eq .Lq1G;b .Lqc;l .Lq1D;ci 4 16;bc lo .Lqc;ub 6 4 4 63;ub 6 6 60 59;mr 0 6;l .Lq1H;q7 0 2;q7 1 3;v-add b16 0 0 1;qa 0 1;si 6 6 16;nz 6 .Lq1H;b .Lq4;l .Lq02;v-movi0 0;mz 6 0 0;l .Lq1I;q0 1 2;v-add b16 0 0 1;v-umov-s 12 0 0", __th_1);
            let __th_3 = xa_r5a_png_st_px(".Lq5B", ".Lq5C", ".Lq1I", __th_2);
            let __th_4 = xa_sba_s("mr 0 6;b .Lq4;l .Lq1F;v-movi0 0;mz 6 0 0;l .Lq1J;q0 1 2;q0 2 3;p2 0 0 2;v-add b16 0 0 1;v-umov-s 12 0 0", __th_3);
            let __th_5 = xa_r5a_png_st_px(".Lq5D", ".Lq5E", ".Lq1J", __th_4);
            let __th_6 = xa_sba_s("mr 0 6;b .Lq4;l .Lq1G;v-movi0 0;v-movi0 2;mz 6 0 0;l .Lq1K;q0 1 2;p2 0 0 2;v-add b16 0 0 1;v-umov-s 12 0 0", __th_5);
            let __th_7 = xa_r5a_png_st_px(".Lq5F", ".Lq5G", ".Lq1K", __th_6);
            let __th_8 = xa_sba_s("mr 0 6;b .Lq4;l .Lq1E;v-movi0 0;v-movi0 1;mz 6 0 0;l .Lq1L;q0 2 2;q0 3 3;q1 16 2;q1 17 3;v-sub h8 4 17 1;v-sub h8 5 0 1;v-add h8 6 4 5;r2 1314961408 4 4;r2 1314961408 5 5;r2 1314961408 6 6;v-smin h8 7 4 5;v-smin h8 7 7 6;v-cmeq h8 18 4 7;v-cmeq h8 19 5 7;v-bsl b16 19 17 1;v-bsl b16 18 0 19;v-add h8 18 16 18;r2 237053952 20 18;q1 0 20;v-mov 1 17;v-umov-s 12 20 0", __th_7);
            let __th_9 = xa_r5a_png_st_px(".Lq5H", ".Lq5I", ".Lq1L", __th_8);
            let __th_10 = xa_sba_s("mr 0 6;b .Lq4", __th_9);
            let __th_11 = xa_r5a_png_bpp1_onto(__th_10);
            xa_sba_s("l .Lqc;mz 0 0 0;l .Lq4;sx 31 28 224;ret", __th_11)
        }
    )
}

/// Split per-codec AArch64 NEON R5 leaves so single-codec mobile `.so`/`.dylib` builds only link their own NEON kernels.
// local
fn xa_r5a_media_ext_ir(lbl: Val) -> Val {
    reverse(
        {
            let __th_1 = vec![vec![sym("lbl"), lbl]];
            let __th_2 = xa_sba_s("ub 15 0 12 63;ub 5 0 4 7;ub 0 0 0 3;ci 0 12;bc eq .Lq0H;ci 0 7;bc eq .Lq0y;ci 0 8;bc eq .Lq0E;b .Lq1M", __th_1);
            let __th_3 = xa_r5a_png_ext_onto(__th_2);
            xa_sba_s("l .Lq1M;mz 0 0 0;l .Lqk;sx 31 28 224;ret", __th_3)
        }
    )
}

// local
fn xa_r5a_inflate_ir(lbl: Val) -> Val {
    reverse(
        {
            let __th_1 = vec![vec![sym("lbl"), lbl]];
            let __th_2 = xa_sba_s("ub 15 0 12 63;ub 5 0 4 7;ub 0 0 0 3", __th_1);
            let __th_3 = xa_r5a_inflate_onto(__th_2);
            xa_sba_s("l .Lq10;sx 31 28 224;ret", __th_3)
        }
    )
}

/// Emit NEON VP8L remaining serial modes 5, 6, 10 (uhadd) and 12, 13 (uxtl + sqxtun exact clamp).
// local
fn xa_r5a_vp8l_ext_onto(acc: Val) -> Val {
    let __th_1 = acc;
    xa_sba_s("l .Lq1N;mr 0 3;si 8 1 4;q0 0 8;l .Lq1O;ai 8 2 8;q0 1 8;ai 8 2 4;q0 2 8;q0 3 1;p2 0 0 1;p2 0 0 2;v-add b16 0 0 3;qd 0 1;ai 1 1 4;ai 2 2 4;si 3 3 1;nz 3 .Lq1O;b .Lq3;l .Lq1P;mr 0 3;si 8 1 4;q0 0 8;l .Lq1Q;q0 1 2;q0 3 1;p2 0 0 1;v-add b16 0 0 3;qd 0 1;ai 1 1 4;ai 2 2 4;si 3 3 1;nz 3 .Lq1Q;b .Lq3;l .Lq1R;mr 0 3;si 8 1 4;q0 0 8;l .Lq1S;q0 1 2;ai 8 2 4;q0 2 8;ai 8 2 8;q0 4 8;q0 3 1;p2 0 0 1;p2 2 2 4;p2 0 0 2;v-add b16 0 0 3;qd 0 1;ai 1 1 4;ai 2 2 4;si 3 3 1;nz 3 .Lq1S;b .Lq3;l .Lq1T;mr 0 3;si 8 1 4;q0 0 8;l .Lq1U;q0 1 2;ai 8 2 4;q0 2 8;q0 3 1;q1 0 0;q1 1 1;q1 2 2;v-add h8 0 0 2;v-sub h8 0 0 1;q2 0 0;v-add b16 0 0 3;qd 0 1;ai 1 1 4;ai 2 2 4;si 3 3 1;nz 3 .Lq1U;b .Lq3;l .Lq1V;mr 0 3;si 8 1 4;q0 0 8;l .Lq1W;q0 1 2;ai 8 2 4;q0 2 8;q0 3 1;p2 0 0 2;q1 0 0;q1 1 1;v-sub h8 4 0 1;v-ushr h8 5 4 15;v-add h8 4 4 5;v-sshr h8 4 4 1;v-add h8 0 0 4;q2 0 0;v-add b16 0 0 3;qd 0 1;ai 1 1 4;ai 2 2 4;si 3 3 1;nz 3 .Lq1W;b .Lq3", __th_1)
}

/// Emit `rt_r5_vp8l_xform_hw(x0=opm, x1=dp, x2=pp, x3=px) -> x0=done`.
/// NEON op 0 (SubtractGreen), parallel ops 2/3/4/8/9 (4px/iter), and ALL serial ops 1,5,6,7,10,11,12,13.
// local
fn xa_r5a_vp8l_xform_ir(lbl: Val) -> Val {
    let a0 = {
        let __th_1 = vec![vec![sym("lbl"), lbl]];
        xa_sba_s("si 31 31 16", __th_1)
    };
    reverse(
        {
            let __th_1 = a0;
            let __th_2 = xa_sba_s("ub 0 0 0 7;ci 0 0;bc eq .Lq1X;ci 0 14;bc eq .Lq1Y;ci 0 11;bc eq .Lq1Z;ci 0 1;bc eq .Lq20;ci 0 7;bc eq .Lq21;ci 0 5;bc eq .Lq1N;ci 0 6;bc eq .Lq1P;ci 0 10;bc eq .Lq1R;ci 0 12;bc eq .Lq1T;ci 0 13;bc eq .Lq1V;ci 0 2;bc eq .Lq22;ci 0 3;bc eq .Lq23;ci 0 4;bc eq .Lqr;ci 0 8;bc eq .Lq03;ci 0 9;bc eq .Lq24;b .Lqi;l .Lq22;ai 2 2 4;b .Lqr;l .Lq23;ai 2 2 8;b .Lqr;l .Lq24;ai 2 2 4;b .Lq03;l .Lq1X;ci 3 4;bc lo .Lqi;mz 5 65281 0;movk 5 65281 1;movk 5 65285 2;movk 5 65285 3;mz 6 65289 0;movk 6 65289 1;movk 6 65293 2;movk 6 65293 3;sx 5 31 0;sx 6 31 8;lq 2 31 0;ub 7 3 2 63;ub 7 7 62 61;mr 0 7;l .Lq25;lq 0 1 0;r3 1308622848 1 0 2;v-add b16 0 0 1;qa 0 1;si 7 7 4;nz 7 .Lq25;b .Lq3;l .Lq1Y;ci 3 4;bc lo .Lqi;lb 5 2 0;sb 5 5 0 7;ub 5 5 0 15;q9 3 5;lb 5 2 1;sb 5 5 0 7;ub 5 5 0 15;q9 4 5;lb 5 2 2;sb 5 5 0 7;ub 5 5 0 15;q9 5 5;mz 5 255 1;q9 6 5;mz 5 255 0;q9 7 5;ub 7 3 2 63;ub 7 7 62 61;mr 0 7;l .Lq26;lq 0 1 0;r2 1326973952 1 0;p1 2 1 3;r2 1327170560 2 2;r2 1328567296 2 2;r3 1310727168 2 2 6;v-add b16 0 0 2;p1 1 1 4;r2 1327170560 1 1;r2 1326994432 2 0;r2 1326973952 2 2;r2 1865417728 2 2;p1 2 2 5;r2 1327170560 2 2;r3 1314948096 1 1 2;r3 1310727168 1 1 7;v-add b16 0 0 1;qa 0 1;si 7 7 4;nz 7 .Lq26;b .Lq3;l .Lqr;ci 3 4;bc lo .Lqi;ub 7 3 2 63;ub 7 7 62 61;mr 0 7;l .Lq27;lq 0 1 0;q7 1 2;v-add b16 0 0 1;qa 0 1;si 7 7 4;nz 7 .Lq27;b .Lq3;l .Lq03;ci 3 4;bc lo .Lqi;ub 7 3 2 63;ub 7 7 62 61;mr 0 7;l .Lq28;lq 0 1 0;lq 1 2 0;ldur-q 2 2 4;p2 1 1 2;v-add b16 0 0 1;qa 0 1;ai 2 2 16;si 7 7 4;nz 7 .Lq28;b .Lq3;l .Lq1Z;mr 0 3;si 8 1 4;q0 0 8;l .Lq29;q0 1 2;ai 8 2 4;q0 2 8;q0 3 1;p3 4 2 1;r2 774912000 4 4;v-umov-s 9 4 0;p3 5 0 1;r2 774912000 5 5;v-umov-s 10 5 0;cr 9 10;bc lo .Lq2a;v-mov 0 2;l .Lq2a;v-add b16 0 0 3;qd 0 1;ai 1 1 4;ai 2 2 4;si 3 3 1;nz 3 .Lq29;b .Lq3;l .Lq20;mr 0 3;si 8 1 4;q0 0 8;l .Lq2b;q0 1 1;v-add b16 0 0 1;qd 0 1;ai 1 1 4;si 3 3 1;nz 3 .Lq2b;b .Lq3;l .Lq21;mr 0 3;si 8 1 4;q0 0 8;l .Lq2c;ai 8 2 4;q0 1 8;q0 2 1;p2 0 0 1;v-add b16 0 0 2;qd 0 1;ai 1 1 4;ai 2 2 4;si 3 3 1;nz 3 .Lq2c;b .Lq3", __th_1);
            let __th_3 = xa_r5a_vp8l_ext_onto(__th_2);
            xa_sba_s("l .Lqi;mz 0 0 0;l .Lq3;ai 31 31 16;sx 31 28 224;ret", __th_3)
        }
    )
}

/// Emit `rt_r5_idct8x8_hw(x0=dp, x1=stride4, x2=cp, x3=mode) -> x0=1` (or `x0=0` if any |c| > 1023).
/// Uses 4-col NEON v-mul/v-mla in s4 (zero 16-bit pre-adds!) with exact Loeffler dot-product matrix.
// local
fn xa_r5a_idct8x8_ir(lbl: Val) -> Val {
    let a0 = {
        let __th_1 = vec![vec![sym("lbl"), lbl]];
        xa_sba_s("si 31 31 512;ai 4 31 256;mr 5 2;mz 6 64 0;mz 8 0 0;l .Lq2d;lx 7 5 0;ai 9 7 1024;or 8 8 9;sw 7 4 0;ai 5 5 8;ai 4 4 4;si 6 6 1;nz 6 .Lq2d;ub 8 8 11 63;nz 8 .Lq2e", __th_1)
    };
    let a1 = xa_r5a_idct_pass_onto(a0, ".Lq5J", 256, 0, 1024, 11);
    let a2 = {
        let __th_1 = a1;
        xa_sba_s("mz 6 0 0;l .Lq2f;ub 7 6 3 5;ub 8 6 0 2;ub 9 6 62 61;ai 10 31 0;ar 10 10 9;lw 11 10 0;ub 12 8 61 60;ar 12 12 7;ub 12 12 62 61;ai 10 31 256;ar 10 10 12;sw 11 10 0;ai 6 6 1;ci 6 64;bc lo .Lq2f", __th_1)
    };
    let a3 = xa_r5a_idct_pass_onto(a2, ".Lq5K", 256, 0, 131072, 18);
    reverse(
        {
            let __th_1 = a3;
            xa_sba_s("ub 1 1 62 61;mz 6 0 0;l .Lq2g;mz 7 0 0;l .Lq2h;ub 8 7 61 60;ar 8 8 6;ub 8 8 62 61;ai 9 31 0;ar 9 9 8;lw 10 9 0;sb 10 10 0 31;ai 10 10 128;ci 10 0;bc ge .Lq2i;mz 10 0 0;l .Lq2i;ci 10 255;bc le .Lq2j;mz 10 255 0;l .Lq2j;ar 11 0 7;str-b 10 11 0;ai 7 7 1;ci 7 8;bc lo .Lq2h;ar 0 0 1;ai 6 6 1;ci 6 8;bc lo .Lq2g;mz 0 1 0;b .Lq2k;l .Lq2e;mz 0 0 0;l .Lq2k;ai 31 31 512;sx 31 28 224;ret", __th_1)
        }
    )
}

/// Helper: load signed 16-bit immediate c into GPR x14 and broadcast to NEON v28.4s.
// local
fn xa_r5a_dup_s4(vreg: Val, c: Val, acc: Val) -> Val {
    let a0 = if (c >= 0) {
        cons(vec![sym("movz"), 14, c, 0], acc)
    } else {
        cons(vec![sym("movn"), 14, ((0 - c) - 1), 0], acc)
    };
    cons(xa_r4a_r2(1308888064, vreg, 14), a0)
}

/// Helper: compute 4-term s4 dot product dst = c0*r0 + c1*r1 + c2*r2 + c3*r3 (uses v28, x14).
// local
fn xa_r5a_s4_dot4(acc: Val, dst: Val, r0: Val, c0: Val, r1: Val, c1: Val, r2: Val, c2: Val, r3: Val, c3: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = xa_r5a_dup_s4(28, c0, __th_1);
    let __th_3 = cons(vec![sym("v-mul"), sym("s4"), dst, r0, 28], __th_2);
    let __th_4 = xa_r5a_dup_s4(28, c1, __th_3);
    let __th_5 = cons(vec![sym("v-mla"), sym("s4"), dst, r1, 28], __th_4);
    let __th_6 = xa_r5a_dup_s4(28, c2, __th_5);
    let __th_7 = cons(vec![sym("v-mla"), sym("s4"), dst, r2, 28], __th_6);
    let __th_8 = xa_r5a_dup_s4(28, c3, __th_7);
    cons(vec![sym("v-mla"), sym("s4"), dst, r3, 28], __th_8)
}

/// Emit one NEON 8-col (2 x 4-col) exact s4 IDCT pass from [sp+in-off] to [sp+out-off] with (bias, shift).
/// Uses ARMv8 sshr.4s (0x4F200400 | (32-shift)<<16) for exact arithmetic right shift!
// local
fn xa_r5a_idct_pass_onto(acc: Val, pfx: Val, in_off: Val, out_off: Val, bias: Val, shift: Val) -> Val {
    let sshr_base = (1327498240 | al_wrap((al_wrap((32 - shift)) << 16)));
    let lhead = concat(pfx, "_h");
    let a0 = {
        let __th_1 = acc;
        let __th_2 = xa_sba_s("mz 6 0 0", __th_1);
        let __th_3 = cons(vec![sym("lbl"), lhead], __th_2);
        let __th_4 = cons(vec![sym("add-i"), 7, 31, in_off], __th_3);
        let __th_5 = xa_sba_s("ar 7 7 6;lq 0 7 0;lq 1 7 32;lq 2 7 64;lq 3 7 96;lq 4 7 128;lq 5 7 160;lq 6 7 192;lq 7 7 224;a 16 0 4;s 17 0 4", __th_4);
        let __th_6 = xa_r5a_dup_s4(28, 8192, __th_5);
        let __th_7 = xa_sba_s("m 16 16 28;m 17 17 28", __th_6);
        let __th_8 = xa_r5a_dup_s4(28, 4433, __th_7);
        let __th_9 = xa_sba_s("m 18 2 28;m 19 6 28", __th_8);
        let __th_10 = xa_r5a_dup_s4(28, -10704, __th_9);
        let __th_11 = xa_sba_s("v-mla s4 18 6 28", __th_10);
        let __th_12 = xa_r5a_dup_s4(28, 10703, __th_11);
        xa_sba_s("v-mla s4 19 2 28;a 20 16 19;s 21 16 19;a 22 17 18;s 23 17 18", __th_12)
    };
    let a1 = xa_r5a_s4_dot4(a0, 24, 7, -11363, 5, 9633, 3, -6436, 1, 2260);
    let a2 = xa_r5a_s4_dot4(a1, 25, 7, 9633, 5, 2261, 3, -11362, 1, 6437);
    let a3 = xa_r5a_s4_dot4(a2, 26, 7, -6436, 5, -11362, 3, -2259, 1, 9633);
    let a4 = xa_r5a_s4_dot4(a3, 27, 7, 2260, 5, 6437, 3, 9633, 1, 11363);
    let a5 = {
        let b0 = if (bias <= 65535) {
            cons(vec![sym("movz"), 14, bias, 0], a4)
        } else {
            cons(vec![sym("movz"), 14, (bias >> 16), 1], a4)
        };
        let __th_1 = b0;
        xa_sba_s("q9 28 14;a 20 20 28;a 21 21 28;a 22 22 28;a 23 23 28", __th_1)
    };
    let __th_1 = a5;
    let __th_2 = cons(vec![sym("add-i"), 7, 31, out_off], __th_1);
    let __th_3 = xa_sba_s("ar 7 7 6;a 0 20 27", __th_2);
    let __th_4 = cons(xa_r4a_r2(sshr_base, 0, 0), __th_3);
    let __th_5 = xa_sba_s("sq 0 7 0;s 0 20 27", __th_4);
    let __th_6 = cons(xa_r4a_r2(sshr_base, 0, 0), __th_5);
    let __th_7 = xa_sba_s("sq 0 7 224;a 0 22 26", __th_6);
    let __th_8 = cons(xa_r4a_r2(sshr_base, 0, 0), __th_7);
    let __th_9 = xa_sba_s("sq 0 7 32;s 0 22 26", __th_8);
    let __th_10 = cons(xa_r4a_r2(sshr_base, 0, 0), __th_9);
    let __th_11 = xa_sba_s("sq 0 7 192;a 0 23 25", __th_10);
    let __th_12 = cons(xa_r4a_r2(sshr_base, 0, 0), __th_11);
    let __th_13 = xa_sba_s("sq 0 7 64;s 0 23 25", __th_12);
    let __th_14 = cons(xa_r4a_r2(sshr_base, 0, 0), __th_13);
    let __th_15 = xa_sba_s("sq 0 7 160;a 0 21 24", __th_14);
    let __th_16 = cons(xa_r4a_r2(sshr_base, 0, 0), __th_15);
    let __th_17 = xa_sba_s("sq 0 7 96;s 0 21 24", __th_16);
    let __th_18 = cons(xa_r4a_r2(sshr_base, 0, 0), __th_17);
    let __th_19 = xa_sba_s("sq 0 7 128;ai 6 6 16;ci 6 32", __th_18);
    cons(vec![sym("bcond"), "lo", lhead], __th_19)
}

/// Emit one NEON 8-col hoisted-s4 FDCT pass using pre-hoisted constants v8..v15, v29..v31 (zero per-block dup-s4!).
// local
fn xa_r5a_fdct_hoisted_onto(acc: Val, pfx: Val, in_off: Val, out_off: Val, p2: Val) -> Val {
    let bias = (if al_truthy(&(p2)) { 16384 } else { 1024 });
    let sh = (if al_truthy(&(p2)) { 15 } else { 11 });
    let sshr_ac = (1327498240 | al_wrap((al_wrap((32 - sh)) << 16)));
    let sshr_2 = (1327498240 | al_wrap((30 << 16)));
    let shl_2 = (1327518720 | al_wrap((2 << 16)));
    let lhead = concat(pfx, "_h");
    let a0 = {
        let __th_1 = acc;
        let __th_2 = xa_r5a_dup_s4(28, bias, __th_1);
        let __th_3 = xa_sba_s("mz 6 0 0", __th_2);
        let __th_4 = cons(vec![sym("lbl"), lhead], __th_3);
        let __th_5 = cons(vec![sym("add-i"), 7, 31, in_off], __th_4);
        let __th_6 = xa_sba_s("ar 7 7 6;lq 0 7 0;lq 1 7 32;lq 2 7 64;lq 3 7 96;lq 4 7 128;lq 5 7 160;lq 6 7 192;lq 7 7 224;a 16 0 7;s 20 0 7;a 17 1 6;s 21 1 6;a 18 2 5;s 22 2 5;a 19 3 4;s 23 3 4;a 0 16 19;s 1 16 19;a 2 17 18;s 3 17 18", __th_5);
        let __th_7 = cons(vec![sym("add-i"), 7, 31, out_off], __th_6);
        xa_sba_s("ar 7 7 6;a 4 0 2;s 5 0 2", __th_7)
    };
    let a1 = if al_truthy(&(p2)) {
        {
            let __th_1 = a0;
            let __th_2 = xa_r5a_dup_s4(27, 2, __th_1);
            let __th_3 = xa_sba_s("a 4 4 27;a 5 5 27", __th_2);
            let __th_4 = cons(xa_r4a_r2(sshr_2, 4, 4), __th_3);
            cons(xa_r4a_r2(sshr_2, 5, 5), __th_4)
        }
    } else {
        {
            let __th_1 = a0;
            let __th_2 = cons(xa_r4a_r2(shl_2, 4, 4), __th_1);
            cons(xa_r4a_r2(shl_2, 5, 5), __th_2)
        }
    };
    let __th_1 = a1;
    let __th_2 = xa_sba_s("sq 4 7 0;sq 5 7 128;m 4 3 8;v-mla s4 4 1 10;a 4 4 28;m 5 1 8;v-mla s4 5 3 9;a 5 5 28", __th_1);
    let __th_3 = cons(xa_r4a_r2(sshr_ac, 4, 4), __th_2);
    let __th_4 = cons(xa_r4a_r2(sshr_ac, 5, 5), __th_3);
    let __th_5 = xa_sba_s("sq 4 7 64;sq 5 7 192;m 24 23 11;v-mla s4 24 22 12;v-mla s4 24 21 13;v-mla s4 24 20 14;a 24 24 28;m 25 23 12;v-mla s4 25 22 15;v-mla s4 25 21 29;v-mla s4 25 20 30;a 25 25 28;m 26 23 13;v-mla s4 26 22 29;v-mla s4 26 21 31;v-mla s4 26 20 12;a 26 26 28;m 27 23 14;v-mla s4 27 22 30;v-mla s4 27 21 12;r3 1856017408 27 20 11;a 27 27 28", __th_4);
    let __th_6 = cons(xa_r4a_r2(sshr_ac, 24, 24), __th_5);
    let __th_7 = xa_sba_s("sq 24 7 224", __th_6);
    let __th_8 = cons(xa_r4a_r2(sshr_ac, 25, 25), __th_7);
    let __th_9 = xa_sba_s("sq 25 7 160", __th_8);
    let __th_10 = cons(xa_r4a_r2(sshr_ac, 26, 26), __th_9);
    let __th_11 = xa_sba_s("sq 26 7 96", __th_10);
    let __th_12 = cons(xa_r4a_r2(sshr_ac, 27, 27), __th_11);
    let __th_13 = xa_sba_s("sq 27 7 32;ai 6 6 16;ci 6 32", __th_12);
    cons(vec![sym("bcond"), "lo", lhead], __th_13)
}

/// Emit `rt_r5_fdct8x8_hw(x0=wsp, x1=coff, x2=sp, x3=stride, x4=qp, x5=rtab) -> x0=1` (hoisted s4 FDCT, zero divides).
// local
fn xa_r5a_fdct8x8_ir(lbl: Val) -> Val {
    let a0 = {
        let __th_1 = vec![vec![sym("lbl"), lbl]];
        let __th_2 = xa_sba_s("si 31 31 576", __th_1);
        let __th_3 = xa_r5a_ldst_d8(sym("str-d"), 512, 0, __th_2);
        let __th_4 = xa_r5a_idct8_load_k(__th_3);
        xa_sba_s("mz 6 0 0;l .Lq2l;mz 7 0 0;l .Lq2m;ar 8 2 7;lb 9 8 0;si 9 9 128;ub 10 7 61 60;ar 10 10 6;ub 10 10 62 61;ai 11 31 256;ar 11 11 10;sw 9 11 0;ai 7 7 1;ci 7 8;bc lo .Lq2m;ar 2 2 3;ai 6 6 1;ci 6 8;bc lo .Lq2l", __th_4)
    };
    let a1 = xa_r5a_fdct_hoisted_onto(a0, ".Lq5L", 256, 0, None);
    let a2 = {
        let __th_1 = a1;
        xa_sba_s("mz 6 0 0;l .Lq2n;ub 7 6 3 5;ub 8 6 0 2;ub 9 6 62 61;ai 10 31 0;ar 10 10 9;lw 11 10 0;ub 12 8 61 60;ar 12 12 7;ub 12 12 62 61;ai 10 31 256;ar 10 10 12;sw 11 10 0;ai 6 6 1;ci 6 64;bc lo .Lq2n", __th_1)
    };
    let a3 = xa_r5a_fdct_hoisted_onto(a2, ".Lq5M", 256, 0, true);
    reverse(
        {
            let __th_1 = a3;
            let __th_2 = xa_sba_s("ub 1 1 61 60;ar 1 0 1;mz 6 0 0;mz 15 0 0;l .Lq2o;ub 7 6 62 61;ai 8 31 0;ar 8 8 7;lw 9 8 0;sb 9 9 0 31;ub 7 6 61 60;ar 8 4 7;lx 10 8 0;mz 11 0 0;ci 9 0;bc ge .Lq2p;sr 9 31 9;mz 11 1 0;l .Lq2p;ub 12 10 62 61;ar 9 9 12;ub 9 9 3 63;ar 12 5 12;lw 12 12 0;mul 9 9 12;ub 9 9 24 63;cz 11 .Lq2q;sr 9 31 9;l .Lq2q;ub 12 6 3 5;ub 13 6 0 2;ar 14 12 13;ci 14 7;bc gt .Lq2r;ai 7 14 1;mul 7 14 7;ub 7 7 1 63;ub 10 14 0 0;nz 10 .Lq2s;ar 7 7 13;b .Lqs;l .Lq2s;ar 7 7 12;b .Lqs;l .Lq2r;mz 7 14 0;sr 7 7 14;ai 8 7 1;ai 10 7 2;mul 8 8 10;ub 8 8 1 63;mz 7 64 0;sr 7 7 8;si 10 14 7;ub 8 14 0 0;nz 8 .Lq2t;sr 13 13 10;ar 7 7 13;b .Lqs;l .Lq2t;sr 12 12 10;ar 7 7 12;l .Lqs;ub 8 7 61 60;ar 8 1 8;sx 9 8 0;cz 9 .Lq04;cr 7 15;bc le .Lq04;mr 15 7;l .Lq04;ai 6 6 1;ci 6 64;bc lo .Lq2o;sx 15 0 0", __th_1);
            let __th_3 = xa_r5a_ldst_d8(sym("ldr-d"), 512, 0, __th_2);
            xa_sba_s("ai 31 31 576;mz 0 1 0;sx 31 28 224;ret", __th_3)
        }
    )
}

/// Helper: apply signed saturating delta d (v20) to u8 vector reg r (via XOR 0x80 with v29): add when add-p, else sub.
// local
fn xa_r5a_lpf_apply(r: Val, d: Val, add_p: Val, acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = cons(vec![sym("v-eor"), sym("b16"), r, r, 29], __th_1);
    let __th_3 = cons(xa_r4a_r3((if al_truthy(&(add_p)) { 1310723072 } else { 1310731264 }), r, r, d), __th_2);
    cons(vec![sym("v-eor"), sym("b16"), r, r, 29], __th_3)
}

/// Helper: compute MB filter delta v20 = sqxtn/2(sshr.8h(a_nh_lo/hi (v18/v19) * fac + 63 (v21), 7)).
// local
fn xa_r5a_lpf_mb_delta(fac: Val, acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = cons(vec![sym("movz"), 14, fac, 0], __th_1);
    xa_sba_s("q3 28 14;p1 20 18 28;p1 28 19 28;v-add h8 20 20 21;v-add h8 28 28 21;r2 1327039488 20 20;r2 1327039488 28 28;r2 237062144 20 20;r2 1310803968 20 28", __th_2)
}

/// Helper: transpose 8x8 u8 in v0..v7 in-place (uses v16..v23; leaves rows 0..7 in v0..v7 low 64 bits).
// local
fn xa_r5a_lpf_tr8x8(acc: Val) -> Val {
    let __th_1 = acc;
    xa_sba_s("r3 1308633088 16 0 1;r3 1308649472 17 0 1;r3 1308633088 18 2 3;r3 1308649472 19 2 3;r3 1308633088 20 4 5;r3 1308649472 21 4 5;r3 1308633088 22 6 7;r3 1308649472 23 6 7;r3 1312827392 0 16 18;r3 1312843776 2 16 18;r3 1312827392 1 17 19;r3 1312843776 3 17 19;r3 1312827392 4 20 22;r3 1312843776 6 20 22;r3 1312827392 5 21 23;r3 1312843776 7 21 23;p4 16 0 4;p5 20 0 4;p4 17 1 5;p5 21 1 5;p4 18 2 6;p5 22 2 6;p4 19 3 7;p5 23 3 7;v-mov 0 16;v-mov 1 17;v-mov 2 18;v-mov 3 19;v-mov 4 20;v-mov 5 21;v-mov 6 22;v-mov 7 23", __th_1)
}

/// Helper: zero upper 8 bytes of v25 (fmask) unconditionally when eight-only, else when x4 != 16.
// local
fn xa_r5a_lpf_mask8(eight_only: Val, l8: Val, acc: Val) -> Val {
    if al_truthy(&(eight_only)) {
        cons(xa_r4a_r3(1321216000, 25, 25, 30), acc)
    } else {
        let __th_1 = acc;
        let __th_2 = xa_sba_s("ci 4 16", __th_1);
        let __th_3 = cons(vec![sym("bcond"), "eq", l8], __th_2);
        let __th_4 = xa_sba_s("r3 1321216000 25 25 30", __th_3);
        cons(vec![sym("lbl"), l8], __th_4)
    }
}

/// Core NEON RFC 6386 VP8 normal filter on 16 (or 8) parallel lanes in v0..v7 (p3..q3).
/// Inputs: x5=lim, x6=thresh2, x8=hev, x10=is_mb, x4=cnt. Sets x12=nonhev_any; jumps to lskip if fmask==0.
// local
fn xa_r5a_lpf_core(pfx: Val, lskip: Val, eight_only: Val, acc: Val) -> Val {
    let l8 = concat(pfx, "_8");
    let lin = concat(pfx, "_in");
    let ldone = concat(pfx, "_dn");
    let __th_1 = acc;
    let __th_2 = xa_sba_s("v-movi0 30;mz 14 128 0;q8 29 14;p3 16 2 3;p3 17 4 5;r3 1847616512 18 16 17;q8 28 8;r3 1847602176 24 18 28;v-cmeq b16 24 24 30;v-cmeq b16 28 30 30;e 24 24 28;p3 16 1 2;r3 1847616512 18 18 16;p3 16 5 6;r3 1847616512 18 18 16;p3 16 0 1;r3 1847616512 18 18 16;p3 16 6 7;r3 1847616512 18 18 16;q8 28 5;r3 1847602176 25 18 28;v-cmeq b16 25 25 30;p3 16 3 4;p3 17 2 5;ai 14 6 1;q3 28 14;q1 18 16;q1 19 17;r2 1326601216 18 18;v-add h8 18 18 19;r3 1314927616 20 28 18;q5 18 16;q5 19 17;r2 1326601216 18 18;v-add h8 18 18 19;r3 1314927616 21 28 18;r2 237062144 26 20;r2 1310803968 26 21;n 25 25 26", __th_1);
    let __th_3 = xa_r5a_lpf_mask8(eight_only, l8, __th_2);
    let __th_4 = xa_sba_s("r2 1848682496 28 25;v-umov-s 14 28 0", __th_3);
    let __th_5 = cons(vec![sym("cbz"), 14, lskip], __th_4);
    let __th_6 = xa_sba_s("r3 1314921472 26 25 24;r2 1848682496 28 26;v-umov-s 12 28 0;e 18 2 29;e 19 5 29;r3 1310731264 20 18 19;r2 252224512 18 20;r2 1325966336 19 20;mz 14 3 0;q3 28 14;q1 16 4;q1 20 3;v-sub h8 16 16 20;p1 16 16 28;q5 17 4;q5 20 3;v-sub h8 17 17 20;p1 17 17 28;v-add h8 18 18 16;v-add h8 19 19 17;r2 237062144 27 18;r2 1310803968 27 19;n 27 27 25;mz 14 4 0;q8 28 14;r3 1310723072 22 27 28;r2 1326253056 22 22;mz 14 3 0;q8 28 14;r3 1310723072 23 27 28;r2 1326253056 23 23", __th_5);
    let __th_7 = cons(vec![sym("cbz"), 10, lin], __th_6);
    let __th_8 = xa_sba_s("r3 1314921472 26 27 24;r2 252224512 18 26;r2 1325966336 19 26;mz 14 63 0;q3 21 14", __th_7);
    let __th_9 = xa_r5a_lpf_mb_delta(27, __th_8);
    let __th_10 = xa_sba_s("v-mov 28 24;v-bsl b16 28 23 20", __th_9);
    let __th_11 = xa_r5a_lpf_apply(3, 28, true, __th_10);
    let __th_12 = xa_sba_s("v-mov 28 24;v-bsl b16 28 22 20", __th_11);
    let __th_13 = xa_r5a_lpf_apply(4, 28, None, __th_12);
    let __th_14 = cons(vec![sym("cbz"), 12, ldone], __th_13);
    let __th_15 = xa_r5a_lpf_mb_delta(18, __th_14);
    let __th_16 = xa_r5a_lpf_apply(2, 20, true, __th_15);
    let __th_17 = xa_r5a_lpf_apply(5, 20, None, __th_16);
    let __th_18 = xa_r5a_lpf_mb_delta(9, __th_17);
    let __th_19 = xa_r5a_lpf_apply(1, 20, true, __th_18);
    let __th_20 = xa_r5a_lpf_apply(6, 20, None, __th_19);
    let __th_21 = cons(vec![sym("b"), ldone], __th_20);
    let __th_22 = cons(vec![sym("lbl"), lin], __th_21);
    let __th_23 = xa_sba_s("r2 237062144 27 16;r2 1310803968 27 17;n 27 27 26;mz 14 4 0;q8 28 14;r3 1310723072 20 27 28;r2 1326253056 20 20;mz 14 3 0;q8 28 14;r3 1310723072 21 27 28;r2 1326253056 21 21;v-mov 28 24;v-bsl b16 28 23 21", __th_22);
    let __th_24 = xa_r5a_lpf_apply(3, 28, true, __th_23);
    let __th_25 = xa_sba_s("v-mov 28 24;v-bsl b16 28 22 20", __th_24);
    let __th_26 = xa_r5a_lpf_apply(4, 28, None, __th_25);
    let __th_27 = cons(vec![sym("cbz"), 12, ldone], __th_26);
    let __th_28 = xa_sba_s("mz 14 1 0;q3 28 14;r2 252224512 18 20;r2 1325966336 19 20;v-add h8 18 18 28;v-add h8 19 19 28;r2 1327432704 18 18;r2 1327432704 19 19;r2 237062144 20 18;r2 1310803968 20 19", __th_27);
    let __th_29 = xa_r5a_lpf_apply(2, 20, true, __th_28);
    let __th_30 = xa_r5a_lpf_apply(5, 20, None, __th_29);
    cons(vec![sym("lbl"), ldone], __th_30)
}

/// Store 8 transposed V-chunk rows from v0..v7 into [x7 + r*x2]: kind 0=all-HEV (2B), 1=Inner (4B), 2=MB (6B).
// local
fn xa_r5a_lpf_vst_loop(r: Val, kind: Val, acc: Val) -> Val {
    if (r >= 8) {
        acc
    } else {
        let a0 = cons(xa_r4a_r2(1309162496, 14, r), acc);
        xa_r5a_lpf_vst_loop((r + 1), kind, (if (kind == 0) { {
            let __th_1 = a0;
            xa_sba_s("ub 14 14 24 63;si 13 7 1;str-h 14 13 0;ar 7 7 2", __th_1)
        } } else { (if (kind == 1) { {
            let __th_1 = a0;
            xa_sba_s("ub 14 14 16 63;si 13 7 2;sw 14 13 0;ar 7 7 2", __th_1)
        } } else { {
            let __th_1 = a0;
            xa_sba_s("ub 14 14 8 63;si 13 7 3;sw 14 13 0;ub 14 14 32 63;ai 13 7 1;str-h 14 13 0;ar 7 7 2", __th_1)
        } }) }))
    }
}

/// Emit `rt_r5_vp8_lpf_hw(x0=mcm, x1=dp, x2=stride, x3=blh) -> x0=cnt` (VP8-only leaf: single-MB LPF + LPF-plane + P0!).
// local
fn xa_r5a_vp8_lpf_ir(lbl: Val) -> Val {
    reverse(
        {
            let __th_1 = vec![vec![sym("lbl"), lbl]];
            let __th_2 = xa_sba_s("ub 15 0 16 19;nz 15 .Lq2u;l .Lq5N;ub 4 0 4 11;ub 5 3 8 15;ub 6 3 16 23;ub 6 6 63 62;ai 6 6 1;ub 8 3 0 7;ub 0 0 0 3;mz 10 0 0;ci 0 2;bc hs .Lq2v;mz 10 1 0;l .Lq2v;ub 9 0 0 0;nz 9 .Lq05;sr 7 1 2;sr 7 7 2;sr 7 7 2;sr 7 7 2;ci 4 16;bc ne .Lq2w;lq 0 7 0;ar 7 7 2;lq 1 7 0;ar 7 7 2;lq 2 7 0;ar 7 7 2;lq 3 7 0;ar 7 7 2;lq 4 7 0;ar 7 7 2;lq 5 7 0;ar 7 7 2;lq 6 7 0;ar 7 7 2;lq 7 7 0;b .Lq2x;l .Lq2w;q4 0 7;ar 7 7 2;q4 1 7;ar 7 7 2;q4 2 7;ar 7 7 2;q4 3 7;ar 7 7 2;q4 4 7;ar 7 7 2;q4 5 7;ar 7 7 2;q4 6 7;ar 7 7 2;q4 7 7;l .Lq2x", __th_1);
            let __th_3 = xa_r5a_lpf_core(".Lq5O", ".Lq6", None, __th_2);
            let __th_4 = xa_sba_s("sr 7 1 2;sr 7 7 2;sr 7 7 2;ci 4 16;bc ne .Lq2y;cz 12 .Lq2z;cz 10 .Lq2A;sq 1 7 0;l .Lq2A;ar 7 7 2;sq 2 7 0;ar 7 7 2;sq 3 7 0;ar 7 7 2;sq 4 7 0;ar 7 7 2;sq 5 7 0;cz 10 .Lq6;ar 7 7 2;sq 6 7 0;b .Lq6;l .Lq2z;ar 7 7 2;ar 7 7 2;sq 3 7 0;ar 7 7 2;sq 4 7 0;b .Lq6;l .Lq2y;cz 12 .Lq2B;cz 10 .Lq2C;qf 1 7;l .Lq2C;ar 7 7 2;qf 2 7;ar 7 7 2;qf 3 7;ar 7 7 2;qf 4 7;ar 7 7 2;qf 5 7;cz 10 .Lq6;ar 7 7 2;qf 6 7;b .Lq6;l .Lq2B;ar 7 7 2;ar 7 7 2;qf 3 7;ar 7 7 2;qf 4 7;b .Lq6;l .Lq05;ub 11 4 3 63;l .Lq2D;si 7 1 4;q4 0 7;ar 7 7 2;q4 1 7;ar 7 7 2;q4 2 7;ar 7 7 2;q4 3 7;ar 7 7 2;q4 4 7;ar 7 7 2;q4 5 7;ar 7 7 2;q4 6 7;ar 7 7 2;q4 7 7", __th_3);
            let __th_5 = xa_r5a_lpf_tr8x8(__th_4);
            let __th_6 = xa_r5a_lpf_core(".Lq05", ".Lqt", true, __th_5);
            let __th_7 = xa_r5a_lpf_tr8x8(__th_6);
            let __th_8 = xa_sba_s("mr 7 1;cz 12 .Lq2E;cz 10 .Lq2F", __th_7);
            let __th_9 = xa_r5a_lpf_vst_loop(0, 2, __th_8);
            let __th_10 = xa_sba_s("b .Lqt;l .Lq2F", __th_9);
            let __th_11 = xa_r5a_lpf_vst_loop(0, 1, __th_10);
            let __th_12 = xa_sba_s("b .Lqt;l .Lq2E", __th_11);
            let __th_13 = xa_r5a_lpf_vst_loop(0, 0, __th_12);
            let __th_14 = xa_sba_s("l .Lqt;si 11 11 1;cz 11 .Lq6;ub 14 2 61 60;ar 1 1 14;b .Lq2D;l .Lq6;mr 0 4;sx 31 28 224;ret;l .Lq2u;ci 15 1;bc eq .Lr5a_vp8_res;ci 15 9;bc eq .Lr5a_vp8_p0;ci 15 11;bc eq .Lr5a_vp8_lpfp;mz 0 0 0;b .Lr5l_exit", __th_13);
            let __th_15 = xa_r5a_vp8_res_onto(__th_14);
            let __th_16 = xa_r5a_vp8_p0_row_onto(__th_15);
            let __th_17 = xa_r5a_vp8_lpf_plane_onto(__th_16);
            xa_sba_s("l .Lr5l_exit;sx 31 28 224;ret", __th_17)
        }
    )
}

/// Load access width in bytes for simple GPR loads usable as gap-1 `x16 -> x17` middle ops, or 0.
// local
fn xa_be_a64_g1_load_sz(op: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("ldr-x") || __xar_case_k == sym("ldur-x") {
        8
    } else if __xar_case_k == sym("ldr-w") || __xar_case_k == sym("ldur-w") || __xar_case_k == sym("ldrsw-x") || __xar_case_k == sym("ldursw-x") {
        4
    } else if __xar_case_k == sym("ldr-h") || __xar_case_k == sym("ldur-h") || __xar_case_k == sym("ldrsh-x") || __xar_case_k == sym("ldursh-x") {
        2
    } else if __xar_case_k == sym("ldr-b") || __xar_case_k == sym("ldur-b") || __xar_case_k == sym("ldrsb-x") || __xar_case_k == sym("ldursb-x") {
        1
    } else {
        0
    }
}

/// True when `ins` is a safe middle op writing `x16` that can be retargeted to `x17` and hoisted across `(str/stur 16 B o0)`.
// local
fn xa_be_a64_g1_x16_mid_ok_p(ins: Val, b: Val, o0: Val) -> Val {
    let op = head(ins);
    if (!(nth(1, ins) == 16)) {
        None
    } else {
        let ud = xa_be_a64_peep_live_ud(ins, 0, 0, None);
        let use_ = (ud & 536870911);
        if (!((use_ & 131072) == 0)) {
            None
        } else {
            let lsz = xa_be_a64_g1_load_sz(op);
            if (lsz > 0) {
                let lb = nth(2, ins);
                let lo = nth(3, ins);
                (
                    ((lb == 29) && (b == 28)) ||
                    (
                        ((lb == 28) && (b == 29)) ||
                        ((lb == b) && ((al_wrap((lo + lsz)) <= o0) || (al_wrap((o0 + 8)) <= lo)))
                    )
                )
            } else if al_truthy(&({
                let __xar_case_k = op;
                if __xar_case_k == sym("movz") || __xar_case_k == sym("movn") || __xar_case_k == sym("mov-rr") || __xar_case_k == sym("add-i") || __xar_case_k == sym("sub-i") || __xar_case_k == sym("add-i12") || __xar_case_k == sym("sub-i12") || __xar_case_k == sym("add-r") || __xar_case_k == sym("sub-r") || __xar_case_k == sym("and-r") || __xar_case_k == sym("bic-r") || __xar_case_k == sym("orr-r") || __xar_case_k == sym("eor-r") || __xar_case_k == sym("orn-r") || __xar_case_k == sym("and-bm") || __xar_case_k == sym("and-bm0") || __xar_case_k == sym("orr-bm") || __xar_case_k == sym("orr-bm0") || __xar_case_k == sym("eor-bm") || __xar_case_k == sym("eor-bm0") || __xar_case_k == sym("ubfm") || __xar_case_k == sym("sbfm") || __xar_case_k == sym("neg-r") || __xar_case_k == sym("mvn-r") || __xar_case_k == sym("mul") || __xar_case_k == sym("madd") || __xar_case_k == sym("msub") || __xar_case_k == sym("lslv") || __xar_case_k == sym("lsrv") || __xar_case_k == sym("asrv") || __xar_case_k == sym("ror-i32") || __xar_case_k == sym("ror-i64") || __xar_case_k == sym("adr-lbl") || __xar_case_k == sym("adr-lbl-add") || __xar_case_k == sym("adr-ldr-x") {
                    true
                } else {
                    None
                }
            })) {
                true
            } else {
                None
            }
        }
    }
}

/// Pair `(str/stur r0 B o0); mid; (str/stur r2 B o2)` via either gap-1 `x16 -> x17` rename or pure-op hoist, or nil.
pub fn xa_be_a64_pair_gap1_store(xs: Val, x17_ok: Val) -> Val {
    if (!(pairp(xs) && pairp(tail(xs)) && pairp(tail(tail(xs))))) {
        None
    } else {
        let i0 = nth(0, xs);
        let i1 = nth(1, xs);
        let i2 = nth(2, xs);
        let tail_2 = tail(tail(tail(xs)));
        let m0 = xa_be_a64_peep_mem_info(i0);
        let m2 = xa_be_a64_peep_mem_info(i2);
        if (!((!m0.is_none()) &&
            (!m2.is_none()) &&
            al_eq(nth(0, m0), sym("x")) &&
            al_eq(nth(0, m2), sym("x")) &&
            (!(al_truthy(&(nth(1, m0))))) &&
            (!(al_truthy(&(nth(1, m2))))) &&
            (nth(3, m0) == nth(3, m2)))) {
            None
        } else {
            let r0 = nth(2, m0);
            let r2 = nth(2, m2);
            let b = nth(3, m0);
            let o0 = nth(4, m0);
            let o2 = nth(4, m2);
            let fwd = (o2 == al_wrap((o0 + 8)));
            let rev = ((!al_truthy(&(fwd))) && (o0 == al_wrap((o2 + 8))));
            let lo = (if al_truthy(&(fwd)) { o0 } else { o2 });
            let ok_align = (if al_truthy(&((if al_truthy(&(fwd)) { fwd } else { rev }))) { ((lo & 7) == 0) } else { None });
            let q = (if al_truthy(&(ok_align)) { al_div(lo, 8) } else { 999 });
            let ok_base = if al_truthy(&(ok_align)) {
                (
                    (q >= -64) &&
                    (
                        (q <= 63) &&
                        (
                            (!(b == 16)) &&
                            ((!(b == 17)) && (((!(b == 28)) || (lo >= 232)) && (!((b == 29) && (lo >= -16) && (lo <= 8)))))
                        )
                    )
                )
            } else {
                None
            };
            if (!al_truthy(&(ok_base))) {
                None
            } else if ((r0 == 16) &&
                (r2 == 16) &&
                al_truthy(&(xa_be_a64_g1_x16_mid_ok_p(i1, b, o0))) &&
                ((al_truthy(&(x17_ok)) && al_truthy(&(xa_be_a64_peep_gpr_dead_in_p(tail_2, 17, 24)))) ||
                    (pairp(tail_2) && al_truthy(&(xa_be_a64_peep_gpr_dead_in_p(tail_2, 17, 24))))) &&
                al_truthy(&(xa_be_a64_peep_gpr_dead_in_p(tail_2, 16, 24)))) {
                let i1n = cons(head(i1), cons(17, tail(tail(i1))));
                let rlo = (if al_truthy(&(fwd)) { 16 } else { 17 });
                let rhi = (if al_truthy(&(fwd)) { 17 } else { 16 });
                cons(tail_2, vec![i1n, vec![sym("stp-off"), rlo, rhi, b, q]])
            } else if ((!(r0 == r2)) &&
                (r2 < 29) &&
                (!(r2 == b)) &&
                (nth(1, i1) == r2) &&
                (al_truthy(&(xa_be_a64_peep_pure_reg_mid_p(i1))) ||
                    al_truthy(&({
                        let lsz = xa_be_a64_g1_load_sz(head(i1));
                        if (lsz > 0) {
                            {
                                let lb = nth(2, i1);
                                let lo1 = nth(3, i1);
                                (
                                    ((lb == 29) && (b == 28)) ||
                                    (
                                        ((lb == 28) && (b == 29)) ||
                                        ((lb == b) && ((al_wrap((lo1 + lsz)) <= o0) || (al_wrap((o0 + 8)) <= lo1)))
                                    )
                                )
                            }
                        } else {
                            None
                        }
                    })))) {
                let rlo = (if al_truthy(&(fwd)) { r0 } else { r2 });
                let rhi = (if al_truthy(&(fwd)) { r2 } else { r0 });
                cons(tail_2, vec![i1, vec![sym("stp-off"), rlo, rhi, b, q]])
            } else if ((b == 29) &&
                al_eq(head(i1), sym("ldp-off")) &&
                (nth(3, i1) == 29) &&
                al_truthy(&({
                    let ra = nth(1, i1);
                    let rb = nth(2, i1);
                    let lo1 = al_wrap((nth(4, i1) * 8));
                    (
                        (!(ra == 29)) &&
                        (
                            (!(rb == 29)) &&
                            (
                                (!(ra == r2)) &&
                                ((!(rb == r2)) && ((al_wrap((lo1 + 16)) <= lo) || (al_wrap((lo + 16)) <= lo1)))
                            )
                        )
                    )
                }))) {
                let rlo = (if al_truthy(&(fwd)) { r0 } else { r2 });
                let rhi = (if al_truthy(&(fwd)) { r2 } else { r0 });
                cons(tail_2, vec![vec![sym("stp-off"), rlo, rhi, 29, q], i1])
            } else {
                None
            }
        }
    }
}

/// Adjacent + safe-slot gap-1 `ldp`/`stp` pairing pass run after `post-peep` to fuse newly exposed `xzr`, spill-reload, and CSE-cleared pairs.
// local
fn xa_be_a64_pp_re_pair_loop(xs: Val, fp_only: Val, safe_min: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if tail(xs).is_none() {
        reverse(cons(head(xs), acc))
    } else {
        let i0 = head(xs);
        let i1 = head(tail(xs));
        let m0 = (if al_truthy(&(fp_only)) { xa_be_a64_peep_mem_info(i0) } else { None });
        let p = if (al_truthy(&(fp_only)) && (m0.is_none() || (!(nth(3, m0) == 29)))) {
            None
        } else {
            xa_be_a64_peep_try_pair_ldst(i0, i1)
        };
        if (!p.is_none()) {
            xa_be_a64_pp_re_pair_loop(tail(tail(xs)), fp_only, safe_min, cons(p, acc))
        } else {
            let g1 = if tail(tail(xs)).is_none() {
                None
            } else {
                al_or(
                    (if al_truthy(&(fp_only)) { None } else { xa_be_a64_pp_gap1_safe(xs, safe_min) }),
                    || xa_be_a64_pp_gap1_load(xs, fp_only, safe_min)
                )
            };
            if (!g1.is_none()) {
                xa_be_a64_pp_re_pair_loop(head(g1), fp_only, safe_min, xa_rev_prepend(tail(g1), acc))
            } else {
                xa_be_a64_pp_re_pair_loop(tail(xs), fp_only, safe_min, cons(i0, acc))
            }
        }
    }
}

/// Safe gap-1 store pairing after `post-peep`: either middle op loads a private `[x29, safe-min..-16]` slot while
/// storing to heap `b != 29`, OR stores target private `[x29, safe-min..-16]` slots while middle op loads heap `lb < 29`.
// local
fn xa_be_a64_pp_gap1_safe(xs: Val, safe_min: Val) -> Val {
    let i0 = nth(0, xs);
    let i1 = nth(1, xs);
    let i2 = nth(2, xs);
    let tail_2 = tail(tail(tail(xs)));
    let m0 = xa_be_a64_peep_mem_info(i0);
    let m2 = xa_be_a64_peep_mem_info(i2);
    let lsz = xa_be_a64_g1_load_sz(head(i1));
    if (!((!m0.is_none()) &&
        (!m2.is_none()) &&
        (lsz > 0) &&
        al_eq(nth(0, m0), sym("x")) &&
        al_eq(nth(0, m2), sym("x")) &&
        (!(al_truthy(&(nth(1, m0))))) &&
        (!(al_truthy(&(nth(1, m2))))) &&
        (nth(3, m0) == nth(3, m2)))) {
        None
    } else {
        let r0 = nth(2, m0);
        let r2 = nth(2, m2);
        let b = nth(3, m0);
        let o0 = nth(4, m0);
        let o2 = nth(4, m2);
        let fwd = (o2 == al_wrap((o0 + 8)));
        let rev = ((!al_truthy(&(fwd))) && (o0 == al_wrap((o2 + 8))));
        let lo = (if al_truthy(&(fwd)) { o0 } else { o2 });
        let ok_align = (if al_truthy(&((if al_truthy(&(fwd)) { fwd } else { rev }))) { ((lo & 7) == 0) } else { None });
        let q = (if al_truthy(&(ok_align)) { al_div(lo, 8) } else { 999 });
        let lb = nth(2, i1);
        let lo1 = nth(3, i1);
        let disj_a = (
            (b < 29) &&
            ((lb == 29) && ((lo1 >= safe_min) && ((lo1 < -8) && ((!(b == 28)) || (lo >= 232)))))
        );
        let disj_b = (
            (b == 29) &&
            ((lo >= safe_min) && ((lo < -16) && ((lb < 29) && ((!(lb == 16)) && (!(lb == 17))))))
        );
        let ok_base = if al_truthy(&(ok_align)) {
            if (q >= -64) {
                if (q <= 63) {
                    if (!(b == 16)) {
                        (if (!(b == 17)) { (if al_truthy(&(disj_a)) { disj_a } else { disj_b }) } else { None })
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
        if (!al_truthy(&(ok_base))) {
            None
        } else if ((r0 == 16) &&
            (r2 == 16) &&
            (nth(1, i1) == 16) &&
            (!(lb == 17)) &&
            pairp(tail_2) &&
            al_truthy(&(xa_be_a64_peep_gpr_dead_in_p(tail_2, 17, 24))) &&
            al_truthy(&(xa_be_a64_peep_gpr_dead_in_p(tail_2, 16, 24)))) {
            let i1n = cons(head(i1), cons(17, tail(tail(i1))));
            let rlo = (if al_truthy(&(fwd)) { 16 } else { 17 });
            let rhi = (if al_truthy(&(fwd)) { 17 } else { 16 });
            cons(tail_2, vec![i1n, vec![sym("stp-off"), rlo, rhi, b, q]])
        } else if ((!(r0 == r2)) && (r2 < 29) && (!(r2 == b)) && (nth(1, i1) == r2)) {
            let rlo = (if al_truthy(&(fwd)) { r0 } else { r2 });
            let rhi = (if al_truthy(&(fwd)) { r2 } else { r0 });
            cons(tail_2, vec![i1, vec![sym("stp-off"), rlo, rhi, b, q]])
        } else {
            None
        }
    }
}

/// Run lightweight adjacent + safe-slot gap-1 `ldp`/`stp` pairing after `post-peep` rules.
pub fn xa_be_a64_pp_re_pair(xs: Val, fp_only: Val, safe_min: Val) -> Val {
    xa_be_a64_pp_re_pair_loop(xs, fp_only, safe_min, None)
}

/// True when opcode `op` is a pure single-GPR-def whose operand 1 can be retargeted to an immediately following `mov-rr`.
// local
fn xa_be_a64_pp_retgt_ok_op_p(op: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("movz") || __xar_case_k == sym("movn") || __xar_case_k == sym("add-i") || __xar_case_k == sym("add-i12") || __xar_case_k == sym("sub-i") || __xar_case_k == sym("sub-i12") || __xar_case_k == sym("add-r") || __xar_case_k == sym("sub-r") || __xar_case_k == sym("add-r-lsl") || __xar_case_k == sym("add-r-lsr") || __xar_case_k == sym("add-r-asr") || __xar_case_k == sym("sub-r-lsl") || __xar_case_k == sym("sub-r-lsr") || __xar_case_k == sym("sub-r-asr") || __xar_case_k == sym("and-r") || __xar_case_k == sym("bic-r") || __xar_case_k == sym("orr-r") || __xar_case_k == sym("eor-r") || __xar_case_k == sym("orn-r") || __xar_case_k == sym("and-r-lsl") || __xar_case_k == sym("and-r-lsr") || __xar_case_k == sym("and-r-asr") || __xar_case_k == sym("orr-r-lsl") || __xar_case_k == sym("orr-r-lsr") || __xar_case_k == sym("orr-r-asr") || __xar_case_k == sym("eor-r-lsl") || __xar_case_k == sym("eor-r-lsr") || __xar_case_k == sym("eor-r-asr") || __xar_case_k == sym("mul") || __xar_case_k == sym("smulh") || __xar_case_k == sym("umulh") || __xar_case_k == sym("sdiv") || __xar_case_k == sym("udiv") || __xar_case_k == sym("udiv32") || __xar_case_k == sym("madd") || __xar_case_k == sym("msub") || __xar_case_k == sym("and-bm") || __xar_case_k == sym("and-bm0") || __xar_case_k == sym("orr-bm") || __xar_case_k == sym("orr-bm0") || __xar_case_k == sym("eor-bm") || __xar_case_k == sym("eor-bm0") || __xar_case_k == sym("lslv") || __xar_case_k == sym("lsrv") || __xar_case_k == sym("asrv") || __xar_case_k == sym("rorv") || __xar_case_k == sym("rorv32") || __xar_case_k == sym("ror-i32") || __xar_case_k == sym("ror-i64") || __xar_case_k == sym("ubfm") || __xar_case_k == sym("sbfm") || __xar_case_k == sym("rbit") || __xar_case_k == sym("clz") || __xar_case_k == sym("rev") || __xar_case_k == sym("rev32") || __xar_case_k == sym("neg-r") || __xar_case_k == sym("mvn-r") || __xar_case_k == sym("cset") || __xar_case_k == sym("csel") || __xar_case_k == sym("csinc") || __xar_case_k == sym("csinv") || __xar_case_k == sym("csneg") || __xar_case_k == sym("adr-lbl") || __xar_case_k == sym("adr-lbl-add") || __xar_case_k == sym("fmov-xd") || __xar_case_k == sym("fmov-xs") || __xar_case_k == sym("fcvtzs-xd") || __xar_case_k == sym("v-umov-b") || __xar_case_k == sym("v-umov-h") || __xar_case_k == sym("v-umov-s") || __xar_case_k == sym("v-umov-d") || __xar_case_k == sym("v-smov-b") || __xar_case_k == sym("v-smov-h") || __xar_case_k == sym("v-smov-s") || __xar_case_k == sym("ldr-x") || __xar_case_k == sym("ldur-x") || __xar_case_k == sym("ldr-w") || __xar_case_k == sym("ldur-w") || __xar_case_k == sym("ldrsw-x") || __xar_case_k == sym("ldursw-x") || __xar_case_k == sym("ldr-h") || __xar_case_k == sym("ldur-h") || __xar_case_k == sym("ldrsh-x") || __xar_case_k == sym("ldursh-x") || __xar_case_k == sym("ldr-b") || __xar_case_k == sym("ldur-b") || __xar_case_k == sym("ldrsb-x") || __xar_case_k == sym("ldursb-x") || __xar_case_k == sym("ldr-rx") || __xar_case_k == sym("ldr-rw") || __xar_case_k == sym("ldrsw-rx") || __xar_case_k == sym("ldr-rh") || __xar_case_k == sym("ldrsh-rx") || __xar_case_k == sym("ldr-rb") || __xar_case_k == sym("ldrsb-rx") {
        true
    } else {
        None
    }
}

/// Fold `(orr-bm/orr-bm0 r 31 immr imms)` + `(and-r/orr-r/eor-r/tst-r ...)` using `r` into 1-insn `*-bm`/`*-bm0`.
// local
fn xa_be_a64_pp_fold_bm(ins: Val, i1: Val, tail_2: Val, lbl_m: Val, lin_m: Val, call_use_m: Val, single_ret_p: Val, raw_mv_p: Val) -> Val {
    let op = head(ins);
    let r = nth(1, ins);
    let immr = nth(3, ins);
    let imms = nth(4, ins);
    let bm0 = al_eq(op, sym("orr-bm0"));
    let op1 = head(i1);
    if ((al_eq(op1, sym("and-r")) || al_eq(op1, sym("orr-r")) || al_eq(op1, sym("eor-r"))) &&
        (nth(1, i1) < 31) &&
        (nth(2, i1) < 31) &&
        (nth(3, i1) < 31)) {
        let d = nth(1, i1);
        let a = nth(2, i1);
        let b = nth(3, i1);
        let other = (if ((b == r) && (!(a == r))) { a } else { (if ((a == r) && (!(b == r))) { b } else { -1 }) });
        if ((other >= 0) &&
            ((d == r) ||
                al_truthy(&(xa_be_a64_pp_dead_after_p(
                    r,
                    tail_2,
                    lbl_m,
                    lin_m,
                    call_use_m,
                    single_ret_p,
                    single_ret_p,
                    raw_mv_p,
                    32
                ))))) {
            let nop = {
                let __xar_case_k = op1;
                if __xar_case_k == sym("and-r") {
                    if al_truthy(&(bm0)) {
                        sym("and-bm0")
                    } else {
                        sym("and-bm")
                    }
                } else if __xar_case_k == sym("orr-r") {
                    if al_truthy(&(bm0)) {
                        sym("orr-bm0")
                    } else {
                        sym("orr-bm")
                    }
                } else {
                    if al_truthy(&(bm0)) {
                        sym("eor-bm0")
                    } else {
                        sym("eor-bm")
                    }
                }
            };
            cons(vec![nop, d, other, immr, imms], tail_2)
        } else {
            None
        }
    } else if (al_eq(op1, sym("tst-r")) && (nth(1, i1) < 31) && (nth(2, i1) < 31)) {
        let a = nth(1, i1);
        let b = nth(2, i1);
        let other = (if ((b == r) && (!(a == r))) { a } else { (if ((a == r) && (!(b == r))) { b } else { -1 }) });
        if ((other >= 0) &&
            al_truthy(&(xa_be_a64_pp_dead_after_p(
                r,
                tail_2,
                lbl_m,
                lin_m,
                call_use_m,
                single_ret_p,
                single_ret_p,
                raw_mv_p,
                32
            )))) {
            cons(
                vec![(if al_truthy(&(bm0)) { sym("tst-bm0") } else { sym("tst-bm") }), other, immr, imms],
                tail_2
            )
        } else {
            None
        }
    } else {
        None
    }
}

/// Fold CFG-dead `ubfm`/`sbfm` shift + ALU/cmp/tst/`and-bm`/`sbfm` or 3-insn `lsr+lsl+orr` -> `ror-i64`.
// local
fn xa_be_a64_pp_fold_shift(ins: Val, i1: Val, tail_2: Val, lbl_m: Val, lin_m: Val, call_use_m: Val, single_ret_p: Val, raw_mv_p: Val) -> Val {
    let d = nth(1, ins);
    let rn = nth(2, ins);
    let op1 = head(i1);
    let sk = xa_be_a64_peep_shift_kind(ins);
    if (sk.is_none() || (!(rn < 31)) || (!(d < 31))) {
        None
    } else if (al_eq(head(ins), sym("ubfm")) &&
        al_eq(op1, sym("ubfm")) &&
        pairp(tail_2) &&
        al_eq(head(head(tail_2)), sym("orr-r")) &&
        (nth(2, i1) == rn) &&
        (!(d == rn)) &&
        (!(nth(1, i1) == rn)) &&
        (!(d == nth(1, i1)))) {
        let t2 = nth(1, i1);
        let i2 = head(tail_2);
        let tail2 = tail(tail_2);
        let dst = nth(1, i2);
        let a = nth(2, i2);
        let b = nth(3, i2);
        let s = (if ((nth(4, ins) == 63) &&
            (nth(3, ins) > 0) &&
            (nth(3, i1) == nth(3, ins)) &&
            (nth(4, i1) == al_wrap((nth(3, ins) - 1)))) { nth(3, ins) } else { (if ((nth(4, i1) == 63) &&
            (nth(3, i1) > 0) &&
            (nth(3, ins) == nth(3, i1)) &&
            (nth(4, ins) == al_wrap((nth(3, i1) - 1)))) { nth(3, i1) } else { 0 }) });
        if ((s > 0) &&
            (dst < 31) &&
            (((a == d) && (b == t2)) || ((a == t2) && (b == d))) &&
            ((dst == d) ||
                al_truthy(&(xa_be_a64_pp_dead_after_p(
                    d,
                    tail2,
                    lbl_m,
                    lin_m,
                    call_use_m,
                    single_ret_p,
                    single_ret_p,
                    raw_mv_p,
                    32
                )))) &&
            ((dst == t2) ||
                al_truthy(&(xa_be_a64_pp_dead_after_p(
                    t2,
                    tail2,
                    lbl_m,
                    lin_m,
                    call_use_m,
                    single_ret_p,
                    single_ret_p,
                    raw_mv_p,
                    32
                ))))) {
            cons(vec![sym("ror-i64"), dst, rn, s], tail2)
        } else {
            None
        }
    } else if ((al_eq(head(sk), sym("lsr")) || al_eq(head(sk), sym("asr"))) &&
        al_eq(op1, sym("and-bm")) &&
        (nth(2, i1) == d) &&
        (nth(3, i1) == 0) &&
        (al_wrap((tail(sk) + nth(4, i1))) <= 63) &&
        (nth(1, i1) < 31) &&
        ((nth(1, i1) == d) ||
            al_truthy(&(xa_be_a64_pp_dead_after_p(
                d,
                tail_2,
                lbl_m,
                lin_m,
                call_use_m,
                single_ret_p,
                single_ret_p,
                raw_mv_p,
                32
            ))))) {
        cons(vec![sym("ubfm"), nth(1, i1), rn, tail(sk), al_wrap((tail(sk) + nth(4, i1)))], tail_2)
    } else if (al_eq(head(sk), sym("asr")) &&
        al_eq(op1, sym("sbfm")) &&
        (nth(2, i1) == d) &&
        (nth(3, i1) == 0) &&
        (al_wrap((tail(sk) + nth(4, i1))) <= 63) &&
        (nth(1, i1) < 31) &&
        ((nth(1, i1) == d) ||
            al_truthy(&(xa_be_a64_pp_dead_after_p(
                d,
                tail_2,
                lbl_m,
                lin_m,
                call_use_m,
                single_ret_p,
                single_ret_p,
                raw_mv_p,
                32
            ))))) {
        cons(vec![sym("sbfm"), nth(1, i1), rn, tail(sk), al_wrap((tail(sk) + nth(4, i1)))], tail_2)
    } else if (al_eq(op1, sym("cmp-r")) &&
        (nth(2, i1) == d) &&
        (!(nth(1, i1) == d)) &&
        (nth(1, i1) < 31) &&
        al_truthy(&(xa_be_a64_pp_dead_after_p(
            d,
            tail_2,
            lbl_m,
            lin_m,
            call_use_m,
            single_ret_p,
            single_ret_p,
            raw_mv_p,
            32
        )))) {
        cons(
            vec![
                {
                    let __xar_case_k = head(sk);
                    if __xar_case_k == sym("lsl") {
                        sym("cmp-r-lsl")
                    } else if __xar_case_k == sym("lsr") {
                        sym("cmp-r-lsr")
                    } else {
                        sym("cmp-r-asr")
                    }
                },
                nth(1, i1),
                rn,
                tail(sk)
            ],
            tail_2
        )
    } else if (al_eq(op1, sym("tst-r")) &&
        al_truthy(&(xa_be_a64_pp_dead_after_p(
            d,
            tail_2,
            lbl_m,
            lin_m,
            call_use_m,
            single_ret_p,
            single_ret_p,
            raw_mv_p,
            32
        )))) {
        let a = nth(1, i1);
        let b = nth(2, i1);
        let top = {
            let __xar_case_k = head(sk);
            if __xar_case_k == sym("lsl") {
                sym("tst-r-lsl")
            } else if __xar_case_k == sym("lsr") {
                sym("tst-r-lsr")
            } else {
                sym("tst-r-asr")
            }
        };
        if ((b == d) && (!(a == d)) && (a < 31)) {
            cons(vec![top, a, rn, tail(sk)], tail_2)
        } else if ((a == d) && (!(b == d)) && (b < 31)) {
            cons(vec![top, b, rn, tail(sk)], tail_2)
        } else {
            None
        }
    } else {
        let mop = xa_be_a64_peep_sh_op(op1, head(sk));
        if (mop.is_none() ||
            (!(nth(1, i1) < 31)) ||
            (!((nth(1, i1) == d) ||
                al_truthy(&(xa_be_a64_pp_dead_after_p(
                    d,
                    tail_2,
                    lbl_m,
                    lin_m,
                    call_use_m,
                    single_ret_p,
                    single_ret_p,
                    raw_mv_p,
                    32
                )))))) {
            None
        } else {
            let dst = nth(1, i1);
            let a = nth(2, i1);
            let b = nth(3, i1);
            if ((b == d) && (!(a == d)) && (a < 31)) {
                cons(vec![mop, dst, a, rn, tail(sk)], tail_2)
            } else if ((!(al_eq(op1, sym("sub-r")))) && (a == d) && (!(b == d)) && (b < 31)) {
                cons(vec![mop, dst, b, rn, tail(sk)], tail_2)
            } else {
                None
            }
        }
    }
}

/// True when `ins` is a pure non-flag-touching op safe to cross for `cset r cc; <1..3 ops>; cmp-i r 0; csel`.
// local
fn xa_be_a64_pp_noflag_mid_p(ins: Val, r: Val) -> Val {
    let op = head(ins);
    if al_truthy(&({
            let __xar_case_k = op;
            if __xar_case_k == sym("ldr-x") || __xar_case_k == sym("ldur-x") || __xar_case_k == sym("ldr-w") || __xar_case_k == sym("ldur-w") || __xar_case_k == sym("ldrsw-x") || __xar_case_k == sym("ldursw-x") || __xar_case_k == sym("ldr-h") || __xar_case_k == sym("ldur-h") || __xar_case_k == sym("ldrsh-x") || __xar_case_k == sym("ldursh-x") || __xar_case_k == sym("ldr-b") || __xar_case_k == sym("ldur-b") || __xar_case_k == sym("ldrsb-x") || __xar_case_k == sym("ldursb-x") || __xar_case_k == sym("ldr-d") || __xar_case_k == sym("ldur-d") || __xar_case_k == sym("ldr-s") || __xar_case_k == sym("ldur-s") || __xar_case_k == sym("ldr-q") || __xar_case_k == sym("ldur-q") || __xar_case_k == sym("movz") || __xar_case_k == sym("movn") || __xar_case_k == sym("movk") || __xar_case_k == sym("mov-rr") || __xar_case_k == sym("orr-bm") || __xar_case_k == sym("orr-bm0") || __xar_case_k == sym("and-bm") || __xar_case_k == sym("and-bm0") || __xar_case_k == sym("eor-bm") || __xar_case_k == sym("eor-bm0") || __xar_case_k == sym("add-i") || __xar_case_k == sym("sub-i") || __xar_case_k == sym("add-i12") || __xar_case_k == sym("sub-i12") || __xar_case_k == sym("add-r") || __xar_case_k == sym("sub-r") || __xar_case_k == sym("ubfm") || __xar_case_k == sym("sbfm") || __xar_case_k == sym("neg-r") || __xar_case_k == sym("mvn-r") {
                true
            } else {
                None
            }
        })) {
        {
            let ud = xa_be_a64_peep_live_ud(ins, 0, 0, None);
            let rb = al_wrap((1 << (r & 63)));
            (
                ((ud & rb) == 0) &&
                ((((ud >> 29) & rb) == 0) && (!(al_eq(op, sym("movk")) && (nth(1, ins) == r))))
            )
        }
    } else {
        None
    }
}

/// Scan across 1..3 flag-preserving ops after `(cset r cc)` for `(cmp-i r 0); (csel dst a b ne/eq)`, returning `(out-xs . tail)` or nil.
// local
fn xa_be_a64_pp_fold_cset_gap(r: Val, cc: Val, xs: Val, mids: Val, rem: i64, lbl_m: Val, lin_m: Val, flag_m: Val, call_use_m: Val, single_ret_p: Val, raw_mv_p: Val) -> Val {
    if (xs.is_none() || tail(xs).is_none()) {
        None
    } else {
        let i0 = head(xs);
        let i1 = head(tail(xs));
        let tail_2 = tail(tail(xs));
        if (pairp(mids) &&
            al_eq(head(i0), sym("cmp-i")) &&
            (nth(1, i0) == r) &&
            (nth(2, i0) == 0) &&
            al_eq(head(i1), sym("csel")) &&
            (!(nth(2, i1) == r)) &&
            (!(nth(3, i1) == r)) &&
            ((nth(4, i1) == "ne") || (nth(4, i1) == "eq") || (nth(4, i1) == "e")) &&
            ((nth(1, i1) == r) ||
                al_truthy(&(xa_be_a64_pp_dead_after_p(
                    r,
                    tail_2,
                    lbl_m,
                    lin_m,
                    call_use_m,
                    single_ret_p,
                    single_ret_p,
                    raw_mv_p,
                    32
                )))) &&
            (!flag_m.is_none()) &&
            al_truthy(&(xa_be_a64_peep_flags_dead_next_p(tail_2, flag_m, 16)))) {
            let eff = (if (nth(4, i1) == "ne") { cc } else { xa_be_a64_invert_cc(cc) });
            cons(
                xa_append_fast(reverse(mids), vec![vec![sym("csel"), nth(1, i1), nth(2, i1), nth(3, i1), eff]]),
                tail_2
            )
        } else if ((rem > 0) && al_truthy(&(xa_be_a64_pp_noflag_mid_p(i0, r)))) {
            xa_be_a64_pp_fold_cset_gap(r, cc, tail(xs), cons(i0, mids), al_wrap((rem - 1)), lbl_m, lin_m, flag_m, call_use_m, single_ret_p, raw_mv_p)
        } else {
            None
        }
    }
}

/// Public entry to `xa-be-a64-pp-fold-shift` for gap-1 shift fusion in `xa_be_a64_media_leaf.aln`.
pub fn xa_be_a64_pp_fold_shift_pub(ins: Val, i1: Val, tail_2: Val, lbl_m: Val, lin_m: Val, call_use_m: Val, single_ret_p: Val, raw_mv_p: Val) -> Val {
    xa_be_a64_pp_fold_shift(ins, i1, tail_2, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p)
}

/// Fold `(mov-rr r s)` into immediately following register-offset load/store `(ldr/str-r* rt rn rm sbit)`.
// local
fn xa_be_a64_pp_fold_mov_ldrx(r: Val, s: Val, i1: Val, tail_2: Val, lbl_m: Val, lin_m: Val, call_use_m: Val, single_ret_p: Val, raw_mv_p: Val) -> Val {
    xa_be_a64_pp_fold_mov_memrx(r, s, i1, tail_2, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p)
}

/// CFG-liveness post-peephole extension: bitmask fold, shift-ALU/ubfx/sbfx/ror, mul->madd/msub, tst->tbz/tbnz, mov retarget/ldrx.
pub fn xa_be_a64_pp_ext_rule(ins: Val, r1: Val, lbl_m: Val, lin_m: Val, flag_m: Val, call_use_m: Val, single_ret_p: Val, raw_mv_p: Val) -> Val {
    if r1.is_none() {
        None
    } else {
        let op = head(ins);
        let i1 = head(r1);
        let tail_2 = tail(r1);
        if ((al_eq(op, sym("orr-bm")) || al_eq(op, sym("orr-bm0"))) &&
            (nth(2, ins) == 31) &&
            (nth(1, ins) < 31) &&
            (!((xa_be_a64_pp_fold_bm(ins, i1, tail_2, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p)).is_none()))) {
            xa_be_a64_pp_fold_bm(ins, i1, tail_2, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p)
        } else if ((al_eq(op, sym("ubfm")) || al_eq(op, sym("sbfm"))) &&
            (!((xa_be_a64_pp_fold_shift(ins, i1, tail_2, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p)).is_none()))) {
            xa_be_a64_pp_fold_shift(ins, i1, tail_2, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p)
        } else if (al_eq(op, sym("mul")) &&
            (al_eq(head(i1), sym("add-r")) || al_eq(head(i1), sym("sub-r"))) &&
            (nth(1, ins) < 31) &&
            (nth(2, ins) < 31) &&
            (nth(3, ins) < 31) &&
            (nth(1, i1) < 31) &&
            (nth(2, i1) < 31) &&
            (nth(3, i1) < 31) &&
            ((nth(1, i1) == nth(1, ins)) ||
                al_truthy(&(xa_be_a64_pp_dead_after_p(
                    nth(1, ins),
                    tail_2,
                    lbl_m,
                    lin_m,
                    call_use_m,
                    single_ret_p,
                    single_ret_p,
                    raw_mv_p,
                    32
                ))))) {
            let d = nth(1, ins);
            let ma = nth(2, ins);
            let mb = nth(3, ins);
            let dst = nth(1, i1);
            let x = nth(2, i1);
            let y = nth(3, i1);
            if (al_eq(head(i1), sym("add-r")) && (x == d) && (!(y == d))) {
                cons(vec![sym("madd"), dst, ma, mb, y], tail_2)
            } else if (al_eq(head(i1), sym("add-r")) && (y == d) && (!(x == d))) {
                cons(vec![sym("madd"), dst, ma, mb, x], tail_2)
            } else if (al_eq(head(i1), sym("sub-r")) && (y == d) && (!(x == d))) {
                cons(vec![sym("msub"), dst, ma, mb, x], tail_2)
            } else {
                None
            }
        } else if (al_eq(op, sym("tst-bm")) &&
            (nth(3, ins) == 0) &&
            (nth(1, ins) < 31) &&
            al_eq(head(i1), sym("bcond")) &&
            ((nth(1, i1) == "eq") || (nth(1, i1) == "e") || (nth(1, i1) == "ne")) &&
            (!flag_m.is_none()) &&
            al_truthy(&(xa_be_a64_peep_flags_dead_both_p(tail_2, nth(2, i1), flag_m)))) {
            let bit = (al_wrap((64 - nth(2, ins))) & 63);
            cons(
                vec![(if (nth(1, i1) == "ne") { sym("tbnz") } else { sym("tbz") }), nth(1, ins), bit, nth(2, i1)],
                tail_2
            )
        } else if (al_eq(head(i1), sym("mov-rr")) &&
            al_truthy(&(xa_be_a64_pp_retgt_ok_op_p(op))) &&
            (nth(1, ins) < 29) &&
            (nth(1, i1) < 29) &&
            (nth(2, i1) == nth(1, ins)) &&
            (!(nth(1, i1) == nth(1, ins))) &&
            al_truthy(&(xa_be_a64_pp_dead_after_p(
                nth(1, ins),
                tail_2,
                lbl_m,
                lin_m,
                call_use_m,
                single_ret_p,
                single_ret_p,
                raw_mv_p,
                32
            )))) {
            cons(cons(op, cons(nth(1, i1), tail(tail(ins)))), tail_2)
        } else if (al_eq(op, sym("mov-rr")) &&
            (nth(1, ins) < 29) &&
            (nth(2, ins) < 29) &&
            (!(nth(1, ins) == nth(2, ins))) &&
            (!((xa_be_a64_pp_fold_mov_ldrx(nth(1, ins), nth(2, ins), i1, tail_2, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p)).is_none()))) {
            xa_be_a64_pp_fold_mov_ldrx(nth(1, ins), nth(2, ins), i1, tail_2, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p)
        } else {
            xa_be_a64_pp_ext_rule_w2(ins, i1, tail_2, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p)
        }
    }
}

/// Try non-adjacent `cset r cc; <1..3 non-flag ops>; cmp-i r 0; csel` fold, returning `(out-xs . tail)` or nil.
pub fn xa_be_a64_pp_try_cset_gap(ins: Val, r1: Val, lbl_m: Val, lin_m: Val, flag_m: Val, call_use_m: Val, single_ret_p: Val, raw_mv_p: Val) -> Val {
    if (al_eq(head(ins), sym("cset")) && (nth(1, ins) < 29) && (xa_be_a64_cc_code(nth(2, ins)) < 14)) {
        xa_be_a64_pp_fold_cset_gap(nth(1, ins), nth(2, ins), r1, None, 3, lbl_m, lin_m, flag_m, call_use_m, single_ret_p, raw_mv_p)
    } else {
        None
    }
}

/// Remove every entry `(k -> expr)` in `vm` where `k` or `expr`'s source reg is overwritten by bitmask `dm`.
// local
fn xa_be_a64_vcse_kill(ks: Val, dm: Val, vm: Val) -> Val {
    if ks.is_none() {
        vm
    } else {
        let k = head(ks);
        let e = vm.get(k);
        let hit = if (!((dm & al_wrap((1 << (k & 63)))) == 0)) {
            true
        } else {
            if pairp(e) {
                {
                    let t0 = head(e);
                    (
                        (
                            al_eq(t0, sym("add-i")) ||
                            (al_eq(t0, sym("sub-i")) || (al_eq(t0, sym("sbfm")) || al_eq(t0, sym("ubfm"))))
                        ) &&
                        (!((dm & al_wrap((1 << (nth(1, e) & 63)))) == 0))
                    )
                }
            } else {
                None
            }
        };
        xa_be_a64_vcse_kill(tail(ks), dm, (if al_truthy(&(hit)) { map_del(vm, k) } else { vm }))
    }
}

/// Extract trackable pure value-number expression `(tag ...)` for GPR def `ins`, or nil.
// local
fn xa_be_a64_vcse_expr(ins: Val) -> Val {
    let op = head(ins);
    let __xar_case_k = op;
    if __xar_case_k == sym("add-i") || __xar_case_k == sym("sub-i") {
        if ((nth(1, ins) < 29) && (nth(2, ins) < 29) && (!(nth(1, ins) == nth(2, ins)))) {
            vec![op, nth(2, ins), nth(3, ins)]
        } else {
            None
        }
    } else if __xar_case_k == sym("movz") || __xar_case_k == sym("movn") {
        if (nth(1, ins) < 29) {
            vec![op, nth(2, ins), nth(3, ins)]
        } else {
            None
        }
    } else if __xar_case_k == sym("orr-bm") || __xar_case_k == sym("orr-bm0") {
        if ((nth(1, ins) < 29) && (nth(2, ins) == 31)) {
            vec![op, nth(3, ins), nth(4, ins)]
        } else {
            None
        }
    } else if __xar_case_k == sym("sbfm") || __xar_case_k == sym("ubfm") {
        if ((nth(1, ins) < 29) && (nth(2, ins) < 29) && (!(nth(1, ins) == nth(2, ins)))) {
            vec![op, nth(2, ins), nth(3, ins), nth(4, ins)]
        } else {
            None
        }
    } else {
        None
    }
}

/// Fold `and-r`/`orr-r`/`eor-r`/`tst-r` when one operand is tracked in `vm` as an `orr-bm`/`orr-bm0` bitmask constant.
// local
fn xa_be_a64_vcse_bm_fold(ins: Val, vm: Val) -> Val {
    let op = head(ins);
    if ((al_eq(op, sym("and-r")) || al_eq(op, sym("orr-r")) || al_eq(op, sym("eor-r"))) &&
        (nth(1, ins) < 31) &&
        (nth(2, ins) < 31) &&
        (nth(3, ins) < 31)) {
        let d = nth(1, ins);
        let a = nth(2, ins);
        let b = nth(3, ins);
        let eb = (if vm.contains_key(b) { vm.get(b) } else { None });
        let ea = if ((eb.is_none() || (!(al_eq(head(eb), sym("orr-bm")) || al_eq(head(eb), sym("orr-bm0"))))) &&
                vm.contains_key(a)) {
            vm.get(a)
        } else {
            None
        };
        let use_b = (
            pairp(eb) &&
            ((al_eq(head(eb), sym("orr-bm")) || al_eq(head(eb), sym("orr-bm0"))) && (!(a == b)))
        );
        let use_a = (
            (!al_truthy(&(use_b))) &&
            (
                pairp(ea) &&
                ((al_eq(head(ea), sym("orr-bm")) || al_eq(head(ea), sym("orr-bm0"))) && (!(a == b)))
            )
        );
        if al_truthy(&(use_b)) {
            let bm0 = al_eq(head(eb), sym("orr-bm0"));
            vec![
                {
                    let __xar_case_k = op;
                    if __xar_case_k == sym("and-r") {
                        if al_truthy(&(bm0)) {
                            sym("and-bm0")
                        } else {
                            sym("and-bm")
                        }
                    } else if __xar_case_k == sym("orr-r") {
                        if al_truthy(&(bm0)) {
                            sym("orr-bm0")
                        } else {
                            sym("orr-bm")
                        }
                    } else {
                        if al_truthy(&(bm0)) {
                            sym("eor-bm0")
                        } else {
                            sym("eor-bm")
                        }
                    }
                },
                d,
                a,
                nth(1, eb),
                nth(2, eb)
            ]
        } else if al_truthy(&(use_a)) {
            let bm0 = al_eq(head(ea), sym("orr-bm0"));
            vec![
                {
                    let __xar_case_k = op;
                    if __xar_case_k == sym("and-r") {
                        if al_truthy(&(bm0)) {
                            sym("and-bm0")
                        } else {
                            sym("and-bm")
                        }
                    } else if __xar_case_k == sym("orr-r") {
                        if al_truthy(&(bm0)) {
                            sym("orr-bm0")
                        } else {
                            sym("orr-bm")
                        }
                    } else {
                        if al_truthy(&(bm0)) {
                            sym("eor-bm0")
                        } else {
                            sym("eor-bm")
                        }
                    }
                },
                d,
                b,
                nth(1, ea),
                nth(2, ea)
            ]
        } else {
            None
        }
    } else if (al_eq(op, sym("tst-r")) && (nth(1, ins) < 31) && (nth(2, ins) < 31)) {
        let a = nth(1, ins);
        let b = nth(2, ins);
        let eb = (if vm.contains_key(b) { vm.get(b) } else { None });
        let ea = if ((eb.is_none() || (!(al_eq(head(eb), sym("orr-bm")) || al_eq(head(eb), sym("orr-bm0"))))) &&
                vm.contains_key(a)) {
            vm.get(a)
        } else {
            None
        };
        if (pairp(eb) &&
            (al_eq(head(eb), sym("orr-bm")) || al_eq(head(eb), sym("orr-bm0"))) &&
            (!(a == b))) {
            vec![
                (if al_eq(head(eb), sym("orr-bm0")) { sym("tst-bm0") } else { sym("tst-bm") }),
                a,
                nth(1, eb),
                nth(2, eb)
            ]
        } else if (pairp(ea) &&
            (al_eq(head(ea), sym("orr-bm")) || al_eq(head(ea), sym("orr-bm0"))) &&
            (!(a == b))) {
            vec![
                (if al_eq(head(ea), sym("orr-bm0")) { sym("tst-bm0") } else { sym("tst-bm") }),
                b,
                nth(1, ea),
                nth(2, ea)
            ]
        } else {
            None
        }
    } else {
        None
    }
}

/// Intersect two available-expression maps (`'top` is the lattice identity element).
// local
fn xa_be_a64_acse_meet_keys(ks: Val, m1: Val, m2: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        let k = head(ks);
        let v = m1.get(k);
        xa_be_a64_acse_meet_keys(tail(ks), m1, m2, (if (m2.contains_key(k) && (m2.get(k) == v)) { map_put(acc, k, v) } else { acc }))
    }
}

/// Lattice meet `m1 ^ m2` for forward available-expression dataflow.
// local
fn xa_be_a64_acse_meet(m1: Val, m2: Val) -> Val {
    if al_eq(m1, sym("top")) {
        m2
    } else if al_eq(m2, sym("top")) {
        m1
    } else if ((m1.len() == 0) || (m2.len() == 0)) {
        HashMap::new()
    } else {
        xa_be_a64_acse_meet_keys(map_keys(m1), m1, m2, HashMap::new())
    }
}

/// True when two available-expression maps have identical key/value bindings.
// local
fn xa_be_a64_acse_eq_keys(ks: Val, m1: Val, m2: Val) -> Val {
    if ks.is_none() {
        true
    } else if (m2.contains_key(head(ks)) && (m1.get(head(ks)) == m2.get(head(ks)))) {
        xa_be_a64_acse_eq_keys(tail(ks), m1, m2)
    } else {
        None
    }
}

/// Compare two available-expression states (`'top` or map) for fixpoint convergence.
// local
fn xa_be_a64_acse_state_eq_p(a: Val, b: Val) -> Val {
    if al_eq(a, b) {
        true
    } else if (al_eq(a, sym("top")) || al_eq(b, sym("top"))) {
        None
    } else if (!(a.len() == b.len())) {
        None
    } else {
        xa_be_a64_acse_eq_keys(map_keys(a), a, b)
    }
}

/// Split AArch64 IR list `xs` into basic blocks `(vec-of (list insns-list succ-lbls ft-p))` + `lbl -> bid` map, or nil if `br`.
// local
fn xa_be_a64_acse_split(xs: Val, bid: i64, cur_rev: Val, lbl_m: Val, blks_rev: Val) -> Val {
    if xs.is_none() {
        let all = (if pairp(cur_rev) { cons(vec![reverse(cur_rev), None, None], blks_rev) } else { blks_rev });
        cons(xa_air_list_to_vec(reverse(all)), lbl_m)
    } else {
        let ins = head(xs);
        let op = head(ins);
        let r1 = tail(xs);
        if al_eq(op, sym("br")) {
            None
        } else if al_eq(op, sym("lbl")) {
            if cur_rev.is_none() {
                xa_be_a64_acse_split(r1, bid, vec![ins], map_put(lbl_m, head(tail(ins)), bid), blks_rev)
            } else {
                let nb = al_wrap((bid + 1));
                xa_be_a64_acse_split(r1, nb, vec![ins], map_put(lbl_m, head(tail(ins)), nb), cons(vec![reverse(cur_rev), None, true], blks_rev))
            }
        } else if (al_eq(op, sym("b")) || al_eq(op, sym("b-far"))) {
            xa_be_a64_acse_split(r1, al_wrap((bid + 1)), None, lbl_m, cons(vec![reverse(cons(ins, cur_rev)), vec![head(tail(ins))], None], blks_rev))
        } else if (al_eq(op, sym("ret")) || al_eq(op, sym("brk"))) {
            xa_be_a64_acse_split(r1, al_wrap((bid + 1)), None, lbl_m, cons(vec![reverse(cons(ins, cur_rev)), None, None], blks_rev))
        } else if al_truthy(&({
            let tgt = xa_be_a64_lh_jmp_tgt(ins);
            (!tgt.is_none())
        })) {
            xa_be_a64_acse_split(r1, al_wrap((bid + 1)), None, lbl_m, cons(vec![reverse(cons(ins, cur_rev)), vec![xa_be_a64_lh_jmp_tgt(ins)], true], blks_rev))
        } else {
            xa_be_a64_acse_split(r1, bid, cons(ins, cur_rev), lbl_m, blks_rev)
        }
    }
}

/// Transfer one basic block's instruction list `insns` through available-expression map `vm`, returning `out-vm`.
// local
fn xa_be_a64_acse_xfer(insns: Val, vm: Val) -> Val {
    if insns.is_none() {
        vm
    } else {
        let ins = head(insns);
        let op = head(ins);
        let r1 = tail(insns);
        if (al_eq(op, sym("bl")) || al_eq(op, sym("blr")) || al_eq(op, sym("svc"))) {
            xa_be_a64_acse_xfer(r1, HashMap::new())
        } else if al_truthy(&({
            let e = xa_be_a64_vcse_expr(ins);
            (!e.is_none())
        })) {
            let e = xa_be_a64_vcse_expr(ins);
            let d = nth(1, ins);
            if (vm.contains_key(d) && (vm.get(d) == e)) {
                xa_be_a64_acse_xfer(r1, vm)
            } else {
                xa_be_a64_acse_xfer(r1, map_put(xa_be_a64_vcse_kill(map_keys(vm), al_wrap((1 << (d & 63))), vm), d, e))
            }
        } else {
            let ud = xa_be_a64_peep_live_ud(ins, 0, 0, None);
            let dm0 = (ud >> 29);
            let dm = if (al_eq(op, sym("movk")) && (nth(1, ins) < 29)) {
                (dm0 | al_wrap((1 << (nth(1, ins) & 63))))
            } else {
                dm0
            };
            let vm1 = (if (ud == 536870911) { HashMap::new() } else { (if (dm == 0) { vm } else { xa_be_a64_vcse_kill(map_keys(vm), dm, vm) }) });
            xa_be_a64_acse_xfer(r1, vm1)
        }
    }
}

/// Propagate `out-vm` across a basic-block boundary into `tbid`, stripping `x16`/`x17` (AArch64 veneer/A-CSP discipline).
// local
fn xa_be_a64_acse_prop_edge(tbid: i64, nb: i64, out_vm: Val, in_m: Val, chg: Val) -> Val {
    if ((tbid < 0) || (tbid >= nb)) {
        cons(chg, in_m)
    } else {
        let safe_vm = if (out_vm.len() == 0) {
            out_vm
        } else {
            xa_be_a64_vcse_kill(map_keys(out_vm), 196608, out_vm)
        };
        let old = (if in_m.contains_key(tbid) { in_m.get(tbid) } else { sym("top") });
        let nw = xa_be_a64_acse_meet(old, safe_vm);
        if al_truthy(&(xa_be_a64_acse_state_eq_p(old, nw))) {
            cons(chg, in_m)
        } else {
            cons(true, map_put(in_m, tbid, nw))
        }
    }
}

/// One forward sweep of Kildall available-expression dataflow over `bvec[0..nb)`.
// local
fn xa_be_a64_acse_sweep(bvec: Val, i: i64, nb: i64, lbl_m: Val, in_m: Val, chg: Val) -> Val {
    if (i >= nb) {
        cons(chg, in_m)
    } else {
        let st = (if in_m.contains_key(i) { in_m.get(i) } else { sym("top") });
        if al_eq(st, sym("top")) {
            xa_be_a64_acse_sweep(bvec, al_wrap((i + 1)), nb, lbl_m, in_m, chg)
        } else {
            let blk = al_vec_ref(bvec, i);
            let out_vm = xa_be_a64_acse_xfer(nth(0, blk), st);
            let succs = nth(1, blk);
            let ft_p = nth(2, blk);
            let r1 = if (pairp(succs) && lbl_m.contains_key(head(succs))) {
                xa_be_a64_acse_prop_edge(lbl_m.get(head(succs)), nb, out_vm, in_m, chg)
            } else {
                cons(chg, in_m)
            };
            let r2 = if al_truthy(&(ft_p)) {
                xa_be_a64_acse_prop_edge(al_wrap((i + 1)), nb, out_vm, tail(r1), head(r1))
            } else {
                r1
            };
            xa_be_a64_acse_sweep(bvec, al_wrap((i + 1)), nb, lbl_m, tail(r2), head(r2))
        }
    }
}

/// Iterate available-expression dataflow to exact fixpoint (`<= rem` sweeps), returning `in-m` or nil if unconverged.
// local
fn xa_be_a64_acse_solve(bvec: Val, nb: i64, lbl_m: Val, in_m: Val, rem: i64) -> Val {
    if (rem <= 0) {
        None
    } else {
        let r = xa_be_a64_acse_sweep(bvec, 0, nb, lbl_m, in_m, None);
        if (!al_truthy(&(head(r)))) {
            tail(r)
        } else {
            xa_be_a64_acse_solve(bvec, nb, lbl_m, tail(r), al_wrap((rem - 1)))
        }
    }
}

/// Rewrite one basic block using converged entry available-expression map `vm`, appending reversed output onto `acc`.
// local
fn xa_be_a64_acse_rw_blk(insns: Val, vm: Val, acc: Val) -> Val {
    if insns.is_none() {
        acc
    } else {
        let ins = head(insns);
        let op = head(ins);
        let r1 = tail(insns);
        if (al_eq(op, sym("bl")) || al_eq(op, sym("blr")) || al_eq(op, sym("svc"))) {
            xa_be_a64_acse_rw_blk(r1, HashMap::new(), cons(ins, acc))
        } else if al_truthy(&({
            let e = xa_be_a64_vcse_expr(ins);
            (!e.is_none())
        })) {
            let e = xa_be_a64_vcse_expr(ins);
            let d = nth(1, ins);
            if (vm.contains_key(d) && (vm.get(d) == e)) {
                xa_be_a64_acse_rw_blk(r1, vm, acc)
            } else {
                xa_be_a64_acse_rw_blk(r1, map_put(xa_be_a64_vcse_kill(map_keys(vm), al_wrap((1 << (d & 63))), vm), d, e), cons(ins, acc))
            }
        } else if al_truthy(&({
            let bf = xa_be_a64_vcse_bm_fold(ins, vm);
            (!bf.is_none())
        })) {
            let bf = xa_be_a64_vcse_bm_fold(ins, vm);
            let dm = (xa_be_a64_peep_live_ud(bf, 0, 0, None) >> 29);
            let vm1 = (if (dm == 0) { vm } else { xa_be_a64_vcse_kill(map_keys(vm), dm, vm) });
            xa_be_a64_acse_rw_blk(r1, vm1, cons(bf, acc))
        } else {
            let ud = xa_be_a64_peep_live_ud(ins, 0, 0, None);
            let dm0 = (ud >> 29);
            let dm = if (al_eq(op, sym("movk")) && (nth(1, ins) < 29)) {
                (dm0 | al_wrap((1 << (nth(1, ins) & 63))))
            } else {
                dm0
            };
            let vm1 = (if (ud == 536870911) { HashMap::new() } else { (if (dm == 0) { vm } else { xa_be_a64_vcse_kill(map_keys(vm), dm, vm) }) });
            xa_be_a64_acse_rw_blk(r1, vm1, cons(ins, acc))
        }
    }
}

/// Emit rewritten IR across all blocks `bvec[0..nb)` using converged `in-m`.
// local
fn xa_be_a64_acse_rw_all(bvec: Val, i: i64, nb: i64, in_m: Val, acc: Val) -> Val {
    if (i >= nb) {
        reverse(acc)
    } else {
        let blk = al_vec_ref(bvec, i);
        let st = (if in_m.contains_key(i) { in_m.get(i) } else { sym("top") });
        let vm = (if al_eq(st, sym("top")) { HashMap::new() } else { st });
        xa_be_a64_acse_rw_all(bvec, al_wrap((i + 1)), nb, in_m, xa_be_a64_acse_rw_blk(nth(0, blk), vm, acc))
    }
}

/// Seed `in-m` with empty `(map)` for every local label whose address is taken via `adr-lbl`/`adr-lbl-add` (e.g. catch handlers).
// local
fn xa_be_a64_acse_seed_adr(xs: Val, lbl_m: Val, in_m: Val) -> Val {
    if xs.is_none() {
        in_m
    } else {
        let ins = head(xs);
        let op = head(ins);
        let in1 = if ((al_eq(op, sym("adr-lbl")) || al_eq(op, sym("adr-lbl-add"))) &&
                lbl_m.contains_key(nth(2, ins))) {
            map_put(in_m, lbl_m.get(nth(2, ins)), HashMap::new())
        } else {
            in_m
        };
        xa_be_a64_acse_seed_adr(tail(xs), lbl_m, in1)
    }
}

/// CFG-wide Kildall available-expression CSE (`add-i`/`sub-i`/`movz`/`orr-bm`/`sbfm`/`ubfm`) + bitmask immediate folding.
/// Eliminates redundant `add x16, base, #disp` across negative-index cold diamonds and loops, failing closed if unconverged.
pub fn xa_be_a64_pp_val_cse(xs: Val) -> Val {
    let sp = xa_be_a64_acse_split(xs, 0, None, HashMap::new(), None);
    if sp.is_none() {
        xs
    } else {
        let bvec = head(sp);
        let lbl_m = tail(sp);
        let nb = bvec.len();
        if ((nb == 0) || (nb > 800)) {
            xs
        } else {
            let in0 = xa_be_a64_acse_seed_adr(xs, lbl_m, map_put(HashMap::new(), 0, HashMap::new()));
            let in_m = xa_be_a64_acse_solve(bvec, nb, lbl_m, in0, 8);
            if in_m.is_none() {
                xs
            } else {
                xa_be_a64_acse_rw_all(bvec, 0, nb, in_m, None)
            }
        }
    }
}

/// Collect referenced branch/address-target labels into a map, or return `nil` if indirect `br` exists.
// local
fn xa_be_a64_pp_ref_lbls(xs: Val, m: Val) -> Val {
    if xs.is_none() {
        m
    } else {
        let ins = head(xs);
        let op = head(ins);
        if al_eq(op, sym("br")) {
            None
        } else {
            let tgt = {
                let __xar_case_k = op;
                if __xar_case_k == sym("b") || __xar_case_k == sym("b-far") {
                    head(tail(ins))
                } else if __xar_case_k == sym("adr-lbl") || __xar_case_k == sym("adr-lbl-add") || __xar_case_k == sym("adr-ldr-x") {
                    nth(2, ins)
                } else if __xar_case_k == sym("adr-str-x") {
                    nth(3, ins)
                } else {
                    xa_be_a64_lh_jmp_tgt(ins)
                }
            };
            xa_be_a64_pp_ref_lbls(tail(xs), (if tgt.is_none() { m } else { map_put(m, tgt, true) }))
        }
    }
}

/// Delete every `[x29, off]` entry in `fm` whose current mapped register equals `r`.
// local
fn xa_be_a64_fp_kill_offs(offs: Val, r: i64, fm: Val) -> Val {
    if offs.is_none() {
        fm
    } else {
        let o = head(offs);
        let cur = fm.get(o);
        xa_be_a64_fp_kill_offs(tail(offs), r, (if (numberp(cur) && (cur == r)) { map_del(fm, o) } else { fm }))
    }
}

/// Remove all `[x29, off] -> r` entries from state `st` (`st[0..28]` reverse lists, `st[29]` forward map) in O(k).
// local
// !unique: st: !vec, -> !vec
fn xa_be_a64_fp_kill_reg(r: i64, st: Vec<Val>) -> Vec<Val> {
    let offs = al_vec_ref(st, r);
    if offs.is_none() {
        st
    } else {
        let fm1 = xa_be_a64_fp_kill_offs(offs, r, st[29]);
        vec_set(vec_set(st, r, None), 29, fm1)
    }
}

/// Kill all `[x29, off] -> reg` entries whose reg bit is set in `mask`, clearing only matching reverse buckets.
// local
// !unique: st: !vec, -> !vec
fn xa_be_a64_fp_kill_mask(mask: i64, r: i64, st: Vec<Val>) -> Vec<Val> {
    if (mask == 0) {
        st
    } else if ((mask & 1) == 0) {
        xa_be_a64_fp_kill_mask((mask >> 1), al_wrap((r + 1)), st)
    } else {
        xa_be_a64_fp_kill_mask((mask >> 1), al_wrap((r + 1)), xa_be_a64_fp_kill_reg(r, st))
    }
}

/// Reset active reverse-index buckets indicated by `mask` and clear forward map `st[29]` in place.
// local
// !unique: st: !vec, -> !vec
fn xa_be_a64_fp_clear_st(mask: i64, r: i64, st: Vec<Val>) -> Vec<Val> {
    if (mask == 0) {
        if (st[29].len() == 0) {
            st
        } else {
            vec_set(st, 29, HashMap::new())
        }
    } else if ((mask & 1) == 0) {
        xa_be_a64_fp_clear_st((mask >> 1), al_wrap((r + 1)), st)
    } else {
        xa_be_a64_fp_clear_st((mask >> 1), al_wrap((r + 1)), vec_set(st, r, None))
    }
}

/// Record `[x29, off] -> r` in forward map `st[29]` and reverse bucket `st[r]` unless already mapped to `r`.
// local
// !unique: st: !vec, -> !vec
fn xa_be_a64_fp_put(off: i64, r: i64, st: Vec<Val>) -> Vec<Val> {
    let fm = st[29];
    let cur = fm.get(off);
    if (numberp(cur) && (cur == r)) {
        st
    } else {
        let offs = al_vec_ref(st, r);
        vec_set(vec_set(st, r, cons(off, offs)), 29, map_put(fm, off, r))
    }
}

/// Delete `[x29, off]` from forward map `st[29]` (stale reverse entries self-clean on register kill).
// local
// !unique: st: !vec, -> !vec
fn xa_be_a64_fp_del(off: i64, st: Vec<Val>) -> Vec<Val> {
    let fm = st[29];
    if fm.contains_key(off) {
        vec_set(st, 29, map_del(fm, off))
    } else {
        st
    }
}

/// Intra-block `[x29, off]` spill/root slot reload forwarding across conditional branches and unreferenced labels (`safe-min <= off < -8`).
// local
// !unique: st: !vec
fn xa_be_a64_pp_fwd_fp_loop(xs: Val, refl: Val, safe_min: Val, st: Vec<Val>, rm_mask: i64, acc: Val, chg: Val) -> Val {
    if xs.is_none() {
        if al_truthy(&(chg)) {
            reverse(acc)
        } else {
            None
        }
    } else {
        let ins = head(xs);
        let op = head(ins);
        let r1 = tail(xs);
        if (al_eq(op, sym("lbl")) && (!refl.is_none()) && (!refl.contains_key(head(tail(ins))))) {
            xa_be_a64_pp_fwd_fp_loop(r1, refl, safe_min, st, rm_mask, cons(ins, acc), chg)
        } else if (al_eq(op, sym("lbl")) ||
            al_eq(op, sym("bl")) ||
            al_eq(op, sym("blr")) ||
            al_eq(op, sym("svc")) ||
            al_eq(op, sym("b")) ||
            al_eq(op, sym("b-far")) ||
            al_eq(op, sym("ret")) ||
            al_eq(op, sym("br")) ||
            al_eq(op, sym("brk"))) {
            xa_be_a64_pp_fwd_fp_loop(r1, refl, safe_min, xa_be_a64_fp_clear_st(rm_mask, 0, st), 0, cons(ins, acc), chg)
        } else if ((al_eq(op, sym("ldur-x")) || al_eq(op, sym("ldr-x"))) &&
            (nth(2, ins) == 29) &&
            (nth(3, ins) >= safe_min) &&
            (nth(3, ins) < -8) &&
            (nth(1, ins) < 29)) {
            let rd = nth(1, ins);
            let off = nth(3, ins);
            let fm = st[29];
            let hit = (if fm.contains_key(off) { fm.get(off) } else { -1 });
            if (hit == rd) {
                xa_be_a64_pp_fwd_fp_loop(r1, refl, safe_min, st, rm_mask, acc, true)
            } else if (hit >= 0) {
                let bit = al_wrap((1 << (rd & 63)));
                let st1: Vec<Val> = (if ((rm_mask & bit) == 0) { st } else { xa_be_a64_fp_kill_reg(rd, st) }); // !unique
                let rm1 = (rm_mask & (-1 ^ bit));
                xa_be_a64_pp_fwd_fp_loop(r1, refl, safe_min, st1, rm1, cons(vec![sym("mov-rr"), rd, hit], acc), true)
            } else {
                let bit = al_wrap((1 << (rd & 63)));
                let st1: Vec<Val> = (if ((rm_mask & bit) == 0) { st } else { xa_be_a64_fp_kill_reg(rd, st) }); // !unique
                let rm1 = (rm_mask & (-1 ^ bit));
                let keep = ((!(rd == 16)) && (!(rd == 17)));
                xa_be_a64_pp_fwd_fp_loop(r1, refl, safe_min, (if al_truthy(&(keep)) { xa_be_a64_fp_put(off, rd, st1) } else { st1 }), (if al_truthy(&(keep)) { (rm1 | bit) } else { rm1 }), cons(ins, acc), chg)
            }
        } else if ((al_eq(op, sym("stur-x")) || al_eq(op, sym("str-x"))) && (nth(2, ins) == 29)) {
            let rv = nth(1, ins);
            let off = nth(3, ins);
            if (!((off & 7) == 0)) {
                xa_be_a64_pp_fwd_fp_loop(r1, refl, safe_min, xa_be_a64_fp_clear_st(rm_mask, 0, st), 0, cons(ins, acc), chg)
            } else {
                let st1: Vec<Val> = xa_be_a64_fp_del(off, st); // !unique
                let ok = ((off >= safe_min) && ((off < -8) && ((rv < 29) && ((!(rv == 16)) && (!(rv == 17))))));
                xa_be_a64_pp_fwd_fp_loop(r1, refl, safe_min, (if al_truthy(&(ok)) { xa_be_a64_fp_put(off, rv, st1) } else { st1 }), (if al_truthy(&(ok)) { (rm_mask | al_wrap((1 << (rv & 63)))) } else { rm_mask }), cons(ins, acc), chg)
            }
        } else if (al_eq(op, sym("stp-off")) && (nth(3, ins) == 29)) {
            let rt1 = nth(1, ins);
            let rt2 = nth(2, ins);
            let o1 = al_wrap((nth(4, ins) * 8));
            let o2 = al_wrap((o1 + 8));
            let st1: Vec<Val> = xa_be_a64_fp_del(o2, xa_be_a64_fp_del(o1, st)); // !unique
            let ok1 = ((o1 >= safe_min) && ((o1 < -8) && ((rt1 < 29) && ((!(rt1 == 16)) && (!(rt1 == 17))))));
            let ok2 = ((o2 >= safe_min) && ((o2 < -8) && ((rt2 < 29) && ((!(rt2 == 16)) && (!(rt2 == 17))))));
            let st2: Vec<Val> = (if al_truthy(&(ok1)) { xa_be_a64_fp_put(o1, rt1, st1) } else { st1 }); // !unique
            let rm2 = (if al_truthy(&(ok1)) { (rm_mask | al_wrap((1 << (rt1 & 63)))) } else { rm_mask });
            xa_be_a64_pp_fwd_fp_loop(r1, refl, safe_min, (if al_truthy(&(ok2)) { xa_be_a64_fp_put(o2, rt2, st2) } else { st2 }), (if al_truthy(&(ok2)) { (rm2 | al_wrap((1 << (rt2 & 63)))) } else { rm2 }), cons(ins, acc), chg)
        } else if (al_eq(op, sym("ldp-off")) && (nth(3, ins) == 29)) {
            let rt1 = nth(1, ins);
            let rt2 = nth(2, ins);
            let o1 = al_wrap((nth(4, ins) * 8));
            let o2 = al_wrap((o1 + 8));
            let dm = ((if (rt1 < 29) { al_wrap((1 << (rt1 & 63))) } else { 0 }) | (if (rt2 < 29) { al_wrap((1 << (rt2 & 63))) } else { 0 }));
            let clr = ((rt1 == 29) || (rt2 == 29));
            let hit = (if al_truthy(&(clr)) { 0 } else { (rm_mask & dm) });
            let st1: Vec<Val> = (if al_truthy(&(clr)) { xa_be_a64_fp_clear_st(rm_mask, 0, st) } else { (if (hit == 0) { st } else { xa_be_a64_fp_kill_mask(hit, 0, st) }) }); // !unique
            let rm1 = (if al_truthy(&(clr)) { 0 } else { (rm_mask & (-1 ^ hit)) });
            let ok1 = ((o1 >= safe_min) && ((o1 < -8) && ((rt1 < 29) && ((!(rt1 == 16)) && (!(rt1 == 17))))));
            let ok2 = ((o2 >= safe_min) && ((o2 < -8) && ((rt2 < 29) && ((!(rt2 == 16)) && (!(rt2 == 17))))));
            let st2: Vec<Val> = (if al_truthy(&(ok1)) { xa_be_a64_fp_put(o1, rt1, st1) } else { st1 }); // !unique
            let rm2 = (if al_truthy(&(ok1)) { (rm1 | al_wrap((1 << (rt1 & 63)))) } else { rm1 });
            xa_be_a64_pp_fwd_fp_loop(r1, refl, safe_min, (if al_truthy(&(ok2)) { xa_be_a64_fp_put(o2, rt2, st2) } else { st2 }), (if al_truthy(&(ok2)) { (rm2 | al_wrap((1 << (rt2 & 63)))) } else { rm2 }), cons(ins, acc), chg)
        } else if (rm_mask == 0) {
            xa_be_a64_pp_fwd_fp_loop(r1, refl, safe_min, st, 0, cons(ins, acc), chg)
        } else if ((al_truthy(&({
                    let __xar_case_k = op;
                    if __xar_case_k == sym("stur-x") || __xar_case_k == sym("str-x") || __xar_case_k == sym("stur-w") || __xar_case_k == sym("str-w") || __xar_case_k == sym("stur-h") || __xar_case_k == sym("str-h") || __xar_case_k == sym("stur-b") || __xar_case_k == sym("str-b") || __xar_case_k == sym("stur-d") || __xar_case_k == sym("str-d") || __xar_case_k == sym("stur-s") || __xar_case_k == sym("str-s") || __xar_case_k == sym("stur-q") || __xar_case_k == sym("str-q") || __xar_case_k == sym("str-rx") || __xar_case_k == sym("str-rw") || __xar_case_k == sym("str-rh") || __xar_case_k == sym("str-rb") || __xar_case_k == sym("str-rd") || __xar_case_k == sym("str-rs") || __xar_case_k == sym("str-rq") || __xar_case_k == sym("stlr-x") || __xar_case_k == sym("stlr-w") || __xar_case_k == sym("stlr-h") || __xar_case_k == sym("stlr-b") {
                        true
                    } else {
                        None
                    }
                })) &&
                ((nth(2, ins) == 29) || (nth(2, ins) == 31))) ||
            (al_truthy(&({
                    let __xar_case_k = op;
                    if __xar_case_k == sym("stp-off") || __xar_case_k == sym("stp-d-off") || __xar_case_k == sym("stp-q-off") || __xar_case_k == sym("stp-pre") || __xar_case_k == sym("ldp-post") {
                        true
                    } else {
                        None
                    }
                })) &&
                ((nth(3, ins) == 29) || (nth(3, ins) == 31))) ||
            al_truthy(&({
                let __xar_case_k = op;
                if __xar_case_k == sym("stlxr-x") || __xar_case_k == sym("stlxr-w") || __xar_case_k == sym("stlxr-h") || __xar_case_k == sym("stlxr-b") || __xar_case_k == sym("casal-x") || __xar_case_k == sym("casal-w") || __xar_case_k == sym("casal-h") || __xar_case_k == sym("casal-b") || __xar_case_k == sym("ldaddal-x") || __xar_case_k == sym("ldaddal-w") || __xar_case_k == sym("ldaddal-h") || __xar_case_k == sym("ldaddal-b") || __xar_case_k == sym("swpal-x") || __xar_case_k == sym("swpal-w") || __xar_case_k == sym("swpal-h") || __xar_case_k == sym("swpal-b") || __xar_case_k == sym("ldsetal-x") || __xar_case_k == sym("ldsetal-w") || __xar_case_k == sym("ldclral-x") || __xar_case_k == sym("ldclral-w") || __xar_case_k == sym("adr-str-x") {
                    true
                } else {
                    None
                }
            }))) {
            xa_be_a64_pp_fwd_fp_loop(r1, refl, safe_min, xa_be_a64_fp_clear_st(rm_mask, 0, st), 0, cons(ins, acc), chg)
        } else {
            let ud = xa_be_a64_peep_live_ud(ins, 0, 0, None);
            let dm0 = (ud >> 29);
            let dm = if (al_eq(op, sym("movk")) && (nth(1, ins) < 29)) {
                (dm0 | al_wrap((1 << (nth(1, ins) & 63))))
            } else {
                dm0
            };
            let clr = if (ud == 536870911) {
                true
            } else {
                if al_truthy(&((if al_eq(op, sym("movk")) { true } else { xa_be_a64_peep_single_gpr_def_p(op) }))) {
                    (nth(1, ins) == 29)
                } else {
                    None
                }
            };
            let hit = (if al_truthy(&(clr)) { 0 } else { (rm_mask & dm) });
            let st1: Vec<Val> = (if al_truthy(&(clr)) { xa_be_a64_fp_clear_st(rm_mask, 0, st) } else { (if (hit == 0) { st } else { xa_be_a64_fp_kill_mask(hit, 0, st) }) }); // !unique
            let rm1 = (if al_truthy(&(clr)) { 0 } else { (rm_mask & (-1 ^ hit)) });
            xa_be_a64_pp_fwd_fp_loop(r1, refl, safe_min, st1, rm1, cons(ins, acc), chg)
        }
    }
}

/// Run intra-block `[x29, off]` frame reload forwarding when `safe-min < -8` (returns `xs` eq-identical if unchanged).
pub fn xa_be_a64_pp_fwd_fp_reloads(xs: Val, safe_min: Val) -> Val {
    if (safe_min >= -8) {
        xs
    } else {
        let r = xa_be_a64_pp_fwd_fp_loop(xs, xa_be_a64_pp_ref_lbls(xs, HashMap::new()), safe_min, vec_set(xa_air_mk_vec_fill(30, None), 29, HashMap::new()), 0, None, None);
        if r.is_none() {
            xs
        } else {
            r
        }
    }
}

/// True when `op` is an AArch64 register-offset load or store `(op rt rn rm sbit)`.
pub fn xa_be_a64_lh_regoff_op_p(op: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("ldr-rx") || __xar_case_k == sym("ldr-rw") || __xar_case_k == sym("ldrsw-rx") || __xar_case_k == sym("ldr-rh") || __xar_case_k == sym("ldrsh-rx") || __xar_case_k == sym("ldr-rb") || __xar_case_k == sym("ldrsb-rx") || __xar_case_k == sym("ldr-rd") || __xar_case_k == sym("ldr-rs") || __xar_case_k == sym("ldr-rq") || __xar_case_k == sym("str-rx") || __xar_case_k == sym("str-rw") || __xar_case_k == sym("str-rh") || __xar_case_k == sym("str-rb") || __xar_case_k == sym("str-rd") || __xar_case_k == sym("str-rs") || __xar_case_k == sym("str-rq") {
        true
    } else {
        None
    }
}

/// True when `op` is a register-offset store (reads `rt` as well as `rn` and `rm`).
pub fn xa_be_a64_lh_regoff_st_p(op: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("str-rx") || __xar_case_k == sym("str-rw") || __xar_case_k == sym("str-rh") || __xar_case_k == sym("str-rb") || __xar_case_k == sym("str-rd") || __xar_case_k == sym("str-rs") || __xar_case_k == sym("str-rq") {
        true
    } else {
        None
    }
}

/// Local jump target of any direct branch (`b`/`b-far` and every conditional or `-far` form), or nil.
/// Unlike `xa-be-a64-peep-br-tgt`, unconditional jumps count, so a cold path re-entering a loop is seen.
pub fn xa_be_a64_lh_jmp_tgt(ins: Val) -> Val {
    let __xar_case_k = head(ins);
    if __xar_case_k == sym("b") || __xar_case_k == sym("b-far") {
        head(tail(ins))
    } else if __xar_case_k == sym("bcond") || __xar_case_k == sym("bcond-far") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbnz") || __xar_case_k == sym("cbz-far") || __xar_case_k == sym("cbnz-far") {
        nth(2, ins)
    } else if __xar_case_k == sym("tbz") || __xar_case_k == sym("tbnz") || __xar_case_k == sym("tbz-far") || __xar_case_k == sym("tbnz-far") {
        nth(3, ins)
    } else {
        None
    }
}

/// Index labels (`lbl -> idx`) and jump target counts (`lbl -> count`) across IR vector `v`.
// local
fn xa_be_a64_lh_index(v: Val, i: i64, n: i64, lpos: Val, jcnt: Val) -> Val {
    if (i >= n) {
        cons(lpos, jcnt)
    } else {
        let ins = al_vec_ref(v, i);
        let op = head(ins);
        if al_eq(op, sym("lbl")) {
            xa_be_a64_lh_index(v, al_wrap((i + 1)), n, map_put(lpos, head(tail(ins)), i), jcnt)
        } else {
            let tgt = xa_be_a64_lh_jmp_tgt(ins);
            if (!tgt.is_none()) {
                xa_be_a64_lh_index(v, al_wrap((i + 1)), n, lpos, map_put(jcnt, tgt, al_wrap(((if jcnt.contains_key(tgt) { jcnt.get(tgt) } else { 0 }) + 1))))
            } else {
                xa_be_a64_lh_index(v, al_wrap((i + 1)), n, lpos, jcnt)
            }
        }
    }
}

/// Return live-in GPR bitmask at label `lbl` using `lbl-m` and `lin-m` (dense `i64-vec` or map), failing closed to all-live.
pub fn xa_be_a64_lh_live_at(lbl: Val, lbl_m: Val, lin_m: Val) -> Val {
    if (!lbl_m.contains_key(lbl)) {
        536870911
    } else {
        let bid = lbl_m.get(lbl);
        if (!mapp(lin_m)) {
            if ((bid >= 0) && (bid < lin_m.len())) {
                al_vec_ref(lin_m, bid)
            } else {
                536870911
            }
        } else if lin_m.contains_key(bid) {
            lin_m.get(bid)
        } else {
            536870911
        }
    }
}

/// Public entry to `xa-be-a64-lh-index` for cold-diamond segment base hoisting.
pub fn xa_be_a64_lh_index_pub(v: Val, i: Val, n: Val, lpos: Val, jcnt: Val) -> Val {
    xa_be_a64_lh_index(v, i, n, lpos, jcnt)
}

/// Partition `[h..be]` into basic blocks and return `(cons p2b cyc-blks)` where `cyc-blks` is the set of block ids
/// in `[h..be]` that can reach any branch targeting `hlbl`, or nil if `[h..be]` exceeds 64 blocks.
// local
fn xa_be_a64_lh_split_slice(v: Val, i: i64, be: i64, bid: i64, bstart: i64, p2b: Val, bends: Val) -> Val {
    if (bid > 64) {
        None
    } else if (i > be) {
        if (bstart <= be) {
            cons(p2b, map_put(bends, bid, cons(bstart, be)))
        } else {
            cons(p2b, bends)
        }
    } else {
        let op = head(al_vec_ref(v, i));
        let is_lbl = al_eq(op, sym("lbl"));
        let is_end = {
            let __xar_case_k = op;
            if __xar_case_k == sym("b") || __xar_case_k == sym("b-far") || __xar_case_k == sym("bcond") || __xar_case_k == sym("bcond-far") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbz-far") || __xar_case_k == sym("cbnz") || __xar_case_k == sym("cbnz-far") || __xar_case_k == sym("tbz") || __xar_case_k == sym("tbz-far") || __xar_case_k == sym("tbnz") || __xar_case_k == sym("tbnz-far") || __xar_case_k == sym("ret") || __xar_case_k == sym("br") || __xar_case_k == sym("brk") {
                true
            } else {
                None
            }
        };
        if (al_truthy(&(is_lbl)) && (i > bstart)) {
            xa_be_a64_lh_split_slice(v, i, be, al_wrap((bid + 1)), i, p2b, map_put(bends, bid, cons(bstart, al_wrap((i - 1)))))
        } else if al_truthy(&(is_end)) {
            xa_be_a64_lh_split_slice(v, al_wrap((i + 1)), be, al_wrap((bid + 1)), al_wrap((i + 1)), map_put(p2b, i, bid), map_put(bends, bid, cons(bstart, i)))
        } else {
            xa_be_a64_lh_split_slice(v, al_wrap((i + 1)), be, bid, bstart, map_put(p2b, i, bid), bends)
        }
    }
}

/// Build reverse intra-slice CFG edges `preds-m` (`tbid -> list of pred bids`) and seed worklist of blocks targeting `hlbl`.
// local
fn xa_be_a64_lh_slice_preds(v: Val, bid: i64, nb: i64, h: i64, be: i64, hlbl: Val, lpos: Val, p2b: Val, bends: Val, preds_m: Val, wl: Val) -> Val {
    if (bid >= nb) {
        cons(preds_m, wl)
    } else {
        let rg = bends.get(bid);
        let e = tail(rg);
        let ins = al_vec_ref(v, e);
        let op = head(ins);
        let uncond = {
            let __xar_case_k = op;
            if __xar_case_k == sym("b") || __xar_case_k == sym("b-far") || __xar_case_k == sym("ret") || __xar_case_k == sym("br") || __xar_case_k == sym("brk") {
                true
            } else {
                None
            }
        };
        let p1 = if ((!al_truthy(&(uncond))) && (al_wrap((bid + 1)) < nb)) {
            map_put(preds_m, al_wrap((bid + 1)), cons(
                bid,
                (if preds_m.contains_key(al_wrap((bid + 1))) { preds_m.get(al_wrap((bid + 1))) } else { None })
            ))
        } else {
            preds_m
        };
        let tgt = xa_be_a64_lh_jmp_tgt(ins);
        let tpos = (if ((!tgt.is_none()) && lpos.contains_key(tgt)) { lpos.get(tgt) } else { -1 });
        let in_t = ((tpos >= h) && (tpos <= be));
        let p2 = if al_truthy(&(in_t)) {
            {
                let tb = p2b.get(tpos);
                map_put(p1, tb, cons(bid, (if p1.contains_key(tb) { p1.get(tb) } else { None })))
            }
        } else {
            p1
        };
        let wl1 = (if (tgt == hlbl) { cons(bid, wl) } else { wl });
        xa_be_a64_lh_slice_preds(v, al_wrap((bid + 1)), nb, h, be, hlbl, lpos, p2b, bends, p2, wl1)
    }
}

/// Backward BFS over intra-slice predecessors returning set of block ids that can reach a backedge to `hlbl`.
// local
fn xa_be_a64_lh_cyc_bfs(wl: Val, preds_m: Val, seen: Val) -> Val {
    if wl.is_none() {
        seen
    } else {
        let b = head(wl);
        if seen.contains_key(b) {
            xa_be_a64_lh_cyc_bfs(tail(wl), preds_m, seen)
        } else {
            xa_be_a64_lh_cyc_bfs(xa_append_fast((if preds_m.contains_key(b) { preds_m.get(b) } else { None }), tail(wl)), preds_m, map_put(seen, b, true))
        }
    }
}

/// Compute `(cons p2b cyc-blks)` for `[h..be]` so early-exit-only `ret` blocks do not poison loop-cycle `def-m`.
// local
fn xa_be_a64_lh_cycle_info(v: Val, h: i64, be: i64, hlbl: Val, lpos: Val) -> Val {
    let sp = xa_be_a64_lh_split_slice(v, h, be, 0, h, HashMap::new(), HashMap::new());
    if sp.is_none() {
        None
    } else {
        let p2b = head(sp);
        let bends = tail(sp);
        let nb = bends.len();
        let pr = xa_be_a64_lh_slice_preds(v, 0, nb, h, be, hlbl, lpos, p2b, bends, HashMap::new(), None);
        cons(p2b, xa_be_a64_lh_cyc_bfs(tail(pr), head(pr), HashMap::new()))
    }
}

/// True when every label in `llist` receives 100% of its jumps from inside `[h..be]`, except optional `ex-lbl` which has +1.
// local
fn xa_be_a64_lh_entries_ok_p(llist: Val, jcnt: Val, in_jcnt: Val, ex_lbl: Val) -> Val {
    if llist.is_none() {
        true
    } else if al_truthy(&({
        let l = head(llist);
        let tot = (if jcnt.contains_key(l) { jcnt.get(l) } else { 0 });
        let in_ = (if in_jcnt.contains_key(l) { in_jcnt.get(l) } else { 0 });
        let want = (if ((!ex_lbl.is_none()) && (l == ex_lbl)) { al_wrap((in_ + 1)) } else { in_ });
        (tot == want)
    })) {
        xa_be_a64_lh_entries_ok_p(tail(llist), jcnt, in_jcnt, ex_lbl)
    } else {
        None
    }
}

/// Find the unique jump index in `xs` outside `[h..be]`, or -1.
// local
fn xa_be_a64_lh_find_out_jsrc(xs: Val, h: i64, be: i64, found: i64) -> Val {
    if xs.is_none() {
        found
    } else {
        let p = head(xs);
        if ((p >= h) && (p <= be)) {
            xa_be_a64_lh_find_out_jsrc(tail(xs), h, be, found)
        } else if (found >= 0) {
            -1
        } else {
            xa_be_a64_lh_find_out_jsrc(tail(xs), h, be, p)
        }
    }
}

/// Scan natural loop slice `v[h..be]`: verify call-free, allow early-exit `ret` blocks outside the cycle,
/// verify single-entry (fallthrough, rotated `b L_test`, single outside jump, or pure cold diamonds),
/// and return `(list def-m touch-m exit-live cands)` (using `all-def-m` whenever the cold-diamond fallback is taken).
// local
fn xa_be_a64_lh_scan_loop(v: Val, i: i64, h: i64, be: i64, n: i64, lpos: Val, jcnt: Val, jsrc: Val, lbl_m: Val, lin_m: Val, call_use_m: Val, single_ret_p: Val, raw_mv_p: Val, p2b: Val, cyc_m: Val, ex_lbl: Val, allow_cd: Val, def_m: i64, all_def_m: i64, tch_m: i64, ex_m: i64, in_jcnt: Val, llist: Val, cands: Val) -> Val {
    if (i > be) {
        if (!pairp(cands)) {
            None
        } else if al_truthy(&(xa_be_a64_lh_entries_ok_p(llist, jcnt, in_jcnt, ex_lbl))) {
            vec![def_m, tch_m, ex_m, cands]
        } else if al_truthy(&(allow_cd)) {
            let cd = xa_be_a64_lh_check_entries(v, llist, n, h, be, jcnt, jsrc, lbl_m, lin_m, 0, 0, 0);
            if cd.is_none() {
                None
            } else {
                vec![(all_def_m | nth(1, cd)), (tch_m | (nth(0, cd) | nth(1, cd))), (ex_m | nth(2, cd)), cands]
            }
        } else {
            None
        }
    } else {
        let ins = al_vec_ref(v, i);
        let op = head(ins);
        let in_cyc = cyc_m.contains_key(p2b.get(i));
        if al_truthy(&({
            let __xar_case_k = op;
            if __xar_case_k == sym("bl") || __xar_case_k == sym("blr") || __xar_case_k == sym("svc") || __xar_case_k == sym("brk") || __xar_case_k == sym("br") || __xar_case_k == sym("adr-lbl") || __xar_case_k == sym("adr-lbl-add") || __xar_case_k == sym("adr-ldr-x") || __xar_case_k == sym("adr-str-x") || __xar_case_k == sym("b-far") {
                true
            } else {
                None
            }
        })) {
            None
        } else if al_eq(op, sym("ret")) {
            if al_truthy(&(in_cyc)) {
                None
            } else {
                let rl = (if (al_truthy(&(single_ret_p)) && (!al_truthy(&(raw_mv_p)))) { 1 } else { 255 });
                xa_be_a64_lh_scan_loop(v, al_wrap((i + 1)), h, be, n, lpos, jcnt, jsrc, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, p2b, cyc_m, ex_lbl, allow_cd, def_m, all_def_m, tch_m, (ex_m | rl), in_jcnt, llist, cands)
            }
        } else {
            let ud = xa_be_a64_peep_live_ud(ins, 0, 0, None);
            let u = (ud & 536870911);
            let d0 = (ud >> 29);
            let d = if (al_eq(op, sym("movk")) && (nth(1, ins) < 29)) {
                (d0 | al_wrap((1 << (nth(1, ins) & 63))))
            } else {
                d0
            };
            if (ud == 536870911) {
                None
            } else {
                let dm1 = (if al_truthy(&(in_cyc)) { (def_m | d) } else { def_m });
                let adm1 = (all_def_m | d);
                let tm1 = (tch_m | (u | d));
                let ll1 = (if al_eq(op, sym("lbl")) { cons(head(tail(ins)), llist) } else { llist });
                let tgt = xa_be_a64_lh_jmp_tgt(ins);
                let tpos = (if ((!tgt.is_none()) && lpos.contains_key(tgt)) { lpos.get(tgt) } else { -1 });
                let in_tgt = ((tpos >= h) && (tpos <= be));
                let ij1 = if al_truthy(&(in_tgt)) {
                    map_put(in_jcnt, tgt, al_wrap(((if in_jcnt.contains_key(tgt) { in_jcnt.get(tgt) } else { 0 }) + 1)))
                } else {
                    in_jcnt
                };
                let ex1 = if ((!tgt.is_none()) && (!al_truthy(&(in_tgt)))) {
                    (ex_m | xa_be_a64_lh_live_at(tgt, lbl_m, lin_m))
                } else {
                    ex_m
                };
                let c1 = if (al_truthy(&(in_cyc)) &&
                        (al_eq(op, sym("add-i")) || al_eq(op, sym("sub-i"))) &&
                        (nth(1, ins) == 16) &&
                        (nth(2, ins) < 29) &&
                        (!(nth(2, ins) == 16)) &&
                        (!(nth(2, ins) == 17)) &&
                        (i < be) &&
                        al_truthy(&({
                            let nx = al_vec_ref(v, al_wrap((i + 1)));
                            if al_truthy(&(xa_be_a64_lh_regoff_op_p(head(nx)))) {
                                if (nth(2, nx) == 16) {
                                    if (!(nth(3, nx) == 16)) {
                                        if ((!al_truthy(&(xa_be_a64_lh_regoff_st_p(head(nx))))) || (!(nth(1, nx) == 16))) {
                                            al_or(
                                                if al_truthy(&({
                                                        let __xar_case_k = head(nx);
                                                        if __xar_case_k == sym("ldr-rx") || __xar_case_k == sym("ldr-rw") || __xar_case_k == sym("ldrsw-rx") || __xar_case_k == sym("ldr-rh") || __xar_case_k == sym("ldrsh-rx") || __xar_case_k == sym("ldr-rb") || __xar_case_k == sym("ldrsb-rx") {
                                                            true
                                                        } else {
                                                            None
                                                        }
                                                    })) {
                                                    (nth(1, nx) == 16)
                                                } else {
                                                    None
                                                },
                                                || {
                                                    let p2 = al_wrap((i + 2));
                                                    let e2 = (if (al_wrap((p2 + 130)) < n) { al_wrap((p2 + 130)) } else { n });
                                                    let t16 = xa_air_opt_lv_vec_to_list(v, p2, e2, None);
                                                    xa_be_a64_pp_dead_after_p(
                                                        16,
                                                        t16,
                                                        lbl_m,
                                                        lin_m,
                                                        call_use_m,
                                                        single_ret_p,
                                                        single_ret_p,
                                                        raw_mv_p,
                                                        128
                                                    )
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
                                }
                            } else {
                                None
                            }
                        }))) {
                    cons(vec![i, op, nth(2, ins), nth(3, ins)], cands)
                } else {
                    cands
                };
                xa_be_a64_lh_scan_loop(v, al_wrap((i + 1)), h, be, n, lpos, jcnt, jsrc, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, p2b, cyc_m, ex_lbl, allow_cd, dm1, adm1, tm1, ex1, ij1, ll1, c1)
            }
        }
    }
}

/// Build `(key -> reg)` and preheader insns for loop-invariant `(op base disp)` pairs using dead caller-saved GPRs.
// local
fn xa_be_a64_lh_assign(cands: Val, def_m: Val, h_lin: Val, busy_m: Val, tail_2: Val, jtail: Val, lbl_m: Val, lin_m: Val, call_use_m: Val, single_ret_p: Val, raw_mv_p: Val, r: i64, lim: i64, km: Val, pins: Val) -> Val {
    if (cands.is_none() || (lim <= 0) || (r >= 16)) {
        cons(km, reverse(pins))
    } else {
        let c = head(cands);
        let op = nth(1, c);
        let base = nth(2, c);
        let disp = nth(3, c);
        let k = concat((if al_eq(op, sym("add-i")) { "+" } else { "-" }), concat(base.to_string(), concat(":", disp.to_string())));
        if ((!((def_m & al_wrap((1 << (base & 63)))) == 0)) ||
            ((h_lin & al_wrap((1 << (base & 63)))) == 0) ||
            km.contains_key(k)) {
            xa_be_a64_lh_assign(tail(cands), def_m, h_lin, busy_m, tail_2, jtail, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, r, lim, km, pins)
        } else {
            let fr = xa_be_a64_lh_find_free(r, busy_m, tail_2, jtail, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p);
            if (fr < 0) {
                cons(km, reverse(pins))
            } else {
                xa_be_a64_lh_assign(tail(cands), def_m, h_lin, (busy_m | al_wrap((1 << (fr & 63)))), tail_2, jtail, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, al_wrap((fr + 1)), al_wrap((lim - 1)), map_put(km, k, fr), cons(vec![op, fr, base, disp], pins))
            }
        }
    }
}

/// Find next free caller-saved GPR `r in [r0..15]` not in `busy-m` and proven dead at loop fallthrough `tail` and `jtail`.
// local
fn xa_be_a64_lh_find_free(r: i64, busy_m: i64, tail_2: Val, jtail: Val, lbl_m: Val, lin_m: Val, call_use_m: Val, single_ret_p: Val, raw_mv_p: Val) -> Val {
    if (r >= 16) {
        -1
    } else if (((busy_m & al_wrap((1 << (r & 63)))) == 0) &&
        (tail_2.is_none() ||
            al_truthy(&(xa_be_a64_pp_dead_after_p(
                r,
                tail_2,
                lbl_m,
                lin_m,
                call_use_m,
                single_ret_p,
                single_ret_p,
                raw_mv_p,
                32
            )))) &&
        (jtail.is_none() ||
            al_truthy(&(xa_be_a64_pp_dead_after_p(
                r,
                jtail,
                lbl_m,
                lin_m,
                call_use_m,
                single_ret_p,
                single_ret_p,
                raw_mv_p,
                32
            ))))) {
        r
    } else {
        xa_be_a64_lh_find_free(al_wrap((r + 1)), busy_m, tail_2, jtail, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p)
    }
}

/// Record `(cand-pos -> hoisted-reg)` entries in `rw-m` for all candidates whose key was assigned in `km`.
// local
fn xa_be_a64_lh_record_rw(cands: Val, km: Val, rw_m: Val) -> Val {
    if cands.is_none() {
        rw_m
    } else {
        let c = head(cands);
        let k = concat((if al_eq(nth(1, c), sym("add-i")) { "+" } else { "-" }), concat((nth(2, c)).to_string(), concat(":", (nth(3, c)).to_string())));
        xa_be_a64_lh_record_rw(tail(cands), km, (if km.contains_key(k) { map_put(rw_m, nth(0, c), km.get(k)) } else { rw_m }))
    }
}

/// Classify loop entry shape for header `i` (`(lbl lbl)`) with backedge `be`: returns `(list ins-pos entry-lbl ex-lbl allow-cd jpos)` or nil.
// local
fn xa_be_a64_lh_entry_plan(v: Val, i: i64, be: i64, min_pos: i64, lbl: Val, lpos: Val, jsrc: Val) -> Val {
    let prev = al_vec_ref(v, al_wrap((i - 1)));
    let pop = head(prev);
    let prev_uncond = {
        let __xar_case_k = pop;
        if __xar_case_k == sym("b") || __xar_case_k == sym("b-far") || __xar_case_k == sym("ret") || __xar_case_k == sym("br") || __xar_case_k == sym("brk") {
            true
        } else {
            None
        }
    };
    if (!al_truthy(&(prev_uncond))) {
        vec![i, lbl, None, true, -1]
    } else if (al_eq(pop, sym("b")) &&
        lpos.contains_key(head(tail(prev))) &&
        al_truthy(&({
            let tp = lpos.get(head(tail(prev)));
            ((tp > i) && (tp <= be))
        })) &&
        (al_wrap((i - 1)) >= min_pos)) {
        vec![al_wrap((i - 1)), head(tail(prev)), head(tail(prev)), None, -1]
    } else {
        let jp = (if jsrc.contains_key(lbl) { xa_be_a64_lh_find_out_jsrc(jsrc.get(lbl), i, be, -1) } else { -1 });
        if ((jp >= min_pos) && (jp < i)) {
            vec![jp, lbl, lbl, None, jp]
        } else {
            None
        }
    }
}

/// Find the maximum backedge jump index `p > h` from pre-indexed jump source list `xs`, or -1 in O(deg(lbl)).
// local
fn xa_be_a64_lh_max_be(xs: Val, h: i64, best: i64) -> Val {
    if xs.is_none() {
        best
    } else {
        let p = head(xs);
        xa_be_a64_lh_max_be(tail(xs), h, (if ((p > h) && (p > best)) { p } else { best }))
    }
}

/// Walk AArch64 IR vector `v`, planning hoisted `(ins-pos -> pins)` and `(cand-pos -> reg)` rewrites for single-entry loops.
// local
fn xa_be_a64_lh_walk(v: Val, i: i64, n: i64, min_pos: i64, lpos: Val, jcnt: Val, jsrc: Val, lbl_m: Val, lin_m: Val, call_use_m: Val, single_ret_p: Val, raw_mv_p: Val, pre_m: Val, rw_m: Val) -> Val {
    if (i >= n) {
        cons(pre_m, rw_m)
    } else {
        let ins = al_vec_ref(v, i);
        let op = head(ins);
        if (al_eq(op, sym("lbl")) && (i > 0) && jcnt.contains_key(head(tail(ins)))) {
            let lbl = head(tail(ins));
            let be = (if jsrc.contains_key(lbl) { xa_be_a64_lh_max_be(jsrc.get(lbl), i, -1) } else { -1 });
            let ep = (if (be > i) { xa_be_a64_lh_entry_plan(v, i, be, min_pos, lbl, lpos, jsrc) } else { None });
            let ci = (if ep.is_none() { None } else { xa_be_a64_lh_cycle_info(v, i, be, lbl, lpos) });
            let sc = if ci.is_none() {
                None
            } else {
                xa_be_a64_lh_scan_loop(v, i, i, be, n, lpos, jcnt, jsrc, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, head(ci), tail(ci), nth(2, ep), nth(3, ep), 0, 0, 0, 0, HashMap::new(), None, None)
            };
            if sc.is_none() {
                xa_be_a64_lh_walk(v, al_wrap((i + 1)), n, min_pos, lpos, jcnt, jsrc, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, pre_m, rw_m)
            } else {
                let ins_pos = nth(0, ep);
                let entry_lbl = nth(1, ep);
                let jpos = nth(4, ep);
                let def_m = nth(0, sc);
                let tch_m = nth(1, sc);
                let ex_m = nth(2, sc);
                let cands = nth(3, sc);
                let h_lin = xa_be_a64_lh_live_at(entry_lbl, lbl_m, lin_m);
                let ju = if (jpos >= 0) {
                    (xa_be_a64_peep_live_ud(al_vec_ref(v, jpos), 0, 0, None) & 536870911)
                } else {
                    0
                };
                let busy_m = (h_lin | (tch_m | (ex_m | ju)));
                let ft_p = (!(al_eq(head(al_vec_ref(v, be)), sym("b"))));
                let tail_2 = if (al_truthy(&(ft_p)) && (al_wrap((be + 1)) < n)) {
                    xa_air_opt_lv_vec_to_list(
                        v,
                        al_wrap((be + 1)),
                        (if (al_wrap((be + 36)) < n) { al_wrap((be + 36)) } else { n }),
                        None
                    )
                } else {
                    None
                };
                let jtail = if ((jpos >= 0) && (!(al_eq(head(al_vec_ref(v, jpos)), sym("b")))) && (al_wrap((jpos + 1)) < n)) {
                    xa_air_opt_lv_vec_to_list(
                        v,
                        al_wrap((jpos + 1)),
                        (if (al_wrap((jpos + 36)) < n) { al_wrap((jpos + 36)) } else { n }),
                        None
                    )
                } else {
                    None
                };
                let as_ = xa_be_a64_lh_assign(reverse(cands), def_m, h_lin, busy_m, tail_2, jtail, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, 0, 4, HashMap::new(), None);
                let km = head(as_);
                let pins = tail(as_);
                if (pins.is_none() || pre_m.contains_key(ins_pos)) {
                    xa_be_a64_lh_walk(v, al_wrap((i + 1)), n, min_pos, lpos, jcnt, jsrc, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, pre_m, rw_m)
                } else {
                    xa_be_a64_lh_walk(v, al_wrap((be + 1)), n, al_wrap((be + 1)), lpos, jcnt, jsrc, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, map_put(pre_m, ins_pos, pins), xa_be_a64_lh_record_rw(cands, km, rw_m))
                }
            }
        } else {
            xa_be_a64_lh_walk(v, al_wrap((i + 1)), n, min_pos, lpos, jcnt, jsrc, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, pre_m, rw_m)
        }
    }
}

/// Emit rewritten AArch64 IR inserting hoisted `pre-m[i]` insns before `v[i]` and rewriting `rw-m[i]` loads/stores.
// local
fn xa_be_a64_lh_apply(v: Val, i: i64, n: i64, pre_m: Val, rw_m: Val, acc: Val) -> Val {
    if (i >= n) {
        reverse(acc)
    } else {
        let acc1 = (if pre_m.contains_key(i) { xa_rev_prepend(pre_m.get(i), acc) } else { acc });
        if (rw_m.contains_key(i) && (al_wrap((i + 1)) < n)) {
            let nx = al_vec_ref(v, al_wrap((i + 1)));
            xa_be_a64_lh_apply(v, al_wrap((i + 2)), n, pre_m, rw_m, cons(vec![head(nx), nth(1, nx), rw_m.get(i), nth(3, nx), nth(4, nx)], acc1))
        } else {
            xa_be_a64_lh_apply(v, al_wrap((i + 1)), n, pre_m, rw_m, cons(al_vec_ref(v, i), acc1))
        }
    }
}

/// Hoist loop-invariant `(add-i/sub-i 16 base disp)` out of call-free single-entry AArch64 loops into dead caller-saved GPRs.
pub fn xa_be_a64_pp_hoist_base_off(ir: Val, lbl_m: Val, lin_m: Val, call_use_m: Val, single_ret_p: Val, raw_mv_p: Val) -> Val {
    let v = xa_air_list_to_vec(ir);
    let n = v.len();
    if (n < 6) {
        ir
    } else {
        let ix = xa_be_a64_lh_index(v, 0, n, HashMap::new(), HashMap::new());
        let jsrc = xa_be_a64_cd_jsrc(v, 0, n, HashMap::new());
        let pl = xa_be_a64_lh_walk(v, 0, n, 0, head(ix), tail(ix), jsrc, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, HashMap::new(), HashMap::new());
        if (head(pl).len() == 0) {
            ir
        } else {
            xa_be_a64_lh_apply(v, 0, n, head(pl), tail(pl), None)
        }
    }
}

/// Scan call-free function `v[0..n)` for `(add-i/sub-i 16 base disp); (ldr/str-r* ... 16 ...)` on incoming arg `base < 8`.
/// Returns `(list tch-m first-def-m last-use-m cnt-m pos-m cands)` or nil if any non-trap call/indirect-branch exists.
// local
fn xa_be_a64_ab_scan(v: Val, i: i64, n: i64, lbl_m: Val, lin_m: Val, call_use_m: Val, single_ret_p: Val, raw_mv_p: Val, tch_m: i64, fdef: Val, luse: Val, cnt_m: Val, pos_m: Val, cands: Val) -> Val {
    if (i >= n) {
        if pairp(cands) {
            vec![tch_m, fdef, luse, cnt_m, pos_m, cands]
        } else {
            None
        }
    } else {
        let ins = al_vec_ref(v, i);
        let op = head(ins);
        if (al_eq(op, sym("blr")) ||
            al_eq(op, sym("svc")) ||
            al_eq(op, sym("br")) ||
            (al_eq(op, sym("bl")) && (!al_truthy(&(xa_be_a64_compact_exit_trap_p(head(tail(ins)))))))) {
            None
        } else {
            let ud = xa_be_a64_peep_live_ud(ins, 0, 0, None);
            let u = (ud & 536870911);
            let d0 = (ud >> 29);
            let d = if (al_eq(op, sym("movk")) && (nth(1, ins) < 29)) {
                (d0 | al_wrap((1 << (nth(1, ins) & 63))))
            } else {
                d0
            };
            if (ud == 536870911) {
                None
            } else {
                let tm1 = (tch_m | (u | d));
                let fd1 = xa_be_a64_ab_rec_fdef(0, d, i, fdef);
                let hit = if (al_eq(op, sym("add-i")) || al_eq(op, sym("sub-i"))) {
                    if (nth(1, ins) == 16) {
                        if (nth(2, ins) >= 0) {
                            if (nth(2, ins) < 8) {
                                if (al_wrap((i + 1)) < n) {
                                    if al_truthy(&({
                                            let nx = al_vec_ref(v, al_wrap((i + 1)));
                                            if al_truthy(&(xa_be_a64_lh_regoff_op_p(head(nx)))) {
                                                (
                                                    (nth(2, nx) == 16) &&
                                                    (
                                                        (!(nth(3, nx) == 16)) &&
                                                        ((!al_truthy(&(xa_be_a64_lh_regoff_st_p(head(nx))))) || (!(nth(1, nx) == 16)))
                                                    )
                                                )
                                            } else {
                                                None
                                            }
                                        })) {
                                        {
                                            let p2 = al_wrap((i + 2));
                                            let e2 = (if (al_wrap((p2 + 130)) < n) { al_wrap((p2 + 130)) } else { n });
                                            let t16 = xa_air_opt_lv_vec_to_list(v, p2, e2, None);
                                            xa_be_a64_pp_dead_after_p(
                                                16,
                                                t16,
                                                lbl_m,
                                                lin_m,
                                                call_use_m,
                                                single_ret_p,
                                                single_ret_p,
                                                raw_mv_p,
                                                128
                                            )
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
                let k = if al_truthy(&(hit)) {
                    concat((if al_eq(op, sym("add-i")) { "+" } else { "-" }), concat((nth(2, ins)).to_string(), concat(":", (nth(3, ins)).to_string())))
                } else {
                    None
                };
                let lu1 = (if al_truthy(&(hit)) { map_put(luse, nth(2, ins), i) } else { luse });
                let cm1 = if al_truthy(&(hit)) {
                    map_put(cnt_m, k, al_wrap(((if cnt_m.contains_key(k) { cnt_m.get(k) } else { 0 }) + 1)))
                } else {
                    cnt_m
                };
                let pm1 = (if al_truthy(&(hit)) { map_put(pos_m, i, k) } else { pos_m });
                let c1 = if (al_truthy(&(hit)) && (cm1.get(k) == 2)) {
                    cons(vec![k, op, nth(2, ins), nth(3, ins)], cands)
                } else {
                    cands
                };
                xa_be_a64_ab_scan(v, al_wrap((i + 1)), n, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, tm1, fd1, lu1, cm1, pm1, c1)
            }
        }
    }
}

/// Record first write index `i` for every arg register `0..7` present in def-mask `d`.
// local
fn xa_be_a64_ab_rec_fdef(r: i64, d: i64, i: i64, fdef: Val) -> Val {
    if (r >= 8) {
        fdef
    } else if ((!((d & al_wrap((1 << (r & 63)))) == 0)) && (!fdef.contains_key(r))) {
        xa_be_a64_ab_rec_fdef(al_wrap((r + 1)), d, i, map_put(fdef, r, i))
    } else {
        xa_be_a64_ab_rec_fdef(al_wrap((r + 1)), d, i, fdef)
    }
}

/// True when no branch at index `>= cut` in `v[cut..n)` targets any label at index `< cut`.
// local
fn xa_be_a64_ab_no_backedge_p(v: Val, i: i64, n: i64, cut: i64, lpos: Val) -> Val {
    if (i >= n) {
        true
    } else {
        let tgt = xa_be_a64_lh_jmp_tgt(al_vec_ref(v, i));
        if ((!tgt.is_none()) && lpos.contains_key(tgt) && (lpos.get(tgt) < cut)) {
            None
        } else {
            xa_be_a64_ab_no_backedge_p(v, al_wrap((i + 1)), n, cut, lpos)
        }
    }
}

/// Insertion index right after entry label (and optional 3-insn stack-check prologue), only for frameless entries.
// local
fn xa_be_a64_ab_ins_pos(v: Val, n: i64) -> Val {
    let p = (if ((n >= 5) &&
        al_eq(head(v[0]), sym("lbl")) &&
        al_eq(head(v[1]), sym("ldr-x")) &&
        (nth(1, v[1]) == 16) &&
        (nth(2, v[1]) == 28) &&
        al_eq(head(v[2]), sym("cmp-sp")) &&
        al_eq(head(v[3]), sym("bcond"))) { 4 } else { (if ((n >= 2) && al_eq(head(v[0]), sym("lbl"))) { 1 } else { -1 }) });
    if ((p >= 0) &&
        (!(al_eq(head(al_vec_ref(v, p)), sym("stp-pre")))) &&
        (!(al_eq(head(al_vec_ref(v, p)), sym("sub-i"))))) {
        p
    } else {
        -1
    }
}

/// Assign free AAPCS64 temporary GPRs `x9..x15` to repeated unmodified arg-base pairs `(op base disp)`.
// local
fn xa_be_a64_ab_assign(cands: Val, tch_m: i64, fdef: Val, luse: Val, v: Val, n: i64, lpos: Val, r: i64, km: Val, pins: Val) -> Val {
    if (cands.is_none() || (r >= 16)) {
        cons(km, reverse(pins))
    } else if (!((tch_m & al_wrap((1 << (r & 63)))) == 0)) {
        xa_be_a64_ab_assign(cands, tch_m, fdef, luse, v, n, lpos, al_wrap((r + 1)), km, pins)
    } else {
        let c = head(cands);
        let k = nth(0, c);
        let op = nth(1, c);
        let base = nth(2, c);
        let disp = nth(3, c);
        let fd = (if fdef.contains_key(base) { fdef.get(base) } else { n });
        let lu = (if luse.contains_key(base) { luse.get(base) } else { -1 });
        let ok = if (fd > lu) {
            (if (fd >= n) { true } else { xa_be_a64_ab_no_backedge_p(v, fd, n, fd, lpos) })
        } else {
            None
        };
        if (!al_truthy(&(ok))) {
            xa_be_a64_ab_assign(tail(cands), tch_m, fdef, luse, v, n, lpos, r, km, pins)
        } else {
            xa_be_a64_ab_assign(tail(cands), (tch_m | al_wrap((1 << (r & 63)))), fdef, luse, v, n, lpos, al_wrap((r + 1)), map_put(km, k, r), cons(vec![op, r, base, disp], pins))
        }
    }
}

/// Emit rewritten call-free function `v[0..n)` inserting hoisted `pins` at `ins-pos` and replacing `pos-m` uses.
// local
fn xa_be_a64_ab_emit(v: Val, i: i64, n: i64, ins_pos: i64, pins: Val, km: Val, pos_m: Val, acc: Val) -> Val {
    if (i >= n) {
        reverse(acc)
    } else {
        let a0 = (if (i == ins_pos) { xa_rev_prepend(pins, acc) } else { acc });
        if (pos_m.contains_key(i) && km.contains_key(pos_m.get(i)) && (al_wrap((i + 1)) < n)) {
            let nx = al_vec_ref(v, al_wrap((i + 1)));
            let rt = km.get(pos_m.get(i));
            xa_be_a64_ab_emit(v, al_wrap((i + 2)), n, ins_pos, pins, km, pos_m, cons(vec![head(nx), nth(1, nx), rt, nth(3, nx), nth(4, nx)], a0))
        } else {
            xa_be_a64_ab_emit(v, al_wrap((i + 1)), n, ins_pos, pins, km, pos_m, cons(al_vec_ref(v, i), a0))
        }
    }
}

/// Hoist repeated `add/sub x16, arg, #disp` in frameless call-free functions into unused caller-saved `x9..x15` (100% veneer-safe).
pub fn xa_be_a64_pp_hoist_arg_base(ir: Val, lbl_m: Val, lin_m: Val, call_use_m: Val, single_ret_p: Val, raw_mv_p: Val) -> Val {
    let v = xa_air_list_to_vec(ir);
    let n = v.len();
    let ipos = xa_be_a64_ab_ins_pos(v, n);
    if ((n < 8) || (ipos < 0)) {
        ir
    } else {
        let sc = xa_be_a64_ab_scan(v, 0, n, lbl_m, lin_m, call_use_m, single_ret_p, raw_mv_p, 0, HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), None);
        if sc.is_none() {
            ir
        } else {
            let ix = xa_be_a64_lh_index(v, 0, n, HashMap::new(), HashMap::new());
            let as_ = xa_be_a64_ab_assign(reverse(nth(5, sc)), nth(0, sc), nth(1, sc), nth(2, sc), v, n, head(ix), 9, HashMap::new(), None);
            let km = head(as_);
            let pins = tail(as_);
            if pins.is_none() {
                ir
            } else {
                xa_be_a64_ab_emit(v, 0, n, ipos, pins, km, nth(4, sc), None)
            }
        }
    }
}

/// Fold paired `movz`/`movn` constants (`a`, `b` differing by `-a`, `~a`, or `a+1`) + `csel` into `csneg`/`csinv`/`csinc`, or nil.
// local
fn xa_be_a64_peep_fold_csel_imm_op(ins: Val, o0: Val, csel: Val) -> Val {
    let op0 = head(ins);
    let op1 = head(o0);
    let a = nth(1, ins);
    let v = nth(2, ins);
    let sh0 = nth(3, ins);
    let b = nth(1, o0);
    let v2 = nth(2, o0);
    let sh1 = nth(3, o0);
    let dst = nth(1, csel);
    let r1 = nth(2, csel);
    let r2 = nth(3, csel);
    let cc = nth(4, csel);
    if (!((a >= 0) &&
        (a <= 25) &&
        (b >= 0) &&
        (b <= 25) &&
        (!(a == b)) &&
        (sh0 == 0) &&
        (sh1 == 0) &&
        (xa_be_a64_cc_code(cc) < 14))) {
        None
    } else {
        let cop = (if (al_eq(op0, sym("movz")) && al_eq(op1, sym("movn")) && (v > 0) && (v2 == al_wrap((v - 1)))) { sym("csneg") } else { (if (al_eq(op0, sym("movz")) && al_eq(op1, sym("movn")) && (v2 == v)) { sym("csinv") } else { (if (al_eq(op0, sym("movz")) && al_eq(op1, sym("movz")) && (v2 == al_wrap((v + 1)))) { sym("csinc") } else { (if (al_eq(op0, sym("movn")) && al_eq(op1, sym("movz")) && (v2 == al_wrap((v + 1)))) { sym("csneg") } else { (if (al_eq(op0, sym("movn")) && al_eq(op1, sym("movz")) && (v2 == v)) { sym("csinv") } else { (if (al_eq(op0, sym("movn")) && al_eq(op1, sym("movn")) && (v > 0) && (v2 == al_wrap((v - 1)))) { sym("csinc") } else { None }) }) }) }) }) });
        if cop.is_none() {
            None
        } else if ((r1 == a) && (r2 == b)) {
            vec![cop, dst, a, a, cc]
        } else if ((r1 == b) && (r2 == a)) {
            vec![cop, dst, a, a, xa_be_a64_invert_cc(cc)]
        } else {
            None
        }
    }
}

/// Fold 3/4-insn `neg-r`/`mvn-r`/`add-i 1` + pure `cmp` + `csel` and paired `movz`/`movn` + `[pure cmp]` + `csel` into `csneg`/`csinv`/`csinc`.
pub fn xa_be_a64_peep_fold_csel_fuse3(ins: Val, out: Val, lout: Val) -> Val {
    let op = head(ins);
    let o0 = head(out);
    let o1 = head(tail(out));
    let tail_out = tail(tail(out));
    let tail_lout = tail(tail(lout));
    let laft = head(tail(lout));
    if (al_eq(op, sym("neg-r")) || al_eq(op, sym("mvn-r")) || al_eq(op, sym("add-i"))) {
        let d = nth(1, ins);
        if ((d >= 0) &&
            (d <= 25) &&
            al_truthy(&(xa_be_a64_peep_pure_cmp_p(head(o0)))) &&
            al_eq(head(o1), sym("csel")) &&
            ((xa_be_a64_peep_live_ud(o0, 0, 0, None) & xa_be_a64_peep_gbit(d)) == 0) &&
            ((nth(1, o1) == d) || ((laft & xa_be_a64_peep_gbit(d)) == 0))) {
            let fused = xa_be_a64_peep_fold_csel_op(ins, o1);
            if fused.is_none() {
                None
            } else {
                vec![sym("cselcmp"), o0, fused, tail_out, tail_lout, laft]
            }
        } else {
            None
        }
    } else if ((al_eq(op, sym("movz")) || al_eq(op, sym("movn"))) &&
        (al_eq(head(o0), sym("movz")) || al_eq(head(o0), sym("movn")))) {
        let b = nth(1, o0);
        if ((b >= 0) &&
            (b <= 25) &&
            al_eq(head(o1), sym("csel")) &&
            ((nth(1, o1) == b) || ((laft & xa_be_a64_peep_gbit(b)) == 0))) {
            let fused = xa_be_a64_peep_fold_csel_imm_op(ins, o0, o1);
            if fused.is_none() {
                None
            } else {
                vec![sym("cselimm"), ins, fused, tail_out, tail_lout, laft]
            }
        } else if ((b >= 0) &&
            (b <= 25) &&
            al_truthy(&(xa_be_a64_peep_pure_cmp_p(head(o1)))) &&
            pairp(tail_out) &&
            al_eq(head(head(tail_out)), sym("csel")) &&
            ((xa_be_a64_peep_live_ud(o1, 0, 0, None) & xa_be_a64_peep_gbit(b)) == 0) &&
            al_truthy(&({
                let o2 = head(tail_out);
                let l_aft2 = head(tail_lout);
                ((nth(1, o2) == b) || ((l_aft2 & xa_be_a64_peep_gbit(b)) == 0))
            }))) {
            let o2 = head(tail_out);
            let fused = xa_be_a64_peep_fold_csel_imm_op(ins, o0, o2);
            if fused.is_none() {
                None
            } else {
                let l_aft2 = head(tail_lout);
                let ud2 = xa_be_a64_peep_live_ud(fused, 0, 0, None);
                let l_bef2 = ((l_aft2 & (536870911 ^ (ud2 >> 29))) | (ud2 & 536870911));
                vec![sym("cselimm4"), ins, o1, cons(fused, tail(tail_out)), tail_lout, l_bef2]
            }
        } else {
            None
        }
    } else {
        None
    }
}

