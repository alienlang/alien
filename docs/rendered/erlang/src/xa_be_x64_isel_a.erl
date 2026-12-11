% [Alien pure view (erlang) | 129 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_be_x64_push_nil_slots/2, xa_be_x64_push_roots/2, xa_be_x64_save_raw_roots/2, xa_be_x64_restore_roots_counted/3, xa_be_x64_restore_roots_raw/2, xa_be_x64_emit_prof_entry/2, xa_be_x64_emit_prof_exit/2, xa_be_x64_collect_entry_names/2, xa_be_x64_fn_entry_aliases/2, xa_be_x64_emit_entry_aliases/2, xa_be_x64_emit_sb_fuel/1, xa_be_x64_emit_sb_fuel_loop/2, xa_be_x64_emit_stack_guard/2, xa_be_x64_emit_prologue_opts/5, xa_be_x64_emit_prologue/3, xa_be_x64_emit_epilogue/2, xa_be_x64_live_vids_map/2, xa_be_x64_live_vids_cap/0, xa_be_x64_live_vids/2, xa_be_x64_live_vid_p/2, xa_be_x64_extra_arg_slot_ok_p/2, xa_be_x64_entry_param_split/10, xa_be_x64_load_extra_params/4, xa_be_x64_load_extra_params_loop/3, xa_be_x64_clo_self_pairs/4, xa_be_x64_emit_entry_params/8, xa_be_x64_mul_lea_sc/1, xa_be_x64_pow2_shift_loop/2, xa_be_x64_pow2_shift/1, xa_be_x64_w64_p/1, xa_be_x64_emit_alu_gpr/11, xa_be_x64_emit_alu_ovf_core/12, xa_be_x64_emit_alu_ovf/11, xa_be_x64_test0_cc/1, xa_be_x64_swap_cc/1, xa_be_x64_emit_cmp_flags_cc/9, xa_be_x64_emit_cmp_flags/8, xa_be_x64_emit_cmp_b1/9, xa_be_x64_emit_shift/12, xa_be_x64_wrap_reg_width/4, xa_be_x64_emit_divrem/11, xa_be_x64_emit_addr_add/8, xa_be_x64_load_from_mem/6, xa_be_x64_load_i16_safe/6, xa_be_x64_load_i16_atomic/9, xa_be_x64_emit_load_ex/10, xa_be_x64_emit_load/9, xa_be_x64_emit_sc_fence/2, xa_be_x64_emit_fence/4, xa_be_x64_store_to_mem/10, xa_be_x64_emit_store/7, xa_be_x64_emit_idx_addr_clean/10, xa_be_x64_sib_disp_val/1, xa_be_x64_imm_scale/1, xa_be_x64_sib_regs_ok_p/2, xa_be_x64_lea_scale_p/1, xa_be_x64_emit_lea_scaled/4, xa_be_x64_emit_loadx_ex/9, xa_be_x64_emit_loadx/8, xa_be_x64_emit_storex/7, xa_be_x64_emit_store_wb/6, xa_be_x64_save_plan_map/2, xa_be_x64_csp_saves/2, xa_be_x64_pairs_max_raw/2, xa_be_x64_plan_max_raw/2, xa_be_x64_emit_csp_saves_cold/3, xa_be_x64_emit_csp_restores_cold/3, xa_be_x64_emit_in/3, xa_be_x64_emit_csp_saves_in/4, xa_be_x64_emit_csp_restores_in/4, xa_be_x64_lower_inst_op_c/19, xa_be_x64_emit_alloc_hdr/3, xa_be_x64_emit_alloc_const_fast/8, xa_be_x64_emit_alloc/11, xa_be_x64_emit_alloc_fill_post/10, xa_be_x64_emit_alloc_fill_wb/7, xa_be_x64_emit_fill_clo_env/4, xa_be_x64_stage_args_loop/8, xa_be_x64_stage_argv_loop/8, xa_be_x64_scrub_stage_slots/3, xa_be_x64_scrub_stage_slots_loop/4, xa_be_x64_emit_clo_new/8, xa_be_x64_split_call_args/10, xa_be_x64_store_extra_call_args/7, xa_be_x64_store_extra_call_args_loop/8, xa_be_x64_load_imm_call_args/6, xa_be_x64_emit_fixed_args_setup/8, xa_be_x64_mv_reg_for_idx/1, xa_be_x64_emit_recv_fill_nil_xlocs/3, xa_be_x64_mv_build_parcopy_123/4, xa_be_x64_mv_off_ok_p/1, xa_be_x64_fp_ret_count_ok_p/1, xa_be_x64_emit_recv_mv_extra_4plus/5, xa_be_x64_drop_first_n/2, xa_be_x64_emit_mv_gpr_recv_core/6, xa_be_x64_vname_live_p/3, xa_be_x64_split_recv_dsts/9, xa_be_x64_emit_recv_results/5, xa_be_x64_dsts_unused_p/2, xa_be_x64_mv_live_dsts/2, xa_be_x64_mv_post_clear/3, xa_be_x64_emit_recv_exact/5, xa_be_x64_emit_recv_exact_4plus/4, xa_be_x64_args_all_gpr_p/2, xa_be_x64_emit_call_clo/8, xa_be_x64_emit_wr_probe_br/10, xa_be_x64_emit_call_rt/8, xa_be_x64_count_c_args/4, xa_be_x64_emit_recv_c_ret/5, xa_be_x64_classify_c_args_loop/8, xa_be_x64_c_gpr_name/2, xa_be_x64_win64_gpr_id/1, xa_be_x64_c_fpr_name/1, xa_be_x64_store_c_stack_args/7, xa_be_x64_split_c_reg_args/6, xa_be_x64_win64_dup_var_floats/3, xa_be_x64_emit_c_reg_args/8, xa_be_x64_emit_call_ext_raw_td/9, xa_be_x64_emit_call_ext_raw/8, xa_be_x64_emit_call_ext_td/9, xa_be_x64_emit_call_ext/8, xa_be_x64_emit_fminmax/8]).

%% Emit prologue + entry parameter setup
%% Push `cnt` tagged-nil (7) qwords in a counted prologue to zero-initialize GC spill/staging slots.
xa_be_x64_push_nil_slots(Cnt, St) ->
    case (Cnt =< 0) of
        true -> St;
        false -> xa_be_x64_push_nil_slots(al_wrap((Cnt - 1)), xa_be_x64_emit([20, 7], St))
    end.

%% Push callee-saved root GPRs directly into the counted GC frame area so GC scans and updates them.
xa_be_x64_push_roots(Regs, St) ->
    case (Regs =:= nil orelse Regs =:= []) of
        true -> St;
        false -> xa_be_x64_push_roots(al_cdr(Regs), xa_be_x64_emit([18, xa_be_x64_gpr_id(al_car(Regs))], St))
    end.

%% Save callee-saved GPRs to their raw rbp-relative slots in uncounted (non-GC) frames.
xa_be_x64_save_raw_roots(Pairs, St) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> St;
        false ->
            P = al_car(Pairs),
            Rid = xa_be_x64_gpr_id(al_car(P)),
            Off = al_cdr(P),
            xa_be_x64_save_raw_roots(al_cdr(Pairs), xa_be_x64_emit([3, 5, Off, Rid], St))
    end.

%% Reload callee-saved root GPRs from the counted GC slots [rbp - 16 - 8*idx] during epilogue or catch entry.
xa_be_x64_restore_roots_counted(Regs, Idx, St) ->
    case (Regs =:= nil orelse Regs =:= []) of
        true -> St;
        false ->
            Rid = xa_be_x64_gpr_id(al_car(Regs)),
            Off = xa_be_x64_gc_slot_off(Idx),
            xa_be_x64_restore_roots_counted(
                al_cdr(Regs),
                al_wrap((Idx + 1)),
                xa_be_x64_emit([2, Rid, 5, Off], St)
            )
    end.

%% Reload callee-saved GPRs from their raw rbp-relative save slots in uncounted epilogues.
xa_be_x64_restore_roots_raw(Pairs, St) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> St;
        false ->
            P = al_car(Pairs),
            Rid = xa_be_x64_gpr_id(al_car(P)),
            Off = al_cdr(P),
            xa_be_x64_restore_roots_raw(al_cdr(Pairs), xa_be_x64_emit([2, Rid, 5, Off], St))
    end.

%% When (prof-fid N) is set, increment call counter xpc_N_c and record entry RDTSC into the frame.
xa_be_x64_emit_prof_entry(Fr, St) ->
    Fid = xa_be_x64_fr_prof_fid(Fr),
    case (Fid =:= nil orelse Fid =:= []) of
        true -> St;
        false ->
            Clbl = ("xpc_" ++ al_str(Fid) ++ "_c"),
            Poff = xa_be_x64_fr_prof_off(Fr),
            _Th1 = St,
            _Th2 = xa_be_x64_emit([16, 11, Clbl], _Th1),
            _Th3 = xa_be_x64_emit([11, 11, 1], _Th2),
            _Th4 = xa_be_x64_emit([17, Clbl, 11], _Th3),
            _Th5 = xa_be_x64_emit([18, 2], _Th4),
            _Th6 = xa_be_x64_emit([18, 0], _Th5),
            _Th7 = xa_be_x64_emit([68], _Th6),
            _Th8 = xa_be_x64_emit([34, 2, 32], _Th7),
            _Th9 = xa_be_x64_emit([25, 0, 2], _Th8),
            _Th10 = xa_be_x64_emit([3, 5, Poff, 0], _Th9),
            _Th11 = xa_be_x64_emit([19, 0], _Th10),
            xa_be_x64_emit([19, 2], _Th11)
    end.

%% When (prof-fid N) is set, add elapsed RDTSC cycles since entry into accumulator xpc_N_t.
xa_be_x64_emit_prof_exit(Fr, St) ->
    Fid = xa_be_x64_fr_prof_fid(Fr),
    case (Fid =:= nil orelse Fid =:= []) of
        true -> St;
        false ->
            Tlbl = ("xpc_" ++ al_str(Fid) ++ "_t"),
            Poff = xa_be_x64_fr_prof_off(Fr),
            _Th1 = St,
            _Th2 = xa_be_x64_emit([18, 2], _Th1),
            _Th3 = xa_be_x64_emit([18, 0], _Th2),
            _Th4 = xa_be_x64_emit([68], _Th3),
            _Th5 = xa_be_x64_emit([34, 2, 32], _Th4),
            _Th6 = xa_be_x64_emit([25, 0, 2], _Th5),
            _Th7 = xa_be_x64_emit([2, 11, 5, Poff], _Th6),
            _Th8 = xa_be_x64_emit([24, 0, 11], _Th7),
            _Th9 = xa_be_x64_emit([16, 11, Tlbl], _Th8),
            _Th10 = xa_be_x64_emit([23, 11, 0], _Th9),
            _Th11 = xa_be_x64_emit([17, Tlbl, 11], _Th10),
            _Th12 = xa_be_x64_emit([19, 0], _Th11),
            xa_be_x64_emit([19, 2], _Th12)
    end.

%% Flatten string/symbol/list entry alias specifications into a list of assembly label names.
xa_be_x64_collect_entry_names(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false ->
            X = al_car(Xs),
            case is_list(X) of
                true -> xa_be_x64_collect_entry_names(al_cdr(Xs), al_cons(X, Acc));
                false -> case is_atom(X) of
                    true -> xa_be_x64_collect_entry_names(al_cdr(Xs), al_cons(al_str(X), Acc));
                    false -> case (is_list(X) andalso X =/= []) of
                        true -> case al_truthy(xa_air_proper_list_p(X)) of
                            true -> xa_be_x64_collect_entry_names(xa_append_fast(X, al_cdr(Xs)), Acc);
                            false -> xa_be_x64_collect_entry_names(al_cdr(Xs), Acc)
                        end;
                        false -> xa_be_x64_collect_entry_names(al_cdr(Xs), Acc)
                    end
                end
            end
    end.

%% Extract additional public entry labels declared via (entry ...) function attributes.
xa_be_x64_fn_entry_aliases(Attrs, Acc) ->
    case (Attrs =:= nil orelse Attrs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            It = al_car(Attrs),
            case ((is_list(It) andalso It =/= []) andalso
                (al_str(al_car(It)) =:= "entry") andalso
                al_pairp(al_cdr(It))) of
                true -> xa_be_x64_fn_entry_aliases(al_cdr(Attrs), xa_be_x64_collect_entry_names(al_cdr(It), Acc));
                false -> xa_be_x64_fn_entry_aliases(al_cdr(Attrs), Acc)
            end
    end.

%% Emit label definitions for all extra function entry aliases at the function's start address.
xa_be_x64_emit_entry_aliases(Aliases, St) ->
    case (Aliases =:= nil orelse Aliases =:= []) of
        true -> St;
        false -> xa_be_x64_emit_entry_aliases(al_cdr(Aliases), xa_be_x64_emit([0, al_car(Aliases)], St))
    end.

%% Emit the sandbox fuel tick: decrement the gs:[328] budget through r11 and `jl rt_sandbox_fuel_err` once it goes
%% negative (direct jump: only valid where rsp == 8 mod 16, i.e. a function entry or a frameless body).
xa_be_x64_emit_sb_fuel(St) ->
    _Th1 = St,
    _Th2 = xa_be_x64_emit([70, 11, 328], _Th1),
    _Th3 = xa_be_x64_emit([12, 11, 1], _Th2),
    _Th4 = xa_be_x64_emit([71, 328, 11], _Th3),
    xa_be_x64_emit([5, "l", "rt_sandbox_fuel_err"], _Th4).

%% Loop-header sandbox fuel tick: frameless functions keep rsp == 8 (mod 16) so the direct `jl` matches the callee
%% ABI; framed bodies sit at rsp == 0 (mod 16), so branch to a cold stub that CALLs rt_sandbox_fuel_err instead.
xa_be_x64_emit_sb_fuel_loop(FramelessP, St) ->
    case al_truthy(FramelessP) of
        true -> xa_be_x64_emit_sb_fuel(St);
        false ->
            Lr = xa_be_x64_new_lbl(".Lsbf_", St),
            Lsbf = al_car(Lr),
            _Th1 = al_cdr(Lr),
            _Th2 = xa_be_x64_emit([70, 11, 328], _Th1),
            _Th3 = xa_be_x64_emit([12, 11, 1], _Th2),
            _Th4 = xa_be_x64_emit([71, 328, 11], _Th3),
            _Th5 = xa_be_x64_emit([5, "l", Lsbf], _Th4),
            _Th6 = xa_be_x64_emit_cold([0, Lsbf], _Th5),
            _Th7 = xa_be_x64_emit_cold([9, "rt_sandbox_fuel_err"], _Th6),
            xa_be_x64_emit_cold([75], _Th7)
    end.

%% Emit the `gs:[504]` entry stack guard; frames larger than 4 KiB add `frame-bytes` to the limit
%% with unsigned-wrap trapping so a large `sub rsp` cannot jump into or past a guard page.
xa_be_x64_emit_stack_guard(FrameBytes, St) ->
    case (FrameBytes =< 4096) of
        true -> _Th1 = St,
        _Th2 = xa_be_x64_emit([70, 11, 504], _Th1),
        _Th3 = xa_be_x64_emit([22, 4, 11], _Th2),
        xa_be_x64_emit([5, "be", "rt_sb_stack_err"], _Th3);
        false -> case al_truthy(xa_be_x64_i32_fits(FrameBytes)) of
            true -> Lr = xa_be_x64_new_lbl(".Lsg_", St),
            Lok = al_car(Lr),
            _Th1_1 = al_cdr(Lr),
            _Th2_1 = xa_be_x64_emit([70, 11, 504], _Th1_1),
            _Th3_1 = xa_be_x64_emit([28, 11, 11], _Th2_1),
            _Th4 = xa_be_x64_emit([5, "e", Lok], _Th3_1),
            _Th5 = xa_be_x64_emit([11, 11, FrameBytes], _Th4),
            _Th6 = xa_be_x64_emit([5, "b", "rt_sb_stack_err"], _Th5),
            _Th7 = xa_be_x64_emit([22, 4, 11], _Th6),
            _Th8 = xa_be_x64_emit([5, "be", "rt_sb_stack_err"], _Th7),
            xa_be_x64_emit([0, Lok], _Th8);
            false -> Lr_1 = xa_be_x64_new_lbl(".Lsg_", St),
            Lok_1 = al_car(Lr_1),
            _Th1_2 = al_cdr(Lr_1),
            _Th2_2 = xa_be_x64_emit([70, 11, 504], _Th1_2),
            _Th3_2 = xa_be_x64_emit([28, 11, 11], _Th2_2),
            _Th4_1 = xa_be_x64_emit([5, "e", Lok_1], _Th3_2),
            _Th5_1 = xa_be_x64_emit([7, "rt_sb_stack_err"], _Th4_1),
            xa_be_x64_emit([0, Lok_1], _Th5_1)
        end
    end.

%% Emit the function entry label(s), gs:[504] stack overflow guard (unless noguard), the sandbox frame-size cap and
%% fuel tick (sandbox JIT units), counted/uncounted/frameless frame setup, callee-root saves, and optional profiler hook.
%% A counted frame whose GC slot count the GC walkers could not scan fails the compile (`xa-frame-slots-check`).
xa_be_x64_emit_prologue_opts(FnLbl, Aliases, NoguardP, Fr, St) ->
    CountedP = xa_be_x64_fr_counted_p(Fr),
    FramelessP = xa_be_x64_fr_frameless_p(Fr),
    NTot = xa_be_x64_fr_n_tot(Fr),
    SavedRoots = xa_be_x64_fr_saved_roots(Fr),
    KRoots = xa_list_len(SavedRoots),
    RawSub = xa_be_x64_fr_raw_sub(Fr),
    TotBytes = xa_be_x64_fr_tot_bytes(Fr),
    SbP = case (not al_truthy(NoguardP)) of true -> xa_cmod_sandbox_p(al_nth(2, St)); false -> nil end,
    _SbFchk = case (al_truthy(SbP) andalso (TotBytes > 32768)) of
        true -> error("Sandbox frame size limit exceeded");
        false -> true
    end,
    _GcFchk = case al_truthy(CountedP) of
        true -> xa_frame_slots_check(NTot);
        false -> 0
    end,
    St0 = xa_be_x64_emit_entry_aliases(Aliases, xa_be_x64_emit([0, FnLbl], St)),
    St1a = case al_truthy(NoguardP) of
        true -> St0;
        false ->
            xa_be_x64_emit_stack_guard(
                case al_truthy(FramelessP) of
                    true -> 0;
                    false -> al_wrap((TotBytes + 16))
                end,
                St0
            )
    end,
    St1 = case al_truthy(SbP) of
        true -> xa_be_x64_emit_sb_fuel(St1a);
        false -> St1a
    end,
    case al_truthy(FramelessP) of
        true -> St1;
        false -> case al_truthy(CountedP) of
            true -> St2 = begin
                _Th1 = St1,
                _Th2 = xa_be_x64_emit([18, 5], _Th1),
                _Th3 = xa_be_x64_emit([1, 5, 4], _Th2),
                xa_be_x64_emit([20, NTot], _Th3)
            end,
            St3 = xa_be_x64_push_roots(SavedRoots, St2),
            St4 = xa_be_x64_push_nil_slots(al_wrap((NTot - KRoots)), St3),
            St5 = case (RawSub > 0) of
                true -> xa_be_x64_emit([12, 4, RawSub], St4);
                false -> St4
            end,
            xa_be_x64_emit_prof_entry(Fr, St5);
            false -> Sraw = xa_be_x64_fr_saved_raw_offs(Fr),
            St2_1 = begin
                _Th1_1 = St1,
                _Th2_1 = xa_be_x64_emit([18, 5], _Th1_1),
                _Th3_1 = xa_be_x64_emit([1, 5, 4], _Th2_1),
                xa_be_x64_emit([20, xa_be_x64_nhr_hdr_tag(Sraw)], _Th3_1)
            end,
            _Th1_2 = case (RawSub > 0) of
                true -> xa_be_x64_emit([12, 4, RawSub], St2_1);
                false -> St2_1
            end,
            _Th2_2 = xa_be_x64_save_raw_roots(Sraw, _Th1_2),
            xa_be_x64_emit_prof_entry(Fr, _Th2_2)
        end
    end.

%% Emit the standard guarded prologue with no extra entry aliases.
xa_be_x64_emit_prologue(FnLbl, Fr, St) ->
    xa_be_x64_emit_prologue_opts(FnLbl, nil, nil, Fr, St).

%% Restore callee-saved roots and tear down the rbp/rsp stack frame (no-op for frameless leaves).
xa_be_x64_emit_epilogue(Fr, St) ->
    case al_truthy(xa_be_x64_fr_frameless_p(Fr)) of
        true -> St;
        false -> case al_truthy(xa_be_x64_fr_counted_p(Fr)) of
            true -> _Th1 = St,
            _Th2 = xa_be_x64_restore_roots_counted(xa_be_x64_fr_saved_roots(Fr), 0, _Th1),
            _Th3 = xa_be_x64_emit([1, 4, 5], _Th2),
            xa_be_x64_emit([19, 5], _Th3);
            false -> _Th1_1 = St,
            _Th2_1 = xa_be_x64_restore_roots_raw(xa_be_x64_fr_saved_raw_offs(Fr), _Th1_1),
            _Th3_1 = xa_be_x64_emit([1, 4, 5], _Th2_1),
            xa_be_x64_emit([19, 5], _Th3_1)
        end
    end.

%% Build a fast lookup set of vreg ids whose RA live interval has a valid start position.
xa_be_x64_live_vids_map(Ivs, M) ->
    case (Ivs =:= nil orelse Ivs =:= []) of
        true -> M;
        false ->
            Iv = al_car(Ivs),
            S = xa_air_ra_iv_start(Iv),
            xa_be_x64_live_vids_map(
                al_cdr(Ivs),
                case (S >= 0) of
                    true -> al_put(M, xa_air_ra_iv_vid(Iv), true);
                    false -> M
                end
            )
    end.

%% Largest vreg id a dense live-set bit table covers: 4000 slots (32000 bytes) stay below the 32 KiB young-generation
%% object limit and bound the whole-vector copy each `i64-vec-set` makes in the Stage-0 VM.
% -spec xa_be_x64_live_vids_cap() -> integer().
xa_be_x64_live_vids_cap() ->
    4000.

%% Sets slot `vid` of an `nv`-slot dense live-set bit table for every interval with a valid start position, or nil
%% for an interval whose vreg id falls outside the table (RA leaves ids equal to their vreg index except on its
%% restart path), which sends the caller back to the hash set.
% local
% !unique: V: !i64-vec
% -spec xa_be_x64_live_vids_fill(any(), list(integer()), integer()) -> any().
xa_be_x64_live_vids_fill(Ivs, V, Nv) ->
    case (Ivs =:= nil orelse Ivs =:= []) of
        true -> V;
        false ->
            Iv = al_car(Ivs),
            S = xa_air_ra_iv_start(Iv),
            Vid = xa_air_ra_iv_vid(Iv),
            case (S < 0) of
                true -> xa_be_x64_live_vids_fill(al_cdr(Ivs), V, Nv);
                false -> case (is_number(Vid) andalso (Vid >= 0) andalso (Vid < Nv)) of
                    true -> xa_be_x64_live_vids_fill(al_cdr(Ivs), i64_vec_set(V, Vid, 1), Nv);
                    false -> nil
                end
            end
    end.

%% Live-vreg set of an RA interval list over `nv` vregs as a dense bit table, falling back to the hash set past the
%% dense cap or for an out-of-range id. Read it only through xa-be-x64-live-vid-p: a function's hundreds of live
%% vreg ids cost one vector slot each here instead of a hashed map insertion.
% -spec xa_be_x64_live_vids(any(), integer()) -> any().
xa_be_x64_live_vids(Ivs, Nv) ->
    case ((Nv =< 0) orelse (Nv > xa_be_x64_live_vids_cap())) of
        true -> xa_be_x64_live_vids_map(Ivs, #{});
        false ->
            V = xa_be_x64_live_vids_fill(Ivs, al_vec(lists:duplicate(Nv, 0)), Nv),
            case (V =:= nil orelse V =:= []) of
                true -> xa_be_x64_live_vids_map(Ivs, #{});
                false -> V
            end
    end.

%% True when vreg id `vid` has a live RA interval in either live-set representation (a nil id is never live).
xa_be_x64_live_vid_p(LiveM, Vid) ->
    case (is_tuple(LiveM) andalso element(1, LiveM) =:= al_vec) of
        true ->
            (is_number(Vid) andalso
                (Vid >= 0) andalso
                (Vid < al_len(LiveM)) andalso
                (al_at(LiveM, Vid) =:= 1));
        false -> maps:is_key(Vid, LiveM)
    end.

%% Bounds-check an overflow argument slot against the 1024-qword gs:[512..] thread-context buffer.
xa_be_x64_extra_arg_slot_ok_p(Eidx, Rk) ->
    Nq = case (Rk =:= simd) of
        true -> 2;
        false -> 1
    end,
    (al_wrap((Eidx + Nq)) =< 1024).

%% Split incoming parameters into SysV register parcopy pairs (6 GPR, 8 XMM), gs:[512..]
%% overflow loads (skipping dead parameters), and `has-extra-p` so stale gs:[200] is always cleared.
xa_be_x64_entry_param_split(Params, Gidx, Fidx, Eidx, LocMap, Vmap, LiveM, Target, RegPairs, Extras) ->
    case (Params =:= nil orelse Params =:= []) of
        true ->
            case (Eidx > 1024) of
                true -> error(("x64 entry extra-args overflow: max 1024 qwords, got " ++ al_str(Eidx)));
                false -> [lists:reverse(RegPairs), lists:reverse(Extras), (Eidx > 0)]
            end;
        false ->
            P = al_car(Params),
            Pname = xa_air_v_param_name(P),
            Pty = xa_air_v_param_type(P),
            Rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(Pty)),
            FpOrSimd = ((Rk =:= fp) orelse (Rk =:= simd)),
            SimdP = (Rk =:= simd),
            Vid0 = xa_air_ra_vmap_get(Vmap, Pname),
            Vid = case (Vid0 =:= nil orelse Vid0 =:= []) of
                true -> -1;
                false -> Vid0
            end,
            LiveP = case (Vid >= 0) of true -> xa_be_x64_live_vid_p(LiveM, Vid); false -> nil end,
            LocRaw = case (not al_truthy(LiveP)) of
                true -> nil;
                false -> maps:get(Vid, LocMap, nil)
            end,
            Loc = case ((not (LocRaw =:= nil orelse LocRaw =:= [])) andalso
                al_truthy(SimdP) andalso
                al_truthy(xa_air_ra_raw_slot_p(LocRaw))) of
                true -> ['simd-slot', al_nth(1, LocRaw)];
                false -> LocRaw
            end,
            Targs = xa_air_ra_tgt_args(Target),
            Tfp = xa_air_ra_tgt_fp(Target),
            case al_truthy(FpOrSimd) of
                true -> case al_truthy(xa_air_int_fp_arg_reg_p(nil, Fidx)) of
                    true -> xa_be_x64_entry_param_split(
                        al_cdr(Params),
                        Gidx,
                        al_wrap((Fidx + 1)),
                        Eidx,
                        LocMap,
                        Vmap,
                        LiveM,
                        Target,
                        case (Loc =:= nil orelse Loc =:= []) of
                            true -> RegPairs;
                            false -> al_cons(al_cons(Loc, al_nth(Fidx, Tfp)), RegPairs)
                        end,
                        Extras
                    );
                    false -> NextEidx = al_wrap((Eidx + case al_truthy(SimdP) of
    true -> 2;
    false -> 1
end)),
                    case (not al_truthy(xa_be_x64_extra_arg_slot_ok_p(Eidx, Rk))) of
                        true -> error(("x64 entry extra-args overflow at slot " ++ al_str(Eidx)));
                        false ->
                            xa_be_x64_entry_param_split(
                                al_cdr(Params),
                                Gidx,
                                al_wrap((Fidx + 1)),
                                NextEidx,
                                LocMap,
                                Vmap,
                                LiveM,
                                Target,
                                RegPairs,
                                case (Loc =:= nil orelse Loc =:= []) of
                                    true -> Extras;
                                    false -> al_cons([Eidx, Rk, Loc], Extras)
                                end
                            )
                    end
                end;
                false -> case (Gidx < 6) of
                    true -> xa_be_x64_entry_param_split(
                        al_cdr(Params),
                        al_wrap((Gidx + 1)),
                        Fidx,
                        Eidx,
                        LocMap,
                        Vmap,
                        LiveM,
                        Target,
                        case (Loc =:= nil orelse Loc =:= []) of
                            true -> RegPairs;
                            false -> al_cons(al_cons(Loc, al_nth(Gidx, Targs)), RegPairs)
                        end,
                        Extras
                    );
                    false -> case (not al_truthy(xa_be_x64_extra_arg_slot_ok_p(Eidx, gpr))) of
                        true -> error(("x64 entry extra-args overflow at slot " ++ al_str(Eidx)));
                        false ->
                            xa_be_x64_entry_param_split(
                                al_cdr(Params),
                                al_wrap((Gidx + 1)),
                                Fidx,
                                al_wrap((Eidx + 1)),
                                LocMap,
                                Vmap,
                                LiveM,
                                Target,
                                RegPairs,
                                case (Loc =:= nil orelse Loc =:= []) of
                                    true -> Extras;
                                    false -> al_cons([Eidx, Rk, Loc], Extras)
                                end
                            )
                    end
                end
            end
    end.

%% Load overflow parameters (>6 GPR / >8 XMM) from gs:[512..] and clear gs:[200] extra-argc whenever
%% any overflow slot exists, even if all overflow parameters are dead.
xa_be_x64_load_extra_params(HasExtraP, Extras, Fr, St) ->
    case (not al_truthy(HasExtraP)) of
        true -> St;
        false ->
            _Th1 = St,
            _Th2 = xa_be_x64_load_extra_params_loop(Extras, Fr, _Th1),
            xa_be_x64_emit([150, 200, 0], _Th2)
    end.

%% Emit per-slot loads from the thread-context extra-args buffer into allocated GPR/XMM/stack locations.
xa_be_x64_load_extra_params_loop(Extras, Fr, St) ->
    case (Extras =:= nil orelse Extras =:= []) of
        true -> St;
        false ->
            It = al_car(Extras),
            Eidx = al_nth(0, It),
            Rk = al_nth(1, It),
            _Chk = case al_truthy(xa_be_x64_extra_arg_slot_ok_p(Eidx, Rk)) of
                true -> nil;
                false -> error(("x64 callee extra-args overflow at slot " ++ al_str(Eidx)))
            end,
            Xloc = xa_be_x64_resolve_loc_typed(al_nth(2, It), (Rk =:= simd), Fr),
            Off = al_wrap((512 + al_wrap((8 * Eidx)))),
            St1 = case (Rk =:= simd) of
                true -> case (al_car(Xloc) =:= xmm) of
                    true ->
                        _Th1 = St,
                        _Th2 = xa_be_x64_emit([70, 11, 0], _Th1),
                        xa_be_x64_emit([97, al_cdr(Xloc), 11, Off], _Th2);
                    false ->
                        Tx = xa_be_x64_pick_xmm_temp(nil),
                        Tmp0 = xa_be_x64_fr_tmp0(Fr),
                        _Th1_1 = St,
                        _Th2_1 = xa_be_x64_emit([98, 5, Tmp0, Tx], _Th1_1),
                        _Th3 = xa_be_x64_emit([70, 11, 0], _Th2_1),
                        _Th4 = xa_be_x64_emit([97, Tx, 11, Off], _Th3),
                        _Th5 = xa_be_x64_store_xmm(Xloc, Tx, Fr, _Th4),
                        xa_be_x64_emit([97, Tx, 5, Tmp0], _Th5)
                end;
                false -> case (Rk =:= fp) of
                    true -> case (al_car(Xloc) =:= xmm) of
                        true ->
                            _Th1_2 = St,
                            _Th2_2 = xa_be_x64_emit([70, 11, Off], _Th1_2),
                            xa_be_x64_emit([79, al_cdr(Xloc), 11], _Th2_2);
                        false ->
                            _Th1_3 = St,
                            _Th2_3 = xa_be_x64_emit([70, 11, Off], _Th1_3),
                            xa_be_x64_store_gpr(Xloc, 11, _Th2_3)
                    end;
                    false -> case (al_car(Xloc) =:= gpr) of
                        true -> xa_be_x64_emit([70, al_cdr(Xloc), Off], St);
                        false -> _Th1_4 = St,
                        _Th2_4 = xa_be_x64_emit([70, 11, Off], _Th1_4),
                        xa_be_x64_store_gpr(Xloc, 11, _Th2_4)
                    end
                end
            end,
            xa_be_x64_load_extra_params_loop(al_cdr(Extras), Fr, St1)
    end.

%% Build entry parallel-copy pairs capturing closure-self from r10 for live l.clo.self vregs.
xa_be_x64_clo_self_pairs(Vids, LocMap, LiveM, Acc) ->
    case (Vids =:= nil orelse Vids =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Vid = al_car(Vids),
            LiveP = xa_be_x64_live_vid_p(LiveM, Vid),
            Loc = case al_truthy(LiveP) of
                true -> maps:get(Vid, LocMap, nil);
                false -> nil
            end,
            xa_be_x64_clo_self_pairs(
                al_cdr(Vids),
                LocMap,
                LiveM,
                case (Loc =:= nil orelse Loc =:= []) of
                    true -> Acc;
                    false -> al_cons(al_cons(Loc, "r10"), Acc)
                end
            )
    end.

%% Resolve and emit cycle-free entry parameter and r10 closure-self copies plus overflow arg loads.
xa_be_x64_emit_entry_params(AirFn, RaRes, LocMap, Vmap, Fr, Target, CloSelfVids, St) ->
    case al_truthy(xa_air_int_fn_v2_p(AirFn)) of
        true -> xa_be_x64_emit_entry_params_v2(AirFn, RaRes, LocMap, Vmap, Fr, Target, CloSelfVids, St);
        false ->
            Params = xa_air_fn_params(AirFn),
            LiveM = xa_be_x64_fr_live_m(Fr),
            Sp = xa_be_x64_entry_param_split(Params, 0, 0, 0, LocMap, Vmap, LiveM, Target, nil, nil),
            CloPairs = xa_be_x64_clo_self_pairs(CloSelfVids, LocMap, LiveM, nil),
            RegPairs = xa_append_fast(al_nth(0, Sp), CloPairs),
            Extras = al_nth(1, Sp),
            HasExtraP = al_nth(2, Sp),
            Movs = case (RegPairs =:= nil orelse RegPairs =:= []) of
                true -> nil;
                false -> xa_be_x64_resolve_parcopy_fr(RegPairs, Fr)
            end,
            case ((is_list(Movs) andalso Movs =/= []) andalso (al_car(Movs) =:= err)) of
                true -> error(("Entry parcopy error: " ++ al_nth(1, Movs)));
                false ->
                    St1 = xa_be_x64_emit_parcopy_movs(Movs, Fr, St),
                    xa_be_x64_load_extra_params(HasExtraP, Extras, Fr, St1)
            end
    end.

%% Map immediate multipliers 3, 5, and 9 to LEA SIB scale shifts (1, 2, 3) for single-cycle multiply.
xa_be_x64_mul_lea_sc(Imm) ->
    case (Imm =:= 3) of
        true -> 1;
        false -> case (Imm =:= 5) of
            true -> 2;
            false -> case (Imm =:= 9) of
                true -> 3;
                false -> 0
            end
        end
    end.

%% Count trailing zero bits of a positive integer to compute log2 for power-of-two shift lowering, or -1 if non-power-of-two.
xa_be_x64_pow2_shift_loop(N, Sh) ->
    case (N =:= 1) of
        true -> Sh;
        false -> case ((N band 1) =:= 1) of
            true -> -1;
            false -> xa_be_x64_pow2_shift_loop((N bsr 1), al_wrap((Sh + 1)))
        end
    end.

%% Return log2(imm) when `imm >= 2` is an exact power of two for shift strength reduction, or -1 otherwise.
xa_be_x64_pow2_shift(Imm) ->
    case ((Imm >= 2) andalso ((Imm band al_wrap((Imm - 1))) =:= 0)) of
        true -> xa_be_x64_pow2_shift_loop(Imm, 0);
        false -> -1
    end.

%% Return true if an AIR type string is a 64-bit GPR-wide value (`i64`, `val`, or `ptr`).
xa_be_x64_w64_p(Dty) ->
    ((Dty =:= "i64") orelse (Dty =:= "val") orelse (Dty =:= "ptr")).

%% Helper for 2-operand ALU on GPRs (handles any combination of reg/mem/imm)
xa_be_x64_emit_alu_gpr(RrOp, RiOp, DstXloc, OpA0, OpB0, Dty, LocMap, Vmap, Fr, DataMap, St) ->
    CommP = ((RrOp =:= 23) orelse
        (RrOp =:= 37) orelse
        (RrOp =:= 26) orelse
        (RrOp =:= 25) orelse
        (RrOp =:= 27)),
    SwapAb = case al_truthy(CommP) of
        true ->
            ((xa_air_v_op_tag(OpA0) =:= 'imm-i') andalso (not (xa_air_v_op_tag(OpB0) =:= 'imm-i')));
        false -> nil
    end,
    OpA = case al_truthy(SwapAb) of
        true -> OpB0;
        false -> OpA0
    end,
    OpB = case al_truthy(SwapAb) of
        true -> OpA0;
        false -> OpB0
    end,
    AVarP = (xa_air_v_op_tag(OpA) =:= var),
    BVarP = (xa_air_v_op_tag(OpB) =:= var),
    AXloc = case al_truthy(AVarP) of
        true -> xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpA), LocMap, Vmap, Fr);
        false -> nil
    end,
    BXloc = case al_truthy(BVarP) of
        true -> xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpB), LocMap, Vmap, Fr);
        false -> nil
    end,
    Dg = xa_be_x64_op_gpr_id(DstXloc),
    Ag = case al_truthy(AVarP) of
        true -> xa_be_x64_op_gpr_id(AXloc);
        false -> -1
    end,
    Bg = case al_truthy(BVarP) of
        true -> xa_be_x64_op_gpr_id(BXloc);
        false -> -1
    end,
    BImmOk = case (not (RiOp =:= nil orelse RiOp =:= [])) of
        true ->
            case (xa_air_v_op_tag(OpB) =:= 'imm-i') of
                true ->
                    xa_be_x64_i32_fits(xa_air_v_op_arg1(OpB));
                false -> nil
            end;
        false -> nil
    end,
    case ((RrOp =:= 26) andalso
        al_truthy(xa_be_x64_w64_p(Dty)) andalso
        (xa_air_v_op_tag(OpB) =:= 'imm-i') andalso
        (xa_air_v_op_arg1(OpB) =:= 4294967295)) of
        true -> RD = case (Dg >= 0) of
            true -> Dg;
            false -> 11
        end,
        case (Ag >= 0) of
            true ->
                _Th1 = St,
                _Th2 = xa_be_x64_emit([56, RD, Ag], _Th1),
                xa_be_x64_store_gpr(DstXloc, RD, _Th2);
            false ->
                _Th1_1 = St,
                _Th2_1 = xa_be_x64_load_op_gpr(OpA, RD, LocMap, Vmap, Fr, nil, DataMap, _Th1_1),
                _Th3 = xa_be_x64_emit([56, RD, RD], _Th2_1),
                xa_be_x64_store_gpr(DstXloc, RD, _Th3)
        end;
        false -> case ((RrOp =:= 24) andalso
            (xa_air_v_op_tag(OpA) =:= 'imm-i') andalso
            (xa_air_v_op_arg1(OpA) =:= 0) andalso
            al_truthy(BVarP)) of
            true -> RD_1 = case (Dg >= 0) of
                true -> Dg;
                false -> 11
            end,
            _Th1_2 = St,
            _Th2_2 = xa_be_x64_load_op_gpr(OpB, RD_1, LocMap, Vmap, Fr, nil, DataMap, _Th1_2),
            _Th3_1 = xa_be_x64_emit([61, RD_1], _Th2_2),
            _Th4 = xa_be_x64_wrap_reg_width(RD_1, Dty, true, _Th3_1),
            xa_be_x64_store_gpr(DstXloc, RD_1, _Th4);
            false -> case al_truthy(BImmOk) of
                true -> RD_2 = case (Dg >= 0) of
                    true -> Dg;
                    false -> 11
                end,
                Imm = xa_air_v_op_arg1(OpB),
                W64P = xa_be_x64_w64_p(Dty),
                MulSc = case ((RiOp =:= 77) andalso (Ag >= 0) andalso (not ((Ag band 7) =:= 4))) of
                    true -> xa_be_x64_mul_lea_sc(Imm);
                    false -> 0
                end,
                MulSh = case (RiOp =:= 77) of
                    true -> xa_be_x64_pow2_shift(Imm);
                    false -> -1
                end,
                St1 = case (al_truthy(W64P) andalso
                    (Imm =:= 0) andalso
                    ((RiOp =:= 11) orelse (RiOp =:= 12) orelse (RiOp =:= 32) orelse (RiOp =:= 33))) of
                    true -> xa_be_x64_load_op_gpr(OpA, RD_2, LocMap, Vmap, Fr, nil, DataMap, St);
                    false -> case (al_truthy(W64P) andalso
                        (((RiOp =:= 31) andalso (Imm =:= -1)) orelse ((RiOp =:= 77) andalso (Imm =:= 1)))) of
                        true -> xa_be_x64_load_op_gpr(OpA, RD_2, LocMap, Vmap, Fr, nil, DataMap, St);
                        false -> case ((Imm =:= 0) andalso ((RiOp =:= 77) orelse (RiOp =:= 31))) of
                            true -> xa_be_x64_emit([4, RD_2, 0], St);
                            false -> case ((RiOp =:= 77) andalso
                                (Imm =:= 2) andalso
                                (Ag >= 0) andalso
                                (not (RD_2 =:= Ag)) andalso
                                (not ((Ag band 7) =:= 4))) of
                                true -> xa_be_x64_emit([148, RD_2, Ag, Ag, 0, 0], St);
                                false -> case ((RiOp =:= 77) andalso (MulSh > 0) andalso (MulSh < 64)) of
                                    true -> _Th1_3 = St,
                                    _Th2_3 = xa_be_x64_load_op_gpr(OpA, RD_2, LocMap, Vmap, Fr, nil, DataMap, _Th1_3),
                                    xa_be_x64_emit([34, RD_2, MulSh], _Th2_3);
                                    false -> case (MulSc > 0) of
                                        true -> xa_be_x64_emit([148, RD_2, Ag, Ag, MulSc, 0], St);
                                        false -> case ((RiOp =:= 11) andalso (Ag >= 0) andalso (not (RD_2 =:= Ag))) of
                                            true -> xa_be_x64_emit([14, RD_2, Ag, Imm], St);
                                            false -> case ((RiOp =:= 12) andalso
                                                (Ag >= 0) andalso
                                                (not (RD_2 =:= Ag)) andalso
                                                al_truthy(xa_be_x64_i32_fits((0 - Imm)))) of
                                                true -> xa_be_x64_emit([14, RD_2, Ag, (0 - Imm)], St);
                                                false -> _Th1_4 = St,
                                                _Th2_4 = xa_be_x64_load_op_gpr(OpA, RD_2, LocMap, Vmap, Fr, nil, DataMap, _Th1_4),
                                                xa_be_x64_emit(
                                                    case (RiOp =:= 77) of
                                                        true -> [77, RD_2, RD_2, Imm];
                                                        false -> [RiOp, RD_2, Imm]
                                                    end,
                                                    _Th2_4
                                                )
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end,
                _Th1_5 = St1,
                _Th2_5 = xa_be_x64_wrap_reg_width(RD_2, Dty, true, _Th1_5),
                xa_be_x64_store_gpr(DstXloc, RD_2, _Th2_5);
                false -> case (Dg >= 0) of
                    true -> AddSwap = ((Bg band 7) =:= 4),
                    AddBase = case al_truthy(AddSwap) of
                        true -> Bg;
                        false -> Ag
                    end,
                    AddIdx = case al_truthy(AddSwap) of
                        true -> Ag;
                        false -> Bg
                    end,
                    CanLea3 = ((RrOp =:= 23) andalso
                        (Ag >= 0) andalso
                        (Bg >= 0) andalso
                        (not (Dg =:= Ag)) andalso
                        (not ((AddIdx band 7) =:= 4))),
                    case al_truthy(CanLea3) of
                        true -> _Th1_6 = St,
                        _Th2_6 = xa_be_x64_emit([148, Dg, AddBase, AddIdx, 0, 0], _Th1_6),
                        xa_be_x64_wrap_reg_width(Dg, Dty, true, _Th2_6);
                        false -> case (al_truthy(CommP) andalso (Bg =:= Dg) andalso (not (Ag =:= Dg))) of
                            true -> St1_1 = case (Ag >= 0) of
                                true -> St;
                                false -> xa_be_x64_load_op_gpr(OpA, 11, LocMap, Vmap, Fr, nil, DataMap, St)
                            end,
                            _Th1_7 = St1_1,
                            _Th2_7 = xa_be_x64_emit(
                                [
                                    RrOp,
                                    Dg,
                                    case (Ag >= 0) of
                                        true -> Ag;
                                        false -> 11
                                    end
                                ],
                                _Th1_7
                            ),
                            xa_be_x64_wrap_reg_width(Dg, Dty, true, _Th2_7);
                            false -> case (al_truthy(CommP) andalso (Ag >= 0) andalso (Bg < 0) andalso (not (Ag =:= Dg))) of
                                true -> _Th1_8 = St,
                                _Th2_8 = xa_be_x64_load_op_gpr(OpB, Dg, LocMap, Vmap, Fr, nil, DataMap, _Th1_8),
                                _Th3_2 = xa_be_x64_emit([RrOp, Dg, Ag], _Th2_8),
                                xa_be_x64_wrap_reg_width(Dg, Dty, true, _Th3_2);
                                false -> case ((Bg =:= Dg) andalso (not (AXloc =:= BXloc))) of
                                    true -> _Th1_9 = St,
                                    _Th2_9 = xa_be_x64_emit([1, 11, Bg], _Th1_9),
                                    _Th3_3 = xa_be_x64_load_op_gpr(OpA, Dg, LocMap, Vmap, Fr, nil, DataMap, _Th2_9),
                                    _Th4_1 = xa_be_x64_emit([RrOp, Dg, 11], _Th3_3),
                                    xa_be_x64_wrap_reg_width(Dg, Dty, true, _Th4_1);
                                    false -> St1_2 = xa_be_x64_load_op_gpr(OpA, Dg, LocMap, Vmap, Fr, nil, DataMap, St),
                                    case (Bg >= 0) of
                                        true ->
                                            _Th1_10 = St1_2,
                                            _Th2_10 = xa_be_x64_emit([RrOp, Dg, Bg], _Th1_10),
                                            xa_be_x64_wrap_reg_width(Dg, Dty, true, _Th2_10);
                                        false ->
                                            _Th1_11 = St1_2,
                                            _Th2_11 = xa_be_x64_load_op_gpr(OpB, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_11),
                                            _Th3_4 = xa_be_x64_emit([RrOp, Dg, 11], _Th2_11),
                                            xa_be_x64_wrap_reg_width(Dg, Dty, true, _Th3_4)
                                    end
                                end
                            end
                        end
                    end;
                    false -> case (Bg >= 0) of
                        true -> AddSwap_1 = ((Bg band 7) =:= 4),
                        AddBase_1 = case al_truthy(AddSwap_1) of
                            true -> Bg;
                            false -> Ag
                        end,
                        AddIdx_1 = case al_truthy(AddSwap_1) of
                            true -> Ag;
                            false -> Bg
                        end,
                        CanLea3_1 = ((RrOp =:= 23) andalso (Ag >= 0) andalso (not ((AddIdx_1 band 7) =:= 4))),
                        St1_3 = case al_truthy(CanLea3_1) of
                            true -> xa_be_x64_emit([148, 11, AddBase_1, AddIdx_1, 0, 0], St);
                            false ->
                                _Th1_12 = St,
                                _Th2_12 = xa_be_x64_load_op_gpr(OpA, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_12),
                                xa_be_x64_emit([RrOp, 11, Bg], _Th2_12)
                        end,
                        _Th1_13 = St1_3,
                        _Th2_13 = xa_be_x64_wrap_reg_width(11, Dty, true, _Th1_13),
                        xa_be_x64_store_gpr(DstXloc, 11, _Th2_13);
                        false -> T0 = xa_be_x64_pick_gpr_temp(
                            case (Ag >= 0) of
                                true -> [Ag];
                                false -> nil
                            end
                        ),
                        Tmp0 = xa_be_x64_fr_tmp0(Fr),
                        _Th1_14 = St,
                        _Th2_14 = xa_be_x64_emit([3, 5, Tmp0, T0], _Th1_14),
                        _Th3_5 = xa_be_x64_load_op_gpr(OpA, T0, LocMap, Vmap, Fr, nil, DataMap, _Th2_14),
                        _Th4_2 = xa_be_x64_load_op_gpr(OpB, 11, LocMap, Vmap, Fr, nil, DataMap, _Th3_5),
                        _Th5 = xa_be_x64_emit([RrOp, T0, 11], _Th4_2),
                        _Th6 = xa_be_x64_wrap_reg_width(T0, Dty, true, _Th5),
                        _Th7 = xa_be_x64_store_gpr(DstXloc, T0, _Th6),
                        xa_be_x64_emit([2, T0, 5, Tmp0], _Th7)
                    end
                end
            end
        end
    end.

