# [Alien pure view (python) | 48 fns, 0 structs | 2 effectful]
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
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None
def al_equal(a, b):  # equal: structural (bool != int, int != float, type-exact dict keys); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if a == b else None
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
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Return byte length of a raw section payload (list of byte ints or binary string).
def xa_obj_coff_payload_len(payload):
    if stringp(payload):
        return al_len(payload)
    else:
        return xa_list_len(payload)

# Record a little-endian 32-bit inline relocation patch into byte patch-map m at offset off.
def xa_obj_coff_patch_u32(m, off, val):
    u = ((val + 4294967296) if (val < 0) else val)
    m0 = map_put(m, off, (u & 255))
    m1 = map_put(m0, al_wrap((off + 1)), ((u >> 8) & 255))
    m2 = map_put(m1, al_wrap((off + 2)), ((u >> 16) & 255))
    return map_put(m2, al_wrap((off + 3)), ((u >> 24) & 255))

# Record a little-endian 64-bit inline relocation patch into byte patch-map m at offset off.
def xa_obj_coff_patch_u64(m, off, val):
    u = ((val + 18446744073709551616) if (val < 0) else val)
    lo = (u % 4294967296)
    hi = (al_div((u - lo), 4294967296) % 4294967296)
    m1 = xa_obj_coff_patch_u32(m, off, lo)
    return xa_obj_coff_patch_u32(m1, al_wrap((off + 4)), hi)

# Stream list-of-ints payload onto reversed byte accumulator, applying inline patches from patch-m.
def xa_obj_coff_push_list_patched(xs, i, patch_m, acc):
    if (xs is None):
        return acc
    else:
        b = (patch_m.get(i) if (i in patch_m) else (head(xs) & 255))
        return xa_obj_coff_push_list_patched(tail(xs), al_wrap((i + 1)), patch_m, cons(b, acc))

# Stream binary string payload onto reversed byte accumulator, applying inline patches from patch-m.
def xa_obj_coff_push_str_patched(s, i, n, patch_m, acc):
    if (i >= n):
        return acc
    else:
        b = (patch_m.get(i) if (i in patch_m) else al_at(s, i))
        return xa_obj_coff_push_str_patched(s, al_wrap((i + 1)), n, patch_m, cons(b, acc))

# Stream section payload (list or string) onto reversed byte accumulator with inline reloc patches applied.
def xa_obj_coff_push_payload_patched(payload, patch_m, acc):
    if stringp(payload):
        return xa_obj_coff_push_str_patched(payload, 0, al_len(payload), patch_m, acc)
    else:
        return xa_obj_coff_push_list_patched(payload, 0, patch_m, acc)

# Push an 8-byte NUL-padded ASCII section or short symbol name onto reversed byte accumulator.
def xa_obj_coff_push_name8(s, acc):
    n = al_len(s)
    k = (8 if (n > 8) else n)
    a1 = xa_obj_elf_push_str_loop(s, 0, k, acc)
    return xa_obj_elf_push_zeros(al_wrap((8 - k)), a1)

# Intern symbol name into COFF string table if len > 8, returning (inline-p off str-rev str-off).
def xa_obj_coff_intern_str(name, str_rev, str_off):
    if (al_len(name) <= 8):
        return [True, 0, str_rev, str_off]
    else:
        n = al_len(name)
        s1 = cons(0, xa_obj_elf_push_str_loop(name, 0, n, str_rev))
        return [None, str_off, s1, al_wrap((str_off + al_wrap((n + 1))))]

# Push one 18-byte COFF symbol table entry onto reversed byte accumulator.
def xa_obj_coff_push_sym(name, val, sec_num, sym_type, sclass, naux, str_rev, str_off, acc):
    ir = xa_obj_coff_intern_str(name, str_rev, str_off)
    inline_p = nth(0, ir)
    soff = nth(1, ir)
    nstr_rev = nth(2, ir)
    nstr_off = nth(3, ir)
    a1 = (
        xa_obj_coff_push_name8(name, acc)
        if al_truthy(inline_p)
        else xa_obj_elf_push_u32(soff, xa_obj_elf_push_u32(0, acc))
    )
    a2 = xa_obj_elf_push_u32(val, a1)
    a3 = xa_obj_elf_push_u16((sec_num & 65535), a2)
    a4 = xa_obj_elf_push_u16(sym_type, a3)
    a5 = cons((naux & 255), cons((sclass & 255), a4))
    return [a5, nstr_rev, nstr_off]

# Push one 18-byte COFF Auxiliary Section Definition record (IMAGE_AUX_SYMBOL_SECTION).
def xa_obj_coff_push_aux_sec(sec_len, nrelocs, sec_num, acc):
    nr16 = (65535 if (nrelocs >= 65535) else nrelocs)
    __th_1 = acc
    __th_2 = xa_obj_elf_push_u32(sec_len, __th_1)
    __th_3 = xa_obj_elf_push_u16(nr16, __th_2)
    __th_4 = xa_obj_elf_push_u16(0, __th_3)
    __th_5 = xa_obj_elf_push_u32(0, __th_4)
    __th_6 = xa_obj_elf_push_u16(sec_num, __th_5)
    return xa_obj_elf_push_zeros(4, __th_6)

# Push one 10-byte COFF relocation entry (VirtualAddress:u32, SymbolTableIndex:u32, Type:u16).
def xa_obj_coff_push_reloc(vaddr, sym_idx, rtype, acc):
    return xa_obj_elf_push_u16(rtype, xa_obj_elf_push_u32(sym_idx, xa_obj_elf_push_u32(vaddr, acc)))

# Push a 20-byte COFF File Header (IMAGE_FILE_MACHINE_AMD64 = 0x8664, TimeDateStamp = 0).
def xa_obj_coff_push_fhdr(nsec, sym_off, nsyms, acc):
    __th_1 = acc
    __th_2 = xa_obj_elf_push_u16(34404, __th_1)
    __th_3 = xa_obj_elf_push_u16(nsec, __th_2)
    __th_4 = xa_obj_elf_push_u32(0, __th_3)
    __th_5 = xa_obj_elf_push_u32(sym_off, __th_4)
    __th_6 = xa_obj_elf_push_u32(nsyms, __th_5)
    __th_7 = xa_obj_elf_push_u16(0, __th_6)
    return xa_obj_elf_push_u16(0, __th_7)

