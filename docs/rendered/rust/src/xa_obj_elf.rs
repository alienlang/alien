// [Alien pure view (rust) | 116 fns, 0 structs | 1 effectful]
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
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Construct a unified relocatable object bundle consumed by ELF64 and Mach-O emitters.
pub fn xa_obj_mk_bundle(arch: Val, os: Val, obj_fmt: Val, lib_p: Val, lib_pfx: Val, minos: Val, sdk: Val, text_bytes: Val, data_bytes: Val, bss_size: Val, text_relocs: Val, data_relocs: Val, local_defs: Val, global_defs: Val, ext_syms: Val) -> Val {
    vec![
        arch,
        os,
        obj_fmt,
        lib_p,
        lib_pfx,
        minos,
        sdk,
        text_bytes,
        data_bytes,
        bss_size,
        text_relocs,
        data_relocs,
        local_defs,
        global_defs,
        ext_syms
    ]
}

/// Accessors for ObjBundle fields (arch..ext-syms).
pub fn xa_obj_b_arch(b: Val) -> Val {
    nth(0, b)
}

/// Return the OS name string ("linux", "darwin", "ios", "ios-sim") of an ObjBundle.
pub fn xa_obj_b_os(b: Val) -> Val {
    nth(1, b)
}

/// Return the object format string ("elf64" or "macho64") of an ObjBundle.
pub fn xa_obj_b_fmt(b: Val) -> Val {
    nth(2, b)
}

/// Return non-nil when the ObjBundle targets library mode (--lib).
pub fn xa_obj_b_lib_p(b: Val) -> Val {
    nth(3, b)
}

/// Return the --lib-prefix string for lifecycle symbol exports.
pub fn xa_obj_b_lib_pfx(b: Val) -> Val {
    nth(4, b)
}

/// Return the packed Apple minos version (major<<16 | minor<<8 | patch) or 0.
pub fn xa_obj_b_minos(b: Val) -> Val {
    nth(5, b)
}

/// Return the packed Apple sdk version (major<<16 | minor<<8 | patch) or 0.
pub fn xa_obj_b_sdk(b: Val) -> Val {
    nth(6, b)
}

/// Return the raw .text byte list/vector of an ObjBundle.
pub fn xa_obj_b_text(b: Val) -> Val {
    nth(7, b)
}

/// Return the raw .data byte list/vector of an ObjBundle.
pub fn xa_obj_b_data(b: Val) -> Val {
    nth(8, b)
}

/// Return the .bss byte size of an ObjBundle.
pub fn xa_obj_b_bss(b: Val) -> Val {
    nth(9, b)
}

/// Return the list of text-section relocation descriptors.
pub fn xa_obj_b_trelocs(b: Val) -> Val {
    nth(10, b)
}

/// Return the list of data-section 64-bit pointer relocation descriptors.
pub fn xa_obj_b_drelocs(b: Val) -> Val {
    nth(11, b)
}

/// Return the list of local symbol definitions (required for every internal reloc target).
pub fn xa_obj_b_locals(b: Val) -> Val {
    nth(12, b)
}

/// Return the list of global exported symbol definitions (unprefixed logical C names).
pub fn xa_obj_b_globals(b: Val) -> Val {
    nth(13, b)
}

/// Return the deduplicated list of external undefined C symbol names (unprefixed).
pub fn xa_obj_b_exts(b: Val) -> Val {
    nth(14, b)
}

/// Construct one .text relocation record: (off kind sym-kind sym-name addend next-off).
pub fn xa_obj_mk_treloc(off: Val, kind: Val, sym_kind: Val, sym_name: Val, addend: Val, next_off: Val) -> Val {
    vec![off, kind, sym_kind, sym_name, addend, next_off]
}

/// Return the byte offset inside .text of a text relocation record.
pub fn xa_obj_tr_off(r: Val) -> Val {
    nth(0, r)
}

/// Return the relocation kind symbol (x64-plt32, x64-pc32, a64-call26, a64-adrp, etc.).
pub fn xa_obj_tr_kind(r: Val) -> Val {
    nth(1, r)
}

/// Return the target section/binding symbol (ext, text, data, bss).
pub fn xa_obj_tr_skind(r: Val) -> Val {
    nth(2, r)
}

/// Return the logical target symbol name string.
pub fn xa_obj_tr_sname(r: Val) -> Val {
    nth(3, r)
}

/// Return the signed byte addend of a text relocation record.
pub fn xa_obj_tr_addend(r: Val) -> Val {
    nth(4, r)
}

/// Return the byte offset of the instruction immediately following this relocation.
pub fn xa_obj_tr_nextoff(r: Val) -> Val {
    nth(5, r)
}

/// Construct one .data 64-bit pointer relocation record: (off sym-kind sym-name addend).
pub fn xa_obj_mk_dreloc(off: Val, sym_kind: Val, sym_name: Val, addend: Val) -> Val {
    vec![off, sym_kind, sym_name, addend]
}

/// Return the byte offset inside .data of a data relocation record.
pub fn xa_obj_dr_off(r: Val) -> Val {
    nth(0, r)
}

/// Return the target section/binding symbol (ext, text, data, bss).
pub fn xa_obj_dr_skind(r: Val) -> Val {
    nth(1, r)
}

/// Return the logical target symbol name string.
pub fn xa_obj_dr_sname(r: Val) -> Val {
    nth(2, r)
}

/// Return the signed byte addend of a data relocation record.
pub fn xa_obj_dr_addend(r: Val) -> Val {
    nth(3, r)
}

/// Construct one symbol definition record: (name sec off size kind).
pub fn xa_obj_mk_sym(name: Val, sec: Val, off: Val, size: Val, kind: Val) -> Val {
    vec![name, sec, off, size, kind]
}

/// Return the symbol name string of a symbol definition record.
pub fn xa_obj_sym_name(s: Val) -> Val {
    nth(0, s)
}

/// Return the section symbol (text, data, bss) of a symbol definition record.
pub fn xa_obj_sym_sec(s: Val) -> Val {
    nth(1, s)
}

/// Return the section-relative byte offset of a symbol definition record.
pub fn xa_obj_sym_off(s: Val) -> Val {
    nth(2, s)
}

/// Return the byte size of a symbol definition record.
pub fn xa_obj_sym_size(s: Val) -> Val {
    nth(3, s)
}

/// Return the symbol kind (func or obj) of a symbol definition record.
pub fn xa_obj_sym_kind(s: Val) -> Val {
    nth(4, s)
}

/// Return the optional human-readable display name of a symbol definition record, falling back to its internal name.
pub fn xa_obj_sym_display_name(s: Val) -> Val {
    if (xa_list_len(s) >= 6) {
        nth(5, s)
    } else {
        nth(0, s)
    }
}

/// Map a relocation target label to its object-file symbol name: numeric AIR block labels (catch-return handlers,
/// jump-table arms) become local `.Lxa_blk_<n>` symbols, string labels keep their name.
pub fn xa_obj_lbl_name(lbl: Val) -> Val {
    if stringp(lbl) {
        lbl
    } else {
        concat(".Lxa_blk_", lbl.to_string())
    }
}

/// Return the section offset recorded for lbl in a label map whose values are offsets or (offset . extra) pairs.
pub fn xa_obj_lbl_off(m: Val, lbl: Val) -> Val {
    let info = m.get(lbl);
    if pairp(info) {
        head(info)
    } else {
        info
    }
}

/// Add one local def for numeric block label nm (text if text-m holds it, else data) unless seen already.
pub fn xa_obj_num_lbl_def(nm: Val, text_m: Val, data_m: Val, seen: Val, defs: Val) -> Val {
    if seen.contains_key(nm) {
        defs
    } else if text_m.contains_key(nm) {
        cons(
            xa_obj_mk_sym(xa_obj_lbl_name(nm), sym("text"), xa_obj_lbl_off(text_m, nm), 0, sym("func")),
            defs
        )
    } else if data_m.contains_key(nm) {
        cons(
            xa_obj_mk_sym(xa_obj_lbl_name(nm), sym("data"), xa_obj_lbl_off(data_m, nm), 0, sym("obj")),
            defs
        )
    } else {
        panic!("{}", concat("xa-obj: relocation against undefined block label ", nm.to_string()));
    }
}

/// Rename numeric block-label targets of text relocations to `.Lxa_blk_<n>`, collecting one local def per label.
/// Returns (renamed-relocs new-defs seen).
pub fn xa_obj_map_num_trelocs(rels: Val, text_m: Val, data_m: Val, seen: Val, defs: Val, acc: Val) -> Val {
    if rels.is_none() {
        vec![reverse(acc), defs, seen]
    } else {
        let r = head(rels);
        let nm = xa_obj_tr_sname(r);
        if stringp(nm) {
            xa_obj_map_num_trelocs(tail(rels), text_m, data_m, seen, defs, cons(r, acc))
        } else {
            xa_obj_map_num_trelocs(tail(rels), text_m, data_m, map_put(seen, nm, true), xa_obj_num_lbl_def(nm, text_m, data_m, seen, defs), cons(
                xa_obj_mk_treloc(xa_obj_tr_off(r), xa_obj_tr_kind(r), xa_obj_tr_skind(r), xa_obj_lbl_name(nm), xa_obj_tr_addend(r), xa_obj_tr_nextoff(r)),
                acc
            ))
        }
    }
}