%% Emit ovf/carry arithmetic: sets res_dst and RFLAGS; optionally materializes flag_dst
xa_be_x64_emit_alu_ovf_core(RrOp, Cc, DRes, DFlag, MatFlagP, OpA, OpB, LocMap, Vmap, Fr, DataMap, St) ->
    Dg = xa_be_x64_op_gpr_id(DRes),
    Fg = case al_truthy(MatFlagP) of
        true -> xa_be_x64_op_gpr_id(DFlag);
        false -> 0
    end,
    AVarP = (xa_air_v_op_tag(OpA) =:= var),
    BVarP = (xa_air_v_op_tag(OpB) =:= var),
    AXloc = case al_truthy(AVarP) of
        true -> xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpA), LocMap, Vmap, Fr);
        false -> nil
    end,
    BXloc = case al_truthy(BVarP) of
        true -> xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpB), LocMap, Vmap, Fr);
        false -> nil
    end,
    Ag = case al_truthy(AVarP) of
        true -> xa_be_x64_op_gpr_id(AXloc);
        false -> -1
    end,
    Bg = case al_truthy(BVarP) of
        true -> xa_be_x64_op_gpr_id(BXloc);
        false -> -1
    end,
    NeedT0 = case (Dg < 0) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case al_truthy(MatFlagP) of true -> (Fg < 0); false -> nil end
    end,
    Forb = begin
        F1 = case (Dg >= 0) of
            true -> [Dg];
            false -> nil
        end,
        F2 = case (al_truthy(MatFlagP) andalso (Fg >= 0)) of
            true -> al_cons(Fg, F1);
            false -> F1
        end,
        F3 = case (Ag >= 0) of
            true -> al_cons(Ag, F2);
            false -> F2
        end,
        case (Bg >= 0) of
            true -> al_cons(Bg, F3);
            false -> F3
        end
    end,
    T0 = case al_truthy(NeedT0) of
        true -> xa_be_x64_pick_gpr_temp(Forb);
        false -> -1
    end,
    Tmp0 = xa_be_x64_fr_tmp0(Fr),
    RRes = case (Dg >= 0) of
        true -> Dg;
        false -> T0
    end,
    RFlg = case (al_truthy(MatFlagP) andalso (Fg >= 0)) of
        true -> Fg;
        false -> T0
    end,
    St0 = case al_truthy(NeedT0) of
        true -> xa_be_x64_emit([3, 5, Tmp0, T0], St);
        false -> St
    end,
    BImm = case ((RrOp =:= 37) andalso
        (xa_air_v_op_tag(OpB) =:= 'imm-i') andalso
        al_truthy(xa_be_x64_i32_fits(xa_air_v_op_arg1(OpB)))) of
        true -> xa_air_v_op_arg1(OpB);
        false -> nil
    end,
    St1 = case (not (BImm =:= nil orelse BImm =:= [])) of
        true -> case (Ag >= 0) of
            true -> xa_be_x64_emit([77, RRes, Ag, BImm], St0);
            false ->
                _Th1 = St0,
                _Th2 = xa_be_x64_load_op_gpr(OpA, RRes, LocMap, Vmap, Fr, nil, DataMap, _Th1),
                xa_be_x64_emit([77, RRes, RRes, BImm], _Th2)
        end;
        false -> case ((Bg =:= RRes) andalso (not (AXloc =:= BXloc))) of
            true -> _Th1_1 = St0,
            _Th2_1 = xa_be_x64_emit([1, 11, Bg], _Th1_1),
            _Th3 = xa_be_x64_load_op_gpr(OpA, RRes, LocMap, Vmap, Fr, nil, DataMap, _Th2_1),
            xa_be_x64_emit([RrOp, RRes, 11], _Th3);
            false -> S1 = xa_be_x64_load_op_gpr(OpA, RRes, LocMap, Vmap, Fr, nil, DataMap, St0),
            case (Bg >= 0) of
                true -> xa_be_x64_emit([RrOp, RRes, Bg], S1);
                false ->
                    _Th1_2 = S1,
                    _Th2_2 = xa_be_x64_load_op_gpr(OpB, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_2),
                    xa_be_x64_emit([RrOp, RRes, 11], _Th2_2)
            end
        end
    end,
    St2 = case (Dg < 0) of
        true -> xa_be_x64_store_gpr(DRes, RRes, St1);
        false -> St1
    end,
    St4 = case (not al_truthy(MatFlagP)) of
        true -> St2;
        false ->
            St3 = begin
                _Th1_3 = St2,
                _Th2_3 = xa_be_x64_emit([140, Cc, RFlg], _Th1_3),
                xa_be_x64_emit([141, RFlg], _Th2_3)
            end,
            case (Fg < 0) of
                true -> xa_be_x64_store_gpr(DFlag, RFlg, St3);
                false -> St3
            end
    end,
    case al_truthy(NeedT0) of
        true -> xa_be_x64_emit([2, T0, 5, Tmp0], St4);
        false -> St4
    end.

%% Emit overflow- or carry-checked arithmetic that materializes both result and b1 flag.
xa_be_x64_emit_alu_ovf(RrOp, Cc, DRes, DFlag, OpA, OpB, LocMap, Vmap, Fr, DataMap, St) ->
    xa_be_x64_emit_alu_ovf_core(RrOp, Cc, DRes, DFlag, true, OpA, OpB, LocMap, Vmap, Fr, DataMap, St).

%% Map zero-comparison condition codes to flag predicates valid after `test r, r` (identical ZF/SF/OF=0/CF=0 to `cmp r, 0`).
xa_be_x64_test0_cc(Cc) ->
    case ((Cc =:= "e") orelse (Cc =:= "ne") orelse (Cc =:= "le") orelse (Cc =:= "g")) of
        true -> Cc;
        false -> case (Cc =:= "l") of
            true -> "s";
            false -> case (Cc =:= "ge") of
                true -> "ns";
                false -> case (Cc =:= "a") of
                    true -> "ne";
                    false -> case (Cc =:= "be") of
                        true -> "e";
                        false -> nil
                    end
                end
            end
        end
    end.

%% Reverse an x86-64 condition code for swapped comparison operands (`a < b` -> `b > a`), or nil if unknown.
xa_be_x64_swap_cc(Cc) ->
    case (Cc =:= "e") of
        true -> "e";
        false -> case (Cc =:= "ne") of
            true -> "ne";
            false -> case (Cc =:= "l") of
                true -> "g";
                false -> case (Cc =:= "g") of
                    true -> "l";
                    false -> case (Cc =:= "le") of
                        true -> "ge";
                        false -> case (Cc =:= "ge") of
                            true -> "le";
                            false -> case (Cc =:= "b") of
                                true -> "a";
                                false -> case (Cc =:= "a") of
                                    true -> "b";
                                    false -> case (Cc =:= "be") of
                                        true -> "ae";
                                        false -> case (Cc =:= "ae") of
                                            true -> "be";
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

%% Emit integer comparison into RFLAGS without clobbering any vreg; returns (cons eff-cc st1)
xa_be_x64_emit_cmp_flags_cc(Cc0, Forbid, OpA0, OpB0, LocMap, Vmap, Fr, DataMap, St) ->
    SwapCc = case ((not (Cc0 =:= nil orelse Cc0 =:= [])) andalso
        (xa_air_v_op_tag(OpA0) =:= 'imm-i') andalso
        al_truthy(xa_be_x64_i32_fits(xa_air_v_op_arg1(OpA0))) andalso
        (xa_air_v_op_tag(OpB0) =:= var)) of
        true -> xa_be_x64_swap_cc(Cc0);
        false -> nil
    end,
    Cc = case (SwapCc =:= nil orelse SwapCc =:= []) of
        true -> Cc0;
        false -> SwapCc
    end,
    OpA = case (SwapCc =:= nil orelse SwapCc =:= []) of
        true -> OpA0;
        false -> OpB0
    end,
    OpB = case (SwapCc =:= nil orelse SwapCc =:= []) of
        true -> OpB0;
        false -> OpA0
    end,
    AVarP = (xa_air_v_op_tag(OpA) =:= var),
    BVarP = (xa_air_v_op_tag(OpB) =:= var),
    AXloc = case al_truthy(AVarP) of
        true -> xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpA), LocMap, Vmap, Fr);
        false -> nil
    end,
    BXloc = case al_truthy(BVarP) of
        true -> xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpB), LocMap, Vmap, Fr);
        false -> nil
    end,
    Ag = case al_truthy(AVarP) of
        true -> xa_be_x64_op_gpr_id(AXloc);
        false -> -1
    end,
    Bg = case al_truthy(BVarP) of
        true -> xa_be_x64_op_gpr_id(BXloc);
        false -> -1
    end,
    BImmOk = case (xa_air_v_op_tag(OpB) =:= 'imm-i') of
        true ->
            xa_be_x64_i32_fits(xa_air_v_op_arg1(OpB));
        false -> nil
    end,
    T0cc = case (al_truthy(BImmOk) andalso (xa_air_v_op_arg1(OpB) =:= 0)) of
        true -> xa_be_x64_test0_cc(Cc);
        false -> nil
    end,
    case ((Ag >= 0) andalso (not (T0cc =:= nil orelse T0cc =:= []))) of
        true -> al_cons(T0cc, xa_be_x64_emit([28, Ag, Ag], St));
        false -> case ((Ag >= 0) andalso al_truthy(BImmOk)) of
            true -> al_cons(Cc, xa_be_x64_emit([10, Ag, xa_air_v_op_arg1(OpB)], St));
            false -> case ((Ag >= 0) andalso (Bg >= 0)) of
                true -> al_cons(Cc, xa_be_x64_emit([22, Ag, Bg], St));
                false -> case (Ag >= 0) of
                    true -> al_cons(Cc, begin
    _Th1 = St,
    _Th2 = xa_be_x64_load_op_gpr(OpB, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1),
    xa_be_x64_emit([22, Ag, 11], _Th2)
end);
                    false -> case (not (T0cc =:= nil orelse T0cc =:= [])) of
                        true -> al_cons(T0cc, begin
    _Th1_1 = St,
    _Th2_1 = xa_be_x64_load_op_gpr(OpA, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_1),
    xa_be_x64_emit([28, 11, 11], _Th2_1)
end);
                        false -> case al_truthy(BImmOk) of
                            true -> al_cons(Cc, begin
    _Th1_2 = St,
    _Th2_2 = xa_be_x64_load_op_gpr(OpA, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_2),
    xa_be_x64_emit([10, 11, xa_air_v_op_arg1(OpB)], _Th2_2)
end);
                            false -> case (Bg >= 0) of
                                true -> al_cons(Cc, begin
    _Th1_3 = St,
    _Th2_3 = xa_be_x64_load_op_gpr(OpA, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_3),
    xa_be_x64_emit([22, 11, Bg], _Th2_3)
end);
                                false -> T0 = xa_be_x64_pick_gpr_temp(Forbid),
                                Tmp0 = xa_be_x64_fr_tmp0(Fr),
                                al_cons(Cc, begin
    _Th1_4 = St,
    _Th2_4 = xa_be_x64_emit([3, 5, Tmp0, T0], _Th1_4),
    _Th3 = xa_be_x64_load_op_gpr(OpA, T0, LocMap, Vmap, Fr, nil, DataMap, _Th2_4),
    _Th4 = xa_be_x64_load_op_gpr(OpB, 11, LocMap, Vmap, Fr, nil, DataMap, _Th3),
    _Th5 = xa_be_x64_emit([22, T0, 11], _Th4),
    xa_be_x64_emit([2, T0, 5, Tmp0], _Th5)
end)
                            end
                        end
                    end
                end
            end
        end
    end.

%% Emit an integer comparison into RFLAGS discarding any `test r, r` condition-code remapping.
xa_be_x64_emit_cmp_flags(Forbid, OpA, OpB, LocMap, Vmap, Fr, DataMap, St) ->
    al_cdr(xa_be_x64_emit_cmp_flags_cc(nil, Forbid, OpA, OpB, LocMap, Vmap, Fr, DataMap, St)).

%% Emit integer comparison -> 0/1 in d-xloc
xa_be_x64_emit_cmp_b1(Cc, DXloc, OpA, OpB, LocMap, Vmap, Fr, DataMap, St) ->
    Dg = xa_be_x64_op_gpr_id(DXloc),
    Cres = xa_be_x64_emit_cmp_flags_cc(
        Cc,
        case (Dg >= 0) of
            true -> [Dg];
            false -> nil
        end,
        OpA,
        OpB,
        LocMap,
        Vmap,
        Fr,
        DataMap,
        St
    ),
    EffCc = al_car(Cres),
    St1 = al_cdr(Cres),
    case (Dg >= 0) of
        true ->
            _Th1 = St1,
            _Th2 = xa_be_x64_emit([140, EffCc, Dg], _Th1),
            xa_be_x64_emit([141, Dg], _Th2);
        false ->
            _Th1_1 = St1,
            _Th2_1 = xa_be_x64_emit([140, EffCc, 11], _Th1_1),
            _Th3 = xa_be_x64_emit([141, 11], _Th2_1),
            xa_be_x64_store_gpr(DXloc, 11, _Th3)
    end.

