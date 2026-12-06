% [Alien pure view (erlang) | 42 fns, 0 structs | 3 effectful]
-module(alien_mod).
-export([xa_dwo_rd/3, xa_dwo_rd_loop/4, xa_dwo_cstr_at/2, xa_dwo_shdr/3, xa_dwo_shdrs/5, xa_dwo_sec_data/2, xa_dwo_sec_names/4, xa_dwo_layout_ok_p/2, xa_dwo_syms/4, xa_dwo_code_labels/2, xa_dwo_fid_names/3, xa_dwo_sym_names/2, xa_dwo_dies/4, xa_dwo_cu_info/6, xa_dwo_line_rows/5, xa_dwo_line/3, xa_dwo_aranges/3, xa_dwo_aranges_rel/3, xa_dwo_frame_rel/2, xa_dwo_bytes/1, xa_dwo_debug_sections/6, xa_dwo_zero/2, xa_dwo_field_map/2, xa_dwo_zero_loop/5, xa_dwo_rel_runs/1, xa_dwo_sym_index/1, xa_dwo_target_sym/1, xa_dwo_rela/3, xa_dwo_shift_rela/3, xa_dwo_new_name/2, xa_dwo_symtab/5, xa_dwo_symtab_rest/7, xa_dwo_rec_map/2, xa_dwo_keep/3, xa_dwo_sections/8, xa_dwo_assemble/2, xa_dwo_set_nth/5, xa_dw_patch_ehdr_n/4, xa_dwarf_obj_add/2, xa_dwo_add_checked/4, xa_dwarf_obj_cli_opt/3, xa_dwarf_obj_cli_post/2]).

%% Unsigned little-endian integer of `n` bytes at `off`.
xa_dwo_rd(B, Off, N) ->
    xa_dwo_rd_loop(B, Off, al_wrap((N - 1)), 0).

%% Accumulate bytes from the most significant one down.
xa_dwo_rd_loop(B, Off, K, Acc) ->
    case (K < 0) of
        true -> Acc;
        false ->
            xa_dwo_rd_loop(
                B,
                Off,
                al_wrap((K - 1)),
                al_wrap((al_wrap((Acc * 256)) + al_at(B, al_wrap((Off + K)))))
            )
    end.

%% NUL-terminated string of `b` at `off`.
xa_dwo_cstr_at(B, Off) ->
    E = string_find(B, bytes_byte(0), Off),
    al_sub(B, Off, case (E < 0) of
    true -> al_len(B);
    false -> E
end).

%% Section header `i` as `#(name type flags addr off size link info align entsize)` (name is the shstrtab offset).
xa_dwo_shdr(B, Shoff, I) ->
    H = al_wrap((Shoff + al_wrap((I * 64)))),
    al_vec([
        xa_dwo_rd(B, H, 4),
        xa_dwo_rd(B, al_wrap((H + 4)), 4),
        xa_dwo_rd(B, al_wrap((H + 8)), 8),
        xa_dwo_rd(B, al_wrap((H + 16)), 8),
        xa_dwo_rd(B, al_wrap((H + 24)), 8),
        xa_dwo_rd(B, al_wrap((H + 32)), 8),
        xa_dwo_rd(B, al_wrap((H + 40)), 4),
        xa_dwo_rd(B, al_wrap((H + 44)), 4),
        xa_dwo_rd(B, al_wrap((H + 48)), 8),
        xa_dwo_rd(B, al_wrap((H + 56)), 8)
    ]).

