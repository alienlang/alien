# [Alien pure view (python) | 42 fns, 0 structs | 3 effectful]
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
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
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Unsigned little-endian integer of `n` bytes at `off`.
def xa_dwo_rd(b, off, n):
    return xa_dwo_rd_loop(b, off, al_wrap((n - 1)), 0)

# Accumulate bytes from the most significant one down.
def xa_dwo_rd_loop(b, off, k, acc):
    if (k < 0):
        return acc
    else:
        return xa_dwo_rd_loop(b, off, al_wrap((k - 1)), al_wrap((al_wrap((acc * 256)) + al_at(b, al_wrap((off + k))))))

# NUL-terminated string of `b` at `off`.
def xa_dwo_cstr_at(b, off):
    e = string_find(b, bytes_byte(0), off)
    return al_sub(b, off, (al_len(b) if (e < 0) else e))

# Section header `i` as `#(name type flags addr off size link info align entsize)` (name is the shstrtab offset).
def xa_dwo_shdr(b, shoff, i):
    h = al_wrap((shoff + al_wrap((i * 64))))
    return [
        xa_dwo_rd(b, h, 4),
        xa_dwo_rd(b, al_wrap((h + 4)), 4),
        xa_dwo_rd(b, al_wrap((h + 8)), 8),
        xa_dwo_rd(b, al_wrap((h + 16)), 8),
        xa_dwo_rd(b, al_wrap((h + 24)), 8),
        xa_dwo_rd(b, al_wrap((h + 32)), 8),
        xa_dwo_rd(b, al_wrap((h + 40)), 4),
        xa_dwo_rd(b, al_wrap((h + 44)), 4),
        xa_dwo_rd(b, al_wrap((h + 48)), 8),
        xa_dwo_rd(b, al_wrap((h + 56)), 8)
    ]

# All section headers of the object, in index order.
def xa_dwo_shdrs(b, shoff, i, n, acc):
    if (i >= n):
        return reverse(acc)
    else:
        return xa_dwo_shdrs(b, shoff, al_wrap((i + 1)), n, cons(xa_dwo_shdr(b, shoff, i), acc))

# Contents of a section header record ("" for SHT_NOBITS).
def xa_dwo_sec_data(b, h):
    if al_num_eq(al_at(h, 1), 8):
        return ""
    else:
        return al_sub(b, al_at(h, 4), al_wrap((al_at(h, 4) + al_at(h, 5))))

# Names of the sections, resolved through `.shstrtab`.
def xa_dwo_sec_names(b, hs, stroff, acc):
    if (hs is None):
        return reverse(acc)
    else:
        return xa_dwo_sec_names(b, tail(hs), stroff, cons(xa_dwo_cstr_at(b, al_wrap((stroff + al_at(head(hs), 0)))), acc))

# True when the object has exactly the ten-section layout the Alien object writer emits for x86-64 (EM_X86_64) and
# AArch64 (EM_AARCH64).
def xa_dwo_layout_ok_p(b, names):
    return (
        (
            (
                al_bool(al_num_eq(xa_dwo_rd(b, 16, 2), 1)) and
                (
                    (al_bool(al_num_eq(xa_dwo_rd(b, 18, 2), 62)) or al_bool(al_num_eq(xa_dwo_rd(b, 18, 2), 183))) and
                    al_equal(names, [
                        "",
                        ".text",
                        ".data",
                        ".bss",
                        ".rela.text",
                        ".rela.data",
                        ".symtab",
                        ".strtab",
                        ".shstrtab",
                        ".note.GNU-stack"
                    ])
                )
            )
            if al_truthy(string_eq_at(b, 0, (bytes_byte(127) + "ELF")))
            else None
        )
        if (al_len(b) >= 64)
        else None
    )