# Push a 40-byte COFF Section Header, setting IMAGE_SCN_LNK_NRELOC_OVFL when nrelocs >= 65535.
def xa_obj_coff_push_shdr(name, raw_sz, raw_ptr, rel_ptr, nrelocs, chars, acc):
    ovfl_p = al_bool((nrelocs >= 65535))
    nr16 = (65535 if al_truthy(ovfl_p) else nrelocs)
    ch = ((chars + 16777216) if al_truthy(ovfl_p) else chars)
    __th_1 = acc
    __th_2 = xa_obj_coff_push_name8(name, __th_1)
    __th_3 = xa_obj_elf_push_u32(0, __th_2)
    __th_4 = xa_obj_elf_push_u32(0, __th_3)
    __th_5 = xa_obj_elf_push_u32(raw_sz, __th_4)
    __th_6 = xa_obj_elf_push_u32(raw_ptr, __th_5)
    __th_7 = xa_obj_elf_push_u32(rel_ptr, __th_6)
    __th_8 = xa_obj_elf_push_u32(0, __th_7)
    __th_9 = xa_obj_elf_push_u16(nr16, __th_8)
    __th_10 = xa_obj_elf_push_u16(0, __th_9)
    return xa_obj_elf_push_u32(ch, __th_10)

# Return true if ops-asc has any push-nonvol or alloc after a set-fpreg (making FrameRegister unsafe).
def xa_obj_coff_has_post_fp_rsp_p(ops, seen_fp):
    if (ops is None):
        return None
    else:
        kind = nth(0, head(ops))
        if al_eq(kind, sym("set-fpreg")):
            return xa_obj_coff_has_post_fp_rsp_p(tail(ops), True)
        elif (al_truthy(seen_fp) and (al_eq(kind, sym("push-nonvol")) or al_eq(kind, sym("alloc")))):
            return True
        else:
            return xa_obj_coff_has_post_fp_rsp_p(tail(ops), seen_fp)

# Extract (frame-reg . frame-off) from ops-asc if set-fpreg is unambiguous, else (0 . 0).
def xa_obj_coff_pick_fpreg_loop(ops):
    if (ops is None):
        return cons(0, 0)
    else:
        op = head(ops)
        if al_eq(nth(0, op), sym("set-fpreg")):
            return cons(nth(2, op), nth(3, op))
        else:
            return xa_obj_coff_pick_fpreg_loop(tail(ops))

# Determine (frame-reg . frame-off) for a function's UNWIND_INFO header.
def xa_obj_coff_pick_fpreg(ops_asc):
    if al_truthy(xa_obj_coff_has_post_fp_rsp_p(ops_asc, None)):
        return cons(0, 0)
    else:
        return xa_obj_coff_pick_fpreg_loop(ops_asc)

# Encode one prologue op into reversed 16-bit UNWIND_CODE slot list (in execution-order slots, to be reversed).
def xa_obj_coff_encode_uop(op, use_fp_p, slots_rev):
    kind = nth(0, op)
    off = (nth(1, op) & 255)
    if al_eq(kind, sym("push-nonvol")):
        reg = (nth(2, op) & 15)
        return cons((off | al_wrap(((0 | al_wrap((reg << 4))) << 8))), slots_rev)
    elif al_eq(kind, sym("set-fpreg")):
        if al_truthy(use_fp_p):
            return cons((off | al_wrap((3 << 8))), slots_rev)
        else:
            return slots_rev
    elif al_eq(kind, sym("alloc")):
        sz = nth(2, op)
        if ((sz >= 8) and (sz <= 128) and al_num_eq((sz & 7), 0)):
            info = al_wrap(((sz >> 3) - 1))
            return cons((off | al_wrap(((2 | al_wrap((info << 4))) << 8))), slots_rev)
        elif ((sz > 128) and (sz <= 524280) and al_num_eq((sz & 7), 0)):
            s0 = (off | al_wrap((1 << 8)))
            s1 = (sz >> 3)
            return cons(s1, cons(s0, slots_rev))
        else:
            s0 = (off | al_wrap(((1 | al_wrap((1 << 4))) << 8)))
            s1 = (sz & 65535)
            s2 = ((sz >> 16) & 65535)
            return cons(s2, cons(s1, cons(s0, slots_rev)))
    elif al_eq(kind, sym("save-xmm128")):
        xmm = (nth(2, op) & 15)
        disp = nth(3, op)
        scaled = (disp >> 4)
        if (scaled <= 65535):
            s0 = (off | al_wrap(((8 | al_wrap((xmm << 4))) << 8)))
            return cons(scaled, cons(s0, slots_rev))
        else:
            s0 = (off | al_wrap(((9 | al_wrap((xmm << 4))) << 8)))
            s1 = (disp & 65535)
            s2 = ((disp >> 16) & 65535)
            return cons(s2, cons(s1, cons(s0, slots_rev)))
    else:
        return slots_rev

# Encode descending-offset prologue ops into forward list of 16-bit UNWIND_CODE slots.
def xa_obj_coff_encode_uops_loop(ops_desc, use_fp_p, slots_rev):
    if (ops_desc is None):
        return reverse(slots_rev)
    else:
        return xa_obj_coff_encode_uops_loop(tail(ops_desc), use_fp_p, xa_obj_coff_encode_uop(head(ops_desc), use_fp_p, slots_rev))

# Push a list of 16-bit UNWIND_CODE slots onto reversed byte accumulator.
def xa_obj_coff_push_u16_list(xs, acc):
    if (xs is None):
        return acc
    else:
        return xa_obj_coff_push_u16_list(tail(xs), xa_obj_elf_push_u16(head(xs), acc))

# True when every prologue op of `ops` sits at an offset inside the prolog `[0, pro-sz]` (an UNWIND_CODE offset byte).
def xa_obj_coff_uop_offs_ok_p(ops, pro_sz):
    if (ops is None):
        return True
    elif al_truthy((lambda o: (numberp(o) and (al_bool((o >= 0)) and al_bool((o <= pro_sz)))))(nth(1, head(ops)))):
        return xa_obj_coff_uop_offs_ok_p(tail(ops), pro_sz)
    else:
        return None

