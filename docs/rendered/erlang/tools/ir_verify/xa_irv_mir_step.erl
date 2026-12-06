% [Alien pure view (erlang) | 60 fns, 0 structs | 4 effectful]
-module(alien_mod).
-export([xav_amir_step_inst/13, xav_vk_fx_mask_loop/3, xav_fx_vk_mask/2, xav_fx_vk_mask_loop/3, xav_vk_clobber_mask_loop/3, xav_amir_mv_cmov_ok_p/4, xav_amir_fallthrough_mv_marker_p/5, xav_amir_fallthrough_catch_ptr_p/3, xav_amir_catch_arena_unwind_p/3, xav_amir_catch_ret_tail_p/3, xav_rslots_drop_fx/1, xav_rslots_drop_fx_loop/2, xav_amir_lrip_ent/2, xav_amir_lrip_kill/3, xav_amir_lrip_step/3, xav_amir_lrip_prev/3, xav_amir_exec_blk/18, xav_amir_prop_edges/4, xav_amir_jtbl_find_mov/5, xav_amir_collect_xjta_loop/3, xav_amir_resolve_jtbl_tgts/7, xav_amir_build_jtbl_map/5, xav_amir_check_unclaimed_jtbl_lbls/3, xav_amir_check_unreached_jtbls/3, xav_amir_block_succs/9, xav_amir_make_edges_fx/11, xav_amir_cempty_blk/6, xav_amir_cnonempty_blk/6, xav_amir_cbound_blk/6, xav_fpm_put_facts/2, xav_amir_mark_facts/4, xav_amir_wl_loop/17, xav_amir_has_guard_p/2, xav_amir_verify_fn/4, xav_amir_dup_jtbl_names/3, xav_amir_dup_lbl_insts/3, xav_amir_dup_jtbl_fns/2, xav_amir_dup_lbl_fns/2, xav_amir_dup_lbl_err/1, xav_amir_collect_entries/2, xav_amir_verify_fns_loop/6, xav_ir_shape_err/4, xav_amir_jtbl_strs_ok_p/1, xav_amir_jtbls_shape_err/2, xav_amir_shape_err/1, xav_amir_dump_shape_err/1, xav_verify_air_form_rt/2, xav_verify_air_forms_rt/3, xav_verify_air_file_rt/2, xav_verify_air_file/1, xav_verify_lisp_air_o2_rt/5, xav_verify_lisp_air_rt/6]).

%% Step one AIR MIR instruction; enforces CFG, stack balance, and R1-R4 invariants!
% -spec xav_amir_step_inst(list(), any(), integer(), integer(), integer(), list(), string(), integer(), any(), boolean(), xai_str_int_map(), list(), xai_str_set()) -> any().
xav_amir_step_inst(Ins, PrevIns, PrevVk, PrevAux, PrevNfx, St, FnName, Idx, MetaNgc, IsJtblLast, L2b, RtTbls, CodeLbls) ->
    Op = al_car(Ins),
    Rsp = al_nth(0, St),
    Nslots = al_nth(1, St),
    Flags = al_nth(2, St),
    Amask = al_nth(3, St),
    R12b = al_nth(4, St),
    Vk = al_nth(5, St),
    Rslots = al_nth(6, St),
    Soffs = al_nth(7, St),
    Aux = al_nth(8, St),
    Nfx = al_nth(9, St),
    Fpm = al_nth(10, St),
    Framed = xav_flag_p(Flags, 1),
    HasPushi = xav_flag_p(Flags, 2),
    RbpSaved = xav_flag_p(Flags, 4),
    InGcPro = xav_flag_p(Flags, 512),
    StrictNoalloc = al_nth(0, RtTbls),
    {values, Rmask, Wmask, _Xrm, _Xwm} = xav_amir_rw_masks(Ins),
    {values, Mkind, Base, Disp, Width} = xav_amir_mem_info(Ins),
    IsWr = ((Mkind =:= 3) orelse (Mkind =:= 4) orelse (Mkind =:= 5)),
    IsFlt = (Mkind =:= 5),
    IsSibWr = (Mkind =:= 7),
    IsBd = ((Mkind >= 1) andalso (Mkind =< 5)),
    Be = case (al_truthy(IsBd) orelse al_truthy(IsSibWr)) of
        true -> xav_fp_base_ea(Base, Rsp, Framed, Fpm);
        false -> nil
    end,
    Fb = is_number(Be),
    Fea = case al_truthy(Fb) of
        true -> al_wrap((Be + Disp));
        false -> 0
    end,
    RbpOff = al_wrap((Fea + 8)),
    RbpEnd = al_wrap((RbpOff + Width)),
    EscErr = xav_amir_escape_err(Ins, Rsp, Framed, Fpm),
    TcEscErr = xav_amir_tc_escape_err(Ins, Fpm),
    TcWrErr = case (al_truthy(IsBd) andalso al_truthy(IsWr)) of
        true -> xav_amir_tc_write_err(Ins, Base, Disp, Width, Fpm, xav_amir_hlbl_p(Ins, PrevIns, L2b));
        false -> ""
    end,
    ImpErr = xav_amir_implicit_mem_err(Ins, Fpm),
    LlblEscErr = xav_amir_llbl_escape_err(Ins, PrevIns, Fpm, L2b),
    Tcbp = case (al_truthy(IsBd) andalso al_truthy(IsWr)) of
        true -> xav_fpm_tc_prov(Fpm, Base);
        false -> nil
    end,
    ElblEscErr = xav_amir_elbl_escape_err(Ins, Be, Tcbp, Fpm),
    MvrErr = case ((Op =:= 71) orelse (Op =:= 150)) of
        true -> xav_amir_root_word_store_err(Ins, al_nth(1, Ins), 8, Vk);
        false -> case ((is_list(Tcbp) andalso Tcbp =/= []) andalso
            (al_car(Tcbp) =:= tcb) andalso
            is_number(al_cdr(Tcbp)) andalso
            is_number(Disp) andalso
            (Disp >= -1000000000) andalso
            (Disp =< 1000000000)) of
            true -> xav_amir_root_word_store_err(Ins, al_wrap((al_cdr(Tcbp) + Disp)), Width, Vk);
            false -> ""
        end
    end,
    GcLo = al_wrap((-8 * al_wrap((Nslots + 1)))),
    Nhi = case (xav_hi(Flags) > Nslots) of
        true -> xav_hi(Flags);
        false -> Nslots
    end,
    GcHi = al_wrap((-8 * al_wrap((Nhi + 1)))),
    IsUncountedCsSave = case al_truthy(Framed) of
        true ->
            case al_truthy(HasPushi) of
                true ->
                    ((Nslots =:= 0) andalso
                        (Op =:= 3) andalso
                        (Base =:= 5) andalso
                        (((not (xav_amir_cs_saved_bit(al_nth(3, Ins)) =:= 0)) andalso
                                (not al_truthy(xav_flag_p(Flags, xav_amir_cs_saved_bit(al_nth(3, Ins))))) andalso
                                (not al_truthy(xav_flag_p(Flags, xav_amir_cs_dirty_bit(al_nth(3, Ins)))))) orelse
                            (((al_nth(3, Ins) =:= 12) orelse (al_nth(3, Ins) =:= 13)) andalso
                                (Disp =:= xav_amir_nhr_exp_off(Fpm, al_nth(3, Ins))) andalso
                                (not (Disp =:= 0)) andalso
                                (not al_truthy(xav_amir_nhr_saved_p(Fpm, al_nth(3, Ins)))) andalso
                                (not al_truthy(xav_amir_nhr_reg_dirty_p(Fpm, al_nth(3, Ins)))))));
                false -> nil
            end;
        false -> nil
    end,
    case ((Op =:= 46) orelse (Op =:= 47) orelse (Op =:= 48) orelse (Op =:= 49) orelse (Op =:= 50)) of
        true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": data pseudo-op " ++ al_str(Op) ++ " reached by control flow")};
        false -> case ((Op =:= 142) andalso (al_nth(1, Ins) =:= 5) andalso (al_nth(2, Ins) =:= -8)) of
            true -> xav_amir_count_store(Ins, St, FnName, Idx);
            false -> case (al_truthy(xav_flag_p(Flags, 1024)) andalso
                al_truthy(Framed) andalso
                ((Mkind =:= 1) orelse (Mkind =:= 2) orelse (Op =:= 72) orelse (Op =:= 73) orelse (Op =:= 74)) andalso
                al_truthy(Fb) andalso
                (MetaNgc > 0) andalso
                al_truthy(xav_amir_uninit_gc_read_p(Rslots, RbpOff, Width, MetaNgc))) of
                true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": read of a GC slot never written or left unscanned across a GC call")};
                false -> case (al_truthy(xav_flag_p(Flags, 1024)) andalso
                    al_truthy(Framed) andalso
                    (Op =:= 19) andalso
                    (MetaNgc > 0) andalso
                    al_truthy(xav_amir_uninit_gc_read_p(Rslots, al_wrap((Rsp + 8)), 8, MetaNgc))) of
                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": read of a GC slot never written or left unscanned across a GC call")};
                    false -> case (al_truthy(xav_flag_p(Flags, 1024)) andalso
                        al_truthy(Framed) andalso
                        (MetaNgc > 0) andalso
                        (not al_null(xav_amir_uncounted_gc_addr_off(Ins, Rsp, Framed, Fpm, MetaNgc, GcLo)))) of
                        true -> Loff = xav_amir_uncounted_gc_addr_off(Ins, Rsp, Framed, Fpm, MetaNgc, GcLo),
                        {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": address of GC slot [rbp" ++ al_str(Loff) ++ "] escapes outside the counted window (nslots=" ++ al_str(Nslots) ++ ")")};
                        false -> case ((Mkind =:= 2) andalso al_truthy(xav_fpm_tc_stack_load_p(Fpm, Base, Disp, Width))) of
                            true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": frame-derived address escapes into an XMM register")};
                            false -> case ((Mkind =:= 2) andalso al_truthy(xav_fpm_tc_ptr_load_p(Fpm, Base, Disp, Width))) of
                                true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": thread-context address escapes into an XMM register")};
                                false -> case ((Mkind =:= 2) andalso
                                    (al_truthy(xav_amir_llbl_reg_p(Fpm, Base)) orelse
                                        al_truthy(xav_tc_handler_load_p(xav_fpm_tc_prov(Fpm, Base), Disp, Width)))) of
                                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": local code label escapes into an XMM register")};
                                    false -> case (al_truthy(IsSibWr) andalso (not (Be =:= nil orelse Be =:= []))) of
                                        true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden SIB store via " ++ xav_reg_name(Base))};
                                        false -> case (al_truthy(IsSibWr) andalso (not al_null(xav_fp_base_ea(al_nth(2, Ins), Rsp, Framed, Fpm)))) of
                                            true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden SIB store with frame-derived index")};
                                            false -> case (al_truthy(IsBd) andalso (not al_truthy(Framed)) andalso al_truthy(Fb) andalso (Fea < Rsp)) of
                                                true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": unframed access [" ++ xav_reg_name(Base) ++ "+" ++ al_str(Disp) ++ "] below rsp")};
                                                false -> case (al_truthy(IsBd) andalso
                                                    (not al_truthy(Framed)) andalso
                                                    al_truthy(IsWr) andalso
                                                    al_truthy(Fb) andalso
                                                    al_truthy(case al_truthy(RbpSaved) of
                                                        true -> (al_wrap((Fea + Width)) > -8);
                                                        false -> (al_wrap((Fea + Width)) > 0)
                                                    end)) of
                                                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": unframed write overlaps saved rbp/caller frame")};
                                                    false -> case (al_truthy(IsBd) andalso (not al_truthy(Framed)) andalso al_truthy(IsWr) andalso (Base =:= 5)) of
                                                        true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": unframed write through caller [rbp+" ++ al_str(Disp) ++ "]")};
                                                        false -> case (al_truthy(IsWr) andalso (Be =:= raw)) of
                                                            true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": store through frame-derived address of unknown offset")};
                                                            false -> case (al_truthy(IsBd) andalso al_truthy(Framed) andalso al_truthy(Fb) andalso (Fea < Rsp)) of
                                                                true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": frame access below current rsp")};
                                                                false -> case (al_truthy(IsBd) andalso
                                                                    al_truthy(Framed) andalso
                                                                    al_truthy(IsWr) andalso
                                                                    al_truthy(Fb) andalso
                                                                    (RbpEnd > -8)) of
                                                                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R3/R4 write overlaps protected frame header/retaddr [rbp-8..+inf)")};
                                                                    false -> case (al_truthy(IsBd) andalso
                                                                        al_truthy(Framed) andalso
                                                                        al_truthy(IsWr) andalso
                                                                        al_truthy(Fb) andalso
                                                                        (not al_truthy(IsUncountedCsSave)) andalso
                                                                        al_truthy(xav_amir_soffs_overlap_p(maps:keys(Soffs), Soffs, RbpOff, RbpEnd))) of
                                                                        true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R3/R4 write overwrites saved callee-saved register slot")};
                                                                        false -> case (al_truthy(IsBd) andalso
                                                                            al_truthy(Framed) andalso
                                                                            al_truthy(HasPushi) andalso
                                                                            al_truthy(IsFlt) andalso
                                                                            al_truthy(Fb) andalso
                                                                            (Nhi > 0) andalso
                                                                            (RbpOff < -8) andalso
                                                                            (RbpEnd > GcHi)) of
                                                                            true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R2 violation: unboxed float/SIMD write overlaps GC-root slots")};
                                                                            false -> xav_amir_step_regs(
                                                                                Ins,
                                                                                PrevIns,
                                                                                PrevVk,
                                                                                PrevAux,
                                                                                PrevNfx,
                                                                                St,
                                                                                FnName,
                                                                                Idx,
                                                                                MetaNgc,
                                                                                IsJtblLast,
                                                                                L2b,
                                                                                RtTbls,
                                                                                CodeLbls,
                                                                                Rmask,
                                                                                Wmask,
                                                                                al_vec([Mkind, Base, Disp, Width, IsBd, IsWr, IsSibWr, IsUncountedCsSave]),
                                                                                al_vec([EscErr, TcEscErr, TcWrErr, ImpErr, LlblEscErr, ElblEscErr, MvrErr])
                                                                            )
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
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

%% Second check stage of xav-amir-step-inst: escape, TC-write, code-label and rip-label store/load, root-word and
%% r13/r12/rbp write checks, in their original order; `mi`/`errs` carry the first stage's memory facts and messages.
% local
% -spec xav_amir_step_regs(list(), any(), integer(), integer(), integer(), list(), string(), integer(), any(), boolean(), xai_str_int_map(), list(), xai_str_set(), integer(), integer(), any(), any()) -> any().
xav_amir_step_regs(Ins, PrevIns, PrevVk, PrevAux, PrevNfx, St, FnName, Idx, MetaNgc, IsJtblLast, L2b, RtTbls, CodeLbls, Rmask, Wmask, Mi, Errs) ->
    Op = al_car(Ins),
    Rsp = al_nth(0, St),
    Flags = al_nth(2, St),
    Amask = al_nth(3, St),
    R12b = al_nth(4, St),
    Fpm = al_nth(10, St),
    Framed = xav_flag_p(Flags, 1),
    RbpSaved = xav_flag_p(Flags, 4),
    Mkind = al_at(Mi, 0),
    Base = al_at(Mi, 1),
    IsWr = al_at(Mi, 5),
    IsSibWr = al_at(Mi, 6),
    EscErr = al_at(Errs, 0),
    TcEscErr = al_at(Errs, 1),
    TcWrErr = al_at(Errs, 2),
    ImpErr = al_at(Errs, 3),
    LlblEscErr = al_at(Errs, 4),
    ElblEscErr = al_at(Errs, 5),
    MvrErr = al_at(Errs, 6),
    case (not (EscErr =:= "")) of
        true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": " ++ EscErr)};
        false -> case (not (TcEscErr =:= "")) of
            true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": " ++ TcEscErr)};
            false -> case (not (TcWrErr =:= "")) of
                true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": " ++ TcWrErr)};
                false -> case (al_truthy(IsSibWr) andalso
                    ((not al_null(xav_fpm_tc_prov(Fpm, Base))) orelse
                        (not al_null(xav_fpm_tc_prov(Fpm, al_nth(2, Ins)))))) of
                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden SIB store into the thread context")};
                    false -> case (not (ImpErr =:= "")) of
                        true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": " ++ ImpErr)};
                        false -> case ((al_truthy(IsWr) andalso al_truthy(xav_amir_llbl_reg_p(Fpm, Base))) orelse
                            (al_truthy(IsSibWr) andalso
                                (al_truthy(xav_amir_llbl_reg_p(Fpm, Base)) orelse
                                    al_truthy(xav_amir_llbl_reg_p(Fpm, al_nth(2, Ins))))) orelse
                            ((Op =:= 17) andalso al_truthy(xav_amir_code_ref_p(al_nth(1, Ins), L2b)))) of
                            true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": store through a local code label or jump-table address")};
                            false -> case ((al_truthy(IsWr) andalso al_truthy(xav_amir_elbl_reg_p(Fpm, Base))) orelse
                                (al_truthy(IsSibWr) andalso
                                    (al_truthy(xav_amir_elbl_reg_p(Fpm, Base)) orelse
                                        al_truthy(xav_amir_elbl_reg_p(Fpm, al_nth(2, Ins)))))) of
                                true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": store through a rip-relative label address")};
                                false -> case ((((Mkind =:= 1) orelse (Mkind =:= 2)) andalso al_truthy(xav_amir_elbl_reg_p(Fpm, Base))) orelse
                                    ((Mkind =:= 6) andalso
                                        (al_truthy(xav_amir_elbl_reg_p(Fpm, Base)) orelse
                                            al_truthy(xav_amir_elbl_reg_p(Fpm, al_nth(3, Ins)))))) of
                                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": load through a rip-relative label address")};
                                    false -> case (not (LlblEscErr =:= "")) of
                                        true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": " ++ LlblEscErr)};
                                        false -> case (not (ElblEscErr =:= "")) of
                                            true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": " ++ ElblEscErr)};
                                            false -> case (not (MvrErr =:= "")) of
                                                true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": " ++ MvrErr)};
                                                false -> case ((not ((Wmask band 8192) =:= 0)) andalso (not al_truthy(xav_amir_nhr_saved_p(Fpm, 13)))) of
                                                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden write to nursery limit reg r13")};
                                                    false -> case ((not ((Wmask band 4096) =:= 0)) andalso
                                                        (not al_truthy(xav_amir_nhr_saved_p(Fpm, 12))) andalso
                                                        (not (((Op =:= 11) andalso
                                                                (al_nth(1, Ins) =:= 12) andalso
                                                                (al_nth(2, Ins) > 0) andalso
                                                                ((al_nth(2, Ins) band 7) =:= 0)) orelse
                                                            ((Op =:= 14) andalso
                                                                (al_nth(1, Ins) =:= 12) andalso
                                                                (not ((Amask band xav_bit(al_nth(2, Ins))) =:= 0)) andalso
                                                                (al_nth(3, Ins) > 0) andalso
                                                                ((al_nth(3, Ins) band 7) =:= 0)) orelse
                                                            ((Op =:= 1) andalso
                                                                (al_nth(1, Ins) =:= 12) andalso
                                                                (not ((R12b band xav_bit(al_nth(2, Ins))) =:= 0)))))) of
                                                        true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": unauthorized write to nursery pointer r12")};
                                                        false -> case ((not ((Wmask band 32) =:= 0)) andalso
                                                            (not (((Op =:= 1) andalso
                                                                    (al_nth(1, Ins) =:= 5) andalso
                                                                    (al_nth(2, Ins) =:= 4) andalso
                                                                    (not al_truthy(Framed)) andalso
                                                                    (Rsp =:= -8) andalso
                                                                    al_truthy(RbpSaved)) orelse
                                                                ((Op =:= 19) andalso (al_nth(1, Ins) =:= 5) andalso al_truthy(RbpSaved) andalso (Rsp =:= -8))))) of
                                                            true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": unauthorized write to frame pointer rbp")};
                                                            false -> xav_amir_step_cs(
                                                                Ins,
                                                                PrevIns,
                                                                PrevVk,
                                                                PrevAux,
                                                                PrevNfx,
                                                                St,
                                                                FnName,
                                                                Idx,
                                                                MetaNgc,
                                                                IsJtblLast,
                                                                L2b,
                                                                RtTbls,
                                                                CodeLbls,
                                                                Rmask,
                                                                Wmask,
                                                                Mi
                                                            )
                                                        end
                                                    end
                                                end
                                            end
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