# Symbols of `.symtab` as `#(name info other shndx value size)` records, in index order.
def xa_dwo_syms(st, strs, off, acc):
    if (al_wrap((off + 24)) > al_len(st)):
        return reverse(acc)
    else:
        return xa_dwo_syms(st, strs, al_wrap((off + 24)), cons(
            [
                xa_dwo_cstr_at(strs, xa_dwo_rd(st, off, 4)),
                al_at(st, al_wrap((off + 4))),
                al_at(st, al_wrap((off + 5))),
                xa_dwo_rd(st, al_wrap((off + 6)), 2),
                xa_dwo_rd(st, al_wrap((off + 8)), 8),
                xa_dwo_rd(st, al_wrap((off + 16)), 8)
            ],
            acc
        ))

# Address -> labels map of the `.text` function symbols (jump-table landing and dot labels excluded).
def xa_dwo_code_labels(syms, m):
    if (syms is None):
        return m
    else:
        s = head(syms)
        return xa_dwo_code_labels(tail(syms), (
            map_put(m, al_at(s, 4), cons(al_at(s, 0), m.get(al_at(s, 4))))
            if (al_num_eq((al_at(s, 1) & 15), 2) and
                al_num_eq(al_at(s, 3), 1) and
                al_truthy(xa_dw_fn_label_p(al_at(s, 0))))
            else m
        ))

# fid -> source name map from the `xen_<fid>` name strings in `.data`.
def xa_dwo_fid_names(syms, data, m):
    if (syms is None):
        return m
    else:
        s = head(syms)
        fid = (
            xa_dw_digits(al_at(s, 0), 4)
            if (al_num_eq(al_at(s, 3), 2) and al_truthy(xa_dw_prefix_p(al_at(s, 0), "xen_")))
            else None
        )
        return xa_dwo_fid_names(tail(syms), data, (
            map_put(m, fid, xa_dwo_cstr_at(data, al_at(s, 4)))
            if (al_truthy(fid) and (al_at(s, 4) < al_len(data)))
            else m
        ))

# Names of all symbols, for the lambda-owner scan.
def xa_dwo_sym_names(syms, acc):
    if (syms is None):
        return acc
    else:
        return xa_dwo_sym_names(tail(syms), cons(al_at(head(syms), 0), acc))

# Subprogram DIEs of the records from DIE offset `pos`: `(bytes-list . relocs)` with a `.text` relocation on every
# low_pc.
def xa_dwo_dies(fs, pos, parts, rel):
    if (fs is None):
        return cons(reverse(parts), rel)
    else:
        f = head(fs)
        die = xa_dw_subprogram_die(f)
        lp = al_wrap((al_wrap((2 + al_len(al_at(f, 2)))) + (
            al_wrap((al_len(xa_dw_uleb(al_at(f, 4))) + al_len(xa_dw_uleb(al_at(f, 5)))))
            if (al_at(f, 5) > 0)
            else 0
        )))
        return xa_dwo_dies(tail(fs), al_wrap((pos + al_len(die))), cons(die, parts), cons([al_wrap((pos + lp)), 1, sym("text"), al_at(f, 0)], rel))

# One compile unit at `.debug_info` offset `base`: `(bytes . relocs)`, with relocations for the abbreviation offset,
# the CU base address, the range list and the line program.
def xa_dwo_cu_info(fs, name, comp_dir, ranges_off, line_off, base):
    pre = xa_dw_join(
        [
            xa_dw_u8(1),
            xa_dw_cstr(xa_dw_producer()),
            xa_dw_u16(xa_dw_lang()),
            xa_dw_cstr(name),
            xa_dw_cstr(comp_dir)
        ]
    )
    lowpc = al_wrap((al_wrap((base + 11)) + al_len(pre)))
    cu = xa_dw_join([pre, xa_dw_u64(0), xa_dw_u32(ranges_off), xa_dw_u32(line_off)])
    dies = xa_dwo_dies(fs, al_wrap((al_wrap((base + 11)) + al_len(cu))), None, None)
    body = xa_dw_join(cons(cu, append(head(dies), [xa_dw_u8(0)])))
    hdr = xa_dw_join([xa_dw_u16(4), xa_dw_u32(0), xa_dw_u8(8)])
    return cons(
        xa_dw_join([xa_dw_u32(al_wrap((al_len(hdr) + al_len(body)))), hdr, body]),
        append(
            [
                [al_wrap((base + 6)), 10, sym("abbrev"), 0],
                [lowpc, 1, sym("text"), 0],
                [al_wrap((lowpc + 8)), 10, sym("ranges"), ranges_off],
                [al_wrap((lowpc + 12)), 10, sym("line"), line_off]
            ],
            tail(dies)
        )
    )