# Fail closed unless the Win64 unwind entries describe ascending, disjoint, non-empty `.text` ranges whose prolog
# (size, op offsets and UNWIND_CODE count) fits the one-byte UNWIND_INFO fields; returns t. A corrupt entry would
# otherwise make the OS unwinder misread every frame of that function.
def xa_obj_coff_check_unwind(entries, prev_end, text_sz):
    if (entries is None):
        return True
    else:
        e = head(entries)
        st = nth(1, e)
        en = nth(2, e)
        pro = nth(3, e)
        ops = nth(4, e)
        nm = str(nth(0, e))
        if (not (numberp(st) and numberp(en) and (st >= prev_end) and (st < en) and (en <= text_sz))):
            raise RuntimeError(("xa-obj-coff-emit: Win64 unwind range out of order or out of .text bounds: " + nm))
        elif (not (numberp(pro) and
            (pro >= 0) and
            (pro <= 255) and
            (pro <= al_wrap((en - st))) and
            al_truthy(xa_obj_coff_uop_offs_ok_p(ops, pro)))):
            raise RuntimeError(("xa-obj-coff-emit: Win64 unwind prolog exceeds UNWIND_INFO limits: " + nm))
        elif (xa_list_len(xa_obj_coff_encode_uops_loop(reverse(ops), True, None)) > 255):
            raise RuntimeError(("xa-obj-coff-emit: Win64 unwind code count exceeds 255: " + nm))
        else:
            return xa_obj_coff_check_unwind(tail(entries), en, text_sz)

# Build .xdata bytes, .pdata bytes, and .pdata relocations from Win64 unwind entries.
# Section symbol indices: .text = 0, .xdata = 8.
def xa_obj_coff_build_unwind_loop(entries, xrev, xoff, prev, poff, prel_rev):
    if (entries is None):
        return [reverse(xrev), xoff, reverse(prev), poff, reverse(prel_rev)]
    else:
        ent = head(entries)
        fn_start = nth(1, ent)
        fn_end = nth(2, ent)
        pro_sz = nth(3, ent)
        ops_asc = nth(4, ent)
        fp_pr = xa_obj_coff_pick_fpreg(ops_asc)
        freg = head(fp_pr)
        foff = tail(fp_pr)
        use_fp_p = al_bool((not al_num_eq(freg, 0)))
        slots = xa_obj_coff_encode_uops_loop(reverse(ops_asc), use_fp_p, None)
        ncodes = xa_list_len(slots)
        odd_p = al_bool(al_num_eq((ncodes & 1), 1))
        uinfo_sz = al_wrap((4 + al_wrap(((al_wrap((ncodes + 1)) if al_truthy(odd_p) else ncodes) * 2))))
        x1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        (
                                            lambda __th_5:
                                                xa_obj_coff_push_u16_list(slots, __th_5)
                                        )(cons(((freg & 15) | al_wrap(((foff & 15) << 4))), __th_4))
                                )(cons((ncodes & 255), __th_3))
                        )(cons((pro_sz & 255), __th_2))
                )(cons(1, __th_1))
        )(xrev)
        x2 = (xa_obj_elf_push_u16(0, x1) if al_truthy(odd_p) else x1)
        p1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (lambda __th_3: xa_obj_elf_push_u32(xoff, __th_3))(xa_obj_elf_push_u32(fn_end, __th_2))
                )(xa_obj_elf_push_u32(fn_start, __th_1))
        )(prev)
        __th_1 = prel_rev
        __th_2 = cons([poff, 0, 3], __th_1)
        __th_3 = cons([al_wrap((poff + 4)), 0, 3], __th_2)
        __th_4 = cons([al_wrap((poff + 8)), 8, 3], __th_3)
        return xa_obj_coff_build_unwind_loop(tail(entries), x2, al_wrap((xoff + uinfo_sz)), p1, al_wrap((poff + 12)), __th_4)

# Map logical section symbol (text/data/bss) to COFF section number (1=.text, 3=.data, 4=.bss).
def xa_obj_coff_sec_num(sec):
    if (al_eq(sec, sym("text")) or al_equal(sec, "text")):
        return 1
    elif (al_eq(sec, sym("data")) or al_equal(sec, "data")):
        return 3
    elif (al_eq(sec, sym("bss")) or al_equal(sec, "bss")):
        return 4
    else:
        return 1

# Map logical section symbol (text/data/bss) to its COFF section symbol table index (0, 4, 6).
def xa_obj_coff_sec_sym_idx(sec):
    if (al_eq(sec, sym("text")) or al_equal(sec, "text")):
        return 0
    elif (al_eq(sec, sym("data")) or al_equal(sec, "data")):
        return 4
    elif (al_eq(sec, sym("bss")) or al_equal(sec, "bss")):
        return 6
    else:
        raise RuntimeError(("xa-obj-coff-emit: unknown section kind: " + str(sec)))

# Build a map of symbol-name -> t from global symbol definition records.
def xa_obj_coff_global_set(gdefs, m):
    if (gdefs is None):
        return m
    else:
        return xa_obj_coff_global_set(tail(gdefs), map_put(m, xa_obj_sym_name(head(gdefs)), True))

# Index local symbol definitions (name -> (sec-sym-idx . offset)) for resolving internal relocations.
def xa_obj_coff_index_locals(locals, m):
    if (locals is None):
        return m
    else:
        s = head(locals)
        nm = xa_obj_sym_name(s)
        sidx = xa_obj_coff_sec_sym_idx(xa_obj_sym_sec(s))
        off = xa_obj_sym_off(s)
        return xa_obj_coff_index_locals(tail(locals), map_put(m, nm, cons(sidx, off)))

# Filter local non-dot symbols that are not already in gset.
def xa_obj_coff_filter_locals(locals, gset, acc):
    if (locals is None):
        return reverse(acc)
    else:
        s = head(locals)
        nm = xa_obj_sym_name(s)
        if (al_truthy(xa_obj_dot_lbl_p(nm)) or (nm in gset)):
            return xa_obj_coff_filter_locals(tail(locals), gset, acc)
        else:
            return xa_obj_coff_filter_locals(tail(locals), gset, cons(s, acc))