%% Third stage of xav-amir-step-inst: rejects writes to unsaved callee-saved registers, then computes the dirty bits,
%% saved offsets, alloc/r12 masks, aux word and frame map that the opcode transfer stages consume.
% local
% -spec xav_amir_step_cs(list(), any(), integer(), integer(), integer(), list(), string(), integer(), any(), boolean(), xai_str_int_map(), list(), xai_str_set(), integer(), integer(), any()) -> any().
xav_amir_step_cs(Ins, PrevIns, PrevVk, PrevAux, PrevNfx, St, FnName, Idx, MetaNgc, IsJtblLast, L2b, RtTbls, CodeLbls, Rmask, Wmask, Mi) ->
    Op = al_car(Ins),
    Rsp = al_nth(0, St),
    Flags = al_nth(2, St),
    Amask = al_nth(3, St),
    R12b = al_nth(4, St),
    Vk = al_nth(5, St),
    Rslots = al_nth(6, St),
    Soffs = al_nth(7, St),
    Aux = al_nth(8, St),
    Fpm = al_nth(10, St),
    Framed = xav_flag_p(Flags, 1),
    Base = al_at(Mi, 1),
    Disp = al_at(Mi, 2),
    Width = al_at(Mi, 3),
    IsBd = al_at(Mi, 4),
    IsWr = al_at(Mi, 5),
    IsUncountedCsSave = al_at(Mi, 7),
    WCs = (Wmask band 49160),
    SavedCsRegs = (case al_truthy(xav_flag_p(Flags, 8)) of
    true -> 8;
    false -> 0
end bor (case al_truthy(xav_flag_p(Flags, 16)) of
    true -> 16384;
    false -> 0
end bor case al_truthy(xav_flag_p(Flags, 32)) of
    true -> 32768;
    false -> 0
end)),
    UnsavedW = (WCs band (SavedCsRegs bxor 65535)),
    case (not (UnsavedW =:= 0)) of
        true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R3/R4 violation: write to unsaved callee-saved reg " ++ xav_reg_name(xav_first_bit_loop(UnsavedW, 0)))};
        false ->
            IsRest3 = ((Op =:= 2) andalso
                (al_nth(1, Ins) =:= 3) andalso
                (al_nth(2, Ins) =:= 5) andalso
                maps:is_key(3, Soffs) andalso
                (al_nth(3, Ins) =:= maps:get(3, Soffs, nil))),
            IsRest14 = ((Op =:= 2) andalso
                (al_nth(1, Ins) =:= 14) andalso
                (al_nth(2, Ins) =:= 5) andalso
                maps:is_key(14, Soffs) andalso
                (al_nth(3, Ins) =:= maps:get(14, Soffs, nil))),
            IsRest15 = ((Op =:= 2) andalso
                (al_nth(1, Ins) =:= 15) andalso
                (al_nth(2, Ins) =:= 5) andalso
                maps:is_key(15, Soffs) andalso
                (al_nth(3, Ins) =:= maps:get(15, Soffs, nil))),
            F1 = case al_truthy(IsRest3) of
                true -> xav_flag_clr(Flags, 64);
                false -> case (not ((Wmask band 8) =:= 0)) of
                    true -> xav_flag_set(Flags, 64);
                    false -> Flags
                end
            end,
            F2 = case al_truthy(IsRest14) of
                true -> xav_flag_clr(F1, 128);
                false -> case (not ((Wmask band 16384) =:= 0)) of
                    true -> xav_flag_set(F1, 128);
                    false -> F1
                end
            end,
            F3 = case al_truthy(IsRest15) of
                true -> xav_flag_clr(F2, 256);
                false -> case (not ((Wmask band 32768) =:= 0)) of
                    true -> xav_flag_set(F2, 256);
                    false -> F2
                end
            end,
            F3b = case ((not ((Wmask band 512) =:= 0)) orelse
                (Op =:= 53) orelse
                (((Op =:= 71) orelse (Op =:= 150)) andalso
                    al_truthy(begin
                        Off = al_nth(1, Ins),
                        ((not is_number(Off)) orelse ((Off > 200) andalso (Off < 216)))
                    end)) orelse
                (al_truthy(IsBd) andalso
                    al_truthy(IsWr) andalso
                    al_truthy(xav_amir_tcb_mv_write_p(Fpm, Base, Disp, Width)))) of
                true -> xav_flag_clr(F3, 2048);
                false -> F3
            end,
            MvCmovP = xav_amir_mv_cmov_ok_p(
                PrevIns,
                Ins,
                case al_truthy(xav_flag_p(F3b, 4096)) of
                    true ->
                        case al_truthy(xav_flag_p(F3b, 8192)) of true -> xav_flag_p(F3b, 16384); false -> nil end;
                    false -> nil
                end,
                Vk
            ),
            F3c = case ((Op =:= 18) orelse
                (Op =:= 19) orelse
                (Op =:= 20) orelse
                (not ((Wmask band 16) =:= 0)) orelse
                (((Op =:= 71) orelse (Op =:= 150)) andalso
                    al_truthy(begin
                        Off_1 = al_nth(1, Ins),
                        (is_number(Off_1) andalso (Off_1 > 208) andalso (Off_1 < 232))
                    end)) orelse
                (al_truthy(IsBd) andalso
                    al_truthy(IsWr) andalso
                    al_truthy(xav_amir_tcb_mv_write_p(Fpm, Base, Disp, Width)))) of
                true -> xav_flag_clr(F3b, 28672);
                false -> case ((Op =:= 70) andalso
                    (al_nth(1, Ins) =:= 11) andalso
                    (al_nth(2, Ins) =:= 216) andalso
                    al_truthy(xav_flag_p(F3b, 4096))) of
                    true -> xav_flag_set(F3b, 8192);
                    false -> Fc0 = case (not ((Wmask band 2048) =:= 0)) of
                        true -> xav_flag_clr(F3b, 8192);
                        false -> F3b
                    end,
                    case ((not al_truthy(MvCmovP)) andalso (not ((Wmask band 262) =:= 0))) of
                        true -> xav_flag_clr(Fc0, 16384);
                        false -> Fc0
                    end
                end
            end,
            F4 = case (al_truthy(IsUncountedCsSave) andalso (not (xav_amir_cs_saved_bit(al_nth(3, Ins)) =:= 0))) of
                true -> xav_flag_set(F3c, xav_amir_cs_saved_bit(al_nth(3, Ins)));
                false -> F3c
            end,
            Soffs1 = case al_truthy(IsUncountedCsSave) of
                true -> al_put(Soffs, al_nth(3, Ins), Disp);
                false -> Soffs
            end,
            IsNhrSave12 = case al_truthy(IsUncountedCsSave) of true -> (al_nth(3, Ins) =:= 12); false -> nil end,
            IsNhrSave13 = case al_truthy(IsUncountedCsSave) of true -> (al_nth(3, Ins) =:= 13); false -> nil end,
            IsRest12 = ((Op =:= 2) andalso
                (al_nth(1, Ins) =:= 12) andalso
                (al_nth(2, Ins) =:= 5) andalso
                maps:is_key(12, Soffs) andalso
                (al_nth(3, Ins) =:= maps:get(12, Soffs, nil))),
            IsRest13 = ((Op =:= 2) andalso
                (al_nth(1, Ins) =:= 13) andalso
                (al_nth(2, Ins) =:= 5) andalso
                maps:is_key(13, Soffs) andalso
                (al_nth(3, Ins) =:= maps:get(13, Soffs, nil))),
            W12 = (not ((Wmask band 4096) =:= 0)),
            W13 = (not ((Wmask band 8192) =:= 0)),
            NhrCs0 = al_map_get_or(Fpm, 39, 0),
            NhrCs1 = case al_truthy(IsNhrSave12) of
                true -> (NhrCs0 bor 1);
                false -> case al_truthy(IsNhrSave13) of
                    true -> (NhrCs0 bor 2);
                    false -> NhrCs0
                end
            end,
            NhrCs2 = case al_truthy(IsRest12) of
                true -> (NhrCs1 band (4 bxor -1));
                false -> case (al_truthy(W12) andalso (not ((NhrCs1 band 1) =:= 0))) of
                    true -> (NhrCs1 bor 4);
                    false -> NhrCs1
                end
            end,
            NhrCs3 = case al_truthy(IsRest13) of
                true -> (NhrCs2 band (8 bxor -1));
                false -> case (al_truthy(W13) andalso (not ((NhrCs2 band 2) =:= 0))) of
                    true -> (NhrCs2 bor 8);
                    false -> NhrCs2
                end
            end,
            R12BorrowedP = (not ((NhrCs3 band 5) =:= 0)),
            Notw = ((Wmask bxor 65535) band 65535),
            Am1 = begin
                A0 = case al_truthy(R12BorrowedP) of
                    true -> (Amask band (Notw band (4096 bxor 65535)));
                    false -> ((Amask band Notw) bor 4096)
                end,
                case ((Op =:= 1) andalso (not ((Amask band xav_bit(al_nth(2, Ins))) =:= 0))) of
                    true -> (A0 bor xav_bit(al_nth(1, Ins)));
                    false -> case ((Op =:= 14) andalso
                        (not ((Amask band xav_bit(al_nth(2, Ins))) =:= 0)) andalso
                        (al_nth(3, Ins) >= 0) andalso
                        ((al_nth(3, Ins) band 7) =:= 0)) of
                        true -> (A0 bor xav_bit(al_nth(1, Ins)));
                        false -> A0
                    end
                end
            end,
            B1 = case (al_truthy(W12) orelse al_truthy(R12BorrowedP)) of
                true -> 0;
                false ->
                    B0 = (R12b band Notw),
                    case ((Op =:= 14) andalso
                        (not ((Amask band xav_bit(al_nth(2, Ins))) =:= 0)) andalso
                        (al_nth(3, Ins) > 0) andalso
                        ((al_nth(3, Ins) band 7) =:= 0)) of
                        true -> (B0 bor xav_bit(al_nth(1, Ins)));
                        false -> case ((Op =:= 11) andalso
                            (al_nth(2, Ins) > 0) andalso
                            ((al_nth(2, Ins) band 7) =:= 0) andalso
                            ((not ((Amask band xav_bit(al_nth(1, Ins))) =:= 0)) orelse
                                (not ((R12b band xav_bit(al_nth(1, Ins))) =:= 0)))) of
                            true -> (B0 bor xav_bit(al_nth(1, Ins)));
                            false -> B0
                        end
                    end
            end,
            Aux1 = xav_amir_fx_slot_load(
                xav_amir_step_aux(Ins, PrevIns, PrevAux, Aux, Vk, Amask, Wmask),
                Ins,
                Rsp,
                Framed,
                Rslots,
                Fpm
            ),
            Fpm0 = xav_amir_llbl_step(
                Ins,
                PrevIns,
                Fpm,
                xav_amir_cstack_step(
                    Ins,
                    Fpm,
                    xav_amir_cslot_fill_step(
                        Ins,
                        PrevIns,
                        Rsp,
                        Fpm,
                        xav_step_fpm(Ins, Rsp, Framed, xav_amir_pair_fpm(Ins, PrevIns, Fpm), Rmask, Wmask)
                    )
                ),
                L2b,
                Rmask,
                Wmask,
                CodeLbls
            ),
            Fpm1 = case (not (NhrCs3 =:= 0)) of
                true -> al_put(Fpm0, 39, NhrCs3);
                false -> case maps:is_key(39, Fpm0) of
                    true -> maps:remove(39, Fpm0);
                    false -> Fpm0
                end
            end,
            xav_amir_step_xfer(
                Ins,
                PrevIns,
                PrevVk,
                PrevAux,
                PrevNfx,
                St,
                FnName,
                Idx,
                MetaNgc,
                IsJtblLast,
                L2b,
                RtTbls,
                CodeLbls,
                al_vec([F4, Soffs1, Am1, B1, Aux1, Fpm1, MvCmovP]),
                Wmask
            )
    end.

%% Fourth stage of xav-amir-step-inst: dispatches the opcode-specific transfer (push/pop, rsp arithmetic, calls, or
%% control flow and every other instruction) in the original clause order.
% local
% -spec xav_amir_step_xfer(list(), any(), integer(), integer(), integer(), list(), string(), integer(), any(), boolean(), xai_str_int_map(), list(), xai_str_set(), any(), integer()) -> any().
xav_amir_step_xfer(Ins, PrevIns, PrevVk, PrevAux, PrevNfx, St, FnName, Idx, MetaNgc, IsJtblLast, L2b, RtTbls, CodeLbls, Nx, Wmask) ->
    Op = al_car(Ins),
    case ((Op =:= 18) orelse (Op =:= 20) orelse (Op =:= 19)) of
        true -> xav_amir_step_push_pop(
            Ins,
            PrevIns,
            PrevVk,
            PrevAux,
            PrevNfx,
            St,
            FnName,
            Idx,
            MetaNgc,
            IsJtblLast,
            L2b,
            RtTbls,
            CodeLbls,
            Nx,
            Wmask
        );
        false -> case (((Op =:= 1) andalso (al_nth(1, Ins) =:= 5) andalso (al_nth(2, Ins) =:= 4)) orelse
            ((Op =:= 1) andalso (al_nth(1, Ins) =:= 4) andalso (al_nth(2, Ins) =:= 5)) orelse
            ((Op =:= 12) andalso (al_nth(1, Ins) =:= 4)) orelse
            ((Op =:= 11) andalso (al_nth(1, Ins) =:= 4))) of
            true -> xav_amir_step_rsp(
                Ins,
                PrevIns,
                PrevVk,
                PrevAux,
                PrevNfx,
                St,
                FnName,
                Idx,
                MetaNgc,
                IsJtblLast,
                L2b,
                RtTbls,
                CodeLbls,
                Nx,
                Wmask
            );
            false -> case ((Op =:= 9) orelse (Op =:= 59)) of
                true -> xav_amir_step_call(
                    Ins,
                    PrevIns,
                    PrevVk,
                    PrevAux,
                    PrevNfx,
                    St,
                    FnName,
                    Idx,
                    MetaNgc,
                    IsJtblLast,
                    L2b,
                    RtTbls,
                    CodeLbls,
                    Nx,
                    Wmask
                );
                false -> xav_amir_step_ctl(
                    Ins,
                    PrevIns,
                    PrevVk,
                    PrevAux,
                    PrevNfx,
                    St,
                    FnName,
                    Idx,
                    MetaNgc,
                    IsJtblLast,
                    L2b,
                    RtTbls,
                    CodeLbls,
                    Nx,
                    Wmask
                )
            end
        end
    end.

%% Transfer for push r (18), push-i (20) and pop r (19): frame-slot, saved-register and prologue checks plus the
%% pushed or popped slot's value kind.
% local
% -spec xav_amir_step_push_pop(list(), any(), integer(), integer(), integer(), list(), string(), integer(), any(), boolean(), xai_str_int_map(), list(), xai_str_set(), any(), integer()) -> any().
xav_amir_step_push_pop(Ins, PrevIns, PrevVk, PrevAux, PrevNfx, St, FnName, Idx, MetaNgc, IsJtblLast, L2b, RtTbls, CodeLbls, Nx, Wmask) ->
    Op = al_car(Ins),
    Rsp = al_nth(0, St),
    Nslots = al_nth(1, St),
    Flags = al_nth(2, St),
    Vk = al_nth(5, St),
    Rslots = al_nth(6, St),
    Nfx = al_nth(9, St),
    Framed = xav_flag_p(Flags, 1),
    HasPushi = xav_flag_p(Flags, 2),
    RbpSaved = xav_flag_p(Flags, 4),
    InGcPro = xav_flag_p(Flags, 512),
    Nhi = case (xav_hi(Flags) > Nslots) of
        true -> xav_hi(Flags);
        false -> Nslots
    end,
    F4 = al_at(Nx, 0),
    Soffs1 = al_at(Nx, 1),
    Am1 = al_at(Nx, 2),
    B1 = al_at(Nx, 3),
    Aux1 = al_at(Nx, 4),
    Fpm1 = al_at(Nx, 5),
    case (Op =:= 18) of
        true -> R = al_nth(1, Ins),
        Nrsp = al_wrap((Rsp - 8)),
        Poff = al_wrap((Nrsp + 8)),
        case ((R =:= 5) andalso (al_truthy(Framed) orelse (not (Rsp =:= 0)) orelse al_truthy(RbpSaved))) of
            true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": non-canonical push rbp")};
            false -> case (al_truthy(Framed) andalso (not al_truthy(HasPushi)) andalso (Rsp =:= -8)) of
                true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R4 violation: framed prologue must start with push-i nslots")};
                false -> case (al_truthy(Framed) andalso
                    al_truthy(HasPushi) andalso
                    ((Poff > -16) orelse
                        al_truthy(xav_amir_soffs_overlap_p(maps:keys(Soffs1), Soffs1, Poff, al_wrap((Poff + 8)))))) of
                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R3/R4 violation: push overwrites protected frame slot")};
                    false -> Csb = xav_amir_cs_saved_bit(R),
                    IsProSave = case al_truthy(Framed) of
                        true ->
                            case al_truthy(HasPushi) of
                                true ->
                                    case al_truthy(InGcPro) of
                                        true ->
                                            case (Nslots > 0) of
                                                true ->
                                                    case (not (Csb =:= 0)) of
                                                        true ->
                                                            case (not al_truthy(xav_flag_p(F4, Csb))) of
                                                                true ->
                                                                    xav_amir_is_gc_slot_p(Framed, HasPushi, Nslots, Poff);
                                                                false -> nil
                                                            end;
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end,
                    Nfl = case ((R =:= 5) andalso
                        (not al_truthy(Framed)) andalso
                        (Rsp =:= 0) andalso
                        (not al_truthy(RbpSaved))) of
                        true -> xav_flag_set(F4, 4);
                        false -> case al_truthy(IsProSave) of
                            true -> xav_flag_set(F4, Csb);
                            false -> xav_flag_clr(F4, 512)
                        end
                    end,
                    Soffs2 = case al_truthy(IsProSave) of
                        true -> al_put(Soffs1, R, Poff);
                        false -> Soffs1
                    end,
                    Nrslots = case (al_truthy(Framed) andalso (not al_truthy(IsProSave)) andalso (Poff =< -16)) of
                        true ->
                            Rk = xav_vk_get(Vk, R),
                            case ((Rk =:= 2) orelse (Rk =:= 0)) of
                                true -> al_put(Rslots, Poff, true);
                                false -> case al_truthy(xav_nfx_p(Nfx, R)) of
                                    true -> al_put(Rslots, Poff, nfx);
                                    false -> case maps:is_key(Poff, Rslots) of
                                        true -> maps:remove(Poff, Rslots);
                                        false -> Rslots
                                    end
                                end
                            end;
                        false -> Rslots
                    end,
                    {values, true, xav_amir_mk_st(Nrsp, Nslots, Nfl, Am1, B1, Vk, Nrslots, Soffs2, Aux1, Nfx, Fpm1), nil}
                end
            end
        end;
        false -> case (Op =:= 20) of
            true -> Imm = al_nth(1, Ins),
            Nrsp_1 = al_wrap((Rsp - 8)),
            Poff_1 = al_wrap((Nrsp_1 + 8)),
            case (al_truthy(Framed) andalso (not al_truthy(HasPushi)) andalso (Rsp =:= -8)) of
                true -> NhrMeta = case (MetaNgc =:= 0) of
                    true -> xav_amir_nhr_hdr_meta(Imm);
                    false -> 0
                end,
                case (NhrMeta > 0) of
                    true -> Pfl = xav_hi_set(xav_flag_set(xav_flag_set(F4, 2), 512), 0),
                    {values, true, xav_amir_mk_st(Nrsp_1, 0, Pfl, Am1, B1, Vk, Rslots, Soffs1, Aux1, Nfx, al_put(Fpm1, 38, NhrMeta)), nil};
                    false -> case (Imm < 0) of
                        true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": negative prologue nslots " ++ al_str(Imm))};
                        false -> Pfl_1 = xav_hi_set(xav_flag_set(xav_flag_set(F4, 2), 512), Imm),
                        {values, true, xav_amir_mk_st(
    Nrsp_1,
    Imm,
    case ((MetaNgc > 0) andalso (Imm < MetaNgc)) of
        true -> xav_flag_set(Pfl_1, 1024);
        false -> Pfl_1
    end,
    Am1,
    B1,
    Vk,
    Rslots,
    Soffs1,
    Aux1,
    Nfx,
    Fpm1
), nil}
                    end
                end;
                false -> case (al_truthy(Framed) andalso
                    al_truthy(HasPushi) andalso
                    ((Poff_1 > -16) orelse
                        al_truthy(xav_amir_soffs_overlap_p(maps:keys(Soffs1), Soffs1, Poff_1, al_wrap((Poff_1 + 8)))))) of
                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R3/R4 violation: push-i overwrites protected frame slot")};
                    false -> Nfl_1 = xav_flag_clr(F4, 512),
                    Nrslots_1 = case (al_truthy(Framed) andalso (Poff_1 =< -16)) of
                        true ->
                            case (Imm =:= 7) of
                                true -> al_put(Rslots, Poff_1, nfx);
                                false -> case (al_mod(Imm, 8) =:= 0) of
                                    true -> case maps:is_key(Poff_1, Rslots) of
                                        true -> maps:remove(Poff_1, Rslots);
                                        false -> Rslots
                                    end;
                                    false -> al_put(Rslots, Poff_1, true)
                                end
                            end;
                        false -> Rslots
                    end,
                    {values, true, xav_amir_mk_st(Nrsp_1, Nslots, Nfl_1, Am1, B1, Vk, Nrslots_1, Soffs1, Aux1, Nfx, Fpm1), nil}
                end
            end;
            false -> case (Op =:= 19) of
                true -> R_1 = al_nth(1, Ins),
                Nrsp_2 = al_wrap((Rsp + 8)),
                case (R_1 =:= 4) of
                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden pop rsp")};
                    false -> case (Nrsp_2 > 0) of
                        true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": pop underflow (rsp > 0)")};
                        false -> case ((R_1 =:= 5) andalso ((not al_truthy(RbpSaved)) orelse (not (Rsp =:= -8)))) of
                            true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": non-canonical pop rbp")};
                            false -> case (al_truthy(Framed) andalso
                                al_truthy(case al_truthy(HasPushi) of
                                    true ->
                                        case (Nrsp_2 > -16) of
                                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                            _ ->
                                                case ((Nhi > 0) andalso (Nrsp_2 > al_wrap((-8 * al_wrap((Nhi + 2)))))) of
                                                    AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                                    _ ->
                                                        xav_amir_soffs_popped_p(maps:keys(Soffs1), Soffs1, al_wrap((Nrsp_2 + 8)))
                                                end
                                        end;
                                    false -> (Nrsp_2 > -8)
                                end)) of
                                true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R3/R4 violation: pop rises into protected frame slot")};
                                false -> case (al_truthy(RbpSaved) andalso (not (R_1 =:= 5)) andalso (Nrsp_2 > -8)) of
                                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R3/R4 violation: pop rises above saved rbp slot")};
                                    false -> Poff_2 = al_wrap((Rsp + 8)),
                                    Rtag = case (al_truthy(Framed) andalso (Poff_2 =< -16)) of
                                        true -> maps:get(Poff_2, Rslots, nil);
                                        false -> nil
                                    end,
                                    Nfl_2 = case (R_1 =:= 5) of
                                        true -> xav_flag_clr(F4, 2623);
                                        false -> xav_flag_clr(F4, 512)
                                    end,
                                    Nsoffs = case (R_1 =:= 5) of
                                        true -> #{};
                                        false -> Soffs1
                                    end,
                                    Nrslots_2 = case (al_truthy(Framed) andalso maps:is_key(Poff_2, Rslots)) of
                                        true -> maps:remove(Poff_2, Rslots);
                                        false -> Rslots
                                    end,
                                    PopVk = case ((R_1 =:= 5) orelse (not al_truthy(Framed))) of
                                        true -> 2;
                                        false -> case (Poff_2 > -16) of
                                            true -> 2;
                                            false -> case ((Rtag =:= nfx) orelse (Rtag =:= fx)) of
                                                true -> 1;
                                                false -> case (Rtag =:= uninit) of
                                                    true -> case ((not al_truthy(xav_flag_p(F4, 1024))) orelse
                                                        al_truthy(xav_amir_is_gc_slot_p(Framed, HasPushi, Nhi, Poff_2))) of
                                                        true -> 2;
                                                        false -> 3
                                                    end;
                                                    false -> case (not (Rtag =:= nil orelse Rtag =:= [])) of
                                                        true -> 2;
                                                        false -> 3
                                                    end
                                                end
                                            end
                                        end
                                    end,
                                    Nnfx = xav_nfx_put(
                                        Nfx,
                                        R_1,
                                        case al_truthy(Framed) of
                                            true ->
                                                ((not (R_1 =:= 5)) andalso (Poff_2 =< -16) andalso (Rtag =:= nfx));
                                            false -> nil
                                        end
                                    ),
                                    {values, true, xav_amir_mk_st(
    Nrsp_2,
    Nslots,
    Nfl_2,
    Am1,
    B1,
    xav_vk_set(Vk, R_1, PopVk),
    Nrslots_2,
    Nsoffs,
    Aux1,
    Nnfx,
    case (R_1 =:= 5) of
        true -> xav_amir_nhr_teardown_fpm(Fpm1);
        false -> Fpm1
    end
), nil}
                                end
                            end
                        end
                    end
                end;
                false -> nil
            end
        end
    end.