/// Data-relocation twin of xa-obj-map-num-trelocs. Returns (renamed-relocs new-defs seen).
pub fn xa_obj_map_num_drelocs(rels: Val, text_m: Val, data_m: Val, seen: Val, defs: Val, acc: Val) -> Val {
    if rels.is_none() {
        vec![reverse(acc), defs, seen]
    } else {
        let r = head(rels);
        let nm = xa_obj_dr_sname(r);
        if stringp(nm) {
            xa_obj_map_num_drelocs(tail(rels), text_m, data_m, seen, defs, cons(r, acc))
        } else {
            xa_obj_map_num_drelocs(tail(rels), text_m, data_m, map_put(seen, nm, true), xa_obj_num_lbl_def(nm, text_m, data_m, seen, defs), cons(
                xa_obj_mk_dreloc(xa_obj_dr_off(r), xa_obj_dr_skind(r), xa_obj_lbl_name(nm), xa_obj_dr_addend(r)),
                acc
            ))
        }
    }
}

/// Emit little-endian unsigned 16-bit integer bytes onto reversed byte accumulator.
pub fn xa_obj_elf_push_u16(v: Val, acc: Val) -> Val {
    cons(((v >> 8) & 255), cons((v & 255), acc))
}

/// Emit little-endian unsigned 32-bit integer bytes onto reversed byte accumulator.
pub fn xa_obj_elf_push_u32(v: Val, acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = cons((v & 255), __th_1);
    let __th_3 = cons(((v >> 8) & 255), __th_2);
    let __th_4 = cons(((v >> 16) & 255), __th_3);
    cons(((v >> 24) & 255), __th_4)
}

/// Emit little-endian 64-bit integer (signed or unsigned, including negative addends) onto reversed byte accumulator.
pub fn xa_obj_elf_push_u64(v: Val, acc: Val) -> Val {
    if ((v >= 0) && (v <= 1152921504606846975)) {
        let lo = (v & 4294967295);
        let hi = (v >> 32);
        xa_obj_elf_push_u32(hi, xa_obj_elf_push_u32(lo, acc))
    } else {
        let u = (if (v < 0) { (v + 18446744073709551616i128) } else { v });
        let lo = al_mod(u, 4294967296);
        let hi = al_mod(al_div((u - lo), 4294967296), 4294967296);
        xa_obj_elf_push_u32(hi, xa_obj_elf_push_u32(lo, acc))
    }
}

/// Emit n zero bytes onto reversed byte accumulator.
pub fn xa_obj_elf_push_zeros(n: Val, acc: Val) -> Val {
    if (n <= 0) {
        acc
    } else {
        xa_obj_elf_push_zeros(al_wrap((n - 1)), cons(0, acc))
    }
}

/// Push ASCII/raw bytes of string s onto reversed byte accumulator, optionally followed by a NUL terminator.
pub fn xa_obj_elf_push_str_loop(s: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        xa_obj_elf_push_str_loop(s, al_wrap((i + 1)), n, cons(al_at(s, i), acc))
    }
}

/// Push string bytes with a trailing NUL byte onto reversed byte accumulator.
pub fn xa_obj_elf_push_cstr(s: Val, acc: Val) -> Val {
    cons(0, xa_obj_elf_push_str_loop(s, 0, s.len(), acc))
}

/// Close a reversed block of small byte strings into one string pushed onto the reversed done list (no-op when empty).
pub fn xa_obj_elf_close_blk(blk: Val, done: Val) -> Val {
    if blk.is_none() {
        done
    } else {
        cons(bytes_concat(reverse(blk)), done)
    }
}

/// Join a reversed list of finished chunk strings into one flat string ("" when empty).
pub fn xa_obj_elf_join_done(done: Val) -> Val {
    if done.is_none() {
        ""
    } else {
        bytes_concat(reverse(done))
    }
}

/// Encode a 64-bit signed or unsigned integer as an 8-byte little-endian string.
pub fn xa_obj_elf_u64_str(v: Val) -> Val {
    if ((v >= -1152921504606846976) && (v <= 1152921504606846975)) {
        bytes_u64(v)
    } else {
        let r = al_mod(v, 18446744073709551616i128);
        bytes_u64((if (r < 0) { (r + 18446744073709551616i128) } else { r }))
    }
}

/// Stream a byte-integer list into a flat string in bounded 4 KiB blocks (avoids per-byte cons OOM on large objects).
pub fn xa_obj_elf_blist_str_loop(bs: Val, blk: Val, nblk: Val, done: Val) -> Val {
    if bs.is_none() {
        xa_obj_elf_join_done(xa_obj_elf_close_blk(blk, done))
    } else if (nblk >= 1024) {
        xa_obj_elf_blist_str_loop(bs, None, 0, xa_obj_elf_close_blk(blk, done))
    } else if ((!tail(bs).is_none()) && (!tail(tail(bs)).is_none()) && (!tail(tail(tail(bs))).is_none())) {
        let w = ((head(bs) & 255) | (al_wrap(((head(tail(bs)) & 255) << 8)) | (al_wrap(((head(tail(tail(bs))) & 255) << 16)) | al_wrap(((head(tail(tail(tail(bs)))) & 255) << 24)))));
        xa_obj_elf_blist_str_loop(tail(tail(tail(tail(bs)))), cons(bytes_u32(w), blk), al_wrap((nblk + 1)), done)
    } else {
        xa_obj_elf_blist_str_loop(tail(bs), cons(bytes_byte((head(bs) & 255)), blk), al_wrap((nblk + 1)), done)
    }
}

/// Stream a byte-integer vector directly into a flat string in bounded 4 KiB blocks without building a byte list.
pub fn xa_obj_elf_vec_str_loop(v: Val, i: Val, n: Val, blk: Val, nblk: Val, done: Val) -> Val {
    if (i >= n) {
        xa_obj_elf_join_done(xa_obj_elf_close_blk(blk, done))
    } else if (nblk >= 1024) {
        xa_obj_elf_vec_str_loop(v, i, n, None, 0, xa_obj_elf_close_blk(blk, done))
    } else if (al_wrap((i + 4)) <= n) {
        let w = ((al_vec_ref(v, i) & 255) | (al_wrap(((al_vec_ref(v, al_wrap((i + 1))) & 255) << 8)) | (al_wrap(((al_vec_ref(v, al_wrap((i + 2))) & 255) << 16)) | al_wrap(((al_vec_ref(v, al_wrap((i + 3))) & 255) << 24)))));
        xa_obj_elf_vec_str_loop(v, al_wrap((i + 4)), n, cons(bytes_u32(w), blk), al_wrap((nblk + 1)), done)
    } else {
        xa_obj_elf_vec_str_loop(v, al_wrap((i + 1)), n, cons(bytes_byte((al_vec_ref(v, i) & 255)), blk), al_wrap((nblk + 1)), done)
    }
}

/// Normalize a section payload (nil, binary string, byte list, or byte vec) into one flat byte string.
pub fn xa_obj_elf_payload_str(p: Val) -> Val {
    if p.is_none() {
        ""
    } else if stringp(p) {
        p
    } else if pairp(p) {
        xa_obj_elf_blist_str_loop(p, None, 0, None)
    } else if vecp(p) {
        xa_obj_elf_vec_str_loop(p, 0, p.len(), None, 0, None)
    } else {
        panic!("{}", "xa-obj-elf-emit: section payload must be byte list, string, or vec");
    }
}

/// Return a flat string of n zero bytes (used for small ELF section alignment pads).
pub fn xa_obj_elf_zeros_str(n: Val) -> Val {
    if (n <= 0) {
        ""
    } else {
        xa_obj_elf_blist_str_loop(xa_obj_elf_push_zeros(n, None), None, 0, None)
    }
}

/// Push a byte list in forward order onto reversed byte accumulator (retained for COFF/small-buffer callers).
pub fn xa_obj_elf_push_bytes_list(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        xa_obj_elf_push_bytes_list(tail(xs), cons((head(xs) & 255), acc))
    }
}

/// Normalize raw section payload (list of byte ints, binary string, or vec) into a reversed byte accumulator.
pub fn xa_obj_elf_push_vec_loop(v: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        xa_obj_elf_push_vec_loop(v, al_wrap((i + 1)), n, cons((al_vec_ref(v, i) & 255), acc))
    }
}

/// Return the byte length of a section payload (list, string, or vec).
pub fn xa_obj_elf_payload_len(p: Val) -> Val {
    if p.is_none() {
        0
    } else if pairp(p) {
        xa_list_len(p)
    } else if stringp(p) {
        p.len()
    } else if vecp(p) {
        p.len()
    } else {
        panic!("{}", "xa-obj-elf-emit: section payload must be byte list, string, or vec");
    }
}