# Emit symbol table entries for a list of defined symbols (locals or globals).
def xa_obj_coff_emit_def_syms(syms, sclass, idx, str_rev, str_off, acc):
    if (syms is None):
        return [idx, str_rev, str_off, acc]
    else:
        s = head(syms)
        nm = xa_obj_sym_name(s)
        secn = xa_obj_coff_sec_num(xa_obj_sym_sec(s))
        off = xa_obj_sym_off(s)
        kind = xa_obj_sym_kind(s)
        sty = (32 if (al_eq(kind, sym("func")) or al_equal(kind, "func")) else 0)
        r = xa_obj_coff_push_sym(nm, off, secn, sty, sclass, 0, str_rev, str_off, acc)
        return xa_obj_coff_emit_def_syms(tail(syms), sclass, al_wrap((idx + 1)), nth(1, r), nth(2, r), nth(0, r))

# Emit symbol table entries for external undefined symbols and populate ext-idx-m (name -> sym-idx).
def xa_obj_coff_emit_ext_syms(exts, idx, ext_m, str_rev, str_off, acc):
    if (exts is None):
        return [idx, ext_m, str_rev, str_off, acc]
    else:
        nm = head(exts)
        if (nm in ext_m):
            return xa_obj_coff_emit_ext_syms(tail(exts), idx, ext_m, str_rev, str_off, acc)
        else:
            r = xa_obj_coff_push_sym(nm, 0, 0, 0, 2, 0, str_rev, str_off, acc)
            return xa_obj_coff_emit_ext_syms(tail(exts), al_wrap((idx + 1)), map_put(ext_m, nm, idx), nth(1, r), nth(2, r), nth(0, r))

# Resolve .text relocations into (relocs . patch-map) for inline COFF REL32* patching.
def xa_obj_coff_proc_trelocs(trelocs, text_sz, local_m, ext_m, patch_m, acc):
    if (trelocs is None):
        return cons(reverse(acc), patch_m)
    else:
        r = head(trelocs)
        off = xa_obj_tr_off(r)
        skind = xa_obj_tr_skind(r)
        sname = xa_obj_tr_sname(r)
        addend = xa_obj_tr_addend(r)
        nextoff = xa_obj_tr_nextoff(r)
        delta = (al_wrap((nextoff - off)) if (nextoff > off) else 4)
        trailing = al_wrap((delta - 4))
        if ((off < 0) or ((off + 4) > text_sz)):
            raise RuntimeError(("xa-obj-coff-emit: .text reloc offset out of bounds: " + str(off)))
        elif ((trailing < 0) or (trailing > 5)):
            raise RuntimeError(("xa-obj-coff-emit: unsupported COFF REL32 trailing byte count: " + str(trailing)))
        else:
            rtype = al_wrap((4 + trailing))
            if (al_eq(skind, sym("ext")) or al_equal(skind, "ext")):
                sidx = ext_m.get(sname)
                if (sidx is None):
                    raise RuntimeError(("xa-obj-coff-emit: undefined external symbol: " + sname))
                else:
                    pm1 = (xa_obj_coff_patch_u32(patch_m, off, addend) if (not al_num_eq(addend, 0)) else patch_m)
                    return xa_obj_coff_proc_trelocs(tail(trelocs), text_sz, local_m, ext_m, pm1, cons([off, sidx, rtype], acc))
            else:
                hit = local_m.get(sname)
                if (hit is None):
                    raise RuntimeError(("xa-obj-coff-emit: undefined local symbol: " + sname))
                else:
                    sidx = head(hit)
                    inl = (tail(hit) + addend)
                    pm1 = xa_obj_coff_patch_u32(patch_m, off, inl)
                    return xa_obj_coff_proc_trelocs(tail(trelocs), text_sz, local_m, ext_m, pm1, cons([off, sidx, rtype], acc))

# Resolve .data 64-bit relocations into (relocs . patch-map) for inline COFF ADDR64 patching.
def xa_obj_coff_proc_drelocs(drelocs, data_sz, local_m, ext_m, patch_m, acc):
    if (drelocs is None):
        return cons(reverse(acc), patch_m)
    else:
        r = head(drelocs)
        off = xa_obj_dr_off(r)
        skind = xa_obj_dr_skind(r)
        sname = xa_obj_dr_sname(r)
        addend = xa_obj_dr_addend(r)
        if ((off < 0) or ((off + 8) > data_sz)):
            raise RuntimeError(("xa-obj-coff-emit: .data reloc offset out of bounds: " + str(off)))
        elif (al_eq(skind, sym("ext")) or al_equal(skind, "ext")):
            sidx = ext_m.get(sname)
            if (sidx is None):
                raise RuntimeError(("xa-obj-coff-emit: undefined external .data symbol: " + sname))
            else:
                pm1 = xa_obj_coff_patch_u64(patch_m, off, addend)
                return xa_obj_coff_proc_drelocs(tail(drelocs), data_sz, local_m, ext_m, pm1, cons([off, sidx, 1], acc))
        else:
            hit = local_m.get(sname)
            if (hit is None):
                raise RuntimeError(("xa-obj-coff-emit: undefined local .data symbol: " + sname))
            else:
                sidx = head(hit)
                inl = (tail(hit) + addend)
                pm1 = xa_obj_coff_patch_u64(patch_m, off, inl)
                return xa_obj_coff_proc_drelocs(tail(drelocs), data_sz, local_m, ext_m, pm1, cons([off, sidx, 1], acc))

# Emit a COFF relocation table (prepending NRELOC_OVFL sentinel when count >= 65535).
def xa_obj_coff_push_relocs_loop(rels, acc):
    if (rels is None):
        return acc
    else:
        r = head(rels)
        return xa_obj_coff_push_relocs_loop(tail(rels), xa_obj_coff_push_reloc(nth(0, r), nth(1, r), nth(2, r), acc))

# Emit a full COFF section relocation table with NRELOC_OVFL support.
def xa_obj_coff_push_reloc_tbl(rels, nrels, acc):
    a1 = (xa_obj_coff_push_reloc(al_wrap((nrels + 1)), 0, 0, acc) if (nrels >= 65535) else acc)
    return xa_obj_coff_push_relocs_loop(rels, a1)

