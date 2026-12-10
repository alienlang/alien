// [Alien pure view (rust) | 48 fns, 0 structs | 2 effectful]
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
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Return byte length of a raw section payload (list of byte ints or binary string).
pub fn xa_obj_coff_payload_len(payload: Val) -> Val {
    if stringp(payload) {
        payload.len()
    } else {
        xa_list_len(payload)
    }
}

/// Record a little-endian 32-bit inline relocation patch into byte patch-map m at offset off.
pub fn xa_obj_coff_patch_u32(m: Val, off: Val, val: Val) -> Val {
    let u = (if (val < 0) { (val + 4294967296) } else { val });
    let m0 = map_put(m, off, (u & 255));
    let m1 = map_put(m0, al_wrap((off + 1)), ((u >> 8) & 255));
    let m2 = map_put(m1, al_wrap((off + 2)), ((u >> 16) & 255));
    map_put(m2, al_wrap((off + 3)), ((u >> 24) & 255))
}

/// Record a little-endian 64-bit inline relocation patch into byte patch-map m at offset off.
pub fn xa_obj_coff_patch_u64(m: Val, off: Val, val: Val) -> Val {
    let u = (if (val < 0) { (val + 18446744073709551616i128) } else { val });
    let lo = al_mod(u, 4294967296);
    let hi = al_mod(al_div((u - lo), 4294967296), 4294967296);
    let m1 = xa_obj_coff_patch_u32(m, off, lo);
    xa_obj_coff_patch_u32(m1, al_wrap((off + 4)), hi)
}

/// Stream list-of-ints payload onto reversed byte accumulator, applying inline patches from patch-m.
pub fn xa_obj_coff_push_list_patched(xs: Val, i: Val, patch_m: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        let b = (if patch_m.contains_key(i) { patch_m.get(i) } else { (head(xs) & 255) });
        xa_obj_coff_push_list_patched(tail(xs), al_wrap((i + 1)), patch_m, cons(b, acc))
    }
}

/// Stream binary string payload onto reversed byte accumulator, applying inline patches from patch-m.
pub fn xa_obj_coff_push_str_patched(s: Val, i: Val, n: Val, patch_m: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        let b = (if patch_m.contains_key(i) { patch_m.get(i) } else { al_at(s, i) });
        xa_obj_coff_push_str_patched(s, al_wrap((i + 1)), n, patch_m, cons(b, acc))
    }
}

/// Stream section payload (list or string) onto reversed byte accumulator with inline reloc patches applied.
pub fn xa_obj_coff_push_payload_patched(payload: Val, patch_m: Val, acc: Val) -> Val {
    if stringp(payload) {
        xa_obj_coff_push_str_patched(payload, 0, payload.len(), patch_m, acc)
    } else {
        xa_obj_coff_push_list_patched(payload, 0, patch_m, acc)
    }
}

/// Push an 8-byte NUL-padded ASCII section or short symbol name onto reversed byte accumulator.
pub fn xa_obj_coff_push_name8(s: Val, acc: Val) -> Val {
    let n = s.len();
    let k = (if (n > 8) { 8 } else { n });
    let a1 = xa_obj_elf_push_str_loop(s, 0, k, acc);
    xa_obj_elf_push_zeros(al_wrap((8 - k)), a1)
}

/// Intern symbol name into COFF string table if len > 8, returning (inline-p off str-rev str-off).
pub fn xa_obj_coff_intern_str(name: Val, str_rev: Val, str_off: Val) -> Val {
    if (name.len() <= 8) {
        vec![true, 0, str_rev, str_off]
    } else {
        let n = name.len();
        let s1 = cons(0, xa_obj_elf_push_str_loop(name, 0, n, str_rev));
        vec![None, str_off, s1, al_wrap((str_off + al_wrap((n + 1))))]
    }
}

/// Push one 18-byte COFF symbol table entry onto reversed byte accumulator.
pub fn xa_obj_coff_push_sym(name: Val, val: Val, sec_num: Val, sym_type: Val, sclass: Val, naux: Val, str_rev: Val, str_off: Val, acc: Val) -> Val {
    let ir = xa_obj_coff_intern_str(name, str_rev, str_off);
    let inline_p = nth(0, ir);
    let soff = nth(1, ir);
    let nstr_rev = nth(2, ir);
    let nstr_off = nth(3, ir);
    let a1 = if al_truthy(&(inline_p)) {
        xa_obj_coff_push_name8(name, acc)
    } else {
        xa_obj_elf_push_u32(soff, xa_obj_elf_push_u32(0, acc))
    };
    let a2 = xa_obj_elf_push_u32(val, a1);
    let a3 = xa_obj_elf_push_u16((sec_num & 65535), a2);
    let a4 = xa_obj_elf_push_u16(sym_type, a3);
    let a5 = cons((naux & 255), cons((sclass & 255), a4));
    vec![a5, nstr_rev, nstr_off]
}

/// Push one 18-byte COFF Auxiliary Section Definition record (IMAGE_AUX_SYMBOL_SECTION).
pub fn xa_obj_coff_push_aux_sec(sec_len: Val, nrelocs: Val, sec_num: Val, acc: Val) -> Val {
    let nr16 = (if (nrelocs >= 65535) { 65535 } else { nrelocs });
    let __th_1 = acc;
    let __th_2 = xa_obj_elf_push_u32(sec_len, __th_1);
    let __th_3 = xa_obj_elf_push_u16(nr16, __th_2);
    let __th_4 = xa_obj_elf_push_u16(0, __th_3);
    let __th_5 = xa_obj_elf_push_u32(0, __th_4);
    let __th_6 = xa_obj_elf_push_u16(sec_num, __th_5);
    xa_obj_elf_push_zeros(4, __th_6)
}

/// Push one 10-byte COFF relocation entry (VirtualAddress:u32, SymbolTableIndex:u32, Type:u16).
pub fn xa_obj_coff_push_reloc(vaddr: Val, sym_idx: Val, rtype: Val, acc: Val) -> Val {
    xa_obj_elf_push_u16(rtype, xa_obj_elf_push_u32(sym_idx, xa_obj_elf_push_u32(vaddr, acc)))
}

/// Push a 20-byte COFF File Header (IMAGE_FILE_MACHINE_AMD64 = 0x8664, TimeDateStamp = 0).
pub fn xa_obj_coff_push_fhdr(nsec: Val, sym_off: Val, nsyms: Val, acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = xa_obj_elf_push_u16(34404, __th_1);
    let __th_3 = xa_obj_elf_push_u16(nsec, __th_2);
    let __th_4 = xa_obj_elf_push_u32(0, __th_3);
    let __th_5 = xa_obj_elf_push_u32(sym_off, __th_4);
    let __th_6 = xa_obj_elf_push_u32(nsyms, __th_5);
    let __th_7 = xa_obj_elf_push_u16(0, __th_6);
    xa_obj_elf_push_u16(0, __th_7)
}

