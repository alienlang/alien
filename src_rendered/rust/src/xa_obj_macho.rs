// [Alien pure view (rust) | 45 fns, 0 structs | 0 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Pack a major.minor.patch Apple version tuple into LC_BUILD_VERSION u32 format.
pub fn xa_macho_pack_ver(major: Val, minor: Val, patch: Val) -> Val {
    (al_wrap(((major & 65535) << 16)) | (al_wrap(((minor & 255) << 8)) | (patch & 255)))
}

/// Align a non-negative byte offset up to a power-of-two boundary.
pub fn xa_macho_align_up(n: Val, align: Val) -> Val {
    let rem = (n & al_wrap((align - 1)));
    if (rem == 0) {
        n
    } else {
        al_wrap((n + al_wrap((align - rem))))
    }
}

/// Map an Apple OS string ("darwin", "ios", "ios-sim") to its Mach-O LC_BUILD_VERSION platform id.
pub fn xa_macho_platform_id(os: Val) -> Val {
    if (os == "darwin") {
        1
    } else if (os == "ios") {
        2
    } else if (os == "ios-sim") {
        7
    } else {
        panic!("{}", concat("xa-obj-macho-emit: unsupported Apple OS: ", os.to_string()));
    }
}

/// Return the default LC_BUILD_VERSION minos value for an Apple OS (14.0.0 macOS, 17.0.0 iOS/iOS-sim).
pub fn xa_macho_default_minos(os: Val) -> Val {
    if (os == "darwin") {
        xa_macho_pack_ver(14, 0, 0)
    } else {
        xa_macho_pack_ver(17, 0, 0)
    }
}

/// Map an ObjBundle section symbol (text, data, bss) to its 1-based Mach-O section ordinal.
pub fn xa_macho_sec_ord(sec: Val) -> Val {
    if al_eq(sec, sym("text")) {
        1
    } else if al_eq(sec, sym("data")) {
        2
    } else if al_eq(sec, sym("bss")) {
        3
    } else {
        panic!("{}", concat("xa-obj-macho-emit: invalid section: ", sec.to_string()));
    }
}

/// Return the segment-relative virtual address base of a 1-based Mach-O section ordinal.
pub fn xa_macho_sec_base(ord: Val, data_addr: Val, bss_addr: Val) -> Val {
    if (ord == 1) {
        0
    } else if (ord == 2) {
        data_addr
    } else if (ord == 3) {
        bss_addr
    } else {
        panic!("{}", concat("xa-obj-macho-emit: invalid section ordinal: ", ord.to_string()));
    }
}

/// Push a single unsigned byte onto a reversed byte accumulator.
pub fn xa_macho_push_u8(v: Val, acc: Val) -> Val {
    cons((v & 255), acc)
}

/// Push a 16-bit little-endian integer onto a reversed byte accumulator.
pub fn xa_macho_push_u16(v: Val, acc: Val) -> Val {
    cons(((v >> 8) & 255), cons((v & 255), acc))
}

/// Push a 32-bit little-endian integer onto a reversed byte accumulator.
pub fn xa_macho_push_u32(v: Val, acc: Val) -> Val {
    cons(((v >> 24) & 255), cons(((v >> 16) & 255), cons(((v >> 8) & 255), cons((v & 255), acc))))
}

/// Push a 64-bit little-endian integer onto a reversed byte accumulator (handles negative values via two's complement).
pub fn xa_macho_push_u64(v: Val, acc: Val) -> Val {
    let lo = (v & 4294967295);
    let hi = ((v >> 32) & 4294967295);
    xa_macho_push_u32(hi, xa_macho_push_u32(lo, acc))
}

/// Push `cnt` zero bytes onto a reversed byte accumulator.
pub fn xa_macho_push_zeros(cnt: Val, acc: Val) -> Val {
    if (cnt <= 0) {
        acc
    } else {
        xa_macho_push_zeros(al_wrap((cnt - 1)), cons(0, acc))
    }
}

/// Push ASCII characters of string `s` onto a reversed byte accumulator starting at index `i`.
pub fn xa_macho_push_str_loop(s: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        xa_macho_push_str_loop(s, al_wrap((i + 1)), n, cons((al_at(s, i) & 255), acc))
    }
}

/// Push a fixed-width NUL-padded ASCII field (e.g. 16-byte segname/sectname) onto a reversed byte accumulator.
pub fn xa_macho_push_fixed_str(s: Val, width: Val, acc: Val) -> Val {
    let n = s.len();
    let take = (if (n > width) { width } else { n });
    let a1 = xa_macho_push_str_loop(s, 0, take, acc);
    xa_macho_push_zeros(al_wrap((width - take)), a1)
}

