% [Alien pure view (erlang) | 10 fns, 0 structs | 1 effectful]
-module(alien_mod).
-export([xa_dwa_word/2, xa_dwa_sext/2, xa_dwa_branch/4, xa_dwa_addsub_imm/1, xa_dwa_cls_branch/1, xa_dwa_cls_imm/1, xa_dwa_cls_ldst/1, xa_dwa_decode/3, xa_dwarf_a64_link/5, xa_compile_air_a64_elf_dbg/9]).

%% The 32-bit word at offset `i` of `s`.
xa_dwa_word(S, I) ->
    (al_at(S, I) bor (al_wrap((al_at(S, al_wrap((I + 1))) bsl 8)) bor (al_wrap((al_at(S, al_wrap((I + 2))) bsl 16)) bor al_wrap((al_at(S, al_wrap((I + 3))) bsl 24))))).

%% Sign-extend the low `n` bits of `v`.
xa_dwa_sext(V, N) ->
    M = al_wrap((1 bsl (al_wrap((N - 1)) band 63))),
    case ((V band M) =:= 0) of
        true -> V;
        false -> al_wrap((V - al_wrap((M bsl 1))))
    end.

%% Branch record of kind `k` whose `n`-bit word offset field starts at bit `lo` of `w`.
xa_dwa_branch(W, K, Lo, N) ->
    xa_dwc_pk(
        4,
        K,
        al_wrap((al_wrap((4 * xa_dwa_sext(((W bsr (Lo band 63)) band al_wrap((al_wrap((1 bsl (N band 63))) - 1))), N))) - 4))
    ).

%% Amount of an `add`/`sub` (immediate) word: imm12, shifted left 12 when bit 22 is set.
xa_dwa_addsub_imm(W) ->
    Imm = ((W bsr 10) band 4095),
    case ((W band 4194304) =:= 0) of
        true -> Imm;
        false -> al_wrap((Imm bsl 12))
    end.

%% Classify a branch, exception or system word, or nil when it is none of them.
xa_dwa_cls_branch(W) ->
    case ((W band 4227858432) =:= 335544320) of
        true -> xa_dwa_branch(W, 9, 0, 26);
        false -> case ((W band 4227858432) =:= 2483027968) of
            true -> xa_dwa_branch(W, 18, 0, 26);
            false -> case ((W band 4278190096) =:= 1409286144) of
                true -> xa_dwa_branch(W, 10, 5, 19);
                false -> case ((W band 2113929216) =:= 872415232) of
                    true -> xa_dwa_branch(W, 10, 5, 19);
                    false -> case ((W band 2113929216) =:= 905969664) of
                        true -> xa_dwa_branch(W, 10, 5, 14);
                        false -> case ((W band 4294966303) =:= 3592355840) of
                            true -> xa_dwc_pk(4, 11, 0);
                            false -> case ((W band 4294966303) =:= 3594452992) of
                                true -> xa_dwc_pk(4, 18, xa_dwc_no_target());
                                false -> case ((W band 4294966303) =:= 3596550144) of
                                    true -> xa_dwc_pk(4, 8, 0);
                                    false -> case ((W band 4292870175) =:= 3558866944) of
                                        true -> xa_dwc_pk(4, 12, 0);
                                        false -> case ((W bsr 16) =:= 0) of
                                            true -> xa_dwc_pk(4, 12, 0);
                                            false -> nil
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Classify an `add`/`sub` (immediate) or logical (immediate) word that may name sp: the tracked frame forms, any
%% other write to sp (kind 13) or to x29 (kind 14), or nil.
xa_dwa_cls_imm(W) ->
    Rd = (W band 31),
    case (W =:= 2432697341) of
        true -> xa_dwc_pk(4, 5, 0);
        false -> case (W =:= 2432697279) of
            true -> xa_dwc_pk(4, 6, 0);
            false -> case ((W band 4286579711) =:= 3506439167) of
                true -> xa_dwc_pk(4, 3, xa_dwa_addsub_imm(W));
                false -> case ((W band 4286579711) =:= 2432697343) of
                    true -> xa_dwc_pk(4, 4, xa_dwa_addsub_imm(W));
                    false -> case (((W band 520093696) =:= 285212672) andalso ((W band 536870912) =:= 0) andalso (Rd =:= 31)) of
                        true -> xa_dwc_pk(4, 13, 0);
                        false -> case (((W band 528482304) =:= 301989888) andalso
                            (not ((W band 1610612736) =:= 1610612736)) andalso
                            (Rd =:= 31)) of
                            true -> xa_dwc_pk(4, 13, 0);
                            false -> case (((W band 469762048) =:= 268435456) andalso (Rd =:= 29)) of
                                true -> xa_dwc_pk(4, 14, 0);
                                false -> nil
                            end
                        end
                    end
                end
            end
        end
    end.