%% All section headers of the object, in index order.
xa_dwo_shdrs(B, Shoff, I, N, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false -> xa_dwo_shdrs(B, Shoff, al_wrap((I + 1)), N, al_cons(xa_dwo_shdr(B, Shoff, I), Acc))
    end.

%% Contents of a section header record ("" for SHT_NOBITS).
xa_dwo_sec_data(B, H) ->
    case (al_at(H, 1) =:= 8) of
        true -> "";
        false -> al_sub(B, al_at(H, 4), al_wrap((al_at(H, 4) + al_at(H, 5))))
    end.

%% Names of the sections, resolved through `.shstrtab`.
xa_dwo_sec_names(B, Hs, Stroff, Acc) ->
    case (Hs =:= nil orelse Hs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_dwo_sec_names(
                B,
                al_cdr(Hs),
                Stroff,
                al_cons(xa_dwo_cstr_at(B, al_wrap((Stroff + al_at(al_car(Hs), 0)))), Acc)
            )
    end.

%% True when the object has exactly the ten-section layout the Alien object writer emits for x86-64 (EM_X86_64) and
%% AArch64 (EM_AARCH64).
xa_dwo_layout_ok_p(B, Names) ->
    case (al_len(B) >= 64) of
        true ->
            case al_truthy(string_eq_at(B, 0, (bytes_byte(127) ++ "ELF"))) of
                true ->
                    ((xa_dwo_rd(B, 16, 2) =:= 1) andalso
                        ((xa_dwo_rd(B, 18, 2) =:= 62) orelse (xa_dwo_rd(B, 18, 2) =:= 183)) andalso
                        (Names =:= [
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
                        ]));
                false -> nil
            end;
        false -> nil
    end.

%% Symbols of `.symtab` as `#(name info other shndx value size)` records, in index order.
xa_dwo_syms(St, Strs, Off, Acc) ->
    case (al_wrap((Off + 24)) > al_len(St)) of
        true -> lists:reverse(Acc);
        false ->
            xa_dwo_syms(
                St,
                Strs,
                al_wrap((Off + 24)),
                al_cons(al_vec([
                    xa_dwo_cstr_at(Strs, xa_dwo_rd(St, Off, 4)),
                    al_at(St, al_wrap((Off + 4))),
                    al_at(St, al_wrap((Off + 5))),
                    xa_dwo_rd(St, al_wrap((Off + 6)), 2),
                    xa_dwo_rd(St, al_wrap((Off + 8)), 8),
                    xa_dwo_rd(St, al_wrap((Off + 16)), 8)
                ]), Acc)
            )
    end.

%% Address -> labels map of the `.text` function symbols (jump-table landing and dot labels excluded).
xa_dwo_code_labels(Syms, M) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> M;
        false ->
            S = al_car(Syms),
            xa_dwo_code_labels(
                al_cdr(Syms),
                case (((al_at(S, 1) band 15) =:= 2) andalso
                    (al_at(S, 3) =:= 1) andalso
                    al_truthy(xa_dw_fn_label_p(al_at(S, 0)))) of
                    true -> al_put(M, al_at(S, 4), al_cons(al_at(S, 0), maps:get(al_at(S, 4), M, nil)));
                    false -> M
                end
            )
    end.

%% fid -> source name map from the `xen_<fid>` name strings in `.data`.
xa_dwo_fid_names(Syms, Data, M) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> M;
        false ->
            S = al_car(Syms),
            Fid = case ((al_at(S, 3) =:= 2) andalso al_truthy(xa_dw_prefix_p(al_at(S, 0), "xen_"))) of
                true -> xa_dw_digits(al_at(S, 0), 4);
                false -> nil
            end,
            xa_dwo_fid_names(
                al_cdr(Syms),
                Data,
                case (al_truthy(Fid) andalso (al_at(S, 4) < al_len(Data))) of
                    true -> al_put(M, Fid, xa_dwo_cstr_at(Data, al_at(S, 4)));
                    false -> M
                end
            )
    end.

%% Names of all symbols, for the lambda-owner scan.
xa_dwo_sym_names(Syms, Acc) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> Acc;
        false -> xa_dwo_sym_names(al_cdr(Syms), al_cons(al_at(al_car(Syms), 0), Acc))
    end.

%% Subprogram DIEs of the records from DIE offset `pos`: `(bytes-list . relocs)` with a `.text` relocation on every
%% low_pc.
xa_dwo_dies(Fs, Pos, Parts, Rel) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> al_cons(lists:reverse(Parts), Rel);
        false ->
            F = al_car(Fs),
            Die = xa_dw_subprogram_die(F),
            Lp = al_wrap((al_wrap((2 + al_len(al_at(F, 2)))) + case (al_at(F, 5) > 0) of
    true -> al_wrap((al_len(xa_dw_uleb(al_at(F, 4))) + al_len(xa_dw_uleb(al_at(F, 5)))));
    false -> 0
end)),
            xa_dwo_dies(
                al_cdr(Fs),
                al_wrap((Pos + al_len(Die))),
                al_cons(Die, Parts),
                al_cons([al_wrap((Pos + Lp)), 1, text, al_at(F, 0)], Rel)
            )
    end.

%% One compile unit at `.debug_info` offset `base`: `(bytes . relocs)`, with relocations for the abbreviation offset,
%% the CU base address, the range list and the line program.
xa_dwo_cu_info(Fs, Name, CompDir, RangesOff, LineOff, Base) ->
    Pre = xa_dw_join(
        [
            xa_dw_u8(1),
            xa_dw_cstr(xa_dw_producer()),
            xa_dw_u16(xa_dw_lang()),
            xa_dw_cstr(Name),
            xa_dw_cstr(CompDir)
        ]
    ),
    Lowpc = al_wrap((al_wrap((Base + 11)) + al_len(Pre))),
    Cu = xa_dw_join([Pre, xa_dw_u64(0), xa_dw_u32(RangesOff), xa_dw_u32(LineOff)]),
    Dies = xa_dwo_dies(Fs, al_wrap((al_wrap((Base + 11)) + al_len(Cu))), nil, nil),
    Body = xa_dw_join(al_cons(Cu, (al_car(Dies) ++ [xa_dw_u8(0)]))),
    Hdr = xa_dw_join([xa_dw_u16(4), xa_dw_u32(0), xa_dw_u8(8)]),
    al_cons(xa_dw_join([xa_dw_u32(al_wrap((al_len(Hdr) + al_len(Body)))), Hdr, Body]), ([
    [al_wrap((Base + 6)), 10, abbrev, 0],
    [Lowpc, 1, text, 0],
    [al_wrap((Lowpc + 8)), 10, ranges, RangesOff],
    [al_wrap((Lowpc + 12)), 10, line, LineOff]
] ++ al_cdr(Dies))).

%% Line-program rows with relocations: like `xa-dw-line-rows`, tracking the byte position `pos` so every sequence
%% start's address operand gets a `.text` relocation. Returns `(reversed-parts . relocs)`.
xa_dwo_line_rows(Fs, St, Pos, Acc, Rel) ->
    case ((Fs =:= nil orelse Fs =:= []) andalso (St =:= nil orelse St =:= [])) of
        true -> al_cons(Acc, Rel);
        false -> case ((Fs =:= nil orelse Fs =:= []) orelse
            (al_at(al_car(Fs), 5) =:= 0) orelse
            ((is_list(St) andalso St =/= []) andalso (not (al_nth(3, St) =:= al_at(al_car(Fs), 0))))) of
            true -> case (St =:= nil orelse St =:= []) of
                true -> xa_dwo_line_rows(al_cdr(Fs), nil, Pos, Acc, Rel);
                false ->
                    C = xa_dw_line_close(St),
                    xa_dwo_line_rows(Fs, nil, al_wrap((Pos + al_len(C))), al_cons(C, Acc), Rel)
            end;
            false -> F = al_car(Fs),
            Row = xa_dw_line_row(F, St),
            xa_dwo_line_rows(
                al_cdr(Fs),
                [al_at(F, 0), al_at(F, 4), al_at(F, 5), al_at(F, 1)],
                al_wrap((Pos + al_len(Row))),
                al_cons(Row, Acc),
                case (St =:= nil orelse St =:= []) of
                    true -> al_cons([al_wrap((Pos + 3)), 1, text, al_at(F, 0)], Rel);
                    false -> Rel
                end
            )
        end
    end.

%% One line program at `.debug_line` offset `base` (the `xa-dw-line` layout): `(bytes . relocs)`.
xa_dwo_line(Fs, Paths, Base) ->
    Fixed = xa_dwc_bytes(lists:reverse([1, 1, 1, 251, 14, 13, 0, 1, 1, 1, 1, 0, 0, 0, 1, 0, 0, 1, 0])),
    Hrest = (Fixed ++ xa_dw_line_files(Paths, nil)),
    Rows = xa_dwo_line_rows(Fs, nil, al_wrap((al_wrap((Base + 10)) + al_len(Hrest))), nil, nil),
    Prog = xa_dw_join(lists:reverse(al_car(Rows))),
    AfterLen = xa_dw_join([xa_dw_u16(4), xa_dw_u32(al_len(Hrest)), Hrest, Prog]),
    al_cons((xa_dw_u32(al_len(AfterLen)) ++ AfterLen), al_cdr(Rows)).

%% One `.debug_aranges` set at offset `base` for the CU at `.debug_info` offset `cu-off`: `(bytes . relocs)`.
xa_dwo_aranges(Runs, CuOff, Base) ->
    [xa_dw_aranges(Runs, CuOff) | al_cons([al_wrap((Base + 6)), 10, info, CuOff], xa_dwo_aranges_rel(Runs, al_wrap((Base + 16)), nil))].

%% `.text` relocations of the aranges tuple addresses from offset `pos`.
xa_dwo_aranges_rel(Runs, Pos, Acc) ->
    case (Runs =:= nil orelse Runs =:= []) of
        true -> Acc;
        false ->
            xa_dwo_aranges_rel(
                al_cdr(Runs),
                al_wrap((Pos + 16)),
                al_cons([Pos, 1, text, al_car(al_car(Runs))], Acc)
            )
    end.

%% Relocations of `.debug_frame` from the builder's `(field-offset . code-offset)` list: each FDE's CIE pointer
%% (into `.debug_frame`) and initial location (into `.text`).
xa_dwo_frame_rel(Locs, Acc) ->
    case (Locs =:= nil orelse Locs =:= []) of
        true -> Acc;
        false ->
            L = al_car(Locs),
            xa_dwo_frame_rel(
                al_cdr(Locs),
                [[al_wrap((al_car(L) - 4)), 10, frame, 0] | al_cons([al_car(L), 1, text, al_cdr(L)], Acc)]
            )
    end.

%% The DWARF sections of the program CU (`ufs`, `usrcs`, `comp-dir`) and the runtime CU (`rfs`, `rsrcs`,
%% `rt-comp-dir`) with their relocations: `#(info info-rel line line-rel ranges aranges aranges-rel)`.
%% Byte-string half of a `(bytes . relocs)` pair, narrowed for XAO1 unit compilation.
xa_dwo_bytes(P) ->
    S = al_car(P),
    case is_list(S) of
        true -> S;
        false -> ""
    end.

xa_dwo_debug_sections(Ufs, Usrcs, Rfs, Rsrcs, CompDir, RtCompDir) ->
    L1 = xa_dwo_line(Ufs, Usrcs, 0),
    L1b = xa_dwo_bytes(L1),
    L2 = xa_dwo_line(Rfs, Rsrcs, al_len(L1b)),
    URuns = xa_dwo_rel_runs(Ufs),
    RRuns = xa_dwo_rel_runs(Rfs),
    Rg1 = xa_dw_ranges(URuns, nil),
    I1 = xa_dwo_cu_info(
        Ufs,
        case (Usrcs =:= nil orelse Usrcs =:= []) of
            true -> "<unknown>";
            false -> al_car(Usrcs)
        end,
        CompDir,
        0,
        0,
        0
    ),
    I1b = xa_dwo_bytes(I1),
    I2 = xa_dwo_cu_info(Rfs, "<alien-runtime>", RtCompDir, al_len(Rg1), al_len(L1b), al_len(I1b)),
    A1 = xa_dwo_aranges(xa_dw_runs(Ufs, 0, nil, nil), 0, 0),
    A1b = xa_dwo_bytes(A1),
    A2 = xa_dwo_aranges(xa_dw_runs(Rfs, 0, nil, nil), al_len(I1b), al_len(A1b)),
    al_vec([
        xa_dwo_zero((I1b ++ xa_dwo_bytes(I2)), (al_cdr(I1) ++ al_cdr(I2))),
        (al_cdr(I1) ++ al_cdr(I2)),
        xa_dwo_zero((L1b ++ xa_dwo_bytes(L2)), (al_cdr(L1) ++ al_cdr(L2))),
        (al_cdr(L1) ++ al_cdr(L2)),
        (Rg1 ++ xa_dw_ranges(RRuns, nil)),
        xa_dwo_zero((A1b ++ xa_dwo_bytes(A2)), (al_cdr(A1) ++ al_cdr(A2))),
        (al_cdr(A1) ++ al_cdr(A2))
    ]).

%% Bytes of `s` with every relocated field zeroed (8 bytes for R_X86_64_64, 4 for R_X86_64_32): the value lives in
%% the RELA addend only, as assemblers write it, so linkers that add the field's contents to the addend agree with
%% those that do not.
xa_dwo_zero(S, Rels) ->
    M = xa_dwo_field_map(Rels, #{}),
    xa_dwo_zero_loop(S, xa_dwc_isort(maps:keys(M)), M, 0, nil).

%% Offset -> field size map of relocations.
xa_dwo_field_map(Rels, M) ->
    case (Rels =:= nil orelse Rels =:= []) of
        true -> M;
        false ->
            xa_dwo_field_map(
                al_cdr(Rels),
                al_put(M, al_nth(0, al_car(Rels)), case (al_nth(1, al_car(Rels)) =:= 1) of
                    true -> 8;
                    false -> 4
                end)
            )
    end.

%% Copy `s` from `pos`, replacing the field at each ascending offset of `offs` with zeros.
xa_dwo_zero_loop(S, Offs, M, Pos, Acc) ->
    case (Offs =:= nil orelse Offs =:= []) of
        true -> xa_dw_join(lists:reverse(al_cons(al_sub(S, Pos, al_len(S)), Acc)));
        false ->
            O = al_car(Offs),
            xa_dwo_zero_loop(
                S,
                al_cdr(Offs),
                M,
                al_wrap((O + maps:get(O, M, nil))),
                [xa_dw_zeros(maps:get(O, M, nil)) | al_cons(al_sub(S, Pos, O), Acc)]
            )
    end.

%% Range-list runs of the records: absolute `.text` offsets, which are relative to the CU base (`.text` + 0).
xa_dwo_rel_runs(Fs) ->
    xa_dw_runs(Fs, 0, nil, nil).

%% New index of the object's symbol `i`.
xa_dwo_sym_index(I) ->
    case (I < 1) of
        true -> I;
        false -> case (I < 4) of
            true -> al_wrap((I + 1));
            false -> al_wrap((I + 6))
        end
    end.

%% Symbol index of a relocation target key.
xa_dwo_target_sym(K) ->
    case (K =:= text) of
        true -> 2;
        false -> case (K =:= abbrev) of
            true -> 5;
            false -> case (K =:= info) of
                true -> 6;
                false -> case (K =:= line) of
                    true -> 7;
                    false -> case (K =:= ranges) of
                        true -> 8;
                        false -> 9
                    end
                end
            end
        end
    end.

%% `.rela` bytes of relocations `(offset type target addend)`, type 1 (64-bit absolute) or 10 (32-bit absolute)
%% written as R_X86_64_64 / R_X86_64_32, or R_AARCH64_ABS64 (257) / R_AARCH64_ABS32 (258) when `a64`.
xa_dwo_rela(Rels, Acc, A64) ->
    case (Rels =:= nil orelse Rels =:= []) of
        true -> xa_dw_join(lists:reverse(Acc));
        false ->
            R = al_car(Rels),
            Ty = case al_truthy(A64) of
                true ->
                    case (al_nth(1, R) =:= 1) of
                        true -> 257;
                        false -> 258
                    end;
                false -> al_nth(1, R)
            end,
            xa_dwo_rela(
                al_cdr(Rels),
                al_cons(xa_dw_join(
                    [
                        xa_dw_u64(al_nth(0, R)),
                        xa_dw_u32(Ty),
                        xa_dw_u32(xa_dwo_target_sym(al_nth(2, R))),
                        xa_dw_u64(al_nth(3, R))
                    ]
                ), Acc),
                A64
            )
    end.

%% Existing `.rela` bytes with every symbol index renumbered by `xa-dwo-sym-index`.
xa_dwo_shift_rela(R, Off, Acc) ->
    case (al_wrap((Off + 24)) > al_len(R)) of
        true -> xa_dw_join(lists:reverse(Acc));
        false ->
            Sym = xa_dwo_rd(R, al_wrap((Off + 12)), 4),
            xa_dwo_shift_rela(
                R,
                al_wrap((Off + 24)),
                al_cons(xa_dw_join(
                    [
                        al_sub(R, Off, al_wrap((Off + 12))),
                        xa_dw_u32(xa_dwo_sym_index(Sym)),
                        al_sub(R, al_wrap((Off + 16)), al_wrap((Off + 24)))
                    ]
                ), Acc)
            )
    end.

%% Source name for a local `xfn_*` function symbol (nil to keep the name): the record at its address when that
%% record is user code.
xa_dwo_new_name(S, Recs) ->
    case (((al_at(S, 1) band 15) =:= 2) andalso
        ((al_at(S, 1) bsr 4) =:= 0) andalso
        al_truthy(xa_dw_prefix_p(al_at(S, 0), "xfn"))) of
        true ->
            F = maps:get(al_at(S, 4), Recs, nil),
            case (al_truthy(F) andalso al_truthy(al_at(F, 3))) of
                true -> al_at(F, 2);
                false -> nil
            end;
        false -> nil
    end.

%% New `.symtab` and `.strtab`: the null symbol, an STT_FILE symbol named `file`, the three section symbols, the
%% five debug section symbols, then the object's other symbols (local `xfn_*` functions renamed). Names are
%% appended to the original `.strtab`.
xa_dwo_symtab(St, Strs, Syms, Recs, File) ->
    Sec = fun(Shndx) -> xa_dw_join([xa_dw_u32(0), xa_dw_u8(3), xa_dw_u8(0), xa_dw_u16(Shndx), xa_dw_u64(0), xa_dw_u64(0)]) end,
    Fsym = xa_dw_join([xa_dw_u32(al_len(Strs)), xa_dw_u8(4), xa_dw_u8(0), xa_dw_u16(65521), xa_dw_u64(0), xa_dw_u64(0)]),
    Head = xa_dw_join([al_sub(St, 0, 24), Fsym, al_sub(St, 24, 96), Sec(10), Sec(11), Sec(13), Sec(15), Sec(18)]),
    Spos = al_wrap((al_wrap((al_len(Strs) + al_len(File))) + 1)),
    Rest = xa_dwo_symtab_rest(St, al_cdr(al_cdr(al_cdr(al_cdr(Syms)))), 96, Recs, Spos, nil, nil),
    al_cons((Head ++ al_car(Rest)), xa_dw_join([Strs, xa_dw_cstr(File), al_cdr(Rest)])).

%% Copy symbol entries from offset `off`, renaming user functions with names appended at `.strtab` offset `spos`.
xa_dwo_symtab_rest(St, Syms, Off, Recs, Spos, Parts, Names) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> al_cons(xa_dw_join(lists:reverse(Parts)), xa_dw_join(lists:reverse(Names)));
        false ->
            Nn = xa_dwo_new_name(al_car(Syms), Recs),
            Ent = al_sub(St, Off, al_wrap((Off + 24))),
            case (Nn =:= nil orelse Nn =:= []) of
                true -> xa_dwo_symtab_rest(St, al_cdr(Syms), al_wrap((Off + 24)), Recs, Spos, al_cons(Ent, Parts), Names);
                false ->
                    xa_dwo_symtab_rest(
                        St,
                        al_cdr(Syms),
                        al_wrap((Off + 24)),
                        Recs,
                        al_wrap((al_wrap((Spos + al_len(Nn))) + 1)),
                        al_cons((xa_dw_u32(Spos) ++ al_sub(Ent, 4, 24)), Parts),
                        al_cons(xa_dw_cstr(Nn), Names)
                    )
            end
    end.

%% Address -> record map of the function records.
xa_dwo_rec_map(Fs, M) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> M;
        false -> xa_dwo_rec_map(al_cdr(Fs), al_put(M, al_at(al_car(Fs), 0), al_car(Fs)))
    end.

%% The original section `h` (named `nm`) as a section record carrying data `d` (nil for SHT_NOBITS).
xa_dwo_keep(H, Nm, D) ->
    xa_dw_sec(
        Nm,
        al_at(H, 1),
        al_at(H, 2),
        al_at(H, 3),
        0,
        al_at(H, 5),
        al_at(H, 6),
        al_at(H, 7),
        al_at(H, 8),
        al_at(H, 9),
        D
    ).

%% Section records of the rewritten object (`.shstrtab` data filled in by `xa-dwo-assemble`).
xa_dwo_sections(B, Hs, Names, Dw, Frames, Frel, Symtab, A64) ->
    H = fun(I) -> al_nth(I, Hs) end,
    D = fun(I_1) -> xa_dwo_sec_data(B, al_nth(I_1, Hs)) end,
    [
        xa_dw_sec("", 0, 0, 0, 0, 0, 0, 0, 0, 0, nil),
        xa_dwo_keep(H(1), ".text", D(1)),
        xa_dwo_keep(H(2), ".data", D(2)),
        xa_dwo_keep(H(3), ".bss", nil),
        xa_dwo_keep(H(4), ".rela.text", xa_dwo_shift_rela(D(4), 0, nil)),
        xa_dwo_keep(H(5), ".rela.data", xa_dwo_shift_rela(D(5), 0, nil)),
        xa_dw_sec(".symtab", 2, 0, 0, 0, 0, 7, al_wrap((al_at(H(6), 7) + 6)), 8, 24, al_car(Symtab)),
        xa_dw_sec(".strtab", 3, 0, 0, 0, 0, 0, 0, 1, 0, al_cdr(Symtab)),
        xa_dw_sec(".shstrtab", 3, 0, 0, 0, 0, 0, 0, 1, 0, ""),
        xa_dwo_keep(H(9), ".note.GNU-stack", ""),
        xa_dw_sec(".debug_abbrev", 1, 0, 0, 0, 0, 0, 0, 1, 0, xa_dw_abbrev()),
        xa_dw_sec(".debug_info", 1, 0, 0, 0, 0, 0, 0, 1, 0, al_at(Dw, 0)),
        xa_dw_sec(".rela.debug_info", 4, 64, 0, 0, 0, 6, 11, 8, 24, xa_dwo_rela(al_at(Dw, 1), nil, A64)),
        xa_dw_sec(".debug_line", 1, 0, 0, 0, 0, 0, 0, 1, 0, al_at(Dw, 2)),
        xa_dw_sec(".rela.debug_line", 4, 64, 0, 0, 0, 6, 13, 8, 24, xa_dwo_rela(al_at(Dw, 3), nil, A64)),
        xa_dw_sec(".debug_ranges", 1, 0, 0, 0, 0, 0, 0, 1, 0, al_at(Dw, 4)),
        xa_dw_sec(".debug_aranges", 1, 0, 0, 0, 0, 0, 0, 1, 0, al_at(Dw, 5)),
        xa_dw_sec(".rela.debug_aranges", 4, 64, 0, 0, 0, 6, 16, 8, 24, xa_dwo_rela(al_at(Dw, 6), nil, A64)),
        xa_dw_sec(".debug_frame", 1, 0, 0, 0, 0, 0, 0, 8, 0, Frames),
        xa_dw_sec(".rela.debug_frame", 4, 64, 0, 0, 0, 6, 18, 8, 24, xa_dwo_rela(Frel, nil, A64))
    ].

%% Lay the sections out after the original ELF header `ehdr`, put `.bss` right after `.data`, append the section
%% header table and point the header at it.
xa_dwo_assemble(Ehdr, Secs0) ->
    Names = xa_dw_shstrtab(Secs0, 0, nil, nil),
    Secs1 = xa_dwo_set_nth(Secs0, 8, xa_dw_set_data(al_nth(8, Secs0), al_car(Names)), 0, nil),
    Pl = xa_dw_place(Secs1, 64, nil, nil),
    Data = al_nth(2, al_cdr(Pl)),
    Bss = al_nth(3, al_cdr(Pl)),
    Secs2 = xa_dwo_set_nth(
        al_cdr(Pl),
        3,
        xa_dw_sec(
            al_at(Bss, 0),
            al_at(Bss, 1),
            al_at(Bss, 2),
            al_at(Bss, 3),
            al_wrap((al_at(Data, 4) + al_at(Data, 5))),
            al_at(Bss, 5),
            al_at(Bss, 6),
            al_at(Bss, 7),
            al_at(Bss, 8),
            al_at(Bss, 9),
            nil
        ),
        0,
        nil
    ),
    Endpos = al_wrap((64 + al_len(al_car(Pl)))),
    Pad = xa_dw_pad(Endpos, 8),
    Shoff = al_wrap((Endpos + al_len(Pad))),
    xa_dw_join(
        [
            xa_dw_patch_ehdr_n(Ehdr, Shoff, al_len(Secs2), 8),
            al_car(Pl),
            Pad,
            xa_dw_shdrs(Secs2, al_cdr(Names), nil)
        ]
    ).

%% List `xs` with element `n` replaced by `v`.
xa_dwo_set_nth(Xs, N, V, I, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_dwo_set_nth(
                al_cdr(Xs),
                N,
                V,
                al_wrap((I + 1)),
                al_cons(case (I =:= N) of
                    true -> V;
                    false -> al_car(Xs)
                end, Acc)
            )
    end.

%% ELF header bytes with e_shoff, e_shnum and e_shstrndx replaced (e_shentsize kept).
xa_dw_patch_ehdr_n(H, Shoff, Shnum, Shstrndx) ->
    xa_dw_join([al_sub(H, 0, 40), xa_dw_u64(Shoff), al_sub(H, 48, 60), xa_dw_u16(Shnum), xa_dw_u16(Shstrndx)]).

%% Add DWARF debug info, CFI and source-named symbols to the x86-64 or AArch64 ELF object `b`. `dbg` is the source
%% description of `xa-dwarf-elf-from-capture`.
% !caps: (!fs-ro !try)
xa_dwarf_obj_add(B, Dbg) ->
    Shoff = xa_dwo_rd(B, 40, 8),
    Hs = xa_dwo_shdrs(B, Shoff, 0, xa_dwo_rd(B, 60, 2), nil),
    Names = xa_dwo_sec_names(B, Hs, al_at(al_nth(xa_dwo_rd(B, 62, 2), Hs), 4), nil),
    case (not al_truthy(xa_dwo_layout_ok_p(B, Names))) of
        true -> error("-g: debug info supports the x86-64 and AArch64 ELF objects of the Alien object writer only");
        false -> xa_dwo_add_checked(B, Hs, Dbg, (xa_dwo_rd(B, 18, 2) =:= 183))
    end.

%% `xa-dwarf-obj-add` once the layout is known (`a64` for an AArch64 object): function model, CFI, DWARF, symbol
%% table and the rewritten object.
% !caps: (!fs-ro !try)
xa_dwo_add_checked(B, Hs, Dbg, A64) ->
    Text = xa_dwo_sec_data(B, al_nth(1, Hs)),
    Data = xa_dwo_sec_data(B, al_nth(2, Hs)),
    St = xa_dwo_sec_data(B, al_nth(6, Hs)),
    Strs = xa_dwo_sec_data(B, al_nth(7, Hs)),
    Syms = xa_dwo_syms(St, Strs, 0, nil),
    Lmap = xa_dwo_code_labels(Syms, #{}),
    Usrcs = al_nth(1, Dbg),
    Rsrcs = al_nth(2, Dbg),
    Sc = xa_dw_scan_sources(Usrcs),
    Ctx = al_vec([
        Lmap,
        xa_dwo_fid_names(Syms, Data, #{}),
        xa_dw_lam_owners(xa_dwo_sym_names(Syms, nil), #{}),
        al_at(Sc, 0),
        al_at(Sc, 1),
        xa_dw_scan_rt_sources(Rsrcs, 1, #{}, A64),
        al_wrap((al_len(Rsrcs) + 1))
    ]),
    Fs = xa_dw_fill_lines(
        xa_dw_fn_records(xa_dwc_isort(maps:keys(Lmap)), al_len(Text), Ctx, nil),
        al_at(Sc, 2)
    ),
    Fr = xa_dwc_debug_frame(Text, 0, xa_dw_cfi_funcs(Fs, 0, nil), A64),
    Frel = xa_dwo_frame_rel(al_at(Fr, 3), nil),
    Disp = xa_dw_display(Dbg),
    Dw = xa_dwo_debug_sections(
        xa_dw_filter_user(Fs, true, nil),
        al_at(Disp, 1),
        xa_dw_filter_user(Fs, nil, nil),
        (al_at(Disp, 3) ++ ["<alien-runtime>"]),
        al_at(Disp, 0),
        al_at(Disp, 2)
    ),
    xa_dwo_assemble(
        al_sub(B, 0, 64),
        xa_dwo_sections(
            B,
            Hs,
            nil,
            Dw,
            xa_dwo_zero(al_at(Fr, 0), Frel),
            Frel,
            xa_dwo_symtab(
                St,
                Strs,
                Syms,
                xa_dwo_rec_map(Fs, #{}),
                case al_null(al_at(Disp, 1)) of
                    true -> "<unknown>";
                    false -> al_car(al_at(Disp, 1))
                end
            ),
            A64
        )
    ).

%% Options of `xa-compile-air-obj-cli` beyond its own table: the `-g` source description (`--debug-comp-dir <dir>`,
%% repeated `--debug-src <path>`, `--debug-rt <path>` and `--debug-map OLD=NEW`, and `--debug-rt-root <dir>`);
%% anything else is the unknown-option error.
xa_dwarf_obj_cli_opt(A, Rest, Opts) ->
    case (Rest =:= nil orelse Rest =:= []) of
        true -> error(("xa-compile-air-obj-cli: unknown option: " ++ al_str(A)));
        false -> case (A =:= "--debug-comp-dir") of
            true -> xa_obj_cli_parse(al_cdr(Rest), al_put(Opts, "debug-comp-dir", al_car(Rest)));
            false -> case (A =:= "--debug-src") of
                true -> xa_obj_cli_parse(
                    al_cdr(Rest),
                    al_put(Opts, "debug-src", al_cons(al_car(Rest), maps:get("debug-src", Opts, nil)))
                );
                false -> case (A =:= "--debug-rt") of
                    true -> xa_obj_cli_parse(
                        al_cdr(Rest),
                        al_put(Opts, "debug-rt", al_cons(al_car(Rest), maps:get("debug-rt", Opts, nil)))
                    );
                    false -> case (A =:= "--debug-rt-root") of
                        true -> xa_obj_cli_parse(al_cdr(Rest), al_put(Opts, "debug-rt-root", al_car(Rest)));
                        false -> case (A =:= "--debug-map") of
                            true -> Eqp = string_find(al_car(Rest), "=", 0),
                            case (Eqp =< 0) of
                                true -> error(("xa-compile-air-obj-cli: --debug-map expects OLD=NEW, got: " ++ al_car(Rest)));
                                false ->
                                    xa_obj_cli_parse(
                                        al_cdr(Rest),
                                        al_put(Opts, "debug-map", al_cons(al_cons(al_sub(al_car(Rest), 0, Eqp), al_sub(al_car(Rest), al_wrap((Eqp + 1)), al_len(al_car(Rest)))), maps:get("debug-map", Opts, nil)))
                                    )
                            end;
                            false -> error(("xa-compile-air-obj-cli: unknown option: " ++ al_str(A)))
                        end
                    end
                end
            end
        end
    end.

%% After `xa-compile-air-obj-cli` wrote `out-obj`: with a `-g` source description, rewrite the object with debug
%% info (x86-64 and AArch64 Linux targets only). Returns the CLI exit status 0.
% !caps: (!fs !try)
xa_dwarf_obj_cli_post(Opts, OutObj) ->
    case al_null(maps:get("debug-comp-dir", Opts, nil)) of
        true -> 0;
        false -> case (not ((maps:get("target", Opts, nil) =:= "x86-64-linux") orelse
            (maps:get("target", Opts, nil) =:= "aarch64-linux"))) of
            true -> error(("-g: debug info is not supported for --target " ++ al_str(maps:get("target", Opts, nil)) ++ " yet"));
            false -> Obj = xa_dwarf_obj_add(
                read_file(OutObj),
                [
                    maps:get("debug-comp-dir", Opts, nil),
                    lists:reverse(maps:get("debug-src", Opts, nil)),
                    lists:reverse(maps:get("debug-rt", Opts, nil)),
                    lists:reverse(maps:get("debug-map", Opts, nil)),
                    maps:get("debug-rt-root", Opts, nil)
                ]
            ),
            write_file(OutObj, Obj),
            0
        end
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

al_vec(Xs) -> {al_vec, Xs}.

al_at(nil, _) -> nil;
al_at({al_vec, L}, I) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L);
al_at(L, I) when is_list(L) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L).

al_put(M, K, V) when is_map(M) -> maps:put(K, V, M);
al_put({al_vec, L}, I, V) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    {Prefix, [_ | Suffix]} = lists:split(K, L),
    {al_vec, Prefix ++ [V | Suffix]}.

al_len(nil) -> 0;
al_len({al_vec, L}) -> length(L);
al_len(M) when is_map(M) -> map_size(M);
al_len(L) when is_list(L) -> length(L);
al_len(B) when is_binary(B) -> byte_size(B).

al_sub({al_vec, L}, I, J) -> {al_vec, lists:sublist(L, I + 1, J - I)};
al_sub(L, I, J) when is_list(L) -> lists:sublist(L, I + 1, J - I).

al_nth(I, L) when is_list(L), I >= 0 ->
    case I < length(L) of
        true -> lists:nth(I + 1, L);
        false -> nil
    end;
al_nth(_, _) -> nil.

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

al_str(X) when is_integer(X) -> integer_to_list(X);
al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);
al_str(X) when is_atom(X) -> atom_to_list(X);
al_str(X) when is_list(X) -> X;
al_str(X) -> lists:flatten(io_lib:format("~p", [X])).

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