/// Append a section payload (list, string, or vec) onto reversed byte accumulator.
pub fn xa_obj_elf_push_payload(p: Val, acc: Val) -> Val {
    if p.is_none() {
        acc
    } else if pairp(p) {
        xa_obj_elf_push_bytes_list(p, acc)
    } else if stringp(p) {
        xa_obj_elf_push_str_loop(p, 0, p.len(), acc)
    } else if vecp(p) {
        xa_obj_elf_push_vec_loop(p, 0, p.len(), acc)
    } else {
        panic!("{}", "xa-obj-elf-emit: unsupported section payload");
    }
}

/// Round n up to a multiple of align (power of two).
pub fn xa_obj_elf_align(n: Val, align: Val) -> Val {
    let mask = al_wrap((align - 1));
    (al_wrap((n + mask)) & al_wrap((0 - align)))
}

/// Map logical section symbol (text, data, bss) to its ELF64 section header index (1, 2, 3).
pub fn xa_obj_elf_sec_shndx(sec: Val) -> Val {
    if (al_eq(sec, sym("text")) || (sec == "text")) {
        1
    } else if (al_eq(sec, sym("data")) || (sec == "data")) {
        2
    } else if (al_eq(sec, sym("bss")) || (sec == "bss")) {
        3
    } else {
        panic!("{}", concat("xa-obj-elf-emit: invalid section ", sec.to_string()));
    }
}

/// Return byte size of section sec from (text-sz data-sz bss-sz).
pub fn xa_obj_elf_sec_size(sec: Val, text_sz: Val, data_sz: Val, bss_sz: Val) -> Val {
    if (al_eq(sec, sym("text")) || (sec == "text")) {
        text_sz
    } else if (al_eq(sec, sym("data")) || (sec == "data")) {
        data_sz
    } else if (al_eq(sec, sym("bss")) || (sec == "bss")) {
        bss_sz
    } else {
        panic!("{}", concat("xa-obj-elf-emit: invalid section ", sec.to_string()));
    }
}

/// Map symbol kind (func, obj, notype) to ELF64 STT_* constant.
pub fn xa_obj_elf_sym_type(kind: Val) -> Val {
    if (al_eq(kind, sym("func")) || (kind == "func")) {
        2
    } else if (al_eq(kind, sym("obj")) || (kind == "obj")) {
        1
    } else {
        0
    }
}

/// Insert string into sorted unique list using xa-str-cmp.
pub fn xa_obj_elf_insert_sorted(s: Val, xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        xa_rev_prepend(acc, vec![s])
    } else if (s == head(xs)) {
        xa_rev_prepend(acc, xs)
    } else if (xa_str_cmp(s, head(xs)) < 0) {
        xa_rev_prepend(acc, cons(s, xs))
    } else {
        xa_obj_elf_insert_sorted(s, tail(xs), cons(head(xs), acc))
    }
}

/// Deduplicate and sort external symbol name strings deterministically.
pub fn xa_obj_elf_sort_unique_strs(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        xa_obj_elf_sort_unique_strs(tail(xs), xa_obj_elf_insert_sorted(head(xs), acc, None))
    }
}

/// Build a lookup map of local-defs (name -> sym-rec) and validate section bounds.
pub fn xa_obj_elf_index_locals(defs: Val, text_sz: Val, data_sz: Val, bss_sz: Val, m: Val) -> Val {
    if defs.is_none() {
        m
    } else {
        let d = head(defs);
        let nm = xa_obj_sym_name(d);
        let sec = xa_obj_sym_sec(d);
        let off = xa_obj_sym_off(d);
        let sz = xa_obj_sym_size(d);
        let lim = xa_obj_elf_sec_size(sec, text_sz, data_sz, bss_sz);
        if ((off < 0) || (off > lim) || (sz < 0) || ((off + sz) > lim)) {
            panic!("{}", concat("xa-obj-elf-emit: local symbol out of section bounds: ", nm));
        } else {
            xa_obj_elf_index_locals(tail(defs), text_sz, data_sz, bss_sz, map_put(m, nm, d))
        }
    }
}

/// Validate global-defs for duplicates and section bounds, returning a set map of global names.
pub fn xa_obj_elf_check_globals(defs: Val, text_sz: Val, data_sz: Val, bss_sz: Val, seen: Val) -> Val {
    if defs.is_none() {
        seen
    } else {
        let d = head(defs);
        let nm = xa_obj_sym_name(d);
        let sec = xa_obj_sym_sec(d);
        let off = xa_obj_sym_off(d);
        let sz = xa_obj_sym_size(d);
        let lim = xa_obj_elf_sec_size(sec, text_sz, data_sz, bss_sz);
        if seen.contains_key(nm) {
            panic!("{}", concat("xa-obj-elf-emit: duplicate global symbol: ", nm));
        } else if ((off < 0) || (off > lim) || (sz < 0) || ((off + sz) > lim)) {
            panic!("{}", concat("xa-obj-elf-emit: global symbol out of section bounds: ", nm));
        } else {
            xa_obj_elf_check_globals(tail(defs), text_sz, data_sz, bss_sz, map_put(seen, nm, true))
        }
    }
}

/// Verify no external symbol collides with a defined global symbol.
pub fn xa_obj_elf_check_exts(exts: Val, gseen: Val) -> Val {
    if exts.is_none() {
        true
    } else if gseen.contains_key(head(exts)) {
        panic!("{}", concat("xa-obj-elf-emit: external symbol collides with global definition: ", head(exts)));
    } else {
        xa_obj_elf_check_exts(tail(exts), gseen)
    }
}

/// Intern a symbol name into the .strtab builder state (off-map . (next-off . rev-bytes)).
pub fn xa_obj_elf_strtab_add(s: Val, st: Val) -> Val {
    let om = head(st);
    let hit = om.get(s);
    if (!hit.is_none()) {
        cons(hit, st)
    } else {
        let rest = tail(st);
        let off = head(rest);
        let rbytes = tail(rest);
        let nbytes = xa_obj_elf_push_cstr(s, rbytes);
        let noff = al_wrap((off + al_wrap((s.len() + 1))));
        cons(off, cons(map_put(om, s, off), cons(noff, nbytes)))
    }
}

/// Intern a symbol name into the chunked .strtab state (off-map next-off blk nblk done).
pub fn xa_obj_elf_strtab_add_blk(s: Val, st: Val) -> Val {
    let om = nth(0, st);
    let hit = om.get(s);
    if (!hit.is_none()) {
        cons(hit, st)
    } else {
        let off = nth(1, st);
        let blk0 = nth(2, st);
        let n0 = nth(3, st);
        let done0 = nth(4, st);
        let flush = (n0 >= 1024);
        let blk = (if al_truthy(&(flush)) { None } else { blk0 });
        let n = (if al_truthy(&(flush)) { 0 } else { n0 });
        let done = (if al_truthy(&(flush)) { xa_obj_elf_close_blk(blk0, done0) } else { done0 });
        let blk1 = cons(bytes_byte(0), cons(s, blk));
        let noff = al_wrap((off + al_wrap((s.len() + 1))));
        cons(off, vec![map_put(om, s, off), noff, blk1, al_wrap((n + 2)), done])
    }
}

/// Finalize a chunked .strtab builder state into one flat byte string.
pub fn xa_obj_elf_strtab_finish(st: Val) -> Val {
    xa_obj_elf_join_done(xa_obj_elf_close_blk(nth(2, st), nth(4, st)))
}

/// Finalize a bounded-block chunk writer state (blk nblk done) into one flat byte string.
pub fn xa_obj_elf_blk_finish(st: Val) -> Val {
    xa_obj_elf_join_done(xa_obj_elf_close_blk(nth(0, st), nth(2, st)))
}

/// Encode one 24-byte Elf64_Sym entry onto reversed byte accumulator.
pub fn xa_obj_elf_push_sym(st_name: Val, st_info: Val, st_other: Val, st_shndx: Val, st_value: Val, st_size: Val, acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = xa_obj_elf_push_u32(st_name, __th_1);
    let __th_3 = cons((st_info & 255), __th_2);
    let __th_4 = cons((st_other & 255), __th_3);
    let __th_5 = xa_obj_elf_push_u16(st_shndx, __th_4);
    let __th_6 = xa_obj_elf_push_u64(st_value, __th_5);
    xa_obj_elf_push_u64(st_size, __th_6)
}

/// Append one 24-byte Elf64_Sym entry onto a bounded-block chunk writer state (blk nblk done).
pub fn xa_obj_elf_symblk_push(st_name: Val, st_info: Val, st_other: Val, st_shndx: Val, st_value: Val, st_size: Val, sym_st: Val) -> Val {
    let blk0 = nth(0, sym_st);
    let n0 = nth(1, sym_st);
    let done0 = nth(2, sym_st);
    let flush = (n0 >= 512);
    let blk = (if al_truthy(&(flush)) { None } else { blk0 });
    let n = (if al_truthy(&(flush)) { 0 } else { n0 });
    let done = (if al_truthy(&(flush)) { xa_obj_elf_close_blk(blk0, done0) } else { done0 });
    let w1 = ((st_info & 255) | (al_wrap(((st_other & 255) << 8)) | al_wrap(((st_shndx & 65535) << 16))));
    let blk1 = cons(
        xa_obj_elf_u64_str(st_size),
        cons(
            xa_obj_elf_u64_str(st_value),
            cons(bytes_u32(w1), cons(bytes_u32((st_name & 4294967295)), blk))
        )
    );
    vec![blk1, al_wrap((n + 1)), done]
}

