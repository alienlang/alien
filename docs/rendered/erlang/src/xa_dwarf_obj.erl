% [Alien pure view (erlang) | 72 fns, 0 structs | 5 effectful]
-module(alien_mod).
-export([xa_dwo_rd/3, xa_dwo_rd_loop/4, xa_dwo_cstr_at/2, xa_dwo_shdr/3, xa_dwo_shdrs/5, xa_dwo_sec_data/2, xa_dwo_sec_names/4, xa_dwo_layout_ok_p/2, xa_dwo_syms/4, xa_dwo_code_labels/2, xa_dwo_fid_names/3, xa_dwo_sym_names/2, xa_dwo_dies_pm/6, xa_dwo_dies/4, xa_dwo_cu_info_pm/7, xa_dwo_cu_info/6, xa_dwo_line_rows/5, xa_dwo_line/3, xa_dwo_aranges/3, xa_dwo_aranges_rel/3, xa_dwo_frame_rel/2, xa_dwo_bytes/1, xa_dwo_debug_sections/6, xa_dwo_zero/2, xa_dwo_field_map/2, xa_dwo_zero_loop/5, xa_dwo_rel_runs/1, xa_dwo_sym_index/1, xa_dwo_target_sym/1, xa_dwo_rela/3, xa_dwo_shift_rela/3, xa_dwo_new_name/2, xa_dwo_symtab/5, xa_dwo_symtab_rest/7, xa_dwo_rec_map/2, xa_dwo_keep/3, xa_dwo_sections/8, xa_dwo_assemble/2, xa_dwo_set_nth/5, xa_dw_patch_ehdr_n/4, xa_dwarf_obj_add/2, xa_dwo_add_checked/4, xa_dwo_m_layout_ok_p/1, xa_dwo_m_nlists/6, xa_dwo_m_rel1/1, xa_dwo_m_bundle_syms/5, xa_dwo_m_symtab_lmap/2, xa_dwo_m_dies/5, xa_dwo_m_cu_info/7, xa_dwo_m_line_rows/6, xa_dwo_m_line/4, xa_dwo_m_ranges/5, xa_dwo_m_aranges/4, xa_dwo_m_aranges_tuples/5, xa_dwo_m_frame_rels/3, xa_dwo_m_debug_sections/7, xa_dwo_m_sym_name_set/2, xa_dwo_m_rename_map/7, xa_dwo_m_shift_bss_syms/3, xa_dwo_m_drop/2, xa_dwo_m_syms_to_list/4, xa_dwo_m_enc_rel/1, xa_dwo_m_header/10, xa_dwo_m_push_sects/2, xa_dwo_m_assemble/3, xa_dwarf_obj_macho_add/3, xa_dwarf_obj_cli_dbg/1, xa_dwo_apple_target_p/1, xa_dwarf_obj_cli_opt/3, xa_dwarf_obj_add_file/2, xa_dwarf_obj_cli_post/2]).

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

