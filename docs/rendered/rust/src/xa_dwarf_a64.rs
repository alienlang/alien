// [Alien pure view (rust) | 10 fns, 0 structs | 1 effectful]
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

/// The 32-bit word at offset `i` of `s`.
pub fn xa_dwa_word(s: Val, i: Val) -> Val {
    (al_at(s, i) | (al_wrap((al_at(s, al_wrap((i + 1))) << 8)) | (al_wrap((al_at(s, al_wrap((i + 2))) << 16)) | al_wrap((al_at(s, al_wrap((i + 3))) << 24)))))
}

/// Sign-extend the low `n` bits of `v`.
pub fn xa_dwa_sext(v: Val, n: Val) -> Val {
    let m = al_wrap((1 << (al_wrap((n - 1)) & 63)));
    if ((v & m) == 0) {
        v
    } else {
        al_wrap((v - al_wrap((m << 1))))
    }
}

/// Branch record of kind `k` whose `n`-bit word offset field starts at bit `lo` of `w`.
pub fn xa_dwa_branch(w: Val, k: Val, lo: Val, n: Val) -> Val {
    xa_dwc_pk(
        4,
        k,
        al_wrap((al_wrap((4 * xa_dwa_sext(((w >> (lo & 63)) & al_wrap((al_wrap((1 << (n & 63))) - 1))), n))) - 4))
    )
}

/// Amount of an `add`/`sub` (immediate) word: imm12, shifted left 12 when bit 22 is set.
pub fn xa_dwa_addsub_imm(w: Val) -> Val {
    let imm = ((w >> 10) & 4095);
    if ((w & 4194304) == 0) {
        imm
    } else {
        al_wrap((imm << 12))
    }
}

/// Classify a branch, exception or system word, or nil when it is none of them.
pub fn xa_dwa_cls_branch(w: Val) -> Val {
    if ((w & 4227858432) == 335544320) {
        xa_dwa_branch(w, 9, 0, 26)
    } else if ((w & 4227858432) == 2483027968) {
        xa_dwa_branch(w, 18, 0, 26)
    } else if ((w & 4278190096) == 1409286144) {
        xa_dwa_branch(w, 10, 5, 19)
    } else if ((w & 2113929216) == 872415232) {
        xa_dwa_branch(w, 10, 5, 19)
    } else if ((w & 2113929216) == 905969664) {
        xa_dwa_branch(w, 10, 5, 14)
    } else if ((w & 4294966303) == 3592355840) {
        xa_dwc_pk(4, 11, 0)
    } else if ((w & 4294966303) == 3594452992) {
        xa_dwc_pk(4, 18, xa_dwc_no_target())
    } else if ((w & 4294966303) == 3596550144) {
        xa_dwc_pk(4, 8, 0)
    } else if ((w & 4292870175) == 3558866944) {
        xa_dwc_pk(4, 12, 0)
    } else if ((w >> 16) == 0) {
        xa_dwc_pk(4, 12, 0)
    } else {
        None
    }
}

/// Classify an `add`/`sub` (immediate) or logical (immediate) word that may name sp: the tracked frame forms, any
/// other write to sp (kind 13) or to x29 (kind 14), or nil.
pub fn xa_dwa_cls_imm(w: Val) -> Val {
    let rd = (w & 31);
    if (w == 2432697341) {
        xa_dwc_pk(4, 5, 0)
    } else if (w == 2432697279) {
        xa_dwc_pk(4, 6, 0)
    } else if ((w & 4286579711) == 3506439167) {
        xa_dwc_pk(4, 3, xa_dwa_addsub_imm(w))
    } else if ((w & 4286579711) == 2432697343) {
        xa_dwc_pk(4, 4, xa_dwa_addsub_imm(w))
    } else if (((w & 520093696) == 285212672) && ((w & 536870912) == 0) && (rd == 31)) {
        xa_dwc_pk(4, 13, 0)
    } else if (((w & 528482304) == 301989888) && (!((w & 1610612736) == 1610612736)) && (rd == 31)) {
        xa_dwc_pk(4, 13, 0)
    } else if (((w & 469762048) == 268435456) && (rd == 29)) {
        xa_dwc_pk(4, 14, 0)
    } else {
        None
    }
}