/// Push a 40-byte COFF Section Header, setting IMAGE_SCN_LNK_NRELOC_OVFL when nrelocs >= 65535.
pub fn xa_obj_coff_push_shdr(name: Val, raw_sz: Val, raw_ptr: Val, rel_ptr: Val, nrelocs: Val, chars: Val, acc: Val) -> Val {
    let ovfl_p = (nrelocs >= 65535);
    let nr16 = (if al_truthy(&(ovfl_p)) { 65535 } else { nrelocs });
    let ch = (if al_truthy(&(ovfl_p)) { (chars + 16777216) } else { chars });
    let __th_1 = acc;
    let __th_2 = xa_obj_coff_push_name8(name, __th_1);
    let __th_3 = xa_obj_elf_push_u32(0, __th_2);
    let __th_4 = xa_obj_elf_push_u32(0, __th_3);
    let __th_5 = xa_obj_elf_push_u32(raw_sz, __th_4);
    let __th_6 = xa_obj_elf_push_u32(raw_ptr, __th_5);
    let __th_7 = xa_obj_elf_push_u32(rel_ptr, __th_6);
    let __th_8 = xa_obj_elf_push_u32(0, __th_7);
    let __th_9 = xa_obj_elf_push_u16(nr16, __th_8);
    let __th_10 = xa_obj_elf_push_u16(0, __th_9);
    xa_obj_elf_push_u32(ch, __th_10)
}

/// Return true if ops-asc has any push-nonvol or alloc after a set-fpreg (making FrameRegister unsafe).
pub fn xa_obj_coff_has_post_fp_rsp_p(ops: Val, seen_fp: Val) -> Val {
    if ops.is_none() {
        None
    } else {
        let kind = nth(0, head(ops));
        if al_eq(kind, sym("set-fpreg")) {
            xa_obj_coff_has_post_fp_rsp_p(tail(ops), true)
        } else if (al_truthy(&(seen_fp)) && (al_eq(kind, sym("push-nonvol")) || al_eq(kind, sym("alloc")))) {
            true
        } else {
            xa_obj_coff_has_post_fp_rsp_p(tail(ops), seen_fp)
        }
    }
}

/// Extract (frame-reg . frame-off) from ops-asc if set-fpreg is unambiguous, else (0 . 0).
pub fn xa_obj_coff_pick_fpreg_loop(ops: Val) -> Val {
    if ops.is_none() {
        cons(0, 0)
    } else {
        let op = head(ops);
        if al_eq(nth(0, op), sym("set-fpreg")) {
            cons(nth(2, op), nth(3, op))
        } else {
            xa_obj_coff_pick_fpreg_loop(tail(ops))
        }
    }
}

/// Determine (frame-reg . frame-off) for a function's UNWIND_INFO header.
pub fn xa_obj_coff_pick_fpreg(ops_asc: Val) -> Val {
    if al_truthy(&(xa_obj_coff_has_post_fp_rsp_p(ops_asc, None))) {
        cons(0, 0)
    } else {
        xa_obj_coff_pick_fpreg_loop(ops_asc)
    }
}

/// Encode one prologue op into reversed 16-bit UNWIND_CODE slot list (in execution-order slots, to be reversed).
pub fn xa_obj_coff_encode_uop(op: Val, use_fp_p: Val, slots_rev: Val) -> Val {
    let kind = nth(0, op);
    let off = (nth(1, op) & 255);
    if al_eq(kind, sym("push-nonvol")) {
        let reg = (nth(2, op) & 15);
        cons((off | al_wrap(((0 | al_wrap((reg << 4))) << 8))), slots_rev)
    } else if al_eq(kind, sym("set-fpreg")) {
        if al_truthy(&(use_fp_p)) {
            cons((off | al_wrap((3 << 8))), slots_rev)
        } else {
            slots_rev
        }
    } else if al_eq(kind, sym("alloc")) {
        let sz = nth(2, op);
        if ((sz >= 8) && (sz <= 128) && ((sz & 7) == 0)) {
            let info = al_wrap(((sz >> 3) - 1));
            cons((off | al_wrap(((2 | al_wrap((info << 4))) << 8))), slots_rev)
        } else if ((sz > 128) && (sz <= 524280) && ((sz & 7) == 0)) {
            let s0 = (off | al_wrap((1 << 8)));
            let s1 = (sz >> 3);
            cons(s1, cons(s0, slots_rev))
        } else {
            let s0 = (off | al_wrap(((1 | al_wrap((1 << 4))) << 8)));
            let s1 = (sz & 65535);
            let s2 = ((sz >> 16) & 65535);
            cons(s2, cons(s1, cons(s0, slots_rev)))
        }
    } else if al_eq(kind, sym("save-xmm128")) {
        let xmm = (nth(2, op) & 15);
        let disp = nth(3, op);
        let scaled = (disp >> 4);
        if (scaled <= 65535) {
            let s0 = (off | al_wrap(((8 | al_wrap((xmm << 4))) << 8)));
            cons(scaled, cons(s0, slots_rev))
        } else {
            let s0 = (off | al_wrap(((9 | al_wrap((xmm << 4))) << 8)));
            let s1 = (disp & 65535);
            let s2 = ((disp >> 16) & 65535);
            cons(s2, cons(s1, cons(s0, slots_rev)))
        }
    } else {
        slots_rev
    }
}

/// Encode descending-offset prologue ops into forward list of 16-bit UNWIND_CODE slots.
pub fn xa_obj_coff_encode_uops_loop(ops_desc: Val, use_fp_p: Val, slots_rev: Val) -> Val {
    if ops_desc.is_none() {
        reverse(slots_rev)
    } else {
        xa_obj_coff_encode_uops_loop(tail(ops_desc), use_fp_p, xa_obj_coff_encode_uop(head(ops_desc), use_fp_p, slots_rev))
    }
}

/// Push a list of 16-bit UNWIND_CODE slots onto reversed byte accumulator.
pub fn xa_obj_coff_push_u16_list(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        xa_obj_coff_push_u16_list(tail(xs), xa_obj_elf_push_u16(head(xs), acc))
    }
}

/// True when every prologue op of `ops` sits at an offset inside the prolog `[0, pro-sz]` (an UNWIND_CODE offset byte).
pub fn xa_obj_coff_uop_offs_ok_p(ops: Val, pro_sz: Val) -> Val {
    if ops.is_none() {
        true
    } else if al_truthy(&({
        let o = nth(1, head(ops));
        (numberp(o) && ((o >= 0) && (o <= pro_sz)))
    })) {
        xa_obj_coff_uop_offs_ok_p(tail(ops), pro_sz)
    } else {
        None
    }
}