# Line-program rows with relocations: like `xa-dw-line-rows`, tracking the byte position `pos` so every sequence
# start's address operand gets a `.text` relocation. Returns `(reversed-parts . relocs)`.
def xa_dwo_line_rows(fs, st, pos, acc, rel):
    if ((fs is None) and (st is None)):
        return cons(acc, rel)
    elif ((fs is None) or
        al_num_eq(al_at(head(fs), 5), 0) or
        (pairp(st) and (not al_num_eq(nth(3, st), al_at(head(fs), 0))))):
        if (st is None):
            return xa_dwo_line_rows(tail(fs), None, pos, acc, rel)
        else:
            c = xa_dw_line_close(st)
            return xa_dwo_line_rows(fs, None, al_wrap((pos + al_len(c))), cons(c, acc), rel)
    else:
        f = head(fs)
        row = xa_dw_line_row(f, st)
        return xa_dwo_line_rows(tail(fs), [al_at(f, 0), al_at(f, 4), al_at(f, 5), al_at(f, 1)], al_wrap((pos + al_len(row))), cons(row, acc), (cons([al_wrap((pos + 3)), 1, sym("text"), al_at(f, 0)], rel) if (st is None) else rel))

# One line program at `.debug_line` offset `base` (the `xa-dw-line` layout): `(bytes . relocs)`.
def xa_dwo_line(fs, paths, base):
    fixed = xa_dwc_bytes(reverse([1, 1, 1, 251, 14, 13, 0, 1, 1, 1, 1, 0, 0, 0, 1, 0, 0, 1, 0]))
    hrest = (fixed + xa_dw_line_files(paths, None))
    rows = xa_dwo_line_rows(fs, None, al_wrap((al_wrap((base + 10)) + al_len(hrest))), None, None)
    prog = xa_dw_join(reverse(head(rows)))
    after_len = xa_dw_join([xa_dw_u16(4), xa_dw_u32(al_len(hrest)), hrest, prog])
    return cons((xa_dw_u32(al_len(after_len)) + after_len), tail(rows))

# One `.debug_aranges` set at offset `base` for the CU at `.debug_info` offset `cu-off`: `(bytes . relocs)`.
def xa_dwo_aranges(runs, cu_off, base):
    return cons(
        xa_dw_aranges(runs, cu_off),
        cons(
            [al_wrap((base + 6)), 10, sym("info"), cu_off],
            xa_dwo_aranges_rel(runs, al_wrap((base + 16)), None)
        )
    )

# `.text` relocations of the aranges tuple addresses from offset `pos`.
def xa_dwo_aranges_rel(runs, pos, acc):
    if (runs is None):
        return acc
    else:
        return xa_dwo_aranges_rel(tail(runs), al_wrap((pos + 16)), cons([pos, 1, sym("text"), head(head(runs))], acc))

# Relocations of `.debug_frame` from the builder's `(field-offset . code-offset)` list: each FDE's CIE pointer
# (into `.debug_frame`) and initial location (into `.text`).
def xa_dwo_frame_rel(locs, acc):
    if (locs is None):
        return acc
    else:
        l = head(locs)
        return xa_dwo_frame_rel(tail(locs), cons([al_wrap((head(l) - 4)), 10, sym("frame"), 0], cons([head(l), 1, sym("text"), tail(l)], acc)))

# The DWARF sections of the program CU (`ufs`, `usrcs`, `comp-dir`) and the runtime CU (`rfs`, `rsrcs`,
# `rt-comp-dir`) with their relocations: `#(info info-rel line line-rel ranges aranges aranges-rel)`.
# Byte-string half of a `(bytes . relocs)` pair, narrowed for XAO1 unit compilation.
def xa_dwo_bytes(p):
    s = head(p)
    if stringp(s):
        return s
    else:
        return ""