/// Append local or global defined symbols to chunked .symtab and .strtab, returning (sym-st . str-st).
pub fn xa_obj_elf_emit_def_syms_blk(defs: Val, bind: Val, sym_st: Val, str_st: Val) -> Val {
    if defs.is_none() {
        cons(sym_st, str_st)
    } else {
        let d = head(defs);
        let nm = (if (bind == 0) { xa_obj_sym_display_name(d) } else { xa_obj_sym_name(d) });
        let shndx = xa_obj_elf_sec_shndx(xa_obj_sym_sec(d));
        let off = xa_obj_sym_off(d);
        let sz = xa_obj_sym_size(d);
        let stt = xa_obj_elf_sym_type(xa_obj_sym_kind(d));
        let info = (al_wrap((bind << 4)) | stt);
        let sr = xa_obj_elf_strtab_add_blk(nm, str_st);
        let nsym = xa_obj_elf_symblk_push(head(sr), info, 0, shndx, off, sz, sym_st);
        xa_obj_elf_emit_def_syms_blk(tail(defs), bind, nsym, tail(sr))
    }
}

/// Append undefined external symbols to chunked .symtab and .strtab, recording name -> symtab index.
pub fn xa_obj_elf_emit_ext_syms_blk(exts: Val, idx: Val, ext_idx_m: Val, sym_st: Val, str_st: Val) -> Val {
    if exts.is_none() {
        vec![ext_idx_m, sym_st, str_st]
    } else {
        let nm = head(exts);
        let sr = xa_obj_elf_strtab_add_blk(nm, str_st);
        let nsym = xa_obj_elf_symblk_push(head(sr), 16, 0, 0, 0, 0, sym_st);
        xa_obj_elf_emit_ext_syms_blk(tail(exts), al_wrap((idx + 1)), map_put(ext_idx_m, nm, idx), nsym, tail(sr))
    }
}

/// Append local or global defined symbols to .symtab and .strtab, returning (rev-sym-bytes . strtab-st).
pub fn xa_obj_elf_emit_def_syms(defs: Val, bind: Val, sym_acc: Val, str_st: Val) -> Val {
    if defs.is_none() {
        cons(sym_acc, str_st)
    } else {
        let d = head(defs);
        let nm = (if (bind == 0) { xa_obj_sym_display_name(d) } else { xa_obj_sym_name(d) });
        let shndx = xa_obj_elf_sec_shndx(xa_obj_sym_sec(d));
        let off = xa_obj_sym_off(d);
        let sz = xa_obj_sym_size(d);
        let stt = xa_obj_elf_sym_type(xa_obj_sym_kind(d));
        let info = (al_wrap((bind << 4)) | stt);
        let sr = xa_obj_elf_strtab_add(nm, str_st);
        let nsym = xa_obj_elf_push_sym(head(sr), info, 0, shndx, off, sz, sym_acc);
        xa_obj_elf_emit_def_syms(tail(defs), bind, nsym, tail(sr))
    }
}

/// Append undefined external symbols to .symtab and .strtab, recording name -> symtab index.
pub fn xa_obj_elf_emit_ext_syms(exts: Val, idx: Val, ext_idx_m: Val, sym_acc: Val, str_st: Val) -> Val {
    if exts.is_none() {
        vec![ext_idx_m, sym_acc, str_st]
    } else {
        let nm = head(exts);
        let sr = xa_obj_elf_strtab_add(nm, str_st);
        let nsym = xa_obj_elf_push_sym(head(sr), 16, 0, 0, 0, 0, sym_acc);
        xa_obj_elf_emit_ext_syms(tail(exts), al_wrap((idx + 1)), map_put(ext_idx_m, nm, idx), nsym, tail(sr))
    }
}

/// Encode one 24-byte Elf64_Rela entry onto reversed byte accumulator.
pub fn xa_obj_elf_push_rela(r_off: Val, sym_idx: Val, r_type: Val, r_addend: Val, acc: Val) -> Val {
    let r_info = ((sym_idx * 4294967296) + r_type);
    let __th_1 = acc;
    let __th_2 = xa_obj_elf_push_u64(r_off, __th_1);
    let __th_3 = xa_obj_elf_push_u64(r_info, __th_2);
    xa_obj_elf_push_u64(r_addend, __th_3)
}

/// Append one 24-byte Elf64_Rela entry onto a bounded-block chunk writer state (blk nblk done).
pub fn xa_obj_elf_relablk_push(r_off: Val, sym_idx: Val, r_type: Val, r_addend: Val, rela_st: Val) -> Val {
    let blk0 = nth(0, rela_st);
    let n0 = nth(1, rela_st);
    let done0 = nth(2, rela_st);
    let flush = (n0 >= 512);
    let blk = (if al_truthy(&(flush)) { None } else { blk0 });
    let n = (if al_truthy(&(flush)) { 0 } else { n0 });
    let done = (if al_truthy(&(flush)) { xa_obj_elf_close_blk(blk0, done0) } else { done0 });
    let blk1 = cons(
        xa_obj_elf_u64_str(r_addend),
        cons(
            bytes_u32((sym_idx & 4294967295)),
            cons(bytes_u32((r_type & 4294967295)), cons(xa_obj_elf_u64_str(r_off), blk))
        )
    );
    vec![blk1, al_wrap((n + 1)), done]
}

/// Fail-closed check that addend fits within small PIC signed 32-bit range (±2 GiB).
pub fn xa_obj_elf_chk_pic_addend(a: Val, ctx: Val) -> Val {
    if ((a < -2147483648) || (a > 2147483647)) {
        panic!("{}", concat("xa-obj-elf-emit: small-PIC addend overflow in ", concat(ctx, concat(": ", a.to_string()))));
    } else {
        a
    }
}

/// Resolve an internal relocation target symbol against local-defs, verifying existence and section match.
pub fn xa_obj_elf_resolve_local(skind: Val, sname: Val, local_m: Val) -> Val {
    let ldef = local_m.get(sname);
    if ldef.is_none() {
        panic!("{}", concat("xa-obj-elf-emit: unresolved internal reloc symbol: ", sname));
    } else {
        let lsec = xa_obj_sym_sec(ldef);
        if (!(xa_obj_elf_sec_shndx(lsec) == xa_obj_elf_sec_shndx(skind))) {
            panic!("{}", concat("xa-obj-elf-emit: section mismatch for symbol ", concat(sname, concat(": expected ", concat(skind.to_string(), concat(", got ", lsec.to_string()))))));
        } else {
            cons(xa_obj_elf_sec_shndx(skind), xa_obj_sym_off(ldef))
        }
    }
}

/// Resolve an external relocation symbol against the undefined symbol index map.
pub fn xa_obj_elf_resolve_ext(sname: Val, ext_idx_m: Val) -> Val {
    let idx = ext_idx_m.get(sname);
    if idx.is_none() {
        panic!("{}", concat("xa-obj-elf-emit: unresolved external symbol: ", sname));
    } else {
        idx
    }
}

/// Validate and resolve one x86-64 .text relocation record into (off sym-idx r-type r-addend).
pub fn xa_obj_elf_decode_x64_treloc(r: Val, text_sz: Val, local_m: Val, ext_idx_m: Val) -> Val {
    let off = xa_obj_tr_off(r);
    let kind = xa_obj_tr_kind(r);
    let skind = xa_obj_tr_skind(r);
    let sname = xa_obj_tr_sname(r);
    let addend = xa_obj_tr_addend(r);
    let nextoff = xa_obj_tr_nextoff(r);
    let delta = (if (nextoff > off) { al_wrap((nextoff - off)) } else { 4 });
    if ((off < 0) || ((off + 4) > text_sz)) {
        panic!("{}", concat("xa-obj-elf-emit: x86-64 text reloc offset out of bounds: ", off.to_string()));
    } else if (al_eq(kind, sym("x64-plt32")) || (kind == "x64-plt32")) {
        if (al_eq(skind, sym("ext")) || (skind == "ext")) {
            let sidx = xa_obj_elf_resolve_ext(sname, ext_idx_m);
            let ra = al_wrap((addend - delta));
            xa_obj_elf_chk_pic_addend(ra, sname);
            vec![off, sidx, 4, ra]
        } else {
            let lr = xa_obj_elf_resolve_local(skind, sname, local_m);
            let ra = al_wrap(((tail(lr) + addend) - delta));
            xa_obj_elf_chk_pic_addend(ra, sname);
            vec![off, head(lr), 4, ra]
        }
    } else if (al_eq(kind, sym("x64-pc32")) || (kind == "x64-pc32")) {
        if (al_eq(skind, sym("ext")) || (skind == "ext")) {
            let sidx = xa_obj_elf_resolve_ext(sname, ext_idx_m);
            let ra = al_wrap((addend - delta));
            xa_obj_elf_chk_pic_addend(ra, sname);
            vec![off, sidx, 2, ra]
        } else {
            let lr = xa_obj_elf_resolve_local(skind, sname, local_m);
            let ra = al_wrap(((tail(lr) + addend) - delta));
            xa_obj_elf_chk_pic_addend(ra, sname);
            vec![off, head(lr), 2, ra]
        }
    } else {
        panic!("{}", concat("xa-obj-elf-emit: unsupported x86-64 text reloc kind: ", kind.to_string()));
    }
}