%% Transfer for the rsp/rbp frame moves (mov rbp,rsp / mov rsp,rbp) and rsp arithmetic (sub/add rsp, k).
% local
% -spec xav_amir_step_rsp(list(), any(), integer(), integer(), integer(), list(), string(), integer(), any(), boolean(), xai_str_int_map(), list(), xai_str_set(), any(), integer()) -> any().
xav_amir_step_rsp(Ins, PrevIns, PrevVk, PrevAux, PrevNfx, St, FnName, Idx, MetaNgc, IsJtblLast, L2b, RtTbls, CodeLbls, Nx, Wmask) ->
    Op = al_car(Ins),
    Rsp = al_nth(0, St),
    Nslots = al_nth(1, St),
    Flags = al_nth(2, St),
    Vk = al_nth(5, St),
    Rslots = al_nth(6, St),
    Nfx = al_nth(9, St),
    Framed = xav_flag_p(Flags, 1),
    HasPushi = xav_flag_p(Flags, 2),
    RbpSaved = xav_flag_p(Flags, 4),
    GcLo = al_wrap((-8 * al_wrap((Nslots + 1)))),
    Nhi = case (xav_hi(Flags) > Nslots) of
        true -> xav_hi(Flags);
        false -> Nslots
    end,
    F4 = al_at(Nx, 0),
    Soffs1 = al_at(Nx, 1),
    Am1 = al_at(Nx, 2),
    B1 = al_at(Nx, 3),
    Aux1 = al_at(Nx, 4),
    Fpm1 = al_at(Nx, 5),
    case ((Op =:= 1) andalso (al_nth(1, Ins) =:= 5) andalso (al_nth(2, Ins) =:= 4)) of
        true -> {values, true, xav_amir_mk_st(Rsp, Nslots, xav_flag_set(F4, 1), Am1, B1, Vk, Rslots, Soffs1, Aux1, Nfx, Fpm1), nil};
        false -> case ((Op =:= 1) andalso (al_nth(1, Ins) =:= 4) andalso (al_nth(2, Ins) =:= 5)) of
            true -> case (not (al_truthy(Framed) andalso al_truthy(RbpSaved))) of
                true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": illegal mov rsp, rbp")};
                false ->
                    {values, true, xav_amir_mk_st(
    -8,
    Nslots,
    xav_flag_clr(F4, 2619),
    Am1,
    B1,
    Vk,
    #{},
    #{},
    Aux1,
    Nfx,
    xav_amir_nhr_teardown_fpm(Fpm1)
), nil}
            end;
            false -> case ((Op =:= 12) andalso (al_nth(1, Ins) =:= 4)) of
                true -> K = al_nth(2, Ins),
                case (al_truthy(Framed) andalso (not al_truthy(HasPushi)) andalso (Rsp =:= -8)) of
                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R4 violation: framed prologue missing push-i nslots")};
                    false -> case ((K < 0) orelse (not ((K band 7) =:= 0))) of
                        true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": invalid sub rsp, " ++ al_str(K))};
                        false -> Nrsp = al_wrap((Rsp - K)),
                        Nrslots0 = case (al_truthy(Framed) andalso al_truthy(HasPushi) andalso (Nslots > 0)) of
                            true -> xav_amir_taint_gc_range(al_wrap((Nrsp + 8)), al_wrap((Rsp + 8)), GcLo, Rslots);
                            false -> Rslots
                        end,
                        Nrslots = case al_truthy(Framed) of
                            true -> xav_amir_uninit_below_window(al_wrap((Nrsp + 8)), al_wrap((Rsp + 8)), Nslots, Nrslots0, nil);
                            false -> Nrslots0
                        end,
                        {values, true, xav_amir_mk_st(Nrsp, Nslots, xav_flag_clr(F4, 512), Am1, B1, Vk, Nrslots, Soffs1, Aux1, Nfx, Fpm1), nil}
                    end
                end;
                false -> case ((Op =:= 11) andalso (al_nth(1, Ins) =:= 4)) of
                    true -> K_1 = al_nth(2, Ins),
                    Nrsp_1 = al_wrap((Rsp + K_1)),
                    case ((K_1 < 0) orelse
                        (not ((K_1 band 7) =:= 0)) orelse
                        (Nrsp_1 > 0) orelse
                        (al_truthy(RbpSaved) andalso (Nrsp_1 > -8)) orelse
                        (al_truthy(Framed) andalso
                            al_truthy(case al_truthy(HasPushi) of
                                true ->
                                    case (Nrsp_1 > -16) of
                                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                        _ ->
                                            case ((Nhi > 0) andalso (Nrsp_1 > al_wrap((-8 * al_wrap((Nhi + 2)))))) of
                                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                                _ ->
                                                    xav_amir_soffs_popped_p(maps:keys(Soffs1), Soffs1, al_wrap((Nrsp_1 + 8)))
                                            end
                                    end;
                                false -> (Nrsp_1 > -8)
                            end))) of
                        true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": invalid add rsp, " ++ al_str(K_1))};
                        false -> {values, true, xav_amir_mk_st(Nrsp_1, Nslots, xav_flag_clr(F4, 512), Am1, B1, Vk, Rslots, Soffs1, Aux1, Nfx, Fpm1), nil}
                    end;
                    false -> nil
                end
            end
        end
    end.

%% Transfer for call (9) / call-r (59): R1 and R4 checks at the safepoint, then the post-call clobbered state.
% local
% -spec xav_amir_step_call(list(), any(), integer(), integer(), integer(), list(), string(), integer(), any(), boolean(), xai_str_int_map(), list(), xai_str_set(), any(), integer()) -> any().
xav_amir_step_call(Ins, PrevIns, PrevVk, PrevAux, PrevNfx, St, FnName, Idx, MetaNgc, IsJtblLast, L2b, RtTbls, CodeLbls, Nx, Wmask) ->
    Op = al_car(Ins),
    Rsp = al_nth(0, St),
    Nslots = al_nth(1, St),
    Flags = al_nth(2, St),
    Vk = al_nth(5, St),
    Rslots = al_nth(6, St),
    Nfx = al_nth(9, St),
    Fpm = al_nth(10, St),
    Framed = xav_flag_p(Flags, 1),
    HasPushi = xav_flag_p(Flags, 2),
    StrictNoalloc = al_nth(0, RtTbls),
    GcLo = al_wrap((-8 * al_wrap((Nslots + 1)))),
    Nhi = case (xav_hi(Flags) > Nslots) of
        true -> xav_hi(Flags);
        false -> Nslots
    end,
    F4 = al_at(Nx, 0),
    Soffs1 = al_at(Nx, 1),
    Am1 = al_at(Nx, 2),
    B1 = al_at(Nx, 3),
    Aux1 = al_at(Nx, 4),
    case ((Op =:= 9) orelse (Op =:= 59)) of
        true -> Tgt = case (Op =:= 9) of
            true -> al_nth(1, Ins);
            false -> nil
        end,
        IsTrap = case (not (Tgt =:= nil orelse Tgt =:= [])) of true -> xav_trap_label_p(Tgt); false -> nil end,
        IsGcCall = ((not al_truthy(IsTrap)) andalso
            ((Tgt =:= nil orelse Tgt =:= []) orelse (not maps:is_key(Tgt, StrictNoalloc)))),
        case ((Rsp > 0) orelse (not ((Rsp band 7) =:= 0))) of
            true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": unaligned/positive rsp=" ++ al_str(Rsp) ++ " at call")};
            false -> case ((Op =:= 59) andalso (not ((al_map_get_or(Fpm, 36, 0) band xav_bit(al_nth(1, Ins))) =:= 0))) of
                true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden indirect call-r to local code label")};
                false -> case ((Op =:= 9) andalso al_truthy(xav_amir_llbl_reg_p(Fpm, xav_amir_tramp_target_reg(Tgt)))) of
                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden indirect transfer through " ++ Tgt ++ " to local code label in " ++ xav_reg_name(xav_amir_tramp_target_reg(Tgt)))};
                    false -> case (al_truthy(IsTrap) andalso
                        (Tgt =:= "rt_unwind_return") andalso
                        (not (xav_amir_deliver_err(St, 1) =:= ""))) of
                        true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": " ++ xav_amir_deliver_err(St, 1))};
                        false -> case al_truthy(xav_amir_nhr_unsaved_decl_p(Fpm)) of
                            true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R4 violation: call/trap " ++ case (Tgt =:= nil orelse Tgt =:= []) of
    true -> "<indirect>";
    false -> Tgt
end ++ " before declared r12/r13 save")};
                            false -> case ((maps:is_key(38, Fpm) orelse al_truthy(xav_amir_nhr_dirty_p(Fpm))) andalso
                                (not al_truthy(IsTrap)) andalso
                                al_truthy(begin
                                    MirNhr = case (xav_list_len(RtTbls) > 5) of
                                        true -> al_nth(5, RtTbls);
                                        false -> nil
                                    end,
                                    ((Op =:= 59) orelse
                                        (not (is_list(Tgt) andalso
                                            (al_truthy(xav_amir_rt_nhr_safe_p(Tgt, StrictNoalloc)) orelse
                                                ((not (MirNhr =:= nil orelse MirNhr =:= [])) andalso maps:is_key(Tgt, MirNhr))))))
                                end)) of
                                true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R4 violation: heap-register-clobbering call " ++ case (Tgt =:= nil orelse Tgt =:= []) of
    true -> "<indirect>";
    false -> Tgt
end ++ " while r12/r13 borrowed")};
                                false -> case (al_truthy(IsTrap) andalso (not (xav_amir_call_prov_err(Op, Tgt, St, FnName, Idx) =:= ""))) of
                                    true -> {values, nil, St, xav_amir_call_prov_err(Op, Tgt, St, FnName, Idx)};
                                    false -> case al_truthy(IsTrap) of
                                        true -> {values, true, St, nil};
                                        false -> case (al_truthy(IsGcCall) andalso (not (al_truthy(Framed) andalso al_truthy(HasPushi)))) of
                                            true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R4 violation: GC-capable call " ++ case (Tgt =:= nil orelse Tgt =:= []) of
    true -> "<indirect>";
    false -> Tgt
end ++ " without counted frame header")};
                                            false -> case (al_truthy(IsGcCall) andalso
                                                (MetaNgc > 0) andalso
                                                (Nslots < MetaNgc) andalso
                                                (not al_truthy(xav_flag_p(F4, 1024)))) of
                                                true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R4 violation: push-i nslots=" ++ al_str(Nslots) ++ " smaller than required GC slots " ++ al_str(MetaNgc))};
                                                false -> case (al_truthy(IsGcCall) andalso (Nhi > 0) andalso (Rsp > al_wrap((-8 * al_wrap((Nhi + 2)))))) of
                                                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R4 violation: nslots=" ++ al_str(Nhi) ++ " exceeds allocated stack rsp=" ++ al_str(Rsp))};
                                                    false -> case (al_truthy(IsGcCall) andalso
                                                        (Nhi > 0) andalso
                                                        al_truthy(xav_amir_rslots_bad_p(Rslots, Framed, HasPushi, Nslots, Nhi))) of
                                                        true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R1 violation: raw/uninit value live in GC-root slot at call " ++ case (Tgt =:= nil orelse Tgt =:= []) of
    true -> "<indirect>";
    false -> Tgt
end)};
                                                        false -> case (al_truthy(IsGcCall) andalso
                                                            (Nhi > 0) andalso
                                                            ((al_truthy(xav_flag_p(F4, 8)) andalso (xav_vk_get(Vk, 3) =:= 2)) orelse
                                                                (al_truthy(xav_flag_p(F4, 16)) andalso (xav_vk_get(Vk, 14) =:= 2)) orelse
                                                                (al_truthy(xav_flag_p(F4, 32)) andalso (xav_vk_get(Vk, 15) =:= 2)))) of
                                                            true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R1 violation: raw unboxed value in callee-saved GC root reg at call " ++ case (Tgt =:= nil orelse Tgt =:= []) of
    true -> "<indirect>";
    false -> Tgt