# Return total byte size of a COFF relocation table (including optional NRELOC_OVFL sentinel).
def xa_obj_coff_reloc_tbl_sz(nrels):
    if al_num_eq(nrels, 0):
        return 0
    else:
        return al_wrap(((al_wrap((nrels + 1)) if (nrels >= 65535) else nrels) * 10))

# Emit a complete PE/COFF AMD64 .obj byte list from an already-pruned x86-64 ObjBundle and optional DWARF 4 section
# list `dsecs`. Keeps `.text`, `.rdata`, `.data`, `.bss`, `.xdata`, and `.pdata` section bytes identical whether
# `dsecs` is nil or not.
# local
def xa_obj_coff_emit_with_dsecs(bundle, dsecs):
    text_payload = xa_obj_b_text(bundle)
    text_sz = xa_obj_coff_payload_len(text_payload)
    data_payload = xa_obj_b_data(bundle)
    data_sz = xa_obj_coff_payload_len(data_payload)
    bss_sz = xa_obj_b_bss(bundle)
    trelocs_in = xa_obj_b_trelocs(bundle)
    drelocs_in = xa_obj_b_drelocs(bundle)
    locals_in = xa_obj_b_locals(bundle)
    globals_in = xa_obj_b_globals(bundle)
    exts_in = xa_obj_b_exts(bundle)
    unw_in = (nth(15, bundle) if (xa_list_len(bundle) > 15) else None)
    _ = xa_obj_coff_check_unwind(unw_in, 0, text_sz)
    unw_res = xa_obj_coff_build_unwind_loop(unw_in, None, 0, None, 0, None)
    xdata_bytes = nth(0, unw_res)
    xdata_sz = nth(1, unw_res)
    pdata_bytes = nth(2, unw_res)
    pdata_sz = nth(3, unw_res)
    prelocs = nth(4, unw_res)
    np_rels = xa_list_len(prelocs)
    ndw = xa_list_len(dsecs)
    nsec = al_wrap((6 + ndw))
    gset = xa_obj_coff_global_set(globals_in, {})
    local_m = xa_obj_coff_index_locals(locals_in, {})
    flocals = xa_obj_coff_filter_locals(locals_in, gset, None)
    nt_rels = xa_list_len(trelocs_in)
    nd_rels = xa_list_len(drelocs_in)
    sr0 = xa_obj_coff_push_sym(".text", 0, 1, 0, 3, 1, None, 4, None)
    sa0 = xa_obj_coff_push_aux_sec(text_sz, nt_rels, 1, nth(0, sr0))
    sr1 = xa_obj_coff_push_sym(".rdata", 0, 2, 0, 3, 1, nth(1, sr0), nth(2, sr0), sa0)
    sa1 = xa_obj_coff_push_aux_sec(0, 0, 2, nth(0, sr1))
    sr2 = xa_obj_coff_push_sym(".data", 0, 3, 0, 3, 1, nth(1, sr1), nth(2, sr1), sa1)
    sa2 = xa_obj_coff_push_aux_sec(data_sz, nd_rels, 3, nth(0, sr2))
    sr3 = xa_obj_coff_push_sym(".bss", 0, 4, 0, 3, 1, nth(1, sr2), nth(2, sr2), sa2)
    sa3 = xa_obj_coff_push_aux_sec(bss_sz, 0, 4, nth(0, sr3))
    sr4 = xa_obj_coff_push_sym(".xdata", 0, 5, 0, 3, 1, nth(1, sr3), nth(2, sr3), sa3)
    sa4 = xa_obj_coff_push_aux_sec(xdata_sz, 0, 5, nth(0, sr4))
    sr5 = xa_obj_coff_push_sym(".pdata", 0, 6, 0, 3, 1, nth(1, sr4), nth(2, sr4), sa4)
    sa5 = xa_obj_coff_push_aux_sec(pdata_sz, np_rels, 6, nth(0, sr5))
    sdw = xa_obj_coff_push_dw_syms(dsecs, 7, nth(1, sr5), nth(2, sr5), sa5, None)
    dw_shnames = nth(3, sdw)
    srf = xa_obj_coff_push_sym("@feat.00", 0, -1, 0, 3, 0, nth(0, sdw), nth(1, sdw), nth(2, sdw))
    sl = xa_obj_coff_emit_def_syms(flocals, 3, al_wrap((13 + al_wrap((2 * ndw)))), nth(1, srf), nth(2, srf), nth(0, srf))
    sg = xa_obj_coff_emit_def_syms(globals_in, 2, nth(0, sl), nth(1, sl), nth(2, sl), nth(3, sl))
    se = xa_obj_coff_emit_ext_syms(exts_in, nth(0, sg), {}, nth(1, sg), nth(2, sg), nth(3, sg))
    nsyms = nth(0, se)
    ext_m = nth(1, se)
    str_rev = nth(2, se)
    str_sz = nth(3, se)
    sym_bytes = reverse(nth(4, se))
    tr_pair = xa_obj_coff_proc_trelocs(trelocs_in, text_sz, local_m, ext_m, {}, None)
    trelocs = head(tr_pair)
    tpatch_m = tail(tr_pair)
    dr_pair = xa_obj_coff_proc_drelocs(drelocs_in, data_sz, local_m, ext_m, {}, None)
    drelocs = head(dr_pair)
    dpatch_m = tail(dr_pair)
    hdr_end = al_wrap((20 + al_wrap((nsec * 40))))
    text_ptr = (hdr_end if (text_sz > 0) else 0)
    after_text = al_wrap((hdr_end + text_sz))
    trel_ptr = (after_text if (nt_rels > 0) else 0)
    after_trel = al_wrap((after_text + xa_obj_coff_reloc_tbl_sz(nt_rels)))
    data_off = xa_obj_elf_align(after_trel, 4)
    pad_data = al_wrap((data_off - after_trel))
    data_ptr = (data_off if (data_sz > 0) else 0)
    after_data = al_wrap((data_off + data_sz))
    drel_ptr = (after_data if (nd_rels > 0) else 0)
    after_drel = al_wrap((after_data + xa_obj_coff_reloc_tbl_sz(nd_rels)))
    xdata_off = xa_obj_elf_align(after_drel, 4)
    pad_xdata = al_wrap((xdata_off - after_drel))
    xdata_ptr = (xdata_off if (xdata_sz > 0) else 0)
    after_xdata = al_wrap((xdata_off + xdata_sz))
    pdata_off = xa_obj_elf_align(after_xdata, 4)
    pad_pdata = al_wrap((pdata_off - after_xdata))
    pdata_ptr = (pdata_off if (pdata_sz > 0) else 0)
    after_pdata = al_wrap((pdata_off + pdata_sz))
    prel_ptr = (after_pdata if (np_rels > 0) else 0)
    after_prel = al_wrap((after_pdata + xa_obj_coff_reloc_tbl_sz(np_rels)))
    dw_lay_res = xa_obj_coff_layout_dw(dsecs, after_prel, None)
    sym_ptr = head(dw_lay_res)
    dw_lays = tail(dw_lay_res)
    out_rev = (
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
                                                                            (
                                                                                lambda __th_10:
                                                                                    (
                                                                                        lambda __th_11:
                                                                                            (
                                                                                                lambda __th_12:
                                                                                                    (
                                                                                                        lambda __th_13:
                                                                                                            (
                                                                                                                lambda __th_14:
                                                                                                                    (
                                                                                                                        lambda __th_15:
                                                                                                                            (
                                                                                                                                lambda __th_16:
                                                                                                                                    (
                                                                                                                                        lambda __th_17:
                                                                                                                                            (
                                                                                                                                                lambda __th_18:
                                                                                                                                                    (
                                                                                                                                                        lambda __th_19:
                                                                                                                                                            (
                                                                                                                                                                lambda __th_20:
                                                                                                                                                                    (
                                                                                                                                                                        lambda __th_21:
                                                                                                                                                                            (
                                                                                                                                                                                lambda __th_22:
                                                                                                                                                                                    xa_obj_elf_push_bytes_list(reverse(str_rev), __th_22)
                                                                                                                                                                            )(xa_obj_elf_push_u32(str_sz, __th_21))
                                                                                                                                                                    )(xa_obj_elf_push_bytes_list(sym_bytes, __th_20))
                                                                                                                                                            )(xa_obj_coff_push_dw_bodies(dsecs, dw_lays, __th_19))
                                                                                                                                                    )(xa_obj_coff_push_reloc_tbl(prelocs, np_rels, __th_18))
                                                                                                                                            )(xa_obj_elf_push_bytes_list(pdata_bytes, __th_17))
                                                                                                                                    )(xa_obj_elf_push_zeros(pad_pdata, __th_16))
                                                                                                                            )(xa_obj_elf_push_bytes_list(xdata_bytes, __th_15))
                                                                                                                    )(xa_obj_elf_push_zeros(pad_xdata, __th_14))
                                                                                                            )(xa_obj_coff_push_reloc_tbl(drelocs, nd_rels, __th_13))
                                                                                                    )(xa_obj_coff_push_payload_patched(data_payload, dpatch_m, __th_12))
                                                                                            )(xa_obj_elf_push_zeros(pad_data, __th_11))
                                                                                    )(xa_obj_coff_push_reloc_tbl(trelocs, nt_rels, __th_10))
                                                                            )(xa_obj_coff_push_payload_patched(text_payload, tpatch_m, __th_9))
                                                                    )(xa_obj_coff_push_dw_shdrs(dw_shnames, dw_lays, __th_8))
                                                            )(xa_obj_coff_push_shdr(".pdata", pdata_sz, pdata_ptr, prel_ptr, np_rels, 1076887616, __th_7))
                                                    )(xa_obj_coff_push_shdr(".xdata", xdata_sz, xdata_ptr, 0, 0, 1076887616, __th_6))
                                            )(xa_obj_coff_push_shdr(".bss", bss_sz, 0, 0, 0, 3226468480, __th_5))
                                    )(xa_obj_coff_push_shdr(".data", data_sz, data_ptr, drel_ptr, nd_rels, 3226468416, __th_4))
                            )(xa_obj_coff_push_shdr(".rdata", 0, 0, 0, 0, 1077936192, __th_3))
                    )(xa_obj_coff_push_shdr(".text", text_sz, text_ptr, trel_ptr, nt_rels, 1615855648, __th_2))
            )(xa_obj_coff_push_fhdr(nsec, sym_ptr, nsyms, __th_1))
    )(None)
    return reverse(out_rev)