/// Encode one x86-64 .text relocation record onto reversed .rela.text byte accumulator.
pub fn xa_obj_elf_emit_x64_treloc(r: Val, text_sz: Val, local_m: Val, ext_idx_m: Val, acc: Val) -> Val {
    let d = xa_obj_elf_decode_x64_treloc(r, text_sz, local_m, ext_idx_m);
    xa_obj_elf_push_rela(nth(0, d), nth(1, d), nth(2, d), nth(3, d), acc)
}

/// Validate and resolve one AArch64 .text relocation record into (off sym-idx r-type r-addend).
pub fn xa_obj_elf_decode_a64_treloc(r: Val, text_sz: Val, local_m: Val, ext_idx_m: Val) -> Val {
    let off = xa_obj_tr_off(r);
    let kind = xa_obj_tr_kind(r);
    let skind = xa_obj_tr_skind(r);
    let sname = xa_obj_tr_sname(r);
    let addend = xa_obj_tr_addend(r);
    if ((off < 0) || ((off + 4) > text_sz) || (!((off & 3) == 0))) {
        panic!("{}", concat("xa-obj-elf-emit: AArch64 text reloc offset invalid/unaligned: ", off.to_string()));
    } else if (al_eq(kind, sym("a64-call26")) ||
        (kind == "a64-call26") ||
        al_eq(kind, sym("a64-jump26")) ||
        (kind == "a64-jump26")) {
        let rtype = (if (al_eq(kind, sym("a64-call26")) || (kind == "a64-call26")) { 283 } else { 282 });
        if (al_eq(skind, sym("ext")) || (skind == "ext")) {
            let sidx = xa_obj_elf_resolve_ext(sname, ext_idx_m);
            xa_obj_elf_chk_pic_addend(addend, sname);
            vec![off, sidx, rtype, addend]
        } else {
            let lr = xa_obj_elf_resolve_local(skind, sname, local_m);
            let ra = (tail(lr) + addend);
            xa_obj_elf_chk_pic_addend(ra, sname);
            vec![off, head(lr), rtype, ra]
        }
    } else if (al_eq(kind, sym("a64-adrp")) ||
        (kind == "a64-adrp") ||
        al_eq(kind, sym("a64-add-lo12")) ||
        (kind == "a64-add-lo12") ||
        al_eq(kind, sym("a64-ldst64-lo12")) ||
        (kind == "a64-ldst64-lo12") ||
        al_eq(kind, sym("a64-ldst32-lo12")) ||
        (kind == "a64-ldst32-lo12") ||
        al_eq(kind, sym("a64-ldst16-lo12")) ||
        (kind == "a64-ldst16-lo12") ||
        al_eq(kind, sym("a64-ldst8-lo12")) ||
        (kind == "a64-ldst8-lo12")) {
        let lr = xa_obj_elf_resolve_local(skind, sname, local_m);
        let sidx = head(lr);
        let ra = (tail(lr) + addend);
        let rtype = (if (al_eq(kind, sym("a64-adrp")) || (kind == "a64-adrp")) { 275 } else { (if (al_eq(kind, sym("a64-add-lo12")) || (kind == "a64-add-lo12")) { 277 } else { (if (al_eq(kind, sym("a64-ldst64-lo12")) || (kind == "a64-ldst64-lo12")) { if (!((ra & 7) == 0)) {
            panic!("{}", concat("xa-obj-elf-emit: misaligned 8B target for a64-ldst64-lo12: ", sname))
        } else {
            286
        } } else { (if (al_eq(kind, sym("a64-ldst32-lo12")) || (kind == "a64-ldst32-lo12")) { if (!((ra & 3) == 0)) {
            panic!("{}", concat("xa-obj-elf-emit: misaligned 4B target for a64-ldst32-lo12: ", sname))
        } else {
            285
        } } else { (if (al_eq(kind, sym("a64-ldst16-lo12")) || (kind == "a64-ldst16-lo12")) { if (!((ra & 1) == 0)) {
            panic!("{}", concat("xa-obj-elf-emit: misaligned 2B target for a64-ldst16-lo12: ", sname))
        } else {
            284
        } } else { 278 }) }) }) }) });
        xa_obj_elf_chk_pic_addend(ra, sname);
        vec![off, sidx, rtype, ra]
    } else {
        panic!("{}", concat("xa-obj-elf-emit: unsupported AArch64 text reloc kind: ", kind.to_string()));
    }
}

/// Encode one AArch64 .text relocation record onto reversed .rela.text byte accumulator.
pub fn xa_obj_elf_emit_a64_treloc(r: Val, text_sz: Val, local_m: Val, ext_idx_m: Val, acc: Val) -> Val {
    let d = xa_obj_elf_decode_a64_treloc(r, text_sz, local_m, ext_idx_m);
    xa_obj_elf_push_rela(nth(0, d), nth(1, d), nth(2, d), nth(3, d), acc)
}

/// Encode all .text relocations into reversed .rela.text byte list.
pub fn xa_obj_elf_emit_trelocs(trelocs: Val, is_x64: Val, text_sz: Val, local_m: Val, ext_idx_m: Val, acc: Val) -> Val {
    if trelocs.is_none() {
        acc
    } else {
        let nacc = if al_truthy(&(is_x64)) {
            xa_obj_elf_emit_x64_treloc(head(trelocs), text_sz, local_m, ext_idx_m, acc)
        } else {
            xa_obj_elf_emit_a64_treloc(head(trelocs), text_sz, local_m, ext_idx_m, acc)
        };
        xa_obj_elf_emit_trelocs(tail(trelocs), is_x64, text_sz, local_m, ext_idx_m, nacc)
    }
}

/// Stream all .text relocations into a flat .rela.text byte string in bounded 512-entry blocks.
pub fn xa_obj_elf_emit_trelocs_str(trelocs: Val, is_x64: Val, text_sz: Val, local_m: Val, ext_idx_m: Val, rela_st: Val) -> Val {
    if trelocs.is_none() {
        xa_obj_elf_blk_finish(rela_st)
    } else {
        let d = if al_truthy(&(is_x64)) {
            xa_obj_elf_decode_x64_treloc(head(trelocs), text_sz, local_m, ext_idx_m)
        } else {
            xa_obj_elf_decode_a64_treloc(head(trelocs), text_sz, local_m, ext_idx_m)
        };
        let nst = xa_obj_elf_relablk_push(nth(0, d), nth(1, d), nth(2, d), nth(3, d), rela_st);
        xa_obj_elf_emit_trelocs_str(tail(trelocs), is_x64, text_sz, local_m, ext_idx_m, nst)
    }
}

/// Encode all .data 64-bit pointer relocations into reversed .rela.data byte list.
pub fn xa_obj_elf_emit_drelocs(drelocs: Val, rtype: Val, data_sz: Val, local_m: Val, ext_idx_m: Val, acc: Val) -> Val {
    if drelocs.is_none() {
        acc
    } else {
        let r = head(drelocs);
        let off = xa_obj_dr_off(r);
        let skind = xa_obj_dr_skind(r);
        let sname = xa_obj_dr_sname(r);
        let addend = xa_obj_dr_addend(r);
        if ((off < 0) || ((off + 8) > data_sz)) {
            panic!("{}", concat("xa-obj-elf-emit: data reloc offset out of bounds: ", off.to_string()));
        } else {
            let nacc = if (al_eq(skind, sym("ext")) || (skind == "ext")) {
                xa_obj_elf_push_rela(off, xa_obj_elf_resolve_ext(sname, ext_idx_m), rtype, addend, acc)
            } else {
                {
                    let lr = xa_obj_elf_resolve_local(skind, sname, local_m);
                    xa_obj_elf_push_rela(off, head(lr), rtype, (tail(lr) + addend), acc)
                }
            };
            xa_obj_elf_emit_drelocs(tail(drelocs), rtype, data_sz, local_m, ext_idx_m, nacc)
        }
    }
}

/// Stream all .data 64-bit pointer relocations into a flat .rela.data byte string in bounded 512-entry blocks.
pub fn xa_obj_elf_emit_drelocs_str(drelocs: Val, rtype: Val, data_sz: Val, local_m: Val, ext_idx_m: Val, rela_st: Val) -> Val {
    if drelocs.is_none() {
        xa_obj_elf_blk_finish(rela_st)
    } else {
        let r = head(drelocs);
        let off = xa_obj_dr_off(r);
        let skind = xa_obj_dr_skind(r);
        let sname = xa_obj_dr_sname(r);
        let addend = xa_obj_dr_addend(r);
        if ((off < 0) || ((off + 8) > data_sz)) {
            panic!("{}", concat("xa-obj-elf-emit: data reloc offset out of bounds: ", off.to_string()));
        } else {
            let nst = if (al_eq(skind, sym("ext")) || (skind == "ext")) {
                xa_obj_elf_relablk_push(off, xa_obj_elf_resolve_ext(sname, ext_idx_m), rtype, addend, rela_st)
            } else {
                {
                    let lr = xa_obj_elf_resolve_local(skind, sname, local_m);
                    xa_obj_elf_relablk_push(off, head(lr), rtype, (tail(lr) + addend), rela_st)
                }
            };
            xa_obj_elf_emit_drelocs_str(tail(drelocs), rtype, data_sz, local_m, ext_idx_m, nst)
        }
    }
}