end)};
                                                            false -> case (al_truthy(IsGcCall) andalso
                                                                al_truthy(xav_flag_p(F4, 1024)) andalso
                                                                al_truthy(Framed) andalso
                                                                (MetaNgc > 0) andalso
                                                                (not (xav_amir_fpm_uncounted_gc_err(Fpm, 0, Nslots, MetaNgc, GcLo) =:= ""))) of
                                                                true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": " ++ xav_amir_fpm_uncounted_gc_err(Fpm, 0, Nslots, MetaNgc, GcLo))};
                                                                false -> case (not (xav_amir_call_prov_err(
                                                                    Op,
                                                                    case (Op =:= 59) of
                                                                        true -> al_nth(1, Ins);
                                                                        false -> Tgt
                                                                    end,
                                                                    St,
                                                                    FnName,
                                                                    Idx
                                                                ) =:= "")) of
                                                                    true -> {values, nil, St, xav_amir_call_prov_err(
    Op,
    case (Op =:= 59) of
        true -> al_nth(1, Ins);
        false -> Tgt
    end,
    St,
    FnName,
    Idx
)};
                                                                    false -> {values, Gset, _Gclr, _Xset, _Xclr} = xav_call_clobber_masks(Tgt, RtTbls, #{}),
                                                                    IsAllocCall = ((Tgt =:= "rt_alloc") orelse (Tgt =:= "rt_alloc_slow")),
                                                                    IsF64abiTgt = case is_list(Tgt) of true -> xav_str_ends_with_p(Tgt, "$f64"); false -> nil end,
                                                                    IsUserCall = case (not al_truthy(IsF64abiTgt)) of true -> xav_mv_user_call_p(Tgt); false -> nil end,
                                                                    RetVk = case (al_truthy(IsF64abiTgt) orelse al_truthy(IsAllocCall) orelse al_truthy(xav_rt_i64_unbox_p(Tgt))) of
                                                                        true -> 2;
                                                                        false -> 1
                                                                    end,
                                                                    Vk0 = xav_vk_clobber_mask_loop(Vk, Gset, 0),
                                                                    Vk1a = xav_vk_set(Vk0, 0, RetVk),
                                                                    Vk1 = case (al_truthy(IsUserCall) andalso (not (Tgt =:= "rt_b_funcall"))) of
                                                                        true -> xav_vk_set(xav_vk_set(xav_vk_set(Vk1a, 2, 1), 1, 1), 8, 1);
                                                                        false -> Vk1a
                                                                    end,
                                                                    Nam = case al_truthy(IsGcCall) of
                                                                        true ->
                                                                            case al_truthy(IsAllocCall) of
                                                                                true -> 4097;
                                                                                false -> 4096
                                                                            end;
                                                                        false -> ((Am1 band 53256) bor 4096)
                                                                    end,
                                                                    Nb1 = case al_truthy(IsGcCall) of
                                                                        true -> 0;
                                                                        false -> (B1 band 53256)
                                                                    end,
                                                                    NauxFx = begin
                                                                        CsFx = ((Aux1 bsr 16) band 49160),
                                                                        case al_truthy(xav_rt_fx_ret_p(Tgt)) of
                                                                            true -> (CsFx bor 1);
                                                                            false -> CsFx
                                                                        end
                                                                    end,
                                                                    Naux = xav_amir_pack_aux(0, NauxFx, 0),
                                                                    Nnfx0 = (Nfx band ((Gset bxor 65535) band 65535)),
                                                                    Nnfx = xav_nfx_put(Nnfx0, 0, xav_rt_nonfx_ret_p(Tgt)),
                                                                    Nfpm = xav_ubnd_del_mask_loop(
                                                                        xav_amir_llbl_clr(
                                                                            xav_fpm_catch_changed(xav_fpm_del_mask(Fpm, (Gset bor 1))),
                                                                            case (Tgt =:= "rt_tail_guard_chk") of
                                                                                true -> 0;
                                                                                false -> 1
                                                                            end
                                                                        ),
                                                                        (Gset bor 1),
                                                                        0
                                                                    ),
                                                                    NflCall = begin
                                                                        Fc = xav_flag_clr(F4, 31232),
                                                                        case al_truthy(IsUserCall) of
                                                                            true -> xav_flag_set(Fc, 16384);
                                                                            false -> Fc
                                                                        end
                                                                    end,
                                                                    {values, true, xav_amir_mk_st(
    Rsp,
    Nslots,
    NflCall,
    Nam,
    Nb1,
    Vk1,
    case (al_truthy(IsGcCall) andalso al_truthy(Framed) andalso al_truthy(xav_flag_p(F4, 1024))) of
        true -> xav_amir_uninit_below_window(al_wrap((Rsp + 8)), -8, Nslots, Rslots, true);
        false -> Rslots
    end,
    Soffs1,
    Naux,
    Nnfx,
    Nfpm
), nil}
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end;
        false -> nil
    end.

%% Transfer for conditional tail jcc, ret (21), jmp (7/8) and jmp-r (60) R3 checks; every other instruction updates
%% the value kinds and raw slots (xav-amir-update-vkind).
% local
% -spec xav_amir_step_ctl(list(), any(), integer(), integer(), integer(), list(), string(), integer(), any(), boolean(), xai_str_int_map(), list(), xai_str_set(), any(), integer()) -> any().
xav_amir_step_ctl(Ins, PrevIns, PrevVk, PrevAux, PrevNfx, St, FnName, Idx, MetaNgc, IsJtblLast, L2b, RtTbls, CodeLbls, Nx, Wmask) ->
    Op = al_car(Ins),
    Rsp = al_nth(0, St),
    Nslots = al_nth(1, St),
    Flags = al_nth(2, St),
    Amask = al_nth(3, St),
    Vk = al_nth(5, St),
    Rslots = al_nth(6, St),
    Aux = al_nth(8, St),
    Nfx = al_nth(9, St),
    Fpm = al_nth(10, St),
    Framed = xav_flag_p(Flags, 1),
    HasPushi = xav_flag_p(Flags, 2),
    RbpSaved = xav_flag_p(Flags, 4),
    Nhi = case (xav_hi(Flags) > Nslots) of
        true -> xav_hi(Flags);
        false -> Nslots
    end,
    F4 = al_at(Nx, 0),
    Soffs1 = al_at(Nx, 1),
    Am1 = al_at(Nx, 2),
    B1 = al_at(Nx, 3),
    Aux1 = al_at(Nx, 4),
    Fpm1 = al_at(Nx, 5),
    MvCmovP = al_at(Nx, 6),
    case (((Op =:= 5) orelse (Op =:= 6)) andalso
        (al_nth(2, Ins) =:= "rt_unwind_return") andalso
        (not (xav_amir_deliver_err(St, 1) =:= ""))) of
        true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": " ++ xav_amir_deliver_err(St, 1))};
        false -> case (((Op =:= 5) orelse (Op =:= 6)) andalso
            al_truthy(xav_trap_label_p(al_nth(2, Ins))) andalso
            al_truthy(xav_amir_nhr_unsaved_decl_p(Fpm))) of
            true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R4 violation: trap jump " ++ al_str(al_nth(2, Ins)) ++ " before declared r12/r13 save")};
            false -> case (((Op =:= 5) orelse (Op =:= 6)) andalso
                (not maps:is_key(xav_lbl_key(al_nth(2, Ins)), L2b)) andalso
                (not (xav_amir_call_prov_err(Op, al_nth(2, Ins), St, FnName, Idx) =:= ""))) of
                true -> {values, nil, St, xav_amir_call_prov_err(Op, al_nth(2, Ins), St, FnName, Idx)};
                false -> case (((Op =:= 5) orelse (Op =:= 6)) andalso
                    (not maps:is_key(xav_lbl_key(al_nth(2, Ins)), L2b)) andalso
                    (not al_truthy(xav_trap_label_p(al_nth(2, Ins)))) andalso
                    ((not (Rsp =:= 0)) orelse
                        al_truthy(Framed) orelse
                        al_truthy(RbpSaved) orelse
                        (not ((F4 band 448) =:= 0)) orelse
                        al_truthy(xav_amir_nhr_dirty_p(Fpm1)) orelse
                        al_pairp(al_map_get_or(Fpm, 35, nil)))) of
                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R3 violation: conditional tail jcc to " ++ al_str(al_nth(2, Ins)) ++ case (not (Rsp =:= 0)) of
    true -> (" with rsp=" ++ al_str(Rsp));
    false -> case (al_truthy(Framed) orelse al_truthy(RbpSaved)) of
        true -> " with unpopped frame";
        false -> case ((not ((F4 band 448) =:= 0)) orelse al_truthy(xav_amir_nhr_dirty_p(Fpm1))) of
            true -> " with dirty callee-saved reg";
            false -> " with a catch record still installed"
        end
    end
end)};
                    false -> case (Op =:= 21) of
                        true -> case (not (Rsp =:= 0)) of
                            true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R3 violation: ret with non-zero rsp=" ++ al_str(Rsp))};
                            false -> case (al_truthy(Framed) orelse al_truthy(RbpSaved)) of
                                true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R3 violation: ret with unpopped frame")};
                                false -> case ((not ((F4 band 448) =:= 0)) orelse al_truthy(xav_amir_nhr_dirty_p(Fpm1))) of
                                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R3 violation: ret with unrestored callee-saved reg")};
                                    false -> case al_pairp(al_map_get_or(Fpm, 35, nil)) of
                                        true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R3 violation: ret with a catch record still installed")};
                                        false -> {values, true, xav_amir_mk_st(Rsp, Nslots, F4, Am1, B1, Vk, Rslots, Soffs1, Aux1, Nfx, Fpm1), nil}
                                    end
                                end
                            end
                        end;
                        false -> case ((Op =:= 7) orelse (Op =:= 8)) of
                            true -> Tgt = al_nth(1, Ins),
                            case ((Tgt =:= "rt_unwind_return") andalso (not (xav_amir_deliver_err(St, 1) =:= ""))) of
                                true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": " ++ xav_amir_deliver_err(St, 1))};
                                false -> case (al_truthy(xav_trap_label_p(Tgt)) andalso al_truthy(xav_amir_nhr_unsaved_decl_p(Fpm))) of
                                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R4 violation: trap jump " ++ al_str(Tgt) ++ " before declared r12/r13 save")};
                                    false -> case al_truthy(xav_amir_llbl_reg_p(Fpm, xav_amir_tramp_target_reg(Tgt))) of
                                        true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden indirect transfer through " ++ Tgt ++ " to local code label in " ++ xav_reg_name(xav_amir_tramp_target_reg(Tgt)))};
                                        false -> case (not (xav_amir_call_prov_err(Op, Tgt, St, FnName, Idx) =:= "")) of
                                            true -> {values, nil, St, xav_amir_call_prov_err(Op, Tgt, St, FnName, Idx)};
                                            false -> case (maps:is_key(xav_lbl_key(Tgt), L2b) orelse al_truthy(xav_trap_label_p(Tgt))) of
                                                true -> {values, true, xav_amir_mk_st(Rsp, Nslots, xav_flag_clr(F4, 512), Am1, B1, Vk, Rslots, Soffs1, Aux1, Nfx, Fpm1), nil};
                                                false -> case (not (Rsp =:= 0)) of
                                                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R3 violation: tail jmp to " ++ al_str(Tgt) ++ " with rsp=" ++ al_str(Rsp))};
                                                    false -> case (al_truthy(Framed) orelse al_truthy(RbpSaved)) of
                                                        true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R3 violation: tail jmp to " ++ al_str(Tgt) ++ " with unpopped frame")};
                                                        false -> case ((not ((F4 band 448) =:= 0)) orelse al_truthy(xav_amir_nhr_dirty_p(Fpm1))) of
                                                            true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R3 violation: tail jmp to " ++ al_str(Tgt) ++ " with dirty callee-saved reg")};
                                                            false -> case al_pairp(al_map_get_or(Fpm, 35, nil)) of
                                                                true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R3 violation: tail jmp to " ++ al_str(Tgt) ++ " with a catch record still installed")};
                                                                false -> {values, true, xav_amir_mk_st(Rsp, Nslots, F4, Am1, B1, Vk, Rslots, Soffs1, Aux1, Nfx, Fpm1), nil}
                                                            end
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                            end;
                            false -> case (Op =:= 60) of
                                true -> case al_truthy(IsJtblLast) of
                                    true -> {values, true, xav_amir_mk_st(Rsp, Nslots, xav_flag_clr(F4, 512), Am1, B1, Vk, Rslots, Soffs1, Aux1, Nfx, Fpm1), nil};
                                    false -> case (not ((al_map_get_or(Fpm, 36, 0) band xav_bit(al_nth(1, Ins))) =:= 0)) of
                                        true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden indirect jmp-r to local code label")};
                                        false -> case (not (xav_amir_call_prov_err(Op, al_nth(1, Ins), St, FnName, Idx) =:= "")) of
                                            true -> {values, nil, St, xav_amir_call_prov_err(Op, al_nth(1, Ins), St, FnName, Idx)};
                                            false -> case (not (Rsp =:= 0)) of
                                                true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R3 violation: indirect tail jmp-r with rsp=" ++ al_str(Rsp))};
                                                false -> case (al_truthy(Framed) orelse al_truthy(RbpSaved)) of
                                                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R3 violation: indirect tail jmp-r with unpopped frame")};
                                                    false -> case ((not ((F4 band 448) =:= 0)) orelse al_truthy(xav_amir_nhr_dirty_p(Fpm1))) of
                                                        true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R3 violation: indirect tail jmp-r with dirty callee-saved reg")};
                                                        false -> case al_pairp(al_map_get_or(Fpm, 35, nil)) of
                                                            true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R3 violation: indirect tail jmp-r with a catch record still installed")};
                                                            false -> {values, true, xav_amir_mk_st(Rsp, Nslots, F4, Am1, B1, Vk, Rslots, Soffs1, Aux1, Nfx, Fpm1), nil}
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end;
                                false -> case (not ((Wmask band 16) =:= 0)) of
                                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": unauthorized write to rsp")};
                                    false -> case al_truthy(MvCmovP) of
                                        true -> D = al_nth(2, Ins),
                                        S = al_nth(3, Ins),
                                        Nvk = xav_vk_set(Vk, D, 1),
                                        Nnfx = xav_nfx_put(
                                            Nfx,
                                            D,
                                            case xav_nfx_p(Nfx, D) of
                                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                                _ ->
                                                    xav_nfx_p(Nfx, S)
                                            end
                                        ),
                                        Cf0 = xav_fpm_del_mask(Fpm1, xav_bit(D)),
                                        Cf1 = case maps:is_key(S, Fpm) of
                                            true -> al_put(Cf0, D, raw);
                                            false -> Cf0
                                        end,
                                        Cf2 = case maps:is_key(al_wrap((S + 16)), Fpm) of
                                            true -> al_put(Cf1, al_wrap((D + 16)), raw);
                                            false -> Cf1
                                        end,
                                        {values, true, xav_amir_mk_st(Rsp, Nslots, xav_flag_clr(F4, 512), Am1, B1, Nvk, Rslots, Soffs1, Aux1, Nnfx, Cf2), nil};
                                        false -> {values, Nvk0, Nrslots, Nnfx0} = xav_amir_update_vkind(
                                            Ins,
                                            PrevIns,
                                            PrevVk,
                                            PrevAux,
                                            PrevNfx,
                                            Rsp,
                                            Framed,
                                            HasPushi,
                                            Nhi,
                                            Amask,
                                            Aux,
                                            Vk,
                                            Rslots,
                                            Nfx,
                                            CodeLbls,
                                            Fpm
                                        ),
                                        RawLd = xav_amir_raw_load_p(Ins, Rsp, Framed, xav_flag_p(F4, 1024), Rslots, Aux1, Fpm),
                                        Nvk_1 = case al_truthy(RawLd) of
                                            true -> xav_vk_set(Nvk0, xav_amir_load_dst(Ins), 2);
                                            false -> Nvk0
                                        end,
                                        Nnfx_1 = case al_truthy(RawLd) of
                                            true -> xav_nfx_clr(Nnfx0, xav_amir_load_dst(Ins));
                                            false -> Nnfx0
                                        end,
                                        {values, true, xav_amir_mk_st(
    Rsp,
    Nslots,
    xav_flag_clr(F4, 512),
    Am1,
    B1,
    Nvk_1,
    Nrslots,
    Soffs1,
    Aux1,
    Nnfx_1,
    Fpm1
), nil}
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Mark every GPR whose bit is set in `mask` tagged (`1`): on a fixnum-guard edge those registers are proven to hold a
%% value with its low 3 bits clear, i.e. a valid fixnum, whatever raw producer (imul by an odd constant, add of a raw
%% operand) last wrote them, so R1 may root them and arithmetic on two of them stays tagged.
% -spec xav_vk_fx_mask_loop(integer(), integer(), integer()) -> integer().
xav_vk_fx_mask_loop(Vk, Mask, R) ->
    case (R >= 16) of
        true -> Vk;
        false ->
            xav_vk_fx_mask_loop(
                case ((Mask band xav_bit(R)) =:= 0) of
                    true -> Vk;
                    false -> xav_vk_set(Vk, R, 1)
                end,
                Mask,
                al_wrap((R + 1))
            )
    end.

%% Drop from a fixnum-guard mask the registers R2-03 keeps raw even when their low bits are clear: rsp, rbp, r12, r13,
%% frame-derived copies (`fpm`, field 10), allocation-pointer copies (`amask`, field 3), untagged heap-object
%% pointers (`aux >> 32`, field 8) and local code labels or exact label addresses (fpm keys 36, 37: a 16-byte aligned
%% label passes the guard yet is never a value) of state `st`.
% -spec xav_fx_vk_mask(integer(), list()) -> integer().
xav_fx_vk_mask(Mask, St) ->
    Fpm = al_nth(10, St),
    Deny = (12336 bor ((al_nth(3, St) band 65535) bor (((al_nth(8, St) bsr 32) band 65535) bor (al_map_get_or(Fpm, 36, 0) bor al_map_get_or(Fpm, 37, 0))))),
    xav_fx_vk_mask_loop((Mask band (Deny bxor 65535)), Fpm, 0).

%% Clear the bits of `mask` whose register has a frame-pointer provenance entry in `fpm`.
% -spec xav_fx_vk_mask_loop(integer(), xai_fp_map(), integer()) -> integer().
xav_fx_vk_mask_loop(Mask, Fpm, R) ->
    case ((R >= 16) orelse (al_len(Fpm) =:= 0)) of
        true -> Mask;
        false -> case ((not ((Mask band xav_bit(R)) =:= 0)) andalso maps:is_key(R, Fpm)) of
            true -> xav_fx_vk_mask_loop((Mask bxor xav_bit(R)), Fpm, al_wrap((R + 1)));
            false -> xav_fx_vk_mask_loop(Mask, Fpm, al_wrap((R + 1)))
        end
    end.

%% Set the value-kind of every GPR whose bit is set in `mask` to raw (`2`) after a call or exception clobber.
% -spec xav_vk_clobber_mask_loop(integer(), integer(), integer()) -> integer().
xav_vk_clobber_mask_loop(Vk, Mask, R) ->
    case (R >= 16) of
        true -> Vk;
        false ->
            Vk1 = case (not ((Mask band xav_bit(R)) =:= 0)) of
                true -> xav_vk_set(Vk, R, 2);
                false -> Vk
            end,
            xav_vk_clobber_mask_loop(Vk1, Mask, al_wrap((R + 1)))
    end.

%% Return true when `ins` is a multi-value nil-clamping `cmovle` right after `cmp r11, k`
%% with proven `gs:[224] == rsp`, `r11 == gs:[216]`, and a tagged fallback operand `src`.
% -spec xav_amir_mv_cmov_ok_p(any(), list(), boolean(), integer()) -> boolean().
xav_amir_mv_cmov_ok_p(PrevIns, Ins, MvCntOk, Vk) ->
    case al_truthy(MvCntOk) of
        true ->
            case (not (PrevIns =:= nil orelse PrevIns =:= [])) of
                true ->
                    case (al_car(PrevIns) =:= 10) of
                        true ->
                            case (al_nth(1, PrevIns) =:= 11) of
                                true ->
                                    case (al_car(Ins) =:= 76) of
                                        true ->
                                            case (al_nth(1, Ins) =:= "le") of
                                                true ->
                                                    case (xav_vk_get(Vk, al_nth(3, Ins)) =:= 1) of
                                                        true ->
                                                            begin
                                                                K = al_nth(2, PrevIns),
                                                                D = al_nth(2, Ins),
                                                                (((K =:= 1) andalso (D =:= 2)) orelse
                                                                    ((K =:= 2) andalso (D =:= 1)) orelse
                                                                    ((K =:= 3) andalso (D =:= 8)))
                                                            end;
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Return true when basic block `[s, e)` ends with `(70 r 224) (22 r 4) (5|6 "ne" lbl)` (`lbl != fall-blk`),
%% proving `gs:[224] == rsp` (multi-value return active for this frame) on the fallthrough edge.
% -spec xav_amir_fallthrough_mv_marker_p(xai_inst_vec(), integer(), integer(), xai_str_int_map(), integer()) -> boolean().
xav_amir_fallthrough_mv_marker_p(Imap, S, E, L2b, FallBlk) ->
    case (al_wrap((E - S)) >= 3) of
        true ->
            begin
                I2 = al_at(Imap, al_wrap((E - 3))),
                I1 = al_at(Imap, al_wrap((E - 2))),
                I0 = al_at(Imap, al_wrap((E - 1))),
                case (al_car(I2) =:= 70) of
                    true ->
                        case (al_nth(2, I2) =:= 224) of
                            true ->
                                case (al_car(I1) =:= 22) of
                                    true ->
                                        case (al_nth(1, I1) =:= al_nth(1, I2)) of
                                            true ->
                                                case (al_nth(2, I1) =:= 4) of
                                                    true ->
                                                        case ((al_car(I0) =:= 5) orelse (al_car(I0) =:= 6)) of
                                                            true ->
                                                                case (al_nth(1, I0) =:= "ne") of
                                                                    true ->
                                                                        begin
                                                                            Tgt = al_nth(2, I0),
                                                                            case xav_trap_label_p(Tgt) of
                                                                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                                                                _ ->
                                                                                    begin
                                                                                        Tk = xav_lbl_key(Tgt),
                                                                                        (maps:is_key(Tk, L2b) andalso (not (maps:get(Tk, L2b, nil) =:= FallBlk)))
                                                                                    end
                                                                            end
                                                                        end;
                                                                    false -> nil
                                                                end;
                                                            false -> nil
                                                        end;
                                                    false -> nil
                                                end;
                                            false -> nil
                                        end;
                                    false -> nil
                                end;
                            false -> nil
                        end;
                    false -> nil
                end
            end;
        false -> nil
    end.

%% Return true when basic block `[s, e)` ends with `(70 9 208) (10 9 0) (5 "e" "rt_unwind_return")`,
%% proving `r9` holds a valid non-null catch-frame pointer on the fallthrough edge.
% -spec xav_amir_fallthrough_catch_ptr_p(xai_inst_vec(), integer(), integer()) -> boolean().
xav_amir_fallthrough_catch_ptr_p(Imap, S, E) ->
    ((al_wrap((E - S)) >= 3) andalso
        (al_at(Imap, al_wrap((E - 3))) =:= [70, 9, 208]) andalso
        (al_at(Imap, al_wrap((E - 2))) =:= [10, 9, 0]) andalso
        (al_at(Imap, al_wrap((E - 1))) =:= [5, "e", "rt_unwind_return"])).