%% Classify a load/store word: the frame-record pair forms, any load into x29 (kind 14), any write-back to sp
%% (kind 13), or nil (plain).
xa_dwa_cls_ldst(W) ->
    Rt = (W band 31),
    Rn = ((W bsr 5) band 31),
    Rt2 = ((W bsr 10) band 31),
    Pair = ((W band 973078528) =:= 671088640),
    Load = (not ((W band 4194304) =:= 0)),
    case ((W band 4290805759) =:= 2843769853) of
        true -> xa_dwc_pk(4, 19, al_wrap((-8 * xa_dwa_sext(((W bsr 15) band 127), 7))));
        false -> case ((W band 4290805759) =:= 2831186941) of
            true -> xa_dwc_pk(4, 20, al_wrap((8 * xa_dwa_sext(((W bsr 15) band 127), 7))));
            false -> case (al_truthy(Pair) andalso al_truthy(Load) andalso ((Rt =:= 29) orelse (Rt2 =:= 29))) of
                true -> xa_dwc_pk(4, 14, 0);
                false -> case ((not al_truthy(Pair)) andalso
                    al_truthy(Load) andalso
                    (Rt =:= 29) andalso
                    ((W band 1006632960) =:= 939524096)) of
                    true -> xa_dwc_pk(4, 14, 0);
                    false -> case ((Rn =:= 31) andalso
                        al_truthy(Pair) andalso
                        (not ((W band 25165824) =:= 16777216)) andalso
                        (not ((W band 25165824) =:= 0))) of
                        true -> xa_dwc_pk(4, 13, 0);
                        false -> case ((Rn =:= 31) andalso
                            (not al_truthy(Pair)) andalso
                            ((W band 1006632960) =:= 939524096) andalso
                            ((W band 16777216) =:= 0) andalso
                            ((W band 2097152) =:= 0) andalso
                            ((W band 1024) =:= 1024)) of
                            true -> xa_dwc_pk(4, 13, 0);
                            false -> nil
                        end
                    end
                end
            end
        end
    end.

%% Decode the AArch64 instruction at offset `i` of `s` into a packed record (0 when it runs past `end`).
xa_dwa_decode(S, I, End) ->
    case (al_wrap((I + 4)) > End) of
        true -> 0;
        false ->
            W = xa_dwa_word(S, I),
            Op0 = ((W bsr 25) band 15),
            case ((Op0 band 14) =:= 10) of
                true -> B = xa_dwa_cls_branch(W),
                case (B =:= nil orelse B =:= []) of
                    true -> xa_dwc_pk(4, 0, 0);
                    false -> B
                end;
                false -> case ((Op0 band 14) =:= 8) of
                    true -> B_1 = xa_dwa_cls_imm(W),
                    case (B_1 =:= nil orelse B_1 =:= []) of
                        true -> xa_dwc_pk(4, 0, 0);
                        false -> B_1
                    end;
                    false -> case ((Op0 band 5) =:= 4) of
                        true -> B_2 = xa_dwa_cls_ldst(W),
                        case (B_2 =:= nil orelse B_2 =:= []) of
                            true -> xa_dwc_pk(4, 0, 0);
                            false -> B_2
                        end;
                        false -> case (((Op0 band 7) =:= 5) andalso ((W band 31) =:= 29)) of
                            true -> xa_dwc_pk(4, 14, 0);
                            false -> case ((W bsr 16) =:= 0) of
                                true -> xa_dwc_pk(4, 12, 0);
                                false -> xa_dwc_pk(4, 0, 0)
                            end
                        end
                    end
                end
            end
    end.

%% Final link of every AArch64 static ELF: an ordinary build gets `xa-be-a64-link-runtime-packed` unchanged; a module
%% flagged `:dbg` gets `#(xa-dwarf-capture parts funs)` instead, the linker parts having the x86-64 finisher's shape.
xa_dwarf_a64_link(Cmod, CodeChunks, RtData, Udata, JitNoteP) ->
    case al_null(xa_cmod_xcmdbg(Cmod)) of
        true -> xa_be_a64_link_runtime_packed(CodeChunks, RtData, Udata, JitNoteP);
        false ->
            al_vec([
                'xa-dwarf-capture',
                xa_be_a64_link_runtime_parts(CodeChunks, RtData, Udata, JitNoteP),
                xa_cmod_xcmfuns(Cmod)
            ])
    end.

%% `-g` twin of `xa-compile-air-a64-to-elf-full-prof`: compiles exactly as it does with the module flagged `:dbg`, then
%% appends DWARF 4 debug info, AArch64 CFI and a symbol table to the unchanged image (`dbg` as for
%% `xa-compile-air-m4b-elf-dbg`). Returns the finished ELF as one byte string.
% !caps: (!jit !io !fs-ro !try)
xa_compile_air_a64_elf_dbg(Forms, CapsStr, Shk, Prof, Pure, O2, Contracts, TraceFn, Dbg) ->
    Cmod0 = xa_be_a64_cmod_with_lse(
        xa_air_prep_cmod_opts(Forms, CapsStr, Shk, Prof, Pure, O2, Contracts, TraceFn, true),
        xa_be_a64_cli_lse_p()
    ),
    Cap = xa_be_a64_build_elf_from_cmod(xa_cmod_upd(Cmod0, ':dbg', true), Prof),
    case ((is_tuple(Cap) andalso element(1, Cap) =:= al_vec) andalso
        (al_at(Cap, 0) =:= 'xa-dwarf-capture')) of
        true -> xa_dwarf_elf_from_capture(Cap, Dbg, true);
        false -> error("-g: internal error: the AArch64 pipeline dropped the debug-info request")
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

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