def xa_dwo_debug_sections(ufs, usrcs, rfs, rsrcs, comp_dir, rt_comp_dir):
    l1 = xa_dwo_line(ufs, usrcs, 0)
    l1b = xa_dwo_bytes(l1)
    l2 = xa_dwo_line(rfs, rsrcs, al_len(l1b))
    u_runs = xa_dwo_rel_runs(ufs)
    r_runs = xa_dwo_rel_runs(rfs)
    rg1 = xa_dw_ranges(u_runs, None)
    i1 = xa_dwo_cu_info(ufs, ("<unknown>" if (usrcs is None) else head(usrcs)), comp_dir, 0, 0, 0)
    i1b = xa_dwo_bytes(i1)
    i2 = xa_dwo_cu_info(rfs, "<alien-runtime>", rt_comp_dir, al_len(rg1), al_len(l1b), al_len(i1b))
    a1 = xa_dwo_aranges(xa_dw_runs(ufs, 0, None, None), 0, 0)
    a1b = xa_dwo_bytes(a1)
    a2 = xa_dwo_aranges(xa_dw_runs(rfs, 0, None, None), al_len(i1b), al_len(a1b))
    return [
        xa_dwo_zero((i1b + xa_dwo_bytes(i2)), append(tail(i1), tail(i2))),
        append(tail(i1), tail(i2)),
        xa_dwo_zero((l1b + xa_dwo_bytes(l2)), append(tail(l1), tail(l2))),
        append(tail(l1), tail(l2)),
        (rg1 + xa_dw_ranges(r_runs, None)),
        xa_dwo_zero((a1b + xa_dwo_bytes(a2)), append(tail(a1), tail(a2))),
        append(tail(a1), tail(a2))
    ]

# Bytes of `s` with every relocated field zeroed (8 bytes for R_X86_64_64, 4 for R_X86_64_32): the value lives in
# the RELA addend only, as assemblers write it, so linkers that add the field's contents to the addend agree with
# those that do not.
def xa_dwo_zero(s, rels):
    m = xa_dwo_field_map(rels, {})
    return xa_dwo_zero_loop(s, xa_dwc_isort(map_keys(m)), m, 0, None)

# Offset -> field size map of relocations.
def xa_dwo_field_map(rels, m):
    if (rels is None):
        return m
    else:
        return xa_dwo_field_map(tail(rels), map_put(m, nth(0, head(rels)), (8 if al_num_eq(nth(1, head(rels)), 1) else 4)))

# Copy `s` from `pos`, replacing the field at each ascending offset of `offs` with zeros.
def xa_dwo_zero_loop(s, offs, m, pos, acc):
    if (offs is None):
        return xa_dw_join(reverse(cons(al_sub(s, pos, al_len(s)), acc)))
    else:
        o = head(offs)
        return xa_dwo_zero_loop(s, tail(offs), m, al_wrap((o + m.get(o))), cons(xa_dw_zeros(m.get(o)), cons(al_sub(s, pos, o), acc)))

# Range-list runs of the records: absolute `.text` offsets, which are relative to the CU base (`.text` + 0).
def xa_dwo_rel_runs(fs):
    return xa_dw_runs(fs, 0, None, None)

# New index of the object's symbol `i`.
def xa_dwo_sym_index(i):
    if (i < 1):
        return i
    elif (i < 4):
        return al_wrap((i + 1))
    else:
        return al_wrap((i + 6))

# Symbol index of a relocation target key.
def xa_dwo_target_sym(k):
    if al_eq(k, sym("text")):
        return 2
    elif al_eq(k, sym("abbrev")):
        return 5
    elif al_eq(k, sym("info")):
        return 6
    elif al_eq(k, sym("line")):
        return 7
    elif al_eq(k, sym("ranges")):
        return 8
    else:
        return 9