%% Emit shifts (l.shl=34/57, l.shr=35/58, l.sar=36/67)
xa_be_x64_emit_shift(RiOp, RclOp, Skind, Dty, DstXloc, OpA, OpB, LocMap, Vmap, Fr, DataMap, St) ->
    Dg = xa_be_x64_op_gpr_id(DstXloc),
    IsShr = (Skind =:= "shr"),
    IsSar = (Skind =:= "sar"),
    case (xa_air_v_op_tag(OpB) =:= 'imm-i') of
        true ->
            Cnt = al_mod(xa_air_v_op_arg1(OpB), 64),
            RD = case (Dg >= 0) of
                true -> Dg;
                false -> 11
            end,
            W64P = xa_be_x64_w64_p(Dty),
            Ag = case (xa_air_v_op_tag(OpA) =:= var) of
                true -> xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpA), LocMap, Vmap, Fr));
                false -> -1
            end,
            case (al_truthy(W64P) andalso (Cnt =:= 0)) of
                true -> _Th1 = St,
                _Th2 = xa_be_x64_load_op_gpr(OpA, RD, LocMap, Vmap, Fr, nil, DataMap, _Th1),
                xa_be_x64_store_gpr(DstXloc, RD, _Th2);
                false -> case (al_truthy(W64P) andalso
                    (RiOp =:= 34) andalso
                    (Cnt =:= 1) andalso
                    (Ag >= 0) andalso
                    (not (RD =:= Ag)) andalso
                    (not ((Ag band 7) =:= 4))) of
                    true -> _Th1_1 = St,
                    _Th2_1 = xa_be_x64_emit([148, RD, Ag, Ag, 0, 0], _Th1_1),
                    xa_be_x64_store_gpr(DstXloc, RD, _Th2_1);
                    false -> S0 = xa_be_x64_load_op_gpr(OpA, RD, LocMap, Vmap, Fr, nil, DataMap, St),
                    S1 = case al_truthy(IsShr) of
                        true -> xa_be_x64_wrap_reg_width(RD, Dty, nil, S0);
                        false -> case al_truthy(IsSar) of
                            true -> xa_be_x64_wrap_reg_width(RD, Dty, true, S0);
                            false -> S0
                        end
                    end,
                    _Th1_2 = S1,
                    _Th2_2 = xa_be_x64_emit([RiOp, RD, Cnt], _Th1_2),
                    _Th3 = xa_be_x64_wrap_reg_width(RD, Dty, true, _Th2_2),
                    xa_be_x64_store_gpr(DstXloc, RD, _Th3)
                end
            end;
        false ->
            AVarP = (xa_air_v_op_tag(OpA) =:= var),
            AXloc = case al_truthy(AVarP) of
                true -> xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpA), LocMap, Vmap, Fr);
                false -> nil
            end,
            BXloc = xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpB), LocMap, Vmap, Fr),
            Ag_1 = case al_truthy(AVarP) of
                true -> xa_be_x64_op_gpr_id(AXloc);
                false -> -1
            end,
            Bg = xa_be_x64_op_gpr_id(BXloc),
            case ((Dg >= 0) andalso (not (Dg =:= 1))) of
                true -> St1 = case ((Ag_1 =:= 1) andalso (Bg =:= Dg)) of
                    true -> _Th1_3 = St,
                    _Th2_3 = xa_be_x64_emit([1, 11, Dg], _Th1_3),
                    _Th3_1 = xa_be_x64_emit([1, Dg, 1], _Th2_3),
                    xa_be_x64_emit([1, 1, 11], _Th3_1);
                    false -> case (Ag_1 =:= 1) of
                        true -> _Th1_4 = St,
                        _Th2_4 = xa_be_x64_load_op_gpr(OpA, Dg, LocMap, Vmap, Fr, nil, DataMap, _Th1_4),
                        xa_be_x64_load_gpr(BXloc, 1, _Th2_4);
                        false -> _Th1_5 = St,
                        _Th2_5 = xa_be_x64_load_gpr(BXloc, 1, _Th1_5),
                        xa_be_x64_load_op_gpr(OpA, Dg, LocMap, Vmap, Fr, nil, DataMap, _Th2_5)
                    end
                end,
                St1b = case al_truthy(IsShr) of
                    true -> xa_be_x64_wrap_reg_width(Dg, Dty, nil, St1);
                    false -> case al_truthy(IsSar) of
                        true -> xa_be_x64_wrap_reg_width(Dg, Dty, true, St1);
                        false -> St1
                    end
                end,
                _Th1_6 = St1b,
                _Th2_6 = xa_be_x64_emit([RclOp, Dg], _Th1_6),
                xa_be_x64_wrap_reg_width(Dg, Dty, true, _Th2_6);
                false -> St1_1 = case (Ag_1 =:= 1) of
                    true ->
                        _Th1_7 = St,
                        _Th2_7 = xa_be_x64_load_op_gpr(OpA, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_7),
                        xa_be_x64_load_gpr(BXloc, 1, _Th2_7);
                    false ->
                        _Th1_8 = St,
                        _Th2_8 = xa_be_x64_load_gpr(BXloc, 1, _Th1_8),
                        xa_be_x64_load_op_gpr(OpA, 11, LocMap, Vmap, Fr, nil, DataMap, _Th2_8)
                end,
                St1b_1 = case al_truthy(IsShr) of
                    true -> xa_be_x64_wrap_reg_width(11, Dty, nil, St1_1);
                    false -> case al_truthy(IsSar) of
                        true -> xa_be_x64_wrap_reg_width(11, Dty, true, St1_1);
                        false -> St1_1
                    end
                end,
                St2 = begin
                    _Th1_9 = St1b_1,
                    _Th2_9 = xa_be_x64_emit([RclOp, 11], _Th1_9),
                    xa_be_x64_wrap_reg_width(11, Dty, true, _Th2_9)
                end,
                xa_be_x64_store_gpr(DstXloc, 11, St2)
            end
    end.

%% Emit signed/unsigned div/rem (opstr: l.sdiv/l.udiv/l.srem/l.urem)
%% Narrow and sign- or zero-extend a GPR to match sub-64-bit AIR integer widths (i8, i16, i32).
xa_be_x64_wrap_reg_width(Reg, Wty, SignedP, St) ->
    case (Wty =:= "i8") of
        true -> case al_truthy(SignedP) of
            true -> xa_be_x64_emit([145, 8, Reg, Reg], St);
            false -> xa_be_x64_emit([31, Reg, 255], St)
        end;
        false -> case (Wty =:= "i16") of
            true -> case al_truthy(SignedP) of
                true -> xa_be_x64_emit([145, 16, Reg, Reg], St);
                false -> xa_be_x64_emit([31, Reg, 65535], St)
            end;
            false -> case (Wty =:= "i32") of
                true -> case al_truthy(SignedP) of
                    true -> xa_be_x64_emit([145, 32, Reg, Reg], St);
                    false -> xa_be_x64_emit([56, Reg, Reg], St)
                end;
                false -> St
            end
        end
    end.

%% Lower signed/unsigned division and remainder with explicit zero-divisor trap (rt_div_zero)
%% and signed INT64_MIN / -1 overflow guard so x86-64 idiv never raises #DE.
%% Signed/unsigned div/rem (`l.sdiv`/`l.udiv`/`l.srem`/`l.urem`) with div-by-zero trap (skipped when `(attr nz t)`),
%% 32-bit `div r32` fast path when `(attr u32 t)` proves operands in `[0, 2^32-1]`, and INT64_MIN/-1 guard
%% (skipped when numerator is a known non-INT64_MIN immediate).
xa_be_x64_emit_divrem(Opstr, D0Ty, DstXloc, OpA, OpB, Attrs, LocMap, Vmap, Fr, DataMap, St) ->
    SignedP = ((Opstr =:= "l.sdiv") orelse (Opstr =:= "l.srem")),
    RemP = ((Opstr =:= "l.srem") orelse (Opstr =:= "l.urem")),
    NzP = xa_be_x64_attr_flag_p(Attrs, "nz"),
    Wty = al_str(D0Ty),
    U32P = case (not al_truthy(SignedP)) of
        true ->
            case (not al_truthy(RemP)) of
                true ->
                    case (Wty =:= "i64") of true -> xa_be_x64_attr_flag_p(Attrs, "u32"); false -> nil end;
                false -> nil
            end;
        false -> nil
    end,
    St0 = begin
        _Th1 = St,
        _Th2 = xa_be_x64_load_op_gpr(OpB, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1),
        _Th3 = xa_be_x64_load_op_gpr(OpA, 0, LocMap, Vmap, Fr, nil, DataMap, _Th2),
        _Th4 = xa_be_x64_wrap_reg_width(11, Wty, SignedP, _Th3),
        xa_be_x64_wrap_reg_width(0, Wty, SignedP, _Th4)
    end,
    St1 = case al_truthy(NzP) of
        true -> St0;
        false ->
            LzR = xa_be_x64_new_lbl(".Ldivz_", St0),
            Ldivz = al_car(LzR),
            _Th1_1 = al_cdr(LzR),
            _Th2_1 = xa_be_x64_emit([28, 11, 11], _Th1_1),
            _Th3_1 = xa_be_x64_emit([5, "e", Ldivz], _Th2_1),
            _Th4_1 = xa_be_x64_emit_cold([0, Ldivz], _Th3_1),
            xa_be_x64_emit_trap_call_cold("rt_div_zero", Fr, _Th4_1)
    end,
    case al_truthy(SignedP) of
        true -> xa_be_x64_emit_divrem_signed(RemP, Wty, DstXloc, OpA, St1);
        false ->
            ResR = case al_truthy(RemP) of
                true -> 2;
                false -> 0
            end,
            St2 = begin
                _Th1_2 = St1,
                _Th2_2 = xa_be_x64_emit([163, 2, 2], _Th1_2),
                _Th3_2 = xa_be_x64_emit(
                    [
                        case al_truthy(U32P) of
                            true -> 238;
                            false -> 65
                        end,
                        11
                    ],
                    _Th2_2
                ),
                xa_be_x64_wrap_reg_width(ResR, Wty, true, _Th3_2)
            end,
            xa_be_x64_store_gpr(DstXloc, ResR, St2)
    end.

%% Compute byte address (base + off) into `addr-reg`
xa_be_x64_emit_addr_add(AddrReg, OpBase, OpOff, LocMap, Vmap, Fr, DataMap, St) ->
    BVarP = (xa_air_v_op_tag(OpBase) =:= var),
    BXloc = case al_truthy(BVarP) of
        true -> xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpBase), LocMap, Vmap, Fr);
        false -> nil
    end,
    Bg = case al_truthy(BVarP) of
        true -> xa_be_x64_op_gpr_id(BXloc);
        false -> -1
    end,
    OffImmP = case (xa_air_v_op_tag(OpOff) =:= 'imm-i') of
        true ->
            xa_be_x64_i32_fits(xa_air_v_op_arg1(OpOff));
        false -> nil
    end,
    case ((Bg >= 0) andalso al_truthy(OffImmP)) of
        true -> Imm = xa_air_v_op_arg1(OpOff),
        case (Imm =:= 0) of
            true ->
                case (AddrReg =:= Bg) of
                    true -> St;
                    false -> xa_be_x64_emit([1, AddrReg, Bg], St)
                end;
            false -> xa_be_x64_emit([14, AddrReg, Bg, Imm], St)
        end;
        false -> case al_truthy(OffImmP) of
            true -> Imm_1 = xa_air_v_op_arg1(OpOff),
            case (Imm_1 =:= 0) of
                true -> xa_be_x64_load_op_gpr(OpBase, AddrReg, LocMap, Vmap, Fr, nil, DataMap, St);
                false ->
                    _Th1 = St,
                    _Th2 = xa_be_x64_load_op_gpr(OpBase, AddrReg, LocMap, Vmap, Fr, nil, DataMap, _Th1),
                    xa_be_x64_emit([11, AddrReg, Imm_1], _Th2)
            end;
            false -> OVarP = (xa_air_v_op_tag(OpOff) =:= var),
            OXloc = case al_truthy(OVarP) of
                true -> xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpOff), LocMap, Vmap, Fr);
                false -> nil
            end,
            Og = case al_truthy(OVarP) of
                true -> xa_be_x64_op_gpr_id(OXloc);
                false -> -1
            end,
            case ((Bg >= 0) andalso
                (Og >= 0) andalso
                ((not ((Og band 7) =:= 4)) orelse (not ((Bg band 7) =:= 4)))) of
                true -> SwapBo = ((Og band 7) =:= 4),
                Lb = case al_truthy(SwapBo) of
                    true -> Og;
                    false -> Bg
                end,
                Li = case al_truthy(SwapBo) of
                    true -> Bg;
                    false -> Og
                end,
                xa_be_x64_emit([148, AddrReg, Lb, Li, 0, 0], St);
                false -> case (al_truthy(OVarP) andalso (Og >= 0) andalso (not (Og =:= AddrReg))) of
                    true -> _Th1_1 = St,
                    _Th2_1 = xa_be_x64_load_op_gpr(OpBase, AddrReg, LocMap, Vmap, Fr, nil, DataMap, _Th1_1),
                    xa_be_x64_emit([23, AddrReg, Og], _Th2_1);
                    false -> case (al_truthy(BVarP) andalso (Bg >= 0) andalso (not (Bg =:= AddrReg))) of
                        true -> _Th1_2 = St,
                        _Th2_2 = xa_be_x64_load_op_gpr(OpOff, AddrReg, LocMap, Vmap, Fr, nil, DataMap, _Th1_2),
                        xa_be_x64_emit([23, AddrReg, Bg], _Th2_2);
                        false -> T0 = xa_be_x64_pick_gpr_temp(
                            case (Bg >= 0) of
                                true -> [AddrReg, Bg];
                                false -> [AddrReg]
                            end
                        ),
                        Tmp2 = xa_be_x64_fr_tmp2(Fr),
                        _Th1_3 = St,
                        _Th2_3 = xa_be_x64_emit([3, 5, Tmp2, T0], _Th1_3),
                        _Th3 = xa_be_x64_load_op_gpr(OpOff, T0, LocMap, Vmap, Fr, nil, DataMap, _Th2_3),
                        _Th4 = xa_be_x64_load_op_gpr(OpBase, AddrReg, LocMap, Vmap, Fr, nil, DataMap, _Th3),
                        _Th5 = xa_be_x64_emit([23, AddrReg, T0], _Th4),
                        xa_be_x64_emit([2, T0, 5, Tmp2], _Th5)
                    end
                end
            end
        end
    end.

%% Load width `ty` from `[base_reg + disp]` into `dst-xloc` (using `r11` or `t0` if needed)
xa_be_x64_load_from_mem(DstXloc, Ty, BaseReg, Disp, Fr, St) ->
    case (Ty =:= "f64") of
        true -> Dx = xa_be_x64_op_xmm_id(DstXloc),
        case (Dx >= 0) of
            true -> xa_be_x64_emit([95, Dx, BaseReg, Disp], St);
            false ->
                _Th1 = St,
                _Th2 = xa_be_x64_emit([2, 11, BaseReg, Disp], _Th1),
                xa_be_x64_store_gpr(DstXloc, 11, _Th2)
        end;
        false -> case (Ty =:= "f32") of
            true -> Dx_1 = xa_be_x64_op_xmm_id(DstXloc),
            case (Dx_1 >= 0) of
                true -> xa_be_x64_emit([114, Dx_1, BaseReg, Disp], St);
                false ->
                    _Th1_1 = St,
                    _Th2_1 = xa_be_x64_emit([135, 11, BaseReg, Disp], _Th1_1),
                    xa_be_x64_store_gpr(DstXloc, 11, _Th2_1)
            end;
            false -> case (Ty =:= "b1") of
                true -> Dg = xa_be_x64_op_gpr_id(DstXloc),
                case (Dg >= 0) of
                    true ->
                        _Th1_2 = St,
                        _Th2_2 = xa_be_x64_emit([38, Dg, BaseReg, Disp], _Th1_2),
                        _Th3 = xa_be_x64_emit([28, Dg, Dg], _Th2_2),
                        _Th4 = xa_be_x64_emit([140, "ne", Dg], _Th3),
                        xa_be_x64_emit([141, Dg], _Th4);
                    false ->
                        T0 = xa_be_x64_pick_gpr_temp(nil),
                        Tmp1 = xa_be_x64_fr_tmp1(Fr),
                        _Th1_3 = St,
                        _Th2_3 = xa_be_x64_emit([3, 5, Tmp1, T0], _Th1_3),
                        _Th3_1 = xa_be_x64_emit([38, T0, BaseReg, Disp], _Th2_3),
                        _Th4_1 = xa_be_x64_emit([28, T0, T0], _Th3_1),
                        _Th5 = xa_be_x64_emit([140, "ne", T0], _Th4_1),
                        _Th6 = xa_be_x64_emit([141, T0], _Th5),
                        _Th7 = xa_be_x64_store_gpr(DstXloc, T0, _Th6),
                        xa_be_x64_emit([2, T0, 5, Tmp1], _Th7)
                end;
                false -> case (Ty =:= "i8") of
                    true -> Dg_1 = xa_be_x64_op_gpr_id(DstXloc),
                    case (Dg_1 >= 0) of
                        true ->
                            _Th1_4 = St,
                            _Th2_4 = xa_be_x64_emit([38, Dg_1, BaseReg, Disp], _Th1_4),
                            xa_be_x64_wrap_reg_width(Dg_1, "i8", true, _Th2_4);
                        false ->
                            _Th1_5 = St,
                            _Th2_5 = xa_be_x64_emit([38, 11, BaseReg, Disp], _Th1_5),
                            _Th3_2 = xa_be_x64_wrap_reg_width(11, "i8", true, _Th2_5),
                            xa_be_x64_store_gpr(DstXloc, 11, _Th3_2)
                    end;
                    false -> case (Ty =:= "i16") of
                        true -> Dg_2 = xa_be_x64_op_gpr_id(DstXloc),
                        case (Dg_2 >= 0) of
                            true -> xa_be_x64_emit([143, Dg_2, BaseReg, Disp], St);
                            false ->
                                _Th1_6 = St,
                                _Th2_6 = xa_be_x64_emit([143, 11, BaseReg, Disp], _Th1_6),
                                xa_be_x64_store_gpr(DstXloc, 11, _Th2_6)
                        end;
                        false -> case (Ty =:= "i32") of
                            true -> Dg_3 = xa_be_x64_op_gpr_id(DstXloc),
                            case (Dg_3 >= 0) of
                                true ->
                                    _Th1_7 = St,
                                    _Th2_7 = xa_be_x64_emit([135, Dg_3, BaseReg, Disp], _Th1_7),
                                    xa_be_x64_wrap_reg_width(Dg_3, "i32", true, _Th2_7);
                                false ->
                                    _Th1_8 = St,
                                    _Th2_8 = xa_be_x64_emit([135, 11, BaseReg, Disp], _Th1_8),
                                    _Th3_3 = xa_be_x64_wrap_reg_width(11, "i32", true, _Th2_8),
                                    xa_be_x64_store_gpr(DstXloc, 11, _Th3_3)
                            end;
                            false -> Dg_4 = xa_be_x64_op_gpr_id(DstXloc),
                            case (Dg_4 >= 0) of
                                true -> xa_be_x64_emit([2, Dg_4, BaseReg, Disp], St);
                                false ->
                                    _Th1_9 = St,
                                    _Th2_9 = xa_be_x64_emit([2, 11, BaseReg, Disp], _Th1_9),
                                    xa_be_x64_store_gpr(DstXloc, 11, _Th2_9)
                            end
                        end
                    end
                end
            end
        end
    end.

%% Clean 16-bit load via movsx (Op 143) or movzx (Op 245, when `zext-p`) r64, word ptr [base+disp].
xa_be_x64_load_i16_safe(DstXloc, BaseReg, Disp, ZextP, Fr, St) ->
    Dg = xa_be_x64_op_gpr_id(DstXloc),
    Opc = case al_truthy(ZextP) of
        true -> 245;
        false -> 143
    end,
    case (Dg >= 0) of
        true -> xa_be_x64_emit([Opc, Dg, BaseReg, Disp], St);
        false -> case (not (BaseReg =:= 11)) of
            true -> _Th1 = St,
            _Th2 = xa_be_x64_emit([Opc, 11, BaseReg, Disp], _Th1),
            xa_be_x64_store_gpr(DstXloc, 11, _Th2);
            false -> T0 = xa_be_x64_pick_gpr_temp([BaseReg]),
            Tmp1 = xa_be_x64_fr_tmp1(Fr),
            _Th1_1 = St,
            _Th2_1 = xa_be_x64_emit([3, 5, Tmp1, T0], _Th1_1),
            _Th3 = xa_be_x64_emit([Opc, T0, BaseReg, Disp], _Th2_1),
            _Th4 = xa_be_x64_store_gpr(DstXloc, T0, _Th3),
            xa_be_x64_emit([2, T0, 5, Tmp1], _Th4)
        end
    end.

%% Single-copy atomic 16-bit load via 8B-aligned qword read (for l.load.acq / l.load.sc)
xa_be_x64_load_i16_atomic(DstXloc, OpBase, OpOff, ZextP, LocMap, Vmap, Fr, DataMap, St) ->
    Dg = xa_be_x64_op_gpr_id(DstXloc),
    NeedSaveRcx = (not (Dg =:= 1)),
    T0 = case ((Dg >= 0) andalso (not (Dg =:= 1))) of
        true -> Dg;
        false -> xa_be_x64_pick_gpr_temp([1])
    end,
    NeedSaveT0 = (not (Dg =:= T0)),
    Tmp1 = xa_be_x64_fr_tmp1(Fr),
    Tmp3 = xa_be_x64_fr_tmp3(Fr),
    S0 = case al_truthy(NeedSaveRcx) of
        true -> xa_be_x64_emit([3, 5, Tmp1, 1], St);
        false -> St
    end,
    S1 = case al_truthy(NeedSaveT0) of
        true -> xa_be_x64_emit([3, 5, Tmp3, T0], S0);
        false -> S0
    end,
    S2a = begin
        _Th1 = S1,
        _Th2 = xa_be_x64_emit_addr_add(11, OpBase, OpOff, LocMap, Vmap, Fr, DataMap, _Th1),
        _Th3 = xa_be_x64_emit([1, 1, 11], _Th2),
        _Th4 = xa_be_x64_emit([31, 1, 7], _Th3),
        _Th5 = xa_be_x64_emit([34, 1, 3], _Th4),
        _Th6 = xa_be_x64_emit([31, 11, -8], _Th5),
        _Th7 = xa_be_x64_emit([2, T0, 11, 0], _Th6),
        _Th8 = xa_be_x64_emit([58, T0], _Th7),
        xa_be_x64_emit([31, T0, 65535], _Th8)
    end,
    S2 = case al_truthy(ZextP) of
        true -> S2a;
        false -> xa_be_x64_wrap_reg_width(T0, "i16", true, S2a)
    end,
    S3 = case al_truthy(NeedSaveRcx) of
        true -> xa_be_x64_emit([2, 1, 5, Tmp1], S2);
        false -> S2
    end,
    S4 = xa_be_x64_store_gpr(DstXloc, T0, S3),
    case al_truthy(NeedSaveT0) of
        true -> xa_be_x64_emit([2, T0, 5, Tmp3], S4);
        false -> S4
    end.

%% Lower l.load / l.load.imm / l.load.vol / l.load.acq / l.load.sc, dispatching base+disp32
%% direct loads, computed addresses, and single-copy atomic 16-bit loads.
xa_be_x64_emit_load_ex(DstXloc, Args, Dty, AtomP, ZextP, LocMap, Vmap, Fr, DataMap, St) ->
    HasTy = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
    Mty = al_str(case al_truthy(HasTy) of
    true -> xa_air_v_op_arg1(al_car(Args));
    false -> Dty
end),
    Rem = case al_truthy(HasTy) of
        true -> al_cdr(Args);
        false -> Args
    end,
    OpBase = al_nth(0, Rem),
    OpOff = al_nth(1, Rem),
    BVarP = (xa_air_v_op_tag(OpBase) =:= var),
    BXloc = case al_truthy(BVarP) of
        true -> xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpBase), LocMap, Vmap, Fr);
        false -> nil
    end,
    Bg = case al_truthy(BVarP) of
        true -> xa_be_x64_op_gpr_id(BXloc);
        false -> -1
    end,
    OffImmP = case (xa_air_v_op_tag(OpOff) =:= 'imm-i') of
        true ->
            xa_be_x64_i32_fits(xa_air_v_op_arg1(OpOff));
        false -> nil
    end,
    OVarP = (xa_air_v_op_tag(OpOff) =:= var),
    Og = case al_truthy(OVarP) of
        true -> xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpOff), LocMap, Vmap, Fr));
        false -> -1
    end,
    Dg = xa_be_x64_op_gpr_id(DstXloc),
    case (al_truthy(AtomP) andalso (Mty =:= "i16")) of
        true -> xa_be_x64_load_i16_atomic(DstXloc, OpBase, OpOff, ZextP, LocMap, Vmap, Fr, DataMap, St);
        false -> case ((Bg >= 0) andalso al_truthy(OffImmP)) of
            true -> Disp = xa_air_v_op_arg1(OpOff),
            case (al_truthy(ZextP) andalso (Mty =:= "i8")) of
                true -> Rd = case (Dg >= 0) of
                    true -> Dg;
                    false -> 11
                end,
                _Th1 = St,
                _Th2 = xa_be_x64_emit([38, Rd, Bg, Disp], _Th1),
                xa_be_x64_store_gpr(DstXloc, Rd, _Th2);
                false -> case (al_truthy(ZextP) andalso (Mty =:= "i32")) of
                    true -> Rd_1 = case (Dg >= 0) of
                        true -> Dg;
                        false -> 11
                    end,
                    _Th1_1 = St,
                    _Th2_1 = xa_be_x64_emit([135, Rd_1, Bg, Disp], _Th1_1),
                    xa_be_x64_store_gpr(DstXloc, Rd_1, _Th2_1);
                    false -> case (Mty =:= "i16") of
                        true -> xa_be_x64_load_i16_safe(DstXloc, Bg, Disp, ZextP, Fr, St);
                        false -> xa_be_x64_load_from_mem(DstXloc, Mty, Bg, Disp, Fr, St)
                    end
                end
            end;
            false -> case (((Mty =:= "i8") orelse (Mty =:= "b1")) andalso
                (al_truthy(xa_be_x64_sib_regs_ok_p(Bg, Og)) orelse al_truthy(xa_be_x64_sib_regs_ok_p(Og, Bg)))) of
                true -> SwapBo = (not al_truthy(xa_be_x64_sib_regs_ok_p(Bg, Og))),
                Sb = case al_truthy(SwapBo) of
                    true -> Og;
                    false -> Bg
                end,
                Si = case al_truthy(SwapBo) of
                    true -> Bg;
                    false -> Og
                end,
                Rd_2 = case (Dg >= 0) of
                    true -> Dg;
                    false -> 11
                end,
                case (Mty =:= "b1") of
                    true -> _Th1_2 = St,
                    _Th2_2 = xa_be_x64_emit([40, Rd_2, Sb, Si], _Th1_2),
                    _Th3 = xa_be_x64_emit([28, Rd_2, Rd_2], _Th2_2),
                    _Th4 = xa_be_x64_emit([140, "ne", Rd_2], _Th3),
                    _Th5 = xa_be_x64_emit([141, Rd_2], _Th4),
                    xa_be_x64_store_gpr(DstXloc, Rd_2, _Th5);
                    false -> case al_truthy(ZextP) of
                        true -> _Th1_3 = St,
                        _Th2_3 = xa_be_x64_emit([40, Rd_2, Sb, Si], _Th1_3),
                        xa_be_x64_store_gpr(DstXloc, Rd_2, _Th2_3);
                        false -> _Th1_4 = St,
                        _Th2_4 = xa_be_x64_emit([40, Rd_2, Sb, Si], _Th1_4),
                        _Th3_1 = xa_be_x64_wrap_reg_width(Rd_2, "i8", true, _Th2_4),
                        xa_be_x64_store_gpr(DstXloc, Rd_2, _Th3_1)
                    end
                end;
                false -> case ((al_truthy(xa_be_x64_w64_p(Mty)) orelse
                        (al_truthy(ZextP) andalso ((Mty =:= "i16") orelse (Mty =:= "i32")))) andalso
                    (al_truthy(xa_be_x64_sib_regs_ok_p(Bg, Og)) orelse al_truthy(xa_be_x64_sib_regs_ok_p(Og, Bg)))) of
                    true -> SwapBo_1 = (not al_truthy(xa_be_x64_sib_regs_ok_p(Bg, Og))),
                    Rd_3 = case (Dg >= 0) of
                        true -> Dg;
                        false -> 11
                    end,
                    Opc = case (Mty =:= "i16") of
                        true -> 246;
                        false -> case (Mty =:= "i32") of
                            true -> 247;
                            false -> 187
                        end
                    end,
                    _Th1_5 = St,
                    _Th2_5 = xa_be_x64_emit(
                        [
                            Opc,
                            Rd_3,
                            case al_truthy(SwapBo_1) of
                                true -> Og;
                                false -> Bg
                            end,
                            case al_truthy(SwapBo_1) of
                                true -> Bg;
                                false -> Og
                            end
                        ],
                        _Th1_5
                    ),
                    xa_be_x64_store_gpr(DstXloc, Rd_3, _Th2_5);
                    false -> UseT0 = ((Dg < 0) andalso (not (Mty =:= "f64")) andalso (not (Mty =:= "f32"))),
                    Areg = case al_truthy(UseT0) of
                        true -> xa_be_x64_pick_gpr_temp(nil);
                        false -> 11
                    end,
                    Tmp0 = xa_be_x64_fr_tmp0(Fr),
                    Disp_1 = case al_truthy(OffImmP) of
                        true -> xa_air_v_op_arg1(OpOff);
                        false -> 0
                    end,
                    St0 = case al_truthy(UseT0) of
                        true -> xa_be_x64_emit([3, 5, Tmp0, Areg], St);
                        false -> St
                    end,
                    St1 = case al_truthy(OffImmP) of
                        true -> xa_be_x64_load_op_gpr(OpBase, Areg, LocMap, Vmap, Fr, nil, DataMap, St0);
                        false -> xa_be_x64_emit_addr_add(Areg, OpBase, OpOff, LocMap, Vmap, Fr, DataMap, St0)
                    end,
                    St2 = case (al_truthy(ZextP) andalso (Mty =:= "i8")) of
                        true -> Rd_4 = case (Dg >= 0) of
                            true -> Dg;
                            false -> 11
                        end,
                        _Th1_6 = St1,
                        _Th2_6 = xa_be_x64_emit([38, Rd_4, Areg, Disp_1], _Th1_6),
                        xa_be_x64_store_gpr(DstXloc, Rd_4, _Th2_6);
                        false -> case (al_truthy(ZextP) andalso (Mty =:= "i32")) of
                            true -> Rd_5 = case (Dg >= 0) of
                                true -> Dg;
                                false -> 11
                            end,
                            _Th1_7 = St1,
                            _Th2_7 = xa_be_x64_emit([135, Rd_5, Areg, Disp_1], _Th1_7),
                            xa_be_x64_store_gpr(DstXloc, Rd_5, _Th2_7);
                            false -> case (Mty =:= "i16") of
                                true -> xa_be_x64_load_i16_safe(DstXloc, Areg, Disp_1, ZextP, Fr, St1);
                                false -> xa_be_x64_load_from_mem(DstXloc, Mty, Areg, Disp_1, Fr, St1)
                            end
                        end
                    end,
                    case al_truthy(UseT0) of
                        true -> xa_be_x64_emit([2, Areg, 5, Tmp0], St2);
                        false -> St2
                    end
                end
            end
        end
    end.

%% Lower `l.load*` without forced zero-extension via `xa-be-x64-emit-load-ex`.
xa_be_x64_emit_load(DstXloc, Args, Dty, AtomP, LocMap, Vmap, Fr, DataMap, St) ->
    xa_be_x64_emit_load_ex(DstXloc, Args, Dty, AtomP, nil, LocMap, Vmap, Fr, DataMap, St).

%% Emit a sequentially-consistent memory barrier via locked `xchg [rbp+tmp2], r11`.
xa_be_x64_emit_sc_fence(Fr, St) ->
    _Th1 = St,
    _Th2 = xa_be_x64_emit([4, 11, 0], _Th1),
    xa_be_x64_emit([73, 5, xa_be_x64_fr_tmp2(Fr), 11], _Th2).

%% Lower `l.fence`: emit hardware I/O fences via opcode 186 (0=lfence, 1=sfence, 2=mfence) for io-acq/io-rel/io-seq,
%% preserving legacy `(ord ...)` lowering otherwise. On x86-64 sfence orders stores only (not a full release fence).
xa_be_x64_emit_fence(Ins, Args, Fr, St) ->
    IoOrd = xa_air_v_io_fence_ord(Args, xa_air_inst_attrs(Ins)),
    case (IoOrd =:= "io-acq") of
        true -> xa_be_x64_emit([186, 0], St);
        false -> case (IoOrd =:= "io-rel") of
            true -> xa_be_x64_emit([186, 1], St);
            false -> case (IoOrd =:= "io-seq") of
                true -> xa_be_x64_emit([186, 2], St);
                false -> Ord = begin
                    H = xa_air_v_get_attr(xa_air_inst_attrs(Ins), "ord"),
                    case (H =:= nil orelse H =:= []) of
                        true -> "sc";
                        false -> al_str(al_cdr(H))
                    end
                end,
                case ((Ord =:= "sc") orelse (Ord =:= "acqrel")) of
                    true ->
                        _Th1 = St,
                        _Th2 = xa_be_x64_emit([4, 11, 0], _Th1),
                        xa_be_x64_emit([73, 5, xa_be_x64_fr_tmp2(Fr), 11], _Th2);
                    false -> St
                end
            end
        end
    end.