/// Encode the 64-byte Elf64_Ehdr for ET_REL onto reversed byte accumulator.
pub fn xa_obj_elf_push_ehdr(e_machine: Val, shoff: Val, shnum: Val, shstrndx: Val, acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = cons(127, __th_1);
    let __th_3 = cons(69, __th_2);
    let __th_4 = cons(76, __th_3);
    let __th_5 = cons(70, __th_4);
    let __th_6 = cons(2, __th_5);
    let __th_7 = cons(1, __th_6);
    let __th_8 = cons(1, __th_7);
    let __th_9 = cons(0, __th_8);
    let __th_10 = xa_obj_elf_push_zeros(8, __th_9);
    let __th_11 = xa_obj_elf_push_u16(1, __th_10);
    let __th_12 = xa_obj_elf_push_u16(e_machine, __th_11);
    let __th_13 = xa_obj_elf_push_u32(1, __th_12);
    let __th_14 = xa_obj_elf_push_u64(0, __th_13);
    let __th_15 = xa_obj_elf_push_u64(0, __th_14);
    let __th_16 = xa_obj_elf_push_u64(shoff, __th_15);
    let __th_17 = xa_obj_elf_push_u32(0, __th_16);
    let __th_18 = xa_obj_elf_push_u16(64, __th_17);
    let __th_19 = xa_obj_elf_push_u16(0, __th_18);
    let __th_20 = xa_obj_elf_push_u16(0, __th_19);
    let __th_21 = xa_obj_elf_push_u16(64, __th_20);
    let __th_22 = xa_obj_elf_push_u16(shnum, __th_21);
    xa_obj_elf_push_u16(shstrndx, __th_22)
}

/// Encode one 64-byte Elf64_Shdr entry onto reversed byte accumulator.
pub fn xa_obj_elf_push_shdr(sh_name: Val, sh_type: Val, sh_flags: Val, sh_addr: Val, sh_off: Val, sh_size: Val, sh_link: Val, sh_info: Val, sh_align: Val, sh_entsz: Val, acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = xa_obj_elf_push_u32(sh_name, __th_1);
    let __th_3 = xa_obj_elf_push_u32(sh_type, __th_2);
    let __th_4 = xa_obj_elf_push_u64(sh_flags, __th_3);
    let __th_5 = xa_obj_elf_push_u64(sh_addr, __th_4);
    let __th_6 = xa_obj_elf_push_u64(sh_off, __th_5);
    let __th_7 = xa_obj_elf_push_u64(sh_size, __th_6);
    let __th_8 = xa_obj_elf_push_u32(sh_link, __th_7);
    let __th_9 = xa_obj_elf_push_u32(sh_info, __th_8);
    let __th_10 = xa_obj_elf_push_u64(sh_align, __th_9);
    xa_obj_elf_push_u64(sh_entsz, __th_10)
}

/// Return true if symbol name nm is a private assembler label (.L*) that should be omitted from .symtab
/// (keeping .Lxa_blk_* catch-return block symbols visible).
pub fn xa_obj_elf_private_lbl_p(nm: Val) -> Val {
    (
        (nm.len() >= 2) &&
        (
            (al_at(nm, 0) == 46) &&
            (
                (al_at(nm, 1) == 76) &&
                (!((nm.len() >= 9) &&
                    ((&nm[0..9] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == ".Lxa_blk_")))
            )
        )
    )
}

/// Filter out local-defs whose internal names are already exported in global-defs, plus private .L* labels,
/// so .symtab has no duplicate LOCAL+GLOBAL entries or trampoline label bloat.
pub fn xa_obj_elf_filter_locals(defs: Val, gseen: Val, acc: Val) -> Val {
    if defs.is_none() {
        reverse(acc)
    } else {
        let d = head(defs);
        let nm = xa_obj_sym_name(d);
        xa_obj_elf_filter_locals(tail(defs), gseen, if (gseen.contains_key(nm) || al_truthy(&(xa_obj_elf_private_lbl_p(nm)))) {
            acc
        } else {
            cons(d, acc)
        })
    }
}

/// True for a `func` symbol in .text that names a code entry (not a `.L*` block or private label).
pub fn xa_obj_elf_entry_func_p(d: Val) -> Val {
    let nm = xa_obj_sym_name(d);
    (
        (xa_obj_elf_sym_type(xa_obj_sym_kind(d)) == 2) &&
        (
            (xa_obj_elf_sec_shndx(xa_obj_sym_sec(d)) == 1) &&
            (stringp(nm) && (!((nm.len() >= 1) && (al_at(nm, 0) == 46))))
        )
    )
}

/// Offsets of the code-entry `func` symbols of `defs`, prepended to `acc`.
pub fn xa_obj_elf_func_offs(defs: Val, acc: Val) -> Val {
    if defs.is_none() {
        acc
    } else if al_truthy(&(xa_obj_elf_entry_func_p(head(defs)))) {
        xa_obj_elf_func_offs(tail(defs), cons(xa_obj_sym_off(head(defs)), acc))
    } else {
        xa_obj_elf_func_offs(tail(defs), acc)
    }
}

/// Merge two ascending integer lists, dropping duplicates.
pub fn xa_obj_elf_merge_ints(a: Val, b: Val, acc: Val) -> Val {
    if a.is_none() {
        xa_rev_prepend(acc, b)
    } else if b.is_none() {
        xa_rev_prepend(acc, a)
    } else if (head(a) < head(b)) {
        xa_obj_elf_merge_ints(tail(a), b, cons(head(a), acc))
    } else if (head(a) > head(b)) {
        xa_obj_elf_merge_ints(a, tail(b), cons(head(b), acc))
    } else {
        xa_obj_elf_merge_ints(tail(a), tail(b), cons(head(a), acc))
    }
}

/// One pairwise merge pass over a list of ascending runs.
pub fn xa_obj_elf_merge_runs(runs: Val, acc: Val) -> Val {
    if runs.is_none() {
        reverse(acc)
    } else if tail(runs).is_none() {
        reverse(cons(head(runs), acc))
    } else {
        xa_obj_elf_merge_runs(tail(tail(runs)), cons(xa_obj_elf_merge_ints(head(runs), head(tail(runs)), None), acc))
    }
}

/// Bottom-up merge sort of a run list down to one ascending run.
pub fn xa_obj_elf_sort_runs(runs: Val) -> Val {
    if runs.is_none() {
        None
    } else if tail(runs).is_none() {
        head(runs)
    } else {
        xa_obj_elf_sort_runs(xa_obj_elf_merge_runs(runs, None))
    }
}

/// Ascending, duplicate-free copy of the integer list `xs` (singleton runs merged bottom-up).
pub fn xa_obj_elf_sort_ints(xs: Val) -> Val {
    xa_obj_elf_sort_runs(xa_obj_elf_singletons(xs, None))
}

/// The singleton runs `((x) ...)` of list `xs`.
pub fn xa_obj_elf_singletons(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        xa_obj_elf_singletons(tail(xs), cons(vec![head(xs)], acc))
    }
}

/// Map each offset of ascending list `starts` to the next one, the last to `end`.
pub fn xa_obj_elf_next_map(starts: Val, end: Val, m: Val) -> Val {
    if starts.is_none() {
        m
    } else if tail(starts).is_none() {
        map_put(m, head(starts), end)
    } else {
        xa_obj_elf_next_map(tail(starts), end, map_put(m, head(starts), head(tail(starts))))
    }
}

/// `defs` with every zero-size code-entry `func` symbol sized up to the next code entry (or the end of .text), the
/// extent its DWARF `DW_AT_high_pc` covers; sized symbols, objects and block labels are kept as they are.
pub fn xa_obj_elf_size_funcs(defs: Val, nxt: Val, acc: Val) -> Val {
    if defs.is_none() {
        reverse(acc)
    } else {
        let d = head(defs);
        let nx = if ((xa_obj_sym_size(d) == 0) && al_truthy(&(xa_obj_elf_entry_func_p(d)))) {
            nxt.get(xa_obj_sym_off(d))
        } else {
            None
        };
        xa_obj_elf_size_funcs(tail(defs), nxt, cons(
            if (numberp(nx) && (nx > xa_obj_sym_off(d))) {
                xa_append_fast(
                    vec![nth(0, d), nth(1, d), nth(2, d), (nx - xa_obj_sym_off(d)), nth(4, d)],
                    tail(tail(tail(tail(tail(d)))))
                )
            } else {
                d
            },
            acc
        ))
    }
}