# `.rela` bytes of relocations `(offset type target addend)`, type 1 (64-bit absolute) or 10 (32-bit absolute)
# written as R_X86_64_64 / R_X86_64_32, or R_AARCH64_ABS64 (257) / R_AARCH64_ABS32 (258) when `a64`.
def xa_dwo_rela(rels, acc, a64):
    if (rels is None):
        return xa_dw_join(reverse(acc))
    else:
        r = head(rels)
        ty = ((257 if al_num_eq(nth(1, r), 1) else 258) if al_truthy(a64) else nth(1, r))
        return xa_dwo_rela(tail(rels), cons(
            xa_dw_join([xa_dw_u64(nth(0, r)), xa_dw_u32(ty), xa_dw_u32(xa_dwo_target_sym(nth(2, r))), xa_dw_u64(nth(3, r))]),
            acc
        ), a64)

# Existing `.rela` bytes with every symbol index renumbered by `xa-dwo-sym-index`.
def xa_dwo_shift_rela(r, off, acc):
    if (al_wrap((off + 24)) > al_len(r)):
        return xa_dw_join(reverse(acc))
    else:
        sym_2 = xa_dwo_rd(r, al_wrap((off + 12)), 4)
        return xa_dwo_shift_rela(r, al_wrap((off + 24)), cons(
            xa_dw_join(
                [
                    al_sub(r, off, al_wrap((off + 12))),
                    xa_dw_u32(xa_dwo_sym_index(sym_2)),
                    al_sub(r, al_wrap((off + 16)), al_wrap((off + 24)))
                ]
            ),
            acc
        ))

# Source name for a local `xfn_*` function symbol (nil to keep the name): the record at its address when that
# record is user code.
def xa_dwo_new_name(s, recs):
    if (al_num_eq((al_at(s, 1) & 15), 2) and
        al_num_eq((al_at(s, 1) >> 4), 0) and
        al_truthy(xa_dw_prefix_p(al_at(s, 0), "xfn"))):
        f = recs.get(al_at(s, 4))
        if (al_truthy(f) and al_truthy(al_at(f, 3))):
            return al_at(f, 2)
        else:
            return None
    else:
        return None

# New `.symtab` and `.strtab`: the null symbol, an STT_FILE symbol named `file`, the three section symbols, the
# five debug section symbols, then the object's other symbols (local `xfn_*` functions renamed). Names are
# appended to the original `.strtab`.
def xa_dwo_symtab(st, strs, syms, recs, file):
    sec = (lambda shndx: xa_dw_join([xa_dw_u32(0), xa_dw_u8(3), xa_dw_u8(0), xa_dw_u16(shndx), xa_dw_u64(0), xa_dw_u64(0)]))
    fsym = xa_dw_join([xa_dw_u32(al_len(strs)), xa_dw_u8(4), xa_dw_u8(0), xa_dw_u16(65521), xa_dw_u64(0), xa_dw_u64(0)])
    head_2 = xa_dw_join([al_sub(st, 0, 24), fsym, al_sub(st, 24, 96), sec(10), sec(11), sec(13), sec(15), sec(18)])
    spos = al_wrap((al_wrap((al_len(strs) + al_len(file))) + 1))
    rest = xa_dwo_symtab_rest(st, tail(tail(tail(tail(syms)))), 96, recs, spos, None, None)
    return cons((head_2 + head(rest)), xa_dw_join([strs, xa_dw_cstr(file), tail(rest)]))

# Copy symbol entries from offset `off`, renaming user functions with names appended at `.strtab` offset `spos`.
def xa_dwo_symtab_rest(st, syms, off, recs, spos, parts, names):
    if (syms is None):
        return cons(xa_dw_join(reverse(parts)), xa_dw_join(reverse(names)))
    else:
        nn = xa_dwo_new_name(head(syms), recs)
        ent = al_sub(st, off, al_wrap((off + 24)))
        if (nn is None):
            return xa_dwo_symtab_rest(st, tail(syms), al_wrap((off + 24)), recs, spos, cons(ent, parts), names)
        else:
            return xa_dwo_symtab_rest(st, tail(syms), al_wrap((off + 24)), recs, al_wrap((al_wrap((spos + al_len(nn))) + 1)), cons((xa_dw_u32(spos) + al_sub(ent, 4, 24)), parts), cons(xa_dw_cstr(nn), names))