%% Emit a typed store (f64/f32/b1/i8/i16/i32/i64/val) to [base+disp], using xchg or a
%% trailing SC fence when sequential consistency is required.
xa_be_x64_store_to_mem(Ty, BaseReg, Disp, OpVal, ScP, LocMap, Vmap, Fr, DataMap, St) ->
    VVarP = (xa_air_v_op_tag(OpVal) =:= var),
    VXloc = case al_truthy(VVarP) of
        true -> xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpVal), LocMap, Vmap, Fr);
        false -> nil
    end,
    Vg = case al_truthy(VVarP) of
        true -> xa_be_x64_op_gpr_id(VXloc);
        false -> -1
    end,
    Vx = case al_truthy(VVarP) of
        true -> xa_be_x64_op_xmm_id(VXloc);
        false -> -1
    end,
    St1 = case (Ty =:= "f64") of
        true -> case (Vx >= 0) of
            true -> xa_be_x64_emit([96, BaseReg, Disp, Vx], St);
            false ->
                T0 = xa_be_x64_pick_xmm_temp(nil),
                Tmp1 = xa_be_x64_fr_tmp1(Fr),
                _Th1 = St,
                _Th2 = xa_be_x64_emit_xmm_tmp_save(Fr, 5, Tmp1, T0, _Th1),
                _Th3 = xa_be_x64_load_op_xmm(OpVal, T0, LocMap, Vmap, Fr, DataMap, _Th2),
                _Th4 = xa_be_x64_emit([96, BaseReg, Disp, T0], _Th3),
                xa_be_x64_emit_xmm_tmp_rest(Fr, T0, 5, Tmp1, _Th4)
        end;
        false -> case (Ty =:= "f32") of
            true -> NeedCvt = ((not al_truthy(VVarP)) andalso (not (xa_air_v_op_tag(OpVal) =:= 'imm-i'))),
            case ((Vx >= 0) andalso (not al_truthy(NeedCvt))) of
                true -> xa_be_x64_emit([115, BaseReg, Disp, Vx], St);
                false ->
                    T0_1 = xa_be_x64_pick_xmm_temp(nil),
                    Tmp1_1 = xa_be_x64_fr_tmp1(Fr),
                    S0 = xa_be_x64_emit_xmm_tmp_save(Fr, 5, Tmp1_1, T0_1, St),
                    S1 = xa_be_x64_load_op_xmm(OpVal, T0_1, LocMap, Vmap, Fr, DataMap, S0),
                    S2 = case al_truthy(NeedCvt) of
                        true -> xa_be_x64_emit([117, T0_1, T0_1], S1);
                        false -> S1
                    end,
                    _Th1_1 = S2,
                    _Th2_1 = xa_be_x64_emit([115, BaseReg, Disp, T0_1], _Th1_1),
                    xa_be_x64_emit_xmm_tmp_rest(Fr, T0_1, 5, Tmp1_1, _Th2_1)
            end;
            false -> case (Ty =:= "b1") of
                true -> case (not (BaseReg =:= 11)) of
                    true ->
                        _Th1_2 = St,
                        _Th2_2 = xa_be_x64_load_op_gpr(OpVal, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_2),
                        _Th3_1 = xa_be_x64_emit([28, 11, 11], _Th2_2),
                        _Th4_1 = xa_be_x64_emit([140, "ne", 11], _Th3_1),
                        _Th5 = xa_be_x64_emit([141, 11], _Th4_1),
                        xa_be_x64_emit([39, BaseReg, Disp, 11], _Th5);
                    false ->
                        T0_2 = xa_be_x64_pick_gpr_temp([BaseReg]),
                        Tmp1_2 = xa_be_x64_fr_tmp1(Fr),
                        _Th1_3 = St,
                        _Th2_3 = xa_be_x64_emit([3, 5, Tmp1_2, T0_2], _Th1_3),
                        _Th3_2 = xa_be_x64_load_op_gpr(OpVal, T0_2, LocMap, Vmap, Fr, nil, DataMap, _Th2_3),
                        _Th4_2 = xa_be_x64_emit([28, T0_2, T0_2], _Th3_2),
                        _Th5_1 = xa_be_x64_emit([140, "ne", T0_2], _Th4_2),
                        _Th6 = xa_be_x64_emit([141, T0_2], _Th5_1),
                        _Th7 = xa_be_x64_emit([39, BaseReg, Disp, T0_2], _Th6),
                        xa_be_x64_emit([2, T0_2, 5, Tmp1_2], _Th7)
                end;
                false -> case (Ty =:= "i8") of
                    true -> case (Vg >= 0) of
                        true -> xa_be_x64_emit([39, BaseReg, Disp, Vg], St);
                        false -> case (not (BaseReg =:= 11)) of
                            true -> _Th1_4 = St,
                            _Th2_4 = xa_be_x64_load_op_gpr(OpVal, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_4),
                            xa_be_x64_emit([39, BaseReg, Disp, 11], _Th2_4);
                            false -> T0_3 = xa_be_x64_pick_gpr_temp([BaseReg]),
                            Tmp1_3 = xa_be_x64_fr_tmp1(Fr),
                            _Th1_5 = St,
                            _Th2_5 = xa_be_x64_emit([3, 5, Tmp1_3, T0_3], _Th1_5),
                            _Th3_3 = xa_be_x64_load_op_gpr(OpVal, T0_3, LocMap, Vmap, Fr, nil, DataMap, _Th2_5),
                            _Th4_3 = xa_be_x64_emit([39, BaseReg, Disp, T0_3], _Th3_3),
                            xa_be_x64_emit([2, T0_3, 5, Tmp1_3], _Th4_3)
                        end
                    end;
                    false -> case (Ty =:= "i16") of
                        true -> case (Vg >= 0) of
                            true -> xa_be_x64_emit([144, BaseReg, Disp, Vg], St);
                            false -> case (not (BaseReg =:= 11)) of
                                true -> _Th1_6 = St,
                                _Th2_6 = xa_be_x64_load_op_gpr(OpVal, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_6),
                                xa_be_x64_emit([144, BaseReg, Disp, 11], _Th2_6);
                                false -> T0_4 = xa_be_x64_pick_gpr_temp([BaseReg]),
                                Tmp1_4 = xa_be_x64_fr_tmp1(Fr),
                                _Th1_7 = St,
                                _Th2_7 = xa_be_x64_emit([3, 5, Tmp1_4, T0_4], _Th1_7),
                                _Th3_4 = xa_be_x64_load_op_gpr(OpVal, T0_4, LocMap, Vmap, Fr, nil, DataMap, _Th2_7),
                                _Th4_4 = xa_be_x64_emit([144, BaseReg, Disp, T0_4], _Th3_4),
                                xa_be_x64_emit([2, T0_4, 5, Tmp1_4], _Th4_4)
                            end
                        end;
                        false -> case (Ty =:= "i32") of
                            true -> case (Vg >= 0) of
                                true -> xa_be_x64_emit([136, BaseReg, Disp, Vg], St);
                                false -> case (not (BaseReg =:= 11)) of
                                    true -> _Th1_8 = St,
                                    _Th2_8 = xa_be_x64_load_op_gpr(OpVal, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_8),
                                    xa_be_x64_emit([136, BaseReg, Disp, 11], _Th2_8);
                                    false -> T0_5 = xa_be_x64_pick_gpr_temp([BaseReg]),
                                    Tmp1_5 = xa_be_x64_fr_tmp1(Fr),
                                    _Th1_9 = St,
                                    _Th2_9 = xa_be_x64_emit([3, 5, Tmp1_5, T0_5], _Th1_9),
                                    _Th3_5 = xa_be_x64_load_op_gpr(OpVal, T0_5, LocMap, Vmap, Fr, nil, DataMap, _Th2_9),
                                    _Th4_5 = xa_be_x64_emit([136, BaseReg, Disp, T0_5], _Th3_5),
                                    xa_be_x64_emit([2, T0_5, 5, Tmp1_5], _Th4_5)
                                end
                            end;
                            false -> case al_truthy(ScP) of
                                true -> case (not (BaseReg =:= 11)) of
                                    true ->
                                        _Th1_10 = St,
                                        _Th2_10 = xa_be_x64_load_op_gpr(OpVal, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_10),
                                        xa_be_x64_emit([73, BaseReg, Disp, 11], _Th2_10);
                                    false ->
                                        T0_6 = xa_be_x64_pick_gpr_temp([BaseReg]),
                                        Tmp1_6 = xa_be_x64_fr_tmp1(Fr),
                                        _Th1_11 = St,
                                        _Th2_11 = xa_be_x64_emit([3, 5, Tmp1_6, T0_6], _Th1_11),
                                        _Th3_6 = xa_be_x64_load_op_gpr(OpVal, T0_6, LocMap, Vmap, Fr, nil, DataMap, _Th2_11),
                                        _Th4_6 = xa_be_x64_emit([73, BaseReg, Disp, T0_6], _Th3_6),
                                        xa_be_x64_emit([2, T0_6, 5, Tmp1_6], _Th4_6)
                                end;
                                false -> case (Vg >= 0) of
                                    true -> xa_be_x64_emit([3, BaseReg, Disp, Vg], St);
                                    false ->
                                        Imm32 = xa_be_x64_const_i32_if_ok(OpVal, nil, DataMap),
                                        case (not (Imm32 =:= nil orelse Imm32 =:= [])) of
                                            true -> xa_be_x64_emit([142, BaseReg, Disp, Imm32], St);
                                            false -> case (not (BaseReg =:= 11)) of
                                                true -> _Th1_12 = St,
                                                _Th2_12 = xa_be_x64_load_op_gpr(OpVal, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_12),
                                                xa_be_x64_emit([3, BaseReg, Disp, 11], _Th2_12);
                                                false -> T0_7 = xa_be_x64_pick_gpr_temp([BaseReg]),
                                                Tmp1_7 = xa_be_x64_fr_tmp1(Fr),
                                                _Th1_13 = St,
                                                _Th2_13 = xa_be_x64_emit([3, 5, Tmp1_7, T0_7], _Th1_13),
                                                _Th3_7 = xa_be_x64_load_op_gpr(OpVal, T0_7, LocMap, Vmap, Fr, nil, DataMap, _Th2_13),
                                                _Th4_7 = xa_be_x64_emit([3, BaseReg, Disp, T0_7], _Th3_7),
                                                xa_be_x64_emit([2, T0_7, 5, Tmp1_7], _Th4_7)
                                            end
                                        end
                                end
                            end
                        end
                    end
                end
            end
        end
    end,
    case (al_truthy(ScP) andalso
        ((Ty =:= "b1") orelse
            (Ty =:= "i8") orelse
            (Ty =:= "i16") orelse
            (Ty =:= "i32") orelse
            (Ty =:= "f32") orelse
            (Ty =:= "f64"))) of
        true -> xa_be_x64_emit_sc_fence(Fr, St1);
        false -> St1
    end.

%% Lower l.store / l.store.vol / l.store.rel / l.store.sc using direct [base+disp32] or an address temp.
xa_be_x64_emit_store(Args, ScP, LocMap, Vmap, Fr, DataMap, St) ->
    HasTy = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
    Rem = case al_truthy(HasTy) of
        true -> al_cdr(Args);
        false -> Args
    end,
    OpBase = al_nth(0, Rem),
    OpOff = al_nth(1, Rem),
    OpVal = al_nth(2, Rem),
    Mty = al_str(case al_truthy(HasTy) of
    true -> xa_air_v_op_arg1(al_car(Args));
    false -> case (xa_air_v_op_tag(OpVal) =:= var) of
        true -> case al_null(xa_air_ra_vmap_get(Vmap, xa_air_v_op_arg1(OpVal))) of
            true -> "i64";
            false -> "val"
        end;
        false -> "i64"
    end
end),
    BVarP = (xa_air_v_op_tag(OpBase) =:= var),
    BXloc = case al_truthy(BVarP) of
        true -> xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpBase), LocMap, Vmap, Fr);
        false -> nil
    end,
    Bg = case al_truthy(BVarP) of
        true -> xa_be_x64_op_gpr_id(BXloc);
        false -> -1
    end,
    OffImmP = case (xa_air_v_op_tag(OpOff) =:= 'imm-i') of
        true ->
            xa_be_x64_i32_fits(xa_air_v_op_arg1(OpOff));
        false -> nil
    end,
    OVarP = (xa_air_v_op_tag(OpOff) =:= var),
    Og = case al_truthy(OVarP) of
        true -> xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpOff), LocMap, Vmap, Fr));
        false -> -1
    end,
    VVarP = (xa_air_v_op_tag(OpVal) =:= var),
    VXloc = case al_truthy(VVarP) of
        true -> xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpVal), LocMap, Vmap, Fr);
        false -> nil
    end,
    Vg = case al_truthy(VVarP) of
        true -> xa_be_x64_op_gpr_id(VXloc);
        false -> -1
    end,
    case ((Bg >= 0) andalso al_truthy(OffImmP)) of
        true -> xa_be_x64_store_to_mem(Mty, Bg, xa_air_v_op_arg1(OpOff), OpVal, ScP, LocMap, Vmap, Fr, DataMap, St);
        false -> case ((not al_truthy(ScP)) andalso
            (Mty =:= "i8") andalso
            (al_truthy(xa_be_x64_sib_regs_ok_p(Bg, Og)) orelse al_truthy(xa_be_x64_sib_regs_ok_p(Og, Bg)))) of
            true -> SwapBo = (not al_truthy(xa_be_x64_sib_regs_ok_p(Bg, Og))),
            Sb = case al_truthy(SwapBo) of
                true -> Og;
                false -> Bg
            end,
            Si = case al_truthy(SwapBo) of
                true -> Bg;
                false -> Og
            end,
            case (Vg >= 0) of
                true -> xa_be_x64_emit([41, Sb, Si, Vg], St);
                false ->
                    _Th1 = St,
                    _Th2 = xa_be_x64_load_op_gpr(OpVal, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1),
                    xa_be_x64_emit([41, Sb, Si, 11], _Th2)
            end;
            false -> case ((not al_truthy(ScP)) andalso
                al_truthy(xa_be_x64_w64_p(Mty)) andalso
                (al_truthy(xa_be_x64_sib_regs_ok_p(Bg, Og)) orelse al_truthy(xa_be_x64_sib_regs_ok_p(Og, Bg)))) of
                true -> SwapBo_1 = (not al_truthy(xa_be_x64_sib_regs_ok_p(Bg, Og))),
                Sb_1 = case al_truthy(SwapBo_1) of
                    true -> Og;
                    false -> Bg
                end,
                Si_1 = case al_truthy(SwapBo_1) of
                    true -> Bg;
                    false -> Og
                end,
                case (Vg >= 0) of
                    true -> xa_be_x64_emit([188, Sb_1, Si_1, Vg], St);
                    false ->
                        _Th1_1 = St,
                        _Th2_1 = xa_be_x64_load_op_gpr(OpVal, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_1),
                        xa_be_x64_emit([188, Sb_1, Si_1, 11], _Th2_1)
                end;
                false -> case ((not al_truthy(ScP)) andalso
                    (not (Mty =:= "b1")) andalso
                    ((Vg >= 0) orelse
                        (al_truthy(xa_be_x64_w64_p(Mty)) andalso
                            (not al_null(xa_be_x64_const_i32_if_ok(OpVal, nil, DataMap)))))) of
                    true -> Disp = case al_truthy(OffImmP) of
                        true -> xa_air_v_op_arg1(OpOff);
                        false -> 0
                    end,
                    St1 = case al_truthy(OffImmP) of
                        true -> xa_be_x64_load_op_gpr(OpBase, 11, LocMap, Vmap, Fr, nil, DataMap, St);
                        false -> xa_be_x64_emit_addr_add(11, OpBase, OpOff, LocMap, Vmap, Fr, DataMap, St)
                    end,
                    xa_be_x64_store_to_mem(Mty, 11, Disp, OpVal, nil, LocMap, Vmap, Fr, DataMap, St1);
                    false -> Areg = xa_be_x64_pick_gpr_temp(
                        case (Vg >= 0) of
                            true -> [Vg];
                            false -> nil
                        end
                    ),
                    Tmp0 = xa_be_x64_fr_tmp0(Fr),
                    Disp_1 = case al_truthy(OffImmP) of
                        true -> xa_air_v_op_arg1(OpOff);
                        false -> 0
                    end,
                    St0 = xa_be_x64_emit([3, 5, Tmp0, Areg], St),
                    St1_1 = case al_truthy(OffImmP) of
                        true -> xa_be_x64_load_op_gpr(OpBase, Areg, LocMap, Vmap, Fr, nil, DataMap, St0);
                        false -> xa_be_x64_emit_addr_add(Areg, OpBase, OpOff, LocMap, Vmap, Fr, DataMap, St0)
                    end,
                    _Th1_2 = St1_1,
                    _Th2_2 = xa_be_x64_store_to_mem(Mty, Areg, Disp_1, OpVal, ScP, LocMap, Vmap, Fr, DataMap, _Th1_2),
                    xa_be_x64_emit([2, Areg, 5, Tmp0], _Th2_2)
                end
            end
        end
    end.

%% Compute indexed byte address `base + idx * scale + disp` into areg without clobbering live vregs.
xa_be_x64_emit_idx_addr_clean(Areg, OpBase, OpIdx, OpSc, OpDisp, LocMap, Vmap, Fr, DataMap, St) ->
    BVarP = (xa_air_v_op_tag(OpBase) =:= var),
    Bg = case al_truthy(BVarP) of
        true -> xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpBase), LocMap, Vmap, Fr));
        false -> -1
    end,
    ScVarP = ((not (OpSc =:= nil orelse OpSc =:= [])) andalso (xa_air_v_op_tag(OpSc) =:= var)),
    Sg = case al_truthy(ScVarP) of
        true -> xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpSc), LocMap, Vmap, Fr));
        false -> -1
    end,
    DispVarP = ((not (OpDisp =:= nil orelse OpDisp =:= [])) andalso (xa_air_v_op_tag(OpDisp) =:= var)),
    Dg = case al_truthy(DispVarP) of
        true -> xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpDisp), LocMap, Vmap, Fr));
        false -> -1
    end,
    ScImmP = ((not (OpSc =:= nil orelse OpSc =:= [])) andalso (xa_air_v_op_tag(OpSc) =:= 'imm-i')),
    ScVal = case (OpSc =:= nil orelse OpSc =:= []) of
        true -> 8;
        false -> case al_truthy(ScImmP) of
            true -> xa_air_v_op_arg1(OpSc);
            false -> -1
        end
    end,
    DispImmOk = case (OpDisp =:= nil orelse OpDisp =:= []) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (xa_air_v_op_tag(OpDisp) =:= 'imm-i') of
                true ->
                    xa_be_x64_i32_fits(xa_air_v_op_arg1(OpDisp));
                false -> nil
            end
    end,
    DispVal = case (OpDisp =:= nil orelse OpDisp =:= []) of
        true -> 0;
        false -> case al_truthy(DispImmOk) of
            true -> xa_air_v_op_arg1(OpDisp);
            false -> 0
        end
    end,
    Forb0 = case (Bg >= 0) of
        true -> [Areg, Bg];
        false -> [Areg]
    end,
    Forb1 = case (Sg >= 0) of
        true -> al_cons(Sg, Forb0);
        false -> Forb0
    end,
    Forb = case (Dg >= 0) of
        true -> al_cons(Dg, Forb1);
        false -> Forb1
    end,
    T0 = xa_be_x64_pick_gpr_temp(Forb),
    Tmp1 = xa_be_x64_fr_tmp1(Fr),
    St0 = xa_be_x64_emit([3, 5, Tmp1, T0], St),
    St1 = xa_be_x64_load_op_gpr(OpIdx, T0, LocMap, Vmap, Fr, nil, DataMap, St0),
    St2 = case (ScVal =:= 1) of
        true -> St1;
        false -> case (ScVal =:= 2) of
            true -> xa_be_x64_emit([34, T0, 1], St1);
            false -> case (ScVal =:= 4) of
                true -> xa_be_x64_emit([34, T0, 2], St1);
                false -> case (ScVal =:= 8) of
                    true -> xa_be_x64_emit([34, T0, 3], St1);
                    false -> case ((ScVal >= 0) andalso al_truthy(xa_be_x64_i32_fits(ScVal))) of
                        true -> xa_be_x64_emit([77, T0, T0, ScVal], St1);
                        false -> _Th1 = St1,
                        _Th2 = xa_be_x64_load_op_gpr(OpSc, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1),
                        xa_be_x64_emit([37, T0, 11], _Th2)
                    end
                end
            end
        end
    end,
    St3 = case ((not (OpDisp =:= nil orelse OpDisp =:= [])) andalso (not al_truthy(DispImmOk))) of
        true ->
            _Th1_1 = St2,
            _Th2_1 = xa_be_x64_load_op_gpr(OpDisp, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_1),
            xa_be_x64_emit([23, T0, 11], _Th2_1);
        false -> St2
    end,
    St4 = begin
        _Th1_2 = St3,
        _Th2_2 = xa_be_x64_load_op_gpr(OpBase, Areg, LocMap, Vmap, Fr, nil, DataMap, _Th1_2),
        xa_be_x64_emit([23, Areg, T0], _Th2_2)
    end,
    St5 = case (al_truthy(DispImmOk) andalso (not (DispVal =:= 0))) of
        true -> xa_be_x64_emit([11, Areg, DispVal], St4);
        false -> St4
    end,
    xa_be_x64_emit([2, T0, 5, Tmp1], St5).

%% Extract an optional disp32 displacement for x86-64 SIB addressing, or nil if dynamic/out-of-range.
xa_be_x64_sib_disp_val(OpDisp) ->
    case (OpDisp =:= nil orelse OpDisp =:= []) of
        true -> 0;
        false -> case ((xa_air_v_op_tag(OpDisp) =:= 'imm-i') andalso
            al_truthy(xa_be_x64_i32_fits(xa_air_v_op_arg1(OpDisp)))) of
            true -> xa_air_v_op_arg1(OpDisp);
            false -> nil
        end
    end.

%% Extract an immediate index scale factor (default 8 when omitted), or -1 if dynamic.
xa_be_x64_imm_scale(OpSc) ->
    case (OpSc =:= nil orelse OpSc =:= []) of
        true -> 8;
        false -> case (xa_air_v_op_tag(OpSc) =:= 'imm-i') of
            true -> xa_air_v_op_arg1(OpSc);
            false -> -1
        end
    end.

%% Verify base/index GPRs are valid for direct x86-64 SIB encoding (rejecting r11 scratch and an rsp index).
xa_be_x64_sib_regs_ok_p(Bg, Ig) ->
    ((Bg >= 0) andalso
        (not (Bg =:= 11)) andalso
        (Ig >= 0) andalso
        (not (Ig =:= 11)) andalso
        (not (Ig =:= 4))).

%% Whether an immediate index scale has a register-only address form in xa-be-x64-emit-lea-scaled.
xa_be_x64_lea_scale_p(Sc) ->
    ((Sc =:= 1) orelse (Sc =:= 2) orelse (Sc =:= 4) orelse (Sc =:= 8) orelse (Sc =:= 16)).

%% r11 = bg + ig * sc for register-resident base and index (one lea-sib; scale 16 doubles the index first), so an
%% indexed f64/f32 access needs no saved temporary.
xa_be_x64_emit_lea_scaled(Bg, Ig, Sc, St) ->
    case (Sc =:= 16) of
        true -> _Th1 = St,
        _Th2 = xa_be_x64_emit([148, 11, Ig, Ig, 0, 0], _Th1),
        xa_be_x64_emit([148, 11, Bg, 11, 3, 0], _Th2);
        false -> xa_be_x64_emit(
            [
                148,
                11,
                Bg,
                Ig,
                case (Sc =:= 1) of
                    true -> 0;
                    false -> case (Sc =:= 2) of
                        true -> 1;
                        false -> case (Sc =:= 4) of
                            true -> 2;
                            false -> 3
                        end
                    end
                end,
                0
            ],
            St
        )
    end.

%% Lower indexed l.loadx using direct x86-64 SIB loads (scales 1/4/8) when legal, else clean address calc.
xa_be_x64_emit_loadx_ex(DstXloc, Args, Dty, ZextP, LocMap, Vmap, Fr, DataMap, St) ->
    HasTy = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
    Mty = al_str(case al_truthy(HasTy) of
    true -> xa_air_v_op_arg1(al_car(Args));
    false -> Dty
end),
    Rem = case al_truthy(HasTy) of
        true -> al_cdr(Args);
        false -> Args
    end,
    OpBase = al_nth(0, Rem),
    OpIdx = al_nth(1, Rem),
    Nrem = xa_list_len(Rem),
    OpSc = case (Nrem >= 3) of
        true -> al_nth(2, Rem);
        false -> nil
    end,
    OpDisp = case (Nrem >= 4) of
        true -> al_nth(3, Rem);
        false -> nil
    end,
    Dg = xa_be_x64_op_gpr_id(DstXloc),
    Bg = case (xa_air_v_op_tag(OpBase) =:= var) of
        true -> xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpBase), LocMap, Vmap, Fr));
        false -> -1
    end,
    Ig = case (xa_air_v_op_tag(OpIdx) =:= var) of
        true -> xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpIdx), LocMap, Vmap, Fr));
        false -> -1
    end,
    ScVal = xa_be_x64_imm_scale(OpSc),
    DispVal = xa_be_x64_sib_disp_val(OpDisp),
    SibBoth = xa_be_x64_sib_regs_ok_p(Bg, Ig),
    SibLoadIdx = ((not al_truthy(SibBoth)) andalso (Bg >= 0) andalso (not (Bg =:= 11)) andalso (Ig < 0)),
    SibLoadBase = ((not al_truthy(SibBoth)) andalso
        (Bg < 0) andalso
        (Ig >= 0) andalso
        (not (Ig =:= 11)) andalso
        (not ((Ig band 7) =:= 4))),
    SibOk = case (not (DispVal =:= nil orelse DispVal =:= [])) of
        true ->
            case SibBoth of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case SibLoadIdx of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> SibLoadBase end
            end;
        false -> nil
    end,
    SibB = case al_truthy(SibLoadBase) of
        true -> 11;
        false -> Bg
    end,
    SibI = case al_truthy(SibLoadIdx) of
        true -> 11;
        false -> Ig
    end,
    case (al_truthy(SibOk) andalso
        (ScVal =:= 8) andalso
        ((Mty =:= "i64") orelse (Mty =:= "val") orelse (Mty =:= "ptr"))) of
        true -> Rd = case (Dg >= 0) of
            true -> Dg;
            false -> 11
        end,
        St0 = case al_truthy(SibLoadIdx) of
            true -> xa_be_x64_load_op_gpr(OpIdx, 11, LocMap, Vmap, Fr, nil, DataMap, St);
            false -> case al_truthy(SibLoadBase) of
                true -> xa_be_x64_load_op_gpr(OpBase, 11, LocMap, Vmap, Fr, nil, DataMap, St);
                false -> St
            end
        end,
        _Th1 = St0,
        _Th2 = xa_be_x64_emit(
            case (DispVal =:= 0) of
                true -> [44, Rd, SibB, SibI];
                false -> [44, Rd, SibB, SibI, DispVal]
            end,
            _Th1
        ),
        xa_be_x64_store_gpr(DstXloc, Rd, _Th2);
        false -> case (al_truthy(SibOk) andalso (ScVal =:= 1) andalso al_truthy(xa_be_x64_w64_p(Mty))) of
            true -> Rd_1 = case (Dg >= 0) of
                true -> Dg;
                false -> 11
            end,
            St0_1 = case al_truthy(SibLoadIdx) of
                true -> xa_be_x64_load_op_gpr(OpIdx, 11, LocMap, Vmap, Fr, nil, DataMap, St);
                false -> case al_truthy(SibLoadBase) of
                    true -> xa_be_x64_load_op_gpr(OpBase, 11, LocMap, Vmap, Fr, nil, DataMap, St);
                    false -> St
                end
            end,
            _Th1_1 = St0_1,
            _Th2_1 = xa_be_x64_emit(
                case (DispVal =:= 0) of
                    true -> [187, Rd_1, SibB, SibI];
                    false -> [187, Rd_1, SibB, SibI, DispVal]
                end,
                _Th1_1
            ),
            xa_be_x64_store_gpr(DstXloc, Rd_1, _Th2_1);
            false -> case (al_truthy(SibOk) andalso (ScVal =:= 4) andalso (Mty =:= "i32")) of
                true -> Rd_2 = case (Dg >= 0) of
                    true -> Dg;
                    false -> 11
                end,
                Opc = case al_truthy(ZextP) of
                    true -> 42;
                    false -> 120
                end,
                St0_2 = case al_truthy(SibLoadIdx) of
                    true -> xa_be_x64_load_op_gpr(OpIdx, 11, LocMap, Vmap, Fr, nil, DataMap, St);
                    false -> case al_truthy(SibLoadBase) of
                        true -> xa_be_x64_load_op_gpr(OpBase, 11, LocMap, Vmap, Fr, nil, DataMap, St);
                        false -> St
                    end
                end,
                _Th1_2 = St0_2,
                _Th2_2 = xa_be_x64_emit(
                    case (DispVal =:= 0) of
                        true -> [Opc, Rd_2, SibB, SibI];
                        false -> [Opc, Rd_2, SibB, SibI, DispVal]
                    end,
                    _Th1_2
                ),
                xa_be_x64_store_gpr(DstXloc, Rd_2, _Th2_2);
                false -> case (al_truthy(SibOk) andalso
                    (ScVal =:= 1) andalso
                    ((Mty =:= "i32") orelse (al_truthy(ZextP) andalso (Mty =:= "i16")))) of
                    true -> Rd_3 = case (Dg >= 0) of
                        true -> Dg;
                        false -> 11
                    end,
                    Opc_1 = case (Mty =:= "i16") of
                        true -> 246;
                        false -> 247
                    end,
                    St0_3 = case al_truthy(SibLoadIdx) of
                        true -> xa_be_x64_load_op_gpr(OpIdx, 11, LocMap, Vmap, Fr, nil, DataMap, St);
                        false -> case al_truthy(SibLoadBase) of
                            true -> xa_be_x64_load_op_gpr(OpBase, 11, LocMap, Vmap, Fr, nil, DataMap, St);
                            false -> St
                        end
                    end,
                    St1 = xa_be_x64_emit(
                        case (DispVal =:= 0) of
                            true -> [Opc_1, Rd_3, SibB, SibI];
                            false -> [Opc_1, Rd_3, SibB, SibI, DispVal]
                        end,
                        St0_3
                    ),
                    St2 = case al_truthy(ZextP) of
                        true -> St1;
                        false -> xa_be_x64_wrap_reg_width(Rd_3, "i32", true, St1)
                    end,
                    xa_be_x64_store_gpr(DstXloc, Rd_3, St2);
                    false -> case (al_truthy(SibOk) andalso (ScVal =:= 1) andalso (Mty =:= "i8")) of
                        true -> Rd_4 = case (Dg >= 0) of
                            true -> Dg;
                            false -> 11
                        end,
                        St0_4 = case al_truthy(SibLoadIdx) of
                            true -> xa_be_x64_load_op_gpr(OpIdx, 11, LocMap, Vmap, Fr, nil, DataMap, St);
                            false -> case al_truthy(SibLoadBase) of
                                true -> xa_be_x64_load_op_gpr(OpBase, 11, LocMap, Vmap, Fr, nil, DataMap, St);
                                false -> St
                            end
                        end,
                        case al_truthy(ZextP) of
                            true ->
                                _Th1_3 = St0_4,
                                _Th2_3 = xa_be_x64_emit(
                                    case (DispVal =:= 0) of
                                        true -> [40, Rd_4, SibB, SibI];
                                        false -> [40, Rd_4, SibB, SibI, DispVal]
                                    end,
                                    _Th1_3
                                ),
                                xa_be_x64_store_gpr(DstXloc, Rd_4, _Th2_3);
                            false ->
                                _Th1_4 = St0_4,
                                _Th2_4 = xa_be_x64_emit(
                                    case (DispVal =:= 0) of
                                        true -> [40, Rd_4, SibB, SibI];
                                        false -> [40, Rd_4, SibB, SibI, DispVal]
                                    end,
                                    _Th1_4
                                ),
                                _Th3 = xa_be_x64_wrap_reg_width(Rd_4, "i8", true, _Th2_4),
                                xa_be_x64_store_gpr(DstXloc, Rd_4, _Th3)
                        end;
                        false -> case (al_truthy(SibOk) andalso (ScVal =:= 1) andalso (Mty =:= "b1") andalso (Dg >= 0)) of
                            true -> St0_5 = case al_truthy(SibLoadIdx) of
                                true -> xa_be_x64_load_op_gpr(OpIdx, 11, LocMap, Vmap, Fr, nil, DataMap, St);
                                false -> case al_truthy(SibLoadBase) of
                                    true -> xa_be_x64_load_op_gpr(OpBase, 11, LocMap, Vmap, Fr, nil, DataMap, St);
                                    false -> St
                                end
                            end,
                            _Th1_5 = St0_5,
                            _Th2_5 = xa_be_x64_emit(
                                case (DispVal =:= 0) of
                                    true -> [40, Dg, SibB, SibI];
                                    false -> [40, Dg, SibB, SibI, DispVal]
                                end,
                                _Th1_5
                            ),
                            _Th3_1 = xa_be_x64_emit([28, Dg, Dg], _Th2_5),
                            _Th4 = xa_be_x64_emit([140, "ne", Dg], _Th3_1),
                            xa_be_x64_emit([141, Dg], _Th4);
                            false -> case (((Mty =:= "f64") orelse (Mty =:= "f32")) andalso
                                al_truthy(SibBoth) andalso
                                (not (DispVal =:= nil orelse DispVal =:= [])) andalso
                                (xa_be_x64_op_xmm_id(DstXloc) >= 0) andalso
                                ((ScVal =:= 1) orelse (ScVal =:= 2) orelse (ScVal =:= 4) orelse (ScVal =:= 8))) of
                                true -> xa_be_x64_emit(
                                    [
                                        case (Mty =:= "f64") of
                                            true -> 196;
                                            false -> 197
                                        end,
                                        xa_be_x64_op_xmm_id(DstXloc),
                                        Bg,
                                        Ig,
                                        DispVal,
                                        case (ScVal =:= 1) of
                                            true -> 0;
                                            false -> case (ScVal =:= 2) of
                                                true -> 1;
                                                false -> case (ScVal =:= 4) of
                                                    true -> 2;
                                                    false -> 3
                                                end
                                            end
                                        end
                                    ],
                                    St
                                );
                                false -> case (((Mty =:= "f64") orelse (Mty =:= "f32")) andalso
                                    al_truthy(SibBoth) andalso
                                    (not (DispVal =:= nil orelse DispVal =:= [])) andalso
                                    al_truthy(xa_be_x64_lea_scale_p(ScVal))) of
                                    true -> xa_be_x64_load_from_mem(DstXloc, Mty, 11, DispVal, Fr, xa_be_x64_emit_lea_scaled(Bg, Ig, ScVal, St));
                                    false -> UseT0 = ((Dg < 0) andalso (not (Mty =:= "f64")) andalso (not (Mty =:= "f32"))),
                                    Areg = case al_truthy(UseT0) of
                                        true -> xa_be_x64_pick_gpr_temp(nil);
                                        false -> 11
                                    end,
                                    Tmp0 = xa_be_x64_fr_tmp0(Fr),
                                    St0_6 = case al_truthy(UseT0) of
                                        true -> xa_be_x64_emit([3, 5, Tmp0, Areg], St);
                                        false -> St
                                    end,
                                    Lsh = case (ScVal =:= 1) of
                                        true -> 0;
                                        false -> case (ScVal =:= 2) of
                                            true -> 1;
                                            false -> case (ScVal =:= 4) of
                                                true -> 2;
                                                false -> case (ScVal =:= 8) of
                                                    true -> 3;
                                                    false -> -1
                                                end
                                            end
                                        end
                                    end,
                                    St1_1 = case ((not al_truthy(UseT0)) andalso
                                        al_truthy(SibBoth) andalso
                                        (not (DispVal =:= nil orelse DispVal =:= [])) andalso
                                        (Lsh >= 0)) of
                                        true -> xa_be_x64_emit([148, 11, Bg, Ig, Lsh, DispVal], St0_6);
                                        false -> xa_be_x64_emit_idx_addr_clean(Areg, OpBase, OpIdx, OpSc, OpDisp, LocMap, Vmap, Fr, DataMap, St0_6)
                                    end,
                                    St2_1 = case (al_truthy(ZextP) andalso (Mty =:= "i8")) of
                                        true -> Rd_5 = case (Dg >= 0) of
                                            true -> Dg;
                                            false -> 11
                                        end,
                                        _Th1_6 = St1_1,
                                        _Th2_6 = xa_be_x64_emit([38, Rd_5, Areg, 0], _Th1_6),
                                        xa_be_x64_store_gpr(DstXloc, Rd_5, _Th2_6);
                                        false -> case (al_truthy(ZextP) andalso (Mty =:= "i32")) of
                                            true -> Rd_6 = case (Dg >= 0) of
                                                true -> Dg;
                                                false -> 11
                                            end,
                                            _Th1_7 = St1_1,
                                            _Th2_7 = xa_be_x64_emit([135, Rd_6, Areg, 0], _Th1_7),
                                            xa_be_x64_store_gpr(DstXloc, Rd_6, _Th2_7);
                                            false -> case (Mty =:= "i16") of
                                                true -> xa_be_x64_load_i16_safe(DstXloc, Areg, 0, ZextP, Fr, St1_1);
                                                false -> xa_be_x64_load_from_mem(DstXloc, Mty, Areg, 0, Fr, St1_1)
                                            end
                                        end
                                    end,
                                    case al_truthy(UseT0) of
                                        true -> xa_be_x64_emit([2, Areg, 5, Tmp0], St2_1);
                                        false -> St2_1
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Lower indexed `l.loadx` without forced zero-extension via `xa-be-x64-emit-loadx-ex`.
xa_be_x64_emit_loadx(DstXloc, Args, Dty, LocMap, Vmap, Fr, DataMap, St) ->
    xa_be_x64_emit_loadx_ex(DstXloc, Args, Dty, nil, LocMap, Vmap, Fr, DataMap, St).

