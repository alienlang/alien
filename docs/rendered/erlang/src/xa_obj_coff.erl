% [Alien pure view (erlang) | 48 fns, 0 structs | 2 effectful]
-module(alien_mod).
-export([xa_obj_coff_payload_len/1, xa_obj_coff_patch_u32/3, xa_obj_coff_patch_u64/3, xa_obj_coff_push_list_patched/4, xa_obj_coff_push_str_patched/5, xa_obj_coff_push_payload_patched/3, xa_obj_coff_push_name8/2, xa_obj_coff_intern_str/3, xa_obj_coff_push_sym/9, xa_obj_coff_push_aux_sec/4, xa_obj_coff_push_reloc/4, xa_obj_coff_push_fhdr/4, xa_obj_coff_push_shdr/7, xa_obj_coff_has_post_fp_rsp_p/2, xa_obj_coff_pick_fpreg_loop/1, xa_obj_coff_pick_fpreg/1, xa_obj_coff_encode_uop/3, xa_obj_coff_encode_uops_loop/3, xa_obj_coff_push_u16_list/2, xa_obj_coff_uop_offs_ok_p/2, xa_obj_coff_check_unwind/3, xa_obj_coff_build_unwind_loop/6, xa_obj_coff_sec_num/1, xa_obj_coff_sec_sym_idx/1, xa_obj_coff_global_set/2, xa_obj_coff_index_locals/2, xa_obj_coff_filter_locals/3, xa_obj_coff_emit_def_syms/6, xa_obj_coff_emit_ext_syms/6, xa_obj_coff_proc_trelocs/6, xa_obj_coff_proc_drelocs/6, xa_obj_coff_push_relocs_loop/2, xa_obj_coff_push_reloc_tbl/3, xa_obj_coff_reloc_tbl_sz/1, xa_obj_coff_emit/1, xa_obj_coff_qs_routines_ir/0, xa_obj_coff_init_program_ir_qs/3, xa_obj_coff_dw_rels_check/2, xa_obj_coff_emit_dbg/3]).

%% Return byte length of a raw section payload (list of byte ints or binary string).
xa_obj_coff_payload_len(Payload) ->
    case is_list(Payload) of
        true -> al_len(Payload);
        false -> xa_list_len(Payload)
    end.

%% Record a little-endian 32-bit inline relocation patch into byte patch-map m at offset off.
xa_obj_coff_patch_u32(M, Off, Val) ->
    U = case (Val < 0) of
        true -> (Val + 4294967296);
        false -> Val
    end,
    M0 = al_put(M, Off, (U band 255)),
    M1 = al_put(M0, al_wrap((Off + 1)), ((U bsr 8) band 255)),
    M2 = al_put(M1, al_wrap((Off + 2)), ((U bsr 16) band 255)),
    al_put(M2, al_wrap((Off + 3)), ((U bsr 24) band 255)).

%% Record a little-endian 64-bit inline relocation patch into byte patch-map m at offset off.
xa_obj_coff_patch_u64(M, Off, Val) ->
    U = case (Val < 0) of
        true -> (Val + 18446744073709551616);
        false -> Val
    end,
    Lo = al_mod(U, 4294967296),
    Hi = al_mod(al_div((U - Lo), 4294967296), 4294967296),
    M1 = xa_obj_coff_patch_u32(M, Off, Lo),
    xa_obj_coff_patch_u32(M1, al_wrap((Off + 4)), Hi).

