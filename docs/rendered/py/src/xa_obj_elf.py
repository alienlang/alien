# [Alien pure view (python) | 167 fns, 0 structs | 1 effectful]
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
class AlienError(RuntimeError): pass
def raise_err(message): raise AlienError(message)
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_or(a, b): return a if al_truthy(a) else b()  # Alien `or`: first non-nil operand
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None
def al_equal(a, b):  # equal: structural (bool != int, int != float, NaN != NaN, type-exact dict keys); returns True or None
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if type(a) is float: return True if a == b else None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if (a is b or a == b) else None
def al_div(a, b):  # integers: floored division; floats: IEEE 754 division; mixing int and float is an error
    if type(a) is int and type(b) is int: return a // b
    if type(a) is float and type(b) is float:
        if b == 0.0:
            if a == 0.0 or a != a: return float("nan")
            return float("-inf") if ((a < 0.0) != (str(b) == "-0.0")) else float("inf")
        return a / b
    raise TypeError("Cannot mix integer and float operands")
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Construct a unified relocatable object bundle consumed by ELF64 and Mach-O emitters.
def xa_obj_mk_bundle(arch, os, obj_fmt, lib_p, lib_pfx, minos, sdk, text_bytes, data_bytes, bss_size, text_relocs, data_relocs, local_defs, global_defs, ext_syms):
    return [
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

# Accessors for ObjBundle fields (arch..ext-syms).
def xa_obj_b_arch(b):
    return nth(0, b)

# Return the OS name string ("linux", "darwin", "ios", "ios-sim") of an ObjBundle.
def xa_obj_b_os(b):
    return nth(1, b)

# Return the object format string ("elf64" or "macho64") of an ObjBundle.
def xa_obj_b_fmt(b):
    return nth(2, b)

# Return non-nil when the ObjBundle targets library mode (--lib).
def xa_obj_b_lib_p(b):
    return nth(3, b)

# Return the --lib-prefix string for lifecycle symbol exports.
def xa_obj_b_lib_pfx(b):
    return nth(4, b)

# Return the packed Apple minos version (major<<16 | minor<<8 | patch) or 0.
def xa_obj_b_minos(b):
    return nth(5, b)

# Return the packed Apple sdk version (major<<16 | minor<<8 | patch) or 0.
def xa_obj_b_sdk(b):
    return nth(6, b)

# Return the raw .text byte list/vector of an ObjBundle.
def xa_obj_b_text(b):
    return nth(7, b)

# Return the raw .data byte list/vector of an ObjBundle.
def xa_obj_b_data(b):
    return nth(8, b)

# Return the .bss byte size of an ObjBundle.
def xa_obj_b_bss(b):
    return nth(9, b)

# Return the list of text-section relocation descriptors.
def xa_obj_b_trelocs(b):
    return nth(10, b)

# Return the list of data-section 64-bit pointer relocation descriptors.
def xa_obj_b_drelocs(b):
    return nth(11, b)

# Return the list of local symbol definitions (required for every internal reloc target).
def xa_obj_b_locals(b):
    return nth(12, b)

# Return the list of global exported symbol definitions (unprefixed logical C names).
def xa_obj_b_globals(b):
    return nth(13, b)

# Return the deduplicated list of external undefined C symbol names (unprefixed).
def xa_obj_b_exts(b):
    return nth(14, b)

# Construct one .text relocation record: (off kind sym-kind sym-name addend next-off).
def xa_obj_mk_treloc(off, kind, sym_kind, sym_name, addend, next_off):
    return [off, kind, sym_kind, sym_name, addend, next_off]

# Return the byte offset inside .text of a text relocation record.
def xa_obj_tr_off(r):
    return head(r)

# Return the relocation kind symbol (x64-plt32, x64-pc32, a64-call26, a64-adrp, etc.).
def xa_obj_tr_kind(r):
    return head(tail(r))

# Return the target section/binding symbol (ext, text, data, bss).
def xa_obj_tr_skind(r):
    return head(tail(tail(r)))

# Return the logical target symbol name string.
def xa_obj_tr_sname(r):
    return head(tail(tail(tail(r))))

# Return the signed byte addend of a text relocation record.
def xa_obj_tr_addend(r):
    return head(tail(tail(tail(tail(r)))))

# Return the byte offset of the instruction immediately following this relocation.
def xa_obj_tr_nextoff(r):
    return head(tail(tail(tail(tail(tail(r))))))

# Construct one .data 64-bit pointer relocation record: (off sym-kind sym-name addend).
def xa_obj_mk_dreloc(off, sym_kind, sym_name, addend):
    return [off, sym_kind, sym_name, addend]

# Return the byte offset inside .data of a data relocation record.
def xa_obj_dr_off(r):
    return head(r)

# Return the target section/binding symbol (ext, text, data, bss).
def xa_obj_dr_skind(r):
    return head(tail(r))

# Return the logical target symbol name string.
def xa_obj_dr_sname(r):
    return head(tail(tail(r)))

# Return the signed byte addend of a data relocation record.
def xa_obj_dr_addend(r):
    return head(tail(tail(tail(r))))

# Construct one symbol definition record: (name sec off size kind).
def xa_obj_mk_sym(name, sec, off, size, kind):
    return [name, sec, off, size, kind]

# Return the symbol name string of a symbol definition record.
def xa_obj_sym_name(s):
    return head(s)

# Return the section symbol (text, data, bss) of a symbol definition record.
def xa_obj_sym_sec(s):
    return head(tail(s))

# Return the section-relative byte offset of a symbol definition record.
def xa_obj_sym_off(s):
    return head(tail(tail(s)))

# Return the byte size of a symbol definition record.
def xa_obj_sym_size(s):
    return head(tail(tail(tail(s))))

# Return the symbol kind (func or obj) of a symbol definition record.
def xa_obj_sym_kind(s):
    return head(tail(tail(tail(tail(s)))))

# Map a relocation target label to its object-file symbol name: numeric AIR block labels (catch-return handlers,
# jump-table arms) become local `.Lxa_blk_<n>` symbols, string labels keep their name.
def xa_obj_lbl_name(lbl):
    if stringp(lbl):
        return lbl
    else:
        return (".Lxa_blk_" + str(lbl))

# Return the section offset recorded for lbl in a label map whose values are offsets or (offset . extra) pairs.
def xa_obj_lbl_off(m, lbl):
    info = m.get(lbl)
    if pairp(info):
        return head(info)
    else:
        return info

# Add one local def for numeric block label nm (text if text-m holds it, else data) unless seen already.
def xa_obj_num_lbl_def(nm, text_m, data_m, seen, defs):
    if (nm in seen):
        return defs
    elif (nm in text_m):
        return cons(
            xa_obj_mk_sym(xa_obj_lbl_name(nm), sym("text"), xa_obj_lbl_off(text_m, nm), 0, sym("func")),
            defs
        )
    elif (nm in data_m):
        return cons(
            xa_obj_mk_sym(xa_obj_lbl_name(nm), sym("data"), xa_obj_lbl_off(data_m, nm), 0, sym("obj")),
            defs
        )
    else:
        raise RuntimeError(("xa-obj: relocation against undefined block label " + str(nm)))

# Rename numeric block-label targets of text relocations to `.Lxa_blk_<n>`, collecting one local def per label.
# Returns (renamed-relocs new-defs seen).
def xa_obj_map_num_trelocs(rels, text_m, data_m, seen, defs, acc):
    if (rels is None):
        return [reverse(acc), defs, seen]
    else:
        r = head(rels)
        nm = xa_obj_tr_sname(r)
        if stringp(nm):
            return xa_obj_map_num_trelocs(tail(rels), text_m, data_m, seen, defs, cons(r, acc))
        else:
            return xa_obj_map_num_trelocs(tail(rels), text_m, data_m, map_put(seen, nm, True), xa_obj_num_lbl_def(nm, text_m, data_m, seen, defs), cons(
                xa_obj_mk_treloc(xa_obj_tr_off(r), xa_obj_tr_kind(r), xa_obj_tr_skind(r), xa_obj_lbl_name(nm), xa_obj_tr_addend(r), xa_obj_tr_nextoff(r)),
                acc
            ))

# Data-relocation twin of xa-obj-map-num-trelocs. Returns (renamed-relocs new-defs seen).
def xa_obj_map_num_drelocs(rels, text_m, data_m, seen, defs, acc):
    if (rels is None):
        return [reverse(acc), defs, seen]
    else:
        r = head(rels)
        nm = xa_obj_dr_sname(r)
        if stringp(nm):
            return xa_obj_map_num_drelocs(tail(rels), text_m, data_m, seen, defs, cons(r, acc))
        else:
            return xa_obj_map_num_drelocs(tail(rels), text_m, data_m, map_put(seen, nm, True), xa_obj_num_lbl_def(nm, text_m, data_m, seen, defs), cons(
                xa_obj_mk_dreloc(xa_obj_dr_off(r), xa_obj_dr_skind(r), xa_obj_lbl_name(nm), xa_obj_dr_addend(r)),
                acc
            ))

# Emit little-endian unsigned 16-bit integer bytes onto reversed byte accumulator.
def xa_obj_elf_push_u16(v, acc):
    return cons(((v >> 8) & 255), cons((v & 255), acc))

# Emit little-endian unsigned 32-bit integer bytes onto reversed byte accumulator.
def xa_obj_elf_push_u32(v, acc):
    __th_1 = acc
    __th_2 = cons((v & 255), __th_1)
    __th_3 = cons(((v >> 8) & 255), __th_2)
    __th_4 = cons(((v >> 16) & 255), __th_3)
    return cons(((v >> 24) & 255), __th_4)

# Emit little-endian 64-bit integer (signed or unsigned, including negative addends) onto reversed byte accumulator.
def xa_obj_elf_push_u64(v, acc):
    if ((v >= 0) and (v <= 1152921504606846975)):
        lo = (v & 4294967295)
        hi = (v >> 32)
        return xa_obj_elf_push_u32(hi, xa_obj_elf_push_u32(lo, acc))
    else:
        u = ((v + 18446744073709551616) if (v < 0) else v)
        lo = (u % 4294967296)
        hi = (al_div((u - lo), 4294967296) % 4294967296)
        return xa_obj_elf_push_u32(hi, xa_obj_elf_push_u32(lo, acc))

# Push string bytes with a trailing NUL byte onto reversed byte accumulator.
def xa_obj_elf_push_cstr(s, acc):
    return cons(0, xa_obj_unpack_str(s, 0, al_len(s), acc))

# Close a reversed block of small byte strings into one string pushed onto the reversed done list (no-op when empty).
def xa_obj_elf_close_blk(blk, done):
    if (blk is None):
        return done
    else:
        return cons(bytes_concat(reverse(blk)), done)

# Join a reversed list of finished chunk strings into one flat string ("" when empty).
def xa_obj_elf_join_done(done):
    if (done is None):
        return ""
    else:
        return bytes_concat(reverse(done))

# Encode a 64-bit signed or unsigned integer as an 8-byte little-endian string.
def xa_obj_elf_u64_str(v):
    if ((v >= -1152921504606846976) and (v <= 1152921504606846975)):
        return bytes_u64(v)
    else:
        r = (v % 18446744073709551616)
        return bytes_u64(((r + 18446744073709551616) if (r < 0) else r))

# Stream a byte-integer list into a flat string in bounded 4 KiB blocks (avoids per-byte cons OOM on large objects).
def xa_obj_elf_blist_str_loop(bs, blk, nblk, done):
    if (bs is None):
        return xa_obj_elf_join_done(xa_obj_elf_close_blk(blk, done))
    elif (nblk >= 1024):
        return xa_obj_elf_blist_str_loop(bs, None, 0, xa_obj_elf_close_blk(blk, done))
    elif ((not (tail(bs) is None)) and
        (not (tail(tail(bs)) is None)) and
        (not (tail(tail(tail(bs))) is None))):
        w = ((head(bs) & 255) | (al_wrap(((head(tail(bs)) & 255) << 8)) | (al_wrap(((head(tail(tail(bs))) & 255) << 16)) | al_wrap(((head(tail(tail(tail(bs)))) & 255) << 24)))))
        return xa_obj_elf_blist_str_loop(tail(tail(tail(tail(bs)))), cons(bytes_u32(w), blk), al_wrap((nblk + 1)), done)
    else:
        return xa_obj_elf_blist_str_loop(tail(bs), cons(bytes_byte((head(bs) & 255)), blk), al_wrap((nblk + 1)), done)

# Stream a byte-integer vector directly into a flat string in bounded 4 KiB blocks without building a byte list.
def xa_obj_elf_vec_str_loop(v, i, n, blk, nblk, done):
    if (i >= n):
        return xa_obj_elf_join_done(xa_obj_elf_close_blk(blk, done))
    elif (nblk >= 1024):
        return xa_obj_elf_vec_str_loop(v, i, n, None, 0, xa_obj_elf_close_blk(blk, done))
    elif (al_wrap((i + 4)) <= n):
        w = ((al_vec_ref(v, i) & 255) | (al_wrap(((al_vec_ref(v, al_wrap((i + 1))) & 255) << 8)) | (al_wrap(((al_vec_ref(v, al_wrap((i + 2))) & 255) << 16)) | al_wrap(((al_vec_ref(v, al_wrap((i + 3))) & 255) << 24)))))
        return xa_obj_elf_vec_str_loop(v, al_wrap((i + 4)), n, cons(bytes_u32(w), blk), al_wrap((nblk + 1)), done)
    else:
        return xa_obj_elf_vec_str_loop(v, al_wrap((i + 1)), n, cons(bytes_byte((al_vec_ref(v, i) & 255)), blk), al_wrap((nblk + 1)), done)

# Normalize a section payload (nil, binary string, byte list, or byte vec) into one flat byte string.
def xa_obj_elf_payload_str(p):
    if (p is None):
        return ""
    elif stringp(p):
        return p
    elif pairp(p):
        return xa_obj_elf_blist_str_loop(p, None, 0, None)
    elif vecp(p):
        return xa_obj_elf_vec_str_loop(p, 0, al_len(p), None, 0, None)
    else:
        raise RuntimeError("xa-obj-elf-emit: section payload must be byte list, string, or vec")

# Repeat a 16-byte zero block `k` times onto reversed chunk list `acc` and join with a trailing `rem`-byte slice.
# local
def xa_obj_elf_zeros_rep(z16, k, rem, acc):
    if (k <= 0):
        return bytes_concat((cons(al_sub(z16, 0, rem), acc) if (rem > 0) else acc))
    else:
        return xa_obj_elf_zeros_rep(z16, al_wrap((k - 1)), rem, cons(z16, acc))

# Return a flat string of n zero bytes (used for small ELF section alignment pads).
def xa_obj_elf_zeros_str(n):
    if (n <= 0):
        return ""
    else:
        z16 = bytes_concat([bytes_u64(0), bytes_u64(0)])
        if (n <= 16):
            return al_sub(z16, 0, n)
        else:
            return xa_obj_elf_zeros_rep(z16, (n >> 4), (n & 15), None)

# Push a byte list in forward order onto reversed byte accumulator (retained for COFF/small-buffer callers).
def xa_obj_elf_push_bytes_list(xs, acc):
    if (xs is None):
        return acc
    else:
        return xa_obj_elf_push_bytes_list(tail(xs), cons((head(xs) & 255), acc))

# Return the byte length of a section payload (list, string, or vec).
def xa_obj_elf_payload_len(p):
    if (p is None):
        return 0
    elif pairp(p):
        return xa_list_len(p)
    elif stringp(p):
        return al_len(p)
    elif vecp(p):
        return al_len(p)
    else:
        raise RuntimeError("xa-obj-elf-emit: section payload must be byte list, string, or vec")

# Round n up to a multiple of align (power of two).
def xa_obj_elf_align(n, align):
    mask = al_wrap((align - 1))
    return (al_wrap((n + mask)) & al_wrap((0 - align)))

# Map logical section symbol (text, data, bss, rodata) to its ELF64 section header index (1, 2, 3, 4).
def xa_obj_elf_sec_shndx(sec):
    if (al_eq(sec, sym("text")) or al_equal(sec, "text")):
        return 1
    elif (al_eq(sec, sym("data")) or al_equal(sec, "data")):
        return 2
    elif (al_eq(sec, sym("bss")) or al_equal(sec, "bss")):
        return 3
    elif (al_eq(sec, sym("rodata")) or al_equal(sec, "rodata")):
        return 4
    else:
        raise RuntimeError(("xa-obj-elf-emit: invalid section " + str(sec)))

# Map symbol kind (func, obj, notype) to ELF64 STT_* constant.
def xa_obj_elf_sym_type(kind):
    if (al_eq(kind, sym("func")) or al_equal(kind, "func")):
        return 2
    elif (al_eq(kind, sym("obj")) or al_equal(kind, "obj")):
        return 1
    else:
        return 0

# Merge two ascending string lists using xa-str-cmp, dropping duplicates.
# local
def xa_obj_elf_merge_strs(a, b, acc):
    if (a is None):
        return xa_rev_prepend(acc, b)
    elif (b is None):
        return xa_rev_prepend(acc, a)
    else:
        c = xa_str_cmp(head(a), head(b))
        if (c < 0):
            return xa_obj_elf_merge_strs(tail(a), b, cons(head(a), acc))
        elif (c > 0):
            return xa_obj_elf_merge_strs(a, tail(b), cons(head(b), acc))
        else:
            return xa_obj_elf_merge_strs(tail(a), tail(b), cons(head(a), acc))

# One pairwise merge pass over a list of ascending string runs.
# local
def xa_obj_elf_merge_str_runs(runs, acc):
    if (runs is None):
        return reverse(acc)
    elif (tail(runs) is None):
        return reverse(cons(head(runs), acc))
    else:
        return xa_obj_elf_merge_str_runs(tail(tail(runs)), cons(xa_obj_elf_merge_strs(head(runs), head(tail(runs)), None), acc))

# Bottom-up O(N log N) merge sort of a string run list down to one ascending duplicate-free run.
# local
def xa_obj_elf_sort_str_runs(runs):
    if (runs is None):
        return None
    elif (tail(runs) is None):
        return head(runs)
    else:
        return xa_obj_elf_sort_str_runs(xa_obj_elf_merge_str_runs(runs, None))

# Deduplicate and sort external symbol name strings deterministically in O(N log N) time.
def xa_obj_elf_sort_unique_strs(xs, acc):
    s = xa_obj_elf_sort_str_runs(xa_obj_elf_singletons(xs, None))
    if (acc is None):
        return s
    else:
        return xa_obj_elf_merge_strs(s, acc, None)

# Scan bytes [i..n) of string `s` to verify no embedded NUL byte appears in an object symbol name.
# local
def xa_obj_sym_no_nul_loop(s, i, n):
    if (i >= n):
        return True
    elif al_num_eq(al_at(s, i), 0):
        return None
    else:
        return xa_obj_sym_no_nul_loop(s, al_wrap((i + 1)), n)

# Return true when `nm` is a non-empty string free of embedded NUL bytes (valid for ELF/COFF/Mach-O string tables).
def xa_obj_sym_name_valid_p(nm):
    return (
        (xa_obj_sym_no_nul_loop(nm, 0, al_len(nm)) if (al_len(nm) > 0) else None)
        if stringp(nm)
        else None
    )

# Verify no external symbol collides with a defined global symbol or carries an invalid name.
def xa_obj_elf_check_exts(exts, gseen):
    if (exts is None):
        return True
    elif (xa_obj_sym_name_valid_p(head(exts)) is None):
        raise RuntimeError("xa-obj-elf-emit: external symbol name must be non-empty and contain no NUL bytes")
    elif (head(exts) in gseen):
        raise RuntimeError(("xa-obj-elf-emit: external symbol collides with global definition: " + head(exts)))
    else:
        return xa_obj_elf_check_exts(tail(exts), gseen)

# Encode one 24-byte Elf64_Rela entry onto reversed byte accumulator.
def xa_obj_elf_push_rela(r_off, sym_idx, r_type, r_addend, acc):
    r_info = ((sym_idx * 4294967296) + r_type)
    __th_1 = acc
    __th_2 = xa_obj_elf_push_u64(r_off, __th_1)
    __th_3 = xa_obj_elf_push_u64(r_info, __th_2)
    return xa_obj_elf_push_u64(r_addend, __th_3)

# Fail-closed check that addend fits within small PIC signed 32-bit range (±2 GiB).
def xa_obj_elf_chk_pic_addend(a, ctx):
    if ((a < -2147483648) or (a > 2147483647)):
        raise RuntimeError(("xa-obj-elf-emit: small-PIC addend overflow in " + (ctx + (": " + str(a)))))
    else:
        return a

# Resolve an internal relocation target symbol against local-defs, verifying existence and section match.
def xa_obj_elf_resolve_local(skind, sname, local_m):
    ldef = local_m.get(sname)
    if (ldef is None):
        raise RuntimeError(("xa-obj-elf-emit: unresolved internal reloc symbol: " + sname))
    else:
        lsec = xa_obj_sym_sec(ldef)
        if (not al_num_eq(xa_obj_elf_sec_shndx(lsec), xa_obj_elf_sec_shndx(skind))):
            raise RuntimeError(("xa-obj-elf-emit: section mismatch for symbol " + (sname + (": expected " + (str(skind) + (", got " + str(lsec)))))))
        else:
            return cons(xa_obj_elf_sec_shndx(skind), xa_obj_sym_off(ldef))

# Resolve an external relocation symbol against the undefined symbol index map.
def xa_obj_elf_resolve_ext(sname, ext_idx_m):
    idx = ext_idx_m.get(sname)
    if (idx is None):
        raise RuntimeError(("xa-obj-elf-emit: unresolved external symbol: " + sname))
    else:
        return idx

# Validate and resolve one x86-64 .text relocation record into (off sym-idx r-type r-addend).
def xa_obj_elf_decode_x64_treloc(r, text_sz, local_m, ext_idx_m):
    off = xa_obj_tr_off(r)
    kind = xa_obj_tr_kind(r)
    skind = xa_obj_tr_skind(r)
    sname = xa_obj_tr_sname(r)
    addend = xa_obj_tr_addend(r)
    nextoff = xa_obj_tr_nextoff(r)
    delta = (al_wrap((nextoff - off)) if (nextoff > off) else 4)
    if ((off < 0) or ((off + 4) > text_sz)):
        raise RuntimeError(("xa-obj-elf-emit: x86-64 text reloc offset out of bounds: " + str(off)))
    elif (al_eq(kind, sym("x64-plt32")) or al_equal(kind, "x64-plt32")):
        if (al_eq(skind, sym("ext")) or al_equal(skind, "ext")):
            sidx = xa_obj_elf_resolve_ext(sname, ext_idx_m)
            ra = al_wrap((addend - delta))
            xa_obj_elf_chk_pic_addend(ra, sname)
            return [off, sidx, 4, ra]
        else:
            lr = xa_obj_elf_resolve_local(skind, sname, local_m)
            ra = al_wrap(((tail(lr) + addend) - delta))
            xa_obj_elf_chk_pic_addend(ra, sname)
            return [off, head(lr), 4, ra]
    elif (al_eq(kind, sym("x64-pc32")) or al_equal(kind, "x64-pc32")):
        if (al_eq(skind, sym("ext")) or al_equal(skind, "ext")):
            sidx = xa_obj_elf_resolve_ext(sname, ext_idx_m)
            ra = al_wrap((addend - delta))
            xa_obj_elf_chk_pic_addend(ra, sname)
            return [off, sidx, 2, ra]
        else:
            lr = xa_obj_elf_resolve_local(skind, sname, local_m)
            ra = al_wrap(((tail(lr) + addend) - delta))
            xa_obj_elf_chk_pic_addend(ra, sname)
            return [off, head(lr), 2, ra]
    else:
        raise RuntimeError(("xa-obj-elf-emit: unsupported x86-64 text reloc kind: " + str(kind)))

# Encode one x86-64 .text relocation record onto reversed .rela.text byte accumulator.
def xa_obj_elf_emit_x64_treloc(r, text_sz, local_m, ext_idx_m, acc):
    d = xa_obj_elf_decode_x64_treloc(r, text_sz, local_m, ext_idx_m)
    return xa_obj_elf_push_rela(nth(0, d), nth(1, d), nth(2, d), nth(3, d), acc)

# Encode the 64-byte Elf64_Ehdr for ET_REL onto reversed byte accumulator.
def xa_obj_elf_push_ehdr(e_machine, shoff, shnum, shstrndx, acc):
    __th_1 = acc
    __th_2 = cons(127, __th_1)
    __th_3 = cons(69, __th_2)
    __th_4 = cons(76, __th_3)
    __th_5 = cons(70, __th_4)
    __th_6 = cons(2, __th_5)
    __th_7 = cons(1, __th_6)
    __th_8 = cons(1, __th_7)
    __th_9 = cons(0, __th_8)
    __th_10 = xa_gcd_zeros(8, __th_9)
    __th_11 = xa_obj_elf_push_u16(1, __th_10)
    __th_12 = xa_obj_elf_push_u16(e_machine, __th_11)
    __th_13 = xa_obj_elf_push_u32(1, __th_12)
    __th_14 = xa_obj_elf_push_u64(0, __th_13)
    __th_15 = xa_obj_elf_push_u64(0, __th_14)
    __th_16 = xa_obj_elf_push_u64(shoff, __th_15)
    __th_17 = xa_obj_elf_push_u32(0, __th_16)
    __th_18 = xa_obj_elf_push_u16(64, __th_17)
    __th_19 = xa_obj_elf_push_u16(0, __th_18)
    __th_20 = xa_obj_elf_push_u16(0, __th_19)
    __th_21 = xa_obj_elf_push_u16(64, __th_20)
    __th_22 = xa_obj_elf_push_u16(shnum, __th_21)
    return xa_obj_elf_push_u16(shstrndx, __th_22)

# Encode one 64-byte Elf64_Shdr entry onto reversed byte accumulator.
def xa_obj_elf_push_shdr(sh_name, sh_type, sh_flags, sh_addr, sh_off, sh_size, sh_link, sh_info, sh_align, sh_entsz, acc):
    __th_1 = acc
    __th_2 = xa_obj_elf_push_u32(sh_name, __th_1)
    __th_3 = xa_obj_elf_push_u32(sh_type, __th_2)
    __th_4 = xa_obj_elf_push_u64(sh_flags, __th_3)
    __th_5 = xa_obj_elf_push_u64(sh_addr, __th_4)
    __th_6 = xa_obj_elf_push_u64(sh_off, __th_5)
    __th_7 = xa_obj_elf_push_u64(sh_size, __th_6)
    __th_8 = xa_obj_elf_push_u32(sh_link, __th_7)
    __th_9 = xa_obj_elf_push_u32(sh_info, __th_8)
    __th_10 = xa_obj_elf_push_u64(sh_align, __th_9)
    return xa_obj_elf_push_u64(sh_entsz, __th_10)

# Return true if symbol name nm is a private assembler label (.L*) that should be omitted from .symtab
# (keeping .Lxa_blk_* catch-return block symbols visible).
def xa_obj_elf_private_lbl_p(nm):
    return (
        al_bool((al_len(nm) >= 2)) and
        (
            al_bool(al_num_eq(al_at(nm, 0), 46)) and
            (
                al_bool(al_num_eq(al_at(nm, 1), 76)) and
                al_bool((not ((al_len(nm) >= 9) and al_equal(al_sub(nm, 0, 9), ".Lxa_blk_"))))
            )
        )
    )

# Merge two ascending integer lists, dropping duplicates.
def xa_obj_elf_merge_ints(a, b, acc):
    if (a is None):
        return xa_rev_prepend(acc, b)
    elif (b is None):
        return xa_rev_prepend(acc, a)
    elif (head(a) < head(b)):
        return xa_obj_elf_merge_ints(tail(a), b, cons(head(a), acc))
    elif (head(a) > head(b)):
        return xa_obj_elf_merge_ints(a, tail(b), cons(head(b), acc))
    else:
        return xa_obj_elf_merge_ints(tail(a), tail(b), cons(head(a), acc))

# One pairwise merge pass over a list of ascending runs.
def xa_obj_elf_merge_runs(runs, acc):
    if (runs is None):
        return reverse(acc)
    elif (tail(runs) is None):
        return reverse(cons(head(runs), acc))
    else:
        return xa_obj_elf_merge_runs(tail(tail(runs)), cons(xa_obj_elf_merge_ints(head(runs), head(tail(runs)), None), acc))

# Bottom-up merge sort of a run list down to one ascending run.
def xa_obj_elf_sort_runs(runs):
    if (runs is None):
        return None
    elif (tail(runs) is None):
        return head(runs)
    else:
        return xa_obj_elf_sort_runs(xa_obj_elf_merge_runs(runs, None))

# Ascending, duplicate-free copy of the integer list `xs` (singleton runs merged bottom-up).
def xa_obj_elf_sort_ints(xs):
    return xa_obj_elf_sort_runs(xa_obj_elf_singletons(xs, None))

# The singleton runs `((x) ...)` of list `xs`.
def xa_obj_elf_singletons(xs, acc):
    if (xs is None):
        return acc
    else:
        return xa_obj_elf_singletons(tail(xs), cons([head(xs)], acc))

# Map each offset of ascending list `starts` to the next one, the last to `end`.
def xa_obj_elf_next_map(starts, end, m):
    if (starts is None):
        return m
    elif (tail(starts) is None):
        return map_put(m, head(starts), end)
    else:
        return xa_obj_elf_next_map(tail(starts), end, map_put(m, head(starts), head(tail(starts))))

# True when a symbol/reloc section tag denotes `.bss`.
# local
def xa_obj_bss_sec_p(sec):
    return (al_eq(sec, sym("bss")) or al_equal(sec, "bss"))

# True when `nm` is one of the standalone 16-byte-aligned runtime or static-quote `.bss` buffers moved by `xa-rt-bss-split`.
# local
def xa_obj_rt_bss_prunable_p(nm):
    return (
        stringp(nm) and
        (
            al_equal(nm, "rt_actor_buckets") or
            (
                al_equal(nm, "rt_pool_l0_inline_job") or
                (
                    al_equal(nm, "rt_pool_l1_inline_job") or
                    (
                        al_equal(nm, "rt_peer_buckets") or
                        (
                            al_equal(nm, "rt_conn_pend") or
                            (
                                al_equal(nm, "rt_hs_slots") or
                                (
                                    al_equal(nm, "rt_unix_fd_tab") or
                                    (
                                        al_equal(nm, "rt_shm_tab") or
                                        (
                                            al_equal(nm, "rt_proc_tab") or
                                            (
                                                al_equal(nm, "rt_mmap_tab") or
                                                (
                                                    al_equal(nm, "rt_uring_tab") or
                                                    (
                                                        al_equal(nm, "rt_pal_futex_table") or
                                                        (
                                                            al_equal(nm, "rt_lib_init_errbuf") or
                                                            (
                                                                al_equal(nm, "rt_lib_pool_thr") or
                                                                (al_equal(nm, "rt_slab_pool") or al_equal(nm, "xa_qs_cells"))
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

# Mark every target symbol referenced by `.text` relocations regardless of `skind` so no backend tagging quirk drops a `.bss` target.
# local
def xa_obj_bss_treloc_refs(trelocs, m):
    if (trelocs is None):
        return m
    else:
        nm = xa_obj_tr_sname(head(trelocs))
        return xa_obj_bss_treloc_refs(tail(trelocs), (map_put(m, nm, True) if stringp(nm) else m))

# Mark every target symbol referenced by `.data` relocations regardless of `skind` so no backend tagging quirk drops a `.bss` target.
# local
def xa_obj_bss_dreloc_refs(drelocs, m):
    if (drelocs is None):
        return m
    else:
        nm = xa_obj_dr_sname(head(drelocs))
        return xa_obj_bss_dreloc_refs(tail(drelocs), (map_put(m, nm, True) if stringp(nm) else m))

# True when any global symbol definition resides in `.bss`.
# local
def xa_obj_has_bss_global_p(gdefs):
    if (gdefs is None):
        return None
    elif al_truthy(xa_obj_bss_sec_p(xa_obj_sym_sec(head(gdefs)))):
        return True
    else:
        return xa_obj_has_bss_global_p(tail(gdefs))

# Drop the first `n` elements of list `xs`.
def xa_obj_bss_drop(xs, n):
    if ((n <= 0) or (xs is None)):
        return xs
    else:
        return xa_obj_bss_drop(tail(xs), al_wrap((n - 1)))

# Partition local-defs into `(non-bss base-sym bss-syms)`, or `nil` if any non-base `.bss` symbol is not prunable.
# local
def xa_obj_split_bss_locals(locals, non_bss, base_sym, bss_syms):
    if (locals is None):
        return [reverse(non_bss), base_sym, bss_syms]
    else:
        s = head(locals)
        if (not al_truthy(xa_obj_bss_sec_p(xa_obj_sym_sec(s)))):
            return xa_obj_split_bss_locals(tail(locals), cons(s, non_bss), base_sym, bss_syms)
        else:
            nm = xa_obj_sym_name(s)
            if (al_equal(nm, "xa_bss_base") and
                al_num_eq(xa_obj_sym_off(s), 0) and
                al_num_eq(xa_obj_sym_size(s), 0)):
                return xa_obj_split_bss_locals(tail(locals), non_bss, s, bss_syms)
            elif al_truthy(xa_obj_rt_bss_prunable_p(nm)):
                return xa_obj_split_bss_locals(tail(locals), non_bss, base_sym, cons(s, bss_syms))
            else:
                return None

# Tail-recursively insert `.bss` symbol `sym` into offset-ascending list `sorted`.
# local
def xa_obj_bss_insert(sym_2, sorted, rev_pfx):
    if ((sorted is None) or (xa_obj_sym_off(sym_2) <= xa_obj_sym_off(head(sorted)))):
        return xa_rev_prepend(rev_pfx, cons(sym_2, sorted))
    else:
        return xa_obj_bss_insert(sym_2, tail(sorted), cons(head(sorted), rev_pfx))

# Sort prunable `.bss` symbols in ascending section-offset order.
# local
def xa_obj_bss_sort(syms, acc):
    if (syms is None):
        return acc
    else:
        return xa_obj_bss_sort(tail(syms), xa_obj_bss_insert(head(syms), acc, None))

# Compact contiguous 16-byte-aligned runtime `.bss` symbols, dropping unreferenced tables; returns `(new-bss-sz . kept)` or `nil`.
# local
def xa_obj_compact_bss_syms(sorted, bss_sz, ref_m, prev_end, new_off, acc):
    if (sorted is None):
        if al_num_eq(prev_end, bss_sz):
            return cons(new_off, reverse(acc))
        else:
            return None
    else:
        s = head(sorted)
        off = xa_obj_sym_off(s)
        next_off = (xa_obj_sym_off(head(tail(sorted))) if pairp(tail(sorted)) else bss_sz)
        span = al_wrap((next_off - off))
        orig_sz = xa_obj_sym_size(s)
        if ((not al_num_eq(off, prev_end)) or
            (span <= 0) or
            (not al_num_eq((span & 15), 0)) or
            (orig_sz < 0) or
            (orig_sz > span)):
            return None
        elif (xa_obj_sym_name(s) in ref_m):
            s1 = xa_append_fast([nth(0, s), nth(1, s), new_off, orig_sz, nth(4, s)], xa_obj_bss_drop(s, 5))
            return xa_obj_compact_bss_syms(tail(sorted), bss_sz, ref_m, next_off, al_wrap((new_off + span)), cons(s1, acc))
        else:
            return xa_obj_compact_bss_syms(tail(sorted), bss_sz, ref_m, next_off, new_off, acc)

# Prune unreferenced standalone runtime `.bss` buffers from a `--lib` ObjBundle before ELF64, Mach-O, or PE/COFF
# emission (other objects keep the full runtime `.bss`). Fails closed (returning `bundle` unchanged) if `xa_bss_base`
# is referenced, any global lies in `.bss`, or any non-runtime `.bss` layout is present.
def xa_obj_prune_bss_bundle(bundle):
    bss_sz = xa_obj_b_bss(bundle)
    trelocs = xa_obj_b_trelocs(bundle)
    drelocs = xa_obj_b_drelocs(bundle)
    local_defs = xa_obj_b_locals(bundle)
    global_defs = xa_obj_b_globals(bundle)
    if ((not al_truthy(xa_obj_b_lib_p(bundle))) or
        (not numberp(bss_sz)) or
        (bss_sz <= 0) or
        al_truthy(xa_obj_has_bss_global_p(global_defs))):
        return bundle
    else:
        ref_m = xa_obj_bss_dreloc_refs(drelocs, xa_obj_bss_treloc_refs(trelocs, {}))
        if ("xa_bss_base" in ref_m):
            return bundle
        else:
            sp = xa_obj_split_bss_locals(local_defs, None, None, None)
            if ((sp is None) or (nth(2, sp) is None)):
                return bundle
            else:
                res = xa_obj_compact_bss_syms(xa_obj_bss_sort(nth(2, sp), None), bss_sz, ref_m, 0, 0, None)
                if ((res is None) or al_num_eq(head(res), bss_sz)):
                    return bundle
                else:
                    base_sym = nth(1, sp)
                    bss_defs = (tail(res) if (base_sym is None) else cons(base_sym, tail(res)))
                    new_locals = xa_append_fast(nth(0, sp), bss_defs)
                    tail_2 = xa_obj_bss_drop(bundle, 15)
                    return xa_append_fast(
                        xa_obj_mk_bundle(xa_obj_b_arch(bundle), xa_obj_b_os(bundle), xa_obj_b_fmt(bundle), xa_obj_b_lib_p(bundle), xa_obj_b_lib_pfx(bundle), xa_obj_b_minos(bundle), xa_obj_b_sdk(bundle), xa_obj_b_text(bundle), xa_obj_b_data(bundle), head(res), trelocs, drelocs, new_locals, global_defs, xa_obj_b_exts(bundle)),
                        tail_2
                    )

# Pad `xs` to length `n` with `nil` and set field `n` to `v`.
# local
def xa_obj_set_field(xs, n, v, i, acc):
    if al_num_eq(i, n):
        return xa_rev_prepend(acc, cons(v, (tail(xs) if pairp(xs) else None)))
    elif (xs is None):
        return xa_obj_set_field(None, n, v, al_wrap((i + 1)), cons(None, acc))
    else:
        return xa_obj_set_field(tail(xs), n, v, al_wrap((i + 1)), cons(head(xs), acc))

# Mark a compiler-lowered ObjBundle (field 18 = `'ro-split-ok`) as obeying Alien's whole-bundle `.data` layout contract.
def xa_obj_mark_ro_ok(b):
    return xa_obj_set_field(b, 18, sym("ro-split-ok"), 0, None)

# Sum exact x86-64 `.data` payload bytes up to an explicit label/align terminator (op 0/50/51); unknown opcodes fail closed to 0.
# local
def xa_obj_x64_data_payload_sz(insts, acc):
    if (insts is None):
        return acc
    elif (not pairp(head(insts))):
        return 0
    else:
        ins = head(insts)
        __xar_case_k = head(ins)
        if al_equal(__xar_case_k, 0) or al_equal(__xar_case_k, 50) or al_equal(__xar_case_k, 51):
            return acc
        elif al_equal(__xar_case_k, 46) or al_equal(__xar_case_k, 47):
            return xa_obj_x64_data_payload_sz(tail(insts), al_wrap((acc + 8)))
        elif al_equal(__xar_case_k, 48):
            return xa_obj_x64_data_payload_sz(tail(insts), al_wrap((acc + al_len(nth(1, ins)))))
        elif al_equal(__xar_case_k, 49):
            n = nth(1, ins)
            if (numberp(n) and (not f64p(n)) and (n >= 0)):
                return xa_obj_x64_data_payload_sz(tail(insts), al_wrap((acc + n)))
            else:
                return 0
        else:
            return 0

# Emit `(nm 'data off sz 'obj)` for alias group `grp` (dot labels keep size 0).
# local
def xa_obj_x64_flush_dgrp(grp, psz, acc):
    if (grp is None):
        return acc
    else:
        nm = head(head(grp))
        off = tail(head(grp))
        return xa_obj_x64_flush_dgrp(tail(grp), psz, cons([nm, sym("data"), off, (0 if al_truthy(xa_obj_dot_lbl_p(nm)) else psz), sym("obj")], acc))

# Derive exact x86-64 `.data` symbol definitions and producer-emitted payload extents directly from normalized `ndata`.
def xa_obj_x64_data_defs(insts, data_m, grp, acc):
    if (insts is None):
        return reverse((acc if (grp is None) else xa_obj_x64_flush_dgrp(reverse(grp), 0, acc)))
    else:
        ins = head(insts)
        if (pairp(ins) and al_num_eq(head(ins), 0)):
            nm = nth(1, ins)
            if (not stringp(nm)):
                return xa_obj_x64_data_defs(tail(insts), data_m, grp, acc)
            else:
                off = data_m.get(nm)
                if (not numberp(off)):
                    raise RuntimeError(("undef " + nm))
                else:
                    return xa_obj_x64_data_defs(tail(insts), data_m, cons(cons(nm, off), grp), acc)
        elif (grp is None):
            return xa_obj_x64_data_defs(tail(insts), data_m, None, acc)
        else:
            return xa_obj_x64_data_defs(tail(insts), data_m, None, xa_obj_x64_flush_dgrp(reverse(grp), xa_obj_x64_data_payload_sz(insts, 0), acc))

# Strict allowlist of proven-immutable AIR-RT `(data name "raw" byte-list)` constant tables (mutable/unlisted fail closed to `.data`).
def xa_air_raw_data_ro_p(nm):
    return (
        stringp(nm) and
        (
            al_equal(nm, "rt_d_aes_rcon") or
            (
                al_equal(nm, "rt_d_bit32") or
                (
                    al_equal(nm, "rt_d_blake2b_iv") or
                    (
                        al_equal(nm, "rt_d_byte_strs") or
                        (
                            al_equal(nm, "rt_d_crc32c_s8") or
                            (
                                al_equal(nm, "rt_d_empty_map_raw") or
                                (
                                    al_equal(nm, "rt_d_f64_pow10") or
                                    (
                                        al_equal(nm, "rt_d_hmac_consts") or
                                        (
                                            al_equal(nm, "rt_d_keccak_rc") or
                                            (
                                                al_equal(nm, "rt_d_lut_delim") or
                                                (
                                                    al_equal(nm, "rt_d_lut_ws") or
                                                    (
                                                        al_equal(nm, "rt_d_mask8_idx") or
                                                        (
                                                            al_equal(nm, "rt_d_mldsa_zeta") or
                                                            (
                                                                al_equal(nm, "rt_d_mlkem_zeta") or
                                                                (
                                                                    al_equal(nm, "rt_d_pow10_16") or
                                                                    (
                                                                        al_equal(nm, "rt_d_pq_mul_zeta") or
                                                                        (
                                                                            al_equal(nm, "rt_d_pq_ntt_aux") or
                                                                            (
                                                                                al_equal(nm, "rt_d_ryu_binv") or
                                                                                (
                                                                                    al_equal(nm, "rt_d_ryu_bsp") or
                                                                                    (
                                                                                        al_equal(nm, "rt_d_ryu_cinv") or
                                                                                        (
                                                                                            al_equal(nm, "rt_d_ryu_csp") or
                                                                                            (
                                                                                                al_equal(nm, "rt_d_ryu_p5") or
                                                                                                (
                                                                                                    al_equal(nm, "rt_d_ryu_pow10_u64") or
                                                                                                    (
                                                                                                        al_equal(nm, "rt_d_sha1_iv") or
                                                                                                        (
                                                                                                            al_equal(nm, "rt_d_sha384_iv") or
                                                                                                            (
                                                                                                                al_equal(nm, "rt_d_sha512_iv") or
                                                                                                                (
                                                                                                                    al_equal(nm, "rt_d_sha512_k") or
                                                                                                                    (
                                                                                                                        al_equal(nm, "rt_d_sha_h0") or
                                                                                                                        (
                                                                                                                            al_equal(nm, "rt_d_sha_k") or
                                                                                                                            (
                                                                                                                                al_equal(nm, "rt_d_sha_k64") or
                                                                                                                                (
                                                                                                                                    al_equal(nm, "rt_d_simd_atom_k") or
                                                                                                                                    (
                                                                                                                                        al_equal(nm, "rt_d_simd_delim") or
                                                                                                                                        (
                                                                                                                                            al_equal(nm, "rt_d_simd_hmask") or
                                                                                                                                            (
                                                                                                                                                al_equal(nm, "rt_d_simd_html") or
                                                                                                                                                (
                                                                                                                                                    al_equal(nm, "rt_d_simd_ws") or
                                                                                                                                                    (
                                                                                                                                                        al_equal(nm, "rt_d_w1f_crc32_ieee_s8") or
                                                                                                                                                        (
                                                                                                                                                            al_equal(nm, "rt_d_w1f_crc32_ieee_t0") or
                                                                                                                                                            (
                                                                                                                                                                al_equal(nm, "rt_d_w1f_crc32c_tab") or
                                                                                                                                                                (
                                                                                                                                                                    al_equal(nm, "rt_d_w1n_i100_strs") or
                                                                                                                                                                    (
                                                                                                                                                                        al_equal(nm, "rt_d_w1n_p5div") or
                                                                                                                                                                        (
                                                                                                                                                                            al_equal(nm, "rt_d_w1n_ryu_hot_inv") or
                                                                                                                                                                            (
                                                                                                                                                                                al_equal(nm, "rt_d_w1n_ryu_hot_pos") or
                                                                                                                                                                                (
                                                                                                                                                                                    al_equal(nm, "rt_d_w1r5_qrecip") or
                                                                                                                                                                                    (
                                                                                                                                                                                        al_equal(nm, "rt_d_w1s_pl_delim") or
                                                                                                                                                                                        (
                                                                                                                                                                                            al_equal(nm, "rt_d_w2p_lc256") or
                                                                                                                                                                                            (
                                                                                                                                                                                                al_equal(nm, "rt_d_w2p_mask8") or
                                                                                                                                                                                                (
                                                                                                                                                                                                    al_equal(nm, "rt_d_w2p_nsec_lbl_c") or
                                                                                                                                                                                                    (
                                                                                                                                                                                                        al_equal(nm, "rt_d_w2p_nsec_lbl_s") or
                                                                                                                                                                                                        (
                                                                                                                                                                                                            al_equal(nm, "rt_d_w2p_nsec_magic") or
                                                                                                                                                                                                            (
                                                                                                                                                                                                                al_equal(nm, "acr_d_down_error") or
                                                                                                                                                                                                                (
                                                                                                                                                                                                                    al_equal(nm, "acr_d_down_normal") or
                                                                                                                                                                                                                    (
                                                                                                                                                                                                                        al_equal(nm, "acr_d_node_lbl_c") or
                                                                                                                                                                                                                        (
                                                                                                                                                                                                                            al_equal(nm, "acr_d_node_lbl_s") or
                                                                                                                                                                                                                            (al_equal(nm, "acr_d_node_magic") or al_equal(nm, "acr_d_probe_bytes"))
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

# True when a symbol/reloc section tag denotes `.rodata`.
def xa_obj_rodata_sec_p(sec):
    return (al_eq(sec, sym("rodata")) or al_equal(sec, "rodata"))

# Strict read-only symbol classifier: 0 (mutable/unlisted), 1 (1B), 2 (preserve align), 8 (8B), or 16 (16B).
# local
def xa_obj_ro_sym_cls(nm):
    if (not stringp(nm)):
        return 0
    else:
        n = al_len(nm)
        if (((n >= 6) and
                (al_truthy(string_eq_at(nm, 0, "xsymp_")) or
                    al_truthy(string_eq_at(nm, 0, "xsymn_")) or
                    al_truthy(string_eq_at(nm, 0, "xbign_")) or
                    al_truthy(string_eq_at(nm, 0, "rt_js_")))) or
            ((n >= 4) and al_truthy(string_eq_at(nm, 0, "xen_"))) or
            ((n >= 7) and al_truthy(string_eq_at(nm, 0, "m4b_fl_"))) or
            ((n >= 8) and
                (al_truthy(string_eq_at(nm, 0, "m4b_str_")) or
                    al_truthy(string_eq_at(nm, 0, "m4b_env_")) or
                    al_truthy(string_eq_at(nm, 0, "a64_str_")))) or
            ((n >= 9) and al_truthy(string_eq_at(nm, 0, "m4b_cstr_")))):
            return 1
        elif (((n >= 10) and al_truthy(string_eq_at(nm, 0, "m4b_shani_"))) or
            (al_equal(nm, "a64_sha256_k64") or
                al_equal(nm, "Lr5pf_shuf") or
                al_equal(nm, "Lr5v_lpf_consts") or
                al_equal(nm, "Lr5vf_fl16") or
                al_equal(nm, "Lr5v_ntu_tab"))):
            return 16
        elif (((n >= 5) and al_truthy(string_eq_at(nm, 0, "xstr_"))) or
            ((n >= 8) and
                (al_truthy(string_eq_at(nm, 0, "xbx_dfk_")) or
                    al_truthy(string_eq_at(nm, 0, "xba_dfk_")) or
                    al_truthy(string_eq_at(nm, 0, "m4b_msg_")))) or
            ((n >= 9) and
                (al_truthy(string_eq_at(nm, 0, "xbx_df64_")) or
                    al_truthy(string_eq_at(nm, 0, "xba_df64_")) or
                    al_truthy(string_eq_at(nm, 0, "xbx_vb16_")))) or
            ((n >= 10) and al_truthy(string_eq_at(nm, 0, "a64_d_msg_"))) or
            al_equal(nm, "rt_str_empty")):
            return 8
        elif ((n >= 7) and
            (al_truthy(string_eq_at(nm, 0, "xbx_dr_")) or al_truthy(string_eq_at(nm, 0, "xba_dr_")))):
            return 2
        else:
            return 0

# Maximum required alignment across all alias symbols sharing a `.rodata` span at `orig-off`.
# local
def xa_obj_ro_span_align(nms, orig_off, cur):
    if (nms is None):
        return cur
    else:
        oa = (16 if al_num_eq((orig_off & 15), 0) else (8 if al_num_eq((orig_off & 7), 0) else (4 if al_num_eq((orig_off & 3), 0) else (2 if al_num_eq((orig_off & 1), 0) else 1))))
        c = xa_obj_ro_sym_cls(head(nms))
        a = (1 if al_num_eq(c, 1) else (16 if al_num_eq(c, 16) else ((oa if (oa > 8) else 8) if al_num_eq(c, 8) else oa)))
        return xa_obj_ro_span_align(tail(nms), orig_off, (a if (a > cur) else cur))

# Scan local-defs for `'data` offset groups `off -> (non-ro-p . names)`, `sym-off-m`, max declared end `sz-end-m`, and `end-p`.
# local
def xa_obj_ro_scan_locals(defs, data_sz, off_m, sym_off_m, sz_end_m, offs, any_ro, end_p):
    if (defs is None):
        if al_truthy(any_ro):
            return [off_m, sym_off_m, sz_end_m, offs, end_p]
        else:
            return None
    else:
        d = head(defs)
        nm = xa_obj_sym_name(d)
        sec = xa_obj_sym_sec(d)
        off = xa_obj_sym_off(d)
        sz = xa_obj_sym_size(d)
        if al_truthy(xa_obj_rodata_sec_p(sec)):
            return None
        elif (not (al_eq(sec, sym("data")) or al_equal(sec, "data"))):
            return xa_obj_ro_scan_locals(tail(defs), data_sz, off_m, sym_off_m, sz_end_m, offs, any_ro, end_p)
        elif ((not stringp(nm)) or
            (not numberp(off)) or
            f64p(off) or
            (not numberp(sz)) or
            f64p(sz) or
            (off < 0) or
            (off > data_sz) or
            (sz < 0) or
            ((off + sz) > data_sz)):
            return None
        elif ((nm in sym_off_m) and (not al_num_eq(sym_off_m.get(nm), off))):
            return None
        elif al_num_eq(off, data_sz):
            return xa_obj_ro_scan_locals(tail(defs), data_sz, off_m, map_put(sym_off_m, nm, off), sz_end_m, offs, any_ro, True)
        else:
            ro_p = (al_bool((xa_obj_ro_sym_cls(nm) > 0)) and al_bool((sz > 0)))
            prev = off_m.get(off)
            non_ro = (True if (not al_truthy(ro_p)) else (head(prev) if pairp(prev) else None))
            nms = cons(nm, (tail(prev) if pairp(prev) else None))
            offs1 = (offs if pairp(prev) else cons(off, offs))
            pe = sz_end_m.get(off)
            ee = (al_wrap((off + sz)) if (sz > 0) else 0)
            se1 = (map_put(sz_end_m, off, ee) if ((ee > 0) and ((pe is None) or (ee > pe))) else sz_end_m)
            return xa_obj_ro_scan_locals(tail(defs), data_sz, map_put(off_m, off, cons(non_ro, nms)), map_put(sym_off_m, nm, off), se1, offs1, (any_ro if al_truthy(any_ro) else ro_p), end_p)

# Pin `'data` global-defs and index global names into `rng-m` for boundary-range pinning.
# local
def xa_obj_ro_scan_globals(gdefs, data_sz, off_m, offs, end_p, rng_m):
    if (gdefs is None):
        return [off_m, offs, end_p, rng_m]
    else:
        d = head(gdefs)
        nm = xa_obj_sym_name(d)
        sec = xa_obj_sym_sec(d)
        off = xa_obj_sym_off(d)
        sz = xa_obj_sym_size(d)
        if al_truthy(xa_obj_rodata_sec_p(sec)):
            return None
        elif (not (al_eq(sec, sym("data")) or al_equal(sec, "data"))):
            return xa_obj_ro_scan_globals(tail(gdefs), data_sz, off_m, offs, end_p, rng_m)
        elif ((not stringp(nm)) or
            (not numberp(off)) or
            f64p(off) or
            (not numberp(sz)) or
            f64p(sz) or
            (off < 0) or
            (off > data_sz) or
            (sz < 0) or
            ((off + sz) > data_sz)):
            return None
        elif ((nm in rng_m) and (not al_num_eq(rng_m.get(nm), off))):
            return None
        elif al_num_eq(off, data_sz):
            return xa_obj_ro_scan_globals(tail(gdefs), data_sz, off_m, offs, True, map_put(rng_m, nm, off))
        else:
            prev = off_m.get(off)
            nms = (tail(prev) if pairp(prev) else None)
            return xa_obj_ro_scan_globals(tail(gdefs), data_sz, map_put(off_m, off, cons(True, nms)), (offs if pairp(prev) else cons(off, offs)), end_p, map_put(rng_m, nm, off))

# Build contiguous spans `#(off nxt ro-ok names)` over `[0, data-sz)` requiring certified `de > off`; unlabeled `[de, nxt)` stays in `.data`.
# local
def xa_obj_ro_build_spans(offs, data_sz, off_m, sz_end_m, end_m, acc):
    if (offs is None):
        return cons(reverse(acc), end_m)
    else:
        off = head(offs)
        nxt = (head(tail(offs)) if pairp(tail(offs)) else data_sz)
        grp = off_m.get(off)
        ro0 = (pairp(grp) and (al_bool((not al_truthy(head(grp)))) and pairp(tail(grp))))
        nms = (tail(grp) if pairp(grp) else None)
        de = (sz_end_m.get(off) if al_truthy(ro0) else None)
        has_ext = (numberp(de) and al_bool((de > off)))
        if (al_truthy(ro0) and al_truthy(has_ext) and (de < nxt)):
            return xa_obj_ro_build_spans(tail(offs), data_sz, off_m, sz_end_m, map_put(map_put(end_m, off, de), de, nxt), cons([de, nxt, None, None], cons([off, de, True, nms], acc)))
        else:
            return xa_obj_ro_build_spans(tail(offs), data_sz, off_m, sz_end_m, map_put(end_m, off, nxt), cons([off, nxt, (has_ext if al_truthy(ro0) else None), nms], acc))

# Collect sorted ascending `.data` reloc site offsets with bounds check, or `'bad`.
# local
def xa_obj_ro_drel_offs(drelocs, data_sz, acc):
    if (drelocs is None):
        return xa_obj_elf_sort_ints(acc)
    else:
        off = xa_obj_dr_off(head(drelocs))
        if ((not numberp(off)) or f64p(off) or (off < 0) or ((off + 8) > data_sz)):
            return sym("bad")
        else:
            return xa_obj_ro_drel_offs(tail(drelocs), data_sz, cons(off, acc))

# Collect pinned `[off, off + sz)` intervals for `'data` symbols spanning past `nxt`.
# local
def xa_obj_ro_pin_syms(defs, end_m, data_sz, pins):
    if (defs is None):
        return pins
    else:
        d = head(defs)
        sec = xa_obj_sym_sec(d)
        if (not (al_eq(sec, sym("data")) or al_equal(sec, "data"))):
            return xa_obj_ro_pin_syms(tail(defs), end_m, data_sz, pins)
        else:
            off = xa_obj_sym_off(d)
            sz = xa_obj_sym_size(d)
            nxt = (end_m.get(off) if (off < data_sz) else data_sz)
            return xa_obj_ro_pin_syms(tail(defs), end_m, data_sz, (
                cons(cons(off, al_wrap((off + sz))), pins)
                if ((sz > 0) and (al_wrap((off + sz)) > nxt))
                else pins
            ))

# Pin `[start, end)` for one strict `(s1 s2 e1 e2)` boundary marker pair in `rng-m`; fails closed on unmatched side.
# local
def xa_obj_ro_pin_one(s1, s2, e1, e2, rng_m, pins):
    if al_eq(pins, sym("bad")):
        return sym("bad")
    else:
        hs1 = al_bool((s1 in rng_m))
        hs2 = (stringp(s2) and al_bool((s2 in rng_m)))
        hs = (hs1 if al_truthy(hs1) else hs2)
        he1 = al_bool((e1 in rng_m))
        he2 = (stringp(e2) and al_bool((e2 in rng_m)))
        he = (he1 if al_truthy(he1) else he2)
        if ((not al_truthy(hs)) and (not al_truthy(he))):
            return pins
        elif ((not al_truthy(hs)) or (not al_truthy(he))):
            return sym("bad")
        else:
            os1 = (rng_m.get(s1) if al_truthy(hs1) else None)
            os2 = (rng_m.get(s2) if al_truthy(hs2) else None)
            so = ((os1 if (os1 < os2) else os2) if (al_truthy(hs1) and al_truthy(hs2)) else (os1 if al_truthy(hs1) else os2))
            oe1 = (rng_m.get(e1) if al_truthy(he1) else None)
            oe2 = (rng_m.get(e2) if al_truthy(he2) else None)
            eo = ((oe1 if (oe1 > oe2) else oe2) if (al_truthy(he1) and al_truthy(he2)) else (oe1 if al_truthy(he1) else oe2))
            if (so > eo):
                return sym("bad")
            elif (so < eo):
                return cons(cons(so, eo), pins)
            else:
                return pins

# Byte access width for a `.text` reloc (`+w` load, `-w` store, `1` addr-only, `0` unknown/fail-closed).
# local
def xa_obj_ro_trel_w(r, ts):
    rk = xa_obj_tr_kind(r)
    off = xa_obj_tr_off(r)
    d = (0 if (al_eq(rk, sym("x64-pc32")) or al_equal(rk, "x64-pc32")) else (1 if (al_eq(rk, sym("a64-adrp")) or
        al_equal(rk, "a64-adrp") or
        al_eq(rk, sym("a64-add-lo12")) or
        al_equal(rk, "a64-add-lo12")) else (16 if (al_eq(rk, sym("a64-ldst128-lo12")) or al_equal(rk, "a64-ldst128-lo12")) else (8 if (al_eq(rk, sym("a64-ldst64-lo12")) or al_equal(rk, "a64-ldst64-lo12")) else (4 if (al_eq(rk, sym("a64-ldst32-lo12")) or al_equal(rk, "a64-ldst32-lo12")) else (2 if (al_eq(rk, sym("a64-ldst16-lo12")) or al_equal(rk, "a64-ldst16-lo12")) else (9 if (al_eq(rk, sym("a64-ldst8-lo12")) or al_equal(rk, "a64-ldst8-lo12")) else -1)))))))
    if (d < 0):
        return 0
    elif al_num_eq(d, 0):
        if ((not stringp(ts)) or
            (not numberp(off)) or
            f64p(off) or
            (off < 3) or
            (al_wrap((off + 4)) > al_len(ts))):
            return 0
        else:
            b1 = al_at(ts, al_wrap((off - 1)))
            b2 = al_at(ts, al_wrap((off - 2)))
            b3 = al_at(ts, al_wrap((off - 3)))
            if (not al_num_eq((b1 & 199), 5)):
                return 0
            elif (al_num_eq(b2, 141) and (al_num_eq(b3, 72) or al_num_eq(b3, 76))):
                return 1
            elif (al_num_eq(b2, 139) and (al_num_eq(b3, 72) or al_num_eq(b3, 76))):
                return 8
            elif (al_num_eq(b2, 137) and (al_num_eq(b3, 72) or al_num_eq(b3, 76))):
                return -8
            elif (al_num_eq(b2, 111) and
                al_num_eq(b3, 15) and
                (off >= 4) and
                (al_num_eq(al_at(ts, al_wrap((off - 4))), 243) or
                    ((off >= 5) and
                        al_num_eq(al_at(ts, al_wrap((off - 4))), 68) and
                        al_num_eq(al_at(ts, al_wrap((off - 5))), 243)))):
                return 16
            else:
                return 0
    elif al_num_eq(d, 1):
        return 1
    else:
        w = (1 if al_num_eq(d, 9) else d)
        if ((not stringp(ts)) or
            (not numberp(off)) or
            f64p(off) or
            (off < 0) or
            (not al_num_eq((off & 3), 0)) or
            (al_wrap((off + 4)) > al_len(ts))):
            return 0
        else:
            b2 = al_at(ts, al_wrap((off + 2)))
            b3 = al_at(ts, al_wrap((off + 3)))
            opc = (b2 >> 6)
            if (al_num_eq(w, 16) and al_num_eq(b3, 61)):
                if al_num_eq(opc, 3):
                    return 16
                elif al_num_eq(opc, 2):
                    return -16
                else:
                    return 0
            elif (al_num_eq(w, 8) and (al_num_eq(b3, 249) or al_num_eq(b3, 253))):
                if al_num_eq(opc, 0):
                    return -8
                elif al_num_eq(opc, 1):
                    return 8
                else:
                    return 0
            elif (al_num_eq(w, 4) and (al_num_eq(b3, 185) or al_num_eq(b3, 189))):
                if al_num_eq(opc, 0):
                    return -4
                elif (al_num_eq(opc, 1) or (al_num_eq(b3, 185) and al_num_eq(opc, 2))):
                    return 4
                else:
                    return 0
            elif (al_num_eq(w, 2) and (al_num_eq(b3, 121) or al_num_eq(b3, 125))):
                if al_num_eq(opc, 0):
                    return -2
                elif (al_num_eq(opc, 1) or (al_num_eq(b3, 121) and (opc >= 2))):
                    return 2
                else:
                    return 0
            elif (al_num_eq(w, 1) and (al_num_eq(b3, 57) or al_num_eq(b3, 61))):
                if al_num_eq(opc, 0):
                    return -1
                elif (al_num_eq(opc, 1) or (al_num_eq(b3, 57) and (opc >= 2))):
                    return 1
                else:
                    return 0
            else:
                return 0

# Collect out-of-span/write `'data` reloc pins (checking full load/store access width) and mark mod-16 offsets in `mod16-m`.
# local
def xa_obj_ro_pin_rels(rels, is_trel, ts, sym_off_m, end_m, data_sz, pins, mod16_m):
    if (rels is None):
        return cons(pins, mod16_m)
    else:
        r = head(rels)
        skind = (xa_obj_tr_skind(r) if al_truthy(is_trel) else xa_obj_dr_skind(r))
        if (not (al_eq(skind, sym("data")) or al_equal(skind, "data"))):
            return xa_obj_ro_pin_rels(tail(rels), is_trel, ts, sym_off_m, end_m, data_sz, pins, mod16_m)
        else:
            sname = (xa_obj_tr_sname(r) if al_truthy(is_trel) else xa_obj_dr_sname(r))
            add = (xa_obj_tr_addend(r) if al_truthy(is_trel) else xa_obj_dr_addend(r))
            soff = sym_off_m.get(sname)
            raw_w = (xa_obj_ro_trel_w(r, ts) if al_truthy(is_trel) else 1)
            if ((soff is None) or
                al_num_eq(raw_w, 0) or
                (not numberp(add)) or
                f64p(add) or
                (add < -2147483648) or
                (add > 2147483647)):
                return sym("bad")
            else:
                send = (end_m.get(soff) if (soff < data_sz) else data_sz)
                slen = al_wrap((send - soff))
                wr_p = al_bool((raw_w < 0))
                acc_w = (al_wrap((0 - raw_w)) if al_truthy(wr_p) else raw_w)
                m1 = (
                    map_put(mod16_m, soff, True)
                    if ((not al_num_eq(add, 0)) or ((not al_truthy(wr_p)) and (acc_w > 1)))
                    else mod16_m
                )
                if ((not al_truthy(wr_p)) and
                    ((al_num_eq(add, 0) and al_num_eq(acc_w, 1)) or
                        ((add >= 0) and (al_wrap((add + acc_w)) <= slen)))):
                    return xa_obj_ro_pin_rels(tail(rels), is_trel, ts, sym_off_m, end_m, data_sz, pins, m1)
                else:
                    tgt = al_wrap((soff + add))
                    lo0 = (tgt if (tgt < soff) else soff)
                    lo = (0 if (lo0 < 0) else lo0)
                    hi0 = al_wrap((tgt + acc_w))
                    hi1 = (hi0 if (hi0 > send) else send)
                    hi = (data_sz if (hi1 > data_sz) else hi1)
                    return xa_obj_ro_pin_rels(tail(rels), is_trel, ts, sym_off_m, end_m, data_sz, (cons(cons(lo, hi), pins) if (lo < hi) else pins), m1)

# Merge two ascending `(lo . hi)` pin interval lists.
# local
def xa_obj_ro_merge_pins(a, b, acc):
    if (a is None):
        return xa_rev_prepend(acc, b)
    elif (b is None):
        return xa_rev_prepend(acc, a)
    elif (head(head(a)) <= head(head(b))):
        return xa_obj_ro_merge_pins(tail(a), b, cons(head(a), acc))
    else:
        return xa_obj_ro_merge_pins(a, tail(b), cons(head(b), acc))

# Pairwise merge pass over sorted `(lo . hi)` pin interval runs.
# local
def xa_obj_ro_merge_pin_runs(runs, acc):
    if (runs is None):
        return reverse(acc)
    elif (tail(runs) is None):
        return reverse(cons(head(runs), acc))
    else:
        return xa_obj_ro_merge_pin_runs(tail(tail(runs)), cons(xa_obj_ro_merge_pins(head(runs), head(tail(runs)), None), acc))

# Bottom-up O(P log P) merge sort of `(lo . hi)` pin intervals ascending by `lo`.
# local
def xa_obj_ro_sort_pins(runs):
    if (runs is None):
        return None
    elif (tail(runs) is None):
        return head(runs)
    else:
        return xa_obj_ro_sort_pins(xa_obj_ro_merge_pin_runs(runs, None))

# True when `nms` contains any `xsymp_` (or `xsymn_` when `pfx-only` is nil) packed symbol-table label.
# local
def xa_obj_ro_symrun_nms_p(nms, pfx_only):
    if (nms is None):
        return None
    elif (stringp(head(nms)) and
        (al_len(head(nms)) >= 6) and
        al_truthy(string_eq_at(head(nms), 0, "xsymp_"))):
        return True
    elif ((not al_truthy(pfx_only)) and
        stringp(head(nms)) and
        (al_len(head(nms)) >= 6) and
        al_truthy(string_eq_at(head(nms), 0, "xsymn_"))):
        return True
    else:
        return xa_obj_ro_symrun_nms_p(tail(nms), pfx_only)

# Find `[lo, hi)` bounding the packed `xsymp_*..xsymn_*` run when `xsymp_` is present (`nil` otherwise).
# local
def xa_obj_ro_symrun_bounds(spans, has_p, lo, hi):
    if (spans is None):
        if (al_truthy(has_p) and (lo >= 0) and (lo < hi)):
            return cons(lo, hi)
        else:
            return None
    else:
        sp = head(spans)
        off = al_at(sp, 0)
        nxt = al_at(sp, 1)
        nms = al_at(sp, 3)
        is_p = xa_obj_ro_symrun_nms_p(nms, True)
        is_s = (is_p if al_truthy(is_p) else xa_obj_ro_symrun_nms_p(nms, None))
        return xa_obj_ro_symrun_bounds(tail(spans), (has_p if al_truthy(has_p) else is_p), (off if (al_truthy(is_s) and ((lo < 0) or (off < lo))) else lo), (nxt if (al_truthy(is_s) and (nxt > hi)) else hi))

# True when every span intersecting `[lo, hi)` moves atomically to `.rodata` with 0 inter-span alignment padding.
# local
def xa_obj_ro_symrun_ok_p(spans, lo, hi, droffs, pins, pin_hi, mod16_m, first_p):
    if (spans is None):
        return True
    else:
        sp = head(spans)
        off = al_at(sp, 0)
        nxt = al_at(sp, 1)
        ro0 = al_at(sp, 2)
        nms = al_at(sp, 3)
        dr1 = xa_obj_ro_adv_droffs(droffs, off)
        ap = xa_obj_ro_adv_pins(pins, nxt, pin_hi)
        pins1 = head(ap)
        pin_hi1 = tail(ap)
        if (nxt <= lo):
            return xa_obj_ro_symrun_ok_p(tail(spans), lo, hi, dr1, pins1, pin_hi1, mod16_m, first_p)
        elif (off >= hi):
            return True
        elif (al_truthy(ro0) and
            (not (pairp(dr1) and (head(dr1) < nxt))) and
            (not (pin_hi1 > off)) and
            (al_truthy(first_p) or
                ((not (off in mod16_m)) and al_num_eq(xa_obj_ro_span_align(nms, off, 1), 1)))):
            return xa_obj_ro_symrun_ok_p(tail(spans), lo, hi, dr1, pins1, pin_hi1, mod16_m, None)
        else:
            return None

# Advance sorted ascending `(lo . hi)` pin intervals with `lo < nxt`, updating running `pin-hi`.
# local
def xa_obj_ro_adv_pins(pins, nxt, pin_hi):
    if (pairp(pins) and (head(head(pins)) < nxt)):
        hi = tail(head(pins))
        return xa_obj_ro_adv_pins(tail(pins), nxt, (hi if (hi > pin_hi) else pin_hi))
    else:
        return cons(pins, pin_hi)

# Advance sorted ascending `.data` relocation site offsets past entries ending at or before `off`.
# local
def xa_obj_ro_adv_droffs(droffs, off):
    if (pairp(droffs) and (al_wrap((head(droffs) + 8)) <= off)):
        return xa_obj_ro_adv_droffs(tail(droffs), off)
    else:
        return droffs

# Partition spans into `.rodata` and `.data` chunks in one O(N + R + P) sweep with mod-16 congruence & required alignment.
# local
def xa_obj_ro_partition(spans, data_str, droffs, pins, pin_hi, mod16_m, ro_pos, da_pos, ro_ch, da_ch, moved_m, kept_m, kept_ivs, end_p, data_sz):
    if (spans is None):
        end_pad = ((al_wrap((al_wrap(((data_sz & 15) - (da_pos & 15))) + 16)) & 15) if al_truthy(end_p) else 0)
        da_ch1 = (cons(xa_obj_elf_zeros_str(end_pad), da_ch) if (end_pad > 0) else da_ch)
        return [
            ("" if (ro_ch is None) else bytes_concat(reverse(ro_ch))),
            ("" if (da_ch1 is None) else bytes_concat(reverse(da_ch1))),
            al_wrap((da_pos + end_pad)),
            moved_m,
            kept_m,
            vec(*reverse(kept_ivs))
        ]
    else:
        sp = head(spans)
        off = al_at(sp, 0)
        nxt = al_at(sp, 1)
        ro0 = al_at(sp, 2)
        nms = al_at(sp, 3)
        dr1 = xa_obj_ro_adv_droffs(droffs, off)
        ap = xa_obj_ro_adv_pins(pins, nxt, pin_hi)
        pins1 = head(ap)
        pin_hi1 = tail(ap)
        slen = al_wrap((nxt - off))
        slice = al_sub(data_str, off, nxt)
        move_p = (
            (al_bool((not (pairp(dr1) and (head(dr1) < nxt)))) and al_bool((not (pin_hi1 > off))))
            if al_truthy(ro0)
            else None
        )
        if al_truthy(move_p):
            ro_al = (
                al_wrap((ro_pos + (al_wrap((al_wrap(((off & 15) - (ro_pos & 15))) + 16)) & 15)))
                if (off in mod16_m)
                else xa_obj_elf_align(ro_pos, xa_obj_ro_span_align(nms, off, 1))
            )
            pad = al_wrap((ro_al - ro_pos))
            ch1 = (cons(slice, cons(xa_obj_elf_zeros_str(pad), ro_ch)) if (pad > 0) else cons(slice, ro_ch))
            return xa_obj_ro_partition(tail(spans), data_str, dr1, pins1, pin_hi1, mod16_m, al_wrap((ro_al + slen)), da_pos, ch1, da_ch, map_put(moved_m, off, ro_al), kept_m, kept_ivs, end_p, data_sz)
        else:
            pad = (al_wrap((al_wrap(((off & 15) - (da_pos & 15))) + 16)) & 15)
            da_al = al_wrap((da_pos + pad))
            ch1 = (cons(slice, cons(xa_obj_elf_zeros_str(pad), da_ch)) if (pad > 0) else cons(slice, da_ch))
            return xa_obj_ro_partition(tail(spans), data_str, dr1, pins1, pin_hi1, mod16_m, ro_pos, al_wrap((da_al + slen)), ro_ch, ch1, moved_m, map_put(kept_m, off, da_al), cons([off, nxt, da_al], kept_ivs), end_p, data_sz)

# Rewrite `'data` symbol definitions to `'rodata` or remapped `'data` offsets and collect moved symbol names.
# local
def xa_obj_ro_remap_syms(defs, data_sz, da_sz, moved_m, kept_m, ro_set, acc):
    if (defs is None):
        return cons(reverse(acc), ro_set)
    else:
        d = head(defs)
        sec = xa_obj_sym_sec(d)
        if (not (al_eq(sec, sym("data")) or al_equal(sec, "data"))):
            return xa_obj_ro_remap_syms(tail(defs), data_sz, da_sz, moved_m, kept_m, ro_set, cons(d, acc))
        else:
            nm = xa_obj_sym_name(d)
            off = xa_obj_sym_off(d)
            sz = xa_obj_sym_size(d)
            tail_2 = xa_obj_bss_drop(d, 4)
            if al_num_eq(off, data_sz):
                return xa_obj_ro_remap_syms(tail(defs), data_sz, da_sz, moved_m, kept_m, ro_set, cons(cons(nm, cons(sym("data"), cons(da_sz, cons(0, tail_2)))), acc))
            elif (off in moved_m):
                return xa_obj_ro_remap_syms(tail(defs), data_sz, da_sz, moved_m, kept_m, map_put(ro_set, nm, True), cons(cons(nm, cons(sym("rodata"), cons(moved_m.get(off), cons(sz, tail_2)))), acc))
            else:
                return xa_obj_ro_remap_syms(tail(defs), data_sz, da_sz, moved_m, kept_m, ro_set, cons(cons(nm, cons(sym("data"), cons(kept_m.get(off), cons(sz, tail_2)))), acc))

# Rewrite `.text` relocation section kinds from `'data` -> `'rodata` for moved targets.
# local
def xa_obj_ro_remap_trels(trels, ro_set, acc):
    if (trels is None):
        return reverse(acc)
    else:
        r = head(trels)
        skind = xa_obj_tr_skind(r)
        sname = xa_obj_tr_sname(r)
        return xa_obj_ro_remap_trels(tail(trels), ro_set, cons(
            (
                xa_obj_mk_treloc(xa_obj_tr_off(r), xa_obj_tr_kind(r), sym("rodata"), sname, xa_obj_tr_addend(r), xa_obj_tr_nextoff(r))
                if ((al_eq(skind, sym("data")) or al_equal(skind, "data")) and (sname in ro_set))
                else r
            ),
            acc
        ))

# Binary search `kept-ivs` (`#(orig-off orig-nxt new-da-off)`) for the kept `.data` span containing `off`.
# local
def xa_obj_ro_find_iv(ivs, off, lo, hi):
    if (lo > hi):
        raise RuntimeError(("ro-split: unmapped drel " + str(off)))
    else:
        mid = (al_wrap((lo + hi)) >> 1)
        iv = al_at(ivs, mid)
        if (off < al_at(iv, 0)):
            return xa_obj_ro_find_iv(ivs, off, lo, al_wrap((mid - 1)))
        elif (off >= al_at(iv, 1)):
            return xa_obj_ro_find_iv(ivs, off, al_wrap((mid + 1)), hi)
        else:
            return iv

# Remap `.data` relocation site offsets into compacted `.data` and update moved target `skind` to `'rodata`.
# local
def xa_obj_ro_remap_drels(drels, kept_ivs, n_ivs, ro_set, acc):
    if (drels is None):
        return reverse(acc)
    else:
        r = head(drels)
        off = xa_obj_dr_off(r)
        iv = xa_obj_ro_find_iv(kept_ivs, off, 0, al_wrap((n_ivs - 1)))
        noff = al_wrap((al_at(iv, 2) + al_wrap((off - al_at(iv, 0)))))
        skind = xa_obj_dr_skind(r)
        sname = xa_obj_dr_sname(r)
        nskind = (
            sym("rodata")
            if ((al_eq(skind, sym("data")) or al_equal(skind, "data")) and (sname in ro_set))
            else skind
        )
        return xa_obj_ro_remap_drels(tail(drels), kept_ivs, n_ivs, ro_set, cons(xa_obj_mk_dreloc(noff, nskind, sname, xa_obj_dr_addend(r)), acc))

# Partition provably immutable, relocation-free static data into `(rodata-str . new-bundle)` for ELF64/Mach-O64/PE-COFF
# in O(N log N + D log K + P log P); one-shot pass requiring whole-bundle `'ro-split-ok` (field 18) from trusted lowering.
def xa_obj_split_rodata_bundle(bundle):
    data_str = xa_obj_elf_payload_str(xa_obj_b_data(bundle))
    data_sz = al_len(data_str)
    if ((data_sz <= 0) or
        (not ((xa_list_len(bundle) > 18) and al_eq(nth(18, bundle), sym("ro-split-ok"))))):
        return cons("", bundle)
    else:
        locals = xa_obj_b_locals(bundle)
        globals = xa_obj_b_globals(bundle)
        trelocs = xa_obj_b_trelocs(bundle)
        drelocs = xa_obj_b_drelocs(bundle)
        sc = xa_obj_ro_scan_locals(locals, data_sz, {}, {}, {}, None, None, None)
        if (sc is None):
            return cons("", bundle)
        else:
            gc = xa_obj_ro_scan_globals(globals, data_sz, nth(0, sc), nth(3, sc), nth(4, sc), nth(1, sc))
            if (gc is None):
                return cons("", bundle)
            else:
                offs0 = xa_obj_elf_sort_ints(nth(1, gc))
                offs = (cons(0, offs0) if (pairp(offs0) and (head(offs0) > 0)) else offs0)
                sp_res = xa_obj_ro_build_spans(offs, data_sz, nth(0, gc), nth(2, sc), {}, None)
                spans = head(sp_res)
                end_m = tail(sp_res)
                droffs = xa_obj_ro_drel_offs(drelocs, data_sz, None)
                sym_off_m = nth(1, sc)
                p0 = (
                    sym("bad")
                    if al_eq(droffs, sym("bad"))
                    else (
                        lambda rm, ps:
                            (
                                lambda __th_1:
                                    (
                                        lambda __th_2:
                                            (
                                                lambda __th_3:
                                                    (
                                                        lambda __th_4:
                                                            (
                                                                lambda __th_5:
                                                                    xa_obj_ro_pin_one("rt_cli_argc", None, "rt_peer_lock", "rt_semi_size", rm, __th_5)
                                                            )(xa_obj_ro_pin_one("xa_mut_globals_start", None, "xa_mut_globals_end", None, rm, __th_4))
                                                    )(xa_obj_ro_pin_one("xa_const_globals_start", None, "xa_const_globals_end", None, rm, __th_3))
                                            )(xa_obj_ro_pin_one("xa_user_globals_start", None, "xa_user_globals_end", None, rm, __th_2))
                                    )(xa_obj_ro_pin_one("rt_static_roots_start", "a64_static_roots_start", "rt_static_roots_end", None, rm, __th_1))
                            )(ps)
                    )(nth(3, gc), xa_obj_ro_pin_syms(globals, end_m, data_sz, xa_obj_ro_pin_syms(locals, end_m, data_sz, None)))
                )
                text_str = ("" if (trelocs is None) else xa_obj_elf_payload_str(xa_obj_b_text(bundle)))
                r1 = (
                    sym("bad")
                    if al_eq(p0, sym("bad"))
                    else xa_obj_ro_pin_rels(trelocs, True, text_str, sym_off_m, end_m, data_sz, p0, {})
                )
                r2 = (
                    sym("bad")
                    if al_eq(r1, sym("bad"))
                    else xa_obj_ro_pin_rels(drelocs, None, "", sym_off_m, end_m, data_sz, head(r1), tail(r1))
                )
                if al_eq(r2, sym("bad")):
                    return cons("", bundle)
                else:
                    pins0 = xa_obj_ro_sort_pins(xa_obj_elf_singletons(head(r2), None))
                    sr = xa_obj_ro_symrun_bounds(spans, None, -1, 0)
                    pins = (
                        xa_obj_ro_sort_pins(xa_obj_elf_singletons(cons(sr, head(r2)), None))
                        if (pairp(sr) and
                            (not al_truthy(xa_obj_ro_symrun_ok_p(spans, head(sr), tail(sr), droffs, pins0, 0, tail(r2), True))))
                        else pins0
                    )
                    pr = xa_obj_ro_partition(spans, data_str, droffs, pins, 0, tail(r2), 0, 0, None, None, {}, {}, None, nth(2, gc), data_sz)
                    ro_str = nth(0, pr)
                    da_str = nth(1, pr)
                    if al_num_eq(al_len(ro_str), 0):
                        return cons("", bundle)
                    else:
                        da_sz = nth(2, pr)
                        moved_m = nth(3, pr)
                        kept_m = nth(4, pr)
                        kept_ivs = nth(5, pr)
                        lr = xa_obj_ro_remap_syms(locals, data_sz, da_sz, moved_m, kept_m, {}, None)
                        gr = xa_obj_ro_remap_syms(globals, data_sz, da_sz, moved_m, kept_m, tail(lr), None)
                        ro_set = tail(gr)
                        trels1 = xa_obj_ro_remap_trels(trelocs, ro_set, None)
                        drels1 = (
                            None
                            if (drelocs is None)
                            else xa_obj_ro_remap_drels(drelocs, kept_ivs, al_len(kept_ivs), ro_set, None)
                        )
                        tail0 = xa_obj_bss_drop(bundle, 15)
                        nb = xa_append_fast(
                            xa_obj_mk_bundle(xa_obj_b_arch(bundle), xa_obj_b_os(bundle), xa_obj_b_fmt(bundle), xa_obj_b_lib_p(bundle), xa_obj_b_lib_pfx(bundle), xa_obj_b_minos(bundle), xa_obj_b_sdk(bundle), xa_obj_b_text(bundle), da_str, xa_obj_b_bss(bundle), trels1, drels1, head(lr), head(gr), xa_obj_b_exts(bundle)),
                            (
                                cons(
                                    head(tail0),
                                    (
                                        cons(head(tail(tail0)), ([head(tail(tail(tail0)))] if pairp(tail(tail(tail0))) else None))
                                        if pairp(tail(tail0))
                                        else None
                                    )
                                )
                                if pairp(tail0)
                                else None
                            )
                        )
                        return cons(ro_str, nb)

# Build `.shstrtab` bytes and section-name offset table for executable section `text-sec-name` (default `".text"`).
# local
def xa_obj_elf_build_shstr(text_sec_name, ro_p, leaf_p):
    rt_name = (".rela" + text_sec_name)
    o_text = 1
    o_data = al_wrap((o_text + al_wrap((al_len(text_sec_name) + 1))))
    o_bss = al_wrap((o_data + 6))
    o_rt = al_wrap((o_bss + 5))
    o_rd = al_wrap((o_rt + al_wrap((al_len(rt_name) + 1))))
    o_sym = al_wrap((o_rd + 11))
    o_str = al_wrap((o_sym + 8))
    o_shstr = al_wrap((o_str + 8))
    o_gnu = al_wrap((o_shstr + 10))
    o_ro = al_wrap((o_gnu + 16))
    o_leaf = (al_wrap((o_ro + 8)) if al_truthy(ro_p) else o_ro)
    r0 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (
                                        lambda __th_5:
                                            (
                                                lambda __th_6:
                                                    (
                                                        lambda __th_7:
                                                            (
                                                                lambda __th_8:
                                                                    (
                                                                        lambda __th_9:
                                                                            xa_obj_elf_push_cstr(".note.GNU-stack", __th_9)
                                                                    )(xa_obj_elf_push_cstr(".shstrtab", __th_8))
                                                            )(xa_obj_elf_push_cstr(".strtab", __th_7))
                                                    )(xa_obj_elf_push_cstr(".symtab", __th_6))
                                            )(xa_obj_elf_push_cstr(".rela.data", __th_5))
                                    )(xa_obj_elf_push_cstr(rt_name, __th_4))
                            )(xa_obj_elf_push_cstr(".bss", __th_3))
                    )(xa_obj_elf_push_cstr(".data", __th_2))
            )(xa_obj_elf_push_cstr(text_sec_name, __th_1))
    )([0])
    r1 = (xa_obj_elf_push_cstr(".rodata", r0) if al_truthy(ro_p) else r0)
    r2 = (xa_obj_elf_push_cstr(".note.alien.leaf", r1) if al_truthy(leaf_p) else r1)
    shstr_str = xa_obj_elf_blist_str_loop(reverse(r2), None, 0, None)
    return [shstr_str, o_text, o_data, o_bss, o_rt, o_rd, o_sym, o_str, o_shstr, o_gnu, o_leaf, o_ro]

# Extract optional tail metadata slot `(text-sec-name text-align explicit-sizes-map)` from `bundle`, defaulting to `(".text" 64 nil)`.
# local
def xa_obj_elf_tail_meta(bundle):
    tail_2 = xa_obj_bss_drop(bundle, 15)
    m = (head(tail_2) if (pairp(tail_2) and pairp(head(tail_2))) else None)
    sec = (nth(0, m) if (pairp(m) and stringp(nth(0, m)) and (al_len(nth(0, m)) > 0)) else ".text")
    al = (nth(1, m) if (pairp(m) and pairp(tail(m)) and numberp(nth(1, m)) and (nth(1, m) > 0)) else 64)
    szm = (nth(2, m) if (pairp(m) and pairp(tail(m)) and pairp(tail(tail(m)))) else None)
    return [sec, al, szm]

# Map ELF64 section index (1, 2, 3, 4) back to its logical section name for mismatch diagnostics.
# local
def xa_obj_elf_shndx_name(shndx):
    if al_num_eq(shndx, 1):
        return "text"
    elif al_num_eq(shndx, 2):
        return "data"
    elif al_num_eq(shndx, 3):
        return "bss"
    elif al_num_eq(shndx, 4):
        return "rodata"
    else:
        return str(shndx)

# Single-pass local symbol indexer: validates bounds, stores `name -> (shndx . off)` in `m`, and collects code-entry func offsets.
# local
def xa_obj_elf_index_locals_fast(defs, text_sz, data_sz, bss_sz, ro_sz, m, foffs):
    if (defs is None):
        return cons(m, foffs)
    else:
        d = head(defs)
        nm = head(d)
        r1 = tail(d)
        sec = head(r1)
        r2 = tail(r1)
        off = head(r2)
        r3 = tail(r2)
        sz = head(r3)
        kind = head(tail(r3))
        shndx = xa_obj_elf_sec_shndx(sec)
        lim = (text_sz if al_num_eq(shndx, 1) else (data_sz if al_num_eq(shndx, 2) else (bss_sz if al_num_eq(shndx, 3) else ro_sz)))
        if (xa_obj_sym_name_valid_p(nm) is None):
            raise RuntimeError("xa-obj-elf-emit: local symbol name must be non-empty and contain no NUL bytes")
        elif (al_num_eq(shndx, 4) and (ro_sz <= 0)):
            raise RuntimeError(("xa-obj-elf-emit: rodata symbol without .rodata payload: " + nm))
        elif ((off < 0) or (off > lim) or (sz < 0) or ((off + sz) > lim)):
            raise RuntimeError(("xa-obj-elf-emit: local symbol out of section bounds: " + nm))
        else:
            foffs1 = (
                cons(off, foffs)
                if (al_num_eq(shndx, 1) and
                    al_num_eq(xa_obj_elf_sym_type(kind), 2) and
                    (not ((al_len(nm) >= 1) and al_num_eq(al_at(nm, 0), 46))))
                else foffs
            )
            return xa_obj_elf_index_locals_fast(tail(defs), text_sz, data_sz, bss_sz, ro_sz, map_put(m, nm, cons(shndx, off)), foffs1)

# Single-pass global symbol validator: checks duplicates/bounds and collects code-entry func offsets into `foffs`.
# local
def xa_obj_elf_check_globals_fast(defs, text_sz, data_sz, bss_sz, ro_sz, seen, foffs):
    if (defs is None):
        return cons(seen, foffs)
    else:
        d = head(defs)
        nm = head(d)
        r1 = tail(d)
        sec = head(r1)
        r2 = tail(r1)
        off = head(r2)
        r3 = tail(r2)
        sz = head(r3)
        kind = head(tail(r3))
        shndx = xa_obj_elf_sec_shndx(sec)
        lim = (text_sz if al_num_eq(shndx, 1) else (data_sz if al_num_eq(shndx, 2) else (bss_sz if al_num_eq(shndx, 3) else ro_sz)))
        if (xa_obj_sym_name_valid_p(nm) is None):
            raise RuntimeError("xa-obj-elf-emit: global symbol name must be non-empty and contain no NUL bytes")
        elif (nm in seen):
            raise RuntimeError(("xa-obj-elf-emit: duplicate global symbol: " + nm))
        elif (al_num_eq(shndx, 4) and (ro_sz <= 0)):
            raise RuntimeError(("xa-obj-elf-emit: rodata global symbol without .rodata payload: " + nm))
        elif ((off < 0) or (off > lim) or (sz < 0) or ((off + sz) > lim)):
            raise RuntimeError(("xa-obj-elf-emit: global symbol out of section bounds: " + nm))
        else:
            foffs1 = (
                cons(off, foffs)
                if (al_num_eq(shndx, 1) and
                    al_num_eq(xa_obj_elf_sym_type(kind), 2) and
                    (not ((al_len(nm) >= 1) and al_num_eq(al_at(nm, 0), 46))))
                else foffs
            )
            return xa_obj_elf_check_globals_fast(tail(defs), text_sz, data_sz, bss_sz, ro_sz, map_put(seen, nm, True), foffs1)

# Fused single-pass defined-symbol emitter: optionally filters locals, sizes zero-size entry funcs (honoring explicit-sz-m),
# interns names into `.strtab`, and packs 24-byte `Elf64_Sym` chunks without intermediate list or state-tuple allocations.
# local
def xa_obj_elf_emit_syms_fast(defs, bind, gseen, nxt, explicit_sz_m, filter_p, om, str_off, sblk, sn, sdone, yblk, yn, ydone, cnt, nul):
    if (defs is None):
        return [cnt, om, str_off, sblk, sn, sdone, yblk, yn, ydone]
    else:
        d = head(defs)
        nm = head(d)
        if (al_truthy(filter_p) and ((nm in gseen) or al_truthy(xa_obj_elf_private_lbl_p(nm)))):
            return xa_obj_elf_emit_syms_fast(tail(defs), bind, gseen, nxt, explicit_sz_m, filter_p, om, str_off, sblk, sn, sdone, yblk, yn, ydone, cnt, nul)
        else:
            r1 = tail(d)
            shndx = xa_obj_elf_sec_shndx(head(r1))
            r2 = tail(r1)
            off = head(r2)
            r3 = tail(r2)
            sz0 = head(r3)
            r4 = tail(r3)
            stt = xa_obj_elf_sym_type(head(r4))
            dnm = (head(tail(r4)) if (al_num_eq(bind, 0) and pairp(tail(r4))) else nm)
            ex = (explicit_sz_m.get(nm) if ((not (explicit_sz_m is None)) and (nm in explicit_sz_m)) else None)
            nx = (
                nxt.get(off)
                if ((ex is None) and
                    al_equal(sz0, 0) and
                    al_num_eq(stt, 2) and
                    al_num_eq(shndx, 1) and
                    stringp(nm) and
                    (not ((al_len(nm) >= 1) and al_num_eq(al_at(nm, 0), 46))))
                else None
            )
            sz = (ex if numberp(ex) else ((nx - off) if (numberp(nx) and (nx > off)) else sz0))
            hit = om.get(dnm)
            st_name = (str_off if (hit is None) else hit)
            om1 = (map_put(om, dnm, str_off) if (hit is None) else om)
            str_off1 = (al_wrap((str_off + al_wrap((al_len(dnm) + 1)))) if (hit is None) else str_off)
            sflush = (al_bool((hit is None)) and al_bool((sn >= 1024)))
            sdone1 = (xa_obj_elf_close_blk(sblk, sdone) if al_truthy(sflush) else sdone)
            sblk0 = (None if al_truthy(sflush) else sblk)
            sblk1 = (cons(nul, cons(dnm, sblk0)) if (hit is None) else sblk)
            sn1 = (al_wrap(((0 if al_truthy(sflush) else sn) + 2)) if (hit is None) else sn)
            yflush = al_bool((yn >= 512))
            ydone1 = (xa_obj_elf_close_blk(yblk, ydone) if al_truthy(yflush) else ydone)
            yblk0 = (None if al_truthy(yflush) else yblk)
            w1 = ((al_wrap((bind << 4)) | stt) | al_wrap((shndx << 16)))
            yblk1 = cons(bytes_u64(sz), cons(bytes_u64(off), cons(bytes_u32(w1), cons(bytes_u32(st_name), yblk0))))
            return xa_obj_elf_emit_syms_fast(tail(defs), bind, gseen, nxt, explicit_sz_m, filter_p, om1, str_off1, sblk1, sn1, sdone1, yblk1, al_wrap(((0 if al_truthy(yflush) else yn) + 1)), ydone1, al_wrap((cnt + 1)), nul)

# Fused single-pass external undefined symbol emitter: indexes `ext-idx-m`, interns names, and packs `Elf64_Sym` chunks.
# local
def xa_obj_elf_emit_exts_fast(exts, idx, ext_idx_m, om, str_off, sblk, sn, sdone, yblk, yn, ydone, nul):
    if (exts is None):
        return [
            ext_idx_m,
            xa_obj_elf_join_done(xa_obj_elf_close_blk(yblk, ydone)),
            xa_obj_elf_join_done(xa_obj_elf_close_blk(sblk, sdone)),
            str_off
        ]
    else:
        nm = head(exts)
        hit = om.get(nm)
        st_name = (str_off if (hit is None) else hit)
        om1 = (map_put(om, nm, str_off) if (hit is None) else om)
        str_off1 = (al_wrap((str_off + al_wrap((al_len(nm) + 1)))) if (hit is None) else str_off)
        sflush = (al_bool((hit is None)) and al_bool((sn >= 1024)))
        sdone1 = (xa_obj_elf_close_blk(sblk, sdone) if al_truthy(sflush) else sdone)
        sblk0 = (None if al_truthy(sflush) else sblk)
        sblk1 = (cons(nul, cons(nm, sblk0)) if (hit is None) else sblk)
        sn1 = (al_wrap(((0 if al_truthy(sflush) else sn) + 2)) if (hit is None) else sn)
        yflush = al_bool((yn >= 512))
        ydone1 = (xa_obj_elf_close_blk(yblk, ydone) if al_truthy(yflush) else ydone)
        yblk0 = (None if al_truthy(yflush) else yblk)
        z8 = bytes_u64(0)
        yblk1 = cons(z8, cons(z8, cons(bytes_u32(16), cons(bytes_u32(st_name), yblk0))))
        return xa_obj_elf_emit_exts_fast(tail(exts), al_wrap((idx + 1)), map_put(ext_idx_m, nm, idx), om1, str_off1, sblk1, sn1, sdone1, yblk1, al_wrap(((0 if al_truthy(yflush) else yn) + 1)), ydone1, nul)

# Resolve an internal relocation against the compact `name -> (shndx . off)` map with exact section validation.
# local
def xa_obj_elf_resolve_local_fast(skind, sname, local_m):
    lr = local_m.get(sname)
    if (lr is None):
        raise RuntimeError(("xa-obj-elf-emit: unresolved internal reloc symbol: " + sname))
    else:
        want = xa_obj_elf_sec_shndx(skind)
        if (not al_num_eq(head(lr), want)):
            raise RuntimeError(("xa-obj-elf-emit: section mismatch for symbol " + (sname + (": expected " + (str(skind) + (", got " + xa_obj_elf_shndx_name(head(lr))))))))
        else:
            return lr

# Fused zero-tuple x86-64 `.rela.text` emitter writing directly to bounded 512-entry blocks.
# local
def xa_obj_elf_emit_x64_trelocs_fast(trelocs, text_sz, local_m, ext_idx_m, blk, nblk, done):
    if (trelocs is None):
        return xa_obj_elf_join_done(xa_obj_elf_close_blk(blk, done))
    else:
        r = head(trelocs)
        off = head(r)
        r1 = tail(r)
        kind = head(r1)
        r2 = tail(r1)
        skind = head(r2)
        r3 = tail(r2)
        sname = head(r3)
        r4 = tail(r3)
        addend = head(r4)
        nextoff = head(tail(r4))
        delta = (al_wrap((nextoff - off)) if (nextoff > off) else 4)
        if ((off < 0) or ((off + 4) > text_sz)):
            raise RuntimeError(("xa-obj-elf-emit: x86-64 text reloc offset out of bounds: " + str(off)))
        else:
            rtype = (4 if (al_eq(kind, sym("x64-plt32")) or al_equal(kind, "x64-plt32")) else (2 if (al_eq(kind, sym("x64-pc32")) or al_equal(kind, "x64-pc32")) else raise_err(("xa-obj-elf-emit: unsupported x86-64 text reloc kind: " + str(kind)))))
            is_ext = (al_eq(skind, sym("ext")) or al_equal(skind, "ext"))
            lr = (None if al_truthy(is_ext) else xa_obj_elf_resolve_local_fast(skind, sname, local_m))
            sidx = (xa_obj_elf_resolve_ext(sname, ext_idx_m) if al_truthy(is_ext) else head(lr))
            ra = ((addend - delta) if al_truthy(is_ext) else ((tail(lr) + addend) - delta))
            _chk = xa_obj_elf_chk_pic_addend(ra, sname)
            flush = al_bool((nblk >= 512))
            done1 = (xa_obj_elf_close_blk(blk, done) if al_truthy(flush) else done)
            blk0 = (None if al_truthy(flush) else blk)
            blk1 = cons(bytes_u64(ra), cons(bytes_u32(sidx), cons(bytes_u32(rtype), cons(bytes_u64(off), blk0))))
            return xa_obj_elf_emit_x64_trelocs_fast(tail(trelocs), text_sz, local_m, ext_idx_m, blk1, al_wrap(((0 if al_truthy(flush) else nblk) + 1)), done1)

# Map an AArch64 relocation kind to `(rtype . allow-ext-p)`, failing closed on unsupported kinds.
# local
def xa_obj_elf_a64_kind_info(kind):
    if (al_eq(kind, sym("a64-call26")) or al_equal(kind, "a64-call26")):
        return cons(283, True)
    elif (al_eq(kind, sym("a64-jump26")) or al_equal(kind, "a64-jump26")):
        return cons(282, True)
    elif (al_eq(kind, sym("a64-adrp")) or al_equal(kind, "a64-adrp")):
        return cons(275, None)
    elif (al_eq(kind, sym("a64-add-lo12")) or al_equal(kind, "a64-add-lo12")):
        return cons(277, None)
    elif (al_eq(kind, sym("a64-ldst64-lo12")) or al_equal(kind, "a64-ldst64-lo12")):
        return cons(286, None)
    elif (al_eq(kind, sym("a64-ldst32-lo12")) or al_equal(kind, "a64-ldst32-lo12")):
        return cons(285, None)
    elif (al_eq(kind, sym("a64-ldst16-lo12")) or al_equal(kind, "a64-ldst16-lo12")):
        return cons(284, None)
    elif (al_eq(kind, sym("a64-ldst8-lo12")) or al_equal(kind, "a64-ldst8-lo12")):
        return cons(278, None)
    else:
        raise RuntimeError(("xa-obj-elf-emit: unsupported AArch64 text reloc kind: " + str(kind)))

# Fused zero-tuple AArch64 `.rela.text` emitter writing directly to bounded 512-entry blocks.
# local
def xa_obj_elf_emit_a64_trelocs_fast(trelocs, text_sz, local_m, ext_idx_m, blk, nblk, done):
    if (trelocs is None):
        return xa_obj_elf_join_done(xa_obj_elf_close_blk(blk, done))
    else:
        r = head(trelocs)
        off = head(r)
        r1 = tail(r)
        kind = head(r1)
        r2 = tail(r1)
        skind = head(r2)
        r3 = tail(r2)
        sname = head(r3)
        addend = head(tail(r3))
        if ((off < 0) or ((off + 4) > text_sz) or (not al_num_eq((off & 3), 0))):
            raise RuntimeError(("xa-obj-elf-emit: AArch64 text reloc offset invalid/unaligned: " + str(off)))
        else:
            ki = xa_obj_elf_a64_kind_info(kind)
            rtype = head(ki)
            is_ext = ((al_eq(skind, sym("ext")) or al_equal(skind, "ext")) if al_truthy(tail(ki)) else None)
            lr = (None if al_truthy(is_ext) else xa_obj_elf_resolve_local_fast(skind, sname, local_m))
            sidx = (xa_obj_elf_resolve_ext(sname, ext_idx_m) if al_truthy(is_ext) else head(lr))
            ra = (addend if al_truthy(is_ext) else (tail(lr) + addend))
            _align = (raise_err(("xa-obj-elf-emit: misaligned 8B target for a64-ldst64-lo12: " + sname)) if (al_num_eq(rtype, 286) and (not al_num_eq((ra & 7), 0))) else (raise_err(("xa-obj-elf-emit: misaligned 4B target for a64-ldst32-lo12: " + sname)) if (al_num_eq(rtype, 285) and (not al_num_eq((ra & 3), 0))) else (raise_err(("xa-obj-elf-emit: misaligned 2B target for a64-ldst16-lo12: " + sname)) if (al_num_eq(rtype, 284) and (not al_num_eq((ra & 1), 0))) else None)))
            _chk = xa_obj_elf_chk_pic_addend(ra, sname)
            flush = al_bool((nblk >= 512))
            done1 = (xa_obj_elf_close_blk(blk, done) if al_truthy(flush) else done)
            blk0 = (None if al_truthy(flush) else blk)
            blk1 = cons(bytes_u64(ra), cons(bytes_u32(sidx), cons(bytes_u32(rtype), cons(bytes_u64(off), blk0))))
            return xa_obj_elf_emit_a64_trelocs_fast(tail(trelocs), text_sz, local_m, ext_idx_m, blk1, al_wrap(((0 if al_truthy(flush) else nblk) + 1)), done1)

# Fused zero-tuple `.rela.data` emitter writing directly to bounded 512-entry blocks.
# local
def xa_obj_elf_emit_drelocs_fast(drelocs, rtype_s, data_sz, local_m, ext_idx_m, blk, nblk, done):
    if (drelocs is None):
        return xa_obj_elf_join_done(xa_obj_elf_close_blk(blk, done))
    else:
        r = head(drelocs)
        off = head(r)
        r1 = tail(r)
        skind = head(r1)
        r2 = tail(r1)
        sname = head(r2)
        addend = head(tail(r2))
        if ((off < 0) or ((off + 8) > data_sz)):
            raise RuntimeError(("xa-obj-elf-emit: data reloc offset out of bounds: " + str(off)))
        else:
            is_ext = (al_eq(skind, sym("ext")) or al_equal(skind, "ext"))
            lr = (None if al_truthy(is_ext) else xa_obj_elf_resolve_local_fast(skind, sname, local_m))
            sidx = (xa_obj_elf_resolve_ext(sname, ext_idx_m) if al_truthy(is_ext) else head(lr))
            ra = (addend if al_truthy(is_ext) else (tail(lr) + addend))
            flush = al_bool((nblk >= 512))
            done1 = (xa_obj_elf_close_blk(blk, done) if al_truthy(flush) else done)
            blk0 = (None if al_truthy(flush) else blk)
            blk1 = cons(xa_obj_elf_u64_str(ra), cons(bytes_u32(sidx), cons(rtype_s, cons(bytes_u64(off), blk0))))
            return xa_obj_elf_emit_drelocs_fast(tail(drelocs), rtype_s, data_sz, local_m, ext_idx_m, blk1, al_wrap(((0 if al_truthy(flush) else nblk) + 1)), done1)

# Emit a standard ELF64 relocatable object (ET_REL) as one flat byte string from an ObjBundle (x86-64 or AArch64).
# Sections, relocations, symbols, and strings stream into bounded string blocks to avoid per-byte cons OOM on large objects.
def xa_obj_elf_emit(bundle0):
    rsp = xa_obj_split_rodata_bundle(xa_obj_prune_bss_bundle(bundle0))
    ro_str = head(rsp)
    ro_sz = al_len(ro_str)
    has_ro = al_bool((ro_sz > 0))
    ro_d = (1 if al_truthy(has_ro) else 0)
    bundle = tail(rsp)
    tmeta = xa_obj_elf_tail_meta(bundle)
    text_sec_name = nth(0, tmeta)
    text_align = nth(1, tmeta)
    explicit_sz_m = nth(2, tmeta)
    arch = xa_obj_b_arch(bundle)
    text_p = xa_obj_b_text(bundle)
    data_p = xa_obj_b_data(bundle)
    bss_sz = xa_obj_b_bss(bundle)
    trelocs = xa_obj_b_trelocs(bundle)
    drelocs = xa_obj_b_drelocs(bundle)
    local_defs = xa_obj_b_locals(bundle)
    global_defs = xa_obj_b_globals(bundle)
    raw_exts = xa_obj_b_exts(bundle)
    is_x64 = al_equal(arch, "x86-64")
    is_a64 = al_equal(arch, "aarch64")
    e_machine = (62 if al_truthy(is_x64) else (183 if al_truthy(is_a64) else raise_err(("xa-obj-elf-emit: unsupported arch " + str(arch)))))
    text_str = xa_obj_elf_payload_str(text_p)
    data_str = xa_obj_elf_payload_str(data_p)
    text_sz = al_len(text_str)
    data_sz = al_len(data_str)
    _ = (
        raise_err("xa-obj-elf-emit: section size exceeds small-PIC 2 GiB limit")
        if ((bss_sz < 0) or
            (text_sz > 2147483647) or
            (data_sz > 2147483647) or
            (ro_sz > 2147483647) or
            (bss_sz > 2147483647))
        else True
    )
    ext_syms = xa_obj_elf_sort_unique_strs(raw_exts, None)
    gpair = xa_obj_elf_check_globals_fast(global_defs, text_sz, data_sz, bss_sz, ro_sz, {}, None)
    gseen = head(gpair)
    lpair = xa_obj_elf_index_locals_fast(local_defs, text_sz, data_sz, bss_sz, ro_sz, {}, tail(gpair))
    local_m = head(lpair)
    __2 = xa_obj_elf_check_exts(ext_syms, gseen)
    nxt = xa_obj_elf_next_map(xa_obj_elf_sort_ints(tail(lpair)), text_sz, {})
    nul = bytes_byte(0)
    z8 = bytes_u64(0)
    z4 = bytes_u32(0)
    sym0_base = [
        z8,
        z8,
        bytes_u32(196611),
        z4,
        z8,
        z8,
        bytes_u32(131075),
        z4,
        z8,
        z8,
        bytes_u32(65539),
        z4,
        z8,
        z8,
        z4,
        z4
    ]
    sym0_blk = (
        cons(z8, cons(z8, cons(bytes_u32(262147), cons(z4, sym0_base))))
        if al_truthy(has_ro)
        else sym0_base
    )
    head_n = al_wrap((4 + ro_d))
    loc_r = xa_obj_elf_emit_syms_fast(local_defs, 0, gseen, nxt, explicit_sz_m, True, {}, 1, [nul], 1, None, sym0_blk, head_n, None, 0, nul)
    first_global = al_wrap((head_n + head(loc_r)))
    glob_r = xa_obj_elf_emit_syms_fast(global_defs, 1, gseen, nxt, explicit_sz_m, None, nth(1, loc_r), nth(2, loc_r), nth(3, loc_r), nth(4, loc_r), nth(5, loc_r), nth(6, loc_r), nth(7, loc_r), nth(8, loc_r), 0, nul)
    ext_start = al_wrap((first_global + head(glob_r)))
    ext_r = xa_obj_elf_emit_exts_fast(ext_syms, ext_start, {}, nth(1, glob_r), nth(2, glob_r), nth(3, glob_r), nth(4, glob_r), nth(5, glob_r), nth(6, glob_r), nth(7, glob_r), nth(8, glob_r), nul)
    ext_idx_m = head(ext_r)
    sym_str = head(tail(ext_r))
    str_str = head(tail(tail(ext_r)))
    str_sz = head(tail(tail(tail(ext_r))))
    sym_sz = al_len(sym_str)
    rt_str = (
        xa_obj_elf_emit_x64_trelocs_fast(trelocs, text_sz, local_m, ext_idx_m, None, 0, None)
        if al_truthy(is_x64)
        else xa_obj_elf_emit_a64_trelocs_fast(trelocs, text_sz, local_m, ext_idx_m, None, 0, None)
    )
    rd_str = xa_obj_elf_emit_drelocs_fast(drelocs, bytes_u32((1 if al_truthy(is_x64) else 257)), data_sz, local_m, ext_idx_m, None, 0, None)
    rt_sz = al_len(rt_str)
    rd_sz = al_len(rd_str)
    leaf_note = (lambda m: (None if (m is None) else xa_obj_leaf_elf_note(m)))(xa_obj_b_leaf_meta(bundle))
    shs = xa_obj_elf_build_shstr(text_sec_name, has_ro, al_bool((not (leaf_note is None))))
    shstr_str = nth(0, shs)
    shstr_sz = al_len(shstr_str)
    _uchk = (
        raise_err("xa-obj-elf-emit: symbol/string table exceeds 32-bit ELF limit")
        if ((first_global > 4294967295) or (ext_start > 4294967295) or (str_sz > 4294967295))
        else True
    )
    _achk = (
        True
        if (numberp(text_align) and
            (text_align > 0) and
            al_num_eq((text_align & al_wrap((text_align - 1))), 0))
        else raise_err(("xa-obj-elf-emit: text section alignment must be a positive power of two: " + str(text_align)))
    )
    text_off = xa_obj_elf_align(64, text_align)
    pad_ehdr = al_wrap((text_off - 64))
    data_off = xa_obj_elf_align(al_wrap((text_off + text_sz)), 16)
    pad_text = al_wrap((data_off - al_wrap((text_off + text_sz))))
    after_data = al_wrap((data_off + data_sz))
    ro_off = (xa_obj_elf_align(after_data, 16) if al_truthy(has_ro) else after_data)
    pad_ro = al_wrap((ro_off - after_data))
    after_ro = al_wrap((ro_off + ro_sz))
    bss_off = xa_obj_elf_align(after_ro, 16)
    rt_off = xa_obj_elf_align(after_ro, 8)
    pad_rt = al_wrap((rt_off - after_ro))
    rd_off = al_wrap((rt_off + rt_sz))
    sym_off = al_wrap((rd_off + rd_sz))
    str_off = al_wrap((sym_off + sym_sz))
    shstr_off = al_wrap((str_off + str_sz))
    gnustack_off = al_wrap((shstr_off + shstr_sz))
    leaf_off = xa_obj_elf_align(gnustack_off, 4)
    leaf_end = (gnustack_off if (leaf_note is None) else al_wrap((leaf_off + al_len(leaf_note))))
    shdr_off = xa_obj_elf_align(leaf_end, 8)
    pad_shdr = al_wrap((shdr_off - leaf_end))
    sh_sym = al_wrap((6 + ro_d))
    sh_str = al_wrap((7 + ro_d))
    sh_shstr = al_wrap((8 + ro_d))
    shnum = al_wrap((al_wrap((10 + ro_d)) + (0 if (leaf_note is None) else 1)))
    ehdr_str = xa_obj_elf_blist_str_loop(reverse(xa_obj_elf_push_ehdr(e_machine, shdr_off, shnum, sh_shstr, None)), None, 0, None)
    sh0 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    xa_obj_elf_push_shdr(nth(3, shs), 8, 3, 0, bss_off, bss_sz, 0, 0, 16, 0, __th_4)
                            )(xa_obj_elf_push_shdr(nth(2, shs), 1, 3, 0, data_off, data_sz, 0, 0, 16, 0, __th_3))
                    )(xa_obj_elf_push_shdr(nth(1, shs), 1, 6, 0, text_off, text_sz, 0, 0, text_align, 0, __th_2))
            )(xa_obj_elf_push_shdr(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, __th_1))
    )(None)
    sh1 = (
        xa_obj_elf_push_shdr(nth(11, shs), 1, 2, 0, ro_off, ro_sz, 0, 0, 16, 0, sh0)
        if al_truthy(has_ro)
        else sh0
    )
    shdr_rev = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (
                                        lambda __th_5:
                                            (
                                                lambda __th_6:
                                                    (
                                                        lambda __th_7:
                                                            xa_be_leaf_elf_note_shdr(leaf_note, nth(10, shs), leaf_off, __th_7)
                                                    )(xa_obj_elf_push_shdr(nth(9, shs), 1, 0, 0, gnustack_off, 0, 0, 0, 1, 0, __th_6))
                                            )(xa_obj_elf_push_shdr(nth(8, shs), 3, 0, 0, shstr_off, shstr_sz, 0, 0, 1, 0, __th_5))
                                    )(xa_obj_elf_push_shdr(nth(7, shs), 3, 0, 0, str_off, str_sz, 0, 0, 1, 0, __th_4))
                            )(xa_obj_elf_push_shdr(nth(6, shs), 2, 0, 0, sym_off, sym_sz, sh_str, first_global, 8, 24, __th_3))
                    )(xa_obj_elf_push_shdr(nth(5, shs), 4, 64, 0, rd_off, rd_sz, sh_sym, 2, 8, 24, __th_2))
            )(xa_obj_elf_push_shdr(nth(4, shs), 4, 64, 0, rt_off, rt_sz, sh_sym, 1, 8, 24, __th_1))
    )(sh1)
    shdr_str = xa_obj_elf_blist_str_loop(reverse(shdr_rev), None, 0, None)
    return bytes_concat(
        [
            ehdr_str,
            xa_obj_elf_zeros_str(pad_ehdr),
            text_str,
            xa_obj_elf_zeros_str(pad_text),
            data_str,
            xa_obj_elf_zeros_str(pad_ro),
            ro_str,
            xa_obj_elf_zeros_str(pad_rt),
            rt_str,
            rd_str,
            sym_str,
            str_str,
            shstr_str,
            ("" if (leaf_note is None) else xa_obj_elf_zeros_str(al_wrap((leaf_off - gnustack_off)))),
            ("" if (leaf_note is None) else leaf_note),
            xa_obj_elf_zeros_str(pad_shdr),
            shdr_str
        ]
    )

# Convert a list of byte integers (0..255) into a list of 1-byte strings for bytes-concat.
def xa_obj_bytes_to_strs(xs, acc):
    if (xs is None):
        return reverse(acc)
    else:
        return xa_obj_bytes_to_strs(tail(xs), cons(bytes_byte(head(xs)), acc))

# Write a raw object binary string (or byte list, streamed in bounded 4 KiB blocks) directly to disk at path.
# !caps: !fs-rw
def xa_obj_write_file(path, byte_list):
    bin = (byte_list if stringp(byte_list) else xa_obj_elf_blist_str_loop(byte_list, None, 0, None))
    return write_file(path, bin)

# Report whether GPR `r` is a SysV callee-saved register allowed in a framed prologue save list (excluding rbp/rsp).
# local
def xa_ffi_cstr_csave_reg_p(r):
    return (xa_be_x64_leaf_in_p(r, [3, 12, 13, 14, 15]) if numberp(r) else None)

# Report whether GPR `r` is volatile or saved by the function's own prologue.
# local
def xa_ffi_cstr_reg_ok_p(r, allowed):
    return (
        al_or(xa_be_x64_leaf_reg_ok_p(r), lambda: xa_be_x64_leaf_in_p(r, allowed))
        if numberp(r)
        else None
    )

# Parse optional counted/NHR frame prologue right after entry label & stripped stack guard.
# Returns `(list framed-p saved-pairs pro-ir rest)` or `'fail`.
# local
def xa_ffi_cstr_parse_pro_push(xs, slot_off, saved, pro):
    if (pairp(xs) and
        pairp(head(xs)) and
        al_equal(head(head(xs)), 18) and
        al_truthy(xa_ffi_cstr_csave_reg_p(nth(1, head(xs))))):
        return xa_ffi_cstr_parse_pro_push(tail(xs), al_wrap((slot_off - 8)), cons(cons(nth(1, head(xs)), slot_off), saved), cons(head(xs), pro))
    elif (pairp(xs) and pairp(head(xs)) and al_equal(head(head(xs)), 20) and numberp(nth(1, head(xs)))):
        return xa_ffi_cstr_parse_pro_push(tail(xs), al_wrap((slot_off - 8)), saved, cons(head(xs), pro))
    else:
        return [xs, saved, pro]

# Parse optional `sub rsp, imm` and raw callee-saved saves `mov [rbp + neg], reg` at end of prologue.
# local
def xa_ffi_cstr_parse_pro_raw(xs, saved, pro):
    if (pairp(xs) and
        pairp(head(xs)) and
        al_equal(head(head(xs)), 3) and
        al_equal(nth(1, head(xs)), 5) and
        numberp(nth(2, head(xs))) and
        (nth(2, head(xs)) < 0) and
        al_truthy(xa_ffi_cstr_csave_reg_p(nth(3, head(xs))))):
        return xa_ffi_cstr_parse_pro_raw(tail(xs), cons(cons(nth(3, head(xs)), nth(2, head(xs))), saved), cons(head(xs), pro))
    elif (pairp(xs) and
        pairp(head(xs)) and
        al_equal(head(head(xs)), 142) and
        al_equal(nth(1, head(xs)), 5) and
        numberp(nth(2, head(xs))) and
        (nth(2, head(xs)) < 0)):
        return xa_ffi_cstr_parse_pro_raw(tail(xs), saved, cons(head(xs), pro))
    else:
        return [xs, saved, pro]

# Parse optional standard Alien frame prologue from `xs`; returns `(list framed-p saved-pairs pro-ir rest)` or `'fail`.
# local
def xa_ffi_cstr_parse_prologue(xs):
    if (not (pairp(xs) and al_equal(head(xs), [18, 5]))):
        return [None, None, None, xs]
    elif (not (pairp(tail(xs)) and
        al_equal(nth(1, xs), [1, 5, 4]) and
        pairp(tail(tail(xs))) and
        pairp(nth(2, xs)) and
        al_equal(head(nth(2, xs)), 20))):
        return sym("fail")
    else:
        p0 = [nth(2, xs), nth(1, xs), nth(0, xs)]
        p1 = xa_ffi_cstr_parse_pro_push(tail(tail(tail(xs))), -16, None, p0)
        r1 = nth(0, p1)
        has_sub = (
            pairp(r1) and
            (
                pairp(head(r1)) and
                (
                    al_equal(head(head(r1)), 12) and
                    (
                        al_equal(nth(1, head(r1)), 4) and
                        (
                            numberp(nth(2, head(r1))) and
                            (al_bool((nth(2, head(r1)) > 0)) and al_bool((nth(2, head(r1)) <= 2048)))
                        )
                    )
                )
            )
        )
        r2 = (tail(r1) if al_truthy(has_sub) else r1)
        pro2 = (cons(head(r1), nth(2, p1)) if al_truthy(has_sub) else nth(2, p1))
        p2 = xa_ffi_cstr_parse_pro_raw(r2, nth(1, p1), pro2)
        return [True, reverse(nth(1, p2)), reverse(nth(2, p2)), nth(0, p2)]

# Extract just the register numbers from `saved-pairs` `((reg . off) ...)`.
def xa_ffi_cstr_saved_regs(pairs, acc):
    if (pairs is None):
        return acc
    else:
        return xa_ffi_cstr_saved_regs(tail(pairs), cons(head(head(pairs)), acc))

# Check whether a non-entry MIR block unconditionally executes a cold bailout `call`/`jmp` before any other exit.
# local
def xa_ffi_cstr_mir_bail_blk_p(xs):
    if (xs is None):
        return None
    elif al_truthy(xa_be_x64_leaf_stack_chk_p(xs)):
        return xa_ffi_cstr_mir_bail_blk_p(tail(tail(tail(xs))))
    elif (not pairp(head(xs))):
        return None
    else:
        op = head(head(xs))
        if (al_equal(op, 9) or al_equal(op, 7)):
            return xa_ffi_cstr_rt_bail_p(nth(1, head(xs)))
        elif (al_equal(op, 5) or al_equal(op, 6) or al_equal(op, 8) or al_equal(op, 21)):
            return None
        else:
            return xa_ffi_cstr_mir_bail_blk_p(tail(xs))

# Map MIR call/tail-jump target `tgt` to either a whitelisted `rt_lib_cstr_*` helper or a cloned user label in `cl-map`.
# local
def xa_ffi_cstr_map_callee(tgt, cl_map):
    rt = xa_ffi_cstr_rt_map(tgt)
    if (not (rt is None)):
        return rt
    else:
        return cl_map.get(tgt)

# Report whether flags in `live` are dead starting at `xs` (supporting frame/string loads and calls).
# local
def xa_ffi_cstr_flags_dead_p(xs, live, tails, seen):
    if (live is None):
        return True
    elif ((xs is None) or (not pairp(head(xs)))):
        return None
    elif (al_equal(head(head(xs)), 21) or al_equal(head(head(xs)), 9)):
        return True
    elif al_equal(head(head(xs)), 0):
        if (nth(1, head(xs)) in seen):
            return None
        else:
            return xa_ffi_cstr_flags_dead_p(tail(xs), live, tails, map_put(seen, nth(1, head(xs)), True))
    elif al_truthy(xa_be_x64_leaf_in_p(head(head(xs)), [7, 8])):
        tg = nth(1, head(xs))
        if (tg in seen):
            return None
        elif (tg in tails):
            return xa_ffi_cstr_flags_dead_p(tails.get(tg), live, tails, map_put(seen, tg, True))
        else:
            return True
    elif al_truthy(xa_be_x64_leaf_flags_use_p(head(xs))):
        return None
    elif al_truthy(xa_be_x64_leaf_in_p(head(head(xs)), [2, 3, 15, 18, 19, 20, 38, 40, 142])):
        return xa_ffi_cstr_flags_dead_p(tail(xs), live, tails, seen)
    elif al_truthy(xa_be_x64_leaf_in_p(
        head(head(xs)),
        [
            1,
            4,
            10,
            11,
            12,
            13,
            14,
            16,
            22,
            23,
            24,
            25,
            26,
            27,
            28,
            31,
            32,
            33,
            34,
            35,
            36,
            37,
            51,
            191,
            267,
            56,
            57,
            58,
            61,
            62,
            67,
            69,
            77,
            78,
            79,
            80,
            83,
            86,
            87,
            88,
            89,
            90,
            91,
            92,
            94,
            152,
            168,
            184,
            185,
            189,
            195,
            137,
            183,
            138,
            207,
            139,
            141,
            145,
            148,
            163
        ]
    )):
        return xa_ffi_cstr_flags_dead_p(tail(xs), xa_be_x64_leaf_minus(live, xa_be_x64_leaf_flags_def(head(xs)), None), tails, seen)
    else:
        return None

# Report whether MIR instruction `ins` may read GPR `r` (supporting memory loads/stores, calls, and frame ops).
# local
def xa_ffi_cstr_reads_reg_p(ins, r):
    op = head(ins)
    if al_truthy(xa_be_x64_leaf_in_p(
        op,
        [
            0,
            4,
            5,
            6,
            7,
            8,
            15,
            16,
            19,
            20,
            21,
            51,
            80,
            83,
            86,
            87,
            88,
            89,
            90,
            91,
            94,
            152,
            168,
            184,
            185,
            191,
            267,
            195
        ]
    )):
        return None
    elif al_equal(op, 9):
        return xa_be_x64_leaf_reg_ok_p(r)
    elif (al_equal(op, 2) or al_equal(op, 38)):
        return al_equal(nth(2, ins), r)
    elif al_equal(op, 3):
        return (al_equal(nth(1, ins), r) or al_equal(nth(3, ins), r))
    elif (al_equal(op, 142) or al_equal(op, 18)):
        return al_equal(nth(1, ins), r)
    elif al_equal(op, 40):
        return (al_equal(nth(2, ins), r) or al_equal(nth(3, ins), r))
    else:
        return xa_be_x64_leaf_reads_reg_p(ins, r)

# Report whether MIR instruction `ins` may write GPR `r`.
# local
def xa_ffi_cstr_writes_reg_p(ins, r):
    op = head(ins)
    if al_truthy(xa_be_x64_leaf_in_p(
        op,
        [
            0,
            3,
            5,
            6,
            7,
            8,
            10,
            13,
            18,
            20,
            21,
            22,
            28,
            51,
            79,
            83,
            86,
            87,
            88,
            89,
            90,
            91,
            92,
            94,
            142,
            152,
            168,
            184,
            185,
            191,
            267,
            195
        ]
    )):
        return None
    elif al_equal(op, 9):
        return xa_be_x64_leaf_reg_ok_p(r)
    elif al_truthy(xa_be_x64_leaf_in_p(op, [76, 140, 145])):
        return al_equal(nth(2, ins), r)
    elif al_truthy(xa_be_x64_leaf_in_p(
        op,
        [
            1,
            2,
            4,
            11,
            12,
            14,
            15,
            16,
            19,
            23,
            24,
            25,
            26,
            27,
            29,
            30,
            31,
            32,
            33,
            34,
            35,
            36,
            37,
            38,
            40,
            56,
            57,
            58,
            61,
            62,
            67,
            69,
            77,
            78,
            80,
            137,
            138,
            139,
            141,
            148,
            163,
            183,
            189,
            207
        ]
    )):
        return al_equal(nth(1, ins), r)
    else:
        return True

# Report whether MIR instruction `ins` unconditionally overwrites GPR `r` without reading `r`.
# local
def xa_ffi_cstr_defs_reg_p(ins, r):
    op = head(ins)
    if al_equal(op, 9):
        return (
            (
                al_bool((not al_equal(r, 7))) and
                (
                    al_bool((not al_equal(r, 6))) and
                    (
                        al_bool((not al_equal(r, 2))) and
                        (
                            al_bool((not al_equal(r, 1))) and
                            (al_bool((not al_equal(r, 8))) and al_bool((not al_equal(r, 9))))
                        )
                    )
                )
            )
            if al_truthy(xa_be_x64_leaf_reg_ok_p(r))
            else None
        )
    elif (al_equal(op, 15) or al_equal(op, 70)):
        return al_equal(nth(1, ins), r)
    elif (al_equal(op, 2) or al_equal(op, 38)):
        return (al_equal(nth(1, ins), r) and al_bool((not al_equal(nth(2, ins), r))))
    elif al_equal(op, 40):
        return (
            al_equal(nth(1, ins), r) and
            (al_bool((not al_equal(nth(2, ins), r))) and al_bool((not al_equal(nth(3, ins), r))))
        )
    else:
        return xa_be_x64_leaf_pure_def_p(ins, r)

# Worklist check proving GPR `r` is dead on every path in `wl` (fails closed at end-of-stream).
# local
def xa_ffi_cstr_reg_dead_wl(wl, r, tails, seen):
    if (wl is None):
        return True
    else:
        xs = head(wl)
        rest = tail(wl)
        if ((xs is None) or (not pairp(head(xs)))):
            return None
        elif ((al_equal(r, 0) or al_equal(r, 10) or al_equal(r, 11)) and
            al_truthy(xa_ffi_cstr_mir_bail_blk_p(xs))):
            return xa_ffi_cstr_reg_dead_wl(rest, r, tails, seen)
        elif al_equal(head(head(xs)), 21):
            if al_equal(r, 0):
                return None
            else:
                return xa_ffi_cstr_reg_dead_wl(rest, r, tails, seen)
        elif al_equal(head(head(xs)), 9):
            if (al_equal(r, 10) or al_equal(r, 11) or al_equal(r, 0)):
                return xa_ffi_cstr_reg_dead_wl(rest, r, tails, seen)
            else:
                return None
        elif al_equal(head(head(xs)), 0):
            l = nth(1, head(xs))
            if (l in seen):
                return xa_ffi_cstr_reg_dead_wl(rest, r, tails, seen)
            else:
                return xa_ffi_cstr_reg_dead_wl(cons(tail(xs), rest), r, tails, map_put(seen, l, True))
        elif al_truthy(xa_be_x64_leaf_in_p(head(head(xs)), [7, 8])):
            tg = nth(1, head(xs))
            if (tg in seen):
                return xa_ffi_cstr_reg_dead_wl(rest, r, tails, seen)
            elif (tg in tails):
                return xa_ffi_cstr_reg_dead_wl(cons(tails.get(tg), rest), r, tails, map_put(seen, tg, True))
            elif (al_equal(r, 0) or al_equal(r, 10) or al_equal(r, 11)):
                return xa_ffi_cstr_reg_dead_wl(rest, r, tails, seen)
            else:
                return None
        elif al_truthy(xa_be_x64_leaf_in_p(head(head(xs)), [5, 6])):
            tg = nth(2, head(xs))
            wl1 = cons(tail(xs), rest)
            if (tg in seen):
                return xa_ffi_cstr_reg_dead_wl(wl1, r, tails, seen)
            elif (tg in tails):
                return xa_ffi_cstr_reg_dead_wl(cons(tails.get(tg), wl1), r, tails, map_put(seen, tg, True))
            else:
                return None
        elif al_truthy(xa_ffi_cstr_reads_reg_p(head(xs), r)):
            return None
        elif al_truthy(xa_ffi_cstr_defs_reg_p(head(xs), r)):
            return xa_ffi_cstr_reg_dead_wl(rest, r, tails, seen)
        else:
            return xa_ffi_cstr_reg_dead_wl(cons(tail(xs), rest), r, tails, seen)

# Prune redundant tag-2 checks (`lea tmp, [reg - 2]; test tmp, 7; jne trap`) at entry for proven `c-str` arg regs.
# local
def xa_ffi_cstr_strip_tag2(xs, cregs, tails, acc):
    if ((cregs is None) or (xs is None) or (not pairp(head(xs)))):
        return xa_rev_prepend(acc, xs)
    elif (pairp(tail(xs)) and
        pairp(tail(tail(xs))) and
        pairp(nth(1, xs)) and
        pairp(nth(2, xs)) and
        al_equal(head(head(xs)), 14) and
        al_truthy(xa_be_x64_leaf_in_p(nth(2, head(xs)), cregs)) and
        al_equal(nth(3, head(xs)), -2) and
        al_equal(head(nth(1, xs)), 13) and
        al_equal(nth(1, nth(1, xs)), nth(1, head(xs))) and
        al_equal(nth(2, nth(1, xs)), 7) and
        al_truthy(xa_be_x64_leaf_in_p(head(nth(2, xs)), [5, 6])) and
        al_equal(nth(1, nth(2, xs)), "ne")):
        tmp = nth(1, head(xs))
        rest = tail(tail(tail(xs)))
        if ((not al_truthy(xa_be_x64_leaf_in_p(tmp, cregs))) and
            al_truthy(xa_ffi_cstr_flags_dead_p(rest, xa_be_x64_leaf_all_flags(), tails, {})) and
            al_truthy(xa_ffi_cstr_reg_dead_wl([rest], tmp, tails, {}))):
            return xa_ffi_cstr_strip_tag2(rest, cregs, tails, acc)
        else:
            return xa_rev_prepend(acc, xs)
    elif al_equal(head(head(xs)), 1):
        dst = nth(1, head(xs))
        src = nth(2, head(xs))
        cr1 = xa_be_x64_leaf_drop_reg(dst, cregs, None)
        cr2 = (cons(dst, cr1) if al_truthy(xa_be_x64_leaf_in_p(src, cregs)) else cr1)
        return xa_ffi_cstr_strip_tag2(tail(xs), cr2, tails, cons(head(xs), acc))
    else:
        return xa_rev_prepend(acc, xs)

# Check whether a single reachable non-bailout block permits dropping an empty `rbp` frame (no rbp spills, tail calls only).
# local
def xa_ffi_cstr_ef_insts_ok_p(xs, cl_map):
    if (xs is None):
        return True
    else:
        ins = head(xs)
        rest = tail(xs)
        op = (head(ins) if pairp(ins) else None)
        if (al_equal(op, 9) and
            (not (xa_ffi_cstr_map_callee(nth(1, ins), cl_map) is None)) and
            pairp(rest) and
            al_equal(head(rest), [1, 4, 5]) and
            pairp(tail(rest)) and
            al_equal(nth(1, rest), [19, 5]) and
            pairp(tail(tail(rest))) and
            al_equal(nth(2, rest), [21])):
            return True
        elif al_equal(op, 9):
            return None
        elif (al_equal(ins, [1, 4, 5]) and pairp(rest) and al_equal(head(rest), [19, 5])):
            return True
        elif ((al_equal(op, 2) and al_equal(nth(2, ins), 5)) or
            ((al_equal(op, 3) or al_equal(op, 142)) and al_equal(nth(1, ins), 5))):
            return None
        else:
            return xa_ffi_cstr_ef_insts_ok_p(rest, cl_map)

# Check whether all reachable non-bailout blocks of a zero-callee-save framed function allow empty-frame elimination.
# local
def xa_ffi_cstr_empty_frame_ok_p(blks, seen, bail_bm, cl_map):
    if (blks is None):
        return True
    elif ((seen.get(head(head(blks))) is None) or al_truthy(bail_bm.get(head(head(blks))))):
        return xa_ffi_cstr_empty_frame_ok_p(tail(blks), seen, bail_bm, cl_map)
    elif al_truthy(xa_ffi_cstr_ef_insts_ok_p(tail(head(blks)), cl_map)):
        return xa_ffi_cstr_empty_frame_ok_p(tail(blks), seen, bail_bm, cl_map)
    else:
        return None

# Split entry instructions into `(pre . post)` where `pre` ends at the last straight-line `(2 dst r 6)` before any branch/38/40/write-r.
# local
def xa_ffi_cstr_hoist_split(xs, r, cur, last_pre, last_post):
    if (xs is None):
        return cons(last_pre, last_post)
    else:
        ins = head(xs)
        op = (head(ins) if pairp(ins) else None)
        if ((not numberp(op)) or
            al_truthy(xa_be_x64_leaf_in_p(op, [5, 6, 7, 8, 9, 21, 38, 40])) or
            al_truthy(xa_ffi_cstr_writes_reg_p(ins, r))):
            return cons(last_pre, last_post)
        elif (al_equal(op, 2) and al_equal(nth(2, ins), r) and al_equal(nth(3, ins), 6)):
            cur1 = cons(ins, cur)
            return xa_ffi_cstr_hoist_split(tail(xs), r, cur1, reverse(cur1), tail(xs))
        else:
            return xa_ffi_cstr_hoist_split(tail(xs), r, cons(ins, cur), last_pre, last_post)

# Check whether instructions `xs` use `r` strictly as `base` of `38`/`40` (`disp >= 14`, never written, no calls/ext-tails).
# Returns `(cons ok-p saw-byte-ld-p)`.
# local
def xa_ffi_cstr_hoist_tail_ok(xs, r, lm, saw):
    if (xs is None):
        return cons(True, saw)
    else:
        ins = head(xs)
        op = (head(ins) if pairp(ins) else None)
        if al_equal(op, 9):
            return cons(None, None)
        elif ((al_equal(op, 7) or al_equal(op, 8)) and (not (nth(1, ins) in lm))):
            return cons(None, None)
        elif al_truthy(xa_ffi_cstr_writes_reg_p(ins, r)):
            return cons(None, None)
        elif (al_equal(op, 38) and al_equal(nth(2, ins), r)):
            if (numberp(nth(3, ins)) and (nth(3, ins) >= 14)):
                return xa_ffi_cstr_hoist_tail_ok(tail(xs), r, lm, True)
            else:
                return cons(None, None)
        elif (al_equal(op, 40) and al_equal(nth(2, ins), r)):
            disp = (nth(4, ins) if pairp(tail(tail(tail(tail(ins))))) else 0)
            if ((not al_equal(nth(3, ins), r)) and numberp(disp) and (disp >= 14)):
                return xa_ffi_cstr_hoist_tail_ok(tail(xs), r, lm, True)
            else:
                return cons(None, None)
        elif al_truthy(xa_ffi_cstr_reads_reg_p(ins, r)):
            return cons(None, None)
        else:
            return xa_ffi_cstr_hoist_tail_ok(tail(xs), r, lm, saw)

# Verify `r` satisfies loop-invariant `c_ptr` hoisting across `post` and every other reachable non-bailout block.
# local
def xa_ffi_cstr_hoist_blks_ok(blks, seen, bail_bm, entry, r, lm, saw):
    if (blks is None):
        return saw
    elif al_truthy((
        lambda lbl:
            (True if al_equal(lbl, entry) else (True if (seen.get(lbl) is None) else bail_bm.get(lbl)))
    )(head(head(blks)))):
        return xa_ffi_cstr_hoist_blks_ok(tail(blks), seen, bail_bm, entry, r, lm, saw)
    else:
        hr = xa_ffi_cstr_hoist_tail_ok(tail(head(blks)), r, lm, saw)
        if (not al_truthy(head(hr))):
            return None
        else:
            return xa_ffi_cstr_hoist_blks_ok(tail(blks), seen, bail_bm, entry, r, lm, tail(hr))

# Find the first arg GPR in `regs` eligible for `mov r, [r + 14]` entry hoisting; returns `(r pre post)` or nil.
# local
def xa_ffi_cstr_find_hoist(regs, entry_xs, blks, seen, bail_bm, entry, lm):
    if (regs is None):
        return None
    else:
        r = head(regs)
        sp = xa_ffi_cstr_hoist_split(entry_xs, r, None, None, entry_xs)
        pr = xa_ffi_cstr_hoist_tail_ok(tail(sp), r, lm, None)
        if (al_truthy(head(pr)) and
            al_truthy(xa_ffi_cstr_hoist_blks_ok(blks, seen, bail_bm, entry, r, lm, tail(pr)))):
            return [r, head(sp), tail(sp)]
        else:
            return xa_ffi_cstr_find_hoist(tail(regs), entry_xs, blks, seen, bail_bm, entry, lm)

# Check one register-only scalar ALU/compare/shift/cmov/setcc instruction against `allowed` GPRs.
# local
def xa_ffi_cstr_alu_ok_p(ins, allowed):
    op = (head(ins) if pairp(ins) else None)
    if (not numberp(op)):
        return None
    elif (al_num_eq(op, 51) or al_num_eq(op, 191) or al_num_eq(op, 267)):
        return True
    elif al_truthy(xa_be_x64_leaf_in_p(
        op,
        [1, 14, 22, 23, 24, 25, 26, 27, 28, 29, 30, 37, 56, 69, 77, 78, 189, 139, 163]
    )):
        return (
            xa_ffi_cstr_reg_ok_p(nth(2, ins), allowed)
            if al_truthy(xa_ffi_cstr_reg_ok_p(nth(1, ins), allowed))
            else None
        )
    elif al_truthy(xa_be_x64_leaf_in_p(
        op,
        [4, 10, 11, 12, 13, 31, 32, 33, 34, 35, 36, 57, 58, 61, 62, 67, 137, 183, 138, 207, 141]
    )):
        return xa_ffi_cstr_reg_ok_p(nth(1, ins), allowed)
    elif al_num_eq(op, 148):
        return (
            (
                xa_ffi_cstr_reg_ok_p(nth(3, ins), allowed)
                if al_truthy(xa_ffi_cstr_reg_ok_p(nth(2, ins), allowed))
                else None
            )
            if al_truthy(xa_ffi_cstr_reg_ok_p(nth(1, ins), allowed))
            else None
        )
    elif al_num_eq(op, 76):
        return (
            xa_ffi_cstr_reg_ok_p(nth(3, ins), allowed)
            if al_truthy(xa_ffi_cstr_reg_ok_p(nth(2, ins), allowed))
            else None
        )
    elif al_num_eq(op, 140):
        return xa_ffi_cstr_reg_ok_p(nth(2, ins), allowed)
    elif al_num_eq(op, 145):
        return (
            (
                xa_ffi_cstr_reg_ok_p(nth(3, ins), allowed)
                if al_truthy(xa_ffi_cstr_reg_ok_p(nth(2, ins), allowed))
                else None
            )
            if al_truthy(xa_be_x64_leaf_in_p(nth(1, ins), [8, 16, 32]))
            else None
        )
    elif al_num_eq(op, 16):
        return (
            al_equal(nth(2, ins), "rt_val_t")
            if al_truthy(xa_ffi_cstr_reg_ok_p(nth(1, ins), allowed))
            else None
        )
    elif al_num_eq(op, 15):
        return (
            (
                al_or(
                    (string_eq_at(nth(2, ins), 0, "xstr_") if (al_len(nth(2, ins)) >= 5) else None),
                    lambda: (string_eq_at(nth(2, ins), 0, "xbx_db_") if (al_len(nth(2, ins)) >= 7) else None)
                )
                if stringp(nth(2, ins))
                else None
            )
            if al_truthy(xa_ffi_cstr_reg_ok_p(nth(1, ins), allowed))
            else None
        )
    else:
        return None

# Scan one non-bailout MIR block for reachable successor labels; external tail-jumps and cold bail tails are allowed.
# local
def xa_ffi_cstr_mir_succs(xs, lm, cl_map, acc):
    if (xs is None):
        return cons(acc, True)
    elif al_truthy(xa_ffi_cstr_mir_bail_blk_p(xs)):
        return cons(acc, None)
    else:
        ins = head(xs)
        op = (head(ins) if pairp(ins) else None)
        if al_equal(op, 21):
            return cons(acc, None)
        elif (al_equal(op, 7) or al_equal(op, 8)):
            tg = nth(1, ins)
            if (tg in lm):
                return cons(cons(tg, acc), None)
            elif (not (xa_ffi_cstr_map_callee(tg, cl_map) is None)):
                return cons(acc, None)
            else:
                return sym("fail")
        elif (al_equal(op, 5) or al_equal(op, 6)):
            if (nth(2, ins) in lm):
                return xa_ffi_cstr_mir_succs(tail(xs), lm, cl_map, cons(nth(2, ins), acc))
            else:
                return sym("fail")
        else:
            return xa_ffi_cstr_mir_succs(tail(xs), lm, cl_map, acc)

# Reachability walk over MIR blocks, treating bailout blocks as terminal leaves.
# local
def xa_ffi_cstr_mir_reach(wl, bm, nxt, lm, cl_map, bail_bm, seen):
    if (wl is None):
        return seen
    elif al_truthy(seen.get(head(wl))):
        return xa_ffi_cstr_mir_reach(tail(wl), bm, nxt, lm, cl_map, bail_bm, seen)
    elif al_truthy(bail_bm.get(head(wl))):
        return xa_ffi_cstr_mir_reach(tail(wl), bm, nxt, lm, cl_map, bail_bm, map_put(seen, head(wl), True))
    else:
        sr = xa_ffi_cstr_mir_succs(bm.get(head(wl)), lm, cl_map, None)
        if al_eq(sr, sym("fail")):
            return sym("fail")
        elif (al_truthy(tail(sr)) and (not (head(wl) in nxt))):
            return sym("fail")
        else:
            return xa_ffi_cstr_mir_reach(xa_rev_prepend(head(sr), (cons(nxt.get(head(wl)), tail(wl)) if al_truthy(tail(sr)) else tail(wl))), bm, nxt, lm, cl_map, bail_bm, map_put(seen, head(wl), True))

# Check whether a non-entry MIR block unconditionally jumps to a label already marked in `bm` (after optional cold stack-chk/frame setup).
# local
def xa_ffi_cstr_mir_jmp_bail_p(xs, bm):
    if (xs is None):
        return None
    elif al_truthy(xa_be_x64_leaf_stack_chk_p(xs)):
        return xa_ffi_cstr_mir_jmp_bail_p(tail(tail(tail(xs))), bm)
    elif (not pairp(head(xs))):
        return None
    else:
        op = head(head(xs))
        if (al_equal(op, 7) or al_equal(op, 8)):
            return al_bool((not (bm.get(nth(1, head(xs))) is None)))
        elif (al_equal(op, 5) or al_equal(op, 6) or al_equal(op, 9) or al_equal(op, 21)):
            return None
        else:
            return xa_ffi_cstr_mir_jmp_bail_p(tail(xs), bm)

# Mark every non-entry MIR block that unconditionally executes or jumps to a cold bailout block (2-pass).
# local
def xa_ffi_cstr_mark_bail_blks_pass2(blks, entry, bm):
    if (blks is None):
        return bm
    else:
        b = head(blks)
        lbl = head(b)
        return xa_ffi_cstr_mark_bail_blks_pass2(tail(blks), entry, (
            map_put(bm, lbl, True)
            if ((not al_equal(lbl, entry)) and
                (not al_truthy(bm.get(lbl))) and
                al_truthy(xa_ffi_cstr_mir_jmp_bail_p(tail(b), bm)))
            else bm
        ))

# Mark every non-entry MIR block that unconditionally calls/jumps to a bailout routine.
# local
def xa_ffi_cstr_mark_bail_blks(blks, entry, bm):
    return xa_ffi_cstr_mark_bail_blks_pass2(blks, entry, xa_ffi_cstr_mark_bail_blks_p1(blks, entry, bm))

# local
def xa_ffi_cstr_mark_bail_blks_p1(blks, entry, bm):
    if (blks is None):
        return bm
    else:
        b = head(blks)
        lbl = head(b)
        return xa_ffi_cstr_mark_bail_blks_p1(tail(blks), entry, (
            map_put(bm, lbl, True)
            if ((not al_equal(lbl, entry)) and al_truthy(xa_ffi_cstr_mir_bail_blk_p(tail(b))))
            else bm
        ))

# Emit rewritten byte load (`movzx-rm8` when `idx` is nil, `movzx-rx8` when `idx` is a GPR) onto reversed `acc`.
# local
def xa_ffi_cstr_emit_byte_ld(dst, base, idx, disp, only_bor, hreg, pfx, cnt, rest, tails, acc):
    nd = al_wrap((disp - 14))
    if (numberp(hreg) and al_equal(base, hreg)):
        ld = ([38, dst, base, nd] if (idx is None) else ([40, dst, base, idx] if al_num_eq(nd, 0) else [40, dst, base, idx, nd]))
        return cons(cnt, cons(ld, acc))
    else:
        ld = ([38, dst, 11, nd] if (idx is None) else ([40, dst, 11, idx] if al_num_eq(nd, 0) else [40, dst, 11, idx, nd]))
        r11_ok = (True if al_equal(dst, 11) else xa_ffi_cstr_reg_dead_wl([rest], 11, tails, {}))
        if (not al_truthy(r11_ok)):
            return sym("fail")
        elif al_eq(only_bor, True):
            return cons(al_wrap((cnt + 1)), cons(ld, cons([2, 11, base, 14], acc)))
        elif (not al_truthy(xa_ffi_cstr_flags_dead_p(rest, xa_be_x64_leaf_all_flags(), tails, {}))):
            return sym("fail")
        else:
            l_dn = (pfx + ("bd_" + str(cnt)))
            return cons(
                al_wrap((cnt + 1)),
                xa_rev_prepend(
                    [
                        [2, 11, base, -2],
                        [28, 11, 11],
                        [2, 11, base, 14],
                        [5, "s", l_dn],
                        [14, 11, base, 14],
                        [0, l_dn],
                        ld
                    ],
                    acc
                )
            )

# Emit one reachable non-bailout MIR block's verified/rewritten instructions onto reversed `acc`.
# `cfg` is `(lm cl-map allowed framed-p drop-frame only-bor hreg l-bail pfx tails nxt)`. Returns `(acc cnt ub)` or `'fail`.
# local
def xa_ffi_cstr_emit_insts(xs, fall, cfg, cnt, ub, dead, acc):
    if (xs is None):
        return [acc, cnt, ub]
    else:
        lm = nth(0, cfg)
        cl_map = nth(1, cfg)
        allowed = nth(2, cfg)
        framed_p = nth(3, cfg)
        drop_fr = nth(4, cfg)
        only_bor = nth(5, cfg)
        hreg = nth(6, cfg)
        l_bail = nth(7, cfg)
        pfx = nth(8, cfg)
        tails = nth(9, cfg)
        ins = head(xs)
        rest = tail(xs)
        op = (head(ins) if pairp(ins) else None)
        if al_truthy(dead):
            return xa_ffi_cstr_emit_insts(rest, fall, cfg, cnt, ub, True, (
                cons(ins, acc)
                if (al_equal(ins, [51]) or al_equal(ins, [191]) or al_equal(ins, [267]))
                else acc
            ))
        elif al_truthy(xa_ffi_cstr_mir_bail_blk_p(xs)):
            return [cons([7, l_bail], acc), cnt, True]
        elif (al_truthy(drop_fr) and
            al_equal(op, 9) and
            pairp(rest) and
            al_equal(head(rest), [1, 4, 5]) and
            pairp(tail(rest)) and
            al_equal(nth(1, rest), [19, 5]) and
            pairp(tail(tail(rest))) and
            al_equal(nth(2, rest), [21])):
            mp = xa_ffi_cstr_map_callee(nth(1, ins), cl_map)
            if (mp is None):
                return sym("fail")
            else:
                return xa_ffi_cstr_emit_insts(tail(tail(tail(rest))), fall, cfg, cnt, ub, True, cons([7, mp], acc))
        elif (al_truthy(framed_p) and
            al_equal(ins, [1, 4, 5]) and
            pairp(rest) and
            al_equal(head(rest), [19, 5]) and
            pairp(tail(rest))):
            ex = nth(1, rest)
            eop = (head(ex) if pairp(ex) else None)
            acc1 = (acc if al_truthy(drop_fr) else cons([19, 5], cons([1, 4, 5], acc)))
            if al_equal(eop, 21):
                return xa_ffi_cstr_emit_insts(tail(tail(rest)), fall, cfg, cnt, ub, True, cons(ex, acc1))
            elif al_equal(eop, 7):
                mp = xa_ffi_cstr_map_callee(nth(1, ex), cl_map)
                if (mp is None):
                    return sym("fail")
                else:
                    return xa_ffi_cstr_emit_insts(tail(tail(rest)), fall, cfg, cnt, ub, True, cons([7, mp], acc1))
            else:
                return sym("fail")
        elif ((not al_truthy(framed_p)) and al_equal(op, 21)):
            return xa_ffi_cstr_emit_insts(rest, fall, cfg, cnt, ub, True, cons(ins, acc))
        elif (al_equal(op, 7) or al_equal(op, 8)):
            tg = nth(1, ins)
            if (tg in lm):
                return xa_ffi_cstr_emit_insts(rest, fall, cfg, cnt, ub, True, cons([7, lm.get(tg)], acc))
            elif ((not al_truthy(framed_p)) and (not (xa_ffi_cstr_map_callee(tg, cl_map) is None))):
                return xa_ffi_cstr_emit_insts(rest, fall, cfg, cnt, ub, True, cons([7, xa_ffi_cstr_map_callee(tg, cl_map)], acc))
            else:
                return sym("fail")
        elif (al_equal(op, 5) or al_equal(op, 6)):
            if (stringp(nth(1, ins)) and (nth(2, ins) in lm)):
                return xa_ffi_cstr_emit_insts(rest, fall, cfg, cnt, ub, None, cons([5, nth(1, ins), lm.get(nth(2, ins))], acc))
            else:
                return sym("fail")
        elif (al_truthy(framed_p) and (not al_truthy(drop_fr)) and al_equal(op, 9)):
            mp = xa_ffi_cstr_map_callee(nth(1, ins), cl_map)
            if (mp is None):
                return sym("fail")
            else:
                return xa_ffi_cstr_emit_insts(rest, fall, cfg, cnt, True, None, cons([5, "e", l_bail], cons([10, 0, 15], cons([9, mp], acc))))
        elif al_equal(op, 2):
            d = nth(1, ins)
            b = nth(2, ins)
            disp = nth(3, ins)
            if (al_truthy(xa_ffi_cstr_reg_ok_p(d, allowed)) and
                numberp(disp) and
                ((al_truthy(framed_p) and (not al_truthy(drop_fr)) and al_equal(b, 5) and (disp < 0)) or
                    (al_truthy(xa_ffi_cstr_reg_ok_p(b, allowed)) and
                        (al_equal(disp, 6) or (al_equal(d, b) and al_equal(b, hreg) and al_equal(disp, 14)))))):
                return xa_ffi_cstr_emit_insts(rest, fall, cfg, cnt, ub, None, cons(ins, acc))
            else:
                return sym("fail")
        elif al_equal(op, 3):
            if (al_truthy(framed_p) and
                (not al_truthy(drop_fr)) and
                al_equal(nth(1, ins), 5) and
                numberp(nth(2, ins)) and
                (nth(2, ins) < 0) and
                al_truthy(xa_ffi_cstr_reg_ok_p(nth(3, ins), allowed))):
                return xa_ffi_cstr_emit_insts(rest, fall, cfg, cnt, ub, None, cons(ins, acc))
            else:
                return sym("fail")
        elif al_equal(op, 142):
            if (al_truthy(framed_p) and
                (not al_truthy(drop_fr)) and
                al_equal(nth(1, ins), 5) and
                numberp(nth(2, ins)) and
                (nth(2, ins) < 0) and
                numberp(nth(3, ins))):
                return xa_ffi_cstr_emit_insts(rest, fall, cfg, cnt, ub, None, cons(ins, acc))
            else:
                return sym("fail")
        elif (al_equal(op, 70) and
            al_equal(nth(2, ins), 320) and
            al_truthy(xa_ffi_cstr_reg_ok_p(nth(1, ins), allowed))):
            return xa_ffi_cstr_emit_insts(rest, fall, cfg, cnt, ub, None, cons([4, nth(1, ins), 3], acc))
        elif al_equal(op, 38):
            d = nth(1, ins)
            b = nth(2, ins)
            disp = nth(3, ins)
            if (al_eq(only_bor, sym("raw")) and
                al_truthy(xa_ffi_cstr_reg_ok_p(d, allowed)) and
                al_truthy(xa_ffi_cstr_reg_ok_p(b, allowed)) and
                numberp(disp) and
                (al_equal(disp, 0) or (disp >= 14))):
                return xa_ffi_cstr_emit_insts(rest, fall, cfg, cnt, ub, None, cons(ins, acc))
            elif ((not al_eq(only_bor, sym("raw"))) and
                al_truthy(xa_ffi_cstr_reg_ok_p(d, allowed)) and
                al_truthy(xa_ffi_cstr_reg_ok_p(b, allowed)) and
                (not al_equal(b, 11)) and
                numberp(disp) and
                (disp >= 14)):
                br = xa_ffi_cstr_emit_byte_ld(d, b, None, disp, only_bor, hreg, pfx, cnt, xa_append_fast(rest, fall), tails, acc)
                if al_eq(br, sym("fail")):
                    return sym("fail")
                else:
                    return xa_ffi_cstr_emit_insts(rest, fall, cfg, head(br), ub, None, tail(br))
            else:
                return sym("fail")
        elif al_equal(op, 40):
            d = nth(1, ins)
            b = nth(2, ins)
            ix = nth(3, ins)
            disp = (nth(4, ins) if pairp(tail(tail(tail(tail(ins))))) else 0)
            if (al_eq(only_bor, sym("raw")) and
                al_truthy(xa_ffi_cstr_reg_ok_p(d, allowed)) and
                al_truthy(xa_ffi_cstr_reg_ok_p(b, allowed)) and
                al_truthy(xa_ffi_cstr_reg_ok_p(ix, allowed)) and
                numberp(disp) and
                (al_equal(disp, 0) or (disp >= 14))):
                return xa_ffi_cstr_emit_insts(rest, fall, cfg, cnt, ub, None, cons(ins, acc))
            elif ((not al_eq(only_bor, sym("raw"))) and
                al_truthy(xa_ffi_cstr_reg_ok_p(d, allowed)) and
                al_truthy(xa_ffi_cstr_reg_ok_p(b, allowed)) and
                al_truthy(xa_ffi_cstr_reg_ok_p(ix, allowed)) and
                (not al_equal(b, 11)) and
                (not al_equal(ix, 11)) and
                numberp(disp) and
                (disp >= 14)):
                br = xa_ffi_cstr_emit_byte_ld(d, b, ix, disp, only_bor, hreg, pfx, cnt, xa_append_fast(rest, fall), tails, acc)
                if al_eq(br, sym("fail")):
                    return sym("fail")
                else:
                    return xa_ffi_cstr_emit_insts(rest, fall, cfg, head(br), ub, None, tail(br))
            else:
                return sym("fail")
        elif al_truthy(xa_ffi_cstr_alu_ok_p(ins, allowed)):
            return xa_ffi_cstr_emit_insts(rest, fall, cfg, cnt, ub, None, cons(ins, acc))
        else:
            return sym("fail")

# Emit all reachable blocks of one cloned MIR function onto reversed `acc`, replacing bailout blocks with `jmp l-bail`.
# local
def xa_ffi_cstr_emit_blks(blks, seen, bail_bm, cfg, pro_ir, entry, cnt, ub, acc):
    if (blks is None):
        return [acc, ub]
    elif (seen.get(head(head(blks))) is None):
        return xa_ffi_cstr_emit_blks(tail(blks), seen, bail_bm, cfg, pro_ir, entry, cnt, ub, acc)
    else:
        b = head(blks)
        lbl = head(b)
        lm = nth(0, cfg)
        l_bail = nth(7, cfg)
        tails = nth(9, cfg)
        nxt = nth(10, cfg)
        fall = (cons([0, nxt.get(lbl)], tails.get(nxt.get(lbl))) if (lbl in nxt) else None)
        acc0 = cons([0, lm.get(lbl)], acc)
        acc1 = (xa_rev_prepend(pro_ir, acc0) if al_equal(lbl, entry) else acc0)
        if al_truthy(bail_bm.get(lbl)):
            return xa_ffi_cstr_emit_blks(tail(blks), seen, bail_bm, cfg, pro_ir, entry, cnt, True, cons([7, l_bail], acc1))
        else:
            r = xa_ffi_cstr_emit_insts(tail(b), fall, cfg, cnt, ub, None, acc1)
            if al_eq(r, sym("fail")):
                return sym("fail")
            else:
                return xa_ffi_cstr_emit_blks(tail(blks), seen, bail_bm, cfg, pro_ir, entry, nth(1, r), nth(2, r), nth(0, r))

# Append callee-saved restores `(mov r, [rbp + off])` onto reversed `acc`.
# local
def xa_ffi_cstr_restore_csaves(pairs, acc):
    if (pairs is None):
        return acc
    else:
        return xa_ffi_cstr_restore_csaves(tail(pairs), cons([2, head(head(pairs)), 5, tail(head(pairs))], acc))

# Verify and clone one x86-64 MIR function for the zero-copy `c-str` leaf closure; returns IR list or nil.
def xa_ffi_cstr_clone_one(hlbl, u_ir, cl_map, only_bor, cregs, l_cl, pfx):
    ir = xa_norm_insts(u_ir)
    body0 = (
        xa_be_x64_leaf_strip_gs224(xa_be_x64_leaf_strip_dbg(tail(ir), None), None)
        if (pairp(ir) and al_equal(head(ir), [0, hlbl]))
        else sym("fail")
    )
    lm = (
        sym("fail")
        if al_eq(body0, sym("fail"))
        else xa_be_x64_leaf_label_map(body0, hlbl, pfx, {}, {})
    )
    sd = (xa_be_x64_leaf_stack_chk_p(body0) if (not al_eq(lm, sym("fail"))) else None)
    body1 = (sym("fail") if al_eq(lm, sym("fail")) else (tail(tail(tail(body0))) if al_truthy(sd) else body0))
    tails0 = (None if al_eq(body1, sym("fail")) else xa_be_x64_leaf_label_tails(body1, {}))
    sg_ok = (
        True
        if (not al_truthy(sd))
        else (
            xa_ffi_cstr_reg_dead_wl([body1], 11, tails0, {})
            if al_truthy(xa_ffi_cstr_flags_dead_p(body1, xa_be_x64_leaf_all_flags(), tails0, {}))
            else None
        )
    )
    pro = (
        sym("fail")
        if (al_eq(body1, sym("fail")) or
            (not al_truthy(sg_ok)) or
            al_truthy(xa_be_x64_leaf_refs_p(body1, hlbl)))
        else xa_ffi_cstr_parse_prologue(body1)
    )
    if al_eq(pro, sym("fail")):
        return None
    else:
        framed_p = nth(0, pro)
        saved = nth(1, pro)
        pro_ir0 = nth(2, pro)
        rest0 = nth(3, pro)
        tails1 = xa_be_x64_leaf_label_tails(rest0, {})
        rest = (rest0 if (cregs is None) else xa_ffi_cstr_strip_tag2(rest0, cregs, tails1, None))
        allowed = xa_ffi_cstr_saved_regs(saved, None)
        blks0 = xa_be_x64_leaf_split(rest, hlbl, None, None)
        bm0 = xa_be_x64_leaf_blk_map(blks0, {})
        nxt0 = xa_be_x64_leaf_next_map(blks0, {})
        bail_bm = xa_ffi_cstr_mark_bail_blks(blks0, hlbl, {})
        seen = xa_ffi_cstr_mir_reach([hlbl], bm0, nxt0, lm, cl_map, bail_bm, {})
        drop_fr = (
            (
                (
                    xa_ffi_cstr_empty_frame_ok_p(blks0, seen, bail_bm, cl_map)
                    if (not al_eq(seen, sym("fail")))
                    else None
                )
                if (saved is None)
                else None
            )
            if al_truthy(framed_p)
            else None
        )
        pro_ir = (None if al_truthy(drop_fr) else pro_ir0)
        hoist = (
            xa_ffi_cstr_find_hoist([7, 6, 2, 1, 8, 9], tail(head(blks0)), blks0, seen, bail_bm, hlbl, lm)
            if (al_eq(only_bor, True) and (not al_eq(seen, sym("fail"))))
            else None
        )
        hreg = (None if (hoist is None) else nth(0, hoist))
        blks = (
            blks0
            if (hoist is None)
            else cons(
                cons(hlbl, xa_append_fast(nth(1, hoist), cons([2, hreg, hreg, 14], nth(2, hoist)))),
                tail(blks0)
            )
        )
        l_bail = (pfx + "bail")
        tails = xa_be_x64_leaf_label_tails(rest, {})
        cfg = [
            map_put(lm, hlbl, l_cl),
            cl_map,
            allowed,
            framed_p,
            drop_fr,
            only_bor,
            hreg,
            l_bail,
            pfx,
            tails,
            nxt0
        ]
        er = (
            sym("fail")
            if al_eq(seen, sym("fail"))
            else xa_ffi_cstr_emit_blks(blks, seen, bail_bm, cfg, pro_ir, hlbl, 0, None, None)
        )
        if al_eq(er, sym("fail")):
            return None
        else:
            racc0 = nth(0, er)
            ub = nth(1, er)
            racc = (
                racc0
                if (not al_truthy(ub))
                else (
                    lambda b0:
                        (
                            cons([21], cons([19, 5], cons([1, 4, 5], xa_ffi_cstr_restore_csaves(saved, b0))))
                            if (al_truthy(framed_p) and (not al_truthy(drop_fr)))
                            else cons([21], b0)
                        )
                )(cons([4, 0, 15], cons([0, l_bail], racc0)))
            )
            if al_truthy(xa_be_x64_leaf_ends_p(racc)):
                return reverse(racc)
            else:
                return None