%% Lower indexed l.storex using direct x86-64 SIB stores (scales 1/4/8) when legal, else clean address calc.
xa_be_x64_emit_storex(Args, Valtbl, LocMap, Vmap, Fr, DataMap, St) ->
    HasTy = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
    Rem = case al_truthy(HasTy) of
        true -> al_cdr(Args);
        false -> Args
    end,
    OpBase = al_nth(0, Rem),
    OpIdx = al_nth(1, Rem),
    Nrem = xa_list_len(Rem),
    OpVal = al_car(lists:reverse(Rem)),
    Vty = xa_air_v_op_type(OpVal, Valtbl),
    Mty = al_str(case al_truthy(HasTy) of
    true -> xa_air_v_op_arg1(al_car(Args));
    false -> case (not (Vty =:= nil orelse Vty =:= [])) of
        true -> Vty;
        false -> "i64"
    end
end),
    OpSc = case (Nrem >= 4) of
        true -> al_nth(2, Rem);
        false -> nil
    end,
    OpDisp = case (Nrem >= 5) of
        true -> al_nth(3, Rem);
        false -> nil
    end,
    VVarP = (xa_air_v_op_tag(OpVal) =:= var),
    VXloc = case al_truthy(VVarP) of
        true -> xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpVal), LocMap, Vmap, Fr);
        false -> nil
    end,
    Vg = case al_truthy(VVarP) of
        true -> xa_be_x64_op_gpr_id(VXloc);
        false -> -1
    end,
    Bg = case (xa_air_v_op_tag(OpBase) =:= var) of
        true -> xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpBase), LocMap, Vmap, Fr));
        false -> -1
    end,
    Ig = case (xa_air_v_op_tag(OpIdx) =:= var) of
        true -> xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpIdx), LocMap, Vmap, Fr));
        false -> -1
    end,
    ScVal = xa_be_x64_imm_scale(OpSc),
    DispVal = xa_be_x64_sib_disp_val(OpDisp),
    SibBoth = xa_be_x64_sib_regs_ok_p(Bg, Ig),
    SibLoadIdx = ((not al_truthy(SibBoth)) andalso
        (Bg >= 0) andalso
        (not (Bg =:= 11)) andalso
        (Ig < 0) andalso
        (Vg >= 0) andalso
        (not (Vg =:= 11))),
    SibLoadBase = ((not al_truthy(SibBoth)) andalso
        (Bg < 0) andalso
        (Ig >= 0) andalso
        (not (Ig =:= 11)) andalso
        (not ((Ig band 7) =:= 4)) andalso
        (Vg >= 0) andalso
        (not (Vg =:= 11))),
    SibOk = case (not (DispVal =:= nil orelse DispVal =:= [])) of
        true ->
            case SibBoth of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case SibLoadIdx of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> SibLoadBase end
            end;
        false -> nil
    end,
    SibOp = case (al_truthy(SibOk) andalso
        (ScVal =:= 8) andalso
        ((Mty =:= "i64") orelse (Mty =:= "val") orelse (Mty =:= "ptr"))) of
        true -> 45;
        false -> case (al_truthy(SibOk) andalso (ScVal =:= 1) andalso al_truthy(xa_be_x64_w64_p(Mty))) of
            true -> 188;
            false -> case (al_truthy(SibOk) andalso (ScVal =:= 4) andalso (Mty =:= "i32")) of
                true -> 43;
                false -> case (al_truthy(SibOk) andalso (ScVal =:= 1) andalso (Mty =:= "i32")) of
                    true -> 248;
                    false -> case (al_truthy(SibOk) andalso (ScVal =:= 1) andalso (Mty =:= "i8")) of
                        true -> 41;
                        false -> 0
                    end
                end
            end
        end
    end,
    case (SibOp > 0) of
        true -> case al_truthy(SibLoadIdx) of
            true -> _Th1 = St,
            _Th2 = xa_be_x64_load_op_gpr(OpIdx, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1),
            xa_be_x64_emit(
                case (DispVal =:= 0) of
                    true -> [SibOp, Bg, 11, Vg];
                    false -> [SibOp, Bg, 11, Vg, DispVal]
                end,
                _Th2
            );
            false -> case al_truthy(SibLoadBase) of
                true -> _Th1_1 = St,
                _Th2_1 = xa_be_x64_load_op_gpr(OpBase, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_1),
                xa_be_x64_emit(
                    case (DispVal =:= 0) of
                        true -> [SibOp, 11, Ig, Vg];
                        false -> [SibOp, 11, Ig, Vg, DispVal]
                    end,
                    _Th2_1
                );
                false -> case (Vg >= 0) of
                    true -> xa_be_x64_emit(
                        case (DispVal =:= 0) of
                            true -> [SibOp, Bg, Ig, Vg];
                            false -> [SibOp, Bg, Ig, Vg, DispVal]
                        end,
                        St
                    );
                    false -> _Th1_2 = St,
                    _Th2_2 = xa_be_x64_load_op_gpr(OpVal, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_2),
                    xa_be_x64_emit(
                        case (DispVal =:= 0) of
                            true -> [SibOp, Bg, Ig, 11];
                            false -> [SibOp, Bg, Ig, 11, DispVal]
                        end,
                        _Th2_2
                    )
                end
            end
        end;
        false -> case (((Mty =:= "f64") orelse (Mty =:= "f32")) andalso
            al_truthy(VVarP) andalso
            (xa_be_x64_op_xmm_id(VXloc) >= 0) andalso
            al_truthy(SibBoth) andalso
            (not (DispVal =:= nil orelse DispVal =:= [])) andalso
            al_truthy(xa_be_x64_lea_scale_p(ScVal))) of
            true -> xa_be_x64_store_to_mem(
                Mty,
                11,
                DispVal,
                OpVal,
                nil,
                LocMap,
                Vmap,
                Fr,
                DataMap,
                xa_be_x64_emit_lea_scaled(Bg, Ig, ScVal, St)
            );
            false -> case (((Mty =:= "f64") orelse (Mty =:= "f32")) andalso
                al_truthy(VVarP) andalso
                (xa_be_x64_op_xmm_id(VXloc) >= 0)) of
                true -> _Th1_3 = St,
                _Th2_3 = xa_be_x64_emit_idx_addr_clean(11, OpBase, OpIdx, OpSc, OpDisp, LocMap, Vmap, Fr, DataMap, _Th1_3),
                xa_be_x64_store_to_mem(Mty, 11, 0, OpVal, nil, LocMap, Vmap, Fr, DataMap, _Th2_3);
                false -> case ((Vg >= 0) andalso
                    (not (Vg =:= 11)) andalso
                    al_truthy(SibBoth) andalso
                    (not (DispVal =:= nil orelse DispVal =:= [])) andalso
                    al_truthy(xa_be_x64_lea_scale_p(ScVal)) andalso
                    ((Mty =:= "i64") orelse
                        (Mty =:= "val") orelse
                        (Mty =:= "ptr") orelse
                        (Mty =:= "i32") orelse
                        (Mty =:= "i16"))) of
                    true -> xa_be_x64_store_to_mem(
                        Mty,
                        11,
                        DispVal,
                        OpVal,
                        nil,
                        LocMap,
                        Vmap,
                        Fr,
                        DataMap,
                        xa_be_x64_emit_lea_scaled(Bg, Ig, ScVal, St)
                    );
                    false -> Areg = xa_be_x64_pick_gpr_temp(
                        case (Vg >= 0) of
                            true -> [Vg];
                            false -> nil
                        end
                    ),
                    Tmp0 = xa_be_x64_fr_tmp0(Fr),
                    _Th1_4 = St,
                    _Th2_4 = xa_be_x64_emit([3, 5, Tmp0, Areg], _Th1_4),
                    _Th3 = xa_be_x64_emit_idx_addr_clean(Areg, OpBase, OpIdx, OpSc, OpDisp, LocMap, Vmap, Fr, DataMap, _Th2_4),
                    _Th4 = xa_be_x64_store_to_mem(Mty, Areg, 0, OpVal, nil, LocMap, Vmap, Fr, DataMap, _Th3),
                    xa_be_x64_emit([2, Areg, 5, Tmp0], _Th4)
                end
            end
        end
    end.

%% Lower l.store.wb: store the value, fast-skip fixnums/nil and nursery-only writes with no
%% active arena, and call rt_rem_slot only for old-gen or arena-active heap pointer writes.
xa_be_x64_emit_store_wb(Args, LocMap, Vmap, Fr, DataMap, St) ->
    HasTy = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')),
    Rem = case al_truthy(HasTy) of
        true -> al_cdr(Args);
        false -> Args
    end,
    OpBase = al_nth(0, Rem),
    OpOff = al_nth(1, Rem),
    OpVal = al_nth(2, Rem),
    VVarP = (xa_air_v_op_tag(OpVal) =:= var),
    Vg = case al_truthy(VVarP) of
        true -> xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpVal), LocMap, Vmap, Fr));
        false -> -1
    end,
    Tmp0 = xa_be_x64_fr_tmp0(Fr),
    LskipR = xa_be_x64_new_lbl(".Lwbs_", St),
    Lskip = al_car(LskipR),
    LcallR = xa_be_x64_new_lbl(".Lwbc_", al_cdr(LskipR)),
    Lcall = al_car(LcallR),
    St0 = al_cdr(LcallR),
    St1 = case (Vg =:= 7) of
        true ->
            _Th1 = St0,
            _Th2 = xa_be_x64_emit([3, 5, Tmp0, 7], _Th1),
            _Th3 = xa_be_x64_emit_addr_add(7, OpBase, OpOff, LocMap, Vmap, Fr, DataMap, _Th2),
            xa_be_x64_emit([2, 6, 5, Tmp0], _Th3);
        false ->
            _Th1_1 = St0,
            _Th2_1 = xa_be_x64_emit_addr_add(7, OpBase, OpOff, LocMap, Vmap, Fr, DataMap, _Th1_1),
            xa_be_x64_load_op_gpr(OpVal, 6, LocMap, Vmap, Fr, nil, DataMap, _Th2_1)
    end,
    _Th1_2 = St1,
    _Th2_2 = xa_be_x64_emit([3, 7, 0, 6], _Th1_2),
    _Th3_1 = xa_be_x64_emit([1, 0, 6], _Th2_2),
    _Th4 = xa_be_x64_emit([31, 0, 7], _Th3_1),
    _Th5 = xa_be_x64_emit([5, "e", Lskip], _Th4),
    _Th6 = xa_be_x64_emit([10, 0, 7], _Th5),
    _Th7 = xa_be_x64_emit([5, "e", Lskip], _Th6),
    _Th8 = xa_be_x64_emit([70, 10, 16], _Th7),
    _Th9 = xa_be_x64_emit([1, 11, 7], _Th8),
    _Th10 = xa_be_x64_emit([24, 11, 10], _Th9),
    _Th11 = xa_be_x64_emit([70, 10, 32], _Th10),
    _Th12 = xa_be_x64_emit([22, 11, 10], _Th11),
    _Th13 = xa_be_x64_emit([5, "ae", Lcall], _Th12),
    _Th14 = xa_be_x64_emit([70, 10, 65496], _Th13),
    _Th15 = xa_be_x64_emit([28, 10, 10], _Th14),
    _Th16 = xa_be_x64_emit([5, "ne", Lcall], _Th15),
    _Th17 = xa_be_x64_emit([0, Lskip], _Th16),
    _Th18 = xa_be_x64_emit_cold([0, Lcall], _Th17),
    _Th19 = xa_be_x64_emit_cold([9, "rt_rem_slot"], _Th18),
    xa_be_x64_emit_cold([7, Lskip], _Th19).

%% Indexes the RA cold-safepoint save plan by linear instruction position.
xa_be_x64_save_plan_map(Plan, M) ->
    case (Plan =:= nil orelse Plan =:= []) of
        true -> M;
        false -> xa_be_x64_save_plan_map(al_cdr(Plan), al_put(M, al_car(al_car(Plan)), al_cdr(al_car(Plan))))
    end.

%% Save pairs `((reg save-loc rk) ...)` the RA planned for the cold safepoint at linear position `ipos`, or nil.
xa_be_x64_csp_saves(Ctx, Ipos) ->
    case (al_len(Ctx) > 11) of
        true -> maps:get(Ipos, al_at(Ctx, 11), nil);
        false -> nil
    end.

%% Highest raw save slot index in the pairs of one save-plan position, at least `mx`.
xa_be_x64_pairs_max_raw(Pairs, Mx) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> Mx;
        false -> case al_truthy(xa_air_ra_raw_slot_p(al_nth(1, al_car(Pairs)))) of
            true -> xa_be_x64_pairs_max_raw(al_cdr(Pairs), xa_be_x64_max2(Mx, al_nth(1, al_nth(1, al_car(Pairs)))));
            false -> xa_be_x64_pairs_max_raw(al_cdr(Pairs), Mx)
        end
    end.

%% Highest raw save slot index of a cold-safepoint save plan, at least `mx` (the frame must lay those slots out).
xa_be_x64_plan_max_raw(Plan, Mx) ->
    case (Plan =:= nil orelse Plan =:= []) of
        true -> Mx;
        false -> xa_be_x64_plan_max_raw(al_cdr(Plan), xa_be_x64_pairs_max_raw(al_cdr(al_car(Plan)), Mx))
    end.

%% Emit, on the cold path before the slow call's argument setup, the stores of every register a cold safepoint must
%% preserve into its save slot (GPRs by mov, FP values by movsd).
xa_be_x64_emit_csp_saves_cold(Saves, Fr, St) ->
    xa_be_x64_emit_csp_saves_in(true, Saves, Fr, St).

%% Emit, on the cold path right after the slow call, the reloads of the saved registers; each GC save slot is then
%% reset to nil so no stale root outlives the call.
xa_be_x64_emit_csp_restores_cold(Saves, Fr, St) ->
    xa_be_x64_emit_csp_restores_in(true, Saves, Fr, St).

%% Emit `ins` onto the out-of-line cold stream when `cold-p`, else inline.
xa_be_x64_emit_in(ColdP, Ins, St) ->
    case al_truthy(ColdP) of
        true -> xa_be_x64_emit_cold(Ins, St);
        false -> xa_be_x64_emit(Ins, St)
    end.

%% Emit the save-slot stores of a cold safepoint's live caller-saved registers (GPRs by mov, FP values by movsd), on
%% the cold stream when `cold-p` (an `l.alloc` slow path) or inline (a call that is itself in a cold block).
xa_be_x64_emit_csp_saves_in(ColdP, Saves, Fr, St) ->
    case (Saves =:= nil orelse Saves =:= []) of
        true -> St;
        false ->
            Sv = al_car(Saves),
            Rx = xa_be_x64_resolve_loc(al_nth(0, Sv), Fr),
            Sx = xa_be_x64_resolve_loc(al_nth(1, Sv), Fr),
            xa_be_x64_emit_csp_saves_in(
                ColdP,
                al_cdr(Saves),
                Fr,
                xa_be_x64_emit_in(
                    ColdP,
                    case (al_car(Rx) =:= xmm) of
                        true -> [96, 5, al_cdr(Sx), al_cdr(Rx)];
                        false -> [3, 5, al_cdr(Sx), al_cdr(Rx)]
                    end,
                    St
                )
            )
    end.

%% Emit the reloads of a cold safepoint's saved registers after its call, resetting each GC save slot to nil so no
%% stale root outlives the call; cold stream or inline as in `xa-be-x64-emit-csp-saves-in`.
xa_be_x64_emit_csp_restores_in(ColdP, Saves, Fr, St) ->
    case (Saves =:= nil orelse Saves =:= []) of
        true -> St;
        false ->
            Sv = al_car(Saves),
            Rx = xa_be_x64_resolve_loc(al_nth(0, Sv), Fr),
            Sx = xa_be_x64_resolve_loc(al_nth(1, Sv), Fr),
            St1 = xa_be_x64_emit_in(
                ColdP,
                case (al_car(Rx) =:= xmm) of
                    true -> [95, al_cdr(Rx), 5, al_cdr(Sx)];
                    false -> [2, al_cdr(Rx), 5, al_cdr(Sx)]
                end,
                St
            ),
            xa_be_x64_emit_csp_restores_in(
                ColdP,
                al_cdr(Saves),
                Fr,
                case al_truthy(xa_air_ra_gc_slot_p(al_nth(1, Sv))) of
                    true -> xa_be_x64_emit_in(ColdP, [142, 5, al_cdr(Sx), 7], St1);
                    false -> St1
                end
            )
    end.

%% Lower a `c` op (`call*`). A call in a cold block is a cold safepoint: the caller-saved registers live across it
%% (the RA save plan at `ipos`) are stored before its argument setup and reloaded after its results are received.
xa_be_x64_lower_inst_op_c(Ins, Ipos, AirFn, Ctx, St, Opstr, C0, C2, Args, Dsts, DataMap, LocMap, Vmap, Fr, Valtbl, HasD0, D0, D0Ty, D0Xloc) ->
    Saves = xa_be_x64_csp_saves(Ctx, Ipos),
    St0 = xa_be_x64_emit_csp_saves_in(nil, Saves, Fr, St),
    xa_be_x64_emit_csp_restores_in(
        nil,
        Saves,
        Fr,
        case (((Opstr =:= "call") orelse (Opstr =:= "call.u")) andalso
            (not al_null(xa_air_int_abi_attr(Ins)))) of
            true -> xa_be_x64_lower_abi_call(Ins, Ctx, St0, Args, Dsts, DataMap, LocMap, Vmap, Fr, Valtbl);
            false -> xa_be_x64_lower_call_op(Ins, Ctx, St0, Opstr, Args, Dsts, DataMap, LocMap, Vmap, Fr, Valtbl)
        end
    ).

%% Store a newly allocated object's 64-bit header word at `[r-dst + 0]`, using an immediate store when it fits in i32.
xa_be_x64_emit_alloc_hdr(RDst, Hdr, St) ->
    case al_truthy(xa_be_x64_i32_fits(Hdr)) of
        true -> xa_be_x64_emit([142, RDst, 0, Hdr], St);
        false ->
            _Th1 = St,
            _Th2 = xa_be_x64_emit([4, 11, Hdr], _Th1),
            xa_be_x64_emit([3, RDst, 0, 11], _Th2)
    end.

%% Emit fast bump-pointer allocation (r12/r13) for constant 8B-aligned sizes, supporting
%% batched nursery checks (alloc-batch-total / alloc-batch-member) and cold rt_alloc fallback.
xa_be_x64_emit_alloc_const_fast(DstXloc, N, Ntot, Hdr, BatchMemberP, Saves, Fr, St) ->
    Dg = xa_be_x64_op_gpr_id(DstXloc),
    RDst = case (Dg >= 0) of
        true -> Dg;
        false -> 0
    end,
    case al_truthy(BatchMemberP) of
        true ->
            _Th1 = St,
            _Th2 = xa_be_x64_emit([1, RDst, 12], _Th1),
            _Th3 = xa_be_x64_emit([11, 12, N], _Th2),
            _Th4 = xa_be_x64_emit_alloc_hdr(RDst, Hdr, _Th3),
            xa_be_x64_store_gpr(DstXloc, RDst, _Th4);
        false ->
            LslowR = xa_be_x64_new_lbl(".Lalslow_", St),
            Lslow = al_car(LslowR),
            LdoneR = xa_be_x64_new_lbl(".Laldon_", al_cdr(LslowR)),
            Ldone = al_car(LdoneR),
            St0 = al_cdr(LdoneR),
            St1 = begin
                _Th1_1 = St0,
                _Th2_1 = xa_be_x64_emit([14, 11, 12, Ntot], _Th1_1),
                _Th3_1 = xa_be_x64_emit([22, 11, 13], _Th2_1),
                _Th4_1 = xa_be_x64_emit([5, "a", Lslow], _Th3_1),
                _Th5 = xa_be_x64_emit([1, RDst, 12], _Th4_1),
                xa_be_x64_emit(
                    case (Ntot =:= N) of
                        true -> [1, 12, 11];
                        false -> [11, 12, N]
                    end,
                    _Th5
                )
            end,
            St2 = begin
                _Th1_2 = St1,
                _Th2_2 = xa_be_x64_emit_cold([0, Lslow], _Th1_2),
                _Th3_2 = xa_be_x64_emit_csp_saves_cold(Saves, Fr, _Th2_2),
                _Th4_2 = xa_be_x64_emit_cold([4, 7, Ntot], _Th3_2),
                _Th5_1 = xa_be_x64_emit_cold([9, "rt_alloc"], _Th4_2),
                xa_be_x64_emit_csp_restores_cold(Saves, Fr, _Th5_1)
            end,
            St3 = case (Ntot > N) of
                true -> xa_be_x64_emit_cold([14, 12, 0, N], St2);
                false -> St2
            end,
            St4 = case (RDst =:= 0) of
                true -> St3;
                false -> xa_be_x64_emit_cold([1, RDst, 0], St3)
            end,
            St5 = begin
                _Th1_3 = St4,
                _Th2_3 = xa_be_x64_emit_cold([7, Ldone], _Th1_3),
                _Th3_3 = xa_be_x64_emit([0, Ldone], _Th2_3),
                xa_be_x64_emit_alloc_hdr(RDst, Hdr, _Th3_3)
            end,
            xa_be_x64_store_gpr(DstXloc, RDst, St5)
    end.

%% Lower l.alloc and l.alloc.fill: fast const bump path or dynamic size validation/alignment,
%% cold rt_alloc slow path, fill loop, and conditional old-gen/arena write-barrier recording.
xa_be_x64_emit_alloc(DstXloc, Args, Attrs, FillP, Valtbl, LocMap, Vmap, Fr, DataMap, Saves, St) ->
    OpSz = al_nth(0, Args),
    OpHdr = al_nth(1, Args),
    SzImmP = case (xa_air_v_op_tag(OpSz) =:= 'imm-i') of
        true ->
            xa_be_x64_i32_fits(xa_air_v_op_arg1(OpSz));
        false -> nil
    end,
    ImmRawSz = case al_truthy(SzImmP) of
        true -> xa_air_v_op_arg1(OpSz);
        false -> 0
    end,
    ImmOob = case al_truthy(SzImmP) of
        true ->
            ((ImmRawSz < 0) orelse (ImmRawSz > 536870912));
        false -> nil
    end,
    ImmEffSz = case (al_truthy(SzImmP) andalso (not al_truthy(ImmOob))) of
        true ->
            A = xa_be_x64_align_up(ImmRawSz, 8),
            case (A < 8) of
                true -> 8;
                false -> A
            end;
        false -> 0
    end,
    ConstFastP = case (not al_truthy(FillP)) of
        true ->
            case al_truthy(SzImmP) of
                true ->
                    ((not al_truthy(ImmOob)) andalso
                        (ImmRawSz > 0) andalso
                        (al_mod(ImmRawSz, 8) =:= 0) andalso
                        (xa_air_v_op_tag(OpHdr) =:= 'imm-i'));
                false -> nil
            end;
        false -> nil
    end,
    case al_truthy(ConstFastP) of
        true ->
            BatchMemberP = xa_be_x64_attr_flag_p(Attrs, "alloc-batch-member"),
            BtH = xa_air_v_get_attr(Attrs, "alloc-batch-total"),
            Ntot = case ((not (BtH =:= nil orelse BtH =:= [])) andalso
                is_number(al_cdr(BtH)) andalso
                (al_cdr(BtH) >= ImmEffSz) andalso
                (al_cdr(BtH) =< 32768)) of
                true -> al_cdr(BtH);
                false -> ImmEffSz
            end,
            xa_be_x64_emit_alloc_const_fast(
                DstXloc,
                ImmEffSz,
                Ntot,
                xa_air_v_op_arg1(OpHdr),
                BatchMemberP,
                Saves,
                Fr,
                St
            );
        false ->
            OpFill = case al_truthy(FillP) of
                true -> al_nth(2, Args);
                false -> nil
            end,
            ValFillP = case al_truthy(FillP) of
                true ->
                    begin
                        Ft = xa_air_v_op_tag(OpFill),
                        case (Ft =:= var) of
                            true ->
                                Fty = xa_air_v_op_type(OpFill, Valtbl),
                                ((Fty =:= nil orelse Fty =:= []) orelse (al_str(Fty) =:= "val"));
                            false ->
                                ((Ft =:= 'imm-nil') orelse
                                    (Ft =:= 'imm-t') orelse
                                    (Ft =:= 'imm-sym') orelse
                                    (Ft =:= 'imm-str') orelse
                                    (Ft =:= 'imm-data') orelse
                                    (Ft =:= 'imm-quote'))
                        end
                    end;
                false -> nil
            end,
            LslowR = xa_be_x64_new_lbl(".Lalslow_", St),
            Lslow = al_car(LslowR),
            LdoneR = xa_be_x64_new_lbl(".Laldon_", al_cdr(LslowR)),
            Ldone = al_car(LdoneR),
            St0 = al_cdr(LdoneR),
            Tmp0 = xa_be_x64_fr_tmp0(Fr),
            Tmp1 = xa_be_x64_fr_tmp1(Fr),
            Tmp2 = xa_be_x64_fr_tmp2(Fr),
            Tmp3 = xa_be_x64_fr_tmp3(Fr),
            FillStageOff = xa_be_x64_stage_slot_off(Fr, 0),
            FillSlot = case al_truthy(ValFillP) of
                true -> FillStageOff;
                false -> Tmp2
            end,
            St1 = begin
                _Th1 = St0,
                _Th2 = xa_be_x64_load_op_gpr(OpSz, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1),
                _Th3 = xa_be_x64_emit([3, 5, Tmp0, 11], _Th2),
                _Th4 = xa_be_x64_load_op_gpr(OpHdr, 11, LocMap, Vmap, Fr, nil, DataMap, _Th3),
                xa_be_x64_emit([3, 5, Tmp1, 11], _Th4)
            end,
            St2a = case al_truthy(FillP) of
                true ->
                    _Th1_1 = St1,
                    _Th2_1 = xa_be_x64_load_op_gpr(OpFill, 11, LocMap, Vmap, Fr, ValFillP, DataMap, _Th1_1),
                    xa_be_x64_emit([3, 5, FillSlot, 11], _Th2_1);
                false -> St1
            end,
            St2 = begin
                _Th1_2 = St2a,
                _Th2_2 = xa_be_x64_emit([2, 0, 5, Tmp0], _Th1_2),
                xa_be_x64_emit([2, 1, 5, Tmp1], _Th2_2)
            end,
            St3 = case al_truthy(ImmOob) of
                true -> xa_be_x64_emit([7, Lslow], St2);
                false -> case al_truthy(SzImmP) of
                    true -> _Th1_3 = St2,
                    _Th2_3 = xa_be_x64_emit([4, 11, ImmEffSz], _Th1_3),
                    _Th3_1 = xa_be_x64_emit([3, 5, Tmp0, 11], _Th2_3),
                    xa_be_x64_emit([14, 11, 12, ImmEffSz], _Th3_1);
                    false -> LnzR = xa_be_x64_new_lbl(".Laln0_", St2),
                    Lnz = al_car(LnzR),
                    _Th1_4 = al_cdr(LnzR),
                    _Th2_4 = xa_be_x64_emit([10, 0, 536870912], _Th1_4),
                    _Th3_2 = xa_be_x64_emit([5, "a", Lslow], _Th2_4),
                    _Th4_1 = xa_be_x64_emit([10, 0, 0], _Th3_2),
                    _Th5 = xa_be_x64_emit([5, "g", Lnz], _Th4_1),
                    _Th6 = xa_be_x64_emit([4, 0, 8], _Th5),
                    _Th7 = xa_be_x64_emit([0, Lnz], _Th6),
                    _Th8 = xa_be_x64_emit([11, 0, 7], _Th7),
                    _Th9 = xa_be_x64_emit([31, 0, -8], _Th8),
                    _Th10 = xa_be_x64_emit([3, 5, Tmp0, 0], _Th9),
                    _Th11 = xa_be_x64_emit([1, 11, 12], _Th10),
                    xa_be_x64_emit([23, 11, 0], _Th11)
                end
            end,
            St4 = case al_truthy(ImmOob) of
                true -> St3;
                false ->
                    _Th1_5 = St3,
                    _Th2_5 = xa_be_x64_emit([22, 11, 13], _Th1_5),
                    _Th3_3 = xa_be_x64_emit([5, "a", Lslow], _Th2_5),
                    _Th4_2 = xa_be_x64_emit([1, 0, 12], _Th3_3),
                    _Th5_1 = xa_be_x64_emit([1, 12, 11], _Th4_2),
                    xa_be_x64_emit([3, 0, 0, 1], _Th5_1)
            end,
            St5 = begin
                _Th1_6 = St4,
                _Th2_6 = xa_be_x64_emit_cold([0, Lslow], _Th1_6),
                _Th3_4 = xa_be_x64_emit_csp_saves_cold(Saves, Fr, _Th2_6),
                _Th4_3 = xa_be_x64_emit_cold([2, 7, 5, Tmp0], _Th3_4),
                _Th5_2 = xa_be_x64_emit_cold([9, "rt_alloc"], _Th4_3),
                _Th6_1 = xa_be_x64_emit_csp_restores_cold(Saves, Fr, _Th5_2),
                _Th7_1 = xa_be_x64_emit_cold([2, 1, 5, Tmp1], _Th6_1),
                _Th8_1 = xa_be_x64_emit_cold([3, 0, 0, 1], _Th7_1),
                xa_be_x64_emit_cold([7, Ldone], _Th8_1)
            end,
            St6 = xa_be_x64_emit([0, Ldone], St5),
            case (not al_truthy(FillP)) of
                true -> xa_be_x64_store_gpr(DstXloc, 0, St6);
                false ->
                    xa_be_x64_emit_alloc_fill_post(
                        DstXloc,
                        OpHdr,
                        ValFillP,
                        Tmp0,
                        Tmp1,
                        Tmp2,
                        Tmp3,
                        FillSlot,
                        FillStageOff,
                        St6
                    )
            end
    end.