# Emit a complete PE/COFF AMD64 .obj byte list from an x86-64 ObjBundle (with optional 16th unwind field).
def xa_obj_coff_emit(bundle0):
    return xa_obj_coff_emit_with_dsecs(xa_obj_prune_bss_bundle(bundle0), None)

# Win64-safe `xa_qs_chk` / `xa_qs_slow` / `xa_qs_fix` routines (forward IR): pure user-space x86-64 with
# `lock cmpxchg` + `pause` spinwait, zero `gs:` TLS accesses, zero Linux syscalls, preserving RFLAGS and every
# register. Both `xa_qs_chk` and `xa_qs_slow` open with `push rbp; mov rbp, rsp` (which leaves RFLAGS untouched)
# so the SEH unwind collector emits exact `SET_FPREG` + `PUSH_NONVOL` records; `xa_qs_fix` is a frameless leaf.
def xa_obj_coff_qs_routines_ir():
    pushfq = bytes_byte(156)
    popfq = bytes_byte(157)
    a0 = xa_asm(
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
    )
    return xa_qs_fix_ir(a0)

# Emit Win64 `xa_init_program` plus lazy 8B/cell global-DAG static quote data (`xqp_all`, `.bss` `xa_qs_cells`)
# and `xa_qs_chk`/`xa_qs_slow`/`xa_qs_fix`, returning `(modf init-ir qs-data)` (zero overhead when no static quotes).
def xa_obj_coff_init_program_ir_qs(cmod, top_fn, tc_r15_p):
    qmod0 = xa_cmod_upd(cmod, _code, None, _cold, None)
    sq = (
        None
        if al_truthy(xa_cmod_sandbox_p(qmod0))
        else xa_qs_static_quos(reverse(xa_cmod_xcmquos(qmod0)), None)
    )
    if (sq is None):
        ipr = xa_obj_x64_init_program_ir_opts(cmod, top_fn, tc_r15_p)
        return [head(ipr), tail(ipr), None]
    else:
        st0 = [qmod0, {}, None, 0, {}, None, 0, {}, {}, None, 0]
        ir = xa_qs_images_loop(sq, None, st0)
        st1 = al_at(ir, 1)
        qmod1 = al_at(st1, 0)
        ncells = al_at(st1, 10)
        eager = xa_qs_eager_quos(reverse(xa_cmod_xcmquos(qmod1)), xa_qs_qid_set(sq, {}), None)
        ipr = xa_obj_x64_init_program_ir_for(qmod1, eager, top_fn, tc_r15_p)
        packed = bytes_concat(reverse(al_at(st1, 9)))
        qsd = xa_qs_data(al_at(ir, 0), al_at(st1, 5), reverse(al_at(st1, 2)), packed, ncells, qmod1)
        return [head(ipr), xa_append_fast(tail(ipr), xa_obj_coff_qs_routines_ir()), qsd]