/// Fail closed unless the Win64 unwind entries describe ascending, disjoint, non-empty `.text` ranges whose prolog
/// (size, op offsets and UNWIND_CODE count) fits the one-byte UNWIND_INFO fields; returns t. A corrupt entry would
/// otherwise make the OS unwinder misread every frame of that function.
pub fn xa_obj_coff_check_unwind(entries: Val, prev_end: Val, text_sz: Val) -> Val {
    if entries.is_none() {
        true
    } else {
        let e = head(entries);
        let st = nth(1, e);
        let en = nth(2, e);
        let pro = nth(3, e);
        let ops = nth(4, e);
        let nm = (nth(0, e)).to_string();
        if (!(numberp(st) && numberp(en) && (st >= prev_end) && (st < en) && (en <= text_sz))) {
            panic!("{}", concat("xa-obj-coff-emit: Win64 unwind range out of order or out of .text bounds: ", nm));
        } else if (!(numberp(pro) &&
            (pro >= 0) &&
            (pro <= 255) &&
            (pro <= al_wrap((en - st))) &&
            al_truthy(&(xa_obj_coff_uop_offs_ok_p(ops, pro))))) {
            panic!("{}", concat("xa-obj-coff-emit: Win64 unwind prolog exceeds UNWIND_INFO limits: ", nm));
        } else if (xa_list_len(xa_obj_coff_encode_uops_loop(reverse(ops), true, None)) > 255) {
            panic!("{}", concat("xa-obj-coff-emit: Win64 unwind code count exceeds 255: ", nm));
        } else {
            xa_obj_coff_check_unwind(tail(entries), en, text_sz)
        }
    }
}

/// Build .xdata bytes, .pdata bytes, and .pdata relocations from Win64 unwind entries.
/// Section symbol indices: .text = 0, .xdata = 8.
pub fn xa_obj_coff_build_unwind_loop(entries: Val, xrev: Val, xoff: Val, prev: Val, poff: Val, prel_rev: Val) -> Val {
    if entries.is_none() {
        vec![reverse(xrev), xoff, reverse(prev), poff, reverse(prel_rev)]
    } else {
        let ent = head(entries);
        let fn_start = nth(1, ent);
        let fn_end = nth(2, ent);
        let pro_sz = nth(3, ent);
        let ops_asc = nth(4, ent);
        let fp_pr = xa_obj_coff_pick_fpreg(ops_asc);
        let freg = head(fp_pr);
        let foff = tail(fp_pr);
        let use_fp_p = (!(freg == 0));
        let slots = xa_obj_coff_encode_uops_loop(reverse(ops_asc), use_fp_p, None);
        let ncodes = xa_list_len(slots);
        let odd_p = ((ncodes & 1) == 1);
        let uinfo_sz = al_wrap((4 + al_wrap(((if al_truthy(&(odd_p)) { al_wrap((ncodes + 1)) } else { ncodes }) * 2))));
        let x1 = {
            let __th_1 = xrev;
            let __th_2 = cons(1, __th_1);
            let __th_3 = cons((pro_sz & 255), __th_2);
            let __th_4 = cons((ncodes & 255), __th_3);
            let __th_5 = cons(((freg & 15) | al_wrap(((foff & 15) << 4))), __th_4);
            xa_obj_coff_push_u16_list(slots, __th_5)
        };
        let x2 = (if al_truthy(&(odd_p)) { xa_obj_elf_push_u16(0, x1) } else { x1 });
        let p1 = {
            let __th_1 = prev;
            let __th_2 = xa_obj_elf_push_u32(fn_start, __th_1);
            let __th_3 = xa_obj_elf_push_u32(fn_end, __th_2);
            xa_obj_elf_push_u32(xoff, __th_3)
        };
        let __th_1 = prel_rev;
        let __th_2 = cons(vec![poff, 0, 3], __th_1);
        let __th_3 = cons(vec![al_wrap((poff + 4)), 0, 3], __th_2);
        let __th_4 = cons(vec![al_wrap((poff + 8)), 8, 3], __th_3);
        xa_obj_coff_build_unwind_loop(tail(entries), x2, al_wrap((xoff + uinfo_sz)), p1, al_wrap((poff + 12)), __th_4)
    }
}

/// Map logical section symbol (text/data/bss) to COFF section number (1=.text, 3=.data, 4=.bss).
pub fn xa_obj_coff_sec_num(sec: Val) -> Val {
    if (al_eq(sec, sym("text")) || (sec == "text")) {
        1
    } else if (al_eq(sec, sym("data")) || (sec == "data")) {
        3
    } else if (al_eq(sec, sym("bss")) || (sec == "bss")) {
        4
    } else {
        1
    }
}

/// Map logical section symbol (text/data/bss) to its COFF section symbol table index (0, 4, 6).
pub fn xa_obj_coff_sec_sym_idx(sec: Val) -> Val {
    if (al_eq(sec, sym("text")) || (sec == "text")) {
        0
    } else if (al_eq(sec, sym("data")) || (sec == "data")) {
        4
    } else if (al_eq(sec, sym("bss")) || (sec == "bss")) {
        6
    } else {
        panic!("{}", concat("xa-obj-coff-emit: unknown section kind: ", sec.to_string()));
    }
}

/// Build a map of symbol-name -> t from global symbol definition records.
pub fn xa_obj_coff_global_set(gdefs: Val, m: Val) -> Val {
    if gdefs.is_none() {
        m
    } else {
        xa_obj_coff_global_set(tail(gdefs), map_put(m, xa_obj_sym_name(head(gdefs)), true))
    }
}

/// Index local symbol definitions (name -> (sec-sym-idx . offset)) for resolving internal relocations.
pub fn xa_obj_coff_index_locals(locals: Val, m: Val) -> Val {
    if locals.is_none() {
        m
    } else {
        let s = head(locals);
        let nm = xa_obj_sym_name(s);
        let sidx = xa_obj_coff_sec_sym_idx(xa_obj_sym_sec(s));
        let off = xa_obj_sym_off(s);
        xa_obj_coff_index_locals(tail(locals), map_put(m, nm, cons(sidx, off)))
    }
}

/// Filter local non-dot symbols that are not already in gset.
pub fn xa_obj_coff_filter_locals(locals: Val, gset: Val, acc: Val) -> Val {
    if locals.is_none() {
        reverse(acc)
    } else {
        let s = head(locals);
        let nm = xa_obj_sym_name(s);
        if (al_truthy(&(xa_obj_dot_lbl_p(nm))) || gset.contains_key(nm)) {
            xa_obj_coff_filter_locals(tail(locals), gset, acc)
        } else {
            xa_obj_coff_filter_locals(tail(locals), gset, cons(s, acc))
        }
    }
}