%% Fill the freshly-bumped object's body [rax+8 .. rax+size-8] from `fill-slot`, then (when fill is a heap val)
%% emit an rt_rem_slot write-barrier loop so an old-gen or arena-rooted allocation remains sound.
xa_be_x64_emit_alloc_fill_post(DstXloc, OpHdr, ValFillP, Tmp0, Tmp1, Tmp2, Tmp3, FillSlot, FillStageOff, St6) ->
    LloopR = xa_be_x64_new_lbl(".Lalfill_", St6),
    Lloop = al_car(LloopR),
    LfendR = xa_be_x64_new_lbl(".Lalfdn_", al_cdr(LloopR)),
    Lfend = al_car(LfendR),
    St7 = begin
        _Th1 = al_cdr(LfendR),
        _Th2 = xa_be_x64_emit([2, 1, 5, Tmp0], _Th1),
        _Th3 = xa_be_x64_emit([2, 2, 5, FillSlot], _Th2),
        _Th4 = xa_be_x64_emit([14, 8, 0, 8], _Th3),
        _Th5 = xa_be_x64_emit([1, 9, 0], _Th4),
        _Th6 = xa_be_x64_emit([23, 9, 1], _Th5),
        _Th7 = xa_be_x64_emit([0, Lloop], _Th6),
        _Th8 = xa_be_x64_emit([22, 8, 9], _Th7),
        _Th9 = xa_be_x64_emit([5, "ae", Lfend], _Th8),
        _Th10 = xa_be_x64_emit([3, 8, 0, 2], _Th9),
        _Th11 = xa_be_x64_emit([11, 8, 8], _Th10),
        _Th12 = xa_be_x64_emit([7, Lloop], _Th11),
        xa_be_x64_emit([0, Lfend], _Th12)
    end,
    case ((not al_truthy(ValFillP)) orelse
        ((xa_air_v_op_tag(OpHdr) =:= 'imm-i') andalso
            (not al_truthy(xa_air_v_hdr_kind_has_val_p(al_mod(xa_air_v_op_arg1(OpHdr), 256)))))) of
        true -> xa_be_x64_store_gpr(DstXloc, 0, St7);
        false -> xa_be_x64_emit_alloc_fill_wb(DstXloc, OpHdr, Tmp1, Tmp2, Tmp3, FillStageOff, St7)
    end.

%% When the fill value is a heap val and the allocation is old-gen (rt_alloc_large) or arena-rooted,
%% walk the filled slots emitting rt_rem_slot write barriers to keep remembered sets sound.
xa_be_x64_emit_alloc_fill_wb(DstXloc, OpHdr, Tmp1, Tmp2, Tmp3, FillStageOff, St7) ->
    LwbR = xa_be_x64_new_lbl(".Lalwb_", St7),
    Lwb = al_car(LwbR),
    LwbnR = xa_be_x64_new_lbl(".Lalwbn_", al_cdr(LwbR)),
    Lwbn = al_car(LwbnR),
    LwbdnR = xa_be_x64_new_lbl(".Lalwbdn_", al_cdr(LwbnR)),
    Lwbdn = al_car(LwbdnR),
    LskipR = xa_be_x64_new_lbl(".Lalwbsk_", al_cdr(LwbdnR)),
    Lskip = al_car(LskipR),
    WbStart = case ((xa_air_v_op_tag(OpHdr) =:= 'imm-i') andalso (al_mod(xa_air_v_op_arg1(OpHdr), 256) == 104)) of
        true -> 16;
        false -> 8
    end,
    St8 = begin
        _Th1 = al_cdr(LskipR),
        _Th2 = xa_be_x64_emit([1, 11, 2], _Th1),
        _Th3 = xa_be_x64_emit([31, 11, 7], _Th2),
        _Th4 = xa_be_x64_emit([5, "e", Lskip], _Th3),
        _Th5 = xa_be_x64_emit([10, 11, 7], _Th4),
        _Th6 = xa_be_x64_emit([5, "e", Lskip], _Th5),
        _Th7 = xa_be_x64_emit([70, 8, 16], _Th6),
        _Th8 = xa_be_x64_emit([1, 11, 0], _Th7),
        _Th9 = xa_be_x64_emit([24, 11, 8], _Th8),
        _Th10 = xa_be_x64_emit([70, 8, 32], _Th9),
        _Th11 = xa_be_x64_emit([22, 11, 8], _Th10),
        _Th12 = xa_be_x64_emit([5, "ae", Lwb], _Th11),
        _Th13 = xa_be_x64_emit([70, 11, 65496], _Th12),
        _Th14 = xa_be_x64_emit([28, 11, 11], _Th13),
        _Th15 = xa_be_x64_emit([5, "ne", Lwb], _Th14),
        _Th16 = xa_be_x64_emit([7, Lskip], _Th15),
        _Th17 = xa_be_x64_emit([0, Lwb], _Th16),
        _Th18 = xa_be_x64_emit([3, 5, Tmp1, 0], _Th17),
        _Th19 = xa_be_x64_emit([14, 8, 0, WbStart], _Th18),
        _Th20 = xa_be_x64_emit([3, 5, Tmp2, 8], _Th19),
        _Th21 = xa_be_x64_emit([3, 5, Tmp3, 9], _Th20),
        _Th22 = xa_be_x64_emit([0, Lwbn], _Th21),
        _Th23 = xa_be_x64_emit([2, 8, 5, Tmp2], _Th22),
        _Th24 = xa_be_x64_emit([2, 9, 5, Tmp3], _Th23),
        _Th25 = xa_be_x64_emit([22, 8, 9], _Th24),
        _Th26 = xa_be_x64_emit([5, "ae", Lwbdn], _Th25),
        _Th27 = xa_be_x64_emit([1, 7, 8], _Th26),
        _Th28 = xa_be_x64_emit([2, 6, 5, FillStageOff], _Th27),
        _Th29 = xa_be_x64_emit([9, "rt_rem_slot"], _Th28),
        _Th30 = xa_be_x64_emit([2, 8, 5, Tmp2], _Th29),
        _Th31 = xa_be_x64_emit([11, 8, 8], _Th30),
        _Th32 = xa_be_x64_emit([3, 5, Tmp2, 8], _Th31),
        _Th33 = xa_be_x64_emit([7, Lwbn], _Th32),
        _Th34 = xa_be_x64_emit([0, Lwbdn], _Th33),
        _Th35 = xa_be_x64_emit([2, 0, 5, Tmp1], _Th34),
        _Th36 = xa_be_x64_emit([0, Lskip], _Th35),
        _Th37 = xa_be_x64_emit([4, 11, 7], _Th36),
        xa_be_x64_emit([3, 5, FillStageOff, 11], _Th37)
    end,
    xa_be_x64_store_gpr(DstXloc, 0, St8).

%% Populate a newly allocated closure's captured environment slots via rt_rem_slot write barriers.
xa_be_x64_emit_fill_clo_env(Envs, Idx, Fr, St) ->
    case (Envs =:= nil orelse Envs =:= []) of
        true -> St;
        false ->
            CloOff = xa_be_x64_stage_slot_off(Fr, 0),
            EnvOff = xa_be_x64_stage_slot_off(Fr, al_wrap((Idx + 1))),
            SlotOff = al_wrap((36 + al_wrap((8 * Idx)))),
            xa_be_x64_emit_fill_clo_env(
                al_cdr(Envs),
                al_wrap((Idx + 1)),
                Fr,
                begin
                    _Th1 = St,
                    _Th2 = xa_be_x64_emit([2, 7, 5, CloOff], _Th1),
                    _Th3 = xa_be_x64_emit([14, 7, 7, SlotOff], _Th2),
                    _Th4 = xa_be_x64_emit([2, 6, 5, EnvOff], _Th3),
                    xa_be_x64_emit([9, "rt_rem_slot"], _Th4)
                end
            )
    end.

%% Store argument operands sequentially into GC-rooted staging slots before a safepoint call.
xa_be_x64_stage_args_loop(Args, Idx, BaseSlot, LocMap, Vmap, Fr, DataMap, St) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> St;
        false ->
            Off = xa_be_x64_gc_slot_off(al_wrap((BaseSlot + Idx))),
            xa_be_x64_stage_args_loop(
                al_cdr(Args),
                al_wrap((Idx + 1)),
                BaseSlot,
                LocMap,
                Vmap,
                Fr,
                DataMap,
                xa_be_x64_move_op_to_xloc(al_cons(mem, Off), al_car(Args), LocMap, Vmap, Fr, nil, DataMap, St)
            )
    end.

%% Stage arguments `a0..a{k-1}` in reverse GC-slot order so [argv_ptr + 8*j] is ascending!
xa_be_x64_stage_argv_loop(Args, J, Argc, Fr, LocMap, Vmap, DataMap, St) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> St;
        false ->
            Off = xa_be_x64_gc_slot_off(al_wrap((xa_be_x64_fr_stage_start(Fr) + al_wrap((al_wrap((Argc - 1)) - J))))),
            xa_be_x64_stage_argv_loop(
                al_cdr(Args),
                al_wrap((J + 1)),
                Argc,
                Fr,
                LocMap,
                Vmap,
                DataMap,
                xa_be_x64_move_op_to_xloc(al_cons(mem, Off), al_car(Args), LocMap, Vmap, Fr, nil, DataMap, St)
            )
    end.

%% Overwrite used GC staging slots with tagged nil (7) after a call so dead pointers are not retained.
xa_be_x64_scrub_stage_slots(Cnt, Fr, St) ->
    case (Cnt =< 0) of
        true -> St;
        false -> case (Cnt =:= 1) of
            true -> xa_be_x64_emit([142, 5, xa_be_x64_stage_slot_off(Fr, 0), 7], St);
            false -> St1 = xa_be_x64_emit([4, 11, 7], St),
            xa_be_x64_scrub_stage_slots_loop(0, Cnt, Fr, St1)
        end
    end.

%% Tail-recursive loop storing tagged nil (r11=7) into each staged GC slot.
xa_be_x64_scrub_stage_slots_loop(Idx, Cnt, Fr, St) ->
    case (Idx >= Cnt) of
        true -> St;
        false ->
            Off = xa_be_x64_stage_slot_off(Fr, Idx),
            xa_be_x64_scrub_stage_slots_loop(al_wrap((Idx + 1)), Cnt, Fr, xa_be_x64_emit([3, 5, Off, 11], St))
    end.

%% Lower h.clo.new: load static closure pointer (tag 4) when 0 captures, else stage captures,
%% allocate via rt_alloc_clo, fill env slots with write barriers, and scrub staging slots.
xa_be_x64_emit_clo_new(DstXloc, Args, FnLblMap, LocMap, Vmap, Fr, DataMap, St) ->
    Fname = xa_air_v_callee_name(Args),
    Envs = al_cdr(Args),
    Nenv = xa_list_len(Envs),
    case (Nenv =:= 0) of
        true ->
            Clbl = xa_be_x64_clo_lbl(Fname, FnLblMap),
            case (Clbl =:= nil orelse Clbl =:= []) of
                true -> error(("Unknown builtin closure: " ++ Fname));
                false ->
                    RD = case (xa_be_x64_op_gpr_id(DstXloc) >= 0) of
                        true -> xa_be_x64_op_gpr_id(DstXloc);
                        false -> 11
                    end,
                    _Th1 = St,
                    _Th2 = xa_be_x64_emit([15, RD, Clbl], _Th1),
                    _Th3 = xa_be_x64_emit([11, RD, 4], _Th2),
                    xa_be_x64_store_gpr(DstXloc, RD, _Th3)
            end;
        false ->
            Flbl = xa_be_x64_fn_lbl(Fname, FnLblMap),
            Fh = case (FnLblMap =:= nil orelse FnLblMap =:= []) of
                true -> nil;
                false -> maps:get(Fname, FnLblMap, nil)
            end,
            Arity = case (Fh =:= nil orelse Fh =:= []) of
                true -> 0;
                false -> al_nth(2, Fh)
            end,
            CloOff = xa_be_x64_stage_slot_off(Fr, 0),
            St1 = xa_be_x64_stage_args_loop(Envs, 1, xa_be_x64_fr_stage_start(Fr), LocMap, Vmap, Fr, DataMap, St),
            _Th1_2 = begin
                _Th1_1 = St1,
                _Th2_1 = xa_be_x64_emit([15, 7, Flbl], _Th1_1),
                _Th3_1 = xa_be_x64_emit([4, 6, Arity], _Th2_1),
                _Th4 = xa_be_x64_emit([4, 2, Nenv], _Th3_1),
                _Th5 = xa_be_x64_emit([4, 1, 7], _Th4),
                _Th6 = xa_be_x64_emit([9, "rt_alloc_clo"], _Th5),
                xa_be_x64_emit([3, 5, CloOff, 0], _Th6)
            end,
            _Th2_2 = xa_be_x64_emit_fill_clo_env(Envs, 0, Fr, _Th1_2),
            _Th3_2 = xa_be_x64_load_gpr(al_cons(mem, CloOff), 0, _Th2_2),
            _Th4_1 = xa_be_x64_scrub_stage_slots(al_wrap((1 + Nenv)), Fr, _Th3_2),
            xa_be_x64_store_gpr(DstXloc, 0, _Th4_1)
    end.

%% Direct fixed-arg call setup (a0..a5 -> rdi..r9, xmm0..xmm7, overflow -> gs:[512..])
xa_be_x64_split_call_args(Args, Gidx, Fidx, Eidx, Vmap, Valtbl, LocMap, RegPairs, ImmRegs, Extras) ->
    case (Args =:= nil orelse Args =:= []) of
        true ->
            case (Eidx > 1024) of
                true -> error(("x64 call extra-args overflow: max 1024 qwords, got " ++ al_str(Eidx)));
                false -> [lists:reverse(RegPairs), lists:reverse(ImmRegs), lists:reverse(Extras), Eidx]
            end;
        false ->
            Op = al_car(Args),
            Tag = xa_air_v_op_tag(Op),
            Oty = xa_air_v_op_type(Op, Valtbl),
            Rk = xa_air_ra_rep_kind(
                xa_air_ra_norm_rep(
                    case (Oty =:= nil orelse Oty =:= []) of
                        true -> "val";
                        false -> Oty
                    end
                )
            ),
            FpOrSimd = ((Rk =:= fp) orelse (Rk =:= simd)),
            SimdP = (Rk =:= simd),
            Targs = ["rdi", "rsi", "rdx", "rcx", "r8", "r9"],
            Tfp = ["xmm0", "xmm1", "xmm2", "xmm3", "xmm4", "xmm5", "xmm6", "xmm7"],
            case al_truthy(FpOrSimd) of
                true -> case al_truthy(xa_air_int_fp_arg_reg_p(nil, Fidx)) of
                    true -> DstReg = al_nth(Fidx, Tfp),
                    case (Tag =:= var) of
                        true ->
                            Loc0 = maps:get(xa_air_ra_vmap_get(Vmap, xa_air_v_op_arg1(Op)), LocMap, nil),
                            Loc = case (al_truthy(SimdP) andalso al_truthy(xa_air_ra_raw_slot_p(Loc0))) of
                                true -> ['simd-slot', al_nth(1, Loc0)];
                                false -> Loc0
                            end,
                            xa_be_x64_split_call_args(
                                al_cdr(Args),
                                Gidx,
                                al_wrap((Fidx + 1)),
                                Eidx,
                                Vmap,
                                Valtbl,
                                LocMap,
                                al_cons(al_cons(DstReg, Loc), RegPairs),
                                ImmRegs,
                                Extras
                            );
                        false ->
                            xa_be_x64_split_call_args(
                                al_cdr(Args),
                                Gidx,
                                al_wrap((Fidx + 1)),
                                Eidx,
                                Vmap,
                                Valtbl,
                                LocMap,
                                RegPairs,
                                al_cons(al_cons(DstReg, Op), ImmRegs),
                                Extras
                            )
                    end;
                    false -> case (not al_truthy(xa_be_x64_extra_arg_slot_ok_p(Eidx, Rk))) of
                        true -> error(("x64 call extra-args overflow at slot " ++ al_str(Eidx)));
                        false -> xa_be_x64_split_call_args(
                            al_cdr(Args),
                            Gidx,
                            al_wrap((Fidx + 1)),
                            al_wrap((Eidx + case al_truthy(SimdP) of
                                true -> 2;
                                false -> 1
                            end)),
                            Vmap,
                            Valtbl,
                            LocMap,
                            RegPairs,
                            ImmRegs,
                            al_cons([Eidx, Rk, Op], Extras)
                        )
                    end
                end;
                false -> case (Gidx < 6) of
                    true -> DstReg_1 = al_nth(Gidx, Targs),
                    case (Tag =:= var) of
                        true ->
                            Loc_1 = maps:get(xa_air_ra_vmap_get(Vmap, xa_air_v_op_arg1(Op)), LocMap, nil),
                            xa_be_x64_split_call_args(
                                al_cdr(Args),
                                al_wrap((Gidx + 1)),
                                Fidx,
                                Eidx,
                                Vmap,
                                Valtbl,
                                LocMap,
                                al_cons(al_cons(DstReg_1, Loc_1), RegPairs),
                                ImmRegs,
                                Extras
                            );
                        false ->
                            xa_be_x64_split_call_args(
                                al_cdr(Args),
                                al_wrap((Gidx + 1)),
                                Fidx,
                                Eidx,
                                Vmap,
                                Valtbl,
                                LocMap,
                                RegPairs,
                                al_cons(al_cons(DstReg_1, Op), ImmRegs),
                                Extras
                            )
                    end;
                    false -> case (not al_truthy(xa_be_x64_extra_arg_slot_ok_p(Eidx, gpr))) of
                        true -> error(("x64 call extra-args overflow at slot " ++ al_str(Eidx)));
                        false ->
                            xa_be_x64_split_call_args(
                                al_cdr(Args),
                                al_wrap((Gidx + 1)),
                                Fidx,
                                al_wrap((Eidx + 1)),
                                Vmap,
                                Valtbl,
                                LocMap,
                                RegPairs,
                                ImmRegs,
                                al_cons([Eidx, gpr, Op], Extras)
                            )
                    end
                end
            end
    end.

%% Spill >6 GPR / >8 XMM call arguments into gs:[512..] and publish the qword count in gs:[200].
xa_be_x64_store_extra_call_args(Extras, NQwords, LocMap, Vmap, Fr, DataMap, St) ->
    case (Extras =:= nil orelse Extras =:= []) of
        true -> St;
        false ->
            _Th1 = St,
            _Th2 = xa_be_x64_store_extra_call_args_loop(Extras, 0, 0, LocMap, Vmap, Fr, DataMap, _Th1),
            xa_be_x64_emit([150, 200, NQwords], _Th2)
    end.

%% Store each overflow call argument into its gs:[512 + 8*idx] slot without clobbering saved t0.
xa_be_x64_store_extra_call_args_loop(Extras, T0, Tmp0, LocMap, Vmap, Fr, DataMap, St) ->
    case (Extras =:= nil orelse Extras =:= []) of
        true -> St;
        false ->
            It = al_car(Extras),
            Eidx = al_nth(0, It),
            Rk = al_nth(1, It),
            _Chk = case al_truthy(xa_be_x64_extra_arg_slot_ok_p(Eidx, Rk)) of
                true -> nil;
                false -> error(("x64 call extra-args overflow at slot " ++ al_str(Eidx)))
            end,
            Op = al_nth(2, It),
            Off = al_wrap((512 + al_wrap((8 * Eidx)))),
            St1 = case (Rk =:= simd) of
                true -> Tx = xa_be_x64_pick_xmm_temp(nil),
                Tmp1 = xa_be_x64_fr_tmp1(Fr),
                _Th1 = St,
                _Th2 = xa_be_x64_emit([98, 5, Tmp1, Tx], _Th1),
                _Th3 = xa_be_x64_load_op_xmm(Op, Tx, LocMap, Vmap, Fr, DataMap, _Th2),
                _Th4 = xa_be_x64_emit([70, 11, 0], _Th3),
                _Th5 = xa_be_x64_emit([98, 11, Off, Tx], _Th4),
                xa_be_x64_emit([97, Tx, 5, Tmp1], _Th5);
                false -> case (Rk =:= fp) of
                    true -> VVarP = (xa_air_v_op_tag(Op) =:= var),
                    Vxloc = case al_truthy(VVarP) of
                        true -> xa_be_x64_vreg_loc(xa_air_v_op_arg1(Op), LocMap, Vmap, Fr);
                        false -> nil
                    end,
                    Vx = case al_truthy(VVarP) of
                        true -> xa_be_x64_op_xmm_id(Vxloc);
                        false -> -1
                    end,
                    case (Vx >= 0) of
                        true ->
                            _Th1_1 = St,
                            _Th2_1 = xa_be_x64_emit([80, 11, Vx], _Th1_1),
                            xa_be_x64_emit([71, Off, 11], _Th2_1);
                        false ->
                            _Th1_2 = St,
                            _Th2_2 = xa_be_x64_load_op_gpr(Op, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_2),
                            xa_be_x64_emit([71, Off, 11], _Th2_2)
                    end;
                    false -> VVarP_1 = (xa_air_v_op_tag(Op) =:= var),
                    Vg = case al_truthy(VVarP_1) of
                        true -> xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(Op), LocMap, Vmap, Fr));
                        false -> -1
                    end,
                    case (Vg >= 0) of
                        true -> xa_be_x64_emit([71, Off, Vg], St);
                        false ->
                            Imm32 = xa_be_x64_const_i32_if_ok(Op, nil, DataMap),
                            case (not (Imm32 =:= nil orelse Imm32 =:= [])) of
                                true -> xa_be_x64_emit([150, Off, Imm32], St);
                                false ->
                                    _Th1_3 = St,
                                    _Th2_3 = xa_be_x64_load_op_gpr(Op, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1_3),
                                    xa_be_x64_emit([71, Off, 11], _Th2_3)
                            end
                    end
                end
            end,
            xa_be_x64_store_extra_call_args_loop(al_cdr(Extras), T0, Tmp0, LocMap, Vmap, Fr, DataMap, St1)
    end.

%% Materialize immediate GPR and XMM call arguments after register-to-register parcopies complete.
xa_be_x64_load_imm_call_args(ImmRegs, LocMap, Vmap, Fr, DataMap, St) ->
    case (ImmRegs =:= nil orelse ImmRegs =:= []) of
        true -> St;
        false ->
            It = al_car(ImmRegs),
            Rname = al_car(It),
            Op = al_cdr(It),
            Gid = xa_be_x64_gpr_id(Rname),
            case (Gid >= 0) of
                true ->
                    xa_be_x64_load_imm_call_args(
                        al_cdr(ImmRegs),
                        LocMap,
                        Vmap,
                        Fr,
                        DataMap,
                        xa_be_x64_load_const_reg(Op, Gid, nil, DataMap, St)
                    );
                false ->
                    Xid = xa_be_x64_xmm_id(Rname),
                    xa_be_x64_load_imm_call_args(
                        al_cdr(ImmRegs),
                        LocMap,
                        Vmap,
                        Fr,
                        DataMap,
                        xa_be_x64_load_op_xmm(Op, Xid, LocMap, Vmap, Fr, DataMap, St)
                    )
            end
    end.

%% Set up all arguments for a fixed-arity direct call: overflow args to gs:[512..],
%% cycle-free register parcopy into rdi..r9 / xmm0..xmm7, then immediate loads.
xa_be_x64_emit_fixed_args_setup(Args, ExtraPairs, Valtbl, LocMap, Vmap, Fr, DataMap, St) ->
    Sp = xa_be_x64_split_call_args(Args, 0, 0, 0, Vmap, Valtbl, LocMap, nil, nil, nil),
    RegPairs = xa_append_fast(al_nth(0, Sp), ExtraPairs),
    ImmRegs = al_nth(1, Sp),
    Extras = al_nth(2, Sp),
    NQwords = al_nth(3, Sp),
    St1 = xa_be_x64_store_extra_call_args(Extras, NQwords, LocMap, Vmap, Fr, DataMap, St),
    Movs = case (RegPairs =:= nil orelse RegPairs =:= []) of
        true -> nil;
        false -> xa_be_x64_resolve_parcopy_fr(RegPairs, Fr)
    end,
    case ((is_list(Movs) andalso Movs =/= []) andalso (al_car(Movs) =:= err)) of
        true -> error(("Call parcopy error: " ++ al_nth(1, Movs)));
        false ->
            _Th1 = St1,
            _Th2 = xa_be_x64_emit_parcopy_movs(Movs, Fr, _Th1),
            xa_be_x64_load_imm_call_args(ImmRegs, LocMap, Vmap, Fr, DataMap, _Th2)
    end.

%% Receive 1 or multiple return values into dsts
%% Map multi-value return index 0..3 to its x86-64 return GPR (rax, rdx, rcx, r8).
xa_be_x64_mv_reg_for_idx(I) ->
    case I of
        0 -> "rax";
        1 -> "rdx";
        2 -> "rcx";
        3 -> "r8";
        _ -> nil
    end.

%% Fill live excess multi-value destination slots with tagged nil when a callee returned a single value.
xa_be_x64_emit_recv_fill_nil_xlocs(Xlocs, Lives, St) ->
    case ((Xlocs =:= nil orelse Xlocs =:= []) orelse (Lives =:= nil orelse Lives =:= [])) of
        true -> St;
        false ->
            xa_be_x64_emit_recv_fill_nil_xlocs(
                al_cdr(Xlocs),
                al_cdr(Lives),
                case al_truthy(al_car(Lives)) of
                    true -> xa_be_x64_store_const_xloc(al_car(Xlocs), ['imm-nil'], nil, nil, St);
                    false -> St
                end
            )
    end.

%% Build parallel-copy pairs moving secondary return values (rdx, rcx, r8) into live destinations.
xa_be_x64_mv_build_parcopy_123(RawLocs, Lives, Idx, Acc) ->
    case ((RawLocs =:= nil orelse RawLocs =:= []) orelse
        (Lives =:= nil orelse Lives =:= []) orelse
        (Idx >= 4)) of
        true -> lists:reverse(Acc);
        false -> case al_truthy(al_car(Lives)) of
            true -> xa_be_x64_mv_build_parcopy_123(
                al_cdr(RawLocs),
                al_cdr(Lives),
                al_wrap((Idx + 1)),
                al_cons(al_cons(al_car(RawLocs), xa_be_x64_mv_reg_for_idx(Idx)), Acc)
            );
            false -> xa_be_x64_mv_build_parcopy_123(al_cdr(RawLocs), al_cdr(Lives), al_wrap((Idx + 1)), Acc)
        end
    end.

%% Bounds-check multi-value return index >=4 against the 4-qword thread-context mv-roots area (TC 232..263).
xa_be_x64_mv_off_ok_p(Idx) ->
    (al_wrap((232 + al_wrap((8 * al_wrap((Idx - 4)))))) < 264).

%% Verify FP/SIMD return count fits within the 8 XMM return registers (xmm0..xmm7).
xa_be_x64_fp_ret_count_ok_p(N) ->
    (N =< 8).

%% Receive multi-value return slots 4..7 from gs:[232..256], clamping missing values to nil via mv-count.
xa_be_x64_emit_recv_mv_extra_4plus(Xlocs, Lives, Idx, Fr, St) ->
    case ((Xlocs =:= nil orelse Xlocs =:= []) orelse (Lives =:= nil orelse Lives =:= [])) of
        true -> St;
        false -> case (not al_truthy(xa_be_x64_mv_off_ok_p(Idx))) of
            true -> error(("x64 MV recv overflow: mv-roots max 4 qwords (TC 232..263), got idx " ++ al_str(Idx)));
            false -> case (not al_truthy(al_car(Lives))) of
                true -> xa_be_x64_emit_recv_mv_extra_4plus(al_cdr(Xlocs), al_cdr(Lives), al_wrap((Idx + 1)), Fr, St);
                false -> Xloc = al_car(Xlocs),
                Tmp1 = xa_be_x64_fr_tmp1(Fr),
                GsOff = al_wrap((232 + al_wrap((8 * al_wrap((Idx - 4)))))),
                LnilR = xa_be_x64_new_lbl(".Lmv4n_", St),
                Lnil = al_car(LnilR),
                LdoneR = xa_be_x64_new_lbl(".Lmv4d_", al_cdr(LnilR)),
                Ldone = al_car(LdoneR),
                St1 = begin
                    _Th1 = al_cdr(LdoneR),
                    _Th2 = xa_be_x64_emit([2, 11, 5, Tmp1], _Th1),
                    _Th3 = xa_be_x64_emit([10, 11, Idx], _Th2),
                    xa_be_x64_emit([5, "le", Lnil], _Th3)
                end,
                St2 = case (al_car(Xloc) =:= gpr) of
                    true -> xa_be_x64_emit([70, al_cdr(Xloc), GsOff], St1);
                    false ->
                        _Th1_1 = St1,
                        _Th2_1 = xa_be_x64_emit([70, 11, GsOff], _Th1_1),
                        xa_be_x64_store_gpr(Xloc, 11, _Th2_1)
                end,
                St3 = begin
                    _Th1_2 = St2,
                    _Th2_2 = xa_be_x64_emit([7, Ldone], _Th1_2),
                    _Th3_1 = xa_be_x64_emit([0, Lnil], _Th2_2),
                    _Th4 = xa_be_x64_store_const_xloc(Xloc, ['imm-nil'], nil, nil, _Th3_1),
                    xa_be_x64_emit([0, Ldone], _Th4)
                end,
                xa_be_x64_emit_recv_mv_extra_4plus(al_cdr(Xlocs), al_cdr(Lives), al_wrap((Idx + 1)), Fr, St3)
            end
        end
    end.

%% Advance past the first n elements of a list (used to slice return destinations 4+).
xa_be_x64_drop_first_n(Xs, N) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (N =< 0)) of
        true -> Xs;
        false -> xa_be_x64_drop_first_n(al_cdr(Xs), al_wrap((N - 1)))
    end.