%% Return true when `imap[idx..end-1]` matches the exact 20-instruction multi-value `h.catch-ret` arena-unwind block
%% that saves MV regs, aligns `rsp`, calls no-GC `rt_arena_unwind_to`, and restores `rsp` and the saved MV regs.
% -spec xav_amir_catch_arena_unwind_p(xai_inst_vec(), integer(), integer()) -> boolean().
xav_amir_catch_arena_unwind_p(Imap, Idx, End) ->
    ((al_wrap((Idx + 20)) =:= End) andalso
        (al_at(Imap, Idx) =:= [18, 7]) andalso
        (al_at(Imap, al_wrap((Idx + 1))) =:= [18, 2]) andalso
        (al_at(Imap, al_wrap((Idx + 2))) =:= [18, 1]) andalso
        (al_at(Imap, al_wrap((Idx + 3))) =:= [18, 8]) andalso
        (al_at(Imap, al_wrap((Idx + 4))) =:= [18, 9]) andalso
        (al_at(Imap, al_wrap((Idx + 5))) =:= [1, 10, 4]) andalso
        (al_at(Imap, al_wrap((Idx + 6))) =:= [31, 4, -16]) andalso
        (al_at(Imap, al_wrap((Idx + 7))) =:= [18, 10]) andalso
        (al_at(Imap, al_wrap((Idx + 8))) =:= [12, 4, 8]) andalso
        (al_at(Imap, al_wrap((Idx + 9))) =:= [2, 7, 9, 8]) andalso
        (al_at(Imap, al_wrap((Idx + 10))) =:= [1, 6, 9]) andalso
        (al_at(Imap, al_wrap((Idx + 11))) =:= [9, "rt_arena_unwind_to"]) andalso
        (al_at(Imap, al_wrap((Idx + 12))) =:= [11, 4, 8]) andalso
        (al_at(Imap, al_wrap((Idx + 13))) =:= [19, 10]) andalso
        (al_at(Imap, al_wrap((Idx + 14))) =:= [1, 4, 10]) andalso
        (al_at(Imap, al_wrap((Idx + 15))) =:= [19, 9]) andalso
        (al_at(Imap, al_wrap((Idx + 16))) =:= [19, 8]) andalso
        (al_at(Imap, al_wrap((Idx + 17))) =:= [19, 1]) andalso
        (al_at(Imap, al_wrap((Idx + 18))) =:= [19, 2]) andalso
        (al_at(Imap, al_wrap((Idx + 19))) =:= [19, 7])).

%% Return true when `imap[idx..end-1]` is the exact 11-instruction multi-value `h.catch-ret` unwind tail
%% publishing MV count/marker, popping the catch frame, restoring handler `rbp`/`rsp` from `[r9+8]`/`[r9+16]`, and jumping to `[r9+24]`.
% -spec xav_amir_catch_ret_tail_p(xai_inst_vec(), integer(), integer()) -> boolean().
xav_amir_catch_ret_tail_p(Imap, Idx, End) ->
    case (al_wrap((Idx + 11)) =:= End) of
        true ->
            case al_truthy(begin
                I0 = al_at(Imap, Idx),
                ((is_list(I0) andalso I0 =/= []) andalso
                    (xav_list_len(I0) =:= 3) andalso
                    (al_car(I0) =:= 4) andalso
                    (al_nth(1, I0) =:= 11) andalso
                    is_number(al_nth(2, I0)) andalso
                    (not is_float(al_nth(2, I0))) andalso
                    (al_nth(2, I0) >= 2) andalso
                    (al_nth(2, I0) =< 8))
            end) of
                true ->
                    ((al_at(Imap, al_wrap((Idx + 1))) =:= [71, 216, 11]) andalso
                        (al_at(Imap, al_wrap((Idx + 2))) =:= [2, 10, 9, 16]) andalso
                        (al_at(Imap, al_wrap((Idx + 3))) =:= [71, 224, 10]) andalso
                        (al_at(Imap, al_wrap((Idx + 4))) =:= [2, 10, 9, 0]) andalso
                        (al_at(Imap, al_wrap((Idx + 5))) =:= [71, 208, 10]) andalso
                        (al_at(Imap, al_wrap((Idx + 6))) =:= [2, 5, 9, 8]) andalso
                        (al_at(Imap, al_wrap((Idx + 7))) =:= [2, 4, 9, 16]) andalso
                        (al_at(Imap, al_wrap((Idx + 8))) =:= [2, 11, 9, 24]) andalso
                        (al_at(Imap, al_wrap((Idx + 9))) =:= [1, 0, 7]) andalso
                        (al_at(Imap, al_wrap((Idx + 10))) =:= [60, 11]));
                false -> nil
            end;
        false -> nil
    end.

%% Raw-slot map without its 'fx proofs (they become clean, i.e. tagged), for the registration edge of a handler
%% (xav-amir-exec-blk): no fixnum proof from where its address was materialized may outlive a later store.
% -spec xav_rslots_drop_fx(xai_rslots_map()) -> xai_rslots_map().
xav_rslots_drop_fx(Rslots) ->
    case (al_len(Rslots) =:= 0) of
        true -> Rslots;
        false -> xav_rslots_drop_fx_loop(maps:keys(Rslots), Rslots)
    end.

%% Delete the 'fx entries among keys `ks` of `rslots`.
% -spec xav_rslots_drop_fx_loop(xai_int_list(), xai_rslots_map()) -> xai_rslots_map().
xav_rslots_drop_fx_loop(Ks, Rslots) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Rslots;
        false -> case (maps:get(al_car(Ks), Rslots, nil) =:= fx) of
            true -> xav_rslots_drop_fx_loop(al_cdr(Ks), maps:remove(al_car(Ks), Rslots));
            false -> xav_rslots_drop_fx_loop(al_cdr(Ks), Rslots)
        end
    end.

%% Lea-rip entry `(r L rsp)` of register `r` in `lrip`: `r` still holds label L's raw address from an earlier same-block
%% `lea-rip` executed at entry_rsp-relative `rsp`, or nil.
% -spec xav_amir_lrip_ent(list(), integer()) -> any().
xav_amir_lrip_ent(Lrip, R) ->
    case (Lrip =:= nil orelse Lrip =:= []) of
        true -> nil;
        false -> case (al_car(al_car(Lrip)) =:= R) of
            true -> al_car(Lrip);
            false -> xav_amir_lrip_ent(al_cdr(Lrip), R)
        end
    end.

%% Keep the lea-rip provenance entries whose register is outside the write mask `wm`.
% -spec xav_amir_lrip_kill(list(), integer(), list()) -> list().
xav_amir_lrip_kill(Lrip, Wm, Acc) ->
    case (Lrip =:= nil orelse Lrip =:= []) of
        true -> lists:reverse(Acc);
        false -> case ((Wm band xav_bit(al_car(al_car(Lrip)))) =:= 0) of
            true -> xav_amir_lrip_kill(al_cdr(Lrip), Wm, al_cons(al_car(Lrip), Acc));
            false -> xav_amir_lrip_kill(al_cdr(Lrip), Wm, Acc)
        end
    end.

%% Advance same-block lea-rip provenance across `ins`, executed at entry_rsp-relative `rsp`: drop every register `ins`
%% may write (fail-closed superset, all registers on calls and unknown ops), then record `(15 r L)` as `(r L rsp)`: `r`
%% holds label L's raw address (a named label or a numbered local code label), materialized where rsp was `rsp`.
% -spec xav_amir_lrip_step(list(), list(), integer()) -> list().
xav_amir_lrip_step(Ins, Lrip, Rsp) ->
    Wm = xav_gpr_write_superset(Ins),
    Kept = case ((Lrip =:= nil orelse Lrip =:= []) orelse (Wm =:= 0)) of
        true -> Lrip;
        false -> xav_amir_lrip_kill(Lrip, Wm, nil)
    end,
    case ((al_car(Ins) =:= 15) andalso
        is_number(al_nth(1, Ins)) andalso
        (is_list(al_nth(2, Ins)) orelse is_number(al_nth(2, Ins)))) of
        true -> al_cons([al_nth(1, Ins), al_nth(2, Ins), Rsp], Kept);
        false -> Kept
    end.

%% Previous instruction handed to the static-object tagging rules and the catch-record handler check: when `ins` tags
%% (lea-rm 14 / add-ri 11) or stores (mov-mr 3) a register that still holds a lea-rip raw address from earlier in the
%% block (a scheduler or the Rule-5d move commute may slot independent instructions in between), the synthetic adjacent
%% `(15 r L rsp)`, whose 4th element is the rsp at that lea-rip (the rsp of the catch edge it emitted); otherwise the
%% real previous instruction.
% -spec xav_amir_lrip_prev(list(), any(), list()) -> any().
xav_amir_lrip_prev(Ins, PrevIns, Lrip) ->
    case (Lrip =:= nil orelse Lrip =:= []) of
        true -> PrevIns;
        false ->
            Op = al_car(Ins),
            R = case (Op =:= 14) of
                true -> al_nth(2, Ins);
                false -> case (Op =:= 11) of
                    true -> al_nth(1, Ins);
                    false -> case (Op =:= 3) of
                        true -> al_nth(3, Ins);
                        false -> -1
                    end
                end
            end,
            Ent = case (R < 0) of
                true -> nil;
                false -> xav_amir_lrip_ent(Lrip, R)
            end,
            case (Ent =:= nil orelse Ent =:= []) of
                true -> PrevIns;
                false -> [15, R, al_nth(1, Ent), al_nth(2, Ent)]
            end
    end.

%% Advance `idx` past any leading `(0 lbl)` label pseudo-instructions inside `[idx, end)`.
% local
% -spec xav_amir_skip_lbls(xai_inst_vec(), integer(), integer()) -> integer().
xav_amir_skip_lbls(Imap, Idx, End) ->
    case ((Idx < End) andalso (al_car(al_at(Imap, Idx)) =:= 0)) of
        true -> xav_amir_skip_lbls(Imap, al_wrap((Idx + 1)), End);
        false -> Idx
    end.

%% Abstractly execute all MIR instructions in basic block `[idx, end)`, also emitting the catch edges of its throw points
%% into the handler of the innermost catch record this function installed (xav-amir-throw-edge).
%% `next-tail-k` is the MV count (`2..8`) of the block's sole fallthrough `xav-amir-catch-ret-tail-p` successor (or `0`
%% when the successor is not an immediate catch-ret unwind tail, rejecting non-tail `xav-amir-catch-arena-unwind-p`).
%% `lrip` tracks registers still holding a same-block lea-rip address (see xav-amir-lrip-step); it starts empty per block.
%% `jinfo` is `nil` or `(list load-idx tlbl span)` for verified jump-table blocks (enforcing `0 <= idx < span` pre-step).
% -spec xav_amir_exec_blk(integer(), integer(), xai_inst_vec(), list(), string(), any(), boolean(), any(), integer(), xai_str_int_map(), list(), xai_str_set(), xai_edge_list(), any(), integer(), integer(), integer(), list()) -> any().
xav_amir_exec_blk(Idx, End, Imap, St, FnName, MetaNgc, IsJtbl, Jinfo, NextTailK, L2b, RtTbls, CodeLbls, CatchEdges, PrevIns, PrevVk, PrevAux, PrevNfx, Lrip) ->
    case (Idx >= End) of
        true -> {values, true, St, CatchEdges, nil};
        false -> case (al_truthy(xav_amir_catch_arena_unwind_p(Imap, Idx, End)) andalso
            al_truthy(begin
                Rsp = al_nth(0, St),
                Fl = al_nth(2, St),
                Soffs = al_nth(7, St),
                case al_truthy(xav_flag_p(Fl, 2048)) of
                    true ->
                        case al_truthy(xav_flag_p(Fl, 1)) of
                            true ->
                                case al_truthy(xav_flag_p(Fl, 2)) of
                                    true ->
                                        ((not al_truthy(xav_flag_p(Fl, 512))) andalso
                                            (Rsp =< -16) andalso
                                            ((Rsp band 7) =:= 0) andalso
                                            (not al_truthy(xav_amir_soffs_overlap_p(maps:keys(Soffs), Soffs, al_wrap((Rsp - 32)), al_wrap((Rsp + 8))))));
                                    false -> nil
                                end;
                            false -> nil
                        end;
                    false -> nil
                end
            end)) of
            true -> case (NextTailK =< 0) of
                true -> {values, nil, St, CatchEdges, (FnName ++ "@" ++ al_str(Idx) ++ ": h.catch-ret arena-unwind block must fall through directly to a catch-ret unwind tail")};
                false ->
                    Derr = xav_amir_deliver_err(St, NextTailK),
                    Fpm = al_nth(10, St),
                    F0 = xav_fpm_call_clobber(Fpm, 2049, 0),
                    F1 = xav_fpm_del_mask(F0, 1088),
                    F2 = case maps:is_key(9, Fpm) of
                        true -> al_put(F1, 6, maps:get(9, Fpm, nil));
                        false -> F1
                    end,
                    F3 = case maps:is_key(25, Fpm) of
                        true -> al_put(F2, 22, maps:get(25, Fpm, nil));
                        false -> F2
                    end,
                    F4 = al_put(F3, 10, xav_fpm_add_off(al_nth(0, St), -40)),
                    Nst = xav_amir_mk_st(
                        al_nth(0, St),
                        al_nth(1, St),
                        xav_flag_clr(al_nth(2, St), 29184),
                        ((al_nth(3, St) band 53256) bor 4096),
                        (al_nth(4, St) band 53256),
                        xav_vk_clobber_mask_loop(al_nth(5, St), 3137, 0),
                        al_nth(6, St),
                        al_nth(7, St),
                        xav_amir_pack_aux(0, ((al_nth(8, St) bsr 16) band 49160), 0),
                        (al_nth(9, St) band 62398),
                        xav_ubnd_del_mask_loop(xav_fpm_catch_changed(F4), 4039, 0)
                    ),
                    case (Derr =:= "") of
                        true -> {values, true, Nst, CatchEdges, nil};
                        false -> {values, nil, St, CatchEdges, (FnName ++ "@" ++ al_str(Idx) ++ ": " ++ Derr)}
                    end
            end;
            false -> case (al_truthy(xav_amir_catch_ret_tail_p(Imap, Idx, End)) andalso
                al_truthy(begin
                    Rsp_1 = al_nth(0, St),
                    Fl_1 = al_nth(2, St),
                    case al_truthy(xav_flag_p(Fl_1, 2048)) of
                        true ->
                            case al_truthy(xav_flag_p(Fl_1, 1)) of
                                true ->
                                    case al_truthy(xav_flag_p(Fl_1, 2)) of
                                        true ->
                                            ((not al_truthy(xav_flag_p(Fl_1, 512))) andalso (Rsp_1 =< 0) andalso ((Rsp_1 band 7) =:= 0));
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end
                end)) of
                true -> Derr_1 = xav_amir_deliver_err(St, al_nth(2, al_at(Imap, Idx))),
                case (not (Derr_1 =:= "")) of
                    true -> {values, nil, St, CatchEdges, (FnName ++ "@" ++ al_str(Idx) ++ ": " ++ Derr_1)};
                    false ->
                        {values, Tok, Tedges, Terr} = xav_amir_throw_edge(al_at(Imap, Idx), St, St, true, L2b, FnName, Idx, CatchEdges),
                        case (Tok =:= nil orelse Tok =:= []) of
                            true -> {values, nil, St, CatchEdges, Terr};
                            false -> {values, true, St, Tedges, nil}
                        end
                end;
                false -> Ins = al_at(Imap, Idx),
                IsLast = (Idx =:= al_wrap((End - 1))),
                CurVk = al_nth(5, St),
                CurAux = al_nth(8, St),
                CurNfx = al_nth(9, St),
                Jberr = case ((is_list(Jinfo) andalso Jinfo =/= []) andalso (Idx =:= al_nth(0, Jinfo))) of
                    true -> xav_amir_jtbl_bounds_err(Ins, St, al_nth(1, Jinfo), al_nth(2, Jinfo), FnName, Idx);
                    false -> ""
                end,
                case (not (Jberr =:= "")) of
                    true -> {values, nil, St, CatchEdges, Jberr};
                    false ->
                        {values, Ok, Nst0, Err} = xav_amir_step_inst(
                            Ins,
                            xav_amir_lrip_prev(Ins, PrevIns, Lrip),
                            PrevVk,
                            PrevAux,
                            PrevNfx,
                            St,
                            FnName,
                            Idx,
                            MetaNgc,
                            case al_truthy(IsLast) of true -> IsJtbl; false -> nil end,
                            L2b,
                            RtTbls,
                            CodeLbls
                        ),
                        case (Ok =:= nil orelse Ok =:= []) of
                            true -> {values, nil, St, CatchEdges, Err};
                            false ->
                                Nst1 = xav_amir_llbl_raw_st(Nst0),
                                NfpmU = xav_ubnd_step_inst(Ins, al_nth(10, Nst1)),
                                Nst_1 = xav_amir_mk_st(
                                    al_nth(0, Nst1),
                                    al_nth(1, Nst1),
                                    al_nth(2, Nst1),
                                    al_nth(3, Nst1),
                                    al_nth(4, Nst1),
                                    al_nth(5, Nst1),
                                    al_nth(6, Nst1),
                                    al_nth(7, Nst1),
                                    al_nth(8, Nst1),
                                    al_nth(9, Nst1),
                                    NfpmU
                                ),
                                {values, Tok_1, Ce1, Terr_1} = xav_amir_throw_edge(Ins, St, Nst_1, nil, L2b, FnName, Idx, CatchEdges),
                                case (Tok_1 =:= nil orelse Tok_1 =:= []) of
                                    true -> {values, nil, St, CatchEdges, Terr_1};
                                    false ->
                                        Ce2 = case ((al_car(Ins) =:= 15) andalso
                                            maps:is_key(xav_lbl_key(al_nth(2, Ins)), L2b) andalso
                                            (maps:get(xav_lbl_key(al_nth(2, Ins)), L2b, nil) > 0)) of
                                            true ->
                                                al_cons(al_cons(maps:get(xav_lbl_key(al_nth(2, Ins)), L2b, nil), xav_amir_handler_st(
    xav_amir_mk_st(
        al_nth(0, Nst_1),
        al_nth(1, Nst_1),
        al_nth(2, Nst_1),
        al_nth(3, Nst_1),
        al_nth(4, Nst_1),
        al_nth(5, Nst_1),
        xav_rslots_drop_fx(al_nth(6, Nst_1)),
        al_nth(7, Nst_1),
        al_nth(8, Nst_1),
        al_nth(9, Nst_1),
        al_nth(10, Nst_1)
    ),
    al_nth(0, St),
    al_map_get_or(al_nth(10, St), 35, nil)
)), Ce1);
                                            false -> Ce1
                                        end,
                                        xav_amir_exec_blk(
                                            al_wrap((Idx + 1)),
                                            End,
                                            Imap,
                                            Nst_1,
                                            FnName,
                                            MetaNgc,
                                            IsJtbl,
                                            Jinfo,
                                            NextTailK,
                                            L2b,
                                            RtTbls,
                                            CodeLbls,
                                            Ce2,
                                            Ins,
                                            CurVk,
                                            CurAux,
                                            CurNfx,
                                            xav_amir_lrip_step(Ins, Lrip, al_nth(0, St))
                                        )
                                end
                        end
                end
            end
        end
    end.

%% Merge outgoing MIR abstract states into target blocks and push any block whose entry state widened onto the worklist.
% -spec xav_amir_prop_edges(xai_edge_list(), xai_state_map(), xai_int_list(), string()) -> any().
xav_amir_prop_edges(Edges, InStates, Wl, FnName) ->
    case (Edges =:= nil orelse Edges =:= []) of
        true -> {values, true, InStates, Wl, nil};
        false ->
            E = al_car(Edges),
            Tgt = al_car(E),
            St = al_cdr(E),
            case (not maps:is_key(Tgt, InStates)) of
                true -> xav_amir_prop_edges(al_cdr(Edges), al_put(InStates, Tgt, St), al_cons(Tgt, Wl), FnName);
                false ->
                    {values, Ok, Mrg} = xav_amir_st_merge(maps:get(Tgt, InStates, nil), St, FnName, Tgt),
                    case (Ok =:= nil orelse Ok =:= []) of
                        true -> {values, nil, InStates, Wl, Mrg};
                        false -> case al_truthy(xav_amir_st_eq_p(maps:get(Tgt, InStates, nil), Mrg)) of
                            true -> xav_amir_prop_edges(al_cdr(Edges), InStates, Wl, FnName);
                            false -> xav_amir_prop_edges(al_cdr(Edges), al_put(InStates, Tgt, Mrg), al_cons(Tgt, Wl), FnName)
                        end
                    end
            end
    end.