/// Emit symbol table entries for a list of defined symbols (locals or globals).
pub fn xa_obj_coff_emit_def_syms(syms: Val, sclass: Val, idx: Val, str_rev: Val, str_off: Val, acc: Val) -> Val {
    if syms.is_none() {
        vec![idx, str_rev, str_off, acc]
    } else {
        let s = head(syms);
        let nm = xa_obj_sym_name(s);
        let secn = xa_obj_coff_sec_num(xa_obj_sym_sec(s));
        let off = xa_obj_sym_off(s);
        let kind = xa_obj_sym_kind(s);
        let sty = (if (al_eq(kind, sym("func")) || (kind == "func")) { 32 } else { 0 });
        let r = xa_obj_coff_push_sym(nm, off, secn, sty, sclass, 0, str_rev, str_off, acc);
        xa_obj_coff_emit_def_syms(tail(syms), sclass, al_wrap((idx + 1)), nth(1, r), nth(2, r), nth(0, r))
    }
}

/// Emit symbol table entries for external undefined symbols and populate ext-idx-m (name -> sym-idx).
pub fn xa_obj_coff_emit_ext_syms(exts: Val, idx: Val, ext_m: Val, str_rev: Val, str_off: Val, acc: Val) -> Val {
    if exts.is_none() {
        vec![idx, ext_m, str_rev, str_off, acc]
    } else {
        let nm = head(exts);
        if ext_m.contains_key(nm) {
            xa_obj_coff_emit_ext_syms(tail(exts), idx, ext_m, str_rev, str_off, acc)
        } else {
            let r = xa_obj_coff_push_sym(nm, 0, 0, 0, 2, 0, str_rev, str_off, acc);
            xa_obj_coff_emit_ext_syms(tail(exts), al_wrap((idx + 1)), map_put(ext_m, nm, idx), nth(1, r), nth(2, r), nth(0, r))
        }
    }
}

/// Resolve .text relocations into (relocs . patch-map) for inline COFF REL32* patching.
pub fn xa_obj_coff_proc_trelocs(trelocs: Val, text_sz: Val, local_m: Val, ext_m: Val, patch_m: Val, acc: Val) -> Val {
    if trelocs.is_none() {
        cons(reverse(acc), patch_m)
    } else {
        let r = head(trelocs);
        let off = xa_obj_tr_off(r);
        let skind = xa_obj_tr_skind(r);
        let sname = xa_obj_tr_sname(r);
        let addend = xa_obj_tr_addend(r);
        let nextoff = xa_obj_tr_nextoff(r);
        let delta = (if (nextoff > off) { al_wrap((nextoff - off)) } else { 4 });
        let trailing = al_wrap((delta - 4));
        if ((off < 0) || ((off + 4) > text_sz)) {
            panic!("{}", concat("xa-obj-coff-emit: .text reloc offset out of bounds: ", off.to_string()));
        } else if ((trailing < 0) || (trailing > 5)) {
            panic!("{}", concat("xa-obj-coff-emit: unsupported COFF REL32 trailing byte count: ", trailing.to_string()));
        } else {
            let rtype = al_wrap((4 + trailing));
            if (al_eq(skind, sym("ext")) || (skind == "ext")) {
                let sidx = ext_m.get(sname);
                if sidx.is_none() {
                    panic!("{}", concat("xa-obj-coff-emit: undefined external symbol: ", sname));
                } else {
                    let pm1 = (if (!(addend == 0)) { xa_obj_coff_patch_u32(patch_m, off, addend) } else { patch_m });
                    xa_obj_coff_proc_trelocs(tail(trelocs), text_sz, local_m, ext_m, pm1, cons(vec![off, sidx, rtype], acc))
                }
            } else {
                let hit = local_m.get(sname);
                if hit.is_none() {
                    panic!("{}", concat("xa-obj-coff-emit: undefined local symbol: ", sname));
                } else {
                    let sidx = head(hit);
                    let inl = (tail(hit) + addend);
                    let pm1 = xa_obj_coff_patch_u32(patch_m, off, inl);
                    xa_obj_coff_proc_trelocs(tail(trelocs), text_sz, local_m, ext_m, pm1, cons(vec![off, sidx, rtype], acc))
                }
            }
        }
    }
}

/// Resolve .data 64-bit relocations into (relocs . patch-map) for inline COFF ADDR64 patching.
pub fn xa_obj_coff_proc_drelocs(drelocs: Val, data_sz: Val, local_m: Val, ext_m: Val, patch_m: Val, acc: Val) -> Val {
    if drelocs.is_none() {
        cons(reverse(acc), patch_m)
    } else {
        let r = head(drelocs);
        let off = xa_obj_dr_off(r);
        let skind = xa_obj_dr_skind(r);
        let sname = xa_obj_dr_sname(r);
        let addend = xa_obj_dr_addend(r);
        if ((off < 0) || ((off + 8) > data_sz)) {
            panic!("{}", concat("xa-obj-coff-emit: .data reloc offset out of bounds: ", off.to_string()));
        } else if (al_eq(skind, sym("ext")) || (skind == "ext")) {
            let sidx = ext_m.get(sname);
            if sidx.is_none() {
                panic!("{}", concat("xa-obj-coff-emit: undefined external .data symbol: ", sname));
            } else {
                let pm1 = xa_obj_coff_patch_u64(patch_m, off, addend);
                xa_obj_coff_proc_drelocs(tail(drelocs), data_sz, local_m, ext_m, pm1, cons(vec![off, sidx, 1], acc))
            }
        } else {
            let hit = local_m.get(sname);
            if hit.is_none() {
                panic!("{}", concat("xa-obj-coff-emit: undefined local .data symbol: ", sname));
            } else {
                let sidx = head(hit);
                let inl = (tail(hit) + addend);
                let pm1 = xa_obj_coff_patch_u64(patch_m, off, inl);
                xa_obj_coff_proc_drelocs(tail(drelocs), data_sz, local_m, ext_m, pm1, cons(vec![off, sidx, 1], acc))
            }
        }
    }
}

/// Emit a COFF relocation table (prepending NRELOC_OVFL sentinel when count >= 65535).
pub fn xa_obj_coff_push_relocs_loop(rels: Val, acc: Val) -> Val {
    if rels.is_none() {
        acc
    } else {
        let r = head(rels);
        xa_obj_coff_push_relocs_loop(tail(rels), xa_obj_coff_push_reloc(nth(0, r), nth(1, r), nth(2, r), acc))
    }
}

/// Emit a full COFF section relocation table with NRELOC_OVFL support.
pub fn xa_obj_coff_push_reloc_tbl(rels: Val, nrels: Val, acc: Val) -> Val {
    let a1 = (if (nrels >= 65535) { xa_obj_coff_push_reloc(al_wrap((nrels + 1)), 0, 0, acc) } else { acc });
    xa_obj_coff_push_relocs_loop(rels, a1)
}

/// Return total byte size of a COFF relocation table (including optional NRELOC_OVFL sentinel).
pub fn xa_obj_coff_reloc_tbl_sz(nrels: Val) -> Val {
    if (nrels == 0) {
        0
    } else {
        al_wrap(((if (nrels >= 65535) { al_wrap((nrels + 1)) } else { nrels }) * 10))
    }
}