/// Push a NUL-terminated ASCII string onto a reversed byte accumulator.
pub fn xa_macho_push_cstr(s: Val, acc: Val) -> Val {
    cons(0, xa_macho_push_str_loop(s, 0, s.len(), acc))
}

/// Push a list of byte integers onto a reversed byte accumulator.
pub fn xa_macho_push_byte_list(bs: Val, acc: Val) -> Val {
    if bs.is_none() {
        acc
    } else {
        xa_macho_push_byte_list(tail(bs), cons((head(bs) & 255), acc))
    }
}

/// Push a vector of byte integers onto a reversed byte accumulator.
pub fn xa_macho_push_byte_vec(v: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        xa_macho_push_byte_vec(v, al_wrap((i + 1)), n, cons((al_vec_ref(v, i) & 255), acc))
    }
}

/// Convert a vector of byte integers into a plain list of byte integers.
pub fn xa_macho_vec_to_list_loop(v: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        reverse(acc)
    } else {
        xa_macho_vec_to_list_loop(v, al_wrap((i + 1)), n, cons((al_vec_ref(v, i) & 255), acc))
    }
}

/// Convert a byte string into a plain list of byte integers.
pub fn xa_macho_str_to_list_loop(s: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        reverse(acc)
    } else {
        xa_macho_str_to_list_loop(s, al_wrap((i + 1)), n, cons((al_at(s, i) & 255), acc))
    }
}

/// Normalize raw section bytes (list of ints, vector of ints, or string) into a list of byte integers.
pub fn xa_macho_norm_bytes_list(bs: Val) -> Val {
    if bs.is_none() {
        None
    } else if stringp(bs) {
        xa_macho_str_to_list_loop(bs, 0, bs.len(), None)
    } else if vecp(bs) {
        xa_macho_vec_to_list_loop(bs, 0, bs.len(), None)
    } else if pairp(bs) {
        bs
    } else {
        panic!("{}", "xa-obj-macho-emit: section bytes must be list, vec, or string");
    }
}

/// Record an 8-byte little-endian 64-bit patch into an immutable offset->byte map.
pub fn xa_macho_patch_u64_map(pm: Val, off: Val, val: Val) -> Val {
    let lo = (val & 4294967295);
    let hi = ((val >> 32) & 4294967295);
    let p0 = map_put(pm, off, (lo & 255));
    let p1 = map_put(p0, al_wrap((off + 1)), ((lo >> 8) & 255));
    let p2 = map_put(p1, al_wrap((off + 2)), ((lo >> 16) & 255));
    let p3 = map_put(p2, al_wrap((off + 3)), ((lo >> 24) & 255));
    let p4 = map_put(p3, al_wrap((off + 4)), (hi & 255));
    let p5 = map_put(p4, al_wrap((off + 5)), ((hi >> 8) & 255));
    let p6 = map_put(p5, al_wrap((off + 6)), ((hi >> 16) & 255));
    map_put(p6, al_wrap((off + 7)), ((hi >> 24) & 255))
}

/// Push a byte list onto a reversed byte accumulator, applying any byte overrides from patch-map.
pub fn xa_macho_push_patched_bytes(bs: Val, idx: Val, pm: Val, acc: Val) -> Val {
    if bs.is_none() {
        acc
    } else {
        let ov = (if pm.is_none() { None } else { pm.get(idx) });
        xa_macho_push_patched_bytes(tail(bs), al_wrap((idx + 1)), pm, cons(((if ov.is_none() { head(bs) } else { ov }) & 255), acc))
    }
}

/// Deduplicate and sort a list of strings in ascending lexicographic order (insertion/merge helper).
pub fn xa_macho_dedup_strs_loop(xs: Val, seen: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let s = head(xs);
        if seen.contains_key(s) {
            xa_macho_dedup_strs_loop(tail(xs), seen, acc)
        } else {
            xa_macho_dedup_strs_loop(tail(xs), map_put(seen, s, true), cons(s, acc))
        }
    }
}

/// Merge two sorted string lists in ascending order.
pub fn xa_macho_merge_strs(a: Val, b: Val, acc: Val) -> Val {
    if a.is_none() {
        xa_append_fast(reverse(acc), b)
    } else if b.is_none() {
        xa_append_fast(reverse(acc), a)
    } else if (xa_str_cmp(head(a), head(b)) <= 0) {
        xa_macho_merge_strs(tail(a), b, cons(head(a), acc))
    } else {
        xa_macho_merge_strs(a, tail(b), cons(head(b), acc))
    }
}