/// True when a symbol/reloc section tag denotes `.bss`.
// local
fn xa_obj_bss_sec_p(sec: Val) -> Val {
    (al_eq(sec, sym("bss")) || (sec == "bss"))
}

/// True when `nm` is one of the standalone 16-byte-aligned runtime or static-quote `.bss` buffers moved by `xa-rt-bss-split`.
// local
fn xa_obj_rt_bss_prunable_p(nm: Val) -> Val {
    (
        stringp(nm) &&
        (
            (nm == "rt_actor_buckets") ||
            (
                (nm == "rt_pool_l0_inline_job") ||
                (
                    (nm == "rt_pool_l1_inline_job") ||
                    (
                        (nm == "rt_peer_buckets") ||
                        (
                            (nm == "rt_conn_pend") ||
                            (
                                (nm == "rt_hs_slots") ||
                                (
                                    (nm == "rt_unix_fd_tab") ||
                                    (
                                        (nm == "rt_shm_tab") ||
                                        (
                                            (nm == "rt_proc_tab") ||
                                            (
                                                (nm == "rt_mmap_tab") ||
                                                (
                                                    (nm == "rt_uring_tab") ||
                                                    (
                                                        (nm == "rt_pal_futex_table") ||
                                                        ((nm == "rt_lib_init_errbuf") || ((nm == "rt_lib_pool_thr") || (nm == "xa_qs_cells")))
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
}

/// Mark every target symbol referenced by `.text` relocations regardless of `skind` so no backend tagging quirk drops a `.bss` target.
// local
fn xa_obj_bss_treloc_refs(trelocs: Val, m: Val) -> Val {
    if trelocs.is_none() {
        m
    } else {
        let nm = xa_obj_tr_sname(head(trelocs));
        xa_obj_bss_treloc_refs(tail(trelocs), (if stringp(nm) { map_put(m, nm, true) } else { m }))
    }
}

/// Mark every target symbol referenced by `.data` relocations regardless of `skind` so no backend tagging quirk drops a `.bss` target.
// local
fn xa_obj_bss_dreloc_refs(drelocs: Val, m: Val) -> Val {
    if drelocs.is_none() {
        m
    } else {
        let nm = xa_obj_dr_sname(head(drelocs));
        xa_obj_bss_dreloc_refs(tail(drelocs), (if stringp(nm) { map_put(m, nm, true) } else { m }))
    }
}

/// True when any global symbol definition resides in `.bss`.
// local
fn xa_obj_has_bss_global_p(gdefs: Val) -> Val {
    if gdefs.is_none() {
        None
    } else if al_truthy(&(xa_obj_bss_sec_p(xa_obj_sym_sec(head(gdefs))))) {
        true
    } else {
        xa_obj_has_bss_global_p(tail(gdefs))
    }
}

/// Drop the first `n` elements of list `xs`.
// local
fn xa_obj_bss_drop(xs: Val, n: Val) -> Val {
    if ((n <= 0) || xs.is_none()) {
        xs
    } else {
        xa_obj_bss_drop(tail(xs), al_wrap((n - 1)))
    }
}

/// Partition local-defs into `(non-bss base-sym bss-syms)`, or `nil` if any non-base `.bss` symbol is not prunable.
// local
fn xa_obj_split_bss_locals(locals: Val, non_bss: Val, base_sym: Val, bss_syms: Val) -> Val {
    if locals.is_none() {
        vec![reverse(non_bss), base_sym, bss_syms]
    } else {
        let s = head(locals);
        if (!al_truthy(&(xa_obj_bss_sec_p(xa_obj_sym_sec(s))))) {
            xa_obj_split_bss_locals(tail(locals), cons(s, non_bss), base_sym, bss_syms)
        } else {
            let nm = xa_obj_sym_name(s);
            if ((nm == "xa_bss_base") && (xa_obj_sym_off(s) == 0) && (xa_obj_sym_size(s) == 0)) {
                xa_obj_split_bss_locals(tail(locals), non_bss, s, bss_syms)
            } else if al_truthy(&(xa_obj_rt_bss_prunable_p(nm))) {
                xa_obj_split_bss_locals(tail(locals), non_bss, base_sym, cons(s, bss_syms))
            } else {
                None
            }
        }
    }
}

/// Tail-recursively insert `.bss` symbol `sym` into offset-ascending list `sorted`.
// local
fn xa_obj_bss_insert(sym_2: Val, sorted: Val, rev_pfx: Val) -> Val {
    if (sorted.is_none() || (xa_obj_sym_off(sym_2) <= xa_obj_sym_off(head(sorted)))) {
        xa_rev_prepend(rev_pfx, cons(sym_2, sorted))
    } else {
        xa_obj_bss_insert(sym_2, tail(sorted), cons(head(sorted), rev_pfx))
    }
}

/// Sort prunable `.bss` symbols in ascending section-offset order.
// local
fn xa_obj_bss_sort(syms: Val, acc: Val) -> Val {
    if syms.is_none() {
        acc
    } else {
        xa_obj_bss_sort(tail(syms), xa_obj_bss_insert(head(syms), acc, None))
    }
}

/// Compact contiguous 16-byte-aligned runtime `.bss` symbols, dropping unreferenced tables; returns `(new-bss-sz . kept)` or `nil`.
// local
fn xa_obj_compact_bss_syms(sorted: Val, bss_sz: Val, ref_m: Val, prev_end: Val, new_off: Val, acc: Val) -> Val {
    if sorted.is_none() {
        if (prev_end == bss_sz) {
            cons(new_off, reverse(acc))
        } else {
            None
        }
    } else {
        let s = head(sorted);
        let off = xa_obj_sym_off(s);
        let next_off = (if pairp(tail(sorted)) { xa_obj_sym_off(head(tail(sorted))) } else { bss_sz });
        let span = al_wrap((next_off - off));
        let orig_sz = xa_obj_sym_size(s);
        if ((!(off == prev_end)) ||
            (span <= 0) ||
            (!((span & 15) == 0)) ||
            (orig_sz < 0) ||
            (orig_sz > span)) {
            None
        } else if ref_m.contains_key(xa_obj_sym_name(s)) {
            let s1 = xa_append_fast(vec![nth(0, s), nth(1, s), new_off, orig_sz, nth(4, s)], xa_obj_bss_drop(s, 5));
            xa_obj_compact_bss_syms(tail(sorted), bss_sz, ref_m, next_off, al_wrap((new_off + span)), cons(s1, acc))
        } else {
            xa_obj_compact_bss_syms(tail(sorted), bss_sz, ref_m, next_off, new_off, acc)
        }
    }
}

/// Prune unreferenced standalone runtime `.bss` buffers from a `--lib` ObjBundle before ELF64, Mach-O, or PE/COFF
/// emission (other objects keep the full runtime `.bss`). Fails closed (returning `bundle` unchanged) if `xa_bss_base`
/// is referenced, any global lies in `.bss`, or any non-runtime `.bss` layout is present.
pub fn xa_obj_prune_bss_bundle(bundle: Val) -> Val {
    let bss_sz = xa_obj_b_bss(bundle);
    let trelocs = xa_obj_b_trelocs(bundle);
    let drelocs = xa_obj_b_drelocs(bundle);
    let local_defs = xa_obj_b_locals(bundle);
    let global_defs = xa_obj_b_globals(bundle);
    if ((!al_truthy(&(xa_obj_b_lib_p(bundle)))) ||
        (!numberp(bss_sz)) ||
        (bss_sz <= 0) ||
        al_truthy(&(xa_obj_has_bss_global_p(global_defs)))) {
        bundle
    } else {
        let ref_m = xa_obj_bss_dreloc_refs(drelocs, xa_obj_bss_treloc_refs(trelocs, HashMap::new()));
        if ref_m.contains_key("xa_bss_base") {
            bundle
        } else {
            let sp = xa_obj_split_bss_locals(local_defs, None, None, None);
            if (sp.is_none() || (nth(2, sp)).is_none()) {
                bundle
            } else {
                let res = xa_obj_compact_bss_syms(xa_obj_bss_sort(nth(2, sp), None), bss_sz, ref_m, 0, 0, None);
                if (res.is_none() || (head(res) == bss_sz)) {
                    bundle
                } else {
                    let base_sym = nth(1, sp);
                    let bss_defs = (if base_sym.is_none() { tail(res) } else { cons(base_sym, tail(res)) });
                    let new_locals = xa_append_fast(nth(0, sp), bss_defs);
                    let tail_2 = xa_obj_bss_drop(bundle, 15);
                    xa_append_fast(
                        xa_obj_mk_bundle(xa_obj_b_arch(bundle), xa_obj_b_os(bundle), xa_obj_b_fmt(bundle), xa_obj_b_lib_p(bundle), xa_obj_b_lib_pfx(bundle), xa_obj_b_minos(bundle), xa_obj_b_sdk(bundle), xa_obj_b_text(bundle), xa_obj_b_data(bundle), head(res), trelocs, drelocs, new_locals, global_defs, xa_obj_b_exts(bundle)),
                        tail_2
                    )
                }
            }
        }
    }
}

/// Emit a standard ELF64 relocatable object (ET_REL) as one flat byte string from an ObjBundle (x86-64 or AArch64).
/// Sections, relocations, symbols, and strings stream into bounded string blocks to avoid per-byte cons OOM on large objects.
pub fn xa_obj_elf_emit(bundle0: Val) -> Val {
    let bundle = xa_obj_prune_bss_bundle(bundle0);
    let arch = xa_obj_b_arch(bundle);
    let text_p = xa_obj_b_text(bundle);
    let data_p = xa_obj_b_data(bundle);
    let bss_sz = xa_obj_b_bss(bundle);
    let trelocs = xa_obj_b_trelocs(bundle);
    let drelocs = xa_obj_b_drelocs(bundle);
    let local_defs = xa_obj_b_locals(bundle);
    let global_defs = xa_obj_b_globals(bundle);
    let raw_exts = xa_obj_b_exts(bundle);
    let is_x64 = (arch == "x86-64");
    let is_a64 = (arch == "aarch64");
    let e_machine = (if al_truthy(&(is_x64)) { 62 } else { (if al_truthy(&(is_a64)) { 183 } else { panic!("{}", concat("xa-obj-elf-emit: unsupported arch ", arch.to_string())) }) });
    let text_str = xa_obj_elf_payload_str(text_p);
    let data_str = xa_obj_elf_payload_str(data_p);
    let text_sz = text_str.len();
    let data_sz = data_str.len();
    let _ = if ((bss_sz < 0) || (text_sz > 2147483647) || (data_sz > 2147483647) || (bss_sz > 2147483647)) {
        panic!("{}", "xa-obj-elf-emit: section size exceeds small-PIC 2 GiB limit")
    } else {
        true
    };
    let ext_syms = xa_obj_elf_sort_unique_strs(raw_exts, None);
    let local_m = xa_obj_elf_index_locals(local_defs, text_sz, data_sz, bss_sz, HashMap::new());
    let gseen = xa_obj_elf_check_globals(global_defs, text_sz, data_sz, bss_sz, HashMap::new());
    let __2 = xa_obj_elf_check_exts(ext_syms, gseen);
    let nxt = xa_obj_elf_next_map(xa_obj_elf_sort_ints(xa_obj_elf_func_offs(local_defs, xa_obj_elf_func_offs(global_defs, None))), text_sz, HashMap::new());
    let emit_locals = xa_obj_elf_size_funcs(xa_obj_elf_filter_locals(local_defs, gseen, None), nxt, None);
    let str_st0 = vec![HashMap::new(), 1, vec![bytes_byte(0)], 1, None];
    let sym0 = {
        let __th_1 = vec![None, 0, None];
        let __th_2 = xa_obj_elf_symblk_push(0, 0, 0, 0, 0, 0, __th_1);
        let __th_3 = xa_obj_elf_symblk_push(0, 3, 0, 1, 0, 0, __th_2);
        let __th_4 = xa_obj_elf_symblk_push(0, 3, 0, 2, 0, 0, __th_3);
        xa_obj_elf_symblk_push(0, 3, 0, 3, 0, 0, __th_4)
    };
    let loc_r = xa_obj_elf_emit_def_syms_blk(emit_locals, 0, sym0, str_st0);
    let first_global = al_wrap((4 + xa_list_len(emit_locals)));
    let glob_r = xa_obj_elf_emit_def_syms_blk(xa_obj_elf_size_funcs(global_defs, nxt, None), 1, head(loc_r), tail(loc_r));
    let ext_start = al_wrap((first_global + xa_list_len(global_defs)));
    let ext_r = xa_obj_elf_emit_ext_syms_blk(ext_syms, ext_start, HashMap::new(), head(glob_r), tail(glob_r));
    let ext_idx_m = nth(0, ext_r);
    let sym_str = xa_obj_elf_blk_finish(nth(1, ext_r));
    let str_st_final = nth(2, ext_r);
    let str_sz = nth(1, str_st_final);
    let str_str = xa_obj_elf_strtab_finish(str_st_final);
    let sym_sz = sym_str.len();
    let rt_str = xa_obj_elf_emit_trelocs_str(trelocs, is_x64, text_sz, local_m, ext_idx_m, vec![None, 0, None]);
    let rd_str = xa_obj_elf_emit_drelocs_str(drelocs, (if al_truthy(&(is_x64)) { 1 } else { 257 }), data_sz, local_m, ext_idx_m, vec![None, 0, None]);
    let rt_sz = rt_str.len();
    let rd_sz = rd_str.len();
    let shstr_rev = {
        let __th_1 = vec![0];
        let __th_2 = xa_obj_elf_push_cstr(".text", __th_1);
        let __th_3 = xa_obj_elf_push_cstr(".data", __th_2);
        let __th_4 = xa_obj_elf_push_cstr(".bss", __th_3);
        let __th_5 = xa_obj_elf_push_cstr(".rela.text", __th_4);
        let __th_6 = xa_obj_elf_push_cstr(".rela.data", __th_5);
        let __th_7 = xa_obj_elf_push_cstr(".symtab", __th_6);
        let __th_8 = xa_obj_elf_push_cstr(".strtab", __th_7);
        let __th_9 = xa_obj_elf_push_cstr(".shstrtab", __th_8);
        xa_obj_elf_push_cstr(".note.GNU-stack", __th_9)
    };
    let shstr_str = xa_obj_elf_blist_str_loop(reverse(shstr_rev), None, 0, None);
    let shstr_sz = shstr_str.len();
    let text_off = 64;
    let data_off = xa_obj_elf_align(al_wrap((text_off + text_sz)), 16);
    let pad_text = al_wrap((data_off - al_wrap((text_off + text_sz))));
    let after_data = al_wrap((data_off + data_sz));
    let bss_off = xa_obj_elf_align(after_data, 16);
    let rt_off = xa_obj_elf_align(after_data, 8);
    let pad_rt = al_wrap((rt_off - after_data));
    let rd_off = al_wrap((rt_off + rt_sz));
    let sym_off = al_wrap((rd_off + rd_sz));
    let str_off = al_wrap((sym_off + sym_sz));
    let shstr_off = al_wrap((str_off + str_sz));
    let gnustack_off = al_wrap((shstr_off + shstr_sz));
    let shdr_off = xa_obj_elf_align(gnustack_off, 8);
    let pad_shdr = al_wrap((shdr_off - gnustack_off));
    let ehdr_str = xa_obj_elf_blist_str_loop(reverse(xa_obj_elf_push_ehdr(e_machine, shdr_off, 10, 8, None)), None, 0, None);
    let shdr_rev = {
        let __th_1 = None;
        let __th_2 = xa_obj_elf_push_shdr(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, __th_1);
        let __th_3 = xa_obj_elf_push_shdr(1, 1, 6, 0, text_off, text_sz, 0, 0, 32, 0, __th_2);
        let __th_4 = xa_obj_elf_push_shdr(7, 1, 3, 0, data_off, data_sz, 0, 0, 16, 0, __th_3);
        let __th_5 = xa_obj_elf_push_shdr(13, 8, 3, 0, bss_off, bss_sz, 0, 0, 16, 0, __th_4);
        let __th_6 = xa_obj_elf_push_shdr(18, 4, 64, 0, rt_off, rt_sz, 6, 1, 8, 24, __th_5);
        let __th_7 = xa_obj_elf_push_shdr(29, 4, 64, 0, rd_off, rd_sz, 6, 2, 8, 24, __th_6);
        let __th_8 = xa_obj_elf_push_shdr(40, 2, 0, 0, sym_off, sym_sz, 7, first_global, 8, 24, __th_7);
        let __th_9 = xa_obj_elf_push_shdr(48, 3, 0, 0, str_off, str_sz, 0, 0, 1, 0, __th_8);
        let __th_10 = xa_obj_elf_push_shdr(56, 3, 0, 0, shstr_off, shstr_sz, 0, 0, 1, 0, __th_9);
        xa_obj_elf_push_shdr(66, 1, 0, 0, gnustack_off, 0, 0, 0, 1, 0, __th_10)
    };
    let shdr_str = xa_obj_elf_blist_str_loop(reverse(shdr_rev), None, 0, None);
    bytes_concat(
        vec![
            ehdr_str,
            text_str,
            xa_obj_elf_zeros_str(pad_text),
            data_str,
            xa_obj_elf_zeros_str(pad_rt),
            rt_str,
            rd_str,
            sym_str,
            str_str,
            shstr_str,
            xa_obj_elf_zeros_str(pad_shdr),
            shdr_str
        ]
    )
}

/// Convert a list of byte integers (0..255) into a list of 1-byte strings for bytes-concat.
pub fn xa_obj_bytes_to_strs(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xa_obj_bytes_to_strs(tail(xs), cons(bytes_byte(head(xs)), acc))
    }
}

/// Write a raw object binary string (or byte list, streamed in bounded 4 KiB blocks) directly to disk at path.
// !caps: !fs-rw
pub fn xa_obj_write_file(path: Val, byte_list: Val) -> Val {
    let bin = if stringp(byte_list) {
        byte_list
    } else {
        xa_obj_elf_blist_str_loop(byte_list, None, 0, None)
    };
    write_file(path, bin)
}