# Convert a section payload (binary string or list of byte ints) to a binary string.
# local
def xa_obj_coff_as_str(payload):
    if stringp(payload):
        return payload
    else:
        return xa_dwc_bytes(reverse(payload))

# Map logical DWARF relocation target symbol to its COFF section symbol table index (sections 7..14 = syms 12..26).
# local
def xa_obj_coff_dw_target_sym(k):
    if al_eq(k, sym("text")):
        return 0
    elif al_eq(k, sym("abbrev")):
        return 12
    elif al_eq(k, sym("info")):
        return 14
    elif al_eq(k, sym("line")):
        return 16
    elif al_eq(k, sym("ranges")):
        return 18
    elif al_eq(k, sym("frame")):
        return 22
    elif al_eq(k, sym("loc")):
        return 24
    elif al_eq(k, sym("str")):
        return 26
    else:
        raise RuntimeError(("xa-obj-coff-emit-dbg: unknown DWARF reloc target: " + str(k)))

# Convert DWARF relocs `(off ty tgt addend)` into `(coff-rels . patch-map)` using ADDR64 (1) and SECREL (11),
# failing closed if a relocation type is unknown or its patched bytes fall outside `[0, sec-sz]`.
# local
def xa_obj_coff_proc_dw_rels(rels, sec_sz, patch_m, acc):
    if (rels is None):
        return cons(reverse(acc), patch_m)
    else:
        r = head(rels)
        off = nth(0, r)
        ty = nth(1, r)
        sidx = xa_obj_coff_dw_target_sym(nth(2, r))
        add = nth(3, r)
        w = (8 if al_num_eq(ty, 1) else (4 if al_num_eq(ty, 10) else raise_err(("xa-obj-coff-emit-dbg: unsupported DWARF reloc type: " + str(ty)))))
        _bchk = (
            True
            if (numberp(off) and (off >= 0) and (off <= al_wrap((sec_sz - w))))
            else raise_err(("xa-obj-coff-emit-dbg: DWARF reloc offset out of bounds: " + str(off)))
        )
        rtype = (1 if al_num_eq(ty, 1) else 11)
        pm1 = (
            xa_obj_coff_patch_u64(patch_m, off, add)
            if al_num_eq(ty, 1)
            else xa_obj_coff_patch_u32(patch_m, off, add)
        )
        return xa_obj_coff_proc_dw_rels(tail(rels), sec_sz, pm1, cons([off, sidx, rtype], acc))

# Public entry point for validating and lowering DWARF relocations `(off ty tgt addend)` against section size `sec-sz`.
def xa_obj_coff_dw_rels_check(rels, sec_sz):
    return xa_obj_coff_proc_dw_rels(rels, sec_sz, {}, None)

# Build all 8 DWARF 4 section records for Win64 COFF from assembled `.text`/`.data`, ObjBundle symbols, `-g` spec
# and optional `extra` (`#(xdbg-tbl dctx funs ftypes)` for locals, statement lines, inlined frames and structs).
# Returns a list of 8 records `(name payload patch-map relocs align-chars)` for `.debug_abbrev`..`.debug_str`.
# local
# !caps: (!fs-ro !try)
def xa_obj_coff_build_dwarf(text_s, data_s, locals, globals, dbg, extra):
    bs = xa_dwo_m_bundle_syms(append(locals, globals), data_s, {}, {}, None)
    lmap = al_at(bs, 0)
    usrcs = nth(1, dbg)
    rsrcs = nth(2, dbg)
    sc = xa_dw_scan_sources(usrcs)
    ctx = [
        lmap,
        al_at(bs, 1),
        xa_dw_lam_owners(al_at(bs, 2), {}),
        al_at(sc, 0),
        al_at(sc, 1),
        xa_dw_scan_rt_sources(rsrcs, 1, {}, None),
        al_wrap((al_len(rsrcs) + 1))
    ]
    fs = xa_dw_fill_lines(
        xa_dw_fn_records(xa_dwc_isort(map_keys(lmap)), al_len(text_s), ctx, None),
        al_at(sc, 2)
    )
    ufs = xa_dw_filter_user(fs, True, None)
    rfs = xa_dw_filter_user(fs, None, None)
    disp = xa_dw_display(dbg)
    ex = xa_dwo_build_extra(ufs, text_s, sc, extra, None, None, xa_dw_scan_structs(usrcs))
    uss = head(ex)
    uext = tail(ex)
    loc_s = (al_at(uext, 4) if vecp(uext) else "")
    l1 = xa_dwo_line(ufs, al_at(disp, 1), uss, 0)
    l1b = xa_dwo_bytes(l1)
    l2 = xa_dwo_line(rfs, append(al_at(disp, 3), ["<alien-runtime>"]), None, al_len(l1b))
    line_s = (l1b + xa_dwo_bytes(l2))
    rg1 = xa_dw_ranges(xa_dwo_rel_runs(ufs), None)
    rg_s = (rg1 + xa_dw_ranges(xa_dwo_rel_runs(rfs), None))
    i1 = xa_dwo_cu_info(
        ufs,
        ("<unknown>" if (al_at(disp, 1) is None) else head(al_at(disp, 1))),
        al_at(disp, 0),
        0,
        0,
        0,
        uext,
        xa_dw_strtab_new()
    )
    i1b = al_at(i1, 0)
    i2 = xa_dwo_cu_info(
        rfs,
        "<alien-runtime>",
        al_at(disp, 2),
        al_len(rg1),
        al_len(l1b),
        al_len(i1b),
        None,
        al_at(i1, 1)
    )
    info_s = (i1b + al_at(i2, 0))
    str_s = xa_dw_strtab_bytes(al_at(i2, 1))
    a1 = xa_dwo_aranges(xa_dw_runs(ufs, 0, None, None), 0, 0)
    a1b = xa_dwo_bytes(a1)
    a2 = xa_dwo_aranges(xa_dw_runs(rfs, 0, None, None), al_len(i1b), al_len(a1b))
    ar_s = (a1b + xa_dwo_bytes(a2))
    fr = xa_dwc_debug_frame(text_s, 0, xa_dw_cfi_funcs(fs, 0, None), None)
    fr_s = al_at(fr, 0)
    ir = xa_obj_coff_proc_dw_rels(append(al_at(i1, 2), al_at(i2, 2)), al_len(info_s), {}, None)
    lr = xa_obj_coff_proc_dw_rels(append(tail(l1), tail(l2)), al_len(line_s), {}, None)
    ar = xa_obj_coff_proc_dw_rels(append(tail(a1), tail(a2)), al_len(ar_s), {}, None)
    frr = xa_obj_coff_proc_dw_rels(xa_dwo_frame_rel(al_at(fr, 3), None), al_len(fr_s), {}, None)
    c1 = 1108344896
    c8 = 1111490624
    return [
        [".debug_abbrev", xa_dw_abbrev(), {}, None, c1],
        [".debug_info", info_s, tail(ir), head(ir), c1],
        [".debug_line", line_s, tail(lr), head(lr), c1],
        [".debug_ranges", rg_s, {}, None, c1],
        [".debug_aranges", ar_s, tail(ar), head(ar), c1],
        [".debug_frame", fr_s, tail(frr), head(frr), c8],
        [".debug_loc", loc_s, {}, None, c1],
        [".debug_str", str_s, {}, None, c1]
    ]