/// Emit a complete PE/COFF AMD64 .obj byte list from an already-pruned x86-64 ObjBundle and optional DWARF 4 section
/// list `dsecs`. Keeps `.text`, `.rdata`, `.data`, `.bss`, `.xdata`, and `.pdata` section bytes identical whether
/// `dsecs` is nil or not.
// local
fn xa_obj_coff_emit_with_dsecs(bundle: Val, dsecs: Val) -> Val {
    let text_payload = xa_obj_b_text(bundle);
    let text_sz = xa_obj_coff_payload_len(text_payload);
    let data_payload = xa_obj_b_data(bundle);
    let data_sz = xa_obj_coff_payload_len(data_payload);
    let bss_sz = xa_obj_b_bss(bundle);
    let trelocs_in = xa_obj_b_trelocs(bundle);
    let drelocs_in = xa_obj_b_drelocs(bundle);
    let locals_in = xa_obj_b_locals(bundle);
    let globals_in = xa_obj_b_globals(bundle);
    let exts_in = xa_obj_b_exts(bundle);
    let unw_in = (if (xa_list_len(bundle) > 15) { nth(15, bundle) } else { None });
    let _ = xa_obj_coff_check_unwind(unw_in, 0, text_sz);
    let unw_res = xa_obj_coff_build_unwind_loop(unw_in, None, 0, None, 0, None);
    let xdata_bytes = nth(0, unw_res);
    let xdata_sz = nth(1, unw_res);
    let pdata_bytes = nth(2, unw_res);
    let pdata_sz = nth(3, unw_res);
    let prelocs = nth(4, unw_res);
    let np_rels = xa_list_len(prelocs);
    let ndw = xa_list_len(dsecs);
    let nsec = al_wrap((6 + ndw));
    let gset = xa_obj_coff_global_set(globals_in, HashMap::new());
    let local_m = xa_obj_coff_index_locals(locals_in, HashMap::new());
    let flocals = xa_obj_coff_filter_locals(locals_in, gset, None);
    let nt_rels = xa_list_len(trelocs_in);
    let nd_rels = xa_list_len(drelocs_in);
    let sr0 = xa_obj_coff_push_sym(".text", 0, 1, 0, 3, 1, None, 4, None);
    let sa0 = xa_obj_coff_push_aux_sec(text_sz, nt_rels, 1, nth(0, sr0));
    let sr1 = xa_obj_coff_push_sym(".rdata", 0, 2, 0, 3, 1, nth(1, sr0), nth(2, sr0), sa0);
    let sa1 = xa_obj_coff_push_aux_sec(0, 0, 2, nth(0, sr1));
    let sr2 = xa_obj_coff_push_sym(".data", 0, 3, 0, 3, 1, nth(1, sr1), nth(2, sr1), sa1);
    let sa2 = xa_obj_coff_push_aux_sec(data_sz, nd_rels, 3, nth(0, sr2));
    let sr3 = xa_obj_coff_push_sym(".bss", 0, 4, 0, 3, 1, nth(1, sr2), nth(2, sr2), sa2);
    let sa3 = xa_obj_coff_push_aux_sec(bss_sz, 0, 4, nth(0, sr3));
    let sr4 = xa_obj_coff_push_sym(".xdata", 0, 5, 0, 3, 1, nth(1, sr3), nth(2, sr3), sa3);
    let sa4 = xa_obj_coff_push_aux_sec(xdata_sz, 0, 5, nth(0, sr4));
    let sr5 = xa_obj_coff_push_sym(".pdata", 0, 6, 0, 3, 1, nth(1, sr4), nth(2, sr4), sa4);
    let sa5 = xa_obj_coff_push_aux_sec(pdata_sz, np_rels, 6, nth(0, sr5));
    let sdw = xa_obj_coff_push_dw_syms(dsecs, 7, nth(1, sr5), nth(2, sr5), sa5, None);
    let dw_shnames = nth(3, sdw);
    let srf = xa_obj_coff_push_sym("@feat.00", 0, -1, 0, 3, 0, nth(0, sdw), nth(1, sdw), nth(2, sdw));
    let sl = xa_obj_coff_emit_def_syms(flocals, 3, al_wrap((13 + al_wrap((2 * ndw)))), nth(1, srf), nth(2, srf), nth(0, srf));
    let sg = xa_obj_coff_emit_def_syms(globals_in, 2, nth(0, sl), nth(1, sl), nth(2, sl), nth(3, sl));
    let se = xa_obj_coff_emit_ext_syms(exts_in, nth(0, sg), HashMap::new(), nth(1, sg), nth(2, sg), nth(3, sg));
    let nsyms = nth(0, se);
    let ext_m = nth(1, se);
    let str_rev = nth(2, se);
    let str_sz = nth(3, se);
    let sym_bytes = reverse(nth(4, se));
    let tr_pair = xa_obj_coff_proc_trelocs(trelocs_in, text_sz, local_m, ext_m, HashMap::new(), None);
    let trelocs = head(tr_pair);
    let tpatch_m = tail(tr_pair);
    let dr_pair = xa_obj_coff_proc_drelocs(drelocs_in, data_sz, local_m, ext_m, HashMap::new(), None);
    let drelocs = head(dr_pair);
    let dpatch_m = tail(dr_pair);
    let hdr_end = al_wrap((20 + al_wrap((nsec * 40))));
    let text_ptr = (if (text_sz > 0) { hdr_end } else { 0 });
    let after_text = al_wrap((hdr_end + text_sz));
    let trel_ptr = (if (nt_rels > 0) { after_text } else { 0 });
    let after_trel = al_wrap((after_text + xa_obj_coff_reloc_tbl_sz(nt_rels)));
    let data_off = xa_obj_elf_align(after_trel, 4);
    let pad_data = al_wrap((data_off - after_trel));
    let data_ptr = (if (data_sz > 0) { data_off } else { 0 });
    let after_data = al_wrap((data_off + data_sz));
    let drel_ptr = (if (nd_rels > 0) { after_data } else { 0 });
    let after_drel = al_wrap((after_data + xa_obj_coff_reloc_tbl_sz(nd_rels)));
    let xdata_off = xa_obj_elf_align(after_drel, 4);
    let pad_xdata = al_wrap((xdata_off - after_drel));
    let xdata_ptr = (if (xdata_sz > 0) { xdata_off } else { 0 });
    let after_xdata = al_wrap((xdata_off + xdata_sz));
    let pdata_off = xa_obj_elf_align(after_xdata, 4);
    let pad_pdata = al_wrap((pdata_off - after_xdata));
    let pdata_ptr = (if (pdata_sz > 0) { pdata_off } else { 0 });
    let after_pdata = al_wrap((pdata_off + pdata_sz));
    let prel_ptr = (if (np_rels > 0) { after_pdata } else { 0 });
    let after_prel = al_wrap((after_pdata + xa_obj_coff_reloc_tbl_sz(np_rels)));
    let dw_lay_res = xa_obj_coff_layout_dw(dsecs, after_prel, None);
    let sym_ptr = head(dw_lay_res);
    let dw_lays = tail(dw_lay_res);
    let out_rev = {
        let __th_1 = None;
        let __th_2 = xa_obj_coff_push_fhdr(nsec, sym_ptr, nsyms, __th_1);
        let __th_3 = xa_obj_coff_push_shdr(".text", text_sz, text_ptr, trel_ptr, nt_rels, 1615855648, __th_2);
        let __th_4 = xa_obj_coff_push_shdr(".rdata", 0, 0, 0, 0, 1077936192, __th_3);
        let __th_5 = xa_obj_coff_push_shdr(".data", data_sz, data_ptr, drel_ptr, nd_rels, 3226468416, __th_4);
        let __th_6 = xa_obj_coff_push_shdr(".bss", bss_sz, 0, 0, 0, 3226468480, __th_5);
        let __th_7 = xa_obj_coff_push_shdr(".xdata", xdata_sz, xdata_ptr, 0, 0, 1076887616, __th_6);
        let __th_8 = xa_obj_coff_push_shdr(".pdata", pdata_sz, pdata_ptr, prel_ptr, np_rels, 1076887616, __th_7);
        let __th_9 = xa_obj_coff_push_dw_shdrs(dw_shnames, dw_lays, __th_8);
        let __th_10 = xa_obj_coff_push_payload_patched(text_payload, tpatch_m, __th_9);
        let __th_11 = xa_obj_coff_push_reloc_tbl(trelocs, nt_rels, __th_10);
        let __th_12 = xa_obj_elf_push_zeros(pad_data, __th_11);
        let __th_13 = xa_obj_coff_push_payload_patched(data_payload, dpatch_m, __th_12);
        let __th_14 = xa_obj_coff_push_reloc_tbl(drelocs, nd_rels, __th_13);
        let __th_15 = xa_obj_elf_push_zeros(pad_xdata, __th_14);
        let __th_16 = xa_obj_elf_push_bytes_list(xdata_bytes, __th_15);
        let __th_17 = xa_obj_elf_push_zeros(pad_pdata, __th_16);
        let __th_18 = xa_obj_elf_push_bytes_list(pdata_bytes, __th_17);
        let __th_19 = xa_obj_coff_push_reloc_tbl(prelocs, np_rels, __th_18);
        let __th_20 = xa_obj_coff_push_dw_bodies(dsecs, dw_lays, __th_19);
        let __th_21 = xa_obj_elf_push_bytes_list(sym_bytes, __th_20);
        let __th_22 = xa_obj_elf_push_u32(str_sz, __th_21);
        xa_obj_elf_push_bytes_list(reverse(str_rev), __th_22)
    };
    reverse(out_rev)
}