/// Pairwise bottom-up merge pass over a list of sorted string runs.
pub fn xa_macho_merge_str_runs(runs: Val, acc: Val) -> Val {
    if runs.is_none() {
        reverse(acc)
    } else if tail(runs).is_none() {
        reverse(cons(head(runs), acc))
    } else {
        xa_macho_merge_str_runs(tail(tail(runs)), cons(xa_macho_merge_strs(head(runs), head(tail(runs)), None), acc))
    }
}

/// Wrap each element in a singleton run for bottom-up merge sort.
pub fn xa_macho_wrap_runs(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xa_macho_wrap_runs(tail(xs), cons(vec![head(xs)], acc))
    }
}

/// Bottom-up merge-sort driver for string runs.
pub fn xa_macho_sort_str_runs(runs: Val) -> Val {
    if runs.is_none() {
        None
    } else if tail(runs).is_none() {
        head(runs)
    } else {
        xa_macho_sort_str_runs(xa_macho_merge_str_runs(runs, None))
    }
}

/// Sort and deduplicate a list of symbol name strings deterministically.
pub fn xa_macho_sort_dedup_strs(xs: Val) -> Val {
    xa_macho_sort_str_runs(xa_macho_wrap_runs(xa_macho_dedup_strs_loop(xs, HashMap::new(), None), None))
}

/// Compare two Mach-O relocation pairs (addr . word1) for strict descending r_address order.
/// When addresses match, preserve original relative order (so ADDEND precedes PAGE21/PAGEOFF12).
pub fn xa_macho_merge_relocs(a: Val, b: Val, acc: Val) -> Val {
    if a.is_none() {
        xa_append_fast(reverse(acc), b)
    } else if b.is_none() {
        xa_append_fast(reverse(acc), a)
    } else if (head(head(a)) >= head(head(b))) {
        xa_macho_merge_relocs(tail(a), b, cons(head(a), acc))
    } else {
        xa_macho_merge_relocs(a, tail(b), cons(head(b), acc))
    }
}

/// Pairwise bottom-up merge pass over sorted relocation runs.
pub fn xa_macho_merge_reloc_runs(runs: Val, acc: Val) -> Val {
    if runs.is_none() {
        reverse(acc)
    } else if tail(runs).is_none() {
        reverse(cons(head(runs), acc))
    } else {
        xa_macho_merge_reloc_runs(tail(tail(runs)), cons(xa_macho_merge_relocs(head(runs), head(tail(runs)), None), acc))
    }
}

/// Bottom-up merge-sort driver for relocation runs.
pub fn xa_macho_sort_reloc_runs(runs: Val) -> Val {
    if runs.is_none() {
        None
    } else if tail(runs).is_none() {
        head(runs)
    } else {
        xa_macho_sort_reloc_runs(xa_macho_merge_reloc_runs(runs, None))
    }
}

/// Sort relocation entries (list of (r_address . r_word1)) in descending r_address order,
/// preserving ADDEND-before-target ordering at identical r_address.
pub fn xa_macho_sort_relocs_desc(rels: Val) -> Val {
    xa_macho_sort_reloc_runs(xa_macho_wrap_runs(rels, None))
}

/// Return the byte size of the Mach-O section identified by ordinal (1=.text, 2=.data, 3=.bss).
pub fn xa_macho_sec_size(ord: Val, sec_szs: Val) -> Val {
    if (ord == 1) {
        nth(0, sec_szs)
    } else if (ord == 2) {
        nth(1, sec_szs)
    } else {
        nth(2, sec_szs)
    }
}

/// Build local N_SECT symbol entries and a name -> (sym-idx sec-ord off) lookup map from ObjBundle.local-defs.
pub fn xa_macho_build_locals(locals: Val, idx: Val, data_addr: Val, bss_addr: Val, sec_szs: Val, loc_map: Val, syms_acc: Val) -> Val {
    if locals.is_none() {
        vec![idx, loc_map, reverse(syms_acc)]
    } else {
        let d = head(locals);
        let nm = xa_obj_sym_name(d);
        let sec = xa_obj_sym_sec(d);
        let off = xa_obj_sym_off(d);
        let ord = xa_macho_sec_ord(sec);
        let sec_sz = xa_macho_sec_size(ord, sec_szs);
        let val = al_wrap((xa_macho_sec_base(ord, data_addr, bss_addr) + off));
        let mname = concat("l_xa_", idx.to_string());
        if ((off < 0) || (off > sec_sz)) {
            panic!("{}", concat("xa-obj-macho-emit: local symbol offset out of bounds: ", nm.to_string()));
        } else if loc_map.contains_key(nm) {
            panic!("{}", concat("xa-obj-macho-emit: duplicate local symbol: ", nm.to_string()));
        } else {
            xa_macho_build_locals(tail(locals), al_wrap((idx + 1)), data_addr, bss_addr, sec_szs, map_put(loc_map, nm, vec![idx, ord, off]), cons(vec![mname, 14, ord, val], syms_acc))
        }
    }
}