%% Recognize AIR switch jump-table dispatch:
%%   (15 base "xjtbl_<id>") (44 dst base idx) [<=3 non-dst-writing reloads] (60 dst)
%% The table may also sit behind an XAO object prefix (`std_xjtbl_1`, xav-amir-user-ns-p), which xav-amir-block-succs
%% then rejects as another unit's table.
%% Collects local "xjta_*" and "xjtd_*" blocks defined in THIS function (never cross-function!). The table load must
%% be the plain 4-operand form (a displacement would read past the table), and no instruction between it and the
%% `jmp dst` may write dst: xav-gpr-write-superset fails closed on calls, call-r and unknown ops (whose GPR write mask
%% is 0 in the rw tables), and a syscall or `rep movs` aborts the match outright, so the jump goes through the table
%% word the load produced.
% -spec xav_amir_jtbl_find_mov(xai_inst_vec(), integer(), integer(), integer(), integer()) -> any().
xav_amir_jtbl_find_mov(Imap, StartIdx, CurIdx, DstReg, Rem) ->
    case ((CurIdx < StartIdx) orelse (Rem < 0)) of
        true -> nil;
        false -> Ins = al_at(Imap, CurIdx),
        Op = al_car(Ins),
        case ((Op =:= 44) andalso (al_nth(1, Ins) =:= DstReg)) of
            true -> case ((CurIdx > StartIdx) andalso (xav_list_len(Ins) =:= 4)) of
                true ->
                    I2 = al_at(Imap, al_wrap((CurIdx - 1))),
                    case ((al_car(I2) =:= 15) andalso
                        (al_nth(1, I2) =:= al_nth(2, Ins)) andalso
                        is_list(al_nth(2, I2)) andalso
                        al_truthy(xav_amir_user_ns_p(al_nth(2, I2), "xjtbl_"))) of
                        true -> al_nth(2, I2);
                        false -> nil
                    end;
                false -> nil
            end;
            false -> case ((Op =:= 9) orelse (Op =:= 59) orelse (Op =:= 53) orelse (Op =:= 54) orelse (Op =:= 55)) of
                true -> nil;
                false -> case (not ((xav_gpr_write_superset(Ins) band xav_bit(DstReg)) =:= 0)) of
                    true -> nil;
                    false -> xav_amir_jtbl_find_mov(Imap, StartIdx, al_wrap((CurIdx - 1)), DstReg, al_wrap((Rem - 1)))
                end
            end
        end
    end.

%% Collect block IDs for all jump-table arm (`xjta_*`) and default (`xjtd_*`) labels in a function as conservative indirect-jump successors.
% -spec xav_amir_collect_xjta_loop(list(), xai_str_int_map(), xai_int_list()) -> xai_int_list().
xav_amir_collect_xjta_loop(Llist, L2b, Acc) ->
    case (Llist =:= nil orelse Llist =:= []) of
        true -> Acc;
        false ->
            Lbl = al_car(Llist),
            case (is_list(Lbl) andalso
                (al_truthy(xav_str_starts_with_p(Lbl, "xjta_")) orelse
                    al_truthy(xav_str_starts_with_p(Lbl, "xjtd_")))) of
                true -> xav_amir_collect_xjta_loop(al_cdr(Llist), L2b, al_cons(maps:get(xav_lbl_key(Lbl), L2b, nil), Acc));
                false -> xav_amir_collect_xjta_loop(al_cdr(Llist), L2b, Acc)
            end
    end.

%% Resolve one jump table's emitted .data target label strings into deduplicated local block IDs, failing closed
%% if any target is not a defined local label in `l2b`, and recording all claimed target label keys.
% -spec xav_amir_resolve_jtbl_tgts(any(), string(), xai_str_int_map(), string(), xai_int_set(), xai_int_list(), xai_str_set()) -> any().
xav_amir_resolve_jtbl_tgts(Tgts, Tlbl, L2b, FnName, Bseen, Bids, Claimed) ->
    case (Tgts =:= nil orelse Tgts =:= []) of
        true -> {values, true, nil, lists:reverse(Bids), Claimed};
        false ->
            Tgt = al_car(Tgts),
            K = xav_lbl_key(Tgt),
            case (not maps:is_key(K, L2b)) of
                true -> {values, nil, (FnName ++ ": jump table " ++ Tlbl ++ " references unknown local label " ++ Tgt), nil, Claimed};
                false ->
                    Bid = maps:get(K, L2b, nil),
                    Claimed1 = al_put(Claimed, K, true),
                    case maps:is_key(Bid, Bseen) of
                        true -> xav_amir_resolve_jtbl_tgts(al_cdr(Tgts), Tlbl, L2b, FnName, Bseen, Bids, Claimed1);
                        false ->
                            xav_amir_resolve_jtbl_tgts(
                                al_cdr(Tgts),
                                Tlbl,
                                L2b,
                                FnName,
                                al_put(Bseen, Bid, true),
                                al_cons(Bid, Bids),
                                Claimed1
                            )
                    end
            end
    end.