/// Emit a complete PE/COFF AMD64 .obj byte list from an x86-64 ObjBundle (with optional 16th unwind field).
pub fn xa_obj_coff_emit(bundle0: Val) -> Val {
    xa_obj_coff_emit_with_dsecs(xa_obj_prune_bss_bundle(bundle0), None)
}

/// Win64-safe `xa_qs_chk` / `xa_qs_slow` / `xa_qs_fix` routines (forward IR): pure user-space x86-64 with
/// `lock cmpxchg` + `pause` spinwait, zero `gs:` TLS accesses, zero Linux syscalls, preserving RFLAGS and every
/// register. Both `xa_qs_chk` and `xa_qs_slow` open with `push rbp; mov rbp, rsp` (which leaves RFLAGS untouched)
/// so the SEH unwind collector emits exact `SET_FPREG` + `PUSH_NONVOL` records; `xa_qs_fix` is a frameless leaf.
pub fn xa_obj_coff_qs_routines_ir() -> Val {
    let pushfq = bytes_byte(156);
    let popfq = bytes_byte(157);
    let a0 = xa_asm(
        None,
        label("xa_qs_chk"),
        push(5),
        mov_rr(5, 4),
        ascii(pushfq),
        push(0),
        mov_rrip(0, "xa_qs_state"),
        test_rr(0, 0),
        jcc("e", ".Lxa_qs_call_slow"),
        label(".Lxa_qs_ret"),
        pop(0),
        ascii(popfq),
        pop(5),
        ret(),
        label(".Lxa_qs_call_slow"),
        call("xa_qs_slow"),
        jmp(".Lxa_qs_ret"),
        label("xa_qs_slow"),
        push(5),
        mov_rr(5, 4),
        push(3),
        push(6),
        push(7),
        push(1),
        push(2),
        push(8),
        push(9),
        push(10),
        push(11),
        lea_rip(3, "xa_qs_state"),
        label(".Lxa_qs_retry"),
        mov_rm(0, 3, 0),
        test_rr(0, 0),
        jcc("ne", ".Lxa_qs_out"),
        mov_ri(0, 0),
        mov_ri(1, 1),
        lock_cmpxchg_mr(3, 8, 1),
        jcc("ne", ".Lxa_qs_spin"),
        mov_rm(0, 3, 0),
        test_rr(0, 0),
        jcc("ne", ".Lxa_qs_unlock"),
        call("xa_qs_fix"),
        mov_ri(0, 1),
        mov_mr(3, 0, 0),
        label(".Lxa_qs_unlock"),
        mov_ri(0, 0),
        mov_mr(3, 8, 0),
        jmp(".Lxa_qs_out"),
        label(".Lxa_qs_spin"),
        pause(),
        jmp(".Lxa_qs_retry"),
        label(".Lxa_qs_out"),
        pop(11),
        pop(10),
        pop(9),
        pop(8),
        pop(2),
        pop(1),
        pop(7),
        pop(6),
        pop(3),
        pop(5),
        ret()
    );
    xa_qs_fix_ir(a0)
}