/// Build external defined N_SECT|N_EXT symbol entries (with leading '_') and reject duplicate global symbols.
pub fn xa_macho_build_globals(globals: Val, idx: Val, data_addr: Val, bss_addr: Val, sec_szs: Val, glob_seen: Val, syms_acc: Val) -> Val {
    if globals.is_none() {
        vec![idx, glob_seen, reverse(syms_acc)]
    } else {
        let d = head(globals);
        let nm = xa_obj_sym_name(d);
        let sec = xa_obj_sym_sec(d);
        let off = xa_obj_sym_off(d);
        let ord = xa_macho_sec_ord(sec);
        let sec_sz = xa_macho_sec_size(ord, sec_szs);
        let val = al_wrap((xa_macho_sec_base(ord, data_addr, bss_addr) + off));
        let mname = concat("_", nm);
        if ((off < 0) || (off > sec_sz)) {
            panic!("{}", concat("xa-obj-macho-emit: global symbol offset out of bounds: ", nm.to_string()));
        } else if glob_seen.contains_key(nm) {
            panic!("{}", concat("xa-obj-macho-emit: duplicate global symbol: ", nm.to_string()));
        } else {
            xa_macho_build_globals(tail(globals), al_wrap((idx + 1)), data_addr, bss_addr, sec_szs, map_put(glob_seen, nm, idx), cons(vec![mname, 15, ord, val], syms_acc))
        }
    }
}

/// Build undefined external N_UNDF|N_EXT symbol entries (with leading '_') and name -> sym-idx map.
pub fn xa_macho_build_exts(exts: Val, idx: Val, glob_seen: Val, ext_map: Val, syms_acc: Val) -> Val {
    if exts.is_none() {
        vec![idx, ext_map, reverse(syms_acc)]
    } else {
        let nm = head(exts);
        let mname = concat("_", nm);
        if glob_seen.contains_key(nm) {
            panic!("{}", concat("xa-obj-macho-emit: external symbol collides with defined global: ", nm.to_string()));
        } else {
            xa_macho_build_exts(tail(exts), al_wrap((idx + 1)), glob_seen, map_put(ext_map, nm, idx), cons(vec![mname, 1, 0, 0], syms_acc))
        }
    }
}

/// Pack the second 32-bit word of a Mach-O relocation_info entry.
pub fn xa_macho_reloc_word1(symnum: Val, pcrel: Val, rlen: Val, ext: Val, rtype: Val) -> Val {
    ((symnum & 16777215) | (al_wrap(((pcrel & 1) << 24)) | (al_wrap(((rlen & 3) << 25)) | (al_wrap(((ext & 1) << 27)) | al_wrap(((rtype & 15) << 28))))))
}

/// Validate that a signed addend fits in ARM64_RELOC_ADDEND's 24-bit signed field [-8388608, 8388607].
pub fn xa_macho_chk_addend24(addend: Val, sym_name: Val) -> Val {
    if ((addend >= -8388608) && (addend <= 8388607)) {
        (addend & 16777215)
    } else {
        panic!("{}", concat("xa-obj-macho-emit: ARM64_RELOC_ADDEND out of 24-bit signed range (", addend.to_string(), ") for symbol ", sym_name.to_string()));
    }
}

/// Resolve a relocation target (sym-kind, sym-name) to (sym-idx . base-off), failing closed if missing.
pub fn xa_macho_resolve_target(skind: Val, sname: Val, loc_map: Val, ext_map: Val) -> Val {
    if al_eq(skind, sym("ext")) {
        let eidx = ext_map.get(sname);
        if eidx.is_none() {
            panic!("{}", concat("xa-obj-macho-emit: missing external symbol in ext-syms: ", sname.to_string()));
        } else {
            cons(eidx, 0)
        }
    } else if (al_eq(skind, sym("text")) || al_eq(skind, sym("data")) || al_eq(skind, sym("bss"))) {
        let linfo = loc_map.get(sname);
        if linfo.is_none() {
            panic!("{}", concat("xa-obj-macho-emit: internal reloc target missing from local-defs: ", sname.to_string()));
        } else {
            let want_ord = xa_macho_sec_ord(skind);
            if (!(nth(1, linfo) == want_ord)) {
                panic!("{}", concat("xa-obj-macho-emit: local symbol section mismatch for ", sname.to_string()));
            } else {
                cons(nth(0, linfo), nth(2, linfo))
            }
        }
    } else {
        panic!("{}", concat("xa-obj-macho-emit: invalid relocation sym-kind: ", skind.to_string()));
    }
}