# Address -> record map of the function records.
def xa_dwo_rec_map(fs, m):
    if (fs is None):
        return m
    else:
        return xa_dwo_rec_map(tail(fs), map_put(m, al_at(head(fs), 0), head(fs)))

# The original section `h` (named `nm`) as a section record carrying data `d` (nil for SHT_NOBITS).
def xa_dwo_keep(h, nm, d):
    return xa_dw_sec(
        nm,
        al_at(h, 1),
        al_at(h, 2),
        al_at(h, 3),
        0,
        al_at(h, 5),
        al_at(h, 6),
        al_at(h, 7),
        al_at(h, 8),
        al_at(h, 9),
        d
    )

# Section records of the rewritten object (`.shstrtab` data filled in by `xa-dwo-assemble`).
def xa_dwo_sections(b, hs, names, dw, frames, frel, symtab, a64):
    h = (lambda i: nth(i, hs))
    d = (lambda i: xa_dwo_sec_data(b, nth(i, hs)))
    return [
        xa_dw_sec("", 0, 0, 0, 0, 0, 0, 0, 0, 0, None),
        xa_dwo_keep(h(1), ".text", d(1)),
        xa_dwo_keep(h(2), ".data", d(2)),
        xa_dwo_keep(h(3), ".bss", None),
        xa_dwo_keep(h(4), ".rela.text", xa_dwo_shift_rela(d(4), 0, None)),
        xa_dwo_keep(h(5), ".rela.data", xa_dwo_shift_rela(d(5), 0, None)),
        xa_dw_sec(".symtab", 2, 0, 0, 0, 0, 7, al_wrap((al_at(h(6), 7) + 6)), 8, 24, head(symtab)),
        xa_dw_sec(".strtab", 3, 0, 0, 0, 0, 0, 0, 1, 0, tail(symtab)),
        xa_dw_sec(".shstrtab", 3, 0, 0, 0, 0, 0, 0, 1, 0, ""),
        xa_dwo_keep(h(9), ".note.GNU-stack", ""),
        xa_dw_sec(".debug_abbrev", 1, 0, 0, 0, 0, 0, 0, 1, 0, xa_dw_abbrev()),
        xa_dw_sec(".debug_info", 1, 0, 0, 0, 0, 0, 0, 1, 0, al_at(dw, 0)),
        xa_dw_sec(".rela.debug_info", 4, 64, 0, 0, 0, 6, 11, 8, 24, xa_dwo_rela(al_at(dw, 1), None, a64)),
        xa_dw_sec(".debug_line", 1, 0, 0, 0, 0, 0, 0, 1, 0, al_at(dw, 2)),
        xa_dw_sec(".rela.debug_line", 4, 64, 0, 0, 0, 6, 13, 8, 24, xa_dwo_rela(al_at(dw, 3), None, a64)),
        xa_dw_sec(".debug_ranges", 1, 0, 0, 0, 0, 0, 0, 1, 0, al_at(dw, 4)),
        xa_dw_sec(".debug_aranges", 1, 0, 0, 0, 0, 0, 0, 1, 0, al_at(dw, 5)),
        xa_dw_sec(".rela.debug_aranges", 4, 64, 0, 0, 0, 6, 16, 8, 24, xa_dwo_rela(al_at(dw, 6), None, a64)),
        xa_dw_sec(".debug_frame", 1, 0, 0, 0, 0, 0, 0, 8, 0, frames),
        xa_dw_sec(".rela.debug_frame", 4, 64, 0, 0, 0, 6, 18, 8, 24, xa_dwo_rela(frel, None, a64))
    ]