%% Build the verified `xjtbl_* -> target-block-ids` map and the set of all claimed target labels from a function's
%% 6th-element jump-table metadata, rejecting duplicate table entries or unknown targets.
% -spec xav_amir_build_jtbl_map(any(), xai_str_int_map(), string(), xai_jtbl_map(), xai_str_set()) -> any().
xav_amir_build_jtbl_map(Jtbls, L2b, FnName, Jmap, Claimed) ->
    case (Jtbls =:= nil orelse Jtbls =:= []) of
        true -> {values, true, nil, Jmap, Claimed};
        false ->
            Jt = al_car(Jtbls),
            Tlbl = al_car(Jt),
            case maps:is_key(Tlbl, Jmap) of
                true -> {values, nil, (FnName ++ ": duplicate jump-table metadata for " ++ Tlbl), Jmap, Claimed};
                false ->
                    {values, Ok, Err, Bids, Claimed1} = xav_amir_resolve_jtbl_tgts(al_cdr(Jt), Tlbl, L2b, FnName, #{}, nil, Claimed),
                    case (Ok =:= nil orelse Ok =:= []) of
                        true -> {values, nil, Err, Jmap, Claimed1};
                        false -> xav_amir_build_jtbl_map(al_cdr(Jtbls), L2b, FnName, al_put(Jmap, Tlbl, Bids), Claimed1)
                    end
            end
    end.

%% Fail closed if any `xjta_*` or `xjtd_*` label defined in the function is omitted from jump-table metadata.
% -spec xav_amir_check_unclaimed_jtbl_lbls(list(), xai_str_set(), string()) -> any().
xav_amir_check_unclaimed_jtbl_lbls(Llist, Claimed, FnName) ->
    case (Llist =:= nil orelse Llist =:= []) of
        true -> nil;
        false ->
            Lbl = al_car(Llist),
            case (is_list(Lbl) andalso
                (al_truthy(xav_str_starts_with_p(Lbl, "xjta_")) orelse
                    al_truthy(xav_str_starts_with_p(Lbl, "xjtd_"))) andalso
                (not maps:is_key(xav_lbl_key(Lbl), Claimed))) of
                true -> (FnName ++ ": jump-table target label " ++ Lbl ++ " is unaccounted for in jump-table metadata");
                false -> xav_amir_check_unclaimed_jtbl_lbls(al_cdr(Llist), Claimed, FnName)
            end
    end.

%% Fail closed if any table in jump-table metadata was never reached by a verified `op 60` dispatch in the CFG.
% -spec xav_amir_check_unreached_jtbls(xai_str_list(), xai_str_set(), string()) -> any().
xav_amir_check_unreached_jtbls(Keys, SeenJtbls, FnName) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> nil;
        false -> case (not maps:is_key(al_car(Keys), SeenJtbls)) of
            true -> (FnName ++ ": jump table " ++ al_car(Keys) ++ " in metadata is never reached by any verified dispatch");
            false -> xav_amir_check_unreached_jtbls(al_cdr(Keys), SeenJtbls, FnName)
        end
    end.

%% Compute CFG successors for a MIR basic block, resolving validated `xjtbl_*` jump-table indirect jumps (`op 60`) from
%% verified per-table `.data` metadata when present (failing closed on missing tables) or conservatively to all
%% `xjta_*`/`xjtd_*` arms when metadata is absent (5-element dumps). Returns (values succs is-jtbl err disp-tlbl).
% -spec xav_amir_block_succs(integer(), integer(), xai_int_list_map(), xai_inst_vec(), list(), xai_str_int_map(), string(), boolean(), xai_jtbl_map()) -> any().
xav_amir_block_succs(B, Nb, Bmap, Imap, Llist, L2b, FnName, HasJtblMeta, JtblMap) ->
    Br = maps:get(B, Bmap, nil),
    S = al_nth(0, Br),
    E = al_nth(1, Br),
    LastIdx = al_wrap((E - 1)),
    Ins = al_at(Imap, LastIdx),
    Op = al_car(Ins),
    case (Op =:= 60) of
        true ->
            Tlbl = xav_amir_jtbl_find_mov(Imap, S, al_wrap((LastIdx - 1)), al_nth(1, Ins), 3),
            case ((not (Tlbl =:= nil orelse Tlbl =:= [])) andalso
                (not al_truthy(xav_str_starts_with_p(Tlbl, "xjtbl_")))) of
                true -> {values, nil, nil, (FnName ++ "@" ++ al_str(LastIdx) ++ ": jump-table dispatch through another unit's table " ++ Tlbl), nil};
                false -> case (not (Tlbl =:= nil orelse Tlbl =:= [])) of
                    true -> case al_truthy(HasJtblMeta) of
                        true ->
                            case (not maps:is_key(Tlbl, JtblMap)) of
                                true -> {values, nil, nil, (FnName ++ "@" ++ al_str(LastIdx) ++ ": jump-table dispatch " ++ Tlbl ++ " missing from jump-table metadata"), nil};
                                false ->
                                    Js = maps:get(Tlbl, JtblMap, nil),
                                    case (Js =:= nil orelse Js =:= []) of
                                        true -> {values, nil, nil, (FnName ++ "@" ++ al_str(LastIdx) ++ ": empty jump-table target list for " ++ Tlbl), nil};
                                        false -> {values, Js, true, nil, Tlbl}
                                    end
                            end;
                        false -> {values, nil, nil, (FnName ++ "@" ++ al_str(LastIdx) ++ ": jump-table dispatch " ++ Tlbl ++ " missing jump-table metadata"), nil}
                    end;
                    false -> {values, nil, nil, nil, nil}
                end
            end;
        false ->
            {values, Succs, IsJtbl, FallErr} = xav_block_succs(B, Nb, Bmap, Imap, Llist, L2b, FnName),
            {values, Succs, IsJtbl, FallErr, nil}
    end.

%% Pair MIR CFG successors with outgoing state, refining `aux` fixnum provenance, `nfx`, value kinds and the re-tested frame
%% slot `fx-slot` along the fixnum-guard edge (`fx-blk`) and zero-equality edge (`z-blk`), and setting `r9-catch-ptr` (2048)
%% / `mv-marker-ok` (4096) along `fall-blk`.
% -spec xav_amir_make_edges_fx(xai_int_list(), list(), integer(), integer(), integer(), any(), integer(), integer(), boolean(), boolean(), xai_edge_list()) -> xai_edge_list().
xav_amir_make_edges_fx(Succs, St, FallBlk, FxBlk, FxMask, FxSlot, ZBlk, ZMask, CatchFallP, MvFallP, Acc) ->
    case (Succs =:= nil orelse Succs =:= []) of
        true -> Acc;
        false ->
            Sb = al_car(Succs),
            DoFx1 = ((not (FxMask =:= 0)) andalso (Sb =:= FxBlk)),
            DoZ = ((not al_truthy(DoFx1)) andalso (not (ZMask =:= 0)) andalso (Sb =:= ZBlk)),
            DoFx = case DoFx1 of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> DoZ end,
            Em = case al_truthy(DoFx1) of
                true -> FxMask;
                false -> case al_truthy(DoZ) of
                    true -> ZMask;
                    false -> 0
                end
            end,
            DoCp = case al_truthy(CatchFallP) of true -> (Sb =:= FallBlk); false -> nil end,
            DoMv = case al_truthy(MvFallP) of true -> (Sb =:= FallBlk); false -> nil end,
            Est = case (al_truthy(DoFx) orelse al_truthy(DoCp) orelse al_truthy(DoMv)) of
                true ->
                    Fl0 = al_nth(2, St),
                    Fl1 = case al_truthy(DoCp) of
                        true -> xav_flag_set(Fl0, 2048);
                        false -> Fl0
                    end,
                    Nfl = case al_truthy(DoMv) of
                        true -> xav_flag_set(Fl1, 4096);
                        false -> Fl1
                    end,
                    Aux = al_nth(8, St),
                    Fvm = case al_truthy(DoFx) of
                        true -> xav_fx_vk_mask(Em, St);
                        false -> 0
                    end,
                    Nfxm = ((Fvm bxor 65535) band 65535),
                    Naux = case al_truthy(DoFx) of
                        true ->
                            xav_amir_pack_aux(
                                (Aux band 65535),
                                (((Aux bsr 16) band 65535) bor Fvm),
                                (((Aux bsr 32) band 65535) band Nfxm)
                            );
                        false -> Aux
                    end,
                    Nnfx = case al_truthy(DoFx) of
                        true -> (al_nth(9, St) band Nfxm);
                        false -> al_nth(9, St)
                    end,
                    Nvk = case al_truthy(DoFx) of
                        true -> xav_vk_fx_mask_loop(al_nth(5, St), Fvm, 0);
                        false -> al_nth(5, St)
                    end,
                    Rtag = case (al_truthy(DoFx1) andalso (not (Fvm =:= 0)) andalso (not (FxSlot =:= nil orelse FxSlot =:= []))) of
                        true -> maps:get(FxSlot, al_nth(6, St), nil);
                        false -> true
                    end,
                    Nrs = case (al_truthy(DoFx1) andalso
                        (not (Fvm =:= 0)) andalso
                        (not (FxSlot =:= nil orelse FxSlot =:= [])) andalso
                        al_truthy(xav_flag_p(Fl0, 1)) andalso
                        ((Rtag =:= nil orelse Rtag =:= []) orelse (Rtag =:= nfx) orelse (Rtag =:= fx))) of
                        true -> al_put(al_nth(6, St), FxSlot, fx);
                        false -> al_nth(6, St)
                    end,
                    xav_amir_mk_st(
                        al_nth(0, St),
                        al_nth(1, St),
                        Nfl,
                        al_nth(3, St),
                        al_nth(4, St),
                        Nvk,
                        Nrs,
                        al_nth(7, St),
                        Naux,
                        Nnfx,
                        al_nth(10, St)
                    );
                false -> St
            end,
            xav_amir_make_edges_fx(
                al_cdr(Succs),
                St,
                FallBlk,
                FxBlk,
                FxMask,
                FxSlot,
                ZBlk,
                ZMask,
                CatchFallP,
                MvFallP,
                al_cons(al_cons(Sb, Est), Acc)
            )
    end.

%% Target block of the zero edge of a catch-chain emptiness test ending block `[s, e)` (`cmp r, 0` or `test r, r`,
%% then `je`/`jne` between two local blocks) when `r` holds exactly gs:[208] ('ctop) in `st`, else -1. Never accepts
%% non-zero fixnum constants like `cmp r, 64` that `xav-zero-guard-edge` generalizes for fixnum-constant guards.
% -spec xav_amir_cempty_blk(xai_inst_vec(), integer(), integer(), xai_str_int_map(), integer(), list()) -> integer().
xav_amir_cempty_blk(Imap, S, E, L2b, FallBlk, St) ->
    I0 = al_wrap((E - 1)),
    case (I0 < al_wrap((S + 1))) of
        true -> -1;
        false ->
            Ins0 = al_at(Imap, I0),
            Ins1 = al_at(Imap, al_wrap((I0 - 1))),
            Op0 = al_car(Ins0),
            Op1 = al_car(Ins1),
            R = case ((Op1 =:= 28) andalso is_number(al_nth(1, Ins1)) andalso (al_nth(1, Ins1) =:= al_nth(2, Ins1))) of
                true -> al_nth(1, Ins1);
                false -> case ((Op1 =:= 10) andalso is_number(al_nth(1, Ins1)) andalso (al_nth(2, Ins1) =:= 0)) of
                    true -> al_nth(1, Ins1);
                    false -> -1
                end
            end,
            case ((R < 0) orelse
                (R >= 16) orelse
                (not ((Op0 =:= 5) orelse (Op0 =:= 6))) orelse
                (not (xav_fpm_tc_kind(al_nth(10, St), R) =:= ctop))) of
                true -> -1;
                false ->
                    Cc = al_nth(1, Ins0),
                    Tgt = al_nth(2, Ins0),
                    Tk = xav_lbl_key(Tgt),
                    case (Cc =:= "ne") of
                        true -> case (al_truthy(xav_trap_label_p(Tgt)) orelse
                            (maps:is_key(Tk, L2b) andalso (not (maps:get(Tk, L2b, nil) =:= FallBlk)))) of
                            true -> FallBlk;
                            false -> -1
                        end;
                        false -> case ((Cc =:= "e") andalso maps:is_key(Tk, L2b) andalso (not (maps:get(Tk, L2b, nil) =:= FallBlk))) of
                            true -> maps:get(Tk, L2b, nil);
                            false -> -1
                        end
                    end
            end
    end.

%% Target block of the non-zero edge of the catch-chain emptiness test that xav-amir-cempty-blk recognizes (the fall
%% edge of `je`, the local target of `jne`), where gs:[208] is a record and `ctop + 32` the free slot, else -1.
% -spec xav_amir_cnonempty_blk(xai_inst_vec(), integer(), integer(), xai_str_int_map(), integer(), list()) -> integer().
xav_amir_cnonempty_blk(Imap, S, E, L2b, FallBlk, St) ->
    case (xav_amir_cempty_blk(Imap, S, E, L2b, FallBlk, St) < 0) of
        true -> -1;
        false ->
            I0 = al_at(Imap, al_wrap((E - 1))),
            Tk = xav_lbl_key(al_nth(2, I0)),
            case (al_nth(1, I0) =:= "e") of
                true -> FallBlk;
                false -> case maps:is_key(Tk, L2b) of
                    true -> maps:get(Tk, L2b, nil);
                    false -> -1
                end
            end
    end.

%% Target block of the in-bounds edge of the h.catch.enter depth check ending block `[s, e)` (`cmp slot, lim` with
%% `slot` exactly the free 'cslot and `lim` exactly `tcb + 63392`, the end of the primary catch-record stack, in `st`,
%% then `jae`, whose fall edge is in bounds, or `jb`, whose taken edge is, between two distinct blocks), else -1.
%% Records are 32-byte aligned from gs:[0] + 8704, so `slot < tcb + 63392` keeps all 32 bytes of the free record
%% inside the stack.
% -spec xav_amir_cbound_blk(xai_inst_vec(), integer(), integer(), xai_str_int_map(), integer(), list()) -> integer().
xav_amir_cbound_blk(Imap, S, E, L2b, FallBlk, St) ->
    case (al_wrap((E - S)) < 2) of
        true -> -1;
        false ->
            I1 = al_at(Imap, al_wrap((E - 2))),
            I0 = al_at(Imap, al_wrap((E - 1))),
            Fpm = al_nth(10, St),
            case (not ((al_car(I1) =:= 22) andalso
                ((al_car(I0) =:= 5) orelse (al_car(I0) =:= 6)) andalso
                (xav_fpm_tc_kind(Fpm, al_nth(1, I1)) =:= cslot) andalso
                (xav_fpm_tc_prov(Fpm, al_nth(2, I1)) =:= al_cons(tcb, 63392)))) of
                true -> -1;
                false ->
                    Cc = al_nth(1, I0),
                    Tk = xav_lbl_key(al_nth(2, I0)),
                    Tb = case maps:is_key(Tk, L2b) of
                        true -> maps:get(Tk, L2b, nil);
                        false -> -1
                    end,
                    case (Tb =:= FallBlk) of
                        true -> -1;
                        false -> case (Cc =:= "ae") of
                            true -> FallBlk;
                            false -> case ((Cc =:= "b") andalso (Tb >= 0)) of
                                true -> Tb;
                                false -> -1
                            end
                        end
                    end
            end
    end.

%% `fpm` with each catch-chain fact `(key . value)` of `facts` set (see xav-fpm-drop-catch-facts).
% -spec xav_fpm_put_facts(xai_fp_map(), list()) -> xai_fp_map().
xav_fpm_put_facts(Fpm, Facts) ->
    case (Facts =:= nil orelse Facts =:= []) of
        true -> Fpm;
        false -> xav_fpm_put_facts(al_put(Fpm, al_car(al_car(Facts)), al_cdr(al_car(Facts))), al_cdr(Facts))
    end.

%% Mark the edges of `edges` that enter block `cb` with the catch-chain facts `facts`: on the zero edge of a gs:[208]
%% test (xav-amir-cempty-blk) the proven-empty chain (key 32 'cempty), whose free slot gs:[0] + 8704 is inside the
%% catch-record stack (key 34 'cbound), on its non-zero edge (xav-amir-cnonempty-blk) the non-empty chain (key 32
%% 'cnonempty), and on the in-bounds edge of the depth check (xav-amir-cbound-blk) 'cbound alone; the edge order is
%% kept.
% -spec xav_amir_mark_facts(xai_edge_list(), integer(), list(), xai_edge_list()) -> xai_edge_list().
xav_amir_mark_facts(Edges, Cb, Facts, Acc) ->
    case (Edges =:= nil orelse Edges =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ed = al_car(Edges),
            St = al_cdr(Ed),
            Ned = case (al_car(Ed) =:= Cb) of
                true ->
                    al_cons(al_car(Ed), xav_amir_mk_st(
    al_nth(0, St),
    al_nth(1, St),
    al_nth(2, St),
    al_nth(3, St),
    al_nth(4, St),
    al_nth(5, St),
    al_nth(6, St),
    al_nth(7, St),
    al_nth(8, St),
    al_nth(9, St),
    xav_fpm_put_facts(al_nth(10, St), Facts)
));
                false -> Ed
            end,
            xav_amir_mark_facts(al_cdr(Edges), Cb, Facts, al_cons(Ned, Acc))
    end.

%% Worklist fixed-point verifier for one lowered x86-64 AIR MIR function, checking CFG safety, R1-R4 GC/ABI invariants, fixnum edges, jump-table bounds, catch-ret unwinds, and catch edges.
% -spec xav_amir_wl_loop(xai_int_list(), integer(), xai_int_list_map(), xai_inst_vec(), list(), xai_str_int_map(), xai_state_map(), string(), any(), list(), xai_str_set(), boolean(), xai_jtbl_map(), xai_str_int_map(), xai_str_set(), integer(), map()) -> any().
xav_amir_wl_loop(Wl, Nb, Bmap, Imap, Llist, L2b, InStates, FnName, MetaNgc, RtTbls, CodeLbls, HasJtblMeta, JtblMap, JspanMap, SeenJtbls, Steps, EqM) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> case al_truthy(HasJtblMeta) of
            true ->
                Uerr = xav_amir_check_unreached_jtbls(maps:keys(JtblMap), SeenJtbls, FnName),
                case (Uerr =:= nil orelse Uerr =:= []) of
                    true -> {values, true, "OK"};
                    false -> {values, nil, Uerr}
                end;
            false -> {values, true, "OK"}
        end;
        false -> case (Steps =< 0) of
            true -> {values, nil, (FnName ++ ": AIR MIR CFG verifier exceeded iteration bound")};
            false -> B = al_car(Wl),
            Rem = al_cdr(Wl),
            Br = maps:get(B, Bmap, nil),
            S = al_nth(0, Br),
            E = al_nth(1, Br),
            {values, Succs, IsJtbl, FallErr, DispTlbl} = xav_amir_block_succs(B, Nb, Bmap, Imap, Llist, L2b, FnName, HasJtblMeta, JtblMap),
            case (not (FallErr =:= nil orelse FallErr =:= [])) of
                true -> {values, nil, FallErr};
                false ->
                    Seen2 = case (DispTlbl =:= nil orelse DispTlbl =:= []) of
                        true -> SeenJtbls;
                        false -> al_put(SeenJtbls, DispTlbl, true)
                    end,
                    Nb1 = al_wrap((B + 1)),
                    Jinfo = case al_truthy(IsJtbl) of
                        true ->
                            case ((DispTlbl =:= nil orelse DispTlbl =:= []) orelse (not maps:is_key(DispTlbl, JspanMap))) of
                                true -> 'jtbl-err';
                                false ->
                                    {values, Jlidx, Jtl} = xav_amir_jtbl_load_site(Imap, S, al_wrap((E - 2)), al_nth(1, al_at(Imap, al_wrap((E - 1)))), 3),
                                    case ((Jlidx >= 0) andalso (Jtl =:= DispTlbl)) of
                                        true -> [Jlidx, Jtl, maps:get(DispTlbl, JspanMap, nil)];
                                        false -> 'jtbl-err'
                                    end
                            end;
                        false -> nil
                    end,
                    NextTailK = case ((Nb1 < Nb) andalso (Succs =:= [Nb1])) of
                        true ->
                            Nbr = maps:get(Nb1, Bmap, nil),
                            Ns = xav_amir_skip_lbls(Imap, al_nth(0, Nbr), al_nth(1, Nbr)),
                            case al_truthy(xav_amir_catch_ret_tail_p(Imap, Ns, al_nth(1, Nbr))) of
                                true -> al_nth(2, al_at(Imap, Ns));
                                false -> 0
                            end;
                        false -> 0
                    end,
                    case (Jinfo =:= 'jtbl-err') of
                        true -> {values, nil, (FnName ++ ": jump-table dispatch " ++ al_str(DispTlbl) ++ " failed bounds-site match")};
                        false ->
                            {values, OkB, OutSt, Cedges, ErrB} = xav_amir_exec_blk(
                                S,
                                E,
                                Imap,
                                maps:get(B, InStates, nil),
                                FnName,
                                MetaNgc,
                                IsJtbl,
                                Jinfo,
                                NextTailK,
                                L2b,
                                RtTbls,
                                CodeLbls,
                                nil,
                                nil,
                                0,
                                0,
                                0,
                                nil
                            ),
                            case (OkB =:= nil orelse OkB =:= []) of
                                true -> {values, nil, ErrB};
                                false ->
                                    {values, FxBlk, FxMask, ZBlk, ZMask} = begin
                                        Pre = maps:get(B, EqM, nil),
                                        {values, Gb, Gm} = xav_fx_guard_edge(
                                            Imap,
                                            S,
                                            E,
                                            L2b,
                                            al_wrap((B + 1)),
                                            case (is_list(Pre) andalso Pre =/= []) of
                                                true -> al_car(Pre);
                                                false -> nil
                                            end
                                        ),
                                        case (Gb >= 0) of
                                            true -> {values, Gb, Gm, -1, 0};
                                            false ->
                                                {values, Ib, Im} = xav_impl_guard_edge(
                                                    Imap,
                                                    S,
                                                    E,
                                                    L2b,
                                                    al_wrap((B + 1)),
                                                    case (is_list(Pre) andalso Pre =/= []) of
                                                        true -> al_cdr(Pre);
                                                        false -> nil
                                                    end
                                                ),
                                                {values, Zb, Zm} = xav_zero_guard_edge(
                                                    Imap,
                                                    S,
                                                    E,
                                                    L2b,
                                                    al_wrap((B + 1)),
                                                    case (is_list(Pre) andalso Pre =/= []) of
                                                        true -> al_car(Pre);
                                                        false -> nil
                                                    end
                                                ),
                                                case (Ib >= 0) of
                                                    true -> {values, Ib, Im, Zb, Zm};
                                                    false -> {values, Zb, Zm, -1, 0}
                                                end
                                        end
                                    end,
                                    {values, UbBlk, UbReg, UbLim} = xav_ubnd_branch_edge(Imap, S, E, L2b, al_wrap((B + 1))),
                                    CatchFallP = xav_amir_fallthrough_catch_ptr_p(Imap, S, E),
                                    MvFallP = xav_amir_fallthrough_mv_marker_p(Imap, S, E, L2b, al_wrap((B + 1))),
                                    FxSlot = case (FxBlk < 0) of
                                        true -> nil;
                                        false -> xav_fx_guard_slot(Imap, S, E)
                                    end,
                                    CeBlk = xav_amir_cempty_blk(Imap, S, E, L2b, al_wrap((B + 1)), OutSt),
                                    CnBlk = xav_amir_cnonempty_blk(Imap, S, E, L2b, al_wrap((B + 1)), OutSt),
                                    CbBlk = xav_amir_cbound_blk(Imap, S, E, L2b, al_wrap((B + 1)), OutSt),
                                    FxEdges = xav_amir_make_edges_fx(
                                        Succs,
                                        OutSt,
                                        al_wrap((B + 1)),
                                        FxBlk,
                                        FxMask,
                                        FxSlot,
                                        ZBlk,
                                        ZMask,
                                        CatchFallP,
                                        MvFallP,
                                        nil
                                    ),
                                    UbEdges = case (UbBlk < 0) of
                                        true -> FxEdges;
                                        false -> xav_ubnd_mark_edges(FxEdges, UbBlk, UbReg, UbLim, nil)
                                    end,
                                    CeEdges0 = case (CeBlk < 0) of
                                        true -> UbEdges;
                                        false -> xav_amir_mark_facts(UbEdges, CeBlk, [al_cons(32, cempty), al_cons(34, cbound)], nil)
                                    end,
                                    CeEdges = case (CnBlk < 0) of
                                        true -> CeEdges0;
                                        false -> xav_amir_mark_facts(CeEdges0, CnBlk, [al_cons(32, cnonempty)], nil)
                                    end,
                                    AllEdges = xav_append_fast(
                                        case (CbBlk < 0) of
                                            true -> CeEdges;
                                            false -> xav_amir_mark_facts(CeEdges, CbBlk, [al_cons(34, cbound)], nil)
                                        end,
                                        Cedges
                                    ),
                                    {values, OkP, Is2, Wl2, ErrP} = xav_amir_prop_edges(AllEdges, InStates, Rem, FnName),
                                    case (OkP =:= nil orelse OkP =:= []) of
                                        true -> {values, nil, ErrP};
                                        false ->
                                            xav_amir_wl_loop(
                                                Wl2,
                                                Nb,
                                                Bmap,
                                                Imap,
                                                Llist,
                                                L2b,
                                                Is2,
                                                FnName,
                                                MetaNgc,
                                                RtTbls,
                                                CodeLbls,
                                                HasJtblMeta,
                                                JtblMap,
                                                JspanMap,
                                                Seen2,
                                                al_wrap((Steps - 1)),
                                                EqM
                                            )
                                    end
                            end
                    end
            end
        end
    end.

%% Check entry stack guard covering `min-frame` bytes: fast 3-instruction `gs:[504]` guard for frames <= 4096 B,
%% or the 7-instruction frame-sized guard (or 4-instruction huge-frame trap) with verified size and skip target.
% -spec xav_amir_has_guard_p(list(), any()) -> boolean().
xav_amir_has_guard_p(Insts, MinFrame) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> nil;
        false -> case (al_pairp(al_cdr(Insts)) andalso
            al_pairp(al_cdr(al_cdr(Insts))) andalso
            (al_car(Insts) =:= [70, 11, 504]) andalso
            (((MinFrame =< 4096) andalso
                    (al_nth(1, Insts) =:= [22, 4, 11]) andalso
                    (al_nth(2, Insts) =:= [5, "be", "rt_sb_stack_err"])) orelse
                ((al_nth(1, Insts) =:= [28, 11, 11]) andalso
                    al_pairp(al_nth(2, Insts)) andalso
                    (al_car(al_nth(2, Insts)) =:= 5) andalso
                    (al_nth(1, al_nth(2, Insts)) =:= "e") andalso
                    al_pairp(al_cdr(al_cdr(al_cdr(Insts)))) andalso
                    al_truthy(begin
                        Lok = al_nth(2, al_nth(2, Insts)),
                        R3 = al_cdr(al_cdr(al_cdr(Insts))),
                        case ((al_car(R3) =:= [7, "rt_sb_stack_err"]) andalso
                            al_pairp(al_cdr(R3)) andalso
                            (al_nth(1, R3) =:= [0, Lok])) of
                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                            _ ->
                                case al_pairp(al_cdr(R3)) of
                                    true ->
                                        case al_pairp(al_cdr(al_cdr(R3))) of
                                            true ->
                                                case al_pairp(al_cdr(al_cdr(al_cdr(R3)))) of
                                                    true ->
                                                        case al_pairp(al_cdr(al_cdr(al_cdr(al_cdr(R3))))) of
                                                            true ->
                                                                case al_pairp(al_car(R3)) of
                                                                    true ->
                                                                        case (al_car(al_car(R3)) =:= 11) of
                                                                            true ->
                                                                                case (al_nth(1, al_car(R3)) =:= 11) of
                                                                                    true ->
                                                                                        case al_truthy(begin
                                                                                            Imm = al_nth(2, al_car(R3)),
                                                                                            (is_number(Imm) andalso (not is_float(Imm)) andalso (Imm > 4096) andalso (Imm >= MinFrame))
                                                                                        end) of
                                                                                            true ->
                                                                                                ((al_nth(1, R3) =:= [5, "b", "rt_sb_stack_err"]) andalso
                                                                                                    (al_nth(2, R3) =:= [22, 4, 11]) andalso
                                                                                                    (al_nth(3, R3) =:= [5, "be", "rt_sb_stack_err"]) andalso
                                                                                                    (al_nth(4, R3) =:= [0, Lok]));
                                                                                            false -> nil
                                                                                        end;
                                                                                    false -> nil
                                                                                end;
                                                                            false -> nil
                                                                        end;
                                                                    false -> nil
                                                                end;
                                                            false -> nil
                                                        end;
                                                    false -> nil
                                                end;
                                            false -> nil
                                        end;
                                    false -> nil
                                end
                        end
                    end)))) of
            true -> true;
            false -> xav_amir_has_guard_p(al_cdr(Insts), MinFrame)
        end
    end.

%% Verify one AIR-lowered x86-64 MIR function entry: (fn-lbl meta-ngc tot-bytes noguard-p insts [jtbls])
% -spec xav_amir_verify_fn(any(), xai_str_set(), list(), xai_str_set()) -> any().
xav_amir_verify_fn(Fent, FnEntries, RtTbls, CodeLbls) ->
    Flen = case (is_list(Fent) andalso Fent =/= []) of
        true -> xav_list_len(Fent);
        false -> -1
    end,
    case (not ((Flen =:= 5) orelse (Flen =:= 6))) of
        true -> {values, nil, "malformed AIR MIR function entry", 0};
        false ->
            FnName = al_str(al_nth(0, Fent)),
            MetaNgc = al_nth(1, Fent),
            TotBytes = al_nth(2, Fent),
            NoguardP = al_nth(3, Fent),
            Insts = al_nth(4, Fent),
            HasJtblMeta = (Flen =:= 6),
            ReqFrame = case (is_number(TotBytes) andalso (not is_float(TotBytes)) andalso (TotBytes > 0)) of
                true -> (TotBytes + 16);
                false -> 0
            end,
            case ((Insts =:= nil orelse Insts =:= []) orelse
                (xav_list_len(Insts) < 1) orelse
                (not al_pairp(al_car(Insts))) orelse
                (not (al_car(al_car(Insts)) =:= 0)) orelse
                (not al_pairp(al_cdr(al_car(Insts)))) orelse
                (not (xav_lbl_key(al_nth(1, al_car(Insts))) =:= xav_lbl_key(FnName)))) of
                true -> {values, nil, (FnName ++ ": AIR MIR function must start with (0 fn-lbl)"), 0};
                false -> case ((NoguardP =:= nil orelse NoguardP =:= []) andalso
                    (not al_truthy(xav_amir_has_guard_p(Insts, ReqFrame)))) of
                    true -> {values, nil, (FnName ++ ": missing entry stack guard (gs:[504])"), 0};
                    false -> LocalLbls = xav_collect_labels_loop(Insts, #{}),
                    StrictP = xav_rt_strict_unpriv_p(RtTbls),
                    Berr = xav_amir_check_bounds_loop(Insts, 0, FnName, LocalLbls, FnEntries, CodeLbls, StrictP),
                    case (not (Berr =:= nil orelse Berr =:= [])) of
                        true -> {values, nil, Berr, 0};
                        false ->
                            IdxRes = xav_index_fn(Insts),
                            N = al_nth(0, IdxRes),
                            Imap = al_nth(1, IdxRes),
                            L2i = al_nth(2, IdxRes),
                            Llist = al_nth(3, IdxRes),
                            Bstarts = al_nth(4, IdxRes),
                            BlkRes = xav_build_blocks_loop(0, N, Bstarts, 0, 0, #{}, #{}),
                            Nb = al_nth(0, BlkRes),
                            Bmap = al_nth(1, BlkRes),
                            I2b = al_nth(2, BlkRes),
                            L2b = xav_map_lbls_to_blks(maps:keys(L2i), L2i, I2b, #{}),
                            In0 = al_put(#{}, 0, xav_amir_entry_st()),
                            case al_truthy(HasJtblMeta) of
                                true ->
                                    {values, Jok, Jerr, JtblMap, Claimed} = xav_amir_build_jtbl_map(al_nth(5, Fent), L2b, FnName, #{}, #{}),
                                    case (Jok =:= nil orelse Jok =:= []) of
                                        true -> {values, nil, Jerr, N};
                                        false ->
                                            Cerr = xav_amir_check_unclaimed_jtbl_lbls(Llist, Claimed, FnName),
                                            JspanMap = xav_amir_build_jspan_map(al_nth(5, Fent), #{}),
                                            case (not (Cerr =:= nil orelse Cerr =:= [])) of
                                                true -> {values, nil, Cerr, N};
                                                false ->
                                                    {values, Ok, Msg} = xav_amir_wl_loop(
                                                        [0],
                                                        Nb,
                                                        Bmap,
                                                        Imap,
                                                        Llist,
                                                        L2b,
                                                        In0,
                                                        FnName,
                                                        MetaNgc,
                                                        RtTbls,
                                                        CodeLbls,
                                                        true,
                                                        JtblMap,
                                                        JspanMap,
                                                        #{},
                                                        40000,
                                                        xav_amir_copy_eq(N, Nb, Bmap, Imap, Llist, L2b, FnName, true, JtblMap)
                                                    ),
                                                    case al_truthy(Ok) of
                                                        true -> {values, true, "OK", N};
                                                        false -> {values, nil, Msg, N}
                                                    end
                                            end
                                    end;
                                false ->
                                    {values, Ok_1, Msg_1} = xav_amir_wl_loop(
                                        [0],
                                        Nb,
                                        Bmap,
                                        Imap,
                                        Llist,
                                        L2b,
                                        In0,
                                        FnName,
                                        MetaNgc,
                                        RtTbls,
                                        CodeLbls,
                                        nil,
                                        #{},
                                        #{},
                                        #{},
                                        40000,
                                        xav_amir_copy_eq(N, Nb, Bmap, Imap, Llist, L2b, FnName, nil, #{})
                                    ),
                                    case al_truthy(Ok_1) of
                                        true -> {values, true, "OK", N};
                                        false -> {values, nil, Msg_1, N}
                                    end
                            end
                    end
                end
            end
    end.

%% Record the jump-table metadata names of `jtbls` (function `fname`) in `owners`: (values owners err), err the first
%% table name already defined by any function.
% -spec xav_amir_dup_jtbl_names(any(), string(), xai_str_str_map()) -> any().
xav_amir_dup_jtbl_names(Jtbls, Fname, Owners) ->
    case (not (is_list(Jtbls) andalso Jtbls =/= [])) of
        true -> {values, Owners, nil};
        false -> case (not (al_pairp(al_car(Jtbls)) andalso is_list(al_car(al_car(Jtbls))))) of
            true -> xav_amir_dup_jtbl_names(al_cdr(Jtbls), Fname, Owners);
            false -> K = al_car(al_car(Jtbls)),
            case maps:is_key(K, Owners) of
                true -> {values, Owners, (Fname ++ ": jump table " ++ K ++ " already defined by " ++ maps:get(K, Owners, nil))};
                false -> xav_amir_dup_jtbl_names(al_cdr(Jtbls), Fname, al_put(Owners, K, ("table of " ++ Fname)))
            end
        end
    end.

%% Record every label `(0 lbl)` of instruction stream `insts` (function `fname`) in `owners`: (values owners err), err
%% the first label whose key some function already defines (in its stream or as a metadata jump table).
% -spec xav_amir_dup_lbl_insts(any(), string(), xai_str_str_map()) -> any().
xav_amir_dup_lbl_insts(Insts, Fname, Owners) ->
    case (not (is_list(Insts) andalso Insts =/= [])) of
        true -> {values, Owners, nil};
        false ->
            Ins = al_car(Insts),
            case ((is_list(Ins) andalso Ins =/= []) andalso
                (al_car(Ins) =:= 0) andalso
                al_pairp(al_cdr(Ins)) andalso
                (is_list(al_nth(1, Ins)) orelse is_number(al_nth(1, Ins)))) of
                true ->
                    K = xav_lbl_key(al_nth(1, Ins)),
                    case maps:is_key(K, Owners) of
                        true -> {values, Owners, (Fname ++ ": duplicate label definition " ++ al_str(al_nth(1, Ins)) ++ " (already defined by " ++ maps:get(K, Owners, nil) ++ ")")};
                        false -> xav_amir_dup_lbl_insts(al_cdr(Insts), Fname, al_put(Owners, K, Fname))
                    end;
                false -> xav_amir_dup_lbl_insts(al_cdr(Insts), Fname, Owners)
            end
    end.

%% Fold xav-amir-dup-jtbl-names over every function entry `(fn-lbl meta-ngc bytes noguard insts [jtbls])`.
% -spec xav_amir_dup_jtbl_fns(list(), xai_str_str_map()) -> any().
xav_amir_dup_jtbl_fns(Fents, Owners) ->
    case (not (is_list(Fents) andalso Fents =/= [])) of
        true -> {values, Owners, nil};
        false ->
            Fe = al_car(Fents),
            case ((is_list(Fe) andalso Fe =/= []) andalso (xav_list_len(Fe) =:= 6)) of
                true ->
                    {values, O1, Err} = xav_amir_dup_jtbl_names(al_nth(5, Fe), al_str(al_nth(0, Fe)), Owners),
                    case (Err =:= nil orelse Err =:= []) of
                        true -> xav_amir_dup_jtbl_fns(al_cdr(Fents), O1);
                        false -> {values, O1, Err}
                    end;
                false -> xav_amir_dup_jtbl_fns(al_cdr(Fents), Owners)
            end
    end.

%% Fold xav-amir-dup-lbl-insts over every function entry.
% -spec xav_amir_dup_lbl_fns(list(), xai_str_str_map()) -> any().
xav_amir_dup_lbl_fns(Fents, Owners) ->
    case (not (is_list(Fents) andalso Fents =/= [])) of
        true -> {values, Owners, nil};
        false ->
            Fe = al_car(Fents),
            case ((is_list(Fe) andalso Fe =/= []) andalso
                ((xav_list_len(Fe) =:= 5) orelse (xav_list_len(Fe) =:= 6))) of
                true ->
                    {values, O1, Err} = xav_amir_dup_lbl_insts(al_nth(4, Fe), al_str(al_nth(0, Fe)), Owners),
                    case (Err =:= nil orelse Err =:= []) of
                        true -> xav_amir_dup_lbl_fns(al_cdr(Fents), O1);
                        false -> {values, O1, Err}
                    end;
                false -> xav_amir_dup_lbl_fns(al_cdr(Fents), Owners)
            end
    end.

%% Every label of a dump must name exactly one place: the direct ELF assembler keeps one label table for the whole
%% program and lets a later definition silently overwrite an earlier one (xa-lbl-put), so a label defined twice (in one
%% function, in two, as another function's entry, or as a code label named like a metadata jump table) would send
%% direct calls, jumps and table words to code this verifier only checked elsewhere or never. nil, or the diagnostic
%% for the first such label.
% -spec xav_amir_dup_lbl_err(list()) -> string() | nil.
xav_amir_dup_lbl_err(Fents) ->
    {values, O1, Err1} = xav_amir_dup_jtbl_fns(Fents, #{}),
    case (not (Err1 =:= nil orelse Err1 =:= [])) of
        true -> Err1;
        false ->
            {values, _O2, Err2} = xav_amir_dup_lbl_fns(Fents, O1),
            Err2
    end.

%% Build the set of all defined function entry labels in a MIR dump so direct call/tailcall targets can be validated.
% -spec xav_amir_collect_entries(list(), xai_str_set()) -> xai_str_set().
xav_amir_collect_entries(Fents, M) ->
    case (Fents =:= nil orelse Fents =:= []) of
        true -> M;
        false ->
            Fe = al_car(Fents),
            Nm = case (is_list(Fe) andalso Fe =/= []) of
                true -> al_str(al_nth(0, Fe));
                false -> nil
            end,
            xav_amir_collect_entries(
                al_cdr(Fents),
                case (Nm =:= nil orelse Nm =:= []) of
                    true -> M;
                    false -> al_put(M, xav_lbl_key(Nm), true)
                end
            )
    end.

%% Verify every lowered x86-64 MIR function in a module dump, accumulating total function and instruction counts.
% -spec xav_amir_verify_fns_loop(list(), xai_str_set(), list(), xai_str_set(), integer(), integer()) -> any().
xav_amir_verify_fns_loop(Fents, FnEntries, RtTbls, CodeLbls, Nf, Ni) ->
    case (Fents =:= nil orelse Fents =:= []) of
        true -> {values, true, "OK", Nf, Ni};
        false ->
            {values, Ok, Msg, Cnt} = xav_amir_verify_fn(al_car(Fents), FnEntries, RtTbls, CodeLbls),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> {values, nil, Msg, Nf, Ni};
                false ->
                    xav_amir_verify_fns_loop(
                        al_cdr(Fents),
                        FnEntries,
                        RtTbls,
                        CodeLbls,
                        al_wrap((Nf + 1)),
                        al_wrap((Ni + Cnt))
                    )
            end
    end.

%% Analysis 0 (shape): every IR instruction must be a proper list headed by a fixnum opcode in 0..MAX-OP (179 for
%% AIR MIR). Checked before the label/CFG pre-passes read any operand, so a malformed dump (empty instruction,
%% non-numeric or BigInt opcode, vector, dotted stream) is rejected with a diagnostic instead of crashing.
% -spec xav_ir_shape_err(any(), integer(), string(), integer()) -> any().
xav_ir_shape_err(Insts, Idx, What, MaxOp) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> nil;
        false -> case (not (is_list(Insts) andalso Insts =/= [])) of
            true -> (What ++ ": instruction stream is not a proper list");
            false -> case al_truthy(begin
                Ins = al_car(Insts),
                (not ((is_list(Ins) andalso Ins =/= []) andalso
                (xav_list_len(Ins) > 0) andalso
                is_number(al_car(Ins)) andalso
                (al_car(Ins) >= 0) andalso
                (al_car(Ins) =< MaxOp)))
            end) of
                true -> (What ++ "@" ++ al_str(Idx) ++ ": malformed IR instruction (expected a proper list headed by an opcode 0.." ++ al_str(MaxOp) ++ "): " ++ al_str(al_car(Insts)));
                false -> xav_ir_shape_err(al_cdr(Insts), al_wrap((Idx + 1)), What, MaxOp)
            end
        end
    end.

%% True when `xs` is a proper list of label strings.
% -spec xav_amir_jtbl_strs_ok_p(any()) -> boolean().
xav_amir_jtbl_strs_ok_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (not (is_list(Xs) andalso Xs =/= [])) of
            true -> nil;
            false -> case (not is_list(al_car(Xs))) of
                true -> nil;
                false -> xav_amir_jtbl_strs_ok_p(al_cdr(Xs))
            end
        end
    end.

%% Structural check of the optional 6th element `(jtbls)` on an AIR MIR function entry: nil or a proper list of
%% `(jtbl-lbl tgt1 ...)` entries where `jtbl-lbl` starts with `xjtbl_` and every target is a string.
% -spec xav_amir_jtbls_shape_err(any(), string()) -> any().
xav_amir_jtbls_shape_err(Jtbls, FnName) ->
    case (Jtbls =:= nil orelse Jtbls =:= []) of
        true -> nil;
        false -> case (not (is_list(Jtbls) andalso Jtbls =/= [])) of
            true -> (FnName ++ ": malformed AIR MIR jump-table metadata (expected proper list)");
            false -> Jt = al_car(Jtbls),
            case ((is_list(Jt) andalso Jt =/= []) andalso
                (xav_list_len(Jt) >= 2) andalso
                is_list(al_car(Jt)) andalso
                al_truthy(xav_str_starts_with_p(al_car(Jt), "xjtbl_")) andalso
                al_truthy(xav_amir_jtbl_strs_ok_p(al_cdr(Jt)))) of
                true -> xav_amir_jtbls_shape_err(al_cdr(Jtbls), FnName);
                false -> (FnName ++ ": malformed AIR MIR jump-table entry: " ++ al_str(Jt))
            end
        end
    end.

%% AIR MIR analogue of xav-ir-shape-err over every 5- or 6-element function entry `(fn-lbl meta-ngc bytes noguard insts [jtbls])`:
%% nil, or a diagnostic for a meta-ngc outside 0..2147483647, malformed jump-table metadata, or the first malformed
%% instruction (opcodes in 0..183), so a BigInt/string field can never reach the fixnum-only pre-passes or step pass.
xav_amir_shape_err(Fents) ->
    case (not (is_list(Fents) andalso Fents =/= [])) of
        true -> nil;
        false ->
            Fe = al_car(Fents),
            Flen = case (is_list(Fe) andalso Fe =/= []) of
                true -> xav_list_len(Fe);
                false -> -1
            end,
            OkEnt = ((Flen =:= 5) orelse (Flen =:= 6)),
            Ngc = case al_truthy(OkEnt) of
                true -> al_nth(1, Fe);
                false -> 0
            end,
            E = case (not al_truthy(OkEnt)) of
                true -> nil;
                false -> case (not (is_number(Ngc) andalso (Ngc >= 0) andalso (Ngc =< 2147483647))) of
                    true -> (al_str(al_nth(0, Fe)) ++ ": malformed AIR MIR function entry (meta-ngc must be an integer 0..2147483647): " ++ al_str(Ngc));
                    false -> Ie = xav_ir_shape_err(al_nth(4, Fe), 0, al_str(al_nth(0, Fe)), 183),
                    case (not (Ie =:= nil orelse Ie =:= [])) of
                        true -> Ie;
                        false -> case (Flen =:= 6) of
                            true -> xav_amir_jtbls_shape_err(al_nth(5, Fe), al_str(al_nth(0, Fe)));
                            false -> nil
                        end
                    end
                end
            end,
            case (E =:= nil orelse E =:= []) of
                true -> xav_amir_shape_err(al_cdr(Fents));
                false -> E
            end
    end.

%% Structural pre-check of an (xa-air-mir-dump mode air-h air-l mir-fns) form before any pass reads it: nil, or the
%% diagnostic for a wrong element count or a malformed MIR function entry / instruction stream (xav-amir-shape-err).
xav_amir_dump_shape_err(Form) ->
    case (not (xav_list_len(Form) =:= 5)) of
        true -> "malformed xa-air-mir-dump (expected 5 elements)";
        false -> case (al_null(al_nth(2, Form)) andalso al_null(al_nth(3, Form)) andalso al_null(al_nth(4, Form))) of
            true -> "empty xa-air-mir-dump (no AIR or MIR input)";
            false -> E = xav_amir_shape_err(al_nth(4, Form)),
            case (E =:= nil orelse E =:= []) of
                true -> nil;
                false -> ("[" ++ al_str(al_nth(1, Form)) ++ " MIR] " ++ E)
            end
        end
    end.

%% Verify either an (air-module ...) OR a full (xa-air-mir-dump ...) using pre-built runtime tables.
% -spec xav_verify_air_form_rt(any(), list()) -> any().
xav_verify_air_form_rt(Form, RtTbls) ->
    case (not (is_list(Form) andalso Form =/= [])) of
        true -> {values, nil, "AIR dump root must be a list", 0, 0, 0};
        false -> case (xav_air_id(al_car(Form)) =:= "air-module") of
            true -> {values, Ok, Msg, Nf} = xav_air_verify_mod(Form),
            {values, Ok, Msg, Nf, 0, 0};
            false -> case (xav_air_id(al_car(Form)) =:= "xa-air-mir-dump") of
                true -> Serr = xav_amir_dump_shape_err(Form),
                case (not (Serr =:= nil orelse Serr =:= [])) of
                    true -> {values, nil, Serr, 0, 0, 0};
                    false ->
                        Mode = al_nth(1, Form),
                        Hmod = al_nth(2, Form),
                        Lmod = al_nth(3, Form),
                        MirFns = al_nth(4, Form),
                        {values, OkH, MsgH, NfH} = case (Hmod =:= nil orelse Hmod =:= []) of
                            true -> {values, true, "OK", 0};
                            false -> xav_air_verify_mod_opts(Hmod, (MirFns =:= nil orelse MirFns =:= []))
                        end,
                        case (OkH =:= nil orelse OkH =:= []) of
                            true -> {values, nil, ("[" ++ al_str(Mode) ++ " AIR-H] " ++ MsgH), 0, 0, 0};
                            false ->
                                {values, OkL, MsgL, NfL} = case (Lmod =:= nil orelse Lmod =:= []) of
                                    true -> {values, true, "OK", 0};
                                    false -> xav_air_verify_mod_opts(Lmod, (MirFns =:= nil orelse MirFns =:= []))
                                end,
                                case (OkL =:= nil orelse OkL =:= []) of
                                    true -> {values, nil, ("[" ++ al_str(Mode) ++ " AIR-L] " ++ MsgL), NfH, 0, 0};
                                    false -> case ((not (MirFns =:= nil orelse MirFns =:= [])) andalso (xav_list_len(MirFns) < 0)) of
                                        true -> {values, nil, ("[" ++ al_str(Mode) ++ " MIR] malformed mir-fns list (dotted tail)"), al_wrap((NfH + NfL)), 0, 0};
                                        false -> FnEntries = xav_amir_collect_entries(MirFns, #{}),
                                        CodeLbls = xav_amir_collect_code_lbls(MirFns, #{}),
                                        DupErr = xav_amir_dup_lbl_err(MirFns),
                                        MirNhr = case ((MirFns =:= nil orelse MirFns =:= []) orelse (not (DupErr =:= nil orelse DupErr =:= []))) of
                                            true -> #{};
                                            false -> xav_amir_compute_nhr_set(MirFns, al_nth(0, RtTbls))
                                        end,
                                        RtTblsNhr = [
                                            al_nth(0, RtTbls),
                                            al_nth(1, RtTbls),
                                            al_nth(2, RtTbls),
                                            al_nth(3, RtTbls),
                                            al_nth(4, RtTbls),
                                            MirNhr,
                                            xav_rt_strict_unpriv_p(RtTbls)
                                        ],
                                        {values, OkM, MsgM, MFns, MInsts} = case (MirFns =:= nil orelse MirFns =:= []) of
                                            true -> {values, true, "OK", 0, 0};
                                            false -> case (not (DupErr =:= nil orelse DupErr =:= [])) of
                                                true -> {values, nil, DupErr, 0, 0};
                                                false -> xav_amir_verify_fns_loop(MirFns, FnEntries, RtTblsNhr, CodeLbls, 0, 0)
                                            end
                                        end,
                                        case (OkM =:= nil orelse OkM =:= []) of
                                            true -> {values, nil, ("[" ++ al_str(Mode) ++ " MIR] " ++ MsgM), al_wrap((NfH + NfL)), MFns, MInsts};
                                            false -> {values, true, "OK", al_wrap((NfH + NfL)), MFns, MInsts}
                                        end
                                    end
                                end
                        end
                end;
                false -> {values, nil, ("unknown AIR dump head: " ++ al_str(al_car(Form))), 0, 0, 0}
            end
        end
    end.

%% Verify the parsed forms of one dump file: exactly one dump form, since a trailing form would never be verified.
% -spec xav_verify_air_forms_rt(list(), list(), string()) -> {boolean(), string(), integer(), integer(), integer()}.
xav_verify_air_forms_rt(Forms, RtTbls, What) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> {values, nil, ("empty AIR file: " ++ What), 0, 0, 0};
        false -> case (not al_null(al_cdr(Forms))) of
            true -> {values, nil, ("unexpected top-level forms after the AIR dump in " ++ What), 0, 0, 0};
            false -> xav_verify_air_form_rt(al_car(Forms), RtTbls)
        end
    end.

%% Read, parse (builtin native reader under xa-try), and verify an `.airdump` S-expression file using pre-built
%% runtime tables (trailing forms are rejected rather than silently left unverified).
% !caps: (!fs-ro !try)
% -spec xav_verify_air_file_rt(string(), list()) -> {boolean(), string(), integer(), integer(), integer()}.
xav_verify_air_file_rt(AirPath, RtTbls) ->
    case (not al_truthy(xav_file_exists_p(AirPath))) of
        true -> {values, nil, ("AIR file not found: " ++ AirPath), 0, 0, 0};
        false ->
            Rf = al_try(fun() -> read_file(AirPath) end),
            case (not ((is_tuple(Rf) andalso element(1, Rf) =:= al_vec) andalso (al_at(Rf, 0) =:= ok))) of
                true -> {values, nil, ("AIR parse error in " ++ AirPath ++ ": " ++ al_str(al_at(Rf, 1))), 0, 0, 0};
                false ->
                    Pr = al_try(fun() -> parse_lisp(al_at(Rf, 1)) end),
                    case (not ((is_tuple(Pr) andalso element(1, Pr) =:= al_vec) andalso (al_at(Pr, 0) =:= ok))) of
                        true -> {values, nil, ("AIR parse error in " ++ AirPath ++ ": " ++ al_str(al_at(Pr, 1))), 0, 0, 0};
                        false -> xav_verify_air_forms_rt(al_at(Pr, 1), RtTbls, AirPath)
                    end
            end
    end.

%% Read, parse, and verify an `.airdump` S-expression file containing AIR-H, AIR-L, and lowered x86-64 MIR.
% !caps: (!fs-ro !try)
% -spec xav_verify_air_file(string()) -> {boolean(), string(), integer(), integer(), integer()}.
xav_verify_air_file(AirPath) ->
    xav_verify_air_file_rt(AirPath, xav_make_rt_tables()).

%% Dump `-O2` AIR-H/AIR-L/MIR (running GC slot counts, xa-be-x64-gcd) for one source and verify it with pre-built
%% runtime tables, like xav-verify-lisp-air-rt.
% !caps: (!fs-ro !exec !try)
% -spec xav_verify_lisp_air_o2_rt(string(), string(), string(), string(), list()) -> any().
xav_verify_lisp_air_o2_rt(Comp, LispPath, Td, Tag, RtTbls) ->
    Ap = xav_path_join(Td, (Tag ++ ".airdump")),
    {values, OkD, MsgD} = xav_run_cmd(
        [Comp, "--call", "xa-dump-air-mir-o2-to", "--aln-file-arg", LispPath, "--arg", Ap],
        ("dump-air-o2 " ++ Tag)
    ),
    case (OkD =:= nil orelse OkD =:= []) of
        true -> {values, nil, MsgD, 0, 0, 0};
        false -> xav_verify_air_file_rt(Ap, RtTbls)
    end.

%% Dump and verify a `.aln` source file under AIR or M4b using pre-built runtime tables.
% !caps: (!fs-ro !exec !try)
% -spec xav_verify_lisp_air_rt(string(), string(), string(), string(), boolean(), list()) -> any().
xav_verify_lisp_air_rt(Comp, LispPath, Td, Tag, M4bP, RtTbls) ->
    Ap = xav_path_join(Td, (Tag ++ ".airdump")),
    FnName = case al_truthy(M4bP) of
        true -> "xa-dump-air-m4b-mir-to";
        false -> "xa-dump-air-mir-to"
    end,
    {values, OkD, MsgD} = xav_run_cmd([Comp, "--call", FnName, "--aln-file-arg", LispPath, "--arg", Ap], ("dump-air " ++ Tag)),
    case (OkD =:= nil orelse OkD =:= []) of
        true -> {values, nil, MsgD, 0, 0, 0};
        false -> xav_verify_air_file_rt(Ap, RtTbls)
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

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

al_map_get_or(M, K, D) when is_map(M) ->
    case maps:find(K, M) of
        {ok, V} -> V;
        error -> D
    end;
al_map_get_or(_, _, _) -> erlang:error(badarg).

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

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