/// Classify a load/store word: the frame-record pair forms, any load into x29 (kind 14), any write-back to sp
/// (kind 13), or nil (plain).
pub fn xa_dwa_cls_ldst(w: Val) -> Val {
    let rt = (w & 31);
    let rn = ((w >> 5) & 31);
    let rt2 = ((w >> 10) & 31);
    let pair = ((w & 973078528) == 671088640);
    let load = (!((w & 4194304) == 0));
    if ((w & 4290805759) == 2843769853) {
        xa_dwc_pk(4, 19, al_wrap((-8 * xa_dwa_sext(((w >> 15) & 127), 7))))
    } else if ((w & 4290805759) == 2831186941) {
        xa_dwc_pk(4, 20, al_wrap((8 * xa_dwa_sext(((w >> 15) & 127), 7))))
    } else if (al_truthy(&(pair)) && al_truthy(&(load)) && ((rt == 29) || (rt2 == 29))) {
        xa_dwc_pk(4, 14, 0)
    } else if ((!al_truthy(&(pair))) && al_truthy(&(load)) && (rt == 29) && ((w & 1006632960) == 939524096)) {
        xa_dwc_pk(4, 14, 0)
    } else if ((rn == 31) &&
        al_truthy(&(pair)) &&
        (!((w & 25165824) == 16777216)) &&
        (!((w & 25165824) == 0))) {
        xa_dwc_pk(4, 13, 0)
    } else if ((rn == 31) &&
        (!al_truthy(&(pair))) &&
        ((w & 1006632960) == 939524096) &&
        ((w & 16777216) == 0) &&
        ((w & 2097152) == 0) &&
        ((w & 1024) == 1024)) {
        xa_dwc_pk(4, 13, 0)
    } else {
        None
    }
}

/// Decode the AArch64 instruction at offset `i` of `s` into a packed record (0 when it runs past `end`).
pub fn xa_dwa_decode(s: Val, i: Val, end: Val) -> Val {
    if (al_wrap((i + 4)) > end) {
        0
    } else {
        let w = xa_dwa_word(s, i);
        let op0 = ((w >> 25) & 15);
        if ((op0 & 14) == 10) {
            let b = xa_dwa_cls_branch(w);
            if b.is_none() {
                xa_dwc_pk(4, 0, 0)
            } else {
                b
            }
        } else if ((op0 & 14) == 8) {
            let b = xa_dwa_cls_imm(w);
            if b.is_none() {
                xa_dwc_pk(4, 0, 0)
            } else {
                b
            }
        } else if ((op0 & 5) == 4) {
            let b = xa_dwa_cls_ldst(w);
            if b.is_none() {
                xa_dwc_pk(4, 0, 0)
            } else {
                b
            }
        } else if (((op0 & 7) == 5) && ((w & 31) == 29)) {
            xa_dwc_pk(4, 14, 0)
        } else {
            if ((w >> 16) == 0) {
                xa_dwc_pk(4, 12, 0)
            } else {
                xa_dwc_pk(4, 0, 0)
            }
        }
    }
}

/// Final link of every AArch64 static ELF: an ordinary build gets `xa-be-a64-link-runtime-packed` unchanged; a module
/// flagged `:dbg` gets `#(xa-dwarf-capture parts funs)` instead, the linker parts having the x86-64 finisher's shape.
pub fn xa_dwarf_a64_link(cmod: Val, code_chunks: Val, rt_data: Val, udata: Val, jit_note_p: Val) -> Val {
    if xa_cmod_xcmdbg(cmod).is_none() {
        xa_be_a64_link_runtime_packed(code_chunks, rt_data, udata, jit_note_p)
    } else {
        vec![
            sym("xa-dwarf-capture"),
            xa_be_a64_link_runtime_parts(code_chunks, rt_data, udata, jit_note_p),
            xa_cmod_xcmfuns(cmod)
        ]
    }
}

/// `-g` twin of `xa-compile-air-a64-to-elf-full-prof`: compiles exactly as it does with the module flagged `:dbg`, then
/// appends DWARF 4 debug info, AArch64 CFI and a symbol table to the unchanged image (`dbg` as for
/// `xa-compile-air-m4b-elf-dbg`). Returns the finished ELF as one byte string.
// !caps: (!jit !io !fs-ro !try)
pub fn xa_compile_air_a64_elf_dbg(forms: Val, caps_str: Val, shk: Val, prof: Val, pure: Val, o2: Val, contracts: Val, trace_fn: Val, dbg: Val) -> Val {
    let cmod0 = xa_be_a64_cmod_with_lse(
        xa_air_prep_cmod_opts(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn, true),
        xa_be_a64_cli_lse_p()
    );
    let cap = xa_be_a64_build_elf_from_cmod(xa_cmod_upd(cmod0, _dbg, true), prof);
    if (vecp(cap) && al_eq(al_at(cap, 0), sym("xa-dwarf-capture"))) {
        xa_dwarf_elf_from_capture(cap, dbg, true)
    } else {
        panic!("{}", "-g: internal error: the AArch64 pipeline dropped the debug-info request");
    }
}