# Lay the sections out after the original ELF header `ehdr`, put `.bss` right after `.data`, append the section
# header table and point the header at it.
def xa_dwo_assemble(ehdr, secs0):
    names = xa_dw_shstrtab(secs0, 0, None, None)
    secs1 = xa_dwo_set_nth(secs0, 8, xa_dw_set_data(nth(8, secs0), head(names)), 0, None)
    pl = xa_dw_place(secs1, 64, None, None)
    data = nth(2, tail(pl))
    bss = nth(3, tail(pl))
    secs2 = xa_dwo_set_nth(tail(pl), 3, xa_dw_sec(
        al_at(bss, 0),
        al_at(bss, 1),
        al_at(bss, 2),
        al_at(bss, 3),
        al_wrap((al_at(data, 4) + al_at(data, 5))),
        al_at(bss, 5),
        al_at(bss, 6),
        al_at(bss, 7),
        al_at(bss, 8),
        al_at(bss, 9),
        None
    ), 0, None)
    endpos = al_wrap((64 + al_len(head(pl))))
    pad = xa_dw_pad(endpos, 8)
    shoff = al_wrap((endpos + al_len(pad)))
    return xa_dw_join(
        [
            xa_dw_patch_ehdr_n(ehdr, shoff, al_len(secs2), 8),
            head(pl),
            pad,
            xa_dw_shdrs(secs2, tail(names), None)
        ]
    )

# List `xs` with element `n` replaced by `v`.
def xa_dwo_set_nth(xs, n, v, i, acc):
    if (xs is None):
        return reverse(acc)
    else:
        return xa_dwo_set_nth(tail(xs), n, v, al_wrap((i + 1)), cons((v if al_num_eq(i, n) else head(xs)), acc))

# ELF header bytes with e_shoff, e_shnum and e_shstrndx replaced (e_shentsize kept).
def xa_dw_patch_ehdr_n(h, shoff, shnum, shstrndx):
    return xa_dw_join([al_sub(h, 0, 40), xa_dw_u64(shoff), al_sub(h, 48, 60), xa_dw_u16(shnum), xa_dw_u16(shstrndx)])

# Add DWARF debug info, CFI and source-named symbols to the x86-64 or AArch64 ELF object `b`. `dbg` is the source
# description of `xa-dwarf-elf-from-capture`.
# !caps: (!fs-ro !try)
def xa_dwarf_obj_add(b, dbg):
    shoff = xa_dwo_rd(b, 40, 8)
    hs = xa_dwo_shdrs(b, shoff, 0, xa_dwo_rd(b, 60, 2), None)
    names = xa_dwo_sec_names(b, hs, al_at(nth(xa_dwo_rd(b, 62, 2), hs), 4), None)
    if (not al_truthy(xa_dwo_layout_ok_p(b, names))):
        raise RuntimeError("-g: debug info supports the x86-64 and AArch64 ELF objects of the Alien object writer only")
    else:
        return xa_dwo_add_checked(b, hs, dbg, al_bool(al_num_eq(xa_dwo_rd(b, 18, 2), 183)))