# Emit COFF section + aux symbol entries for DWARF sections `dsecs` from section number `secn`, returning
# `(str-rev str-off acc shdr-names)` with inline names for <= 8 bytes or `"/<str-table-offset>"` for > 8 bytes.
# local
def xa_obj_coff_push_dw_syms(dsecs, secn, str_rev, str_off, acc, names_rev):
    if (dsecs is None):
        return [str_rev, str_off, acc, reverse(names_rev)]
    else:
        ds = head(dsecs)
        nm = nth(0, ds)
        sz = al_len(nth(1, ds))
        nr = xa_list_len(nth(3, ds))
        shname = (nm if (al_len(nm) <= 8) else ("/" + str(str_off)))
        _nchk = (
            True
            if (al_len(shname) <= 8)
            else raise_err(("xa-obj-coff-emit-dbg: COFF /offset section name exceeds 8 bytes: " + shname))
        )
        sr = xa_obj_coff_push_sym(nm, 0, secn, 0, 3, 1, str_rev, str_off, acc)
        sa = xa_obj_coff_push_aux_sec(sz, nr, secn, nth(0, sr))
        return xa_obj_coff_push_dw_syms(tail(dsecs), al_wrap((secn + 1)), nth(1, sr), nth(2, sr), sa, cons(shname, names_rev))

# Compute `(file-off raw-ptr rel-ptr nrels pad)` layout tuples for DWARF sections `dsecs` starting at `pos`.
# local
def xa_obj_coff_layout_dw(dsecs, pos, acc):
    if (dsecs is None):
        return cons(pos, reverse(acc))
    else:
        ds = head(dsecs)
        sz = al_len(nth(1, ds))
        nr = xa_list_len(nth(3, ds))
        al = (8 if al_num_eq(nth(4, ds), 1111490624) else 4)
        off = xa_obj_elf_align(pos, al)
        pad = al_wrap((off - pos))
        rptr = (off if (sz > 0) else 0)
        after_d = al_wrap((off + sz))
        rel_ptr = (after_d if (nr > 0) else 0)
        rel_sz = xa_obj_coff_reloc_tbl_sz(nr)
        return xa_obj_coff_layout_dw(tail(dsecs), al_wrap((after_d + rel_sz)), cons([sz, rptr, rel_ptr, nr, pad, nth(4, ds)], acc))

# Push 40-byte COFF section headers for DWARF sections using their `/offset` string-table names.
# local
def xa_obj_coff_push_dw_shdrs(names, lays, acc):
    if (names is None):
        return acc
    else:
        l = head(lays)
        return xa_obj_coff_push_dw_shdrs(tail(names), tail(lays), xa_obj_coff_push_shdr(head(names), nth(0, l), nth(1, l), nth(2, l), nth(3, l), nth(5, l), acc))

# Push raw payloads (with inline reloc patches) and relocation tables for DWARF sections `dsecs`.
# local
def xa_obj_coff_push_dw_bodies(dsecs, lays, acc):
    if (dsecs is None):
        return acc
    else:
        ds = head(dsecs)
        l = head(lays)
        __th_1 = acc
        __th_2 = xa_obj_elf_push_zeros(nth(4, l), __th_1)
        __th_3 = xa_obj_coff_push_payload_patched(nth(1, ds), nth(2, ds), __th_2)
        __th_4 = xa_obj_coff_push_reloc_tbl(nth(3, ds), nth(3, l), __th_3)
        return xa_obj_coff_push_dw_bodies(tail(dsecs), tail(lays), __th_4)

# Emit a PE/COFF AMD64 .obj byte list with DWARF 4 debug sections (`.debug_abbrev`..`.debug_str`) and 0-byte
# `.text`/`.data`/`.bss`/`.xdata`/`.pdata` section drift vs `xa-obj-coff-emit`.
# !caps: (!fs-ro !try)
def xa_obj_coff_emit_dbg(bundle0, dbg, extra):
    bundle = xa_obj_prune_bss_bundle(bundle0)
    dsecs = xa_obj_coff_build_dwarf(xa_obj_coff_as_str(xa_obj_b_text(bundle)), xa_obj_coff_as_str(xa_obj_b_data(bundle)), xa_obj_b_locals(bundle), xa_obj_b_globals(bundle), dbg, extra)
    return xa_obj_coff_emit_with_dsecs(bundle, dsecs)