/// Emit Win64 `xa_init_program` plus lazy 8B/cell global-DAG static quote data (`xqp_all`, `.bss` `xa_qs_cells`)
/// and `xa_qs_chk`/`xa_qs_slow`/`xa_qs_fix`, returning `(modf init-ir qs-data)` (zero overhead when no static quotes).
pub fn xa_obj_coff_init_program_ir_qs(cmod: Val, top_fn: Val, tc_r15_p: Val) -> Val {
    let qmod0 = xa_cmod_upd(cmod, _code, None, _cold, None);
    let sq = if al_truthy(&(xa_cmod_sandbox_p(qmod0))) {
        None
    } else {
        xa_qs_static_quos(reverse(xa_cmod_xcmquos(qmod0)), None)
    };
    if sq.is_none() {
        let ipr = xa_obj_x64_init_program_ir_opts(cmod, top_fn, tc_r15_p);
        vec![head(ipr), tail(ipr), None]
    } else {
        let st0 = vec![
            qmod0,
            HashMap::new(),
            None,
            0,
            HashMap::new(),
            None,
            0,
            HashMap::new(),
            HashMap::new(),
            None,
            0
        ];
        let ir = xa_qs_images_loop(sq, None, st0);
        let st1 = al_at(ir, 1);
        let qmod1 = al_at(st1, 0);
        let ncells = al_at(st1, 10);
        let eager = xa_qs_eager_quos(reverse(xa_cmod_xcmquos(qmod1)), xa_qs_qid_set(sq, HashMap::new()), None);
        let ipr = xa_obj_x64_init_program_ir_for(qmod1, eager, top_fn, tc_r15_p);
        let packed = bytes_concat(reverse(al_at(st1, 9)));
        let qsd = xa_qs_data(al_at(ir, 0), al_at(st1, 5), reverse(al_at(st1, 2)), packed, ncells, qmod1);
        vec![head(ipr), xa_append_fast(tail(ipr), xa_obj_coff_qs_routines_ir()), qsd]
    }
}

/// Convert a section payload (binary string or list of byte ints) to a binary string.
// local
fn xa_obj_coff_as_str(payload: Val) -> Val {
    if stringp(payload) {
        payload
    } else {
        xa_dwc_bytes(reverse(payload))
    }
}

/// Map logical DWARF relocation target symbol to its COFF section symbol table index (sections 7..14 = syms 12..26).
// local
fn xa_obj_coff_dw_target_sym(k: Val) -> Val {
    if al_eq(k, sym("text")) {
        0
    } else if al_eq(k, sym("abbrev")) {
        12
    } else if al_eq(k, sym("info")) {
        14
    } else if al_eq(k, sym("line")) {
        16
    } else if al_eq(k, sym("ranges")) {
        18
    } else if al_eq(k, sym("frame")) {
        22
    } else if al_eq(k, sym("loc")) {
        24
    } else if al_eq(k, sym("str")) {
        26
    } else {
        panic!("{}", concat("xa-obj-coff-emit-dbg: unknown DWARF reloc target: ", k.to_string()));
    }
}

/// Convert DWARF relocs `(off ty tgt addend)` into `(coff-rels . patch-map)` using ADDR64 (1) and SECREL (11),
/// failing closed if a relocation type is unknown or its patched bytes fall outside `[0, sec-sz]`.
// local
fn xa_obj_coff_proc_dw_rels(rels: Val, sec_sz: Val, patch_m: Val, acc: Val) -> Val {
    if rels.is_none() {
        cons(reverse(acc), patch_m)
    } else {
        let r = head(rels);
        let off = nth(0, r);
        let ty = nth(1, r);
        let sidx = xa_obj_coff_dw_target_sym(nth(2, r));
        let add = nth(3, r);
        let w = (if (ty == 1) { 8 } else { (if (ty == 10) { 4 } else { panic!("{}", concat("xa-obj-coff-emit-dbg: unsupported DWARF reloc type: ", ty.to_string())) }) });
        let _bchk = if (numberp(off) && (off >= 0) && (off <= al_wrap((sec_sz - w)))) {
            true
        } else {
            panic!("{}", concat("xa-obj-coff-emit-dbg: DWARF reloc offset out of bounds: ", off.to_string()))
        };
        let rtype = (if (ty == 1) { 1 } else { 11 });
        let pm1 = if (ty == 1) {
            xa_obj_coff_patch_u64(patch_m, off, add)
        } else {
            xa_obj_coff_patch_u32(patch_m, off, add)
        };
        xa_obj_coff_proc_dw_rels(tail(rels), sec_sz, pm1, cons(vec![off, sidx, rtype], acc))
    }
}

/// Public entry point for validating and lowering DWARF relocations `(off ty tgt addend)` against section size `sec-sz`.
pub fn xa_obj_coff_dw_rels_check(rels: Val, sec_sz: Val) -> Val {
    xa_obj_coff_proc_dw_rels(rels, sec_sz, HashMap::new(), None)
}

/// Build all 8 DWARF 4 section records for Win64 COFF from assembled `.text`/`.data`, ObjBundle symbols, `-g` spec
/// and optional `extra` (`#(xdbg-tbl dctx funs ftypes)` for locals, statement lines, inlined frames and structs).
/// Returns a list of 8 records `(name payload patch-map relocs align-chars)` for `.debug_abbrev`..`.debug_str`.
// local
// !caps: (!fs-ro !try)
fn xa_obj_coff_build_dwarf(text_s: Val, data_s: Val, locals: Val, globals: Val, dbg: Val, extra: Val) -> Val {
    let bs = xa_dwo_m_bundle_syms(append(locals, globals), data_s, HashMap::new(), HashMap::new(), None);
    let lmap = al_at(bs, 0);
    let usrcs = nth(1, dbg);
    let rsrcs = nth(2, dbg);
    let sc = xa_dw_scan_sources(usrcs);
    let ctx = vec![
        lmap,
        al_at(bs, 1),
        xa_dw_lam_owners(al_at(bs, 2), HashMap::new()),
        al_at(sc, 0),
        al_at(sc, 1),
        xa_dw_scan_rt_sources(rsrcs, 1, HashMap::new(), None),
        al_wrap((rsrcs.len() + 1))
    ];
    let fs = xa_dw_fill_lines(
        xa_dw_fn_records(xa_dwc_isort(map_keys(lmap)), text_s.len(), ctx, None),
        al_at(sc, 2)
    );
    let ufs = xa_dw_filter_user(fs, true, None);
    let rfs = xa_dw_filter_user(fs, None, None);
    let disp = xa_dw_display(dbg);
    let ex = xa_dwo_build_extra(ufs, text_s, sc, extra, None, None, xa_dw_scan_structs(usrcs));
    let uss = head(ex);
    let uext = tail(ex);
    let loc_s = (if vecp(uext) { al_at(uext, 4) } else { "" });
    let l1 = xa_dwo_line(ufs, al_at(disp, 1), uss, 0);
    let l1b = xa_dwo_bytes(l1);
    let l2 = xa_dwo_line(rfs, append(al_at(disp, 3), vec!["<alien-runtime>"]), None, l1b.len());
    let line_s = concat(l1b, xa_dwo_bytes(l2));
    let rg1 = xa_dw_ranges(xa_dwo_rel_runs(ufs), None);
    let rg_s = concat(rg1, xa_dw_ranges(xa_dwo_rel_runs(rfs), None));
    let i1 = xa_dwo_cu_info(
        ufs,
        (if (al_at(disp, 1)).is_none() { "<unknown>" } else { head(al_at(disp, 1)) }),
        al_at(disp, 0),
        0,
        0,
        0,
        uext,
        xa_dw_strtab_new()
    );
    let i1b = al_at(i1, 0);
    let i2 = xa_dwo_cu_info(
        rfs,
        "<alien-runtime>",
        al_at(disp, 2),
        rg1.len(),
        l1b.len(),
        i1b.len(),
        None,
        al_at(i1, 1)
    );
    let info_s = concat(i1b, al_at(i2, 0));
    let str_s = xa_dw_strtab_bytes(al_at(i2, 1));
    let a1 = xa_dwo_aranges(xa_dw_runs(ufs, 0, None, None), 0, 0);
    let a1b = xa_dwo_bytes(a1);
    let a2 = xa_dwo_aranges(xa_dw_runs(rfs, 0, None, None), i1b.len(), a1b.len());
    let ar_s = concat(a1b, xa_dwo_bytes(a2));
    let fr = xa_dwc_debug_frame(text_s, 0, xa_dw_cfi_funcs(fs, 0, None), None);
    let fr_s = al_at(fr, 0);
    let ir = xa_obj_coff_proc_dw_rels(append(al_at(i1, 2), al_at(i2, 2)), info_s.len(), HashMap::new(), None);
    let lr = xa_obj_coff_proc_dw_rels(append(tail(l1), tail(l2)), line_s.len(), HashMap::new(), None);
    let ar = xa_obj_coff_proc_dw_rels(append(tail(a1), tail(a2)), ar_s.len(), HashMap::new(), None);
    let frr = xa_obj_coff_proc_dw_rels(xa_dwo_frame_rel(al_at(fr, 3), None), fr_s.len(), HashMap::new(), None);
    let c1 = 1108344896;
    let c8 = 1111490624;
    vec![
        vec![".debug_abbrev", xa_dw_abbrev(), HashMap::new(), None, c1],
        vec![".debug_info", info_s, tail(ir), head(ir), c1],
        vec![".debug_line", line_s, tail(lr), head(lr), c1],
        vec![".debug_ranges", rg_s, HashMap::new(), None, c1],
        vec![".debug_aranges", ar_s, tail(ar), head(ar), c1],
        vec![".debug_frame", fr_s, tail(frr), head(frr), c8],
        vec![".debug_loc", loc_s, HashMap::new(), None, c1],
        vec![".debug_str", str_s, HashMap::new(), None, c1]
    ]
}