# `xa-dwarf-obj-add` once the layout is known (`a64` for an AArch64 object): function model, CFI, DWARF, symbol
# table and the rewritten object.
# !caps: (!fs-ro !try)
def xa_dwo_add_checked(b, hs, dbg, a64):
    text = xa_dwo_sec_data(b, nth(1, hs))
    data = xa_dwo_sec_data(b, nth(2, hs))
    st = xa_dwo_sec_data(b, nth(6, hs))
    strs = xa_dwo_sec_data(b, nth(7, hs))
    syms = xa_dwo_syms(st, strs, 0, None)
    lmap = xa_dwo_code_labels(syms, {})
    usrcs = nth(1, dbg)
    rsrcs = nth(2, dbg)
    sc = xa_dw_scan_sources(usrcs)
    ctx = [
        lmap,
        xa_dwo_fid_names(syms, data, {}),
        xa_dw_lam_owners(xa_dwo_sym_names(syms, None), {}),
        al_at(sc, 0),
        al_at(sc, 1),
        xa_dw_scan_rt_sources(rsrcs, 1, {}, a64),
        al_wrap((al_len(rsrcs) + 1))
    ]
    fs = xa_dw_fill_lines(
        xa_dw_fn_records(xa_dwc_isort(map_keys(lmap)), al_len(text), ctx, None),
        al_at(sc, 2)
    )
    fr = xa_dwc_debug_frame(text, 0, xa_dw_cfi_funcs(fs, 0, None), a64)
    frel = xa_dwo_frame_rel(al_at(fr, 3), None)
    disp = xa_dw_display(dbg)
    dw = xa_dwo_debug_sections(xa_dw_filter_user(fs, True, None), al_at(disp, 1), xa_dw_filter_user(fs, None, None), append(al_at(disp, 3), ["<alien-runtime>"]), al_at(disp, 0), al_at(disp, 2))
    return xa_dwo_assemble(al_sub(b, 0, 64), xa_dwo_sections(b, hs, None, dw, xa_dwo_zero(al_at(fr, 0), frel), frel, xa_dwo_symtab(st, strs, syms, xa_dwo_rec_map(fs, {}), ("<unknown>" if (al_at(disp, 1) is None) else head(al_at(disp, 1)))), a64))

# Options of `xa-compile-air-obj-cli` beyond its own table: the `-g` source description (`--debug-comp-dir <dir>`,
# repeated `--debug-src <path>`, `--debug-rt <path>` and `--debug-map OLD=NEW`, and `--debug-rt-root <dir>`);
# anything else is the unknown-option error.
def xa_dwarf_obj_cli_opt(a, rest, opts):
    if (rest is None):
        raise RuntimeError(("xa-compile-air-obj-cli: unknown option: " + str(a)))
    elif al_equal(a, "--debug-comp-dir"):
        return xa_obj_cli_parse(tail(rest), map_put(opts, "debug-comp-dir", head(rest)))
    elif al_equal(a, "--debug-src"):
        return xa_obj_cli_parse(tail(rest), map_put(opts, "debug-src", cons(head(rest), opts.get("debug-src"))))
    elif al_equal(a, "--debug-rt"):
        return xa_obj_cli_parse(tail(rest), map_put(opts, "debug-rt", cons(head(rest), opts.get("debug-rt"))))
    elif al_equal(a, "--debug-rt-root"):
        return xa_obj_cli_parse(tail(rest), map_put(opts, "debug-rt-root", head(rest)))
    elif al_equal(a, "--debug-map"):
        eqp = string_find(head(rest), "=", 0)
        if (eqp <= 0):
            raise RuntimeError(("xa-compile-air-obj-cli: --debug-map expects OLD=NEW, got: " + head(rest)))
        else:
            return xa_obj_cli_parse(
                tail(rest),
                map_put(opts, "debug-map", cons(
                    cons(al_sub(head(rest), 0, eqp), al_sub(head(rest), al_wrap((eqp + 1)), al_len(head(rest)))),
                    opts.get("debug-map")
                ))
            )
    else:
        raise RuntimeError(("xa-compile-air-obj-cli: unknown option: " + str(a)))

# After `xa-compile-air-obj-cli` wrote `out-obj`: with a `-g` source description, rewrite the object with debug
# info (x86-64 and AArch64 Linux targets only). Returns the CLI exit status 0.
# !caps: (!fs !try)
def xa_dwarf_obj_cli_post(opts, out_obj):
    if (opts.get("debug-comp-dir") is None):
        return 0
    elif (not (al_equal(opts.get("target"), "x86-64-linux") or al_equal(opts.get("target"), "aarch64-linux"))):
        raise RuntimeError(("-g: debug info is not supported for --target " + str(opts.get("target")) + " yet"))
    else:
        obj = xa_dwarf_obj_add(read_file(out_obj), [
            opts.get("debug-comp-dir"),
            reverse(opts.get("debug-src")),
            reverse(opts.get("debug-rt")),
            reverse(opts.get("debug-map")),
            opts.get("debug-rt-root")
        ])
        write_file(out_obj, obj)
        return 0