/// Encode all .text relocations into Mach-O relocation_info pairs, validating ranges and alignments.
pub fn xa_macho_encode_trelocs(trelocs: Val, text_sz: Val, loc_map: Val, ext_map: Val, acc: Val) -> Val {
    if trelocs.is_none() {
        xa_macho_sort_relocs_desc(reverse(acc))
    } else {
        let r = head(trelocs);
        let off = xa_obj_tr_off(r);
        let kind = xa_obj_tr_kind(r);
        let skind = xa_obj_tr_skind(r);
        let sname = xa_obj_tr_sname(r);
        let addend = xa_obj_tr_addend(r);
        if ((off < 0) || ((off + 4) > text_sz) || (!((off & 3) == 0))) {
            panic!("{}", concat("xa-obj-macho-emit: invalid .text reloc offset ", off.to_string(), " for ", sname.to_string()));
        } else {
            let tgt = xa_macho_resolve_target(skind, sname, loc_map, ext_map);
            let sidx = head(tgt);
            let base_off = tail(tgt);
            if (al_eq(kind, sym("a64-call26")) || al_eq(kind, sym("a64-jump26"))) {
                if (!(addend == 0)) {
                    panic!("{}", concat("xa-obj-macho-emit: non-zero addend on branch26 for ", sname.to_string()));
                } else {
                    let w1 = xa_macho_reloc_word1(sidx, 1, 2, 1, 2);
                    xa_macho_encode_trelocs(tail(trelocs), text_sz, loc_map, ext_map, cons(cons(off, w1), acc))
                }
            } else if al_eq(kind, sym("a64-adrp")) {
                let w_pg = xa_macho_reloc_word1(sidx, 1, 2, 1, 3);
                let acc1 = if (addend == 0) {
                    acc
                } else {
                    {
                        let a24 = xa_macho_chk_addend24(addend, sname);
                        cons(cons(off, xa_macho_reloc_word1(a24, 0, 2, 0, 10)), acc)
                    }
                };
                xa_macho_encode_trelocs(tail(trelocs), text_sz, loc_map, ext_map, cons(cons(off, w_pg), acc1))
            } else if (al_eq(kind, sym("a64-add-lo12")) ||
                al_eq(kind, sym("a64-ldst64-lo12")) ||
                al_eq(kind, sym("a64-ldst32-lo12")) ||
                al_eq(kind, sym("a64-ldst16-lo12")) ||
                al_eq(kind, sym("a64-ldst8-lo12"))) {
                let eff_off = (base_off + addend);
                let _al = (if al_eq(kind, sym("a64-ldst64-lo12")) { if ((eff_off & 7) == 0) {
                    true
                } else {
                    panic!("{}", concat("xa-obj-macho-emit: unaligned ldst64-lo12 for ", sname.to_string()))
                } } else { (if al_eq(kind, sym("a64-ldst32-lo12")) { if ((eff_off & 3) == 0) {
                    true
                } else {
                    panic!("{}", concat("xa-obj-macho-emit: unaligned ldst32-lo12 for ", sname.to_string()))
                } } else { (if al_eq(kind, sym("a64-ldst16-lo12")) { if ((eff_off & 1) == 0) {
                    true
                } else {
                    panic!("{}", concat("xa-obj-macho-emit: unaligned ldst16-lo12 for ", sname.to_string()))
                } } else { true }) }) });
                let w_lo = xa_macho_reloc_word1(sidx, 0, 2, 1, 4);
                let acc1 = if (addend == 0) {
                    acc
                } else {
                    {
                        let a24 = xa_macho_chk_addend24(addend, sname);
                        cons(cons(off, xa_macho_reloc_word1(a24, 0, 2, 0, 10)), acc)
                    }
                };
                xa_macho_encode_trelocs(tail(trelocs), text_sz, loc_map, ext_map, cons(cons(off, w_lo), acc1))
            } else {
                panic!("{}", concat("xa-obj-macho-emit: unsupported AArch64 text reloc kind: ", kind.to_string()));
            }
        }
    }
}

