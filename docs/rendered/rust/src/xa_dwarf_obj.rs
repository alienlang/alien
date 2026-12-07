// [Alien pure view (rust) | 42 fns, 0 structs | 3 effectful]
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

/// Unsigned little-endian integer of `n` bytes at `off`.
pub fn xa_dwo_rd(b: Val, off: Val, n: Val) -> Val {
    xa_dwo_rd_loop(b, off, al_wrap((n - 1)), 0)
}

/// Accumulate bytes from the most significant one down.
pub fn xa_dwo_rd_loop(b: Val, off: Val, k: Val, acc: Val) -> Val {
    if (k < 0) {
        acc
    } else {
        xa_dwo_rd_loop(b, off, al_wrap((k - 1)), al_wrap((al_wrap((acc * 256)) + al_at(b, al_wrap((off + k))))))
    }
}

/// NUL-terminated string of `b` at `off`.
pub fn xa_dwo_cstr_at(b: Val, off: Val) -> Val {
    let e = string_find(b, bytes_byte(0), off);
    (&b[off..(if (e < 0) { b.len() } else { e })] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
}

/// Section header `i` as `#(name type flags addr off size link info align entsize)` (name is the shstrtab offset).
pub fn xa_dwo_shdr(b: Val, shoff: Val, i: Val) -> Val {
    let h = al_wrap((shoff + al_wrap((i * 64))));
    vec![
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
}

/// All section headers of the object, in index order.
pub fn xa_dwo_shdrs(b: Val, shoff: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        reverse(acc)
    } else {
        xa_dwo_shdrs(b, shoff, al_wrap((i + 1)), n, cons(xa_dwo_shdr(b, shoff, i), acc))
    }
}

/// Contents of a section header record ("" for SHT_NOBITS).
pub fn xa_dwo_sec_data(b: Val, h: Val) -> Val {
    if (al_at(h, 1) == 8) {
        ""
    } else {
        (&b[al_at(h, 4)..al_wrap((al_at(h, 4) + al_at(h, 5)))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }
}

/// Names of the sections, resolved through `.shstrtab`.
pub fn xa_dwo_sec_names(b: Val, hs: Val, stroff: Val, acc: Val) -> Val {
    if hs.is_none() {
        reverse(acc)
    } else {
        xa_dwo_sec_names(b, tail(hs), stroff, cons(xa_dwo_cstr_at(b, al_wrap((stroff + al_at(head(hs), 0)))), acc))
    }
}

/// True when the object has exactly the ten-section layout the Alien object writer emits for x86-64 (EM_X86_64) and
/// AArch64 (EM_AARCH64).
pub fn xa_dwo_layout_ok_p(b: Val, names: Val) -> Val {
    if (b.len() >= 64) {
        if al_truthy(&(string_eq_at(b, 0, concat(bytes_byte(127), "ELF")))) {
            (
                (xa_dwo_rd(b, 16, 2) == 1) &&
                (
                    ((xa_dwo_rd(b, 18, 2) == 62) || (xa_dwo_rd(b, 18, 2) == 183)) &&
                    (names == vec![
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
        } else {
            None
        }
    } else {
        None
    }
}

/// Symbols of `.symtab` as `#(name info other shndx value size)` records, in index order.
pub fn xa_dwo_syms(st: Val, strs: Val, off: Val, acc: Val) -> Val {
    if (al_wrap((off + 24)) > st.len()) {
        reverse(acc)
    } else {
        xa_dwo_syms(st, strs, al_wrap((off + 24)), cons(
            vec![
                xa_dwo_cstr_at(strs, xa_dwo_rd(st, off, 4)),
                al_at(st, al_wrap((off + 4))),
                al_at(st, al_wrap((off + 5))),
                xa_dwo_rd(st, al_wrap((off + 6)), 2),
                xa_dwo_rd(st, al_wrap((off + 8)), 8),
                xa_dwo_rd(st, al_wrap((off + 16)), 8)
            ],
            acc
        ))
    }
}

/// Address -> labels map of the `.text` function symbols (jump-table landing and dot labels excluded).
pub fn xa_dwo_code_labels(syms: Val, m: Val) -> Val {
    if syms.is_none() {
        m
    } else {
        let s = head(syms);
        xa_dwo_code_labels(tail(syms), if (((al_at(s, 1) & 15) == 2) && (al_at(s, 3) == 1) && al_truthy(&(xa_dw_fn_label_p(al_at(s, 0))))) {
            map_put(m, al_at(s, 4), cons(al_at(s, 0), m.get(al_at(s, 4))))
        } else {
            m
        })
    }
}

/// fid -> source name map from the `xen_<fid>` name strings in `.data`.
pub fn xa_dwo_fid_names(syms: Val, data: Val, m: Val) -> Val {
    if syms.is_none() {
        m
    } else {
        let s = head(syms);
        let fid = if ((al_at(s, 3) == 2) && al_truthy(&(xa_dw_prefix_p(al_at(s, 0), "xen_")))) {
            xa_dw_digits(al_at(s, 0), 4)
        } else {
            None
        };
        xa_dwo_fid_names(tail(syms), data, if (al_truthy(&(fid)) && (al_at(s, 4) < data.len())) {
            map_put(m, fid, xa_dwo_cstr_at(data, al_at(s, 4)))
        } else {
            m
        })
    }
}

/// Names of all symbols, for the lambda-owner scan.
pub fn xa_dwo_sym_names(syms: Val, acc: Val) -> Val {
    if syms.is_none() {
        acc
    } else {
        xa_dwo_sym_names(tail(syms), cons(al_at(head(syms), 0), acc))
    }
}

/// Subprogram DIEs of the records from DIE offset `pos`: `(bytes-list . relocs)` with a `.text` relocation on every
/// low_pc.
pub fn xa_dwo_dies(fs: Val, pos: Val, parts: Val, rel: Val) -> Val {
    if fs.is_none() {
        cons(reverse(parts), rel)
    } else {
        let f = head(fs);
        let die = xa_dw_subprogram_die(f);
        let lp = al_wrap((al_wrap((2 + (al_at(f, 2)).len())) + if (al_at(f, 5) > 0) {
            al_wrap(((xa_dw_uleb(al_at(f, 4))).len() + (xa_dw_uleb(al_at(f, 5))).len()))
        } else {
            0
        }));
        xa_dwo_dies(tail(fs), al_wrap((pos + die.len())), cons(die, parts), cons(vec![al_wrap((pos + lp)), 1, sym("text"), al_at(f, 0)], rel))
    }
}

/// One compile unit at `.debug_info` offset `base`: `(bytes . relocs)`, with relocations for the abbreviation offset,
/// the CU base address, the range list and the line program.
pub fn xa_dwo_cu_info(fs: Val, name: Val, comp_dir: Val, ranges_off: Val, line_off: Val, base: Val) -> Val {
    let pre = xa_dw_join(
        vec![
            xa_dw_u8(1),
            xa_dw_cstr(xa_dw_producer()),
            xa_dw_u16(xa_dw_lang()),
            xa_dw_cstr(name),
            xa_dw_cstr(comp_dir)
        ]
    );
    let lowpc = al_wrap((al_wrap((base + 11)) + pre.len()));
    let cu = xa_dw_join(vec![pre, xa_dw_u64(0), xa_dw_u32(ranges_off), xa_dw_u32(line_off)]);
    let dies = xa_dwo_dies(fs, al_wrap((al_wrap((base + 11)) + cu.len())), None, None);
    let body = xa_dw_join(cons(cu, append(head(dies), vec![xa_dw_u8(0)])));
    let hdr = xa_dw_join(vec![xa_dw_u16(4), xa_dw_u32(0), xa_dw_u8(8)]);
    cons(
        xa_dw_join(vec![xa_dw_u32(al_wrap((hdr.len() + body.len()))), hdr, body]),
        append(
            vec![
                vec![al_wrap((base + 6)), 10, sym("abbrev"), 0],
                vec![lowpc, 1, sym("text"), 0],
                vec![al_wrap((lowpc + 8)), 10, sym("ranges"), ranges_off],
                vec![al_wrap((lowpc + 12)), 10, sym("line"), line_off]
            ],
            tail(dies)
        )
    )
}

/// Line-program rows with relocations: like `xa-dw-line-rows`, tracking the byte position `pos` so every sequence
/// start's address operand gets a `.text` relocation. Returns `(reversed-parts . relocs)`.
pub fn xa_dwo_line_rows(fs: Val, st: Val, pos: Val, acc: Val, rel: Val) -> Val {
    if (fs.is_none() && st.is_none()) {
        cons(acc, rel)
    } else if (fs.is_none() ||
        (al_at(head(fs), 5) == 0) ||
        (pairp(st) && (!(nth(3, st) == al_at(head(fs), 0))))) {
        if st.is_none() {
            xa_dwo_line_rows(tail(fs), None, pos, acc, rel)
        } else {
            let c = xa_dw_line_close(st);
            xa_dwo_line_rows(fs, None, al_wrap((pos + c.len())), cons(c, acc), rel)
        }
    } else {
        let f = head(fs);
        let row = xa_dw_line_row(f, st);
        xa_dwo_line_rows(tail(fs), vec![al_at(f, 0), al_at(f, 4), al_at(f, 5), al_at(f, 1)], al_wrap((pos + row.len())), cons(row, acc), if st.is_none() {
            cons(vec![al_wrap((pos + 3)), 1, sym("text"), al_at(f, 0)], rel)
        } else {
            rel
        })
    }
}

/// One line program at `.debug_line` offset `base` (the `xa-dw-line` layout): `(bytes . relocs)`.
pub fn xa_dwo_line(fs: Val, paths: Val, base: Val) -> Val {
    let fixed = xa_dwc_bytes(reverse(vec![1, 1, 1, 251, 14, 13, 0, 1, 1, 1, 1, 0, 0, 0, 1, 0, 0, 1, 0]));
    let hrest = concat(fixed, xa_dw_line_files(paths, None));
    let rows = xa_dwo_line_rows(fs, None, al_wrap((al_wrap((base + 10)) + hrest.len())), None, None);
    let prog = xa_dw_join(reverse(head(rows)));
    let after_len = xa_dw_join(vec![xa_dw_u16(4), xa_dw_u32(hrest.len()), hrest, prog]);
    cons(concat(xa_dw_u32(after_len.len()), after_len), tail(rows))
}

/// One `.debug_aranges` set at offset `base` for the CU at `.debug_info` offset `cu-off`: `(bytes . relocs)`.
pub fn xa_dwo_aranges(runs: Val, cu_off: Val, base: Val) -> Val {
    cons(
        xa_dw_aranges(runs, cu_off),
        cons(
            vec![al_wrap((base + 6)), 10, sym("info"), cu_off],
            xa_dwo_aranges_rel(runs, al_wrap((base + 16)), None)
        )
    )
}

/// `.text` relocations of the aranges tuple addresses from offset `pos`.
pub fn xa_dwo_aranges_rel(runs: Val, pos: Val, acc: Val) -> Val {
    if runs.is_none() {
        acc
    } else {
        xa_dwo_aranges_rel(tail(runs), al_wrap((pos + 16)), cons(vec![pos, 1, sym("text"), head(head(runs))], acc))
    }
}

/// Relocations of `.debug_frame` from the builder's `(field-offset . code-offset)` list: each FDE's CIE pointer
/// (into `.debug_frame`) and initial location (into `.text`).
pub fn xa_dwo_frame_rel(locs: Val, acc: Val) -> Val {
    if locs.is_none() {
        acc
    } else {
        let l = head(locs);
        xa_dwo_frame_rel(tail(locs), cons(
            vec![al_wrap((head(l) - 4)), 10, sym("frame"), 0],
            cons(vec![head(l), 1, sym("text"), tail(l)], acc)
        ))
    }
}

/// The DWARF sections of the program CU (`ufs`, `usrcs`, `comp-dir`) and the runtime CU (`rfs`, `rsrcs`,
/// `rt-comp-dir`) with their relocations: `#(info info-rel line line-rel ranges aranges aranges-rel)`.
/// Byte-string half of a `(bytes . relocs)` pair, narrowed for XAO1 unit compilation.
pub fn xa_dwo_bytes(p: Val) -> Val {
    let s = head(p);
    if stringp(s) {
        s
    } else {
        ""
    }
}

pub fn xa_dwo_debug_sections(ufs: Val, usrcs: Val, rfs: Val, rsrcs: Val, comp_dir: Val, rt_comp_dir: Val) -> Val {
    let l1 = xa_dwo_line(ufs, usrcs, 0);
    let l1b = xa_dwo_bytes(l1);
    let l2 = xa_dwo_line(rfs, rsrcs, l1b.len());
    let u_runs = xa_dwo_rel_runs(ufs);
    let r_runs = xa_dwo_rel_runs(rfs);
    let rg1 = xa_dw_ranges(u_runs, None);
    let i1 = xa_dwo_cu_info(ufs, (if usrcs.is_none() { "<unknown>" } else { head(usrcs) }), comp_dir, 0, 0, 0);
    let i1b = xa_dwo_bytes(i1);
    let i2 = xa_dwo_cu_info(rfs, "<alien-runtime>", rt_comp_dir, rg1.len(), l1b.len(), i1b.len());
    let a1 = xa_dwo_aranges(xa_dw_runs(ufs, 0, None, None), 0, 0);
    let a1b = xa_dwo_bytes(a1);
    let a2 = xa_dwo_aranges(xa_dw_runs(rfs, 0, None, None), i1b.len(), a1b.len());
    vec![
        xa_dwo_zero(concat(i1b, xa_dwo_bytes(i2)), append(tail(i1), tail(i2))),
        append(tail(i1), tail(i2)),
        xa_dwo_zero(concat(l1b, xa_dwo_bytes(l2)), append(tail(l1), tail(l2))),
        append(tail(l1), tail(l2)),
        concat(rg1, xa_dw_ranges(r_runs, None)),
        xa_dwo_zero(concat(a1b, xa_dwo_bytes(a2)), append(tail(a1), tail(a2))),
        append(tail(a1), tail(a2))
    ]
}

/// Bytes of `s` with every relocated field zeroed (8 bytes for R_X86_64_64, 4 for R_X86_64_32): the value lives in
/// the RELA addend only, as assemblers write it, so linkers that add the field's contents to the addend agree with
/// those that do not.
pub fn xa_dwo_zero(s: Val, rels: Val) -> Val {
    let m = xa_dwo_field_map(rels, HashMap::new());
    xa_dwo_zero_loop(s, xa_dwc_isort(map_keys(m)), m, 0, None)
}

/// Offset -> field size map of relocations.
pub fn xa_dwo_field_map(rels: Val, m: Val) -> Val {
    if rels.is_none() {
        m
    } else {
        xa_dwo_field_map(tail(rels), map_put(m, nth(0, head(rels)), (if (nth(1, head(rels)) == 1) { 8 } else { 4 })))
    }
}

/// Copy `s` from `pos`, replacing the field at each ascending offset of `offs` with zeros.
pub fn xa_dwo_zero_loop(s: Val, offs: Val, m: Val, pos: Val, acc: Val) -> Val {
    if offs.is_none() {
        xa_dw_join(reverse(cons((&s[pos..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)))
    } else {
        let o = head(offs);
        xa_dwo_zero_loop(s, tail(offs), m, al_wrap((o + m.get(o))), cons(
            xa_dw_zeros(m.get(o)),
            cons((&s[pos..o] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
        ))
    }
}

/// Range-list runs of the records: absolute `.text` offsets, which are relative to the CU base (`.text` + 0).
pub fn xa_dwo_rel_runs(fs: Val) -> Val {
    xa_dw_runs(fs, 0, None, None)
}

/// New index of the object's symbol `i`.
pub fn xa_dwo_sym_index(i: Val) -> Val {
    if (i < 1) {
        i
    } else if (i < 4) {
        al_wrap((i + 1))
    } else {
        al_wrap((i + 6))
    }
}

/// Symbol index of a relocation target key.
pub fn xa_dwo_target_sym(k: Val) -> Val {
    if al_eq(k, sym("text")) {
        2
    } else if al_eq(k, sym("abbrev")) {
        5
    } else if al_eq(k, sym("info")) {
        6
    } else if al_eq(k, sym("line")) {
        7
    } else if al_eq(k, sym("ranges")) {
        8
    } else {
        9
    }
}

/// `.rela` bytes of relocations `(offset type target addend)`, type 1 (64-bit absolute) or 10 (32-bit absolute)
/// written as R_X86_64_64 / R_X86_64_32, or R_AARCH64_ABS64 (257) / R_AARCH64_ABS32 (258) when `a64`.
pub fn xa_dwo_rela(rels: Val, acc: Val, a64: Val) -> Val {
    if rels.is_none() {
        xa_dw_join(reverse(acc))
    } else {
        let r = head(rels);
        let ty = (if al_truthy(&(a64)) { (if (nth(1, r) == 1) { 257 } else { 258 }) } else { nth(1, r) });
        xa_dwo_rela(tail(rels), cons(
            xa_dw_join(
                vec![
                    xa_dw_u64(nth(0, r)),
                    xa_dw_u32(ty),
                    xa_dw_u32(xa_dwo_target_sym(nth(2, r))),
                    xa_dw_u64(nth(3, r))
                ]
            ),
            acc
        ), a64)
    }
}

/// Existing `.rela` bytes with every symbol index renumbered by `xa-dwo-sym-index`.
pub fn xa_dwo_shift_rela(r: Val, off: Val, acc: Val) -> Val {
    if (al_wrap((off + 24)) > r.len()) {
        xa_dw_join(reverse(acc))
    } else {
        let sym_2 = xa_dwo_rd(r, al_wrap((off + 12)), 4);
        xa_dwo_shift_rela(r, al_wrap((off + 24)), cons(
            xa_dw_join(
                vec![
                    (&r[off..al_wrap((off + 12))] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                    xa_dw_u32(xa_dwo_sym_index(sym_2)),
                    (&r[al_wrap((off + 16))..al_wrap((off + 24))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                ]
            ),
            acc
        ))
    }
}

/// Source name for a local `xfn_*` function symbol (nil to keep the name): the record at its address when that
/// record is user code.
pub fn xa_dwo_new_name(s: Val, recs: Val) -> Val {
    if (((al_at(s, 1) & 15) == 2) &&
        ((al_at(s, 1) >> 4) == 0) &&
        al_truthy(&(xa_dw_prefix_p(al_at(s, 0), "xfn")))) {
        let f = recs.get(al_at(s, 4));
        if (al_truthy(&(f)) && al_truthy(&(al_at(f, 3)))) {
            al_at(f, 2)
        } else {
            None
        }
    } else {
        None
    }
}

/// New `.symtab` and `.strtab`: the null symbol, an STT_FILE symbol named `file`, the three section symbols, the
/// five debug section symbols, then the object's other symbols (local `xfn_*` functions renamed). Names are
/// appended to the original `.strtab`.
pub fn xa_dwo_symtab(st: Val, strs: Val, syms: Val, recs: Val, file: Val) -> Val {
    let sec = (|shndx| {
        xa_dw_join(vec![xa_dw_u32(0), xa_dw_u8(3), xa_dw_u8(0), xa_dw_u16(shndx), xa_dw_u64(0), xa_dw_u64(0)])
    });
    let fsym = xa_dw_join(vec![xa_dw_u32(strs.len()), xa_dw_u8(4), xa_dw_u8(0), xa_dw_u16(65521), xa_dw_u64(0), xa_dw_u64(0)]);
    let head_2 = xa_dw_join(
        vec![
            (&st[0..24] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
            fsym,
            (&st[24..96] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
            sec(10),
            sec(11),
            sec(13),
            sec(15),
            sec(18)
        ]
    );
    let spos = al_wrap((al_wrap((strs.len() + file.len())) + 1));
    let rest = xa_dwo_symtab_rest(st, tail(tail(tail(tail(syms)))), 96, recs, spos, None, None);
    cons(concat(head_2, head(rest)), xa_dw_join(vec![strs, xa_dw_cstr(file), tail(rest)]))
}

/// Copy symbol entries from offset `off`, renaming user functions with names appended at `.strtab` offset `spos`.
pub fn xa_dwo_symtab_rest(st: Val, syms: Val, off: Val, recs: Val, spos: Val, parts: Val, names: Val) -> Val {
    if syms.is_none() {
        cons(xa_dw_join(reverse(parts)), xa_dw_join(reverse(names)))
    } else {
        let nn = xa_dwo_new_name(head(syms), recs);
        let ent = (&st[off..al_wrap((off + 24))] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        if nn.is_none() {
            xa_dwo_symtab_rest(st, tail(syms), al_wrap((off + 24)), recs, spos, cons(ent, parts), names)
        } else {
            xa_dwo_symtab_rest(st, tail(syms), al_wrap((off + 24)), recs, al_wrap((al_wrap((spos + nn.len())) + 1)), cons(
                concat(xa_dw_u32(spos), (&ent[4..24] /* approximate: byte-string sub, panics off a UTF-8 boundary */)),
                parts
            ), cons(xa_dw_cstr(nn), names))
        }
    }
}

/// Address -> record map of the function records.
pub fn xa_dwo_rec_map(fs: Val, m: Val) -> Val {
    if fs.is_none() {
        m
    } else {
        xa_dwo_rec_map(tail(fs), map_put(m, al_at(head(fs), 0), head(fs)))
    }
}

/// The original section `h` (named `nm`) as a section record carrying data `d` (nil for SHT_NOBITS).
pub fn xa_dwo_keep(h: Val, nm: Val, d: Val) -> Val {
    xa_dw_sec(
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
}

/// Section records of the rewritten object (`.shstrtab` data filled in by `xa-dwo-assemble`).
pub fn xa_dwo_sections(b: Val, hs: Val, names: Val, dw: Val, frames: Val, frel: Val, symtab: Val, a64: Val) -> Val {
    let h = (|i| {
        nth(i, hs)
    });
    let d = (|i| {
        xa_dwo_sec_data(b, nth(i, hs))
    });
    vec![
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
}

/// Lay the sections out after the original ELF header `ehdr`, put `.bss` right after `.data`, append the section
/// header table and point the header at it.
pub fn xa_dwo_assemble(ehdr: Val, secs0: Val) -> Val {
    let names = xa_dw_shstrtab(secs0, 0, None, None);
    let secs1 = xa_dwo_set_nth(secs0, 8, xa_dw_set_data(nth(8, secs0), head(names)), 0, None);
    let pl = xa_dw_place(secs1, 64, None, None);
    let data = nth(2, tail(pl));
    let bss = nth(3, tail(pl));
    let secs2 = xa_dwo_set_nth(tail(pl), 3, xa_dw_sec(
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
    ), 0, None);
    let endpos = al_wrap((64 + head(pl).len()));
    let pad = xa_dw_pad(endpos, 8);
    let shoff = al_wrap((endpos + pad.len()));
    xa_dw_join(
        vec![
            xa_dw_patch_ehdr_n(ehdr, shoff, secs2.len(), 8),
            head(pl),
            pad,
            xa_dw_shdrs(secs2, tail(names), None)
        ]
    )
}

/// List `xs` with element `n` replaced by `v`.
pub fn xa_dwo_set_nth(xs: Val, n: Val, v: Val, i: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xa_dwo_set_nth(tail(xs), n, v, al_wrap((i + 1)), cons((if (i == n) { v } else { head(xs) }), acc))
    }
}

/// ELF header bytes with e_shoff, e_shnum and e_shstrndx replaced (e_shentsize kept).
pub fn xa_dw_patch_ehdr_n(h: Val, shoff: Val, shnum: Val, shstrndx: Val) -> Val {
    xa_dw_join(
        vec![
            (&h[0..40] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
            xa_dw_u64(shoff),
            (&h[48..60] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
            xa_dw_u16(shnum),
            xa_dw_u16(shstrndx)
        ]
    )
}

/// Add DWARF debug info, CFI and source-named symbols to the x86-64 or AArch64 ELF object `b`. `dbg` is the source
/// description of `xa-dwarf-elf-from-capture`.
// !caps: (!fs-ro !try)
pub fn xa_dwarf_obj_add(b: Val, dbg: Val) -> Val {
    let shoff = xa_dwo_rd(b, 40, 8);
    let hs = xa_dwo_shdrs(b, shoff, 0, xa_dwo_rd(b, 60, 2), None);
    let names = xa_dwo_sec_names(b, hs, al_at(nth(xa_dwo_rd(b, 62, 2), hs), 4), None);
    if (!(al_truthy(&(xa_dwo_layout_ok_p(b, names))))) {
        panic!("{}", "-g: debug info supports the x86-64 and AArch64 ELF objects of the Alien object writer only");
    } else {
        xa_dwo_add_checked(b, hs, dbg, (xa_dwo_rd(b, 18, 2) == 183))
    }
}

/// `xa-dwarf-obj-add` once the layout is known (`a64` for an AArch64 object): function model, CFI, DWARF, symbol
/// table and the rewritten object.
// !caps: (!fs-ro !try)
pub fn xa_dwo_add_checked(b: Val, hs: Val, dbg: Val, a64: Val) -> Val {
    let text = xa_dwo_sec_data(b, nth(1, hs));
    let data = xa_dwo_sec_data(b, nth(2, hs));
    let st = xa_dwo_sec_data(b, nth(6, hs));
    let strs = xa_dwo_sec_data(b, nth(7, hs));
    let syms = xa_dwo_syms(st, strs, 0, None);
    let lmap = xa_dwo_code_labels(syms, HashMap::new());
    let usrcs = nth(1, dbg);
    let rsrcs = nth(2, dbg);
    let sc = xa_dw_scan_sources(usrcs);
    let ctx = vec![
        lmap,
        xa_dwo_fid_names(syms, data, HashMap::new()),
        xa_dw_lam_owners(xa_dwo_sym_names(syms, None), HashMap::new()),
        al_at(sc, 0),
        al_at(sc, 1),
        xa_dw_scan_rt_sources(rsrcs, 1, HashMap::new(), a64),
        al_wrap((rsrcs.len() + 1))
    ];
    let fs = xa_dw_fill_lines(
        xa_dw_fn_records(xa_dwc_isort(map_keys(lmap)), text.len(), ctx, None),
        al_at(sc, 2)
    );
    let fr = xa_dwc_debug_frame(text, 0, xa_dw_cfi_funcs(fs, 0, None), a64);
    let frel = xa_dwo_frame_rel(al_at(fr, 3), None);
    let disp = xa_dw_display(dbg);
    let dw = xa_dwo_debug_sections(xa_dw_filter_user(fs, true, None), al_at(disp, 1), xa_dw_filter_user(fs, None, None), append(al_at(disp, 3), vec!["<alien-runtime>"]), al_at(disp, 0), al_at(disp, 2));
    xa_dwo_assemble((&b[0..64] /* approximate: byte-string sub, panics off a UTF-8 boundary */), xa_dwo_sections(b, hs, None, dw, xa_dwo_zero(al_at(fr, 0), frel), frel, xa_dwo_symtab(st, strs, syms, xa_dwo_rec_map(fs, HashMap::new()), (if (al_at(disp, 1)).is_none() { "<unknown>" } else { head(al_at(disp, 1)) })), a64))
}

/// Options of `xa-compile-air-obj-cli` beyond its own table: the `-g` source description (`--debug-comp-dir <dir>`,
/// repeated `--debug-src <path>`, `--debug-rt <path>` and `--debug-map OLD=NEW`, and `--debug-rt-root <dir>`);
/// anything else is the unknown-option error.
pub fn xa_dwarf_obj_cli_opt(a: Val, rest: Val, opts: Val) -> Val {
    if rest.is_none() {
        panic!("{}", concat("xa-compile-air-obj-cli: unknown option: ", a.to_string()));
    } else if (a == "--debug-comp-dir") {
        xa_obj_cli_parse(tail(rest), map_put(opts, "debug-comp-dir", head(rest)))
    } else if (a == "--debug-src") {
        xa_obj_cli_parse(tail(rest), map_put(opts, "debug-src", cons(head(rest), opts.get("debug-src"))))
    } else if (a == "--debug-rt") {
        xa_obj_cli_parse(tail(rest), map_put(opts, "debug-rt", cons(head(rest), opts.get("debug-rt"))))
    } else if (a == "--debug-rt-root") {
        xa_obj_cli_parse(tail(rest), map_put(opts, "debug-rt-root", head(rest)))
    } else if (a == "--debug-map") {
        let eqp = string_find(head(rest), "=", 0);
        if (eqp <= 0) {
            panic!("{}", concat("xa-compile-air-obj-cli: --debug-map expects OLD=NEW, got: ", head(rest)));
        } else {
            xa_obj_cli_parse(
                tail(rest),
                map_put(opts, "debug-map", cons(
                    cons(
                        (&head(rest)[0..eqp] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                        (&head(rest)[al_wrap((eqp + 1))..head(rest).len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                    ),
                    opts.get("debug-map")
                ))
            )
        }
    } else {
        panic!("{}", concat("xa-compile-air-obj-cli: unknown option: ", a.to_string()));
    }
}

/// After `xa-compile-air-obj-cli` wrote `out-obj`: with a `-g` source description, rewrite the object with debug
/// info (x86-64 and AArch64 Linux targets only). Returns the CLI exit status 0.
// !caps: (!fs !try)
pub fn xa_dwarf_obj_cli_post(opts: Val, out_obj: Val) -> Val {
    if opts.get("debug-comp-dir").is_none() {
        0
    } else if (!((opts.get("target") == "x86-64-linux") || (opts.get("target") == "aarch64-linux"))) {
        panic!("{}", concat("-g: debug info is not supported for --target ", opts.get("target").to_string(), " yet"));
    } else {
        let obj = xa_dwarf_obj_add(read_file(out_obj), vec![
            opts.get("debug-comp-dir"),
            reverse(opts.get("debug-src")),
            reverse(opts.get("debug-rt")),
            reverse(opts.get("debug-map")),
            opts.get("debug-rt-root")
        ]);
        write_file(out_obj, obj);
        0
    }
}