%% Stream list-of-ints payload onto reversed byte accumulator, applying inline patches from patch-m.
xa_obj_coff_push_list_patched(Xs, I, PatchM, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false ->
            B = case maps:is_key(I, PatchM) of
                true -> maps:get(I, PatchM, nil);
                false -> (al_car(Xs) band 255)
            end,
            xa_obj_coff_push_list_patched(al_cdr(Xs), al_wrap((I + 1)), PatchM, al_cons(B, Acc))
    end.

%% Stream binary string payload onto reversed byte accumulator, applying inline patches from patch-m.
xa_obj_coff_push_str_patched(S, I, N, PatchM, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            B = case maps:is_key(I, PatchM) of
                true -> maps:get(I, PatchM, nil);
                false -> al_at(S, I)
            end,
            xa_obj_coff_push_str_patched(S, al_wrap((I + 1)), N, PatchM, al_cons(B, Acc))
    end.

%% Stream section payload (list or string) onto reversed byte accumulator with inline reloc patches applied.
xa_obj_coff_push_payload_patched(Payload, PatchM, Acc) ->
    case is_list(Payload) of
        true -> xa_obj_coff_push_str_patched(Payload, 0, al_len(Payload), PatchM, Acc);
        false -> xa_obj_coff_push_list_patched(Payload, 0, PatchM, Acc)
    end.

%% Push an 8-byte NUL-padded ASCII section or short symbol name onto reversed byte accumulator.
xa_obj_coff_push_name8(S, Acc) ->
    N = al_len(S),
    K = case (N > 8) of
        true -> 8;
        false -> N
    end,
    A1 = xa_obj_elf_push_str_loop(S, 0, K, Acc),
    xa_obj_elf_push_zeros(al_wrap((8 - K)), A1).

%% Intern symbol name into COFF string table if len > 8, returning (inline-p off str-rev str-off).
xa_obj_coff_intern_str(Name, StrRev, StrOff) ->
    case (al_len(Name) =< 8) of
        true -> [true, 0, StrRev, StrOff];
        false ->
            N = al_len(Name),
            S1 = al_cons(0, xa_obj_elf_push_str_loop(Name, 0, N, StrRev)),
            [nil, StrOff, S1, al_wrap((StrOff + al_wrap((N + 1))))]
    end.

%% Push one 18-byte COFF symbol table entry onto reversed byte accumulator.
xa_obj_coff_push_sym(Name, Val, SecNum, SymType, Sclass, Naux, StrRev, StrOff, Acc) ->
    Ir = xa_obj_coff_intern_str(Name, StrRev, StrOff),
    InlineP = al_nth(0, Ir),
    Soff = al_nth(1, Ir),
    NstrRev = al_nth(2, Ir),
    NstrOff = al_nth(3, Ir),
    A1 = case al_truthy(InlineP) of
        true -> xa_obj_coff_push_name8(Name, Acc);
        false -> xa_obj_elf_push_u32(Soff, xa_obj_elf_push_u32(0, Acc))
    end,
    A2 = xa_obj_elf_push_u32(Val, A1),
    A3 = xa_obj_elf_push_u16((SecNum band 65535), A2),
    A4 = xa_obj_elf_push_u16(SymType, A3),
    A5 = [(Naux band 255) | al_cons((Sclass band 255), A4)],
    [A5, NstrRev, NstrOff].

%% Push one 18-byte COFF Auxiliary Section Definition record (IMAGE_AUX_SYMBOL_SECTION).
xa_obj_coff_push_aux_sec(SecLen, Nrelocs, SecNum, Acc) ->
    Nr16 = case (Nrelocs >= 65535) of
        true -> 65535;
        false -> Nrelocs
    end,
    _Th1 = Acc,
    _Th2 = xa_obj_elf_push_u32(SecLen, _Th1),
    _Th3 = xa_obj_elf_push_u16(Nr16, _Th2),
    _Th4 = xa_obj_elf_push_u16(0, _Th3),
    _Th5 = xa_obj_elf_push_u32(0, _Th4),
    _Th6 = xa_obj_elf_push_u16(SecNum, _Th5),
    xa_obj_elf_push_zeros(4, _Th6).

%% Push one 10-byte COFF relocation entry (VirtualAddress:u32, SymbolTableIndex:u32, Type:u16).
xa_obj_coff_push_reloc(Vaddr, SymIdx, Rtype, Acc) ->
    xa_obj_elf_push_u16(Rtype, xa_obj_elf_push_u32(SymIdx, xa_obj_elf_push_u32(Vaddr, Acc))).

%% Push a 20-byte COFF File Header (IMAGE_FILE_MACHINE_AMD64 = 0x8664, TimeDateStamp = 0).
xa_obj_coff_push_fhdr(Nsec, SymOff, Nsyms, Acc) ->
    _Th1 = Acc,
    _Th2 = xa_obj_elf_push_u16(34404, _Th1),
    _Th3 = xa_obj_elf_push_u16(Nsec, _Th2),
    _Th4 = xa_obj_elf_push_u32(0, _Th3),
    _Th5 = xa_obj_elf_push_u32(SymOff, _Th4),
    _Th6 = xa_obj_elf_push_u32(Nsyms, _Th5),
    _Th7 = xa_obj_elf_push_u16(0, _Th6),
    xa_obj_elf_push_u16(0, _Th7).

%% Push a 40-byte COFF Section Header, setting IMAGE_SCN_LNK_NRELOC_OVFL when nrelocs >= 65535.
xa_obj_coff_push_shdr(Name, RawSz, RawPtr, RelPtr, Nrelocs, Chars, Acc) ->
    OvflP = (Nrelocs >= 65535),
    Nr16 = case al_truthy(OvflP) of
        true -> 65535;
        false -> Nrelocs
    end,
    Ch = case al_truthy(OvflP) of
        true -> (Chars + 16777216);
        false -> Chars
    end,
    _Th1 = Acc,
    _Th2 = xa_obj_coff_push_name8(Name, _Th1),
    _Th3 = xa_obj_elf_push_u32(0, _Th2),
    _Th4 = xa_obj_elf_push_u32(0, _Th3),
    _Th5 = xa_obj_elf_push_u32(RawSz, _Th4),
    _Th6 = xa_obj_elf_push_u32(RawPtr, _Th5),
    _Th7 = xa_obj_elf_push_u32(RelPtr, _Th6),
    _Th8 = xa_obj_elf_push_u32(0, _Th7),
    _Th9 = xa_obj_elf_push_u16(Nr16, _Th8),
    _Th10 = xa_obj_elf_push_u16(0, _Th9),
    xa_obj_elf_push_u32(Ch, _Th10).

%% Return true if ops-asc has any push-nonvol or alloc after a set-fpreg (making FrameRegister unsafe).
xa_obj_coff_has_post_fp_rsp_p(Ops, SeenFp) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> nil;
        false ->
            Kind = al_nth(0, al_car(Ops)),
            case (Kind =:= 'set-fpreg') of
                true -> xa_obj_coff_has_post_fp_rsp_p(al_cdr(Ops), true);
                false -> case (al_truthy(SeenFp) andalso ((Kind =:= 'push-nonvol') orelse (Kind =:= alloc))) of
                    true -> true;
                    false -> xa_obj_coff_has_post_fp_rsp_p(al_cdr(Ops), SeenFp)
                end
            end
    end.

%% Extract (frame-reg . frame-off) from ops-asc if set-fpreg is unambiguous, else (0 . 0).
xa_obj_coff_pick_fpreg_loop(Ops) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> al_cons(0, 0);
        false ->
            Op = al_car(Ops),
            case (al_nth(0, Op) =:= 'set-fpreg') of
                true -> al_cons(al_nth(2, Op), al_nth(3, Op));
                false -> xa_obj_coff_pick_fpreg_loop(al_cdr(Ops))
            end
    end.

%% Determine (frame-reg . frame-off) for a function's UNWIND_INFO header.
xa_obj_coff_pick_fpreg(OpsAsc) ->
    case al_truthy(xa_obj_coff_has_post_fp_rsp_p(OpsAsc, nil)) of
        true -> al_cons(0, 0);
        false -> xa_obj_coff_pick_fpreg_loop(OpsAsc)
    end.

%% Encode one prologue op into reversed 16-bit UNWIND_CODE slot list (in execution-order slots, to be reversed).
xa_obj_coff_encode_uop(Op, UseFpP, SlotsRev) ->
    Kind = al_nth(0, Op),
    Off = (al_nth(1, Op) band 255),
    case (Kind =:= 'push-nonvol') of
        true -> Reg = (al_nth(2, Op) band 15),
        al_cons((Off bor al_wrap(((0 bor al_wrap((Reg bsl 4))) bsl 8))), SlotsRev);
        false -> case (Kind =:= 'set-fpreg') of
            true -> case al_truthy(UseFpP) of
                true -> al_cons((Off bor al_wrap((3 bsl 8))), SlotsRev);
                false -> SlotsRev
            end;
            false -> case (Kind =:= alloc) of
                true -> Sz = al_nth(2, Op),
                case ((Sz >= 8) andalso (Sz =< 128) andalso ((Sz band 7) =:= 0)) of
                    true -> Info = al_wrap(((Sz bsr 3) - 1)),
                    al_cons((Off bor al_wrap(((2 bor al_wrap((Info bsl 4))) bsl 8))), SlotsRev);
                    false -> case ((Sz > 128) andalso (Sz =< 524280) andalso ((Sz band 7) =:= 0)) of
                        true -> S0 = (Off bor al_wrap((1 bsl 8))),
                        S1 = (Sz bsr 3),
                        [S1 | al_cons(S0, SlotsRev)];
                        false -> S0_1 = (Off bor al_wrap(((1 bor al_wrap((1 bsl 4))) bsl 8))),
                        S1_1 = (Sz band 65535),
                        S2 = ((Sz bsr 16) band 65535),
                        [S2 | [S1_1 | al_cons(S0_1, SlotsRev)]]
                    end
                end;
                false -> case (Kind =:= 'save-xmm128') of
                    true -> Xmm = (al_nth(2, Op) band 15),
                    Disp = al_nth(3, Op),
                    Scaled = (Disp bsr 4),
                    case (Scaled =< 65535) of
                        true ->
                            S0_2 = (Off bor al_wrap(((8 bor al_wrap((Xmm bsl 4))) bsl 8))),
                            [Scaled | al_cons(S0_2, SlotsRev)];
                        false ->
                            S0_3 = (Off bor al_wrap(((9 bor al_wrap((Xmm bsl 4))) bsl 8))),
                            S1_2 = (Disp band 65535),
                            S2_1 = ((Disp bsr 16) band 65535),
                            [S2_1 | [S1_2 | al_cons(S0_3, SlotsRev)]]
                    end;
                    false -> SlotsRev
                end
            end
        end
    end.

%% Encode descending-offset prologue ops into forward list of 16-bit UNWIND_CODE slots.
xa_obj_coff_encode_uops_loop(OpsDesc, UseFpP, SlotsRev) ->
    case (OpsDesc =:= nil orelse OpsDesc =:= []) of
        true -> lists:reverse(SlotsRev);
        false ->
            xa_obj_coff_encode_uops_loop(
                al_cdr(OpsDesc),
                UseFpP,
                xa_obj_coff_encode_uop(al_car(OpsDesc), UseFpP, SlotsRev)
            )
    end.

%% Push a list of 16-bit UNWIND_CODE slots onto reversed byte accumulator.
xa_obj_coff_push_u16_list(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xa_obj_coff_push_u16_list(al_cdr(Xs), xa_obj_elf_push_u16(al_car(Xs), Acc))
    end.

%% True when every prologue op of `ops` sits at an offset inside the prolog `[0, pro-sz]` (an UNWIND_CODE offset byte).
xa_obj_coff_uop_offs_ok_p(Ops, ProSz) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> true;
        false -> case al_truthy(begin
            O = al_nth(1, al_car(Ops)),
            (is_number(O) andalso (O >= 0) andalso (O =< ProSz))
        end) of
            true -> xa_obj_coff_uop_offs_ok_p(al_cdr(Ops), ProSz);
            false -> nil
        end
    end.

%% Fail closed unless the Win64 unwind entries describe ascending, disjoint, non-empty `.text` ranges whose prolog
%% (size, op offsets and UNWIND_CODE count) fits the one-byte UNWIND_INFO fields; returns t. A corrupt entry would
%% otherwise make the OS unwinder misread every frame of that function.
xa_obj_coff_check_unwind(Entries, PrevEnd, TextSz) ->
    case (Entries =:= nil orelse Entries =:= []) of
        true -> true;
        false ->
            E = al_car(Entries),
            St = al_nth(1, E),
            En = al_nth(2, E),
            Pro = al_nth(3, E),
            Ops = al_nth(4, E),
            Nm = al_str(al_nth(0, E)),
            case (not (is_number(St) andalso
                is_number(En) andalso
                (St >= PrevEnd) andalso
                (St < En) andalso
                (En =< TextSz))) of
                true -> error(("xa-obj-coff-emit: Win64 unwind range out of order or out of .text bounds: " ++ Nm));
                false -> case (not (is_number(Pro) andalso
                    (Pro >= 0) andalso
                    (Pro =< 255) andalso
                    (Pro =< al_wrap((En - St))) andalso
                    al_truthy(xa_obj_coff_uop_offs_ok_p(Ops, Pro)))) of
                    true -> error(("xa-obj-coff-emit: Win64 unwind prolog exceeds UNWIND_INFO limits: " ++ Nm));
                    false -> case (xa_list_len(xa_obj_coff_encode_uops_loop(lists:reverse(Ops), true, nil)) > 255) of
                        true -> error(("xa-obj-coff-emit: Win64 unwind code count exceeds 255: " ++ Nm));
                        false -> xa_obj_coff_check_unwind(al_cdr(Entries), En, TextSz)
                    end
                end
            end
    end.

%% Build .xdata bytes, .pdata bytes, and .pdata relocations from Win64 unwind entries.
%% Section symbol indices: .text = 0, .xdata = 8.
xa_obj_coff_build_unwind_loop(Entries, Xrev, Xoff, Prev, Poff, PrelRev) ->
    case (Entries =:= nil orelse Entries =:= []) of
        true -> [lists:reverse(Xrev), Xoff, lists:reverse(Prev), Poff, lists:reverse(PrelRev)];
        false ->
            Ent = al_car(Entries),
            FnStart = al_nth(1, Ent),
            FnEnd = al_nth(2, Ent),
            ProSz = al_nth(3, Ent),
            OpsAsc = al_nth(4, Ent),
            FpPr = xa_obj_coff_pick_fpreg(OpsAsc),
            Freg = al_car(FpPr),
            Foff = al_cdr(FpPr),
            UseFpP = (not (Freg =:= 0)),
            Slots = xa_obj_coff_encode_uops_loop(lists:reverse(OpsAsc), UseFpP, nil),
            Ncodes = xa_list_len(Slots),
            OddP = ((Ncodes band 1) =:= 1),
            UinfoSz = al_wrap((4 + al_wrap((case al_truthy(OddP) of
    true -> al_wrap((Ncodes + 1));
    false -> Ncodes
end * 2)))),
            X1 = begin
                _Th1 = Xrev,
                _Th2 = al_cons(1, _Th1),
                _Th3 = al_cons((ProSz band 255), _Th2),
                _Th4 = al_cons((Ncodes band 255), _Th3),
                _Th5 = al_cons(((Freg band 15) bor al_wrap(((Foff band 15) bsl 4))), _Th4),
                xa_obj_coff_push_u16_list(Slots, _Th5)
            end,
            X2 = case al_truthy(OddP) of
                true -> xa_obj_elf_push_u16(0, X1);
                false -> X1
            end,
            P1 = begin
                _Th1_1 = Prev,
                _Th2_1 = xa_obj_elf_push_u32(FnStart, _Th1_1),
                _Th3_1 = xa_obj_elf_push_u32(FnEnd, _Th2_1),
                xa_obj_elf_push_u32(Xoff, _Th3_1)
            end,
            _Th1_2 = PrelRev,
            _Th2_2 = al_cons([Poff, 0, 3], _Th1_2),
            _Th3_2 = al_cons([al_wrap((Poff + 4)), 0, 3], _Th2_2),
            _Th4_1 = al_cons([al_wrap((Poff + 8)), 8, 3], _Th3_2),
            xa_obj_coff_build_unwind_loop(
                al_cdr(Entries),
                X2,
                al_wrap((Xoff + UinfoSz)),
                P1,
                al_wrap((Poff + 12)),
                _Th4_1
            )
    end.

%% Map logical section symbol (text/data/bss) to COFF section number (1=.text, 3=.data, 4=.bss).
xa_obj_coff_sec_num(Sec) ->
    case ((Sec =:= text) orelse (Sec =:= "text")) of
        true -> 1;
        false -> case ((Sec =:= data) orelse (Sec =:= "data")) of
            true -> 3;
            false -> case ((Sec =:= bss) orelse (Sec =:= "bss")) of
                true -> 4;
                false -> 1
            end
        end
    end.

%% Map logical section symbol (text/data/bss) to its COFF section symbol table index (0, 4, 6).
xa_obj_coff_sec_sym_idx(Sec) ->
    case ((Sec =:= text) orelse (Sec =:= "text")) of
        true -> 0;
        false -> case ((Sec =:= data) orelse (Sec =:= "data")) of
            true -> 4;
            false -> case ((Sec =:= bss) orelse (Sec =:= "bss")) of
                true -> 6;
                false -> error(("xa-obj-coff-emit: unknown section kind: " ++ al_str(Sec)))
            end
        end
    end.

%% Build a map of symbol-name -> t from global symbol definition records.
xa_obj_coff_global_set(Gdefs, M) ->
    case (Gdefs =:= nil orelse Gdefs =:= []) of
        true -> M;
        false -> xa_obj_coff_global_set(al_cdr(Gdefs), al_put(M, xa_obj_sym_name(al_car(Gdefs)), true))
    end.

%% Index local symbol definitions (name -> (sec-sym-idx . offset)) for resolving internal relocations.
xa_obj_coff_index_locals(Locals, M) ->
    case (Locals =:= nil orelse Locals =:= []) of
        true -> M;
        false ->
            S = al_car(Locals),
            Nm = xa_obj_sym_name(S),
            Sidx = xa_obj_coff_sec_sym_idx(xa_obj_sym_sec(S)),
            Off = xa_obj_sym_off(S),
            xa_obj_coff_index_locals(al_cdr(Locals), al_put(M, Nm, al_cons(Sidx, Off)))
    end.

%% Filter local non-dot symbols that are not already in gset.
xa_obj_coff_filter_locals(Locals, Gset, Acc) ->
    case (Locals =:= nil orelse Locals =:= []) of
        true -> lists:reverse(Acc);
        false ->
            S = al_car(Locals),
            Nm = xa_obj_sym_name(S),
            case (al_truthy(xa_obj_dot_lbl_p(Nm)) orelse maps:is_key(Nm, Gset)) of
                true -> xa_obj_coff_filter_locals(al_cdr(Locals), Gset, Acc);
                false -> xa_obj_coff_filter_locals(al_cdr(Locals), Gset, al_cons(S, Acc))
            end
    end.

%% Emit symbol table entries for a list of defined symbols (locals or globals).
xa_obj_coff_emit_def_syms(Syms, Sclass, Idx, StrRev, StrOff, Acc) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> [Idx, StrRev, StrOff, Acc];
        false ->
            S = al_car(Syms),
            Nm = xa_obj_sym_name(S),
            Secn = xa_obj_coff_sec_num(xa_obj_sym_sec(S)),
            Off = xa_obj_sym_off(S),
            Kind = xa_obj_sym_kind(S),
            Sty = case ((Kind =:= func) orelse (Kind =:= "func")) of
                true -> 32;
                false -> 0
            end,
            R = xa_obj_coff_push_sym(Nm, Off, Secn, Sty, Sclass, 0, StrRev, StrOff, Acc),
            xa_obj_coff_emit_def_syms(
                al_cdr(Syms),
                Sclass,
                al_wrap((Idx + 1)),
                al_nth(1, R),
                al_nth(2, R),
                al_nth(0, R)
            )
    end.

%% Emit symbol table entries for external undefined symbols and populate ext-idx-m (name -> sym-idx).
xa_obj_coff_emit_ext_syms(Exts, Idx, ExtM, StrRev, StrOff, Acc) ->
    case (Exts =:= nil orelse Exts =:= []) of
        true -> [Idx, ExtM, StrRev, StrOff, Acc];
        false ->
            Nm = al_car(Exts),
            case maps:is_key(Nm, ExtM) of
                true -> xa_obj_coff_emit_ext_syms(al_cdr(Exts), Idx, ExtM, StrRev, StrOff, Acc);
                false ->
                    R = xa_obj_coff_push_sym(Nm, 0, 0, 0, 2, 0, StrRev, StrOff, Acc),
                    xa_obj_coff_emit_ext_syms(
                        al_cdr(Exts),
                        al_wrap((Idx + 1)),
                        al_put(ExtM, Nm, Idx),
                        al_nth(1, R),
                        al_nth(2, R),
                        al_nth(0, R)
                    )
            end
    end.

%% Resolve .text relocations into (relocs . patch-map) for inline COFF REL32* patching.
xa_obj_coff_proc_trelocs(Trelocs, TextSz, LocalM, ExtM, PatchM, Acc) ->
    case (Trelocs =:= nil orelse Trelocs =:= []) of
        true -> al_cons(lists:reverse(Acc), PatchM);
        false ->
            R = al_car(Trelocs),
            Off = xa_obj_tr_off(R),
            Skind = xa_obj_tr_skind(R),
            Sname = xa_obj_tr_sname(R),
            Addend = xa_obj_tr_addend(R),
            Nextoff = xa_obj_tr_nextoff(R),
            Delta = case (Nextoff > Off) of
                true -> al_wrap((Nextoff - Off));
                false -> 4
            end,
            Trailing = al_wrap((Delta - 4)),
            case ((Off < 0) orelse ((Off + 4) > TextSz)) of
                true -> error(("xa-obj-coff-emit: .text reloc offset out of bounds: " ++ al_str(Off)));
                false -> case ((Trailing < 0) orelse (Trailing > 5)) of
                    true -> error(("xa-obj-coff-emit: unsupported COFF REL32 trailing byte count: " ++ al_str(Trailing)));
                    false -> Rtype = al_wrap((4 + Trailing)),
                    case ((Skind =:= ext) orelse (Skind =:= "ext")) of
                        true ->
                            Sidx = maps:get(Sname, ExtM, nil),
                            case (Sidx =:= nil orelse Sidx =:= []) of
                                true -> error(("xa-obj-coff-emit: undefined external symbol: " ++ Sname));
                                false ->
                                    Pm1 = case (not (Addend =:= 0)) of
                                        true -> xa_obj_coff_patch_u32(PatchM, Off, Addend);
                                        false -> PatchM
                                    end,
                                    xa_obj_coff_proc_trelocs(
                                        al_cdr(Trelocs),
                                        TextSz,
                                        LocalM,
                                        ExtM,
                                        Pm1,
                                        al_cons([Off, Sidx, Rtype], Acc)
                                    )
                            end;
                        false ->
                            Hit = maps:get(Sname, LocalM, nil),
                            case (Hit =:= nil orelse Hit =:= []) of
                                true -> error(("xa-obj-coff-emit: undefined local symbol: " ++ Sname));
                                false ->
                                    Sidx_1 = al_car(Hit),
                                    Inl = (al_cdr(Hit) + Addend),
                                    Pm1_1 = xa_obj_coff_patch_u32(PatchM, Off, Inl),
                                    xa_obj_coff_proc_trelocs(
                                        al_cdr(Trelocs),
                                        TextSz,
                                        LocalM,
                                        ExtM,
                                        Pm1_1,
                                        al_cons([Off, Sidx_1, Rtype], Acc)
                                    )
                            end
                    end
                end
            end
    end.

%% Resolve .data 64-bit relocations into (relocs . patch-map) for inline COFF ADDR64 patching.
xa_obj_coff_proc_drelocs(Drelocs, DataSz, LocalM, ExtM, PatchM, Acc) ->
    case (Drelocs =:= nil orelse Drelocs =:= []) of
        true -> al_cons(lists:reverse(Acc), PatchM);
        false ->
            R = al_car(Drelocs),
            Off = xa_obj_dr_off(R),
            Skind = xa_obj_dr_skind(R),
            Sname = xa_obj_dr_sname(R),
            Addend = xa_obj_dr_addend(R),
            case ((Off < 0) orelse ((Off + 8) > DataSz)) of
                true -> error(("xa-obj-coff-emit: .data reloc offset out of bounds: " ++ al_str(Off)));
                false -> case ((Skind =:= ext) orelse (Skind =:= "ext")) of
                    true -> Sidx = maps:get(Sname, ExtM, nil),
                    case (Sidx =:= nil orelse Sidx =:= []) of
                        true -> error(("xa-obj-coff-emit: undefined external .data symbol: " ++ Sname));
                        false ->
                            Pm1 = xa_obj_coff_patch_u64(PatchM, Off, Addend),
                            xa_obj_coff_proc_drelocs(al_cdr(Drelocs), DataSz, LocalM, ExtM, Pm1, al_cons([Off, Sidx, 1], Acc))
                    end;
                    false -> Hit = maps:get(Sname, LocalM, nil),
                    case (Hit =:= nil orelse Hit =:= []) of
                        true -> error(("xa-obj-coff-emit: undefined local .data symbol: " ++ Sname));
                        false ->
                            Sidx_1 = al_car(Hit),
                            Inl = (al_cdr(Hit) + Addend),
                            Pm1_1 = xa_obj_coff_patch_u64(PatchM, Off, Inl),
                            xa_obj_coff_proc_drelocs(
                                al_cdr(Drelocs),
                                DataSz,
                                LocalM,
                                ExtM,
                                Pm1_1,
                                al_cons([Off, Sidx_1, 1], Acc)
                            )
                    end
                end
            end
    end.

%% Emit a COFF relocation table (prepending NRELOC_OVFL sentinel when count >= 65535).
xa_obj_coff_push_relocs_loop(Rels, Acc) ->
    case (Rels =:= nil orelse Rels =:= []) of
        true -> Acc;
        false ->
            R = al_car(Rels),
            xa_obj_coff_push_relocs_loop(
                al_cdr(Rels),
                xa_obj_coff_push_reloc(al_nth(0, R), al_nth(1, R), al_nth(2, R), Acc)
            )
    end.

%% Emit a full COFF section relocation table with NRELOC_OVFL support.
xa_obj_coff_push_reloc_tbl(Rels, Nrels, Acc) ->
    A1 = case (Nrels >= 65535) of
        true -> xa_obj_coff_push_reloc(al_wrap((Nrels + 1)), 0, 0, Acc);
        false -> Acc
    end,
    xa_obj_coff_push_relocs_loop(Rels, A1).

%% Return total byte size of a COFF relocation table (including optional NRELOC_OVFL sentinel).
xa_obj_coff_reloc_tbl_sz(Nrels) ->
    case (Nrels =:= 0) of
        true -> 0;
        false ->
            al_wrap((case (Nrels >= 65535) of
    true -> al_wrap((Nrels + 1));
    false -> Nrels
end * 10))
    end.

%% Emit a complete PE/COFF AMD64 .obj byte list from an already-pruned x86-64 ObjBundle and optional DWARF 4 section
%% list `dsecs`. Keeps `.text`, `.rdata`, `.data`, `.bss`, `.xdata`, and `.pdata` section bytes identical whether
%% `dsecs` is nil or not.
% local
xa_obj_coff_emit_with_dsecs(Bundle, Dsecs) ->
    TextPayload = xa_obj_b_text(Bundle),
    TextSz = xa_obj_coff_payload_len(TextPayload),
    DataPayload = xa_obj_b_data(Bundle),
    DataSz = xa_obj_coff_payload_len(DataPayload),
    BssSz = xa_obj_b_bss(Bundle),
    TrelocsIn = xa_obj_b_trelocs(Bundle),
    DrelocsIn = xa_obj_b_drelocs(Bundle),
    LocalsIn = xa_obj_b_locals(Bundle),
    GlobalsIn = xa_obj_b_globals(Bundle),
    ExtsIn = xa_obj_b_exts(Bundle),
    UnwIn = case (xa_list_len(Bundle) > 15) of
        true -> al_nth(15, Bundle);
        false -> nil
    end,
    _ = xa_obj_coff_check_unwind(UnwIn, 0, TextSz),
    UnwRes = xa_obj_coff_build_unwind_loop(UnwIn, nil, 0, nil, 0, nil),
    XdataBytes = al_nth(0, UnwRes),
    XdataSz = al_nth(1, UnwRes),
    PdataBytes = al_nth(2, UnwRes),
    PdataSz = al_nth(3, UnwRes),
    Prelocs = al_nth(4, UnwRes),
    NpRels = xa_list_len(Prelocs),
    Ndw = xa_list_len(Dsecs),
    Nsec = al_wrap((6 + Ndw)),
    Gset = xa_obj_coff_global_set(GlobalsIn, #{}),
    LocalM = xa_obj_coff_index_locals(LocalsIn, #{}),
    Flocals = xa_obj_coff_filter_locals(LocalsIn, Gset, nil),
    NtRels = xa_list_len(TrelocsIn),
    NdRels = xa_list_len(DrelocsIn),
    Sr0 = xa_obj_coff_push_sym(".text", 0, 1, 0, 3, 1, nil, 4, nil),
    Sa0 = xa_obj_coff_push_aux_sec(TextSz, NtRels, 1, al_nth(0, Sr0)),
    Sr1 = xa_obj_coff_push_sym(".rdata", 0, 2, 0, 3, 1, al_nth(1, Sr0), al_nth(2, Sr0), Sa0),
    Sa1 = xa_obj_coff_push_aux_sec(0, 0, 2, al_nth(0, Sr1)),
    Sr2 = xa_obj_coff_push_sym(".data", 0, 3, 0, 3, 1, al_nth(1, Sr1), al_nth(2, Sr1), Sa1),
    Sa2 = xa_obj_coff_push_aux_sec(DataSz, NdRels, 3, al_nth(0, Sr2)),
    Sr3 = xa_obj_coff_push_sym(".bss", 0, 4, 0, 3, 1, al_nth(1, Sr2), al_nth(2, Sr2), Sa2),
    Sa3 = xa_obj_coff_push_aux_sec(BssSz, 0, 4, al_nth(0, Sr3)),
    Sr4 = xa_obj_coff_push_sym(".xdata", 0, 5, 0, 3, 1, al_nth(1, Sr3), al_nth(2, Sr3), Sa3),
    Sa4 = xa_obj_coff_push_aux_sec(XdataSz, 0, 5, al_nth(0, Sr4)),
    Sr5 = xa_obj_coff_push_sym(".pdata", 0, 6, 0, 3, 1, al_nth(1, Sr4), al_nth(2, Sr4), Sa4),
    Sa5 = xa_obj_coff_push_aux_sec(PdataSz, NpRels, 6, al_nth(0, Sr5)),
    Sdw = xa_obj_coff_push_dw_syms(Dsecs, 7, al_nth(1, Sr5), al_nth(2, Sr5), Sa5, nil),
    DwShnames = al_nth(3, Sdw),
    Srf = xa_obj_coff_push_sym("@feat.00", 0, -1, 0, 3, 0, al_nth(0, Sdw), al_nth(1, Sdw), al_nth(2, Sdw)),
    Sl = xa_obj_coff_emit_def_syms(
        Flocals,
        3,
        al_wrap((13 + al_wrap((2 * Ndw)))),
        al_nth(1, Srf),
        al_nth(2, Srf),
        al_nth(0, Srf)
    ),
    Sg = xa_obj_coff_emit_def_syms(GlobalsIn, 2, al_nth(0, Sl), al_nth(1, Sl), al_nth(2, Sl), al_nth(3, Sl)),
    Se = xa_obj_coff_emit_ext_syms(ExtsIn, al_nth(0, Sg), #{}, al_nth(1, Sg), al_nth(2, Sg), al_nth(3, Sg)),
    Nsyms = al_nth(0, Se),
    ExtM = al_nth(1, Se),
    StrRev = al_nth(2, Se),
    StrSz = al_nth(3, Se),
    SymBytes = lists:reverse(al_nth(4, Se)),
    TrPair = xa_obj_coff_proc_trelocs(TrelocsIn, TextSz, LocalM, ExtM, #{}, nil),
    Trelocs = al_car(TrPair),
    TpatchM = al_cdr(TrPair),
    DrPair = xa_obj_coff_proc_drelocs(DrelocsIn, DataSz, LocalM, ExtM, #{}, nil),
    Drelocs = al_car(DrPair),
    DpatchM = al_cdr(DrPair),
    HdrEnd = al_wrap((20 + al_wrap((Nsec * 40)))),
    TextPtr = case (TextSz > 0) of
        true -> HdrEnd;
        false -> 0
    end,
    AfterText = al_wrap((HdrEnd + TextSz)),
    TrelPtr = case (NtRels > 0) of
        true -> AfterText;
        false -> 0
    end,
    AfterTrel = al_wrap((AfterText + xa_obj_coff_reloc_tbl_sz(NtRels))),
    DataOff = xa_obj_elf_align(AfterTrel, 4),
    PadData = al_wrap((DataOff - AfterTrel)),
    DataPtr = case (DataSz > 0) of
        true -> DataOff;
        false -> 0
    end,
    AfterData = al_wrap((DataOff + DataSz)),
    DrelPtr = case (NdRels > 0) of
        true -> AfterData;
        false -> 0
    end,
    AfterDrel = al_wrap((AfterData + xa_obj_coff_reloc_tbl_sz(NdRels))),
    XdataOff = xa_obj_elf_align(AfterDrel, 4),
    PadXdata = al_wrap((XdataOff - AfterDrel)),
    XdataPtr = case (XdataSz > 0) of
        true -> XdataOff;
        false -> 0
    end,
    AfterXdata = al_wrap((XdataOff + XdataSz)),
    PdataOff = xa_obj_elf_align(AfterXdata, 4),
    PadPdata = al_wrap((PdataOff - AfterXdata)),
    PdataPtr = case (PdataSz > 0) of
        true -> PdataOff;
        false -> 0
    end,
    AfterPdata = al_wrap((PdataOff + PdataSz)),
    PrelPtr = case (NpRels > 0) of
        true -> AfterPdata;
        false -> 0
    end,
    AfterPrel = al_wrap((AfterPdata + xa_obj_coff_reloc_tbl_sz(NpRels))),
    DwLayRes = xa_obj_coff_layout_dw(Dsecs, AfterPrel, nil),
    SymPtr = al_car(DwLayRes),
    DwLays = al_cdr(DwLayRes),
    OutRev = begin
        _Th1 = nil,
        _Th2 = xa_obj_coff_push_fhdr(Nsec, SymPtr, Nsyms, _Th1),
        _Th3 = xa_obj_coff_push_shdr(".text", TextSz, TextPtr, TrelPtr, NtRels, 1615855648, _Th2),
        _Th4 = xa_obj_coff_push_shdr(".rdata", 0, 0, 0, 0, 1077936192, _Th3),
        _Th5 = xa_obj_coff_push_shdr(".data", DataSz, DataPtr, DrelPtr, NdRels, 3226468416, _Th4),
        _Th6 = xa_obj_coff_push_shdr(".bss", BssSz, 0, 0, 0, 3226468480, _Th5),
        _Th7 = xa_obj_coff_push_shdr(".xdata", XdataSz, XdataPtr, 0, 0, 1076887616, _Th6),
        _Th8 = xa_obj_coff_push_shdr(".pdata", PdataSz, PdataPtr, PrelPtr, NpRels, 1076887616, _Th7),
        _Th9 = xa_obj_coff_push_dw_shdrs(DwShnames, DwLays, _Th8),
        _Th10 = xa_obj_coff_push_payload_patched(TextPayload, TpatchM, _Th9),
        _Th11 = xa_obj_coff_push_reloc_tbl(Trelocs, NtRels, _Th10),
        _Th12 = xa_obj_elf_push_zeros(PadData, _Th11),
        _Th13 = xa_obj_coff_push_payload_patched(DataPayload, DpatchM, _Th12),
        _Th14 = xa_obj_coff_push_reloc_tbl(Drelocs, NdRels, _Th13),
        _Th15 = xa_obj_elf_push_zeros(PadXdata, _Th14),
        _Th16 = xa_obj_elf_push_bytes_list(XdataBytes, _Th15),
        _Th17 = xa_obj_elf_push_zeros(PadPdata, _Th16),
        _Th18 = xa_obj_elf_push_bytes_list(PdataBytes, _Th17),
        _Th19 = xa_obj_coff_push_reloc_tbl(Prelocs, NpRels, _Th18),
        _Th20 = xa_obj_coff_push_dw_bodies(Dsecs, DwLays, _Th19),
        _Th21 = xa_obj_elf_push_bytes_list(SymBytes, _Th20),
        _Th22 = xa_obj_elf_push_u32(StrSz, _Th21),
        xa_obj_elf_push_bytes_list(lists:reverse(StrRev), _Th22)
    end,
    lists:reverse(OutRev).

%% Emit a complete PE/COFF AMD64 .obj byte list from an x86-64 ObjBundle (with optional 16th unwind field).
xa_obj_coff_emit(Bundle0) ->
    xa_obj_coff_emit_with_dsecs(xa_obj_prune_bss_bundle(Bundle0), nil).

%% Win64-safe `xa_qs_chk` / `xa_qs_slow` / `xa_qs_fix` routines (forward IR): pure user-space x86-64 with
%% `lock cmpxchg` + `pause` spinwait, zero `gs:` TLS accesses, zero Linux syscalls, preserving RFLAGS and every
%% register. Both `xa_qs_chk` and `xa_qs_slow` open with `push rbp; mov rbp, rsp` (which leaves RFLAGS untouched)
%% so the SEH unwind collector emits exact `SET_FPREG` + `PUSH_NONVOL` records; `xa_qs_fix` is a frameless leaf.
xa_obj_coff_qs_routines_ir() ->
    Pushfq = bytes_byte(156),
    Popfq = bytes_byte(157),
    A0 = xa_asm(
        nil,
        label("xa_qs_chk"),
        push(5),
        mov_rr(5, 4),
        ascii(Pushfq),
        push(0),
        mov_rrip(0, "xa_qs_state"),
        test_rr(0, 0),
        jcc("e", ".Lxa_qs_call_slow"),
        label(".Lxa_qs_ret"),
        pop(0),
        ascii(Popfq),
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
    ),
    xa_qs_fix_ir(A0).

%% Emit Win64 `xa_init_program` plus lazy 8B/cell global-DAG static quote data (`xqp_all`, `.bss` `xa_qs_cells`)
%% and `xa_qs_chk`/`xa_qs_slow`/`xa_qs_fix`, returning `(modf init-ir qs-data)` (zero overhead when no static quotes).
xa_obj_coff_init_program_ir_qs(Cmod, TopFn, TcR15P) ->
    Qmod0 = xa_cmod_upd(Cmod, ':code', nil, ':cold', nil),
    Sq = case al_truthy(xa_cmod_sandbox_p(Qmod0)) of
        true -> nil;
        false -> xa_qs_static_quos(lists:reverse(xa_cmod_xcmquos(Qmod0)), nil)
    end,
    case (Sq =:= nil orelse Sq =:= []) of
        true ->
            Ipr = xa_obj_x64_init_program_ir_opts(Cmod, TopFn, TcR15P),
            [al_car(Ipr), al_cdr(Ipr), nil];
        false ->
            St0 = al_vec([Qmod0, #{}, nil, 0, #{}, nil, 0, #{}, #{}, nil, 0]),
            Ir = xa_qs_images_loop(Sq, nil, St0),
            St1 = al_at(Ir, 1),
            Qmod1 = al_at(St1, 0),
            Ncells = al_at(St1, 10),
            Eager = xa_qs_eager_quos(lists:reverse(xa_cmod_xcmquos(Qmod1)), xa_qs_qid_set(Sq, #{}), nil),
            Ipr_1 = xa_obj_x64_init_program_ir_for(Qmod1, Eager, TopFn, TcR15P),
            Packed = bytes_concat(lists:reverse(al_at(St1, 9))),
            Qsd = xa_qs_data(al_at(Ir, 0), al_at(St1, 5), lists:reverse(al_at(St1, 2)), Packed, Ncells, Qmod1),
            [al_car(Ipr_1), xa_append_fast(al_cdr(Ipr_1), xa_obj_coff_qs_routines_ir()), Qsd]
    end.

%% Convert a section payload (binary string or list of byte ints) to a binary string.
% local
xa_obj_coff_as_str(Payload) ->
    case is_list(Payload) of
        true -> Payload;
        false -> xa_dwc_bytes(lists:reverse(Payload))
    end.

%% Map logical DWARF relocation target symbol to its COFF section symbol table index (sections 7..14 = syms 12..26).
% local
xa_obj_coff_dw_target_sym(K) ->
    case (K =:= text) of
        true -> 0;
        false -> case (K =:= abbrev) of
            true -> 12;
            false -> case (K =:= info) of
                true -> 14;
                false -> case (K =:= line) of
                    true -> 16;
                    false -> case (K =:= ranges) of
                        true -> 18;
                        false -> case (K =:= frame) of
                            true -> 22;
                            false -> case (K =:= loc) of
                                true -> 24;
                                false -> case (K =:= str) of
                                    true -> 26;
                                    false -> error(("xa-obj-coff-emit-dbg: unknown DWARF reloc target: " ++ al_str(K)))
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Convert DWARF relocs `(off ty tgt addend)` into `(coff-rels . patch-map)` using ADDR64 (1) and SECREL (11),
%% failing closed if a relocation type is unknown or its patched bytes fall outside `[0, sec-sz]`.
% local
xa_obj_coff_proc_dw_rels(Rels, SecSz, PatchM, Acc) ->
    case (Rels =:= nil orelse Rels =:= []) of
        true -> al_cons(lists:reverse(Acc), PatchM);
        false ->
            R = al_car(Rels),
            Off = al_nth(0, R),
            Ty = al_nth(1, R),
            Sidx = xa_obj_coff_dw_target_sym(al_nth(2, R)),
            Add = al_nth(3, R),
            W = case (Ty =:= 1) of
                true -> 8;
                false -> case (Ty =:= 10) of
                    true -> 4;
                    false -> error(("xa-obj-coff-emit-dbg: unsupported DWARF reloc type: " ++ al_str(Ty)))
                end
            end,
            _Bchk = case (is_number(Off) andalso (Off >= 0) andalso (Off =< al_wrap((SecSz - W)))) of
                true -> true;
                false -> error(("xa-obj-coff-emit-dbg: DWARF reloc offset out of bounds: " ++ al_str(Off)))
            end,
            Rtype = case (Ty =:= 1) of
                true -> 1;
                false -> 11
            end,
            Pm1 = case (Ty =:= 1) of
                true -> xa_obj_coff_patch_u64(PatchM, Off, Add);
                false -> xa_obj_coff_patch_u32(PatchM, Off, Add)
            end,
            xa_obj_coff_proc_dw_rels(al_cdr(Rels), SecSz, Pm1, al_cons([Off, Sidx, Rtype], Acc))
    end.

%% Public entry point for validating and lowering DWARF relocations `(off ty tgt addend)` against section size `sec-sz`.
xa_obj_coff_dw_rels_check(Rels, SecSz) ->
    xa_obj_coff_proc_dw_rels(Rels, SecSz, #{}, nil).

%% Build all 8 DWARF 4 section records for Win64 COFF from assembled `.text`/`.data`, ObjBundle symbols, `-g` spec
%% and optional `extra` (`#(xdbg-tbl dctx funs ftypes)` for locals, statement lines, inlined frames and structs).
%% Returns a list of 8 records `(name payload patch-map relocs align-chars)` for `.debug_abbrev`..`.debug_str`.
% local
% !caps: (!fs-ro !try)
xa_obj_coff_build_dwarf(TextS, DataS, Locals, Globals, Dbg, Extra) ->
    Bs = xa_dwo_m_bundle_syms((Locals ++ Globals), DataS, #{}, #{}, nil),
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
        xa_dw_scan_rt_sources(Rsrcs, 1, #{}, nil),
        al_wrap((al_len(Rsrcs) + 1))
    ]),
    Fs = xa_dw_fill_lines(
        xa_dw_fn_records(xa_dwc_isort(maps:keys(Lmap)), al_len(TextS), Ctx, nil),
        al_at(Sc, 2)
    ),
    Ufs = xa_dw_filter_user(Fs, true, nil),
    Rfs = xa_dw_filter_user(Fs, nil, nil),
    Disp = xa_dw_display(Dbg),
    Ex = xa_dwo_build_extra(Ufs, TextS, Sc, Extra, nil, nil, xa_dw_scan_structs(Usrcs)),
    Uss = al_car(Ex),
    Uext = al_cdr(Ex),
    LocS = case (is_tuple(Uext) andalso element(1, Uext) =:= al_vec) of
        true -> al_at(Uext, 4);
        false -> ""
    end,
    L1 = xa_dwo_line(Ufs, al_at(Disp, 1), Uss, 0),
    L1b = xa_dwo_bytes(L1),
    L2 = xa_dwo_line(Rfs, (al_at(Disp, 3) ++ ["<alien-runtime>"]), nil, al_len(L1b)),
    LineS = (L1b ++ xa_dwo_bytes(L2)),
    Rg1 = xa_dw_ranges(xa_dwo_rel_runs(Ufs), nil),
    RgS = (Rg1 ++ xa_dw_ranges(xa_dwo_rel_runs(Rfs), nil)),
    I1 = xa_dwo_cu_info(
        Ufs,
        case al_null(al_at(Disp, 1)) of
            true -> "<unknown>";
            false -> al_car(al_at(Disp, 1))
        end,
        al_at(Disp, 0),
        0,
        0,
        0,
        Uext,
        xa_dw_strtab_new()
    ),
    I1b = al_at(I1, 0),
    I2 = xa_dwo_cu_info(
        Rfs,
        "<alien-runtime>",
        al_at(Disp, 2),
        al_len(Rg1),
        al_len(L1b),
        al_len(I1b),
        nil,
        al_at(I1, 1)
    ),
    InfoS = (I1b ++ al_at(I2, 0)),
    StrS = xa_dw_strtab_bytes(al_at(I2, 1)),
    A1 = xa_dwo_aranges(xa_dw_runs(Ufs, 0, nil, nil), 0, 0),
    A1b = xa_dwo_bytes(A1),
    A2 = xa_dwo_aranges(xa_dw_runs(Rfs, 0, nil, nil), al_len(I1b), al_len(A1b)),
    ArS = (A1b ++ xa_dwo_bytes(A2)),
    Fr = xa_dwc_debug_frame(TextS, 0, xa_dw_cfi_funcs(Fs, 0, nil), nil),
    FrS = al_at(Fr, 0),
    Ir = xa_obj_coff_proc_dw_rels((al_at(I1, 2) ++ al_at(I2, 2)), al_len(InfoS), #{}, nil),
    Lr = xa_obj_coff_proc_dw_rels((al_cdr(L1) ++ al_cdr(L2)), al_len(LineS), #{}, nil),
    Ar = xa_obj_coff_proc_dw_rels((al_cdr(A1) ++ al_cdr(A2)), al_len(ArS), #{}, nil),
    Frr = xa_obj_coff_proc_dw_rels(xa_dwo_frame_rel(al_at(Fr, 3), nil), al_len(FrS), #{}, nil),
    C1 = 1108344896,
    C8 = 1111490624,
    [
        [".debug_abbrev", xa_dw_abbrev(), #{}, nil, C1],
        [".debug_info", InfoS, al_cdr(Ir), al_car(Ir), C1],
        [".debug_line", LineS, al_cdr(Lr), al_car(Lr), C1],
        [".debug_ranges", RgS, #{}, nil, C1],
        [".debug_aranges", ArS, al_cdr(Ar), al_car(Ar), C1],
        [".debug_frame", FrS, al_cdr(Frr), al_car(Frr), C8],
        [".debug_loc", LocS, #{}, nil, C1],
        [".debug_str", StrS, #{}, nil, C1]
    ].

%% Emit COFF section + aux symbol entries for DWARF sections `dsecs` from section number `secn`, returning
%% `(str-rev str-off acc shdr-names)` with inline names for <= 8 bytes or `"/<str-table-offset>"` for > 8 bytes.
% local
xa_obj_coff_push_dw_syms(Dsecs, Secn, StrRev, StrOff, Acc, NamesRev) ->
    case (Dsecs =:= nil orelse Dsecs =:= []) of
        true -> [StrRev, StrOff, Acc, lists:reverse(NamesRev)];
        false ->
            Ds = al_car(Dsecs),
            Nm = al_nth(0, Ds),
            Sz = al_len(al_nth(1, Ds)),
            Nr = xa_list_len(al_nth(3, Ds)),
            Shname = case (al_len(Nm) =< 8) of
                true -> Nm;
                false -> ("/" ++ al_str(StrOff))
            end,
            _Nchk = case (al_len(Shname) =< 8) of
                true -> true;
                false -> error(("xa-obj-coff-emit-dbg: COFF /offset section name exceeds 8 bytes: " ++ Shname))
            end,
            Sr = xa_obj_coff_push_sym(Nm, 0, Secn, 0, 3, 1, StrRev, StrOff, Acc),
            Sa = xa_obj_coff_push_aux_sec(Sz, Nr, Secn, al_nth(0, Sr)),
            xa_obj_coff_push_dw_syms(
                al_cdr(Dsecs),
                al_wrap((Secn + 1)),
                al_nth(1, Sr),
                al_nth(2, Sr),
                Sa,
                al_cons(Shname, NamesRev)
            )
    end.

%% Compute `(file-off raw-ptr rel-ptr nrels pad)` layout tuples for DWARF sections `dsecs` starting at `pos`.
% local
xa_obj_coff_layout_dw(Dsecs, Pos, Acc) ->
    case (Dsecs =:= nil orelse Dsecs =:= []) of
        true -> al_cons(Pos, lists:reverse(Acc));
        false ->
            Ds = al_car(Dsecs),
            Sz = al_len(al_nth(1, Ds)),
            Nr = xa_list_len(al_nth(3, Ds)),
            Al = case (al_nth(4, Ds) =:= 1111490624) of
                true -> 8;
                false -> 4
            end,
            Off = xa_obj_elf_align(Pos, Al),
            Pad = al_wrap((Off - Pos)),
            Rptr = case (Sz > 0) of
                true -> Off;
                false -> 0
            end,
            AfterD = al_wrap((Off + Sz)),
            RelPtr = case (Nr > 0) of
                true -> AfterD;
                false -> 0
            end,
            RelSz = xa_obj_coff_reloc_tbl_sz(Nr),
            xa_obj_coff_layout_dw(
                al_cdr(Dsecs),
                al_wrap((AfterD + RelSz)),
                al_cons([Sz, Rptr, RelPtr, Nr, Pad, al_nth(4, Ds)], Acc)
            )
    end.

%% Push 40-byte COFF section headers for DWARF sections using their `/offset` string-table names.
% local
xa_obj_coff_push_dw_shdrs(Names, Lays, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            L = al_car(Lays),
            xa_obj_coff_push_dw_shdrs(
                al_cdr(Names),
                al_cdr(Lays),
                xa_obj_coff_push_shdr(
                    al_car(Names),
                    al_nth(0, L),
                    al_nth(1, L),
                    al_nth(2, L),
                    al_nth(3, L),
                    al_nth(5, L),
                    Acc
                )
            )
    end.

%% Push raw payloads (with inline reloc patches) and relocation tables for DWARF sections `dsecs`.
% local
xa_obj_coff_push_dw_bodies(Dsecs, Lays, Acc) ->
    case (Dsecs =:= nil orelse Dsecs =:= []) of
        true -> Acc;
        false ->
            Ds = al_car(Dsecs),
            L = al_car(Lays),
            _Th1 = Acc,
            _Th2 = xa_obj_elf_push_zeros(al_nth(4, L), _Th1),
            _Th3 = xa_obj_coff_push_payload_patched(al_nth(1, Ds), al_nth(2, Ds), _Th2),
            _Th4 = xa_obj_coff_push_reloc_tbl(al_nth(3, Ds), al_nth(3, L), _Th3),
            xa_obj_coff_push_dw_bodies(al_cdr(Dsecs), al_cdr(Lays), _Th4)
    end.

%% Emit a PE/COFF AMD64 .obj byte list with DWARF 4 debug sections (`.debug_abbrev`..`.debug_str`) and 0-byte
%% `.text`/`.data`/`.bss`/`.xdata`/`.pdata` section drift vs `xa-obj-coff-emit`.
% !caps: (!fs-ro !try)
xa_obj_coff_emit_dbg(Bundle0, Dbg, Extra) ->
    Bundle = xa_obj_prune_bss_bundle(Bundle0),
    Dsecs = xa_obj_coff_build_dwarf(
        xa_obj_coff_as_str(xa_obj_b_text(Bundle)),
        xa_obj_coff_as_str(xa_obj_b_data(Bundle)),
        xa_obj_b_locals(Bundle),
        xa_obj_b_globals(Bundle),
        Dbg,
        Extra
    ),
    xa_obj_coff_emit_with_dsecs(Bundle, Dsecs).

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_div(A, B) when is_integer(A), is_integer(B), B =/= 0 ->
    Q = A div B,
    case (A rem B =/= 0) andalso ((A < 0) =/= (B < 0)) of
        true -> Q - 1;
        false -> Q
    end;
al_div(A, B) when is_float(A), is_float(B) ->
    A / B.

al_mod(A, B) when is_integer(A), is_integer(B), B =/= 0 ->
    M = A rem B,
    case (M =/= 0) andalso ((M < 0) =/= (B < 0)) of
        true -> M + B;
        false -> M
    end.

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