%% Collect section-relative (logical type 10, target `'loc`) relocs for abbrev-5 formal parameter DIEs from `pos`.
% local
xa_dwo_param_rels(Ps, Pos, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Acc;
        false ->
            P = al_car(Ps),
            Nlen = al_len(al_car(P)),
            LocOff = al_cdr(P),
            case (LocOff =:= nil orelse LocOff =:= []) of
                true -> xa_dwo_param_rels(al_cdr(Ps), al_wrap((Pos + al_wrap((Nlen + 6)))), Acc);
                false ->
                    xa_dwo_param_rels(
                        al_cdr(Ps),
                        al_wrap((Pos + al_wrap((Nlen + 10)))),
                        al_cons([al_wrap((Pos + al_wrap((Nlen + 6)))), 10, loc, LocOff], Acc)
                    )
            end
    end.

%% Subprogram DIEs of the records from DIE offset `pos` with optional parameter map `pm` and base type offset `ty`:
%% returns `(bytes-list . relocs)` with a `.text` relocation on every low_pc and `.debug_loc` relocs on parameters.
xa_dwo_dies_pm(Fs, Pm, Ty, Pos, Parts, Rel) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> al_cons(lists:reverse(Parts), Rel);
        false ->
            F = al_car(Fs),
            Ps = case (al_truthy(Pm) andalso (al_at(F, 5) > 0)) of
                true -> maps:get(al_at(F, 0), Pm, nil);
                false -> nil
            end,
            Die = case (Ps =:= nil orelse Ps =:= []) of
                true -> xa_dw_subprogram_die(F);
                false -> xa_dw_subprogram_die_params(F, Ps, Ty)
            end,
            Lp = al_wrap((al_wrap((2 + al_len(al_at(F, 2)))) + case (al_at(F, 5) > 0) of
    true -> al_wrap((al_len(xa_dw_uleb(al_at(F, 4))) + al_len(xa_dw_uleb(al_at(F, 5)))));
    false -> 0
end)),
            Rel1 = al_cons([al_wrap((Pos + Lp)), 1, text, al_at(F, 0)], Rel),
            Rel2 = case (Ps =:= nil orelse Ps =:= []) of
                true -> Rel1;
                false -> xa_dwo_param_rels(Ps, al_wrap((Pos + al_wrap((Lp + 12)))), Rel1)
            end,
            xa_dwo_dies_pm(al_cdr(Fs), Pm, Ty, al_wrap((Pos + al_len(Die))), al_cons(Die, Parts), Rel2)
    end.

%% Subprogram DIEs of the records from DIE offset `pos` without parameter children: `(bytes-list . relocs)`.
xa_dwo_dies(Fs, Pos, Parts, Rel) ->
    xa_dwo_dies_pm(Fs, nil, 0, Pos, Parts, Rel).

%% One compile unit at `.debug_info` offset `base` with optional parameter map `pm`: `(bytes . relocs)`.
xa_dwo_cu_info_pm(Fs, Name, CompDir, RangesOff, LineOff, Base, Pm) ->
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
    HasPm = ((not (Pm =:= nil orelse Pm =:= [])) andalso (not al_null(maps:keys(Pm)))),
    Ty = al_wrap((11 + al_len(Cu))),
    Bt = case al_truthy(HasPm) of
        true -> xa_dw_base_type_die();
        false -> ""
    end,
    Dies = xa_dwo_dies_pm(
        Fs,
        case al_truthy(HasPm) of
            true -> Pm;
            false -> nil
        end,
        Ty,
        al_wrap((al_wrap((Base + 11)) + al_wrap((al_len(Cu) + al_len(Bt))))),
        nil,
        nil
    ),
    Body = xa_dw_join(
        al_cons(Cu, case al_truthy(HasPm) of
            true -> al_cons(Bt, (al_car(Dies) ++ [xa_dw_u8(0)]));
            false -> (al_car(Dies) ++ [xa_dw_u8(0)])
        end)
    ),
    Hdr = xa_dw_join([xa_dw_u16(4), xa_dw_u32(0), xa_dw_u8(8)]),
    al_cons(xa_dw_join([xa_dw_u32(al_wrap((al_len(Hdr) + al_len(Body)))), Hdr, Body]), ([
    [al_wrap((Base + 6)), 10, abbrev, 0],
    [Lowpc, 1, text, 0],
    [al_wrap((Lowpc + 8)), 10, ranges, RangesOff],
    [al_wrap((Lowpc + 12)), 10, line, LineOff]
] ++ al_cdr(Dies))).

%% One compile unit at `.debug_info` offset `base` without parameter DIEs: `(bytes . relocs)`.
xa_dwo_cu_info(Fs, Name, CompDir, RangesOff, LineOff, Base) ->
    xa_dwo_cu_info_pm(Fs, Name, CompDir, RangesOff, LineOff, Base, nil).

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

%% Add DWARF debug info, CFI and source-named symbols to the x86-64/AArch64 ELF object or Apple Mach-O 64 object `b`.
%% Dispatches automatically on the object magic bytes (`0xFEEDFACF` Mach-O 64 vs `0x7F "ELF"` ELF64); `dbg` is the
%% source description of `xa-dwarf-elf-from-capture`.
% !caps: (!fs-ro !try)
xa_dwarf_obj_add(B, Dbg) ->
    case ((al_len(B) >= 32) andalso (xa_dwo_rd(B, 0, 4) =:= 4277009103)) of
        true -> xa_dwarf_obj_macho_add(B, Dbg, nil);
        false ->
            Shoff = xa_dwo_rd(B, 40, 8),
            Hs = xa_dwo_shdrs(B, Shoff, 0, xa_dwo_rd(B, 60, 2), nil),
            Names = xa_dwo_sec_names(B, Hs, al_at(al_nth(xa_dwo_rd(B, 62, 2), Hs), 4), nil),
            case (not al_truthy(xa_dwo_layout_ok_p(B, Names))) of
                true -> error("-g: debug info supports the x86-64/AArch64 ELF and Apple Mach-O 64 objects of the Alien object writer only");
                false -> xa_dwo_add_checked(B, Hs, Dbg, (xa_dwo_rd(B, 18, 2) =:= 183))
            end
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

%% True when `b` has the exact 4-command, 3-section ARM64 `MH_OBJECT` layout of `xa-obj-macho-emit`.
xa_dwo_m_layout_ok_p(B) ->
    ((al_len(B) >= 480) andalso
        (xa_dwo_rd(B, 0, 4) =:= 4277009103) andalso
        (xa_dwo_rd(B, 4, 4) =:= 16777228) andalso
        (xa_dwo_rd(B, 12, 4) =:= 1) andalso
        (xa_dwo_rd(B, 16, 4) =:= 4) andalso
        (xa_dwo_rd(B, 20, 4) =:= 440) andalso
        (xa_dwo_rd(B, 32, 4) =:= 25) andalso
        (xa_dwo_rd(B, 36, 4) =:= 312) andalso
        (xa_dwo_rd(B, 96, 4) =:= 3) andalso
        (xa_dwo_rd(B, 344, 4) =:= 50) andalso
        (xa_dwo_rd(B, 368, 4) =:= 2) andalso
        (xa_dwo_rd(B, 392, 4) =:= 11)).

%% Parse `n` `nlist_64` records starting at `off` in `b`, resolving names through `strtab`, into a list of
%% `#(name n_type n_sect n_desc n_value)` records.
xa_dwo_m_nlists(B, Off, I, N, Strtab, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false ->
            P = al_wrap((Off + al_wrap((I * 16)))),
            Strx = xa_dwo_rd(B, P, 4),
            Nm = case (Strx < al_len(Strtab)) of
                true -> xa_dwo_cstr_at(Strtab, Strx);
                false -> ""
            end,
            xa_dwo_m_nlists(
                B,
                Off,
                al_wrap((I + 1)),
                N,
                Strtab,
                al_cons(al_vec([
                    Nm,
                    al_at(B, al_wrap((P + 4))),
                    al_at(B, al_wrap((P + 5))),
                    xa_dwo_rd(B, al_wrap((P + 6)), 2),
                    xa_dwo_rd(B, al_wrap((P + 8)), 8)
                ]), Acc)
            )
    end.

%% Pack `r_word1` of a section-relative `ARM64_RELOC_UNSIGNED` (type 0, length 3 = 8-byte, extern = 0, pcrel = 0)
%% targeting 1-based section ordinal `sect-ord` (1 = `__TEXT,__text`), matching `llvm-mc`.
xa_dwo_m_rel1(SectOrd) ->
    ((SectOrd band 16777215) bor 100663296).

%% Build `lmap` (`offset -> label-list`), `fidn` (`fid -> source-name`) and `all-names` from ObjBundle `locals`/`globals`.
xa_dwo_m_bundle_syms(Defs, Data, Lmap, Fidn, Names) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> al_vec([Lmap, Fidn, Names]);
        false ->
            D = al_car(Defs),
            Nm = xa_obj_sym_name(D),
            Sec = xa_obj_sym_sec(D),
            Off = xa_obj_sym_off(D),
            Lmap1 = case ((Sec =:= text) andalso al_truthy(xa_dw_fn_label_p(Nm))) of
                true -> al_put(Lmap, Off, al_cons(Nm, maps:get(Off, Lmap, nil)));
                false -> Lmap
            end,
            Fid = case ((Sec =:= data) andalso al_truthy(xa_dw_prefix_p(Nm, "xen_"))) of
                true -> xa_dw_digits(Nm, 4);
                false -> nil
            end,
            Fidn1 = case (al_truthy(Fid) andalso (Off < al_len(Data))) of
                true -> al_put(Fidn, Fid, xa_dwo_cstr_at(Data, Off));
                false -> Fidn
            end,
            xa_dwo_m_bundle_syms(al_cdr(Defs), Data, Lmap1, Fidn1, al_cons(Nm, Names))
    end.

%% Build fallback `lmap` from Mach-O `LC_SYMTAB` `__text` symbols when called without ObjBundle metadata.
xa_dwo_m_symtab_lmap(Syms, M) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> M;
        false ->
            S = al_car(Syms),
            Nm0 = al_at(S, 0),
            Nty = al_at(S, 1),
            Nm = case (((Nty band 1) =:= 1) andalso (al_len(Nm0) > 1) andalso (al_at(Nm0, 0) =:= 95)) of
                true -> al_sub(Nm0, 1, al_len(Nm0));
                false -> Nm0
            end,
            xa_dwo_m_symtab_lmap(
                al_cdr(Syms),
                case ((al_at(S, 2) =:= 1) andalso ((Nty band 14) =:= 14) andalso al_truthy(xa_dw_fn_label_p(Nm))) of
                    true -> al_put(M, al_at(S, 4), al_cons(Nm, maps:get(al_at(S, 4), M, nil)));
                    false -> M
                end
            )
    end.

%% Mach-O subprogram DIEs from offset `pos`: `(bytes-list . relocs)` with section-relative `ARM64_RELOC_UNSIGNED`
%% (`rel1`) and `__text`-relative `DW_AT_low_pc` in place (so `llvm-dwarfdump`, `dsymutil` and `objdump` agree).
xa_dwo_m_dies(Fs, Pos, Rel1, Parts, Rel) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> al_cons(lists:reverse(Parts), Rel);
        false ->
            F = al_car(Fs),
            Die = xa_dw_subprogram_die(F),
            Lp = al_wrap((al_wrap((2 + al_len(al_at(F, 2)))) + case (al_at(F, 5) > 0) of
    true -> al_wrap((al_len(xa_dw_uleb(al_at(F, 4))) + al_len(xa_dw_uleb(al_at(F, 5)))));
    false -> 0
end)),
            xa_dwo_m_dies(
                al_cdr(Fs),
                al_wrap((Pos + al_len(Die))),
                Rel1,
                al_cons(Die, Parts),
                al_cons(al_cons(al_wrap((Pos + Lp)), Rel1), Rel)
            )
    end.

%% One Mach-O compile unit at `__debug_info` offset `base`: `(bytes . relocs)`. Cross-section offsets are in-place;
%% CU `DW_AT_low_pc` is unrelocated 0 (base 0 for `__debug_ranges`).
xa_dwo_m_cu_info(Fs, Name, CompDir, RangesOff, LineOff, Base, Rel1) ->
    Cu = xa_dw_join(
        [
            xa_dw_u8(1),
            xa_dw_cstr(xa_dw_producer()),
            xa_dw_u16(xa_dw_lang()),
            xa_dw_cstr(Name),
            xa_dw_cstr(CompDir),
            xa_dw_u64(0),
            xa_dw_u32(RangesOff),
            xa_dw_u32(LineOff)
        ]
    ),
    Dies = xa_dwo_m_dies(Fs, al_wrap((al_wrap((Base + 11)) + al_len(Cu))), Rel1, nil, nil),
    Body = xa_dw_join(al_cons(Cu, (al_car(Dies) ++ [xa_dw_u8(0)]))),
    Hdr = xa_dw_join([xa_dw_u16(4), xa_dw_u32(0), xa_dw_u8(8)]),
    al_cons(xa_dw_join([xa_dw_u32(al_wrap((al_len(Hdr) + al_len(Body)))), Hdr, Body]), al_cdr(Dies)).

%% Mach-O line-program rows with section-relative `ARM64_RELOC_UNSIGNED` (`rel1`) and in-place `__text` offsets.
xa_dwo_m_line_rows(Fs, St, Pos, Rel1, Acc, Rel) ->
    case ((Fs =:= nil orelse Fs =:= []) andalso (St =:= nil orelse St =:= [])) of
        true -> al_cons(Acc, Rel);
        false -> case ((Fs =:= nil orelse Fs =:= []) orelse
            (al_at(al_car(Fs), 5) =:= 0) orelse
            ((is_list(St) andalso St =/= []) andalso (not (al_nth(3, St) =:= al_at(al_car(Fs), 0))))) of
            true -> case (St =:= nil orelse St =:= []) of
                true -> xa_dwo_m_line_rows(al_cdr(Fs), nil, Pos, Rel1, Acc, Rel);
                false ->
                    C = xa_dw_line_close(St),
                    xa_dwo_m_line_rows(Fs, nil, al_wrap((Pos + al_len(C))), Rel1, al_cons(C, Acc), Rel)
            end;
            false -> F = al_car(Fs),
            Row = xa_dw_line_row(F, St),
            xa_dwo_m_line_rows(
                al_cdr(Fs),
                [al_at(F, 0), al_at(F, 4), al_at(F, 5), al_at(F, 1)],
                al_wrap((Pos + al_len(Row))),
                Rel1,
                al_cons(Row, Acc),
                case (St =:= nil orelse St =:= []) of
                    true -> al_cons(al_cons(al_wrap((Pos + 3)), Rel1), Rel);
                    false -> Rel
                end
            )
        end
    end.

%% One Mach-O line program at `__debug_line` offset `base`: `(bytes . relocs)`.
xa_dwo_m_line(Fs, Paths, Base, Rel1) ->
    Fixed = xa_dwc_bytes(lists:reverse([1, 1, 1, 251, 14, 13, 0, 1, 1, 1, 1, 0, 0, 0, 1, 0, 0, 1, 0])),
    Hrest = (Fixed ++ xa_dw_line_files(Paths, nil)),
    Rows = xa_dwo_m_line_rows(Fs, nil, al_wrap((al_wrap((Base + 10)) + al_len(Hrest))), Rel1, nil, nil),
    Prog = xa_dw_join(lists:reverse(al_car(Rows))),
    AfterLen = xa_dw_join([xa_dw_u16(4), xa_dw_u32(al_len(Hrest)), Hrest, Prog]),
    al_cons((xa_dw_u32(al_len(AfterLen)) ++ AfterLen), al_cdr(Rows)).

%% One Mach-O `__debug_ranges` list from offset `pos`: `(bytes . relocs)`, with `ARM64_RELOC_UNSIGNED` on every entry.
xa_dwo_m_ranges(Runs, Pos, Rel1, Acc, Rel) ->
    case (Runs =:= nil orelse Runs =:= []) of
        true -> al_cons(xa_dw_join(lists:reverse([xa_dw_u64(0) | al_cons(xa_dw_u64(0), Acc)])), Rel);
        false ->
            R = al_car(Runs),
            xa_dwo_m_ranges(
                al_cdr(Runs),
                al_wrap((Pos + 16)),
                Rel1,
                [xa_dw_u64(al_cdr(R)) | al_cons(xa_dw_u64(al_car(R)), Acc)],
                [al_cons(al_wrap((Pos + 8)), Rel1) | al_cons(al_cons(Pos, Rel1), Rel)]
            )
    end.

%% One Mach-O `__debug_aranges` set at offset `base` for CU at `cu-off`: `(bytes . relocs)`.
xa_dwo_m_aranges(Runs, CuOff, Base, Rel1) ->
    Tr = xa_dwo_m_aranges_tuples(Runs, al_wrap((Base + 16)), Rel1, nil, nil),
    Body = xa_dw_join(
        [
            xa_dw_u16(2),
            xa_dw_u32(CuOff),
            xa_dw_u8(8),
            xa_dw_u8(0),
            xa_dw_u32(0),
            al_car(Tr),
            xa_dw_u64(0),
            xa_dw_u64(0)
        ]
    ),
    al_cons((xa_dw_u32(al_len(Body)) ++ Body), al_cdr(Tr)).

%% Mach-O aranges `(addr, len)` tuple bytes and `ARM64_RELOC_UNSIGNED` relocations from offset `pos`.
xa_dwo_m_aranges_tuples(Runs, Pos, Rel1, Acc, Rel) ->
    case (Runs =:= nil orelse Runs =:= []) of
        true -> al_cons(xa_dw_join(lists:reverse(Acc)), Rel);
        false ->
            R = al_car(Runs),
            xa_dwo_m_aranges_tuples(
                al_cdr(Runs),
                al_wrap((Pos + 16)),
                Rel1,
                al_cons((xa_dw_u64(al_car(R)) ++ xa_dw_u64(al_wrap((al_cdr(R) - al_car(R))))), Acc),
                al_cons(al_cons(Pos, Rel1), Rel)
            )
    end.

%% Collect Mach-O `ARM64_RELOC_UNSIGNED` relocation pairs for FDE initial locations (addresses already in place).
xa_dwo_m_frame_rels(Locs, Rel1, Acc) ->
    case (Locs =:= nil orelse Locs =:= []) of
        true -> Acc;
        false -> xa_dwo_m_frame_rels(al_cdr(Locs), Rel1, al_cons(al_cons(al_car(al_car(Locs)), Rel1), Acc))
    end.

%% Build all Mach-O `__DWARF` sections and their `ARM64_RELOC_UNSIGNED` relocation lists:
%% `#(info info-rel line line-rel ranges ranges-rel aranges aranges-rel)`.
xa_dwo_m_debug_sections(Ufs, Usrcs, Rfs, Rsrcs, CompDir, RtCompDir, Rel1) ->
    L1 = xa_dwo_m_line(Ufs, Usrcs, 0, Rel1),
    L1b = xa_dwo_bytes(L1),
    L2 = xa_dwo_m_line(Rfs, Rsrcs, al_len(L1b), Rel1),
    URuns = xa_dw_runs(Ufs, 0, nil, nil),
    RRuns = xa_dw_runs(Rfs, 0, nil, nil),
    Rg1 = xa_dwo_m_ranges(URuns, 0, Rel1, nil, nil),
    Rg1b = xa_dwo_bytes(Rg1),
    Rg2 = xa_dwo_m_ranges(RRuns, al_len(Rg1b), Rel1, nil, nil),
    I1 = xa_dwo_m_cu_info(
        Ufs,
        case (Usrcs =:= nil orelse Usrcs =:= []) of
            true -> "<unknown>";
            false -> al_car(Usrcs)
        end,
        CompDir,
        0,
        0,
        0,
        Rel1
    ),
    I1b = xa_dwo_bytes(I1),
    I2 = xa_dwo_m_cu_info(Rfs, "<alien-runtime>", RtCompDir, al_len(Rg1b), al_len(L1b), al_len(I1b), Rel1),
    A1 = xa_dwo_m_aranges(URuns, 0, 0, Rel1),
    A1b = xa_dwo_bytes(A1),
    A2 = xa_dwo_m_aranges(RRuns, al_len(I1b), al_len(A1b), Rel1),
    al_vec([
        (I1b ++ xa_dwo_bytes(I2)),
        (al_cdr(I1) ++ al_cdr(I2)),
        (L1b ++ xa_dwo_bytes(L2)),
        (al_cdr(L1) ++ al_cdr(L2)),
        (Rg1b ++ xa_dwo_bytes(Rg2)),
        (al_cdr(Rg1) ++ al_cdr(Rg2)),
        (A1b ++ xa_dwo_bytes(A2)),
        (al_cdr(A1) ++ al_cdr(A2))
    ]).

%% Collect the set of all existing symbol names in parsed `syms` to prevent rename collisions.
xa_dwo_m_sym_name_set(Syms, M) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> M;
        false -> xa_dwo_m_sym_name_set(al_cdr(Syms), al_put(M, al_at(al_car(Syms), 0), true))
    end.

%% Map local symbol index -> `"_<source-name>"` for local `xfn_*` user functions, skipping any candidate name that
%% collides with an existing symbol (such as `_main`, `export-c` globals, libc undefs, or an earlier rename).
xa_dwo_m_rename_map(Locals, Syms, NAnc, I, Recs, Used, M) ->
    case ((Locals =:= nil orelse Locals =:= []) orelse (Syms =:= nil orelse Syms =:= [])) of
        true -> M;
        false ->
            D = al_car(Locals),
            S = al_car(Syms),
            Nm = xa_obj_sym_name(D),
            Off = xa_obj_sym_off(D),
            F = case ((xa_obj_sym_sec(D) =:= text) andalso
                (al_at(S, 2) =:= 1) andalso
                (al_at(S, 4) =:= Off) andalso
                al_truthy(xa_dw_prefix_p(Nm, "xfn"))) of
                true -> maps:get(Off, Recs, nil);
                false -> nil
            end,
            Cand = case (al_truthy(F) andalso (al_at(F, 3) =:= true)) of
                true -> ("_" ++ al_at(F, 2));
                false -> nil
            end,
            Ok = ((not (Cand =:= nil orelse Cand =:= [])) andalso (not maps:is_key(Cand, Used))),
            xa_dwo_m_rename_map(
                al_cdr(Locals),
                al_cdr(Syms),
                NAnc,
                al_wrap((I + 1)),
                Recs,
                case al_truthy(Ok) of
                    true -> al_put(Used, Cand, true);
                    false -> Used
                end,
                case al_truthy(Ok) of
                    true -> al_put(M, al_wrap((NAnc + I)), Cand);
                    false -> M
                end
            )
    end.

%% Shift `n_value` of every defined `__DATA,__bss` (`n_sect == 3`, `N_SECT`, non-STAB) symbol by `delta`.
xa_dwo_m_shift_bss_syms(SymList, Delta, Acc) ->
    case (Delta =:= 0) of
        true -> SymList;
        false -> case (SymList =:= nil orelse SymList =:= []) of
            true -> lists:reverse(Acc);
            false -> S = al_car(SymList),
            Nty = al_nth(1, S),
            Nsec = al_nth(2, S),
            InBss = (((Nty band 224) =:= 0) andalso ((Nty band 14) =:= 14) andalso (Nsec =:= 3)),
            xa_dwo_m_shift_bss_syms(
                al_cdr(SymList),
                Delta,
                al_cons(case al_truthy(InBss) of
                    true -> [al_nth(0, S), Nty, Nsec, al_nth(3, S), al_wrap((al_nth(4, S) + Delta))];
                    false -> S
                end, Acc)
            )
        end
    end.

%% Drop the first `k` elements of list `xs`.
xa_dwo_m_drop(Xs, K) ->
    case ((K =< 0) orelse (Xs =:= nil orelse Xs =:= [])) of
        true -> Xs;
        false -> xa_dwo_m_drop(al_cdr(Xs), al_wrap((K - 1)))
    end.

%% Convert parsed `#(name n_type n_sect n_desc n_value)` records to `(name n_type n_sect n_desc n_value)` for
%% `xa-macho-build-strtab`, applying local symbol renames from `rmap` without changing any index.
xa_dwo_m_syms_to_list(Syms, I, Rmap, Acc) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> lists:reverse(Acc);
        false ->
            S = al_car(Syms),
            Rn = maps:get(I, Rmap, nil),
            Nm = case (Rn =:= nil orelse Rn =:= []) of
                true -> al_at(S, 0);
                false -> Rn
            end,
            xa_dwo_m_syms_to_list(
                al_cdr(Syms),
                al_wrap((I + 1)),
                Rmap,
                al_cons([Nm, al_at(S, 1), al_at(S, 2), al_at(S, 3), al_at(S, 4)], Acc)
            )
    end.

%% Sort and serialize a Mach-O relocation list `(r_address . r_word1)` into `(count . flat-bytes)`.
xa_dwo_m_enc_rel(Rels) ->
    Sorted = xa_macho_sort_relocs_desc(Rels),
    al_cons(xa_list_len(Sorted), xa_macho_relocs_str_loop(Sorted, nil, 0, nil)).

%% Emit the 960-byte Mach-O 64 header and load commands (`LC_SEGMENT_64` with 9 sections, `LC_BUILD_VERSION`,
%% `LC_SYMTAB`, `LC_DYSYMTAB`, 8-byte pad).
xa_dwo_m_header(MhFlags, LcBver, LcDysym, Vmsize, Filesize, Sects, SymOff, Nsyms, StrOff, StrSz) ->
    A0 = begin
        _Th1 = nil,
        _Th2 = xa_macho_push_u32(4277009103, _Th1),
        _Th3 = xa_macho_push_u32(16777228, _Th2),
        _Th4 = xa_macho_push_u32(0, _Th3),
        _Th5 = xa_macho_push_u32(1, _Th4),
        _Th6 = xa_macho_push_u32(4, _Th5),
        _Th7 = xa_macho_push_u32(920, _Th6),
        _Th8 = xa_macho_push_u32(MhFlags, _Th7),
        xa_macho_push_u32(0, _Th8)
    end,
    A1 = begin
        _Th1_1 = A0,
        _Th2_1 = xa_macho_push_u32(25, _Th1_1),
        _Th3_1 = xa_macho_push_u32(792, _Th2_1),
        _Th4_1 = xa_macho_push_fixed_str("", 16, _Th3_1),
        _Th5_1 = xa_macho_push_u64(0, _Th4_1),
        _Th6_1 = xa_macho_push_u64(Vmsize, _Th5_1),
        _Th7_1 = xa_macho_push_u64(960, _Th6_1),
        _Th8_1 = xa_macho_push_u64(Filesize, _Th7_1),
        _Th9 = xa_macho_push_u32(7, _Th8_1),
        _Th10 = xa_macho_push_u32(7, _Th9),
        _Th11 = xa_macho_push_u32(9, _Th10),
        xa_macho_push_u32(0, _Th11)
    end,
    A2 = xa_dwo_m_push_sects(Sects, A1),
    Head = xa_macho_blist_str_loop(lists:reverse(A2), nil, 0, nil),
    Symcmd = xa_macho_blist_str_loop(
        lists:reverse(begin
            _Th1_2 = nil,
            _Th2_2 = xa_macho_push_u32(2, _Th1_2),
            _Th3_2 = xa_macho_push_u32(24, _Th2_2),
            _Th4_2 = xa_macho_push_u32(SymOff, _Th3_2),
            _Th5_2 = xa_macho_push_u32(Nsyms, _Th4_2),
            _Th6_2 = xa_macho_push_u32(StrOff, _Th5_2),
            xa_macho_push_u32(StrSz, _Th6_2)
        end),
        nil,
        0,
        nil
    ),
    bytes_concat([Head, LcBver, Symcmd, LcDysym, xa_dw_zeros(8)]).

%% Push a list of 9 section descriptors `#(sect seg addr sz off align reloff nreloc flags)` onto byte accumulator `acc`.
xa_dwo_m_push_sects(Sects, Acc) ->
    case (Sects =:= nil orelse Sects =:= []) of
        true -> Acc;
        false ->
            S = al_car(Sects),
            xa_dwo_m_push_sects(
                al_cdr(Sects),
                xa_macho_push_sect64(
                    al_at(S, 0),
                    al_at(S, 1),
                    al_at(S, 2),
                    al_at(S, 3),
                    al_at(S, 4),
                    al_at(S, 5),
                    al_at(S, 6),
                    al_at(S, 7),
                    al_at(S, 8),
                    Acc
                )
            )
    end.

%% Assemble the rewritten Mach-O 64 object with untouched `__text`/`__data` bytes, 6 `__DWARF` sections, relocations,
%% renamed `LC_SYMTAB` and `strtab`. `orig` carries `#(mh-flags lc-bver lc-dysym text data bss-addr bss-sz text-pad
%% data-addr trel-n trel-bytes drel-n drel-bytes)` and `dw` carries the 6 DWARF blobs + 5 encoded reloc pairs.
xa_dwo_m_assemble(Orig, Dw, SymList) ->
    Text = al_at(Orig, 3),
    Data = al_at(Orig, 4),
    TextSz = al_len(Text),
    DataSz = al_len(Data),
    DataAddr = al_at(Orig, 8),
    TextPad = al_at(Orig, 7),
    DataOff = al_wrap((960 + DataAddr)),
    BssAddr = al_at(Orig, 5),
    BssSz = al_at(Orig, 6),
    Ab = al_at(Dw, 0),
    Inf = al_at(Dw, 1),
    Ln = al_at(Dw, 2),
    Rg = al_at(Dw, 3),
    Ar = al_at(Dw, 4),
    Fr = al_at(Dw, 5),
    AfterData = al_wrap((DataOff + DataSz)),
    D0Off = xa_macho_align_up(AfterData, 8),
    D0Pad = al_wrap((D0Off - AfterData)),
    D0Addr = al_wrap((D0Off - 960)),
    AbOff = D0Off,
    AbAddr = D0Addr,
    InOff = al_wrap((AbOff + al_len(Ab))),
    InAddr = al_wrap((AbAddr + al_len(Ab))),
    LnOff = al_wrap((InOff + al_len(Inf))),
    LnAddr = al_wrap((InAddr + al_len(Inf))),
    RgOff = al_wrap((LnOff + al_len(Ln))),
    RgAddr = al_wrap((LnAddr + al_len(Ln))),
    ArOff = al_wrap((RgOff + al_len(Rg))),
    ArAddr = al_wrap((RgAddr + al_len(Rg))),
    ArEndOff = al_wrap((ArOff + al_len(Ar))),
    ArEndAddr = al_wrap((ArAddr + al_len(Ar))),
    FrOff = xa_macho_align_up(ArEndOff, 8),
    FrPad = al_wrap((FrOff - ArEndOff)),
    FrAddr = xa_macho_align_up(ArEndAddr, 8),
    FrEndOff = al_wrap((FrOff + al_len(Fr))),
    NewBssAddr = xa_macho_align_up(al_wrap((FrAddr + al_len(Fr))), 16),
    Vmsize = al_wrap((NewBssAddr + BssSz)),
    Filesize = al_wrap((FrEndOff - 960)),
    Rel0 = xa_macho_align_up(FrEndOff, 8),
    Rel0Pad = al_wrap((Rel0 - FrEndOff)),
    Tn = al_at(Orig, 9),
    Tb = al_at(Orig, 10),
    Dn = al_at(Orig, 11),
    Db = al_at(Orig, 12),
    InR = al_at(Dw, 6),
    LnR = al_at(Dw, 7),
    RgR = al_at(Dw, 8),
    ArR = al_at(Dw, 9),
    FrR = al_at(Dw, 10),
    TrelOff = case (Tn > 0) of
        true -> Rel0;
        false -> 0
    end,
    P1 = al_wrap((Rel0 + al_len(Tb))),
    DrelOff = case (Dn > 0) of
        true -> P1;
        false -> 0
    end,
    P2 = al_wrap((P1 + al_len(Db))),
    IrelOff = case (al_car(InR) > 0) of
        true -> P2;
        false -> 0
    end,
    P3 = al_wrap((P2 + al_len(al_cdr(InR)))),
    LrelOff = case (al_car(LnR) > 0) of
        true -> P3;
        false -> 0
    end,
    P4 = al_wrap((P3 + al_len(al_cdr(LnR)))),
    RgrelOff = case (al_car(RgR) > 0) of
        true -> P4;
        false -> 0
    end,
    P5 = al_wrap((P4 + al_len(al_cdr(RgR)))),
    ArelOff = case (al_car(ArR) > 0) of
        true -> P5;
        false -> 0
    end,
    P6 = al_wrap((P5 + al_len(al_cdr(ArR)))),
    FrelOff = case (al_car(FrR) > 0) of
        true -> P6;
        false -> 0
    end,
    P7 = al_wrap((P6 + al_len(al_cdr(FrR)))),
    SymOff = xa_macho_align_up(P7, 8),
    SymPad = al_wrap((SymOff - P7)),
    SymList2 = xa_dwo_m_shift_bss_syms(SymList, al_wrap((NewBssAddr - BssAddr)), nil),
    Nsyms = xa_list_len(SymList2),
    StrOff = al_wrap((SymOff + al_wrap((Nsyms * 16)))),
    StRes = xa_macho_build_strtab(SymList2, 1, [bytes_byte(0)], nil),
    Sects = [
        al_vec(["__text", "__TEXT", 0, TextSz, 960, 4, TrelOff, Tn, 2147484672]),
        al_vec(["__data", "__DATA", DataAddr, DataSz, DataOff, 4, DrelOff, Dn, 0]),
        al_vec(["__bss", "__DATA", NewBssAddr, BssSz, 0, 4, 0, 0, 1]),
        al_vec(["__debug_abbrev", "__DWARF", AbAddr, al_len(Ab), AbOff, 0, 0, 0, 33554432]),
        al_vec(["__debug_info", "__DWARF", InAddr, al_len(Inf), InOff, 0, IrelOff, al_car(InR), 33554432]),
        al_vec(["__debug_line", "__DWARF", LnAddr, al_len(Ln), LnOff, 0, LrelOff, al_car(LnR), 33554432]),
        al_vec(["__debug_ranges", "__DWARF", RgAddr, al_len(Rg), RgOff, 0, RgrelOff, al_car(RgR), 33554432]),
        al_vec(["__debug_aranges", "__DWARF", ArAddr, al_len(Ar), ArOff, 0, ArelOff, al_car(ArR), 33554432]),
        al_vec(["__debug_frame", "__DWARF", FrAddr, al_len(Fr), FrOff, 3, FrelOff, al_car(FrR), 33554432])
    ],
    Hdr = xa_dwo_m_header(
        al_at(Orig, 0),
        al_at(Orig, 1),
        al_at(Orig, 2),
        Vmsize,
        Filesize,
        Sects,
        SymOff,
        Nsyms,
        StrOff,
        al_nth(0, StRes)
    ),
    bytes_concat(
        [
            Hdr,
            Text,
            xa_dw_zeros(TextPad),
            Data,
            xa_dw_zeros(D0Pad),
            Ab,
            Inf,
            Ln,
            Rg,
            Ar,
            xa_dw_zeros(FrPad),
            Fr,
            xa_dw_zeros(Rel0Pad),
            Tb,
            Db,
            al_cdr(InR),
            al_cdr(LnR),
            al_cdr(RgR),
            al_cdr(ArR),
            al_cdr(FrR),
            xa_dw_zeros(SymPad),
            xa_macho_nlists_str_loop(al_nth(2, StRes), nil, 0, nil),
            al_nth(1, StRes)
        ]
    ).

%% Add Apple `__DWARF` 4 sections, AArch64 CFI (including callee-saved x19..x28) and `ARM64_RELOC_UNSIGNED`
%% relocations to the Mach-O 64 `MH_OBJECT` byte string `b`. `sym-info` is `(locals . globals)` from the ObjBundle
%% (enabling source-named DIEs, lines and local `xfn_*` symbol renaming) or nil for standalone Mach-O `.o` post-pass.
% !caps: (!fs-ro !try)
xa_dwarf_obj_macho_add(B, Dbg, SymInfo) ->
    case (not al_truthy(xa_dwo_m_layout_ok_p(B))) of
        true -> error("-g: debug info supports the ARM64 Mach-O 64 objects of the Alien object writer only");
        false ->
            TextSz = xa_dwo_rd(B, 144, 8),
            TextOff = xa_dwo_rd(B, 152, 4),
            TrelOff = xa_dwo_rd(B, 160, 4),
            NTrel = xa_dwo_rd(B, 164, 4),
            DataAddr = xa_dwo_rd(B, 216, 8),
            DataSz = xa_dwo_rd(B, 224, 8),
            DataOff = xa_dwo_rd(B, 232, 4),
            DrelOff = xa_dwo_rd(B, 240, 4),
            NDrel = xa_dwo_rd(B, 244, 4),
            BssAddr = xa_dwo_rd(B, 296, 8),
            BssSz = xa_dwo_rd(B, 304, 8),
            SymOff = xa_dwo_rd(B, 376, 4),
            Nsyms = xa_dwo_rd(B, 380, 4),
            StrOff = xa_dwo_rd(B, 384, 4),
            StrSz = xa_dwo_rd(B, 388, 4),
            NLoc = xa_dwo_rd(B, 404, 4),
            Text = al_sub(B, TextOff, al_wrap((TextOff + TextSz))),
            Data = al_sub(B, DataOff, al_wrap((DataOff + DataSz))),
            Strtab = al_sub(B, StrOff, al_wrap((StrOff + StrSz))),
            Syms = xa_dwo_m_nlists(B, SymOff, 0, Nsyms, Strtab, nil),
            Rel1 = xa_dwo_m_rel1(1),
            Bs = case (is_list(SymInfo) andalso SymInfo =/= []) of
                true -> xa_dwo_m_bundle_syms((al_car(SymInfo) ++ al_cdr(SymInfo)), Data, #{}, #{}, nil);
                false -> al_vec([xa_dwo_m_symtab_lmap(Syms, #{}), #{}, nil])
            end,
            Lmap = al_at(Bs, 0),
            Usrcs = al_nth(1, Dbg),
            Rsrcs = al_nth(2, Dbg),
            Sc = xa_dw_scan_sources(Usrcs),
            Ctx = al_vec([
                Lmap,
                al_at(Bs, 1),
                xa_dw_lam_owners(al_at(Bs, 2), #{}),
                al_at(Sc, 0),
                al_at(Sc, 1),
                xa_dw_scan_rt_sources(Rsrcs, 1, #{}, true),
                al_wrap((al_len(Rsrcs) + 1))
            ]),
            Fs = xa_dw_fill_lines(xa_dw_fn_records(xa_dwc_isort(maps:keys(Lmap)), TextSz, Ctx, nil), al_at(Sc, 2)),
            Fr0 = xa_dwc_debug_frame(Text, 0, xa_dw_cfi_funcs(Fs, 0, nil), true),
            Frels = xa_dwo_m_frame_rels(al_at(Fr0, 3), Rel1, nil),
            Disp = xa_dw_display(Dbg),
            Dw0 = xa_dwo_m_debug_sections(
                xa_dw_filter_user(Fs, true, nil),
                al_at(Disp, 1),
                xa_dw_filter_user(Fs, nil, nil),
                (al_at(Disp, 3) ++ ["<alien-runtime>"]),
                al_at(Disp, 0),
                al_at(Disp, 2),
                Rel1
            ),
            NAnc = case (is_list(SymInfo) andalso SymInfo =/= []) of
                true -> al_wrap((NLoc - xa_list_len(al_car(SymInfo))));
                false -> -1
            end,
            Rmap = case ((is_list(SymInfo) andalso SymInfo =/= []) andalso (NAnc >= 0)) of
                true ->
                    xa_dwo_m_rename_map(
                        al_car(SymInfo),
                        xa_dwo_m_drop(Syms, NAnc),
                        NAnc,
                        0,
                        xa_dwo_rec_map(Fs, #{}),
                        xa_dwo_m_sym_name_set(Syms, #{}),
                        #{}
                    );
                false -> #{}
            end,
            SymList = xa_dwo_m_syms_to_list(Syms, 0, Rmap, nil),
            Orig = al_vec([
                xa_dwo_rd(B, 24, 4),
                al_sub(B, 344, 368),
                al_sub(B, 392, 472),
                Text,
                Data,
                BssAddr,
                BssSz,
                al_wrap((DataAddr - TextSz)),
                DataAddr,
                NTrel,
                case (NTrel > 0) of
                    true -> al_sub(B, TrelOff, al_wrap((TrelOff + al_wrap((NTrel * 8)))));
                    false -> ""
                end,
                NDrel,
                case (NDrel > 0) of
                    true -> al_sub(B, DrelOff, al_wrap((DrelOff + al_wrap((NDrel * 8)))));
                    false -> ""
                end
            ]),
            Dw = al_vec([
                xa_dw_abbrev(),
                al_at(Dw0, 0),
                al_at(Dw0, 2),
                al_at(Dw0, 4),
                al_at(Dw0, 6),
                al_at(Fr0, 0),
                xa_dwo_m_enc_rel(al_at(Dw0, 1)),
                xa_dwo_m_enc_rel(al_at(Dw0, 3)),
                xa_dwo_m_enc_rel(al_at(Dw0, 5)),
                xa_dwo_m_enc_rel(al_at(Dw0, 7)),
                xa_dwo_m_enc_rel(Frels)
            ]),
            xa_dwo_m_assemble(Orig, Dw, SymList)
    end.

%% Build the `-g` source description list from parsed `xa-compile-air-obj-cli` options, or nil when `-g` is off.
xa_dwarf_obj_cli_dbg(Opts) ->
    case al_null(maps:get("debug-comp-dir", Opts, nil)) of
        true -> nil;
        false ->
            [
                maps:get("debug-comp-dir", Opts, nil),
                lists:reverse(maps:get("debug-src", Opts, nil)),
                lists:reverse(maps:get("debug-rt", Opts, nil)),
                lists:reverse(maps:get("debug-map", Opts, nil)),
                maps:get("debug-rt-root", Opts, nil)
            ]
    end.

%% True for an Apple Mach-O 64 target triple supported by `-g`.
xa_dwo_apple_target_p(Tgt) ->
    ((Tgt =:= "aarch64-apple-darwin") orelse
        (Tgt =:= "aarch64-apple-ios") orelse
        (Tgt =:= "aarch64-apple-ios-sim")).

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

%% Rewrite object file `path` in place with DWARF debug info using `xa-dwarf-obj-add` (auto-detecting ELF64 or
%% Mach-O 64 by magic bytes). Returns 0.
% !caps: (!fs !try)
xa_dwarf_obj_add_file(Path, Dbg) ->
    write_file(Path, xa_dwarf_obj_add(read_file(Path), Dbg)),
    0.

%% After `xa-compile-air-obj-cli` wrote `out-obj`: with a `-g` source description, rewrite the object with debug
%% info (x86-64/AArch64 Linux ELF and Apple Silicon Mach-O 64; Apple objects are already enriched in `xa-obj-finish-a64`).
% !caps: (!fs !try)
xa_dwarf_obj_cli_post(Opts, OutObj) ->
    Tgt = maps:get("target", Opts, nil),
    case al_null(maps:get("debug-comp-dir", Opts, nil)) of
        true -> 0;
        false -> case al_truthy(xa_dwo_apple_target_p(Tgt)) of
            true -> 0;
            false -> case (not ((Tgt =:= "x86-64-linux") orelse (Tgt =:= "aarch64-linux"))) of
                true -> error(("-g: debug info is not supported for --target " ++ al_str(Tgt) ++ " yet"));
                false -> xa_dwarf_obj_add_file(OutObj, xa_dwarf_obj_cli_dbg(Opts))
            end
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