/// Encode all .data 64-bit pointer relocations into ARM64_RELOC_UNSIGNED pairs and record addend patches.
pub fn xa_macho_encode_drelocs(drelocs: Val, data_sz: Val, loc_map: Val, ext_map: Val, pm: Val, acc: Val) -> Val {
    if drelocs.is_none() {
        cons(pm, xa_macho_sort_relocs_desc(reverse(acc)))
    } else {
        let r = head(drelocs);
        let off = xa_obj_dr_off(r);
        let skind = xa_obj_dr_skind(r);
        let sname = xa_obj_dr_sname(r);
        let addend = xa_obj_dr_addend(r);
        if ((off < 0) || ((off + 8) > data_sz)) {
            panic!("{}", concat("xa-obj-macho-emit: invalid .data reloc offset ", off.to_string(), " for ", sname.to_string()));
        } else {
            let tgt = xa_macho_resolve_target(skind, sname, loc_map, ext_map);
            let sidx = head(tgt);
            let pm1 = xa_macho_patch_u64_map(pm, off, addend);
            let w1 = xa_macho_reloc_word1(sidx, 0, 3, 1, 0);
            xa_macho_encode_drelocs(tail(drelocs), data_sz, loc_map, ext_map, pm1, cons(cons(off, w1), acc))
        }
    }
}

/// Build the NUL-terminated string table and assign n_strx offsets to each symbol record (name n_type n_sect n_value).
pub fn xa_macho_build_strtab(syms: Val, cur_off: Val, str_acc: Val, nlist_acc: Val) -> Val {
    if syms.is_none() {
        let pad = al_wrap((xa_macho_align_up(cur_off, 8) - cur_off));
        let str_acc2 = xa_macho_push_zeros(pad, str_acc);
        vec![al_wrap((cur_off + pad)), str_acc2, reverse(nlist_acc)]
    } else {
        let s = head(syms);
        let nm = nth(0, s);
        let nty = nth(1, s);
        let nsec = nth(2, s);
        let nval = nth(3, s);
        let slen = al_wrap((nm.len() + 1));
        let str_acc1 = xa_macho_push_cstr(nm, str_acc);
        xa_macho_build_strtab(tail(syms), al_wrap((cur_off + slen)), str_acc1, cons(vec![cur_off, nty, nsec, nval], nlist_acc))
    }
}

/// Push an 80-byte Mach-O section_64 header onto the reversed byte accumulator.
pub fn xa_macho_push_sect64(sectname: Val, segname: Val, addr: Val, sz: Val, off: Val, align: Val, reloff: Val, nreloc: Val, flags: Val, acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = xa_macho_push_fixed_str(sectname, 16, __th_1);
    let __th_3 = xa_macho_push_fixed_str(segname, 16, __th_2);
    let __th_4 = xa_macho_push_u64(addr, __th_3);
    let __th_5 = xa_macho_push_u64(sz, __th_4);
    let __th_6 = xa_macho_push_u32(off, __th_5);
    let __th_7 = xa_macho_push_u32(align, __th_6);
    let __th_8 = xa_macho_push_u32(reloff, __th_7);
    let __th_9 = xa_macho_push_u32(nreloc, __th_8);
    let __th_10 = xa_macho_push_u32(flags, __th_9);
    let __th_11 = xa_macho_push_u32(0, __th_10);
    let __th_12 = xa_macho_push_u32(0, __th_11);
    xa_macho_push_u32(0, __th_12)
}

/// Push a list of Mach-O relocation_info (r_address . r_word1) pairs onto the reversed byte accumulator.
pub fn xa_macho_push_relocs(rels: Val, acc: Val) -> Val {
    if rels.is_none() {
        acc
    } else {
        let r = head(rels);
        xa_macho_push_relocs(tail(rels), xa_macho_push_u32(tail(r), xa_macho_push_u32(head(r), acc)))
    }
}

/// Push a list of nlist_64 records (n_strx n_type n_sect n_value) onto the reversed byte accumulator.
pub fn xa_macho_push_nlists(nlists: Val, acc: Val) -> Val {
    if nlists.is_none() {
        acc
    } else {
        let nl = head(nlists);
        xa_macho_push_nlists(tail(nlists), {
            let __th_1 = acc;
            let __th_2 = xa_macho_push_u32(nth(0, nl), __th_1);
            let __th_3 = xa_macho_push_u8(nth(1, nl), __th_2);
            let __th_4 = xa_macho_push_u8(nth(2, nl), __th_3);
            let __th_5 = xa_macho_push_u16(0, __th_4);
            xa_macho_push_u64(nth(3, nl), __th_5)
        })
    }
}