%% Cycle-free multi-value GPR receiver (shared by call return & catch handler entry!):
%% Expects raw RA locations (`ra-locs`), resolved x64 locations (`xlocs`), and `live-flags` (len >= 2).
xa_be_x64_emit_mv_gpr_recv_core(RaLocs, Xlocs, LiveFlags, Fr, SkipClearMarkerP, St) ->
    N = xa_list_len(Xlocs),
    LsngR = xa_be_x64_new_lbl(".Lmvsng_", St),
    Lsng = al_car(LsngR),
    LdoneR = xa_be_x64_new_lbl(".Lmvdon_", al_cdr(LsngR)),
    Ldone = al_car(LdoneR),
    Xloc0 = al_car(Xlocs),
    Live0 = al_car(LiveFlags),
    Tmp0 = xa_be_x64_fr_tmp0(Fr),
    Tmp1 = xa_be_x64_fr_tmp1(Fr),
    Pairs123 = xa_be_x64_mv_build_parcopy_123(al_cdr(RaLocs), al_cdr(LiveFlags), 1, nil),
    Movs123 = case (Pairs123 =:= nil orelse Pairs123 =:= []) of
        true -> nil;
        false -> xa_air_ra_resolve_parcopy(Pairs123, "r11")
    end,
    St0 = al_cdr(LdoneR),
    St1 = begin
        _Th1 = St0,
        _Th2 = xa_be_x64_emit([70, 11, 224], _Th1),
        _Th3 = xa_be_x64_emit([22, 11, 4], _Th2),
        _Th4 = xa_be_x64_emit([5, "ne", Lsng], _Th3),
        _Th5 = xa_be_x64_emit([3, 5, Tmp0, 0], _Th4),
        _Th6 = xa_be_x64_emit([70, 11, 216], _Th5),
        _Th7 = xa_be_x64_emit([3, 5, Tmp1, 11], _Th6),
        _Th8 = xa_be_x64_emit([4, 0, 7], _Th7),
        _Th9 = xa_be_x64_emit([10, 11, 1], _Th8),
        xa_be_x64_emit([76, "le", 2, 0], _Th9)
    end,
    St2 = case (N >= 3) of
        true ->
            _Th1_1 = St1,
            _Th2_1 = xa_be_x64_emit([10, 11, 2], _Th1_1),
            xa_be_x64_emit([76, "le", 1, 0], _Th2_1);
        false -> St1
    end,
    St3 = case (N >= 4) of
        true ->
            _Th1_2 = St2,
            _Th2_2 = xa_be_x64_emit([10, 11, 3], _Th1_2),
            xa_be_x64_emit([76, "le", 8, 0], _Th2_2);
        false -> St2
    end,
    St4 = case ((is_list(Movs123) andalso Movs123 =/= []) andalso (al_car(Movs123) =:= err)) of
        true -> error(("MV recv parcopy error: " ++ al_nth(1, Movs123)));
        false -> xa_be_x64_emit_parcopy_movs(Movs123, Fr, St3)
    end,
    Rest4 = xa_be_x64_drop_first_n(Xlocs, 4),
    Rest4L = xa_be_x64_drop_first_n(LiveFlags, 4),
    St4b = xa_be_x64_emit_recv_mv_extra_4plus(Rest4, Rest4L, 4, Fr, St4),
    St4c = case al_truthy(Live0) of
        true ->
            _Th1_3 = St4b,
            _Th2_3 = xa_be_x64_emit([2, 11, 5, Tmp0], _Th1_3),
            xa_be_x64_store_gpr(Xloc0, 11, _Th2_3);
        false -> St4b
    end,
    St4d = begin
        _Th1_4 = St4c,
        _Th2_4 = xa_be_x64_emit([7, Ldone], _Th1_4),
        xa_be_x64_emit([0, Lsng], _Th2_4)
    end,
    St4e = case al_truthy(Live0) of
        true -> xa_be_x64_store_gpr(Xloc0, 0, St4d);
        false -> St4d
    end,
    St5 = begin
        _Th1_5 = St4e,
        _Th2_5 = xa_be_x64_emit_recv_fill_nil_xlocs(al_cdr(Xlocs), al_cdr(LiveFlags), _Th1_5),
        xa_be_x64_emit([0, Ldone], _Th2_5)
    end,
    case al_truthy(SkipClearMarkerP) of
        true -> St5;
        false ->
            _Th1_6 = St5,
            _Th2_6 = xa_be_x64_emit([4, 11, 0], _Th1_6),
            xa_be_x64_emit([71, 224, 11], _Th2_6)
    end.

%% Check whether a named AIR vreg has a live RA interval (used to skip storing dead results).
xa_be_x64_vname_live_p(Vname, Vmap, LiveM) ->
    Vid = xa_air_ra_vmap_get(Vmap, Vname),
    case (not (Vid =:= nil orelse Vid =:= [])) of
        true ->
            xa_be_x64_live_vid_p(LiveM, Vid);
        false -> nil
    end.

%% Partition call return destinations into GPR return lanes and xmm0..xmm7 FP/SIMD parcopy pairs.
xa_be_x64_split_recv_dsts(Dsts, LocMap, Vmap, Fr, Fidx, GprRa, GprXl, GprLive, FpPairs) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> [lists:reverse(GprRa), lists:reverse(GprXl), lists:reverse(GprLive), lists:reverse(FpPairs)];
        false ->
            D = al_car(Dsts),
            Dname = xa_air_v_dst_name(D),
            Dty = xa_air_v_dst_type(D),
            Rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(Dty)),
            FpOrSimd = ((Rk =:= fp) orelse (Rk =:= simd)),
            Vid = xa_air_ra_vmap_get(Vmap, Dname),
            LiveP = xa_be_x64_live_vid_p(xa_be_x64_fr_live_m(Fr), Vid),
            Loc0 = maps:get(Vid, LocMap, nil),
            Loc = case ((Rk =:= simd) andalso al_truthy(xa_air_ra_raw_slot_p(Loc0))) of
                true -> ['simd-slot', al_nth(1, Loc0)];
                false -> Loc0
            end,
            Tfp = ["xmm0", "xmm1", "xmm2", "xmm3", "xmm4", "xmm5", "xmm6", "xmm7"],
            case al_truthy(FpOrSimd) of
                true ->
                    case (not al_truthy(xa_be_x64_fp_ret_count_ok_p(al_wrap((Fidx + 1))))) of
                        true -> error(("x64 recv FP overflow: max 8 FP/SIMD return regs, got idx " ++ al_str(Fidx)));
                        false ->
                            Np = case al_truthy(LiveP) of
                                true -> al_cons(al_cons(Loc, al_nth(Fidx, Tfp)), FpPairs);
                                false -> FpPairs
                            end,
                            xa_be_x64_split_recv_dsts(
                                al_cdr(Dsts),
                                LocMap,
                                Vmap,
                                Fr,
                                al_wrap((Fidx + 1)),
                                GprRa,
                                GprXl,
                                GprLive,
                                Np
                            )
                    end;
                false ->
                    xa_be_x64_split_recv_dsts(
                        al_cdr(Dsts),
                        LocMap,
                        Vmap,
                        Fr,
                        Fidx,
                        al_cons(Loc, GprRa),
                        al_cons(xa_be_x64_resolve_loc(Loc, Fr), GprXl),
                        al_cons(LiveP, GprLive),
                        FpPairs
                    )
            end
    end.

%% Lower single- or multi-value call return reception across both XMM and GPR/TC return lanes.
xa_be_x64_emit_recv_results(Dsts, LocMap, Vmap, Fr, St) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> St;
        false ->
            Sp = xa_be_x64_split_recv_dsts(Dsts, LocMap, Vmap, Fr, 0, nil, nil, nil, nil),
            GprRa = al_nth(0, Sp),
            GprXl = al_nth(1, Sp),
            GprLive = al_nth(2, Sp),
            FpPairs = al_nth(3, Sp),
            FpMovs = case (FpPairs =:= nil orelse FpPairs =:= []) of
                true -> nil;
                false -> xa_be_x64_resolve_parcopy_fr(FpPairs, Fr)
            end,
            St1 = case ((is_list(FpMovs) andalso FpMovs =/= []) andalso (al_car(FpMovs) =:= err)) of
                true -> error(("Recv FP parcopy error: " ++ al_nth(1, FpMovs)));
                false -> xa_be_x64_emit_parcopy_movs(FpMovs, Fr, St)
            end,
            Ng = xa_list_len(GprXl),
            case (Ng =:= 0) of
                true -> St1;
                false -> case (Ng =:= 1) of
                    true -> case al_truthy(al_car(GprLive)) of
                        true -> xa_be_x64_store_gpr(al_car(GprXl), 0, St1);
                        false -> St1
                    end;
                    false -> xa_be_x64_emit_mv_gpr_recv_core(GprRa, GprXl, GprLive, Fr, nil, St1)
                end
            end
    end.

%% True when no destination in `dsts` has a use (operand of any instruction, terminator or edge copy).
xa_be_x64_dsts_unused_p(Dsts, UseCntM) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> true;
        false -> case (not al_null(xa_be_x64_use_cnt(UseCntM, xa_air_v_dst_name(al_car(Dsts))))) of
            true -> nil;
            false -> xa_be_x64_dsts_unused_p(al_cdr(Dsts), UseCntM)
        end
    end.

%% Destinations a call must receive: a multi-result call whose results after the first are never used receives only
%% its first result (no MV-marker pre-clear, check or nil fill); `xa-be-x64-mv-post-clear` then clears the marker.
xa_be_x64_mv_live_dsts(Dsts, UseCntM) ->
    case ((is_list(Dsts) andalso Dsts =/= []) andalso
        al_pairp(al_cdr(Dsts)) andalso
        al_truthy(xa_be_x64_dsts_unused_p(al_cdr(Dsts), UseCntM))) of
        true -> [al_car(Dsts)];
        false -> Dsts
    end.

%% After a call whose unused extra results were dropped, clear gs:[224] so no MV marker the callee published
%% outlives the call site (the same final marker state as the full MV receive sequence).
xa_be_x64_mv_post_clear(Dsts, Rdsts, St) ->
    case (xa_list_len(Dsts) > xa_list_len(Rdsts)) of
        true -> xa_be_x64_emit([150, 224, 0], St);
        false -> St
    end.

%% Receive an `mv-exact` call's results (xa-air-l-exact-mv-loop): rax/rdx/rcx/r8 by one parallel copy, 4..7 from
%% gs:[232..256], no marker/count check or nil fill; then clear the marker as after any MV receive.
xa_be_x64_emit_recv_exact(Dsts, LocMap, Vmap, Fr, St) ->
    Sp = xa_be_x64_split_recv_dsts(Dsts, LocMap, Vmap, Fr, 0, nil, nil, nil, nil),
    GprRa = al_nth(0, Sp),
    GprXl = al_nth(1, Sp),
    GprLive = al_nth(2, Sp),
    FpPairs = al_nth(3, Sp),
    FpMovs = case (FpPairs =:= nil orelse FpPairs =:= []) of
        true -> nil;
        false -> xa_be_x64_resolve_parcopy_fr(FpPairs, Fr)
    end,
    St1 = case ((is_list(FpMovs) andalso FpMovs =/= []) andalso (al_car(FpMovs) =:= err)) of
        true -> error(("Recv FP parcopy error: " ++ al_nth(1, FpMovs)));
        false -> xa_be_x64_emit_parcopy_movs(FpMovs, Fr, St)
    end,
    Pairs = xa_be_x64_mv_build_parcopy_123(GprRa, GprLive, 0, nil),
    Movs = case (Pairs =:= nil orelse Pairs =:= []) of
        true -> nil;
        false -> xa_air_ra_resolve_parcopy(Pairs, "r11")
    end,
    _Th1 = case ((is_list(Movs) andalso Movs =/= []) andalso (al_car(Movs) =:= err)) of
        true -> error(("MV exact recv parcopy error: " ++ al_nth(1, Movs)));
        false -> xa_be_x64_emit_parcopy_movs(Movs, Fr, St1)
    end,
    _Th2 = xa_be_x64_emit_recv_exact_4plus(
        xa_be_x64_drop_first_n(GprXl, 4),
        xa_be_x64_drop_first_n(GprLive, 4),
        4,
        _Th1
    ),
    xa_be_x64_emit([150, 224, 0], _Th2).

%% Load exact-MV results 4..7 from the thread-context mv-roots area gs:[232..256] into their live destinations.
xa_be_x64_emit_recv_exact_4plus(Xlocs, Lives, Idx, St) ->
    case ((Xlocs =:= nil orelse Xlocs =:= []) orelse (Lives =:= nil orelse Lives =:= [])) of
        true -> St;
        false -> case (not al_truthy(xa_be_x64_mv_off_ok_p(Idx))) of
            true -> error(("x64 MV recv overflow: mv-roots max 4 qwords (TC 232..263), got idx " ++ al_str(Idx)));
            false -> case (not al_truthy(al_car(Lives))) of
                true -> xa_be_x64_emit_recv_exact_4plus(al_cdr(Xlocs), al_cdr(Lives), al_wrap((Idx + 1)), St);
                false -> Xloc = al_car(Xlocs),
                GsOff = al_wrap((232 + al_wrap((8 * al_wrap((Idx - 4)))))),
                St1 = case (al_car(Xloc) =:= gpr) of
                    true -> xa_be_x64_emit([70, al_cdr(Xloc), GsOff], St);
                    false ->
                        _Th1 = St,
                        _Th2 = xa_be_x64_emit([70, 11, GsOff], _Th1),
                        xa_be_x64_store_gpr(Xloc, 11, _Th2)
                end,
                xa_be_x64_emit_recv_exact_4plus(al_cdr(Xlocs), al_cdr(Lives), al_wrap((Idx + 1)), St1)
            end
        end
    end.

%% Return true when all closure-call arguments are GPR/val (eligible for the inline direct-call fast path).
xa_be_x64_args_all_gpr_p(Args, Valtbl) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> true;
        false ->
            Oty = xa_air_v_op_type(al_car(Args), Valtbl),
            Rk = xa_air_ra_rep_kind(
                xa_air_ra_norm_rep(
                    case (Oty =:= nil orelse Oty =:= []) of
                        true -> "val";
                        false -> Oty
                    end
                )
            ),
            case ((Rk =:= fp) orelse (Rk =:= simd)) of
                true -> nil;
                false -> xa_be_x64_args_all_gpr_p(al_cdr(Args), Valtbl)
            end
    end.

%% Lower call.clo / h.mv.call: inline tag-4 + arity check with direct indirect call for <=6 GPR args,
%% falling back to GC-staged argv + rt_call_clo for variadic, mismatched, or multi-value calls.
xa_be_x64_emit_call_clo(Dsts, Args, LocMap, Vmap, Fr, Valtbl, DataMap, St) ->
    OpClo = al_car(Args),
    Cargs = al_cdr(Args),
    Argc = xa_list_len(Cargs),
    case ((Argc =< 6) andalso
        (xa_list_len(Dsts) =< 1) andalso
        al_truthy(xa_be_x64_args_all_gpr_p(Cargs, Valtbl))) of
        true ->
            LslowR = xa_be_x64_new_lbl(".Lccslw_", St),
            Lslow = al_car(LslowR),
            LdoneR = xa_be_x64_new_lbl(".Lccdn_", al_cdr(LslowR)),
            Ldone = al_car(LdoneR),
            St0 = al_cdr(LdoneR),
            St1 = begin
                _Th1 = St0,
                _Th2 = xa_be_x64_load_op_gpr(OpClo, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1),
                _Th3 = xa_be_x64_emit([31, 11, 7], _Th2),
                _Th4 = xa_be_x64_emit([10, 11, 4], _Th3),
                _Th5 = xa_be_x64_emit([5, "ne", Lslow], _Th4),
                _Th6 = xa_be_x64_load_op_gpr(OpClo, 11, LocMap, Vmap, Fr, nil, DataMap, _Th5),
                _Th7 = xa_be_x64_emit([2, 11, 11, 12], _Th6),
                _Th8 = xa_be_x64_emit([10, 11, Argc], _Th7),
                xa_be_x64_emit([5, "ne", Lslow], _Th8)
            end,
            CloPair = case (xa_air_v_op_tag(OpClo) =:= var) of
                true -> [al_cons("r10", maps:get(xa_air_ra_vmap_get(Vmap, xa_air_v_op_arg1(OpClo)), LocMap, nil))];
                false -> nil
            end,
            St2 = xa_be_x64_emit_fixed_args_setup(Cargs, CloPair, Valtbl, LocMap, Vmap, Fr, DataMap, St1),
            St3 = case (xa_air_v_op_tag(OpClo) =:= var) of
                true -> St2;
                false -> xa_be_x64_load_op_gpr(OpClo, 10, LocMap, Vmap, Fr, nil, DataMap, St2)
            end,
            St4 = begin
                _Th1_1 = St3,
                _Th2_1 = xa_be_x64_emit([2, 11, 10, 4], _Th1_1),
                _Th3_1 = xa_be_x64_emit([59, 11], _Th2_1),
                xa_be_x64_emit([0, Ldone], _Th3_1)
            end,
            St5a = xa_be_x64_stage_argv_loop(
                Cargs,
                0,
                Argc,
                Fr,
                LocMap,
                Vmap,
                DataMap,
                [al_cons([0, Lslow], al_nth(1, St4)), al_nth(0, St4), al_nth(2, St4)]
            ),
            St5b = begin
                _Th1_2 = St5a,
                _Th2_2 = xa_be_x64_load_op_gpr(OpClo, 7, LocMap, Vmap, Fr, nil, DataMap, _Th1_2),
                _Th3_2 = xa_be_x64_emit([4, 6, Argc], _Th2_2),
                _Th4_1 = xa_be_x64_emit(
                    case (Argc =:= 0) of
                        true -> [4, 2, 0];
                        false -> [14, 2, 5, xa_be_x64_stage_argv_off(Fr, Argc)]
                    end,
                    _Th3_2
                ),
                _Th5_1 = xa_be_x64_emit([9, "rt_call_clo"], _Th4_1),
                _Th6_1 = xa_be_x64_scrub_stage_slots(Argc, Fr, _Th5_1),
                xa_be_x64_emit([7, Ldone], _Th6_1)
            end,
            St5 = [al_nth(1, St5b), al_nth(0, St5b), al_nth(2, St5b)],
            xa_be_x64_emit_recv_results(Dsts, LocMap, Vmap, Fr, St5);
        false ->
            St0_1 = case (xa_list_len(Dsts) > 1) of
                true -> xa_be_x64_emit([150, 224, 0], St);
                false -> St
            end,
            St1_1 = xa_be_x64_stage_argv_loop(Cargs, 0, Argc, Fr, LocMap, Vmap, DataMap, St0_1),
            St2_1 = xa_be_x64_load_op_gpr(OpClo, 7, LocMap, Vmap, Fr, nil, DataMap, St1_1),
            _Th1_4 = begin
                _Th1_3 = St2_1,
                _Th2_3 = xa_be_x64_emit([4, 6, Argc], _Th1_3),
                _Th3_3 = xa_be_x64_emit(
                    case (Argc =:= 0) of
                        true -> [4, 2, 0];
                        false -> [14, 2, 5, xa_be_x64_stage_argv_off(Fr, Argc)]
                    end,
                    _Th2_3
                ),
                xa_be_x64_emit([9, "rt_call_clo"], _Th3_3)
            end,
            _Th2_4 = xa_be_x64_scrub_stage_slots(Argc, Fr, _Th1_4),
            xa_be_x64_emit_recv_results(Dsts, LocMap, Vmap, Fr, _Th2_4)
    end.

%% Nursery-window half of the inline TC-window probes: `ro >=u gs:[16]` (nursery-start) and `ro >=u gs:[65488]`
%% (arena-base) else jump to `lmiss`, then `cmp ro, r13` (the pinned nursery end) taking `j<last-cc> last-lbl`. Reads
%% only clean TC slots and clobbers r10 and RFLAGS.
% local
xa_be_x64_emit_nursery_win(Ro, Lmiss, LastCc, LastLbl, St) ->
    _Th1 = St,
    _Th2 = xa_be_x64_emit([70, 10, 16], _Th1),
    _Th3 = xa_be_x64_emit([22, Ro, 10], _Th2),
    _Th4 = xa_be_x64_emit([5, "b", Lmiss], _Th3),
    _Th5 = xa_be_x64_emit([70, 10, 65488], _Th4),
    _Th6 = xa_be_x64_emit([22, Ro, 10], _Th5),
    _Th7 = xa_be_x64_emit([5, "b", Lmiss], _Th6),
    _Th8 = xa_be_x64_emit([22, Ro, 13], _Th7),
    xa_be_x64_emit([5, LastCc, LastLbl], _Th8).

%% Thread-local old-space half of the `rt_w1d_vec_writable` probe: jumps to `lno` unless no arena is active
%% (`gs:[65488] == 0`, `gs:[65496] == 0`), sandbox mode `gs:[320]` is 0 or 3 (`xa-try`), and `gs:[40] <=u ro <u gs:[56]`,
%% falling through when `ro` is writable old space. Clobbers r10 and RFLAGS only.
% local
xa_be_x64_emit_old_win(Ro, Lno, St) ->
    Lr = xa_be_x64_new_lbl(".Lsbo_", St),
    Lok = al_car(Lr),
    _Th1 = al_cdr(Lr),
    _Th2 = xa_be_x64_emit([70, 10, 65488], _Th1),
    _Th3 = xa_be_x64_emit([28, 10, 10], _Th2),
    _Th4 = xa_be_x64_emit([5, "ne", Lno], _Th3),
    _Th5 = xa_be_x64_emit([70, 10, 65496], _Th4),
    _Th6 = xa_be_x64_emit([28, 10, 10], _Th5),
    _Th7 = xa_be_x64_emit([5, "ne", Lno], _Th6),
    _Th8 = xa_be_x64_emit([70, 10, 320], _Th7),
    _Th9 = xa_be_x64_emit([28, 10, 10], _Th8),
    _Th10 = xa_be_x64_emit([5, "e", Lok], _Th9),
    _Th11 = xa_be_x64_emit([10, 10, 3], _Th10),
    _Th12 = xa_be_x64_emit([5, "ne", Lno], _Th11),
    _Th13 = xa_be_x64_emit([0, Lok], _Th12),
    _Th14 = xa_be_x64_emit([70, 10, 40], _Th13),
    _Th15 = xa_be_x64_emit([22, Ro, 10], _Th14),
    _Th16 = xa_be_x64_emit([5, "b", Lno], _Th15),
    _Th17 = xa_be_x64_emit([70, 10, 56], _Th16),
    _Th18 = xa_be_x64_emit([22, Ro, 10], _Th17),
    xa_be_x64_emit([5, "ae", Lno], _Th18).

%% Lower call.rt using either GC-staged (argc, argv) for variadic runtime entries or fixed SysV setup.
%% Inline x86-64 fast path for `call.rt rt_w1d_in_nursery(obj) -> i64`: tests
%% `obj >=u gs:[16]` (nursery-start), `obj >=u gs:[65488]` (arena-base), and
%% `obj <u r13` (pinned heap limit == nursery-end) using only clean TC slots
%% (`xav-tc-clean-p`) and scratch regs r10/r11 (zero call, zero XMM/GPR spills).
% local
xa_be_x64_emit_in_nursery(D0, OpObj, LocMap, Vmap, Fr, DataMap, St) ->
    Dloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(D0), LocMap, Vmap, Fr),
    Dg = xa_be_x64_op_gpr_id(Dloc),
    Rd = case (Dg >= 0) of
        true -> Dg;
        false -> 11
    end,
    LnoR = xa_be_x64_new_lbl(".Linn_", St),
    Lno = al_car(LnoR),
    LdnR = xa_be_x64_new_lbl(".Lind_", al_cdr(LnoR)),
    Ldn = al_car(LdnR),
    _Th1 = al_cdr(LdnR),
    _Th2 = xa_be_x64_load_op_gpr(OpObj, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1),
    _Th3 = xa_be_x64_emit_nursery_win(11, Lno, "ae", Lno, _Th2),
    _Th4 = xa_be_x64_emit([4, Rd, 1], _Th3),
    _Th5 = xa_be_x64_emit([7, Ldn], _Th4),
    _Th6 = xa_be_x64_emit([0, Lno], _Th5),
    _Th7 = xa_be_x64_emit([4, Rd, 0], _Th6),
    _Th8 = xa_be_x64_emit([0, Ldn], _Th7),
    xa_be_x64_store_gpr(Dloc, Rd, _Th8).

%% Inline x86-64 fast path for `call.rt rt_w1d_vec_writable(obj) -> i64`: accepts nursery
%% (`obj >=u gs:[16] && obj >=u gs:[65488] && obj <u r13`) OR thread-local old space
%% (`gs:[65488] == 0 && gs:[65496] == 0 && gs:[320] == 0 && gs:[40] <=u obj <u gs:[56]`).
% local
xa_be_x64_emit_vec_writable(D0, OpObj, LocMap, Vmap, Fr, DataMap, St) ->
    Dloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(D0), LocMap, Vmap, Fr),
    Dg = xa_be_x64_op_gpr_id(Dloc),
    Rd = case (Dg >= 0) of
        true -> Dg;
        false -> 11
    end,
    LoldR = xa_be_x64_new_lbl(".Lvw_o_", St),
    Lold = al_car(LoldR),
    LnoR = xa_be_x64_new_lbl(".Lvw_n_", al_cdr(LoldR)),
    Lno = al_car(LnoR),
    LdnR = xa_be_x64_new_lbl(".Lvw_d_", al_cdr(LnoR)),
    Ldn = al_car(LdnR),
    _Th1 = al_cdr(LdnR),
    _Th2 = xa_be_x64_load_op_gpr(OpObj, 11, LocMap, Vmap, Fr, nil, DataMap, _Th1),
    _Th3 = xa_be_x64_emit_nursery_win(11, Lold, "ae", Lold, _Th2),
    _Th4 = xa_be_x64_emit([4, Rd, 1], _Th3),
    _Th5 = xa_be_x64_emit([7, Ldn], _Th4),
    _Th6 = xa_be_x64_emit([0, Lold], _Th5),
    _Th7 = xa_be_x64_emit_old_win(11, Lno, _Th6),
    _Th8 = xa_be_x64_emit([4, Rd, 1], _Th7),
    _Th9 = xa_be_x64_emit([7, Ldn], _Th8),
    _Th10 = xa_be_x64_emit([0, Lno], _Th9),
    _Th11 = xa_be_x64_emit([4, Rd, 0], _Th10),
    _Th12 = xa_be_x64_emit([0, Ldn], _Th11),
    xa_be_x64_store_gpr(Dloc, Rd, _Th12).

%% Branch-fused form of the two probes above (`vw-p`: `rt_w1d_vec_writable`, else `rt_w1d_in_nursery`) for a
%% `br` on `w != 0`: jumps straight to the writable edge `wlbl` and the miss edge `nlbl` with no 0/1 result, `test` or
%% `jz`. A nursery hit takes one forward `jb wlbl` over the inline old-space half (which falls through to the writable
%% edge when `w-fall-p`); the in-nursery probe falls through on a hit instead. Kept inline so a frameless leaf never
%% needs a cold-section frame bridge. The object address is read from its own GPR when it has one (else loaded into
%% r11); only r10, r11 and RFLAGS are clobbered.
xa_be_x64_emit_wr_probe_br(VwP, OpObj, Wlbl, Nlbl, WFallP, LocMap, Vmap, Fr, DataMap, St) ->
    G = case (xa_air_v_op_tag(OpObj) =:= var) of
        true -> xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(OpObj), LocMap, Vmap, Fr));
        false -> -1
    end,
    Ro = case ((G >= 0) andalso (not (G =:= 4)) andalso (not (G =:= 10))) of
        true -> G;
        false -> 11
    end,
    St0 = case (Ro =:= 11) of
        true -> xa_be_x64_load_op_gpr(OpObj, 11, LocMap, Vmap, Fr, nil, DataMap, St);
        false -> St
    end,
    LoldR = case al_truthy(VwP) of
        true -> xa_be_x64_new_lbl(".Lvwo_", St0);
        false -> al_cons(Nlbl, St0)
    end,
    Lold = al_car(LoldR),
    St1 = case al_truthy(VwP) of
        true ->
            _Th1 = al_cdr(LoldR),
            _Th2 = xa_be_x64_emit_nursery_win(Ro, Lold, "b", Wlbl, _Th1),
            _Th3 = xa_be_x64_emit([0, Lold], _Th2),
            xa_be_x64_emit_old_win(Ro, Nlbl, _Th3);
        false -> xa_be_x64_emit_nursery_win(Ro, Nlbl, "ae", Nlbl, al_cdr(LoldR))
    end,
    case al_truthy(WFallP) of
        true -> St1;
        false -> xa_be_x64_emit([7, Wlbl], St1)
    end.

xa_be_x64_emit_call_rt(Dsts, Args, LocMap, Vmap, Fr, Valtbl, DataMap, St) ->
    RtName = xa_air_v_callee_name(Args),
    Cargs = al_cdr(Args),
    VarP = xa_be_x64_rt_variadic_p(RtName),
    St0 = case (xa_list_len(Dsts) > 1) of
        true -> xa_be_x64_emit([150, 224, 0], St);
        false -> St
    end,
    case ((RtName =:= "rt_w1d_in_nursery") andalso
        (xa_list_len(Cargs) =:= 1) andalso
        (xa_list_len(Dsts) =:= 1)) of
        true -> xa_be_x64_emit_in_nursery(al_car(Dsts), al_car(Cargs), LocMap, Vmap, Fr, DataMap, St0);
        false -> case ((RtName =:= "rt_w1d_vec_writable") andalso
            (xa_list_len(Cargs) =:= 1) andalso
            (xa_list_len(Dsts) =:= 1)) of
            true -> xa_be_x64_emit_vec_writable(al_car(Dsts), al_car(Cargs), LocMap, Vmap, Fr, DataMap, St0);
            false -> case ((RtName =:= "rt_w1d_hash_seed") andalso
                (Cargs =:= nil orelse Cargs =:= []) andalso
                (xa_list_len(Dsts) =:= 1)) of
                true -> Dloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(al_car(Dsts)), LocMap, Vmap, Fr),
                Dg = xa_be_x64_op_gpr_id(Dloc),
                case (Dg >= 0) of
                    true -> xa_be_x64_emit([16, Dg, "rt_hash_seed"], St0);
                    false ->
                        _Th1 = St0,
                        _Th2 = xa_be_x64_emit([16, 11, "rt_hash_seed"], _Th1),
                        xa_be_x64_store_gpr(Dloc, 11, _Th2)
                end;
                false -> case al_truthy(VarP) of
                    true -> Argc = xa_list_len(Cargs),
                    St1 = xa_be_x64_stage_argv_loop(Cargs, 0, Argc, Fr, LocMap, Vmap, DataMap, St0),
                    _Th1_2 = begin
                        _Th1_1 = St1,
                        _Th2_1 = xa_be_x64_emit([4, 7, Argc], _Th1_1),
                        _Th3 = xa_be_x64_emit(
                            case (Argc =:= 0) of
                                true -> [4, 6, 0];
                                false -> [14, 6, 5, xa_be_x64_stage_argv_off(Fr, Argc)]
                            end,
                            _Th2_1
                        ),
                        xa_be_x64_emit([9, RtName], _Th3)
                    end,
                    _Th2_2 = xa_be_x64_scrub_stage_slots(Argc, Fr, _Th1_2),
                    xa_be_x64_emit_recv_results(Dsts, LocMap, Vmap, Fr, _Th2_2);
                    false -> St1_1 = begin
                        _Th1_3 = St0,
                        _Th2_3 = xa_be_x64_emit_fixed_args_setup(Cargs, nil, Valtbl, LocMap, Vmap, Fr, DataMap, _Th1_3),
                        xa_be_x64_emit([9, RtName], _Th2_3)
                    end,
                    xa_be_x64_emit_recv_results(Dsts, LocMap, Vmap, Fr, St1_1)
                end
            end
        end
    end.

%% Count GPR and FP arguments for C-ABI call.ext / call.ext.raw, returning (cons ngpr nfp).
xa_be_x64_count_c_args(Cargs, Valtbl, Ng, Nf) ->
    case (Cargs =:= nil orelse Cargs =:= []) of
        true -> al_cons(Ng, Nf);
        false ->
            Oty = xa_air_v_op_type(al_car(Cargs), Valtbl),
            Rk = xa_air_ra_rep_kind(
                xa_air_ra_norm_rep(
                    case (Oty =:= nil orelse Oty =:= []) of
                        true -> "i64";
                        false -> Oty
                    end
                )
            ),
            case (Rk =:= fp) of
                true -> xa_be_x64_count_c_args(al_cdr(Cargs), Valtbl, Ng, al_wrap((Nf + 1)));
                false -> xa_be_x64_count_c_args(al_cdr(Cargs), Valtbl, al_wrap((Ng + 1)), Nf)
            end
    end.