/// Emit COFF section + aux symbol entries for DWARF sections `dsecs` from section number `secn`, returning
/// `(str-rev str-off acc shdr-names)` with inline names for <= 8 bytes or `"/<str-table-offset>"` for > 8 bytes.
// local
fn xa_obj_coff_push_dw_syms(dsecs: Val, secn: Val, str_rev: Val, str_off: Val, acc: Val, names_rev: Val) -> Val {
    if dsecs.is_none() {
        vec![str_rev, str_off, acc, reverse(names_rev)]
    } else {
        let ds = head(dsecs);
        let nm = nth(0, ds);
        let sz = (nth(1, ds)).len();
        let nr = xa_list_len(nth(3, ds));
        let shname = (if (nm.len() <= 8) { nm } else { concat("/", str_off.to_string()) });
        let _nchk = if (shname.len() <= 8) {
            true
        } else {
            panic!("{}", concat("xa-obj-coff-emit-dbg: COFF /offset section name exceeds 8 bytes: ", shname))
        };
        let sr = xa_obj_coff_push_sym(nm, 0, secn, 0, 3, 1, str_rev, str_off, acc);
        let sa = xa_obj_coff_push_aux_sec(sz, nr, secn, nth(0, sr));
        xa_obj_coff_push_dw_syms(tail(dsecs), al_wrap((secn + 1)), nth(1, sr), nth(2, sr), sa, cons(shname, names_rev))
    }
}

/// Compute `(file-off raw-ptr rel-ptr nrels pad)` layout tuples for DWARF sections `dsecs` starting at `pos`.
// local
fn xa_obj_coff_layout_dw(dsecs: Val, pos: Val, acc: Val) -> Val {
    if dsecs.is_none() {
        cons(pos, reverse(acc))
    } else {
        let ds = head(dsecs);
        let sz = (nth(1, ds)).len();
        let nr = xa_list_len(nth(3, ds));
        let al = (if (nth(4, ds) == 1111490624) { 8 } else { 4 });
        let off = xa_obj_elf_align(pos, al);
        let pad = al_wrap((off - pos));
        let rptr = (if (sz > 0) { off } else { 0 });
        let after_d = al_wrap((off + sz));
        let rel_ptr = (if (nr > 0) { after_d } else { 0 });
        let rel_sz = xa_obj_coff_reloc_tbl_sz(nr);
        xa_obj_coff_layout_dw(tail(dsecs), al_wrap((after_d + rel_sz)), cons(vec![sz, rptr, rel_ptr, nr, pad, nth(4, ds)], acc))
    }
}

/// Push 40-byte COFF section headers for DWARF sections using their `/offset` string-table names.
// local
fn xa_obj_coff_push_dw_shdrs(names: Val, lays: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let l = head(lays);
        xa_obj_coff_push_dw_shdrs(tail(names), tail(lays), xa_obj_coff_push_shdr(head(names), nth(0, l), nth(1, l), nth(2, l), nth(3, l), nth(5, l), acc))
    }
}

/// Push raw payloads (with inline reloc patches) and relocation tables for DWARF sections `dsecs`.
// local
fn xa_obj_coff_push_dw_bodies(dsecs: Val, lays: Val, acc: Val) -> Val {
    if dsecs.is_none() {
        acc
    } else {
        let ds = head(dsecs);
        let l = head(lays);
        let __th_1 = acc;
        let __th_2 = xa_obj_elf_push_zeros(nth(4, l), __th_1);
        let __th_3 = xa_obj_coff_push_payload_patched(nth(1, ds), nth(2, ds), __th_2);
        let __th_4 = xa_obj_coff_push_reloc_tbl(nth(3, ds), nth(3, l), __th_3);
        xa_obj_coff_push_dw_bodies(tail(dsecs), tail(lays), __th_4)
    }
}

/// Emit a PE/COFF AMD64 .obj byte list with DWARF 4 debug sections (`.debug_abbrev`..`.debug_str`) and 0-byte
/// `.text`/`.data`/`.bss`/`.xdata`/`.pdata` section drift vs `xa-obj-coff-emit`.
// !caps: (!fs-ro !try)
pub fn xa_obj_coff_emit_dbg(bundle0: Val, dbg: Val, extra: Val) -> Val {
    let bundle = xa_obj_prune_bss_bundle(bundle0);
    let dsecs = xa_obj_coff_build_dwarf(xa_obj_coff_as_str(xa_obj_b_text(bundle)), xa_obj_coff_as_str(xa_obj_b_data(bundle)), xa_obj_b_locals(bundle), xa_obj_b_globals(bundle), dbg, extra);
    xa_obj_coff_emit_with_dsecs(bundle, dsecs)
}