/// Emit a standard Mach-O 64-bit ARM64 relocatable object (MH_OBJECT) byte list from an ObjBundle.
pub fn xa_obj_macho_emit(bundle: Val) -> Val {
    let arch = xa_obj_b_arch(bundle);
    let os = xa_obj_b_os(bundle);
    let _chk_arch = if (arch == "aarch64") {
        true
    } else {
        panic!("{}", concat("xa-obj-macho-emit: unsupported arch: ", arch.to_string()))
    };
    let plat = xa_macho_platform_id(os);
    let minos0 = xa_obj_b_minos(bundle);
    let minos = (if (numberp(minos0) && (minos0 > 0)) { minos0 } else { xa_macho_default_minos(os) });
    let sdk0 = xa_obj_b_sdk(bundle);
    let sdk = (if (numberp(sdk0) && (sdk0 > 0)) { sdk0 } else { 0 });
    let text_bs = xa_macho_norm_bytes_list(xa_obj_b_text(bundle));
    let data_bs = xa_macho_norm_bytes_list(xa_obj_b_data(bundle));
    let text_sz = xa_list_len(text_bs);
    let data_sz = xa_list_len(data_bs);
    let bss_sz = {
        let b = xa_obj_b_bss(bundle);
        if (numberp(b) && (b > 0)) {
            b
        } else {
            0
        }
    };
    let fileoff = 480;
    let data_addr = xa_macho_align_up(text_sz, 16);
    let text_pad = al_wrap((data_addr - text_sz));
    let data_off = al_wrap((fileoff + data_addr));
    let bss_addr = xa_macho_align_up(al_wrap((data_addr + data_sz)), 16);
    let vmsize = al_wrap((bss_addr + bss_sz));
    let filesize = al_wrap((al_wrap((data_off + data_sz)) - fileoff));
    let sec_szs = vec![text_sz, data_sz, bss_sz];
    let loc_res = xa_macho_build_locals(xa_obj_b_locals(bundle), 0, data_addr, bss_addr, sec_szs, HashMap::new(), None);
    let n_loc = nth(0, loc_res);
    let loc_map = nth(1, loc_res);
    let loc_syms = nth(2, loc_res);
    let glob_res = xa_macho_build_globals(xa_obj_b_globals(bundle), n_loc, data_addr, bss_addr, sec_szs, HashMap::new(), None);
    let after_glob = nth(0, glob_res);
    let glob_seen = nth(1, glob_res);
    let n_extdef = al_wrap((after_glob - n_loc));
    let glob_syms = nth(2, glob_res);
    let exts_sorted = xa_macho_sort_dedup_strs(xa_obj_b_exts(bundle));
    let ext_res = xa_macho_build_exts(exts_sorted, after_glob, glob_seen, HashMap::new(), None);
    let nsyms = nth(0, ext_res);
    let ext_map = nth(1, ext_res);
    let ext_syms = nth(2, ext_res);
    let n_undef = al_wrap((nsyms - after_glob));
    let all_syms = xa_append_fast(loc_syms, xa_append_fast(glob_syms, ext_syms));
    let trel_enc = xa_macho_encode_trelocs(xa_obj_b_trelocs(bundle), text_sz, loc_map, ext_map, None);
    let drel_res = xa_macho_encode_drelocs(xa_obj_b_drelocs(bundle), data_sz, loc_map, ext_map, HashMap::new(), None);
    let data_pm = head(drel_res);
    let drel_enc = tail(drel_res);
    let n_trel = xa_list_len(trel_enc);
    let n_drel = xa_list_len(drel_enc);
    let after_data = al_wrap((data_off + data_sz));
    let rel_base = xa_macho_align_up(after_data, 8);
    let rel_pad = al_wrap((rel_base - after_data));
    let trel_off = (if (n_trel > 0) { rel_base } else { 0 });
    let drel_base = al_wrap((rel_base + al_wrap((n_trel * 8))));
    let drel_off = (if (n_drel > 0) { drel_base } else { 0 });
    let sym_off = xa_macho_align_up(al_wrap((drel_base + al_wrap((n_drel * 8)))), 8);
    let str_off = al_wrap((sym_off + al_wrap((nsyms * 16))));
    let st_res = xa_macho_build_strtab(all_syms, 1, vec![0], None);
    let str_sz = nth(0, st_res);
    let str_bytes_rev = nth(1, st_res);
    let nlists = nth(2, st_res);
    let a0 = {
        let __th_1 = None;
        let __th_2 = xa_macho_push_u32(4277009103, __th_1);
        let __th_3 = xa_macho_push_u32(16777228, __th_2);
        let __th_4 = xa_macho_push_u32(0, __th_3);
        let __th_5 = xa_macho_push_u32(1, __th_4);
        let __th_6 = xa_macho_push_u32(4, __th_5);
        let __th_7 = xa_macho_push_u32(440, __th_6);
        let __th_8 = xa_macho_push_u32(0, __th_7);
        xa_macho_push_u32(0, __th_8)
    };
    let a1 = {
        let __th_1 = a0;
        let __th_2 = xa_macho_push_u32(25, __th_1);
        let __th_3 = xa_macho_push_u32(312, __th_2);
        let __th_4 = xa_macho_push_fixed_str("", 16, __th_3);
        let __th_5 = xa_macho_push_u64(0, __th_4);
        let __th_6 = xa_macho_push_u64(vmsize, __th_5);
        let __th_7 = xa_macho_push_u64(fileoff, __th_6);
        let __th_8 = xa_macho_push_u64(filesize, __th_7);
        let __th_9 = xa_macho_push_u32(7, __th_8);
        let __th_10 = xa_macho_push_u32(7, __th_9);
        let __th_11 = xa_macho_push_u32(3, __th_10);
        xa_macho_push_u32(0, __th_11)
    };
    let a2 = {
        let __th_1 = a1;
        let __th_2 = xa_macho_push_sect64("__text", "__TEXT", 0, text_sz, fileoff, 4, trel_off, n_trel, 2147484672, __th_1);
        let __th_3 = xa_macho_push_sect64("__data", "__DATA", data_addr, data_sz, data_off, 4, drel_off, n_drel, 0, __th_2);
        xa_macho_push_sect64("__bss", "__DATA", bss_addr, bss_sz, 0, 4, 0, 0, 1, __th_3)
    };
    let a3 = {
        let __th_1 = a2;
        let __th_2 = xa_macho_push_u32(50, __th_1);
        let __th_3 = xa_macho_push_u32(24, __th_2);
        let __th_4 = xa_macho_push_u32(plat, __th_3);
        let __th_5 = xa_macho_push_u32(minos, __th_4);
        let __th_6 = xa_macho_push_u32(sdk, __th_5);
        xa_macho_push_u32(0, __th_6)
    };
    let a4 = {
        let __th_1 = a3;
        let __th_2 = xa_macho_push_u32(2, __th_1);
        let __th_3 = xa_macho_push_u32(24, __th_2);
        let __th_4 = xa_macho_push_u32(sym_off, __th_3);
        let __th_5 = xa_macho_push_u32(nsyms, __th_4);
        let __th_6 = xa_macho_push_u32(str_off, __th_5);
        xa_macho_push_u32(str_sz, __th_6)
    };
    let a5 = {
        let __th_1 = a4;
        let __th_2 = xa_macho_push_u32(11, __th_1);
        let __th_3 = xa_macho_push_u32(80, __th_2);
        let __th_4 = xa_macho_push_u32(0, __th_3);
        let __th_5 = xa_macho_push_u32(n_loc, __th_4);
        let __th_6 = xa_macho_push_u32(n_loc, __th_5);
        let __th_7 = xa_macho_push_u32(n_extdef, __th_6);
        let __th_8 = xa_macho_push_u32(after_glob, __th_7);
        let __th_9 = xa_macho_push_u32(n_undef, __th_8);
        xa_macho_push_zeros(48, __th_9)
    };
    let a6 = {
        let __th_1 = a5;
        let __th_2 = xa_macho_push_zeros(8, __th_1);
        let __th_3 = xa_macho_push_byte_list(text_bs, __th_2);
        let __th_4 = xa_macho_push_zeros(text_pad, __th_3);
        let __th_5 = xa_macho_push_patched_bytes(data_bs, 0, data_pm, __th_4);
        xa_macho_push_zeros(rel_pad, __th_5)
    };
    let a7 = {
        let __th_1 = a6;
        let __th_2 = xa_macho_push_relocs(trel_enc, __th_1);
        let __th_3 = xa_macho_push_relocs(drel_enc, __th_2);
        xa_macho_push_nlists(nlists, __th_3)
    };
    let out_rev = xa_append_fast(str_bytes_rev, a7);
    reverse(out_rev)
}