%% Store the single raw C-ABI return value (rax or xmm0) into optional destination without touching gs:.
xa_be_x64_emit_recv_c_ret(Dsts, LocMap, Vmap, Fr, St) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> St;
        false ->
            D0 = al_car(Dsts),
            Dty = xa_air_v_dst_type(D0),
            Xloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(D0), LocMap, Vmap, Fr),
            case ((Dty =:= "f64") orelse (Dty =:= "f32")) of
                true -> xa_be_x64_store_xmm(Xloc, 0, Fr, St);
                false -> xa_be_x64_store_gpr(Xloc, 0, St)
            end
    end.

%% Classify outbound C-ABI arguments for x86-64 (SysV or Win64) into (idx class slot size) records.
xa_be_x64_classify_c_args_loop(Cargs, Valtbl, Win64P, Idx, Gi, Fi, So, Acc) ->
    case (Cargs =:= nil orelse Cargs =:= []) of
        true -> [lists:reverse(Acc) | [Gi, Fi, So]];
        false ->
            Op = al_car(Cargs),
            Oty = xa_air_v_op_type(Op, Valtbl),
            Rk = xa_air_ra_rep_kind(
                xa_air_ra_norm_rep(
                    case (Oty =:= nil orelse Oty =:= []) of
                        true -> "i64";
                        false -> Oty
                    end
                )
            ),
            IsFp = (Rk =:= fp),
            case al_truthy(Win64P) of
                true -> case (Idx < 4) of
                    true ->
                        xa_be_x64_classify_c_args_loop(
                            al_cdr(Cargs),
                            Valtbl,
                            true,
                            al_wrap((Idx + 1)),
                            case al_truthy(IsFp) of
                                true -> Gi;
                                false -> al_wrap((Gi + 1))
                            end,
                            case al_truthy(IsFp) of
                                true -> al_wrap((Fi + 1));
                                false -> Fi
                            end,
                            So,
                            al_cons([
                                Idx,
                                case al_truthy(IsFp) of
                                    true -> "fpr";
                                    false -> "gpr"
                                end,
                                Idx,
                                8,
                                Op,
                                IsFp
                            ], Acc)
                        );
                    false ->
                        xa_be_x64_classify_c_args_loop(
                            al_cdr(Cargs),
                            Valtbl,
                            true,
                            al_wrap((Idx + 1)),
                            Gi,
                            Fi,
                            al_wrap((So + 8)),
                            al_cons([Idx, "stack", So, 8, Op, IsFp], Acc)
                        )
                end;
                false -> case al_truthy(IsFp) of
                    true -> case (Fi < 8) of
                        true ->
                            xa_be_x64_classify_c_args_loop(
                                al_cdr(Cargs),
                                Valtbl,
                                nil,
                                al_wrap((Idx + 1)),
                                Gi,
                                al_wrap((Fi + 1)),
                                So,
                                al_cons([Idx, "fpr", Fi, 8, Op, true], Acc)
                            );
                        false ->
                            xa_be_x64_classify_c_args_loop(
                                al_cdr(Cargs),
                                Valtbl,
                                nil,
                                al_wrap((Idx + 1)),
                                Gi,
                                Fi,
                                al_wrap((So + 8)),
                                al_cons([Idx, "stack", So, 8, Op, true], Acc)
                            )
                    end;
                    false -> case (Gi < 6) of
                        true -> xa_be_x64_classify_c_args_loop(
                            al_cdr(Cargs),
                            Valtbl,
                            nil,
                            al_wrap((Idx + 1)),
                            al_wrap((Gi + 1)),
                            Fi,
                            So,
                            al_cons([Idx, "gpr", Gi, 8, Op, nil], Acc)
                        );
                        false -> xa_be_x64_classify_c_args_loop(
                            al_cdr(Cargs),
                            Valtbl,
                            nil,
                            al_wrap((Idx + 1)),
                            Gi,
                            Fi,
                            al_wrap((So + 8)),
                            al_cons([Idx, "stack", So, 8, Op, nil], Acc)
                        )
                    end
                end
            end
    end.

%% Map x86-64 C-ABI GPR slot index to register name for SysV (rdi..r9) or Win64 (rcx,rdx,r8,r9).
xa_be_x64_c_gpr_name(Slot, Win64P) ->
    case al_truthy(Win64P) of
        true ->
            case Slot of
                0 -> "rcx";
                1 -> "rdx";
                2 -> "r8";
                _ -> "r9"
            end;
        false ->
            case Slot of
                0 -> "rdi";
                1 -> "rsi";
                2 -> "rdx";
                3 -> "rcx";
                4 -> "r8";
                _ -> "r9"
            end
    end.

%% Map Win64 GPR slot index 0..3 to hardware register number (rcx=1, rdx=2, r8=8, r9=9).
xa_be_x64_win64_gpr_id(Slot) ->
    case Slot of
        0 -> 1;
        1 -> 2;
        2 -> 8;
        _ -> 9
    end.

%% Map FPR slot index 0..7 to XMM register name ("xmm0".."xmm7").
xa_be_x64_c_fpr_name(Slot) ->
    case Slot of
        0 -> "xmm0";
        1 -> "xmm1";
        2 -> "xmm2";
        3 -> "xmm3";
        4 -> "xmm4";
        5 -> "xmm5";
        6 -> "xmm6";
        _ -> "xmm7"
    end.

%% Store all stack-classified C-ABI arguments into [rsp + shadow-bytes + stack-off] before reg parcopy.
xa_be_x64_store_c_stack_args(Items, ShadowBytes, LocMap, Vmap, Fr, DataMap, St) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> St;
        false ->
            It = al_car(Items),
            Cls = al_nth(1, It),
            Slot = al_nth(2, It),
            Op = al_nth(4, It),
            IsFp = al_nth(5, It),
            case (not (Cls =:= "stack")) of
                true -> xa_be_x64_store_c_stack_args(al_cdr(Items), ShadowBytes, LocMap, Vmap, Fr, DataMap, St);
                false ->
                    DstOff = al_wrap((ShadowBytes + Slot)),
                    St2 = case al_truthy(IsFp) of
                        true ->
                            case (xa_air_v_op_tag(Op) =:= var) of
                                true ->
                                    Xloc = xa_be_x64_vreg_loc(xa_air_v_op_arg1(Op), LocMap, Vmap, Fr),
                                    case ((is_list(Xloc) andalso Xloc =/= []) andalso (al_car(Xloc) =:= xmm)) of
                                        true -> xa_be_x64_emit([96, 4, DstOff, al_cdr(Xloc)], St);
                                        false ->
                                            S1 = xa_be_x64_emit([2, 11, 5, al_cdr(Xloc)], St),
                                            xa_be_x64_emit([3, 4, DstOff, 11], S1)
                                    end;
                                false ->
                                    S1_1 = xa_be_x64_load_op_gpr(Op, 11, LocMap, Vmap, Fr, nil, DataMap, St),
                                    xa_be_x64_emit([3, 4, DstOff, 11], S1_1)
                            end;
                        false ->
                            S1_2 = xa_be_x64_load_op_gpr(Op, 11, LocMap, Vmap, Fr, nil, DataMap, St),
                            xa_be_x64_emit([3, 4, DstOff, 11], S1_2)
                    end,
                    xa_be_x64_store_c_stack_args(al_cdr(Items), ShadowBytes, LocMap, Vmap, Fr, DataMap, St2)
            end
    end.

%% Split register-classified C-ABI args into parallel-copy pairs and immediate loads.
xa_be_x64_split_c_reg_args(Items, Win64P, Vmap, LocMap, RegPairs, ImmRegs) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> al_cons(lists:reverse(RegPairs), lists:reverse(ImmRegs));
        false ->
            It = al_car(Items),
            Cls = al_nth(1, It),
            Slot = al_nth(2, It),
            Op = al_nth(4, It),
            case (Cls =:= "stack") of
                true -> xa_be_x64_split_c_reg_args(al_cdr(Items), Win64P, Vmap, LocMap, RegPairs, ImmRegs);
                false ->
                    Dname = case (Cls =:= "fpr") of
                        true -> xa_be_x64_c_fpr_name(Slot);
                        false -> xa_be_x64_c_gpr_name(Slot, Win64P)
                    end,
                    case (xa_air_v_op_tag(Op) =:= var) of
                        true ->
                            SrcLoc = maps:get(xa_air_ra_vmap_get(Vmap, xa_air_v_op_arg1(Op)), LocMap, nil),
                            xa_be_x64_split_c_reg_args(
                                al_cdr(Items),
                                Win64P,
                                Vmap,
                                LocMap,
                                al_cons(al_cons(Dname, SrcLoc), RegPairs),
                                ImmRegs
                            );
                        false ->
                            xa_be_x64_split_c_reg_args(
                                al_cdr(Items),
                                Win64P,
                                Vmap,
                                LocMap,
                                RegPairs,
                                al_cons(al_cons(Dname, Op), ImmRegs)
                            )
                    end
            end
    end.

%% Duplicate Win64 variadic float arguments in slots 0..3 into their matching GPR (rcx/rdx/r8/r9).
xa_be_x64_win64_dup_var_floats(Items, Nfixed, St) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> St;
        false ->
            It = al_car(Items),
            Idx = al_nth(0, It),
            Cls = al_nth(1, It),
            Slot = al_nth(2, It),
            case ((Nfixed > 0) andalso (Idx >= Nfixed) andalso (Cls =:= "fpr") andalso (Slot < 4)) of
                true ->
                    xa_be_x64_win64_dup_var_floats(
                        al_cdr(Items),
                        Nfixed,
                        xa_be_x64_emit([80, xa_be_x64_win64_gpr_id(Slot), Slot], St)
                    );
                false -> xa_be_x64_win64_dup_var_floats(al_cdr(Items), Nfixed, St)
            end
    end.

%% Emit register C-ABI argument setup (parcopy + immediates + Win64 variadic float duplication).
xa_be_x64_emit_c_reg_args(Items, Win64P, Nfixed, LocMap, Vmap, Fr, DataMap, St) ->
    Sp = xa_be_x64_split_c_reg_args(Items, Win64P, Vmap, LocMap, nil, nil),
    RegPairs = al_car(Sp),
    ImmRegs = al_cdr(Sp),
    Movs = case (RegPairs =:= nil orelse RegPairs =:= []) of
        true -> nil;
        false -> xa_be_x64_resolve_parcopy_fr(RegPairs, Fr)
    end,
    case ((is_list(Movs) andalso Movs =/= []) andalso (al_car(Movs) =:= err)) of
        true -> error(("C-ABI call parcopy error: " ++ al_nth(1, Movs)));
        false ->
            _Th1 = St,
            _Th2 = xa_be_x64_emit_parcopy_movs(Movs, Fr, _Th1),
            _Th3 = xa_be_x64_load_imm_call_args(ImmRegs, LocMap, Vmap, Fr, DataMap, _Th2),
            xa_be_x64_win64_dup_var_floats(Items, Nfixed, _Th3)
    end.

%% Lower call.ext.raw for target descriptor td (SysV 0..16 args or Win64 0..16 args with 32B shadow space).
xa_be_x64_emit_call_ext_raw_td(Dsts, Args, LocMap, Vmap, Fr, Valtbl, DataMap, Td, St) ->
    CName = xa_air_v_callee_name(Args),
    Nfixed = xa_air_v_op_arg1(al_nth(1, Args)),
    Cargs = al_cdr(al_cdr(Args)),
    Win64P = case (not (Td =:= nil orelse Td =:= [])) of true -> xa_tgt_win64_abi_p(Td); false -> nil end,
    ClsR = xa_be_x64_classify_c_args_loop(Cargs, Valtbl, Win64P, 0, 0, 0, 0, nil),
    Items = al_car(ClsR),
    Meta = al_cdr(ClsR),
    Ng = al_nth(0, Meta),
    Nf = al_nth(1, Meta),
    SpillBytes = al_nth(2, Meta),
    case (xa_list_len(Cargs) > 16) of
        true -> error(("x64 call.ext.raw exceeds 16-parameter FFI v2 limit: " ++ CName));
        false -> case ((not al_truthy(Win64P)) andalso (SpillBytes =:= 0)) of
            true -> St1 = xa_be_x64_emit_fixed_args_setup(Cargs, nil, Valtbl, LocMap, Vmap, Fr, DataMap, St),
            _Th1 = case (Nfixed > 0) of
                true -> xa_be_x64_emit([4, 0, Nf], St1);
                false -> St1
            end,
            _Th2 = xa_be_x64_emit([9, CName], _Th1),
            xa_be_x64_emit_recv_c_ret(Dsts, LocMap, Vmap, Fr, _Th2);
            false -> ShadowBytes = case al_truthy(Win64P) of
                true -> 32;
                false -> 0
            end,
            RawTot = al_wrap((ShadowBytes + SpillBytes)),
            Tot = case ((RawTot band 15) =:= 0) of
                true -> RawTot;
                false -> al_wrap((RawTot + 8))
            end,
            St1_1 = case (Tot > 0) of
                true -> xa_be_x64_emit([12, 4, Tot], St);
                false -> St
            end,
            St2 = xa_be_x64_store_c_stack_args(Items, ShadowBytes, LocMap, Vmap, Fr, DataMap, St1_1),
            St3 = xa_be_x64_emit_c_reg_args(Items, Win64P, Nfixed, LocMap, Vmap, Fr, DataMap, St2),
            St4 = case ((not al_truthy(Win64P)) andalso (Nfixed > 0)) of
                true -> xa_be_x64_emit([4, 0, Nf], St3);
                false -> St3
            end,
            St5 = xa_be_x64_emit([9, CName], St4),
            St6 = case (Tot > 0) of
                true -> xa_be_x64_emit([11, 4, Tot], St5);
                false -> St5
            end,
            xa_be_x64_emit_recv_c_ret(Dsts, LocMap, Vmap, Fr, St6)
        end
    end.

%% Lower call.ext.raw: pure SysV C-ABI call with zero gs:, hp/hl, or TC[70056] access.
xa_be_x64_emit_call_ext_raw(Dsts, Args, LocMap, Vmap, Fr, Valtbl, DataMap, St) ->
    xa_be_x64_emit_call_ext_raw_td(Dsts, Args, LocMap, Vmap, Fr, Valtbl, DataMap, nil, St).

%% Emit pre-call host gs: swap for SysV call.ext (saving Alien TC at [rsp+fp-off+16] and skipping when host gs is 0
%% under standalone --out-obj via [rsp+fp-off+24]); uses wrgsbase when available or clobber-safe arch_prctl otherwise.
% local
xa_be_x64_emit_ext_gs_pre(FpOff, ZeroSkipP, Lpre, Lcall, St) ->
    _Th1 = St,
    _Th2 = xa_be_x64_emit([70, 11, 0], _Th1),
    _Th3 = xa_be_x64_emit([3, 4, al_wrap((FpOff + 16)), 11], _Th2),
    _Th4 = xa_be_x64_emit([70, 10, 70032], _Th3),
    _Th5 = xa_be_x64_emit_if(ZeroSkipP, [3, 4, al_wrap((FpOff + 24)), 10], _Th4),
    _Th6 = xa_be_x64_emit_if(ZeroSkipP, [28, 10, 10], _Th5),
    _Th7 = xa_be_x64_emit_if(ZeroSkipP, [5, "e", Lcall], _Th6),
    _Th8 = xa_be_x64_emit([16, 11, "rt_has_fsgsbase"], _Th7),
    _Th9 = xa_be_x64_emit([10, 11, 0], _Th8),
    _Th10 = xa_be_x64_emit([5, "e", Lpre], _Th9),
    _Th11 = xa_be_x64_emit([178, 10], _Th10),
    _Th12 = xa_be_x64_emit([7, Lcall], _Th11),
    _Th13 = xa_be_x64_emit([0, Lpre], _Th12),
    _Th14 = xa_be_x64_emit([18, 7], _Th13),
    _Th15 = xa_be_x64_emit([18, 6], _Th14),
    _Th16 = xa_be_x64_emit([18, 1], _Th15),
    _Th17 = xa_be_x64_emit([18, 2], _Th16),
    _Th18 = xa_be_x64_emit([4, 0, 158], _Th17),
    _Th19 = xa_be_x64_emit([4, 7, 4097], _Th18),
    _Th20 = xa_be_x64_emit([1, 6, 10], _Th19),
    _Th21 = xa_be_x64_emit([53], _Th20),
    _Th22 = xa_be_x64_emit([19, 2], _Th21),
    _Th23 = xa_be_x64_emit([19, 1], _Th22),
    _Th24 = xa_be_x64_emit([19, 6], _Th23),
    _Th25 = xa_be_x64_emit([19, 7], _Th24),
    xa_be_x64_emit([0, Lcall], _Th25).

%% Emit post-call Alien gs: restore from [rsp+fp-off+16] (skipping when [rsp+fp-off+24] is 0 under standalone --out-obj),
%% preserving return rax and xmm0 across wrgsbase or arch_prctl.
% local
xa_be_x64_emit_ext_gs_post(FpOff, ZeroSkipP, Lpost, Ldone, St) ->
    _Th1 = St,
    _Th2 = xa_be_x64_emit_if(ZeroSkipP, [2, 10, 4, al_wrap((FpOff + 24))], _Th1),
    _Th3 = xa_be_x64_emit_if(ZeroSkipP, [28, 10, 10], _Th2),
    _Th4 = xa_be_x64_emit_if(ZeroSkipP, [5, "e", Ldone], _Th3),
    _Th5 = xa_be_x64_emit([2, 10, 4, al_wrap((FpOff + 16))], _Th4),
    _Th6 = xa_be_x64_emit([16, 11, "rt_has_fsgsbase"], _Th5),
    _Th7 = xa_be_x64_emit([10, 11, 0], _Th6),
    _Th8 = xa_be_x64_emit([5, "e", Lpost], _Th7),
    _Th9 = xa_be_x64_emit([178, 10], _Th8),
    _Th10 = xa_be_x64_emit([7, Ldone], _Th9),
    _Th11 = xa_be_x64_emit([0, Lpost], _Th10),
    _Th12 = xa_be_x64_emit([3, 4, al_wrap((FpOff + 24)), 0], _Th11),
    _Th13 = xa_be_x64_emit([4, 0, 158], _Th12),
    _Th14 = xa_be_x64_emit([4, 7, 4097], _Th13),
    _Th15 = xa_be_x64_emit([1, 6, 10], _Th14),
    _Th16 = xa_be_x64_emit([53], _Th15),
    _Th17 = xa_be_x64_emit([2, 0, 4, al_wrap((FpOff + 24))], _Th16),
    xa_be_x64_emit([0, Ldone], _Th17).

%% Lower call.ext for target descriptor td: combined 16B frame (shadow + stack args + FP-segment node),
%% bypassing gs: save/restore under tc-r15 (Win64 and Android x86-64). Standalone --out-obj SysV skips both swaps
%% while the startup host gs: (TC[70032]) is 0 and swaps whenever it is non-zero, matching xa-be-x64-emit-call-ext.
xa_be_x64_emit_call_ext_td(Dsts, Args, LocMap, Vmap, Fr, Valtbl, DataMap, Td, St) ->
    CName = xa_air_v_callee_name(Args),
    Nfixed = xa_air_v_op_arg1(al_nth(1, Args)),
    Cargs = al_cdr(al_cdr(Args)),
    Win64P = case (not (Td =:= nil orelse Td =:= [])) of true -> xa_tgt_win64_abi_p(Td); false -> nil end,
    TcR15P = case (not (Td =:= nil orelse Td =:= [])) of true -> xa_tgt_tc_r15_p(Td); false -> nil end,
    ClsR = xa_be_x64_classify_c_args_loop(Cargs, Valtbl, Win64P, 0, 0, 0, 0, nil),
    Items = al_car(ClsR),
    Meta = al_cdr(ClsR),
    Nf = al_nth(1, Meta),
    SpillBytes = al_nth(2, Meta),
    Cmod = al_nth(2, St),
    LibP = case (not (Cmod =:= nil orelse Cmod =:= [])) of
        true ->
            xa_cmod_lib_mode_p(Cmod);
        false -> nil
    end,
    OutObjP = case (not (Cmod =:= nil orelse Cmod =:= [])) of
        true ->
            xa_cmod_out_obj_p(Cmod);
        false -> nil
    end,
    SwapGsP = case (al_truthy(LibP) orelse al_truthy(OutObjP)) of
        true ->
            (not al_truthy(TcR15P));
        false -> nil
    end,
    ZeroSkipP = case al_truthy(SwapGsP) of true -> (not al_truthy(LibP)); false -> nil end,
    case (xa_list_len(Cargs) > 16) of
        true -> error(("x64 call.ext exceeds 16-parameter FFI v2 limit: " ++ CName));
        false -> case ((not al_truthy(Win64P)) andalso (not al_truthy(TcR15P)) andalso (SpillBytes =:= 0)) of
            true -> xa_be_x64_emit_call_ext(Dsts, Args, LocMap, Vmap, Fr, Valtbl, DataMap, St);
            false -> ShadowBytes = case al_truthy(Win64P) of
                true -> 32;
                false -> 0
            end,
            FpOff = al_wrap((ShadowBytes + SpillBytes)),
            FpSegBytes = case al_truthy(SwapGsP) of
                true -> 32;
                false -> 16
            end,
            RawTot = al_wrap((FpOff + FpSegBytes)),
            Tot = case ((RawTot band 15) =:= 0) of
                true -> RawTot;
                false -> al_wrap((RawTot + 8))
            end,
            St1 = xa_be_x64_emit([12, 4, Tot], St),
            St2 = xa_be_x64_store_c_stack_args(Items, ShadowBytes, LocMap, Vmap, Fr, DataMap, St1),
            St3 = xa_be_x64_emit_c_reg_args(Items, Win64P, Nfixed, LocMap, Vmap, Fr, DataMap, St2),
            case al_truthy(SwapGsP) of
                true ->
                    LpreR = xa_be_x64_new_lbl(".Lext_prctl_pre_", St3),
                    Lpre = al_car(LpreR),
                    LcallR = xa_be_x64_new_lbl(".Lext_call_", al_cdr(LpreR)),
                    Lcall = al_car(LcallR),
                    LpostR = xa_be_x64_new_lbl(".Lext_prctl_post_", al_cdr(LcallR)),
                    Lpost = al_car(LpostR),
                    LdoneR = xa_be_x64_new_lbl(".Lext_done_", al_cdr(LpostR)),
                    Ldone = al_car(LdoneR),
                    St4 = begin
                        _Th1 = al_cdr(LdoneR),
                        _Th2 = xa_be_x64_emit([70, 11, 70056], _Th1),
                        _Th3 = xa_be_x64_emit([3, 4, FpOff, 11], _Th2),
                        _Th4 = xa_be_x64_emit([3, 4, al_wrap((FpOff + 8)), 5], _Th3),
                        _Th5 = xa_be_x64_emit([14, 11, 4, FpOff], _Th4),
                        _Th6 = xa_be_x64_emit([71, 70056, 11], _Th5),
                        _Th7 = xa_be_x64_emit([71, 70016, 12], _Th6),
                        _Th8 = xa_be_x64_emit([71, 70024, 13], _Th7),
                        xa_be_x64_emit_ext_gs_pre(FpOff, ZeroSkipP, Lpre, Lcall, _Th8)
                    end,
                    St5 = case (Nfixed > 0) of
                        true -> xa_be_x64_emit([4, 0, Nf], St4);
                        false -> St4
                    end,
                    St6 = begin
                        _Th1_1 = St5,
                        _Th2_1 = xa_be_x64_emit([9, CName], _Th1_1),
                        _Th3_1 = xa_be_x64_emit_ext_gs_post(FpOff, ZeroSkipP, Lpost, Ldone, _Th2_1),
                        _Th4_1 = xa_be_x64_emit([70, 12, 70016], _Th3_1),
                        _Th5_1 = xa_be_x64_emit([70, 13, 70024], _Th4_1),
                        _Th6_1 = xa_be_x64_emit([2, 11, 4, FpOff], _Th5_1),
                        _Th7_1 = xa_be_x64_emit([71, 70056, 11], _Th6_1),
                        xa_be_x64_emit([11, 4, Tot], _Th7_1)
                    end,
                    xa_be_x64_emit_recv_c_ret(Dsts, LocMap, Vmap, Fr, St6);
                false ->
                    St4_1 = begin
                        _Th1_2 = St3,
                        _Th2_2 = xa_be_x64_emit([70, 11, 70056], _Th1_2),
                        _Th3_2 = xa_be_x64_emit([3, 4, FpOff, 11], _Th2_2),
                        _Th4_2 = xa_be_x64_emit([3, 4, al_wrap((FpOff + 8)), 5], _Th3_2),
                        _Th5_2 = xa_be_x64_emit([14, 11, 4, FpOff], _Th4_2),
                        _Th6_2 = xa_be_x64_emit([71, 70056, 11], _Th5_2),
                        _Th7_2 = xa_be_x64_emit([71, 70016, 12], _Th6_2),
                        xa_be_x64_emit([71, 70024, 13], _Th7_2)
                    end,
                    St5_1 = case ((not al_truthy(Win64P)) andalso (Nfixed > 0)) of
                        true -> xa_be_x64_emit([4, 0, Nf], St4_1);
                        false -> St4_1
                    end,
                    St6_1 = begin
                        _Th1_3 = St5_1,
                        _Th2_3 = xa_be_x64_emit([9, CName], _Th1_3),
                        _Th3_3 = xa_be_x64_emit([70, 12, 70016], _Th2_3),
                        _Th4_3 = xa_be_x64_emit([70, 13, 70024], _Th3_3),
                        _Th5_3 = xa_be_x64_emit([2, 11, 4, FpOff], _Th4_3),
                        _Th6_3 = xa_be_x64_emit([71, 70056, 11], _Th5_3),
                        xa_be_x64_emit([11, 4, Tot], _Th6_3)
                    end,
                    xa_be_x64_emit_recv_c_ret(Dsts, LocMap, Vmap, Fr, St6_1)
            end
        end
    end.

%% Lower call.ext: flush hp/hl, chain FP-segment node on stack into TC[70056], swap host gs: in --out-obj/--lib mode,
%% call external C symbol with SysV 16B alignment, then restore gs:, hp/hl, and TC[70056]. A standalone --out-obj
%% skips both swaps while the host gs saved at startup (TC[70032]) is 0, the glibc default: C code that never set gs
%% does not read it, and the two wrgsbase (or arch_prctl syscalls) would otherwise cost every call 35 to 500 ns.
xa_be_x64_emit_call_ext(Dsts, Args, LocMap, Vmap, Fr, Valtbl, DataMap, St) ->
    CName = xa_air_v_callee_name(Args),
    Nfixed = xa_air_v_op_arg1(al_nth(1, Args)),
    Cargs = al_cdr(al_cdr(Args)),
    Cnts = xa_be_x64_count_c_args(Cargs, Valtbl, 0, 0),
    Ng = al_car(Cnts),
    Nf = al_cdr(Cnts),
    Cmod = al_nth(2, St),
    LibP = case (not (Cmod =:= nil orelse Cmod =:= [])) of
        true ->
            xa_cmod_lib_mode_p(Cmod);
        false -> nil
    end,
    SwapGsP = case LibP of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (not (Cmod =:= nil orelse Cmod =:= [])) of
                true ->
                    xa_cmod_out_obj_p(Cmod);
                false -> nil
            end
    end,
    ZeroSkipP = case al_truthy(SwapGsP) of true -> (not al_truthy(LibP)); false -> nil end,
    case ((Ng > 6) orelse (Nf > 8)) of
        true -> error(("x64 call.ext exceeds v1 register-only C-ABI limit (max 6 GPR, 8 FPR): " ++ CName));
        false ->
            St1 = xa_be_x64_emit_fixed_args_setup(Cargs, nil, Valtbl, LocMap, Vmap, Fr, DataMap, St),
            case al_truthy(SwapGsP) of
                true ->
                    LpreR = xa_be_x64_new_lbl(".Lext_prctl_pre_", St1),
                    Lpre = al_car(LpreR),
                    LcallR = xa_be_x64_new_lbl(".Lext_call_", al_cdr(LpreR)),
                    Lcall = al_car(LcallR),
                    LpostR = xa_be_x64_new_lbl(".Lext_prctl_post_", al_cdr(LcallR)),
                    Lpost = al_car(LpostR),
                    LdoneR = xa_be_x64_new_lbl(".Lext_done_", al_cdr(LpostR)),
                    Ldone = al_car(LdoneR),
                    St2 = begin
                        _Th1 = al_cdr(LdoneR),
                        _Th2 = xa_be_x64_emit([12, 4, 32], _Th1),
                        _Th3 = xa_be_x64_emit([70, 11, 70056], _Th2),
                        _Th4 = xa_be_x64_emit([3, 4, 0, 11], _Th3),
                        _Th5 = xa_be_x64_emit([3, 4, 8, 5], _Th4),
                        _Th6 = xa_be_x64_emit([71, 70056, 4], _Th5),
                        _Th7 = xa_be_x64_emit([71, 70016, 12], _Th6),
                        _Th8 = xa_be_x64_emit([71, 70024, 13], _Th7),
                        xa_be_x64_emit_ext_gs_pre(0, ZeroSkipP, Lpre, Lcall, _Th8)
                    end,
                    St3 = case (Nfixed > 0) of
                        true -> xa_be_x64_emit([4, 0, Nf], St2);
                        false -> St2
                    end,
                    St4 = begin
                        _Th1_1 = St3,
                        _Th2_1 = xa_be_x64_emit([9, CName], _Th1_1),
                        _Th3_1 = xa_be_x64_emit_ext_gs_post(0, ZeroSkipP, Lpost, Ldone, _Th2_1),
                        _Th4_1 = xa_be_x64_emit([70, 12, 70016], _Th3_1),
                        _Th5_1 = xa_be_x64_emit([70, 13, 70024], _Th4_1),
                        _Th6_1 = xa_be_x64_emit([2, 11, 4, 0], _Th5_1),
                        _Th7_1 = xa_be_x64_emit([71, 70056, 11], _Th6_1),
                        xa_be_x64_emit([11, 4, 32], _Th7_1)
                    end,
                    xa_be_x64_emit_recv_c_ret(Dsts, LocMap, Vmap, Fr, St4);
                false ->
                    St2_1 = begin
                        _Th1_2 = St1,
                        _Th2_2 = xa_be_x64_emit([12, 4, 16], _Th1_2),
                        _Th3_2 = xa_be_x64_emit([70, 11, 70056], _Th2_2),
                        _Th4_2 = xa_be_x64_emit([3, 4, 0, 11], _Th3_2),
                        _Th5_2 = xa_be_x64_emit([3, 4, 8, 5], _Th4_2),
                        _Th6_2 = xa_be_x64_emit([71, 70056, 4], _Th5_2),
                        _Th7_2 = xa_be_x64_emit([71, 70016, 12], _Th6_2),
                        xa_be_x64_emit([71, 70024, 13], _Th7_2)
                    end,
                    St3_1 = case (Nfixed > 0) of
                        true -> xa_be_x64_emit([4, 0, Nf], St2_1);
                        false -> St2_1
                    end,
                    St4_1 = begin
                        _Th1_3 = St3_1,
                        _Th2_3 = xa_be_x64_emit([9, CName], _Th1_3),
                        _Th3_3 = xa_be_x64_emit([70, 12, 70016], _Th2_3),
                        _Th4_3 = xa_be_x64_emit([70, 13, 70024], _Th3_3),
                        _Th5_3 = xa_be_x64_emit([2, 11, 4, 0], _Th4_3),
                        _Th6_3 = xa_be_x64_emit([71, 70056, 11], _Th5_3),
                        xa_be_x64_emit([11, 4, 16], _Th6_3)
                    end,
                    xa_be_x64_emit_recv_c_ret(Dsts, LocMap, Vmap, Fr, St4_1)
            end
    end.

%% `l.fmin` / `l.fmax` (exact `(a < b) ? a : b` / `(a > b) ? a : b`, the branchless f64 select the AIR-L pass
%% xa-air-opt-l-fminmax-fn fuses) as scalar `minsd` / `maxsd` (MIR 184 / 185) with `a` in the destination: SSE2
%% returns the second operand on NaN and on equal (signed-zero) operands, which is that select bit-for-bit. Not
%% commutative, so a `b` living in the destination register goes through a temp (xa-be-x64-emit-xmm-binop-ex).
xa_be_x64_emit_fminmax(Opstr, D0Xloc, Args, LocMap, Vmap, Fr, DataMap, St) ->
    xa_be_x64_emit_xmm_binop_ex(
        case (Opstr =:= "l.fmin") of
            true -> 184;
            false -> 185
        end,
        D0Xloc,
        al_nth(0, Args),
        al_nth(1, Args),
        LocMap,
        Vmap,
        Fr,
        DataMap,
        St,
        "f64",
        nil,
        nil
    ).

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

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

