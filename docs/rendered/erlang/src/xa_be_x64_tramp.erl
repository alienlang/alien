% [Alien pure view (erlang) | 126 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_be_x64_tramp_nil_slots/3, xa_be_x64_tramp_save_tc/4, xa_be_x64_tramp_restore_tc/4, xa_be_x64_tramp_emit_gs_restore/3, xa_be_x64_tramp_save_gprs/3, xa_be_x64_tramp_save_fprs/3, xa_be_x64_tramp_load_alien_args/3, xa_be_x64_tramp_unmarshal_ret/4, xa_be_x64_emit_export_c_tramp_lbl_opts/3, xa_be_x64_emit_export_c_tramp_lbl/3, xa_be_x64_emit_export_c_tramp/2, xa_be_x64_emit_eb_lifecycle_wrappers/1, xa_be_x64_emit_lib_lifecycle_wrappers_opt/2, xa_be_x64_emit_lib_lifecycle_wrappers/1, xa_be_x64_emit_pthread_start_tramp/1, xa_be_x64_emit_pthread_start_tramp_r15/1, xa_be_x64_emit_tc_r15_run_init/0, xa_be_x64_emit_posix_r15_lib_helpers/0, xa_be_x64_emit_win64_lib_helpers/0, xa_be_x64_standalone_cb_enter_sysv_ir/0, xa_be_x64_standalone_cb_enter_tcr15_ir/0, xa_be_x64_sa_anchor_ins/1, xa_be_x64_emit_x64_c_main/2, xa_be_x64_compile_fn_td_nhr/10, xa_be_x64_compile_fn_td_nogc/9, xa_be_x64_compile_fn_td/8, xa_be_x64_param_fty/1, xa_be_x64_tramp_marshal_args_sysv/8, xa_be_x64_tramp_marshal_args_win64/4, xa_be_x64_tramp_unmarshal_ret_off/4, xa_be_x64_win64_save_xmms/2, xa_be_x64_win64_restore_xmms/2, xa_be_x64_tramp_err_ret_onto/3, xa_be_x64_emit_export_c_tramp_win64_err/5, xa_be_x64_tramp_shared_helpers/1, xa_be_x64_tramp_sysv_entry_onto_opt/6, xa_be_x64_tramp_sysv_exit_onto_opt/8, xa_be_x64_tramp_sysv_catch_onto_opt/7, xa_be_x64_emit_export_c_tramp_sysv_v2_opt/7, xa_be_x64_emit_export_c_tramp_sysv_v2_err/6, xa_be_x64_count_param_tys/3, xa_be_x64_emit_export_c_tramp_lbl_td_opt/5, xa_be_x64_emit_export_c_tramp_lbl_td/4, xa_be_x64_tramp_catch_barrier_onto/2, xa_be_x64_tramp_clear_err_onto/2, xa_be_x64_pp_sld_lv_ctx/3, xa_be_x64_pp_sld_trap_call_p/1, xa_be_x64_pp_sld_dead_p/5, xa_be_x64_pp_sld_dead_lbl_p/6, xa_be_x64_pp_sink_ld32_cmp_ex/3, xa_be_x64_lc_rw_def/1, xa_be_x64_pp_lc_fma/3, xa_be_x64_pp_lc_stlf/3]).

%% Parse unsigned decimal integer in `s[i..end)`.
% local
xa_be_x64_tramp_dec_uint(S, I, End, Acc) ->
    case (I >= End) of
        true -> Acc;
        false ->
            xa_be_x64_tramp_dec_uint(
                S,
                al_wrap((I + 1)),
                End,
                al_wrap((al_wrap((Acc * 10)) + al_wrap((al_at(S, I) - 48))))
            )
    end.

%% Parse signed decimal integer in `s[i..end)` (optional leading `-` at `i` only).
% local
xa_be_x64_tramp_dec_int(S, I, End) ->
    case ((I < End) andalso (al_at(S, I) =:= 45)) of
        true -> al_wrap((0 - xa_be_x64_tramp_dec_uint(S, al_wrap((I + 1)), End, 0)));
        false -> xa_be_x64_tramp_dec_uint(S, I, End, 0)
    end.

%% Decode one space-separated instruction segment `s[i..end)` into `(op a1 ...)`.
%% Grammar: non-empty single-space-separated tokens where signed integers start with `0-9` or `-` followed by `0-9`,
%% and all other tokens are raw symbol/condition strings (no spaces, quotes, or `;`).
% local
xa_be_x64_tramp_dec_ins(S, I, End, Acc) ->
    case (I >= End) of
        true -> lists:reverse(Acc);
        false ->
            Sp = string_find(S, " ", I),
            Nx = case ((Sp < 0) orelse (Sp > End)) of
                true -> End;
                false -> Sp
            end,
            B0 = al_at(S, I),
            IsInt = case ((B0 >= 48) andalso (B0 =< 57)) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case (B0 =:= 45) of
                        true ->
                            case (al_wrap((I + 1)) < Nx) of
                                true ->
                                    begin
                                        B1 = al_at(S, al_wrap((I + 1))),
                                        ((B1 >= 48) andalso (B1 =< 57))
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end
            end,
            Tok = case al_truthy(IsInt) of
                true -> xa_be_x64_tramp_dec_int(S, I, Nx);
                false -> al_sub(S, I, Nx)
            end,
            xa_be_x64_tramp_dec_ins(S, al_wrap((Nx + 1)), End, al_cons(Tok, Acc))
    end.

%% Decode `;`-separated constant x86-64 IR instructions from compact string `spec` onto reversed accumulator `acc`.
% local
xa_be_x64_tramp_emit_const_loop(Spec, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            Sc = string_find(Spec, ";", I),
            End = case (Sc < 0) of
                true -> N;
                false -> Sc
            end,
            xa_be_x64_tramp_emit_const_loop(
                Spec,
                al_wrap((End + 1)),
                N,
                al_cons(xa_be_x64_tramp_dec_ins(Spec, I, End, nil), Acc)
            )
    end.

%% Append constant x86-64 IR instructions encoded in `spec` onto reversed accumulator `acc`.
% local
xa_be_x64_tramp_emit_const(Spec, Acc) ->
    xa_be_x64_tramp_emit_const_loop(Spec, 0, al_len(Spec), Acc).

%% Emit nil-fill (tagged 7) for all M counted GC slots [rbp-16 .. rbp-8*(M+1)] in one non-allocating block.
xa_be_x64_tramp_nil_slots(Idx, M, Acc) ->
    case (Idx >= M) of
        true -> Acc;
        false ->
            xa_be_x64_tramp_nil_slots(
                al_wrap((Idx + 1)),
                M,
                al_cons([142, 5, al_wrap((-16 - al_wrap((Idx * 8)))), 7], Acc)
            )
    end.

%% Save a list of TC offsets into [rbp + base-off - idx*8] onto reversed IR accumulator.
xa_be_x64_tramp_save_tc(Offs, Idx, BaseOff, Acc) ->
    case (Offs =:= nil orelse Offs =:= []) of
        true -> Acc;
        false ->
            TcOff = al_car(Offs),
            SlotOff = al_wrap((BaseOff - al_wrap((Idx * 8)))),
            _Th1 = Acc,
            _Th2 = al_cons([70, 11, TcOff], _Th1),
            _Th3 = al_cons([3, 5, SlotOff, 11], _Th2),
            xa_be_x64_tramp_save_tc(al_cdr(Offs), al_wrap((Idx + 1)), BaseOff, _Th3)
    end.

%% Restore a list of TC offsets from [rbp + base-off - idx*8] onto reversed IR accumulator.
xa_be_x64_tramp_restore_tc(Offs, Idx, BaseOff, Acc) ->
    case (Offs =:= nil orelse Offs =:= []) of
        true -> Acc;
        false ->
            TcOff = al_car(Offs),
            SlotOff = al_wrap((BaseOff - al_wrap((Idx * 8)))),
            _Th1 = Acc,
            _Th2 = al_cons([2, 11, 5, SlotOff], _Th1),
            _Th3 = al_cons([71, TcOff, 11], _Th2),
            xa_be_x64_tramp_restore_tc(al_cdr(Offs), al_wrap((Idx + 1)), BaseOff, _Th3)
    end.

%% Emit host gs: restoration sequence (restoring previous TC[70032] via tc in r11 and host old_gs) using
%% r10 = outer_c_rsp; skips TC[70032] store and wrgsbase / arch_prctl when old_gs == tc (already installed).
xa_be_x64_tramp_emit_gs_restore(Lprctl, Ldone, Acc) ->
    _Th1 = Acc,
    _Th2 = al_cons([2, 6, 10, 112], _Th1),
    _Th3 = xa_be_x64_tramp_emit_const("2 11 10 120;22 6 11", _Th2),
    _Th4 = al_cons([5, "e", Ldone], _Th3),
    _Th5 = xa_be_x64_tramp_emit_const("2 0 10 128;3 11 70032 0;16 11 rt_has_fsgsbase;28 11 11", _Th4),
    _Th6 = al_cons([5, "e", Lprctl], _Th5),
    _Th7 = al_cons([178, 6], _Th6),
    _Th8 = al_cons([7, Ldone], _Th7),
    _Th9 = al_cons([0, Lprctl], _Th8),
    _Th10 = al_cons([4, 0, 158], _Th9),
    _Th11 = al_cons([4, 7, 4097], _Th10),
    _Th12 = al_cons([53], _Th11),
    al_cons([0, Ldone], _Th12).

%% Emit tail host gs: restoration ending in `ret` (zero `jmp` on the fast FSGSBASE path), restoring TC[70032]
%% via `tc` (`r11`) only when `old_gs != tc`.
% local
xa_be_x64_tramp_emit_gs_restore_ret(Lprctl, Ldone, Acc) ->
    _Th1 = Acc,
    _Th2 = xa_be_x64_tramp_emit_const("2 6 10 112;2 11 10 120;22 6 11", _Th1),
    _Th3 = al_cons([5, "e", Ldone], _Th2),
    _Th4 = xa_be_x64_tramp_emit_const("2 0 10 128;3 11 70032 0;16 11 rt_has_fsgsbase;28 11 11", _Th3),
    _Th5 = al_cons([5, "e", Lprctl], _Th4),
    _Th6 = al_cons([178, 6], _Th5),
    _Th7 = al_cons([0, Ldone], _Th6),
    _Th8 = al_cons([21], _Th7),
    _Th9 = al_cons([0, Lprctl], _Th8),
    _Th10 = xa_be_x64_tramp_emit_const("4 0 158;4 7 4097;53", _Th9),
    al_cons([21], _Th10).

%% Save only the incoming C GPR argument registers (0..ngpr-1) into [rsp + 0..40].
xa_be_x64_tramp_save_gprs(I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            Reg = al_nth(I, [7, 6, 2, 1, 8, 9]),
            xa_be_x64_tramp_save_gprs(al_wrap((I + 1)), N, al_cons([3, 4, al_wrap((I * 8)), Reg], Acc))
    end.

%% Save only the incoming C XMM argument registers (0..nfpr-1) into [rsp + 48..104].
xa_be_x64_tramp_save_fprs(I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            xa_be_x64_tramp_save_fprs(
                al_wrap((I + 1)),
                N,
                al_cons([96, 4, al_wrap((48 + al_wrap((I * 8)))), I], Acc)
            )
    end.

%% Load marshaled Alien val arguments from GC slots [rbp - 16 - idx*8] into Alien SysV GPR arg registers (and gs:[512..] if >6 args).
xa_be_x64_tramp_load_alien_args(Idx, N, Acc) ->
    case (Idx >= N) of
        true ->
            case (N > 6) of
                true -> al_cons([150, 200, al_wrap((N - 6))], Acc);
                false -> Acc
            end;
        false ->
            SlotOff = al_wrap((-16 - al_wrap((Idx * 8)))),
            case (Idx < 6) of
                true ->
                    Reg = al_nth(Idx, [7, 6, 2, 1, 8, 9]),
                    xa_be_x64_tramp_load_alien_args(al_wrap((Idx + 1)), N, al_cons([2, Reg, 5, SlotOff], Acc));
                false ->
                    ExOff = al_wrap((512 + al_wrap((al_wrap((Idx - 6)) * 8)))),
                    _Th1 = Acc,
                    _Th2 = al_cons([2, 11, 5, SlotOff], _Th1),
                    _Th3 = al_cons([71, ExOff, 11], _Th2),
                    xa_be_x64_tramp_load_alien_args(al_wrap((Idx + 1)), N, _Th3)
            end
    end.

%% Emit return-value unmarshaling directly from `rax` into `[outer_c_rsp + 0]`, inlining register-only fixnum fast
%% paths for scalar returns (non-allocating `rt_ffi_val_to_*` slow fallbacks).
xa_be_x64_tramp_unmarshal_ret(RetTy, OuterOff, CSym, Acc) ->
    case (RetTy =:= "void") of
        true -> Acc;
        false -> case ((RetTy =:= "i64") orelse (RetTy =:= "int")) of
            true -> LSl = (".Ltramp_ri64s_" ++ CSym),
            LDn = (".Ltramp_ri64d_" ++ CSym),
            _Th1 = Acc,
            _Th2 = al_cons([13, 0, 7], _Th1),
            _Th3 = al_cons([5, "ne", LSl], _Th2),
            _Th4 = al_cons([36, 0, 3], _Th3),
            _Th5 = al_cons([7, LDn], _Th4),
            _Th6 = al_cons([0, LSl], _Th5),
            _Th7 = xa_be_x64_tramp_emit_const("1 7 0;9 rt_ffi_val_to_i64", _Th6),
            _Th8 = al_cons([0, LDn], _Th7),
            _Th9 = al_cons([2, 10, 5, OuterOff], _Th8),
            al_cons([3, 10, 0, 0], _Th9);
            false -> case ((RetTy =:= "u64") orelse (RetTy =:= "c-ptr")) of
                true -> LSl_1 = (".Ltramp_ru64s_" ++ CSym),
                LDn_1 = (".Ltramp_ru64d_" ++ CSym),
                _Th1_1 = Acc,
                _Th2_1 = al_cons([13, 0, 7], _Th1_1),
                _Th3_1 = al_cons([5, "ne", LSl_1], _Th2_1),
                _Th4_1 = al_cons([28, 0, 0], _Th3_1),
                _Th5_1 = al_cons([5, "l", LSl_1], _Th4_1),
                _Th6_1 = al_cons([36, 0, 3], _Th5_1),
                _Th7_1 = al_cons([7, LDn_1], _Th6_1),
                _Th8_1 = al_cons([0, LSl_1], _Th7_1),
                _Th9_1 = xa_be_x64_tramp_emit_const("1 7 0;9 rt_ffi_val_to_u64", _Th8_1),
                _Th10 = al_cons([0, LDn_1], _Th9_1),
                _Th11 = al_cons([2, 10, 5, OuterOff], _Th10),
                al_cons([3, 10, 0, 0], _Th11);
                false -> case (RetTy =:= "i32") of
                    true -> LSl_2 = (".Ltramp_ri32s_" ++ CSym),
                    LDn_2 = (".Ltramp_ri32d_" ++ CSym),
                    _Th1_2 = Acc,
                    _Th2_2 = al_cons([13, 0, 7], _Th1_2),
                    _Th3_2 = al_cons([5, "ne", LSl_2], _Th2_2),
                    _Th4_2 = xa_be_x64_tramp_emit_const("1 11 0;36 11 3;145 32 1 11;22 11 1", _Th3_2),
                    _Th5_2 = al_cons([5, "ne", LSl_2], _Th4_2),
                    _Th6_2 = al_cons([1, 0, 11], _Th5_2),
                    _Th7_2 = al_cons([7, LDn_2], _Th6_2),
                    _Th8_2 = al_cons([0, LSl_2], _Th7_2),
                    _Th9_2 = xa_be_x64_tramp_emit_const("1 7 0;9 rt_ffi_val_to_i32", _Th8_2),
                    _Th10_1 = al_cons([0, LDn_2], _Th9_2),
                    _Th11_1 = al_cons([2, 10, 5, OuterOff], _Th10_1),
                    al_cons([3, 10, 0, 0], _Th11_1);
                    false -> case (RetTy =:= "u32") of
                        true -> LSl_3 = (".Ltramp_ru32s_" ++ CSym),
                        LDn_3 = (".Ltramp_ru32d_" ++ CSym),
                        _Th1_3 = Acc,
                        _Th2_3 = al_cons([13, 0, 7], _Th1_3),
                        _Th3_3 = al_cons([5, "ne", LSl_3], _Th2_3),
                        _Th4_3 = xa_be_x64_tramp_emit_const("1 11 0;35 11 35;28 11 11", _Th3_3),
                        _Th5_3 = al_cons([5, "ne", LSl_3], _Th4_3),
                        _Th6_3 = al_cons([35, 0, 3], _Th5_3),
                        _Th7_3 = al_cons([7, LDn_3], _Th6_3),
                        _Th8_3 = al_cons([0, LSl_3], _Th7_3),
                        _Th9_3 = xa_be_x64_tramp_emit_const("1 7 0;9 rt_ffi_val_to_u32", _Th8_3),
                        _Th10_2 = al_cons([0, LDn_3], _Th9_3),
                        _Th11_2 = al_cons([2, 10, 5, OuterOff], _Th10_2),
                        al_cons([3, 10, 0, 0], _Th11_2);
                        false -> case (RetTy =:= "bool") of
                            true -> _Th1_4 = Acc,
                            _Th2_4 = xa_be_x64_tramp_emit_const("10 0 7;140 ne 0;141 0", _Th1_4),
                            _Th3_4 = al_cons([2, 10, 5, OuterOff], _Th2_4),
                            al_cons([3, 10, 0, 0], _Th3_4);
                            false -> case (RetTy =:= "f64") of
                                true -> _Th1_5 = Acc,
                                _Th2_5 = xa_be_x64_tramp_emit_const("1 7 0;9 rt_ffi_val_to_f64", _Th1_5),
                                _Th3_5 = al_cons([2, 10, 5, OuterOff], _Th2_5),
                                al_cons([96, 10, 0, 0], _Th3_5);
                                false -> case (RetTy =:= "f32") of
                                    true -> _Th1_6 = Acc,
                                    _Th2_6 = xa_be_x64_tramp_emit_const("1 7 0;9 rt_ffi_val_to_f64;117 0 0", _Th1_6),
                                    _Th3_6 = al_cons([2, 10, 5, OuterOff], _Th2_6),
                                    al_cons([115, 10, 0, 0], _Th3_6);
                                    false -> error(("xa-be-x64-emit-export-c-tramp: unsupported FFI return type: " ++ RetTy))
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Emit SysV gs: x86-64 C-ABI export trampoline IR by delegating to the unified FFI v2 trampoline.
xa_be_x64_emit_export_c_tramp_lbl_opts(ExportDecl, LibPfx, AlienFnLbl) ->
    xa_be_x64_emit_export_c_tramp_sysv_v2_err(
        xa_ffi_exp_c_sym(ExportDecl),
        case is_list(AlienFnLbl) of
            true -> AlienFnLbl;
            false -> al_str(xa_ffi_exp_alien_fn(ExportDecl))
        end,
        xa_ffi_exp_params(ExportDecl),
        al_str(xa_ffi_exp_ret(ExportDecl)),
        nil,
        xa_ffi_exp_on_error(ExportDecl)
    ).

%% Emit x86-64 C-ABI export trampoline IR for one export-c declaration targeting resolved AIR label alien-fn-lbl.
xa_be_x64_emit_export_c_tramp_lbl(ExportDecl, LibPfx, AlienFnLbl) ->
    xa_be_x64_emit_export_c_tramp_lbl_opts(ExportDecl, LibPfx, AlienFnLbl).

%% Emit x86-64 C-ABI export trampoline IR for one export-c declaration per §§5.3-5.4.
xa_be_x64_emit_export_c_tramp(ExportDecl, LibPfx) ->
    xa_be_x64_emit_export_c_tramp_lbl(ExportDecl, LibPfx, al_str(xa_ffi_exp_alien_fn(ExportDecl))).

%% Emit the 13 R2 ext-bytes C-ABI tail-jump wrappers with `--lib-prefix` applied.
xa_be_x64_emit_eb_lifecycle_wrappers(Pfx) ->
    [
        [0, (Pfx ++ "alien_ext_bytes_registry_init")],
        [7, "rt_lib_ext_bytes_registry_init"],
        [0, (Pfx ++ "alien_ext_bytes_bind_registry")],
        [7, "rt_lib_ext_bytes_bind_registry"],
        [0, (Pfx ++ "alien_ext_bytes_disable_host_reg")],
        [7, "rt_lib_ext_bytes_disable_host_reg"],
        [0, (Pfx ++ "alien_ext_bytes_set_va_cap")],
        [7, "rt_lib_ext_bytes_set_va_cap"],
        [0, (Pfx ++ "alien_ext_bytes_va_reserve")],
        [7, "rt_lib_ext_bytes_va_reserve"],
        [0, (Pfx ++ "alien_ext_bytes_va_release")],
        [7, "rt_lib_ext_bytes_va_release"],
        [0, (Pfx ++ "alien_ext_bytes_va_quarantine_raw")],
        [7, "rt_lib_ext_bytes_va_quarantine_raw"],
        [0, (Pfx ++ "alien_ext_bytes_register")],
        [7, "rt_lib_ext_bytes_register"],
        [0, (Pfx ++ "alien_ext_bytes_pin")],
        [7, "rt_lib_ext_bytes_pin"],
        [0, (Pfx ++ "alien_ext_bytes_unpin")],
        [7, "rt_lib_ext_bytes_unpin"],
        [0, (Pfx ++ "alien_ext_bytes_revoke")],
        [7, "rt_lib_ext_bytes_revoke"],
        [0, (Pfx ++ "alien_ext_bytes_force_revoke_tag")],
        [7, "rt_lib_ext_bytes_force_revoke_tag"],
        [0, (Pfx ++ "alien_ext_bytes_force_revoke_thread")],
        [7, "rt_lib_ext_bytes_force_revoke_thread"]
    ].

%% Emit the 6 core C-ABI library lifecycle wrappers (plus 13 R2 ext-bytes wrappers when `eb-p`), `rt_lib_enter`, and `rt_lib_run_init_on_tc`.
xa_be_x64_emit_lib_lifecycle_wrappers_opt(LibPfx, EbP) ->
    Pfx = case is_list(LibPfx) of
        true -> LibPfx;
        false -> ""
    end,
    xa_append_fast(
        case al_truthy(EbP) of
            true -> xa_be_x64_emit_eb_lifecycle_wrappers(Pfx);
            false -> nil
        end,
        xa_append_fast(
            [
                [0, (Pfx ++ "alien_abi_version")],
                [4, 0, 1],
                [21],
                [0, (Pfx ++ "alien_lib_init")],
                [7, "rt_lib_init"],
                [0, (Pfx ++ "alien_lib_thread_detach")],
                [7, "rt_lib_thread_detach"],
                [0, (Pfx ++ "alien_lib_thread_trim")],
                [7, "rt_lib_thread_trim"],
                [0, (Pfx ++ "alien_lib_shutdown")],
                [7, "rt_lib_shutdown"],
                [0, (Pfx ++ "alien_last_error")],
                [7, "rt_lib_last_error"],
                [0, "rt_lib_enter"],
                [12, 4, 8],
                [16, 0, "rt_lib_init_state"],
                [10, 0, 1],
                [5, "ne", ".Lrt_lib_enter_slow"],
                [16, 7, "rt_lib_tc_key"],
                [9, "pthread_getspecific"],
                [28, 0, 0],
                [5, "e", ".Lrt_lib_enter_slow"],
                [0, ".Lrt_lib_enter_got"],
                [16, 11, "rt_has_fsgsbase"],
                [28, 11, 11],
                [5, "e", ".Lrt_lib_enter_prctl"],
                [177, 2],
                [22, 0, 2],
                [5, "e", ".Lrt_lib_enter_gs_done"],
                [178, 0],
                [0, ".Lrt_lib_enter_gs_done"],
                [11, 4, 8],
                [21],
                [0, ".Lrt_lib_enter_slow"],
                [9, "rt_lib_attach_tc_slow"],
                [28, 0, 0],
                [5, "ne", ".Lrt_lib_enter_got"],
                [163, 2, 2],
                [11, 4, 8],
                [21],
                [0, ".Lrt_lib_enter_prctl"],
                [1, 8, 0],
                [12, 4, 16],
                [4, 0, 158],
                [4, 7, 4100],
                [1, 6, 4],
                [53],
                [2, 2, 4, 0],
                [22, 8, 2],
                [5, "e", ".Lrt_lib_enter_prdone"],
                [4, 0, 158],
                [4, 7, 4097],
                [1, 6, 8],
                [53],
                [2, 2, 4, 0],
                [0, ".Lrt_lib_enter_prdone"],
                [1, 0, 8],
                [11, 4, 24],
                [21],
                [0, "rt_lib_run_init_on_tc"],
                [18, 3],
                [18, 5],
                [18, 12],
                [18, 13],
                [18, 14],
                [18, 15],
                [12, 4, 24],
                [3, 4, 8, 7],
                [16, 11, "rt_has_fsgsbase"],
                [10, 11, 0],
                [5, "e", ".Lrt_init_gs_prctl"],
                [177, 2],
                [3, 4, 0, 2],
                [178, 7],
                [7, ".Lrt_init_gs_done"],
                [0, ".Lrt_init_gs_prctl"],
                [4, 0, 158],
                [4, 7, 4100],
                [1, 6, 4],
                [53],
                [4, 0, 158],
                [4, 7, 4097],
                [2, 6, 4, 8],
                [53],
                [0, ".Lrt_init_gs_done"],
                [2, 2, 4, 0],
                [71, 70032, 2],
                [70, 12, 70016],
                [70, 13, 70024],
                [4, 3, 7],
                [4, 14, 7],
                [4, 15, 7],
                [1, 10, 4],
                [20, 0],
                [1, 5, 4],
                [20, 0],
                [12, 4, 16],
                [3, 5, -16, 10],
                [71, 344, 5],
                [71, 352, 4],
                [15, 11, ".Lrt_init_catch"],
                [71, 360, 11],
                [150, 320, 3],
                [9, "rt_lib_init_globals_on_tc"],
                [71, 70016, 12],
                [71, 70024, 13],
                [2, 10, 5, -16],
                [1, 4, 10],
                [4, 3, 0],
                [7, ".Lrt_init_restore_gs"],
                [0, ".Lrt_init_catch"],
                [4, 3, 7],
                [4, 14, 7],
                [4, 15, 7],
                [1, 7, 0],
                [9, "rt_ffi_set_last_err_val"],
                [4, 7, 0],
                [9, "rt_ffi_cleanup_unwind"],
                [71, 70016, 12],
                [71, 70024, 13],
                [2, 10, 5, -16],
                [1, 4, 10],
                [4, 3, -1],
                [0, ".Lrt_init_restore_gs"],
                [2, 6, 4, 0],
                [16, 11, "rt_has_fsgsbase"],
                [10, 11, 0],
                [5, "e", ".Lrt_init_rs_prctl"],
                [178, 6],
                [7, ".Lrt_init_done"],
                [0, ".Lrt_init_rs_prctl"],
                [4, 0, 158],
                [4, 7, 4097],
                [53],
                [0, ".Lrt_init_done"],
                [1, 0, 3],
                [11, 4, 24],
                [19, 15],
                [19, 14],
                [19, 13],
                [19, 12],
                [19, 5],
                [19, 3],
                [21]
            ],
            xa_be_x64_emit_gs_run_trim_gc()
        )
    ).

%% Emit `%gs:` internal `rt_lib_run_trim_gc_on_tc(rdi=tc) -> 0/-1`: safely runs a major GC on an idle attached `--lib` TC.
% local
xa_be_x64_emit_gs_run_trim_gc() ->
    [
        [0, "rt_lib_run_trim_gc_on_tc"],
        [18, 3],
        [18, 5],
        [18, 12],
        [18, 13],
        [18, 14],
        [18, 15],
        [12, 4, 24],
        [3, 4, 8, 7],
        [16, 11, "rt_has_fsgsbase"],
        [10, 11, 0],
        [5, "e", ".Lrt_tgc_gs_prctl"],
        [177, 2],
        [3, 4, 0, 2],
        [178, 7],
        [7, ".Lrt_tgc_gs_done"],
        [0, ".Lrt_tgc_gs_prctl"],
        [4, 0, 158],
        [4, 7, 4100],
        [1, 6, 4],
        [53],
        [4, 0, 158],
        [4, 7, 4097],
        [2, 6, 4, 8],
        [53],
        [0, ".Lrt_tgc_gs_done"],
        [2, 2, 4, 0],
        [71, 70032, 2],
        [70, 12, 70016],
        [70, 13, 70024],
        [4, 3, 7],
        [4, 14, 7],
        [4, 15, 7],
        [1, 10, 4],
        [20, 0],
        [1, 5, 4],
        [20, 0],
        [12, 4, 16],
        [3, 5, -16, 10],
        [150, 200, 0],
        [150, 224, 0],
        [150, 208, 0],
        [150, 63392, 0],
        [71, 344, 5],
        [71, 352, 4],
        [15, 11, ".Lrt_tgc_catch"],
        [71, 360, 11],
        [150, 320, 3],
        [150, 70040, 1],
        [9, "rt_lib_trim_gc_body"],
        [71, 70016, 12],
        [71, 70024, 13],
        [150, 200, 0],
        [150, 224, 0],
        [150, 208, 0],
        [150, 70040, 0],
        [2, 10, 5, -16],
        [1, 4, 10],
        [4, 3, 0],
        [7, ".Lrt_tgc_restore_gs"],
        [0, ".Lrt_tgc_catch"],
        [4, 3, 7],
        [4, 14, 7],
        [4, 15, 7],
        [70, 5, 344],
        [70, 4, 352],
        [1, 7, 0],
        [9, "rt_ffi_set_last_err_val"],
        [70, 11, 73808],
        [71, 504, 11],
        [150, 208, 0],
        [150, 63392, 0],
        [150, 200, 0],
        [150, 224, 0],
        [150, 320, 3],
        [71, 70016, 12],
        [71, 70024, 13],
        [150, 70040, 0],
        [2, 10, 5, -16],
        [1, 4, 10],
        [4, 3, -1],
        [0, ".Lrt_tgc_restore_gs"],
        [2, 6, 4, 0],
        [16, 11, "rt_has_fsgsbase"],
        [10, 11, 0],
        [5, "e", ".Lrt_tgc_rs_prctl"],
        [178, 6],
        [7, ".Lrt_tgc_done"],
        [0, ".Lrt_tgc_rs_prctl"],
        [4, 0, 158],
        [4, 7, 4097],
        [53],
        [0, ".Lrt_tgc_done"],
        [1, 0, 3],
        [11, 4, 24],
        [19, 15],
        [19, 14],
        [19, 13],
        [19, 12],
        [19, 5],
        [19, 3],
        [21]
    ].

%% Compatibility wrapper emitting all 19 x86-64 `--lib` lifecycle wrappers (6 core + 13 ext-bytes).
xa_be_x64_emit_lib_lifecycle_wrappers(LibPfx) ->
    xa_be_x64_emit_lib_lifecycle_wrappers_opt(LibPfx, true).

%% Link a newly started standalone pthread's TC (`rbx`) into `rt_sa_thr_head` under `rt_sa_thr_lock`.
% local
xa_be_x64_pthread_sa_link_ir() ->
    [
        [3, 3, 70088, 4],
        [15, 11, "rt_sa_thr_lock"],
        [0, ".Lrt_thr_sa_lk1"],
        [4, 0, 1],
        [73, 11, 0, 0],
        [28, 0, 0],
        [5, "e", ".Lrt_thr_sa_in"],
        [75],
        [7, ".Lrt_thr_sa_lk1"],
        [0, ".Lrt_thr_sa_in"],
        [16, 10, "rt_sa_thr_head"],
        [3, 3, 70096, 10],
        [142, 3, 70104, 0],
        [28, 10, 10],
        [5, "e", ".Lrt_thr_sa_h1"],
        [3, 10, 70104, 3],
        [0, ".Lrt_thr_sa_h1"],
        [17, "rt_sa_thr_head", 3],
        [142, 11, 0, 0]
    ].

%% Unlink an exiting standalone pthread's TC (`rbx`) from `rt_sa_thr_head` under `rt_sa_thr_lock`.
% local
xa_be_x64_pthread_sa_unlink_ir() ->
    [
        [15, 11, "rt_sa_thr_lock"],
        [0, ".Lrt_thr_sa_lk2"],
        [4, 0, 1],
        [73, 11, 0, 0],
        [28, 0, 0],
        [5, "e", ".Lrt_thr_sa_out"],
        [75],
        [7, ".Lrt_thr_sa_lk2"],
        [0, ".Lrt_thr_sa_out"],
        [2, 10, 3, 70104],
        [2, 9, 3, 70096],
        [28, 10, 10],
        [5, "e", ".Lrt_thr_sa_unh"],
        [3, 10, 70096, 9],
        [7, ".Lrt_thr_sa_unn"],
        [0, ".Lrt_thr_sa_unh"],
        [17, "rt_sa_thr_head", 9],
        [0, ".Lrt_thr_sa_unn"],
        [28, 9, 9],
        [5, "e", ".Lrt_thr_sa_done"],
        [3, 9, 70104, 10],
        [0, ".Lrt_thr_sa_done"],
        [142, 3, 70096, 0],
        [142, 3, 70104, 0],
        [142, 11, 0, 0]
    ].

%% Emit SysV x86-64 pthread start trampoline (`rt_thr_pthread_start(void *desc)`), registering/unlinking the thread in
%% `rt_sa_thr_head` when `sa-p` (standalone object with export-c/ffi-callback) so standalone `rt_lib_enter` finds actors.
xa_be_x64_emit_pthread_start_tramp(SaP) ->
    xa_append_fast(
        [
            [0, "rt_thr_pthread_start"],
            [18, 3],
            [18, 5],
            [18, 12],
            [18, 13],
            [18, 14],
            [18, 15],
            [12, 4, 24],
            [3, 4, 8, 7],
            [2, 3, 7, 16],
            [3, 3, 0, 3],
            [2, 0, 7, 24],
            [3, 3, 70032, 0],
            [16, 11, "rt_has_fsgsbase"],
            [10, 11, 0],
            [5, "e", ".Lrt_thr_start_prctl"],
            [178, 3],
            [7, ".Lrt_thr_start_gs"],
            [0, ".Lrt_thr_start_prctl"],
            [4, 0, 158],
            [4, 7, 4097],
            [1, 6, 3],
            [53],
            [0, ".Lrt_thr_start_gs"],
            [70, 12, 16],
            [70, 13, 24],
            [70, 0, 504],
            [10, 0, 0],
            [5, "ne", ".Lrt_thr_start_slok"],
            [1, 0, 4],
            [12, 0, 262144],
            [71, 504, 0],
            [0, ".Lrt_thr_start_slok"]
        ],
        xa_append_fast(
            case al_truthy(SaP) of
                true -> xa_be_x64_pthread_sa_link_ir();
                false -> nil
            end,
            xa_append_fast(
                [
                    [2, 10, 4, 8],
                    [2, 0, 10, 0],
                    [2, 7, 10, 8],
                    [4, 5, 0],
                    [4, 3, 7],
                    [4, 14, 7],
                    [4, 15, 7],
                    [59, 0],
                    [70, 3, 0]
                ],
                xa_append_fast(
                    case al_truthy(SaP) of
                        true -> xa_be_x64_pthread_sa_unlink_ir();
                        false -> nil
                    end,
                    [
                        [2, 6, 3, 70032],
                        [16, 11, "rt_has_fsgsbase"],
                        [10, 11, 0],
                        [5, "e", ".Lrt_thr_end_prctl"],
                        [178, 6],
                        [7, ".Lrt_thr_end_gs"],
                        [0, ".Lrt_thr_end_prctl"],
                        [4, 0, 158],
                        [4, 7, 4097],
                        [53],
                        [0, ".Lrt_thr_end_gs"],
                        [11, 4, 24],
                        [19, 15],
                        [19, 14],
                        [19, 13],
                        [19, 12],
                        [19, 5],
                        [19, 3],
                        [163, 0, 0],
                        [21]
                    ]
                )
            )
        )
    ).

%% Emit Linux tc-r15 pthread start trampoline (`rt_thr_pthread_start(void *desc)`): pins r15=tc with zero %gs,
%% rdgsbase, wrgsbase, or arch_prctl touches and never scrubs r15=7.
xa_be_x64_emit_pthread_start_tramp_r15(SaP) ->
    xa_append_fast(
        [
            [0, "rt_thr_pthread_start"],
            [18, 3],
            [18, 5],
            [18, 12],
            [18, 13],
            [18, 14],
            [18, 15],
            [12, 4, 24],
            [3, 4, 8, 7],
            [2, 15, 7, 16],
            [3, 15, 0, 15],
            [2, 0, 7, 24],
            [3, 15, 70032, 0],
            [70, 12, 16],
            [70, 13, 24],
            [70, 0, 504],
            [10, 0, 0],
            [5, "ne", ".Lrt_thr_start_slok"],
            [1, 0, 4],
            [12, 0, 262144],
            [71, 504, 0],
            [0, ".Lrt_thr_start_slok"]
        ],
        xa_append_fast(
            case al_truthy(SaP) of
                true -> al_cons([1, 3, 15], xa_be_x64_pthread_sa_link_ir());
                false -> nil
            end,
            xa_append_fast(
                [[2, 10, 4, 8], [2, 0, 10, 0], [2, 7, 10, 8], [4, 5, 0], [4, 3, 7], [4, 14, 7], [59, 0]],
                xa_append_fast(
                    case al_truthy(SaP) of
                        true -> al_cons([1, 3, 15], xa_be_x64_pthread_sa_unlink_ir());
                        false -> nil
                    end,
                    [[11, 4, 24], [19, 15], [19, 14], [19, 13], [19, 12], [19, 5], [19, 3], [163, 0, 0], [21]]
                )
            )
        )
    ).

%% Emit tc-r15 internal `rt_lib_run_init_on_tc(rdi=tc) -> 0/-1` (shared by POSIX tc-r15 and Win64).
xa_be_x64_emit_tc_r15_run_init() ->
    [
        [0, "rt_lib_run_init_on_tc"],
        [18, 3],
        [18, 5],
        [18, 12],
        [18, 13],
        [18, 14],
        [18, 15],
        [12, 4, 8],
        [1, 5, 4],
        [1, 15, 7],
        [70, 12, 70016],
        [70, 13, 70024],
        [4, 3, 7],
        [4, 14, 7],
        [1, 10, 4],
        [4, 11, 0],
        [3, 4, 0, 11],
        [20, 0],
        [12, 4, 24],
        [3, 5, -16, 10],
        [71, 344, 5],
        [71, 352, 4],
        [15, 11, ".Lrt_init_catch"],
        [71, 360, 11],
        [150, 320, 3],
        [9, "rt_lib_init_globals_on_tc"],
        [71, 70016, 12],
        [71, 70024, 13],
        [2, 10, 5, -16],
        [1, 4, 10],
        [4, 0, 0],
        [7, ".Lrt_init_done"],
        [0, ".Lrt_init_catch"],
        [4, 3, 7],
        [4, 14, 7],
        [1, 7, 0],
        [9, "rt_ffi_set_last_err_val"],
        [4, 7, 0],
        [9, "rt_ffi_cleanup_unwind"],
        [71, 70016, 12],
        [71, 70024, 13],
        [2, 10, 5, -16],
        [1, 4, 10],
        [4, 0, -1],
        [0, ".Lrt_init_done"],
        [11, 4, 8],
        [19, 15],
        [19, 14],
        [19, 13],
        [19, 12],
        [19, 5],
        [19, 3],
        [21],
        [0, "rt_lib_run_trim_gc_on_tc"],
        [18, 3],
        [18, 5],
        [18, 12],
        [18, 13],
        [18, 14],
        [18, 15],
        [12, 4, 8],
        [1, 15, 7],
        [70, 12, 70016],
        [70, 13, 70024],
        [4, 3, 7],
        [4, 14, 7],
        [1, 10, 4],
        [20, 0],
        [1, 5, 4],
        [20, 0],
        [12, 4, 16],
        [3, 5, -16, 10],
        [150, 200, 0],
        [150, 224, 0],
        [150, 208, 0],
        [150, 63392, 0],
        [71, 344, 5],
        [71, 352, 4],
        [15, 11, ".Lrt_tgc_catch"],
        [71, 360, 11],
        [150, 320, 3],
        [150, 70040, 1],
        [9, "rt_lib_trim_gc_body"],
        [71, 70016, 12],
        [71, 70024, 13],
        [150, 200, 0],
        [150, 224, 0],
        [150, 208, 0],
        [150, 70040, 0],
        [2, 10, 5, -16],
        [1, 4, 10],
        [4, 0, 0],
        [7, ".Lrt_tgc_done"],
        [0, ".Lrt_tgc_catch"],
        [4, 3, 7],
        [4, 14, 7],
        [70, 5, 344],
        [70, 4, 352],
        [1, 7, 0],
        [9, "rt_ffi_set_last_err_val"],
        [70, 11, 73808],
        [71, 504, 11],
        [150, 208, 0],
        [150, 63392, 0],
        [150, 200, 0],
        [150, 224, 0],
        [150, 320, 3],
        [71, 70016, 12],
        [71, 70024, 13],
        [150, 70040, 0],
        [2, 10, 5, -16],
        [1, 4, 10],
        [4, 0, -1],
        [0, ".Lrt_tgc_done"],
        [11, 4, 8],
        [19, 15],
        [19, 14],
        [19, 13],
        [19, 12],
        [19, 5],
        [19, 3],
        [21]
    ].

%% Emit POSIX tc-r15 internal `rt_lib_enter` (inline rt_lib_init_state==1 -> pthread_getspecific fast path,
%% tail-jumping to rt_lib_attach_tc_slow on miss; zero %gs/FSGSBASE/arch_prctl) and `rt_lib_run_init_on_tc`.
xa_be_x64_emit_posix_r15_lib_helpers() ->
    xa_append_fast(
        [
            [0, "rt_lib_enter"],
            [12, 4, 8],
            [16, 0, "rt_lib_init_state"],
            [10, 0, 1],
            [5, "ne", ".Lrt_lib_enter_slow"],
            [16, 7, "rt_lib_tc_key"],
            [9, "pthread_getspecific"],
            [28, 0, 0],
            [5, "e", ".Lrt_lib_enter_slow"],
            [11, 4, 8],
            [21],
            [0, ".Lrt_lib_enter_slow"],
            [11, 4, 8],
            [7, "rt_lib_attach_tc_slow"]
        ],
        xa_be_x64_emit_tc_r15_run_init()
    ).

%% Emit Win64 COFF internal `rt_lib_enter` (inline rt_lib_init_state==1 -> TlsGetValue(rcx) with 32B shadow space
%% + 8B alignment, tail-jumping to rt_lib_attach_tc_slow on miss; called inside GetLastError/SetLastError) and
%% `rt_lib_run_init_on_tc`.
xa_be_x64_emit_win64_lib_helpers() ->
    xa_append_fast(
        [
            [0, "rt_lib_enter"],
            [12, 4, 40],
            [16, 0, "rt_lib_init_state"],
            [10, 0, 1],
            [5, "ne", ".Lrt_lib_enter_slow"],
            [16, 1, "rt_lib_tc_key"],
            [9, "TlsGetValue"],
            [28, 0, 0],
            [5, "e", ".Lrt_lib_enter_slow"],
            [11, 4, 40],
            [21],
            [0, ".Lrt_lib_enter_slow"],
            [11, 4, 40],
            [7, "rt_lib_attach_tc_slow"]
        ],
        xa_be_x64_emit_tc_r15_run_init()
    ).

%% Emit SysV standalone `rt_lib_enter` stub: checks the main-thread stack anchor (`rt_sa_main_tc`/`rt_sa_main_sp_hi`)
%% lock-free and falls back to live spawned threads in `rt_sa_thr_head` under `rt_sa_thr_lock`, returning `old_gs` in
%% `rdx` and installing `gs: = tc` when needed (failing closed with 0 on foreign pthreads and before `main`).
xa_be_x64_standalone_cb_enter_sysv_ir() ->
    [
        [0, "rt_lib_enter"],
        [16, 0, "rt_sa_main_tc"],
        [10, 0, 0],
        [5, "e", ".Lrt_sa_enter_fail"],
        [16, 1, "rt_sa_main_sp_hi"],
        [22, 4, 1],
        [5, "ae", ".Lrt_sa_enter_thr"],
        [2, 1, 0, 504],
        [12, 1, 65536],
        [5, "b", ".Lrt_sa_enter_ok"],
        [22, 4, 1],
        [5, "ae", ".Lrt_sa_enter_ok"],
        [0, ".Lrt_sa_enter_thr"],
        [16, 0, "rt_sa_thr_head"],
        [28, 0, 0],
        [5, "e", ".Lrt_sa_enter_fail"],
        [15, 11, "rt_sa_thr_lock"],
        [0, ".Lrt_sa_enter_lk"],
        [4, 1, 1],
        [73, 11, 0, 1],
        [28, 1, 1],
        [5, "e", ".Lrt_sa_enter_scan"],
        [75],
        [7, ".Lrt_sa_enter_lk"],
        [0, ".Lrt_sa_enter_scan"],
        [16, 0, "rt_sa_thr_head"],
        [0, ".Lrt_sa_enter_lp"],
        [28, 0, 0],
        [5, "e", ".Lrt_sa_enter_unlk_fail"],
        [2, 1, 0, 70088],
        [22, 4, 1],
        [5, "ae", ".Lrt_sa_enter_nxt"],
        [2, 1, 0, 504],
        [12, 1, 65536],
        [5, "b", ".Lrt_sa_enter_found"],
        [22, 4, 1],
        [5, "ae", ".Lrt_sa_enter_found"],
        [0, ".Lrt_sa_enter_nxt"],
        [2, 0, 0, 70096],
        [7, ".Lrt_sa_enter_lp"],
        [0, ".Lrt_sa_enter_found"],
        [142, 11, 0, 0],
        [0, ".Lrt_sa_enter_ok"],
        [16, 11, "rt_has_fsgsbase"],
        [10, 11, 0],
        [5, "e", ".Lrt_sa_enter_prctl"],
        [177, 2],
        [22, 2, 0],
        [5, "e", ".Lrt_sa_enter_ret"],
        [178, 0],
        [0, ".Lrt_sa_enter_ret"],
        [21],
        [0, ".Lrt_sa_enter_prctl"],
        [1, 8, 0],
        [12, 4, 16],
        [4, 0, 158],
        [4, 7, 4100],
        [1, 6, 4],
        [53],
        [2, 2, 4, 0],
        [22, 2, 8],
        [5, "e", ".Lrt_sa_enter_prdone"],
        [4, 0, 158],
        [4, 7, 4097],
        [1, 6, 8],
        [53],
        [2, 2, 4, 0],
        [0, ".Lrt_sa_enter_prdone"],
        [1, 0, 8],
        [11, 4, 16],
        [21],
        [0, ".Lrt_sa_enter_unlk_fail"],
        [142, 11, 0, 0],
        [0, ".Lrt_sa_enter_fail"],
        [163, 0, 0],
        [163, 2, 2],
        [21]
    ].

%% Emit tc-r15/Win64 standalone `rt_lib_enter` stub checking the registered main-thread stack range lock-free.
xa_be_x64_standalone_cb_enter_tcr15_ir() ->
    [
        [0, "rt_lib_enter"],
        [16, 0, "rt_sa_main_tc"],
        [10, 0, 0],
        [5, "e", ".Lrt_sa_enter_fail"],
        [16, 1, "rt_sa_main_sp_hi"],
        [22, 4, 1],
        [5, "ae", ".Lrt_sa_enter_fail"],
        [2, 1, 0, 504],
        [12, 1, 65536],
        [5, "b", ".Lrt_sa_enter_ok"],
        [22, 4, 1],
        [5, "b", ".Lrt_sa_enter_fail"],
        [0, ".Lrt_sa_enter_ok"],
        [21],
        [0, ".Lrt_sa_enter_fail"],
        [4, 0, 0],
        [21]
    ].

%% Return the x86-64 IR instructions that store the main TC (`r15` under tc-r15/Win64, else `gs:[0]`) and main rsp.
xa_be_x64_sa_anchor_ins(TcR15P) ->
    case al_truthy(TcR15P) of
        true -> [[17, "rt_sa_main_tc", 15], [17, "rt_sa_main_sp_hi", 4]];
        false -> [[70, 0, 0], [17, "rt_sa_main_tc", 0], [17, "rt_sa_main_sp_hi", 4]]
    end.

%% Emit C-ABI main(argc, argv) wrapper for x86-64-linux --out-obj standalone (non---lib) executables.
xa_be_x64_emit_x64_c_main(EntryFnLbl, NurseryBytes) ->
    A0 = [
        [0, "main"],
        [18, 3],
        [18, 5],
        [18, 12],
        [18, 13],
        [18, 14],
        [18, 15],
        [12, 4, 40],
        [3, 4, 0, 7],
        [3, 4, 8, 6],
        [9, "rt_pal_init_fsgsbase"],
        [4, 7, 131072],
        [9, "rt_pal_mmap_anon_raw"],
        [10, 0, 0],
        [5, "le", ".Lx64_cmain_fail"],
        [3, 4, 24, 0],
        [3, 0, 0, 0],
        [16, 11, "rt_has_fsgsbase"],
        [10, 11, 0],
        [5, "e", ".Lx64_cmain_prctl"],
        [177, 2],
        [3, 4, 16, 2],
        [178, 0],
        [7, ".Lx64_cmain_gs_ok"],
        [0, ".Lx64_cmain_prctl"],
        [4, 0, 158],
        [4, 7, 4100],
        [1, 6, 4],
        [11, 6, 16],
        [53],
        [4, 0, 158],
        [4, 7, 4097],
        [2, 6, 4, 24],
        [53],
        [0, ".Lx64_cmain_gs_ok"],
        [2, 2, 4, 16],
        [71, 70032, 2],
        [1, 0, 4],
        [12, 0, 6291456],
        [71, 504, 0],
        [2, 7, 4, 0],
        [2, 6, 4, 8],
        [4, 2, NurseryBytes],
        [9, "rt_init_main_tc"],
        [70, 12, 70016],
        [70, 13, 70024],
        [4, 3, 7],
        [4, 14, 7],
        [4, 15, 7],
        [20, 0],
        [1, 5, 4],
        [20, 0],
        [9, "xa_init_program"]
    ],
    A1 = case (is_list(EntryFnLbl) andalso (al_len(EntryFnLbl) > 0)) of
        true -> xa_append_fast(A0, [[9, "rt_freeze_const_globals"], [9, EntryFnLbl]]);
        false -> xa_append_fast(A0, [[163, 0, 0]])
    end,
    A2 = [
        [1, 11, 0],
        [31, 11, 7],
        [10, 11, 0],
        [5, "ne", ".Lx64_cmain_zret"],
        [36, 0, 3],
        [7, ".Lx64_cmain_ret"],
        [0, ".Lx64_cmain_zret"],
        [163, 0, 0],
        [0, ".Lx64_cmain_ret"],
        [1, 3, 0],
        [11, 4, 16],
        [2, 6, 4, 16],
        [16, 11, "rt_has_fsgsbase"],
        [10, 11, 0],
        [5, "e", ".Lx64_cmain_rs_prctl"],
        [178, 6],
        [7, ".Lx64_cmain_done"],
        [0, ".Lx64_cmain_rs_prctl"],
        [4, 0, 158],
        [4, 7, 4097],
        [53],
        [0, ".Lx64_cmain_done"],
        [1, 0, 3],
        [11, 4, 40],
        [19, 15],
        [19, 14],
        [19, 13],
        [19, 12],
        [19, 5],
        [19, 3],
        [21],
        [0, ".Lx64_cmain_fail"],
        [4, 0, 1],
        [11, 4, 40],
        [19, 15],
        [19, 14],
        [19, 13],
        [19, 12],
        [19, 5],
        [19, 3],
        [21]
    ],
    xa_append_fast(A1, A2).

%% Compile one AIR-L function to x86-64 IR with explicit RA target, target descriptor td, nogc set, and no-heap-regs context.
xa_be_x64_compile_fn_td_nhr(Fn, FnLblMap, DataMap, Cmod, FastRaP, CheckP, RaTgt, Td, NogcFns, NhrCtx) ->
    WideSite = xa_be_x64_wide_abi_site(Fn),
    case (WideSite =:= nil orelse WideSite =:= []) of
        true ->
            xa_be_x64_compile_fn_ra_sv_td_nhr(
                Fn,
                FnLblMap,
                DataMap,
                Cmod,
                FastRaP,
                CheckP,
                RaTgt,
                nil,
                Td,
                NogcFns,
                NhrCtx
            );
        false -> xa_air_err(("x64 SIMD: 256-bit vector crosses a function boundary as " ++ (WideSite ++ (" in " ++ al_str(xa_air_fn_name(Fn))))))
    end.

%% Compile one AIR-L function to x86-64 IR with explicit RA target and target descriptor td.
xa_be_x64_compile_fn_td_nogc(Fn, FnLblMap, DataMap, Cmod, FastRaP, CheckP, RaTgt, Td, NogcFns) ->
    xa_be_x64_compile_fn_td_nhr(Fn, FnLblMap, DataMap, Cmod, FastRaP, CheckP, RaTgt, Td, NogcFns, local).

%% Compile one AIR-L function to x86-64 IR with explicit RA target and target descriptor td.
xa_be_x64_compile_fn_td(Fn, FnLblMap, DataMap, Cmod, FastRaP, CheckP, RaTgt, Td) ->
    xa_be_x64_compile_fn_td_nogc(Fn, FnLblMap, DataMap, Cmod, FastRaP, CheckP, RaTgt, Td, nil).

%% Extract FFI type string from a parameter entry (supporting (name . ty), (name ty), or bare ty).
xa_be_x64_param_fty(P) ->
    case (not (is_list(P) andalso P =/= [])) of
        true -> al_str(P);
        false -> case al_pairp(al_cdr(P)) of
            true -> al_str(al_car(al_cdr(P)));
            false -> al_str(al_cdr(P))
        end
    end.

%% Emit SysV FFI v2 argument marshaling tracking `r10` liveness across inline scalar args (reloading `r10`
%% only after slow-path or heap-allocating calls) and placing the final register arg (`idx < 6`) directly into
%% its target SysV register to avoid a store-to-load stall before `call alien-fn`.
% local
xa_be_x64_tramp_marshal_args_sysv_go(Params, Idx, Gi, Fi, So, OuterOff, CSym, R10LiveP, Acc) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> Acc;
        false ->
            Fty = xa_be_x64_param_fty(al_car(Params)),
            Rest = al_cdr(Params),
            MoreP = (is_list(Rest) andalso Rest =/= []),
            LastRegP = ((Rest =:= nil orelse Rest =:= []) andalso (Idx < 6)),
            DstReg = case al_truthy(LastRegP) of
                true -> al_nth(Idx, [7, 6, 2, 1, 8, 9]);
                false -> -1
            end,
            GcOff = al_wrap((-16 - al_wrap((Idx * 8)))),
            IsFp = ((Fty =:= "f64") orelse (Fty =:= "f32")),
            InStack = case al_truthy(IsFp) of
                true -> (Fi >= 8);
                false -> (Gi >= 6)
            end,
            SrcOff = case al_truthy(InStack) of
                true -> al_wrap((208 + So));
                false -> case al_truthy(IsFp) of
                    true -> al_wrap((48 + al_wrap((Fi * 8))));
                    false -> al_wrap((Gi * 8))
                end
            end,
            Ngi = case (al_truthy(IsFp) orelse al_truthy(InStack)) of
                true -> Gi;
                false -> al_wrap((Gi + 1))
            end,
            Nfi = case ((not al_truthy(IsFp)) orelse al_truthy(InStack)) of
                true -> Fi;
                false -> al_wrap((Fi + 1))
            end,
            Nso = case al_truthy(InStack) of
                true -> al_wrap((So + 8));
                false -> So
            end,
            A0 = case al_truthy(R10LiveP) of
                true -> Acc;
                false -> al_cons([2, 10, 5, OuterOff], Acc)
            end,
            case ((Fty =:= "i64") orelse (Fty =:= "int")) of
                true -> LDn = (".Ltramp_ai64_" ++ (CSym ++ ("_" ++ al_str(Idx)))),
                A1 = begin
                    _Th1 = A0,
                    _Th2 = al_cons([2, 7, 10, SrcOff], _Th1),
                    _Th3 = xa_be_x64_tramp_emit_const("1 0 7;34 0 3;1 11 0;36 11 3;22 7 11", _Th2),
                    _Th4 = al_cons([5, "e", LDn], _Th3),
                    al_cons([9, "rt_ffi_i64_to_val"], _Th4)
                end,
                A2 = case al_truthy(MoreP) of
                    true -> al_cons([2, 10, 5, OuterOff], A1);
                    false -> A1
                end,
                A3 = al_cons([0, LDn], A2),
                A4 = case al_truthy(LastRegP) of
                    true -> al_cons([1, DstReg, 0], A3);
                    false -> al_cons([3, 5, GcOff, 0], A3)
                end,
                xa_be_x64_tramp_marshal_args_sysv_go(
                    Rest,
                    al_wrap((Idx + 1)),
                    Ngi,
                    Nfi,
                    Nso,
                    OuterOff,
                    CSym,
                    true,
                    A4
                );
                false -> case ((Fty =:= "u64") orelse (Fty =:= "c-ptr")) of
                    true -> LDn_1 = (".Ltramp_au64_" ++ (CSym ++ ("_" ++ al_str(Idx)))),
                    A1_1 = begin
                        _Th1_1 = A0,
                        _Th2_1 = al_cons([2, 7, 10, SrcOff], _Th1_1),
                        _Th3_1 = xa_be_x64_tramp_emit_const("1 11 7;35 11 60;1 0 7;34 0 3;28 11 11", _Th2_1),
                        _Th4_1 = al_cons([5, "e", LDn_1], _Th3_1),
                        al_cons([9, "rt_ffi_u64_to_val"], _Th4_1)
                    end,
                    A2_1 = case al_truthy(MoreP) of
                        true -> al_cons([2, 10, 5, OuterOff], A1_1);
                        false -> A1_1
                    end,
                    A3_1 = al_cons([0, LDn_1], A2_1),
                    A4_1 = case al_truthy(LastRegP) of
                        true -> al_cons([1, DstReg, 0], A3_1);
                        false -> al_cons([3, 5, GcOff, 0], A3_1)
                    end,
                    xa_be_x64_tramp_marshal_args_sysv_go(
                        Rest,
                        al_wrap((Idx + 1)),
                        Ngi,
                        Nfi,
                        Nso,
                        OuterOff,
                        CSym,
                        true,
                        A4_1
                    );
                    false -> case (Fty =:= "i32") of
                        true -> R = case al_truthy(LastRegP) of
                            true -> DstReg;
                            false -> 0
                        end,
                        A1_2 = begin
                            _Th1_2 = A0,
                            _Th2_2 = al_cons([2, R, 10, SrcOff], _Th1_2),
                            _Th3_2 = al_cons([145, 32, R, R], _Th2_2),
                            al_cons([34, R, 3], _Th3_2)
                        end,
                        A2_2 = case al_truthy(LastRegP) of
                            true -> A1_2;
                            false -> al_cons([3, 5, GcOff, 0], A1_2)
                        end,
                        xa_be_x64_tramp_marshal_args_sysv_go(
                            Rest,
                            al_wrap((Idx + 1)),
                            Ngi,
                            Nfi,
                            Nso,
                            OuterOff,
                            CSym,
                            true,
                            A2_2
                        );
                        false -> case (Fty =:= "u32") of
                            true -> R_1 = case al_truthy(LastRegP) of
                                true -> DstReg;
                                false -> 0
                            end,
                            A1_3 = begin
                                _Th1_3 = A0,
                                _Th2_3 = al_cons([2, R_1, 10, SrcOff], _Th1_3),
                                _Th3_3 = al_cons([56, R_1, R_1], _Th2_3),
                                al_cons([34, R_1, 3], _Th3_3)
                            end,
                            A2_3 = case al_truthy(LastRegP) of
                                true -> A1_3;
                                false -> al_cons([3, 5, GcOff, 0], A1_3)
                            end,
                            xa_be_x64_tramp_marshal_args_sysv_go(
                                Rest,
                                al_wrap((Idx + 1)),
                                Ngi,
                                Nfi,
                                Nso,
                                OuterOff,
                                CSym,
                                true,
                                A2_3
                            );
                            false -> case (Fty =:= "bool") of
                                true -> R_2 = case al_truthy(LastRegP) of
                                    true -> DstReg;
                                    false -> 11
                                end,
                                A1_4 = begin
                                    _Th1_4 = A0,
                                    _Th2_4 = al_cons([38, 0, 10, SrcOff], _Th1_4),
                                    _Th3_4 = al_cons([28, 0, 0], _Th2_4),
                                    _Th4_2 = al_cons([4, R_2, 7], _Th3_4),
                                    _Th5 = al_cons([16, 0, "rt_val_t"], _Th4_2),
                                    al_cons([76, "ne", R_2, 0], _Th5)
                                end,
                                A2_4 = case al_truthy(LastRegP) of
                                    true -> A1_4;
                                    false -> al_cons([3, 5, GcOff, 11], A1_4)
                                end,
                                xa_be_x64_tramp_marshal_args_sysv_go(
                                    Rest,
                                    al_wrap((Idx + 1)),
                                    Ngi,
                                    Nfi,
                                    Nso,
                                    OuterOff,
                                    CSym,
                                    true,
                                    A2_4
                                );
                                false -> case (Fty =:= "f64") of
                                    true -> A1_5 = begin
                                        _Th1_5 = A0,
                                        _Th2_5 = al_cons([95, 0, 10, SrcOff], _Th1_5),
                                        al_cons([9, "rt_ffi_box_f64"], _Th2_5)
                                    end,
                                    A2_5 = case al_truthy(LastRegP) of
                                        true -> al_cons([1, DstReg, 0], A1_5);
                                        false -> al_cons([3, 5, GcOff, 0], A1_5)
                                    end,
                                    xa_be_x64_tramp_marshal_args_sysv_go(
                                        Rest,
                                        al_wrap((Idx + 1)),
                                        Ngi,
                                        Nfi,
                                        Nso,
                                        OuterOff,
                                        CSym,
                                        nil,
                                        A2_5
                                    );
                                    false -> case (Fty =:= "f32") of
                                        true -> A1_6 = begin
                                            _Th1_6 = A0,
                                            _Th2_6 = al_cons([114, 0, 10, SrcOff], _Th1_6),
                                            xa_be_x64_tramp_emit_const("116 0 0;9 rt_ffi_box_f64", _Th2_6)
                                        end,
                                        A2_6 = case al_truthy(LastRegP) of
                                            true -> al_cons([1, DstReg, 0], A1_6);
                                            false -> al_cons([3, 5, GcOff, 0], A1_6)
                                        end,
                                        xa_be_x64_tramp_marshal_args_sysv_go(
                                            Rest,
                                            al_wrap((Idx + 1)),
                                            Ngi,
                                            Nfi,
                                            Nso,
                                            OuterOff,
                                            CSym,
                                            nil,
                                            A2_6
                                        );
                                        false -> case (Fty =:= "c-str") of
                                            true -> A1_7 = begin
                                                _Th1_7 = A0,
                                                _Th2_7 = al_cons([2, 7, 10, SrcOff], _Th1_7),
                                                al_cons([9, "rt_ffi_cstr_to_val"], _Th2_7)
                                            end,
                                            A2_7 = case al_truthy(LastRegP) of
                                                true -> al_cons([1, DstReg, 0], A1_7);
                                                false -> al_cons([3, 5, GcOff, 0], A1_7)
                                            end,
                                            xa_be_x64_tramp_marshal_args_sysv_go(
                                                Rest,
                                                al_wrap((Idx + 1)),
                                                Ngi,
                                                Nfi,
                                                Nso,
                                                OuterOff,
                                                CSym,
                                                nil,
                                                A2_7
                                            );
                                            false -> case ((Fty =:= "c-bytes") orelse (Fty =:= "c-bytes-view") orelse (Fty =:= "c-mut-bytes")) of
                                                true -> LenInStk = (Ngi >= 6),
                                                LenOff = case al_truthy(LenInStk) of
                                                    true -> al_wrap((208 + Nso));
                                                    false -> al_wrap((Ngi * 8))
                                                end,
                                                Ngi2 = case al_truthy(LenInStk) of
                                                    true -> Ngi;
                                                    false -> al_wrap((Ngi + 1))
                                                end,
                                                Nso2 = case al_truthy(LenInStk) of
                                                    true -> al_wrap((Nso + 8));
                                                    false -> Nso
                                                end,
                                                RtFn = case (Fty =:= "c-mut-bytes") of
                                                    true -> "rt_ffi_cmutbytes_to_val";
                                                    false -> case (Fty =:= "c-bytes-view") of
                                                        true -> "rt_ffi_cbytes_view_to_val";
                                                        false -> "rt_ffi_cbytes_to_val"
                                                    end
                                                end,
                                                A1_8 = begin
                                                    _Th1_8 = A0,
                                                    _Th2_8 = al_cons([2, 7, 10, SrcOff], _Th1_8),
                                                    _Th3_5 = al_cons([2, 6, 10, LenOff], _Th2_8),
                                                    al_cons([9, RtFn], _Th3_5)
                                                end,
                                                A2_8 = case al_truthy(LastRegP) of
                                                    true -> al_cons([1, DstReg, 0], A1_8);
                                                    false -> al_cons([3, 5, GcOff, 0], A1_8)
                                                end,
                                                xa_be_x64_tramp_marshal_args_sysv_go(
                                                    Rest,
                                                    al_wrap((Idx + 1)),
                                                    Ngi2,
                                                    Nfi,
                                                    Nso2,
                                                    OuterOff,
                                                    CSym,
                                                    nil,
                                                    A2_8
                                                );
                                                false -> error(("xa-be-x64-emit-export-c-tramp: unsupported FFI param type: " ++ Fty))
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

%% Emit SysV FFI v2 argument marshaling (0..16 params: GPR 0..5 at [r10+gi*8], FPR 0..7 at [r10+48+fi*8],
%% stack at [r10+208+so]), inlining the 61-bit/60-bit fixnum fast path for i64/int/u64/c-ptr arguments.
xa_be_x64_tramp_marshal_args_sysv(Params, Idx, Gi, Fi, So, OuterOff, CSym, Acc) ->
    xa_be_x64_tramp_marshal_args_sysv_go(Params, Idx, Gi, Fi, So, OuterOff, CSym, nil, Acc).

%% Compute Win64 trampoline saved-arg / stack-arg offset from outer_c_rsp for positional slot `slot`.
% local
xa_be_x64_win64_slot_off(Slot, IsFp) ->
    case (Slot < 4) of
        true ->
            al_wrap((case al_truthy(IsFp) of
    true -> 224;
    false -> 192
end + al_wrap((Slot * 8))));
        false -> al_wrap((368 + al_wrap((al_wrap((Slot - 4)) * 8))))
    end.

%% Emit Win64 FFI v2 argument marshaling tracking positional `slot` separately from GC slot `idx` (`c-bytes` uses 2 slots).
% local
xa_be_x64_tramp_marshal_args_win64_at(Params, Idx, Slot, OuterOff, Acc) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> Acc;
        false ->
            Fty = xa_be_x64_param_fty(al_car(Params)),
            GcOff = al_wrap((-16 - al_wrap((Idx * 8)))),
            IsFp = ((Fty =:= "f64") orelse (Fty =:= "f32")),
            SrcOff = xa_be_x64_win64_slot_off(Slot, IsFp),
            A0 = al_cons([2, 10, 5, OuterOff], Acc),
            case ((Fty =:= "i64") orelse (Fty =:= "int")) of
                true -> _Th1 = A0,
                _Th2 = al_cons([2, 7, 10, SrcOff], _Th1),
                _Th3 = al_cons([9, "rt_ffi_i64_to_val"], _Th2),
                _Th4 = al_cons([3, 5, GcOff, 0], _Th3),
                xa_be_x64_tramp_marshal_args_win64_at(
                    al_cdr(Params),
                    al_wrap((Idx + 1)),
                    al_wrap((Slot + 1)),
                    OuterOff,
                    _Th4
                );
                false -> case ((Fty =:= "u64") orelse (Fty =:= "c-ptr")) of
                    true -> _Th1_1 = A0,
                    _Th2_1 = al_cons([2, 7, 10, SrcOff], _Th1_1),
                    _Th3_1 = al_cons([9, "rt_ffi_u64_to_val"], _Th2_1),
                    _Th4_1 = al_cons([3, 5, GcOff, 0], _Th3_1),
                    xa_be_x64_tramp_marshal_args_win64_at(
                        al_cdr(Params),
                        al_wrap((Idx + 1)),
                        al_wrap((Slot + 1)),
                        OuterOff,
                        _Th4_1
                    );
                    false -> case (Fty =:= "i32") of
                        true -> _Th1_2 = A0,
                        _Th2_2 = al_cons([2, 0, 10, SrcOff], _Th1_2),
                        _Th3_2 = al_cons([145, 32, 0, 0], _Th2_2),
                        _Th4_2 = al_cons([34, 0, 3], _Th3_2),
                        _Th5 = al_cons([3, 5, GcOff, 0], _Th4_2),
                        xa_be_x64_tramp_marshal_args_win64_at(
                            al_cdr(Params),
                            al_wrap((Idx + 1)),
                            al_wrap((Slot + 1)),
                            OuterOff,
                            _Th5
                        );
                        false -> case (Fty =:= "u32") of
                            true -> _Th1_3 = A0,
                            _Th2_3 = al_cons([2, 0, 10, SrcOff], _Th1_3),
                            _Th3_3 = al_cons([56, 0, 0], _Th2_3),
                            _Th4_3 = al_cons([34, 0, 3], _Th3_3),
                            _Th5_1 = al_cons([3, 5, GcOff, 0], _Th4_3),
                            xa_be_x64_tramp_marshal_args_win64_at(
                                al_cdr(Params),
                                al_wrap((Idx + 1)),
                                al_wrap((Slot + 1)),
                                OuterOff,
                                _Th5_1
                            );
                            false -> case (Fty =:= "bool") of
                                true -> _Th1_4 = A0,
                                _Th2_4 = al_cons([38, 0, 10, SrcOff], _Th1_4),
                                _Th3_4 = al_cons([141, 0], _Th2_4),
                                _Th4_4 = al_cons([10, 0, 0], _Th3_4),
                                _Th5_2 = al_cons([4, 11, 7], _Th4_4),
                                _Th6 = al_cons([16, 10, "rt_val_t"], _Th5_2),
                                _Th7 = al_cons([76, "ne", 11, 10], _Th6),
                                _Th8 = al_cons([3, 5, GcOff, 11], _Th7),
                                xa_be_x64_tramp_marshal_args_win64_at(
                                    al_cdr(Params),
                                    al_wrap((Idx + 1)),
                                    al_wrap((Slot + 1)),
                                    OuterOff,
                                    _Th8
                                );
                                false -> case (Fty =:= "f64") of
                                    true -> _Th1_5 = A0,
                                    _Th2_5 = al_cons([95, 0, 10, SrcOff], _Th1_5),
                                    _Th3_5 = al_cons([9, "rt_ffi_box_f64"], _Th2_5),
                                    _Th4_5 = al_cons([3, 5, GcOff, 0], _Th3_5),
                                    xa_be_x64_tramp_marshal_args_win64_at(
                                        al_cdr(Params),
                                        al_wrap((Idx + 1)),
                                        al_wrap((Slot + 1)),
                                        OuterOff,
                                        _Th4_5
                                    );
                                    false -> case (Fty =:= "f32") of
                                        true -> _Th1_6 = A0,
                                        _Th2_6 = al_cons([114, 0, 10, SrcOff], _Th1_6),
                                        _Th3_6 = al_cons([116, 0, 0], _Th2_6),
                                        _Th4_6 = al_cons([9, "rt_ffi_box_f64"], _Th3_6),
                                        _Th5_3 = al_cons([3, 5, GcOff, 0], _Th4_6),
                                        xa_be_x64_tramp_marshal_args_win64_at(
                                            al_cdr(Params),
                                            al_wrap((Idx + 1)),
                                            al_wrap((Slot + 1)),
                                            OuterOff,
                                            _Th5_3
                                        );
                                        false -> case (Fty =:= "c-str") of
                                            true -> _Th1_7 = A0,
                                            _Th2_7 = al_cons([2, 7, 10, SrcOff], _Th1_7),
                                            _Th3_7 = al_cons([9, "rt_ffi_cstr_to_val"], _Th2_7),
                                            _Th4_7 = al_cons([3, 5, GcOff, 0], _Th3_7),
                                            xa_be_x64_tramp_marshal_args_win64_at(
                                                al_cdr(Params),
                                                al_wrap((Idx + 1)),
                                                al_wrap((Slot + 1)),
                                                OuterOff,
                                                _Th4_7
                                            );
                                            false -> case ((Fty =:= "c-bytes") orelse (Fty =:= "c-bytes-view") orelse (Fty =:= "c-mut-bytes")) of
                                                true -> LenOff = xa_be_x64_win64_slot_off(al_wrap((Slot + 1)), nil),
                                                RtFn = case (Fty =:= "c-mut-bytes") of
                                                    true -> "rt_ffi_cmutbytes_to_val";
                                                    false -> case (Fty =:= "c-bytes-view") of
                                                        true -> "rt_ffi_cbytes_view_to_val";
                                                        false -> "rt_ffi_cbytes_to_val"
                                                    end
                                                end,
                                                _Th1_8 = A0,
                                                _Th2_8 = al_cons([2, 7, 10, SrcOff], _Th1_8),
                                                _Th3_8 = al_cons([2, 6, 10, LenOff], _Th2_8),
                                                _Th4_8 = al_cons([9, RtFn], _Th3_8),
                                                _Th5_4 = al_cons([3, 5, GcOff, 0], _Th4_8),
                                                xa_be_x64_tramp_marshal_args_win64_at(
                                                    al_cdr(Params),
                                                    al_wrap((Idx + 1)),
                                                    al_wrap((Slot + 2)),
                                                    OuterOff,
                                                    _Th5_4
                                                );
                                                false -> error(("xa-be-x64-emit-export-c-tramp-win64: unsupported FFI param type: " ++ Fty))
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

%% Emit Win64 FFI v2 argument marshaling (0..16 params: slots 0..3 from [r10+192/224+slot*8], 4..15 from [r10+368+(slot-4)*8]).
xa_be_x64_tramp_marshal_args_win64(Params, Idx, OuterOff, Acc) ->
    xa_be_x64_tramp_marshal_args_win64_at(Params, Idx, Idx, OuterOff, Acc).

%% Emit Win64 return-value unmarshaling from GC slot [rbp - 16] into [outer_c_rsp + 192].
xa_be_x64_tramp_unmarshal_ret_off(RetTy, OuterOff, DstOff, Acc) ->
    case (RetTy =:= "void") of
        true -> Acc;
        false -> case ((RetTy =:= "i64") orelse (RetTy =:= "int")) of
            true -> _Th1 = Acc,
            _Th2 = xa_be_x64_tramp_emit_const("2 7 5 -16;9 rt_ffi_val_to_i64", _Th1),
            _Th3 = al_cons([2, 10, 5, OuterOff], _Th2),
            al_cons([3, 10, DstOff, 0], _Th3);
            false -> case ((RetTy =:= "u64") orelse (RetTy =:= "c-ptr")) of
                true -> _Th1_1 = Acc,
                _Th2_1 = xa_be_x64_tramp_emit_const("2 7 5 -16;9 rt_ffi_val_to_u64", _Th1_1),
                _Th3_1 = al_cons([2, 10, 5, OuterOff], _Th2_1),
                al_cons([3, 10, DstOff, 0], _Th3_1);
                false -> case (RetTy =:= "i32") of
                    true -> _Th1_2 = Acc,
                    _Th2_2 = xa_be_x64_tramp_emit_const("2 7 5 -16;9 rt_ffi_val_to_i32", _Th1_2),
                    _Th3_2 = al_cons([2, 10, 5, OuterOff], _Th2_2),
                    al_cons([3, 10, DstOff, 0], _Th3_2);
                    false -> case (RetTy =:= "u32") of
                        true -> _Th1_3 = Acc,
                        _Th2_3 = xa_be_x64_tramp_emit_const("2 7 5 -16;9 rt_ffi_val_to_u32", _Th1_3),
                        _Th3_3 = al_cons([2, 10, 5, OuterOff], _Th2_3),
                        al_cons([3, 10, DstOff, 0], _Th3_3);
                        false -> case (RetTy =:= "bool") of
                            true -> _Th1_4 = Acc,
                            _Th2_4 = xa_be_x64_tramp_emit_const("2 11 5 -16;10 11 7;140 ne 0;141 0", _Th1_4),
                            _Th3_4 = al_cons([2, 10, 5, OuterOff], _Th2_4),
                            al_cons([3, 10, DstOff, 0], _Th3_4);
                            false -> case (RetTy =:= "f64") of
                                true -> _Th1_5 = Acc,
                                _Th2_5 = xa_be_x64_tramp_emit_const("2 7 5 -16;9 rt_ffi_val_to_f64", _Th1_5),
                                _Th3_5 = al_cons([2, 10, 5, OuterOff], _Th2_5),
                                al_cons([96, 10, DstOff, 0], _Th3_5);
                                false -> case (RetTy =:= "f32") of
                                    true -> _Th1_6 = Acc,
                                    _Th2_6 = xa_be_x64_tramp_emit_const("2 7 5 -16;9 rt_ffi_val_to_f64;117 0 0", _Th1_6),
                                    _Th3_6 = al_cons([2, 10, 5, OuterOff], _Th2_6),
                                    al_cons([115, 10, DstOff, 0], _Th3_6);
                                    false -> error(("xa-be-x64-emit-export-c-tramp: unsupported FFI return type: " ++ RetTy))
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Emit Win64 movdqu saves for xmm6..xmm15 into [rsp + 32..176] onto reversed accumulator.
xa_be_x64_win64_save_xmms(K, Acc) ->
    case (K > 15) of
        true -> Acc;
        false ->
            xa_be_x64_win64_save_xmms(
                al_wrap((K + 1)),
                al_cons([151, 4, al_wrap((32 + al_wrap((al_wrap((K - 6)) * 16)))), K], Acc)
            )
    end.

%% Emit Win64 movdqu restores for xmm6..xmm15 from [rsp + 32..176] onto reversed accumulator.
xa_be_x64_win64_restore_xmms(K, Acc) ->
    case (K > 15) of
        true -> Acc;
        false ->
            xa_be_x64_win64_restore_xmms(
                al_wrap((K + 1)),
                al_cons([81, K, 4, al_wrap((32 + al_wrap((al_wrap((K - 6)) * 16))))], Acc)
            )
    end.

%% Emit the C-ABI error return sentinel into rax (plus xmm0=0 for f32/f64); on-err=0 keeps xor eax, eax byte-identical.
xa_be_x64_tramp_err_ret_onto(RetTy, OnErr, Acc) ->
    FpRetP = ((RetTy =:= "f64") orelse (RetTy =:= "f32")),
    R0 = case ((OnErr =:= nil orelse OnErr =:= []) orelse (OnErr =:= 0)) of
        true -> al_cons([163, 0, 0], Acc);
        false -> al_cons([4, 0, OnErr], Acc)
    end,
    case al_truthy(FpRetP) of
        true -> al_cons([168, 0, 0], R0);
        false -> R0
    end.

%% Emit Win64 FFI v2 TC entry setup (4-slot fast path when TC[70040]==TC[70072]==TC[70064]==0, else 15-slot
%% reentrant path); reuses SEH-described [r10+256] strictly after SetLastError finishes as the fast/reentrant flag.
% local
xa_be_x64_tramp_win64_entry_onto(CSym, TcOffs, BaseOff, Acc) ->
    LReentIn = (".Ltramp_rin_" ++ CSym),
    LBody = (".Ltramp_body_" ++ CSym),
    LCatchF = (".Ltramp_catf_" ++ CSym),
    LCatchR = (".Ltramp_catr_" ++ CSym),
    LClrIn = (".Ltramp_clrin_" ++ CSym),
    _Th1_1 = begin
        _Th1 = Acc,
        _Th2 = xa_be_x64_tramp_emit_const("70 0 70040;70 11 70072;25 11 0;70 1 70064;25 11 1", _Th1),
        _Th3 = al_cons([5, "ne", LReentIn], _Th2),
        _Th4 = xa_be_x64_tramp_emit_const("142 10 256 0;150 70040 1;70 11 320", _Th3),
        _Th5 = al_cons([3, 5, al_wrap((BaseOff - 16)), 11], _Th4),
        _Th6 = al_cons([70, 11, 504], _Th5),
        _Th7 = al_cons([3, 5, al_wrap((BaseOff - 24)), 11], _Th6),
        _Th8 = al_cons([70, 11, 65496], _Th7),
        _Th9 = al_cons([3, 5, al_wrap((BaseOff - 80)), 11], _Th8),
        _Th10 = al_cons([70, 11, 216], _Th9),
        _Th11 = al_cons([3, 5, al_wrap((BaseOff - 96)), 11], _Th10),
        _Th12 = xa_be_x64_tramp_emit_const("71 344 5;71 352 4", _Th11),
        _Th13 = al_cons([15, 11, LCatchF], _Th12),
        _Th14 = xa_be_x64_tramp_emit_const(
            "71 360 11;14 2 15 8704;142 2 0 0;3 2 8 5;3 2 16 4;15 0 rt_bad_ret;3 2 24 0;71 208 2",
            _Th13
        ),
        _Th15 = al_cons([7, LBody], _Th14),
        _Th16 = al_cons([0, LReentIn], _Th15),
        xa_be_x64_tramp_emit_const("142 10 256 1;11 0 1;71 70040 0", _Th16)
    end,
    _Th2_1 = xa_be_x64_tramp_save_tc(TcOffs, 0, BaseOff, _Th1_1),
    _Th3_1 = xa_be_x64_tramp_emit_const("150 63392 0;150 320 3;150 200 0;150 224 0;71 344 5;71 352 4", _Th2_1),
    _Th4_1 = al_cons([15, 11, LCatchR], _Th3_1),
    _Th5_1 = al_cons([71, 360, 11], _Th4_1),
    _Th6_1 = xa_be_x64_tramp_catch_barrier_onto(CSym, _Th5_1),
    _Th7_1 = al_cons([0, LBody], _Th6_1),
    _Th8_1 = xa_be_x64_tramp_emit_const("70 11 70048;28 11 11", _Th7_1),
    _Th9_1 = al_cons([5, "e", LClrIn], _Th8_1),
    _Th10_1 = al_cons([9, "rt_ffi_clear_last_err"], _Th9_1),
    al_cons([0, LClrIn], _Th10_1).

%% Emit Win64 FFI v2 normal-return TC restoration with inline TC[70064] cleanup guards (4-slot fast vs 15-slot reentrant).
% local
xa_be_x64_tramp_win64_exit_onto(CSym, TcOffs, BaseOff, OuterOff, Acc) ->
    LReentEx = (".Ltramp_rex_" ++ CSym),
    LClnF = (".Ltramp_clnf_" ++ CSym),
    LClnR = (".Ltramp_clnr_" ++ CSym),
    LEpiOk = (".Ltramp_epok_" ++ CSym),
    LClrEx = (".Ltramp_clrex_" ++ CSym),
    _Th1_1 = begin
        _Th1 = Acc,
        _Th2 = al_cons([2, 10, 5, OuterOff], _Th1),
        _Th3 = xa_be_x64_tramp_emit_const("2 11 10 256;28 11 11", _Th2),
        _Th4 = al_cons([5, "ne", LReentEx], _Th3),
        _Th5 = xa_be_x64_tramp_emit_const("70 11 70064;28 11 11", _Th4),
        _Th6 = al_cons([5, "e", LClnF], _Th5),
        _Th7 = xa_be_x64_tramp_emit_const("163 7 7;9 rt_ffi_cleanup_unwind", _Th6),
        _Th8 = al_cons([0, LClnF], _Th7),
        _Th9 = xa_be_x64_tramp_emit_const("150 208 0;150 200 0;150 224 0", _Th8),
        _Th10 = al_cons([2, 11, 5, al_wrap((BaseOff - 16))], _Th9),
        _Th11 = al_cons([71, 320, 11], _Th10),
        _Th12 = al_cons([2, 11, 5, al_wrap((BaseOff - 24))], _Th11),
        _Th13 = al_cons([71, 504, 11], _Th12),
        _Th14 = al_cons([2, 11, 5, al_wrap((BaseOff - 80))], _Th13),
        _Th15 = al_cons([71, 65496, 11], _Th14),
        _Th16 = al_cons([2, 11, 5, al_wrap((BaseOff - 96))], _Th15),
        _Th17 = xa_be_x64_tramp_emit_const("71 216 11;150 70040 0", _Th16),
        _Th18 = al_cons([7, LEpiOk], _Th17),
        _Th19 = al_cons([0, LReentEx], _Th18),
        _Th20 = al_cons([2, 7, 5, al_wrap((BaseOff - 112))], _Th19),
        _Th21 = xa_be_x64_tramp_emit_const("70 11 70064;22 11 7", _Th20),
        _Th22 = al_cons([5, "e", LClnR], _Th21),
        _Th23 = al_cons([9, "rt_ffi_cleanup_unwind"], _Th22),
        al_cons([0, LClnR], _Th23)
    end,
    _Th2_1 = xa_be_x64_tramp_restore_tc(TcOffs, 0, BaseOff, _Th1_1),
    _Th3_1 = xa_be_x64_tramp_emit_const("70 11 70040;12 11 1;71 70040 11", _Th2_1),
    _Th4_1 = al_cons([0, LEpiOk], _Th3_1),
    _Th5_1 = xa_be_x64_tramp_emit_const("70 11 70048;28 11 11", _Th4_1),
    _Th6_1 = al_cons([5, "e", LClrEx], _Th5_1),
    _Th7_1 = al_cons([9, "rt_ffi_clear_last_err"], _Th6_1),
    _Th8_1 = al_cons([0, LClrEx], _Th7_1),
    _Th9_1 = xa_be_x64_tramp_emit_const("71 70016 12;71 70024 13", _Th8_1),
    al_cons([2, 10, 5, OuterOff], _Th9_1).

%% Emit Win64 FFI v2 nogc fast and reentrant catch handlers (2-root: scrub rbx, r14; never touch r15).
% local
xa_be_x64_tramp_win64_catch_onto(CSym, TcOffs, BaseOff, OuterOff, Acc) ->
    LCatchF = (".Ltramp_catf_" ++ CSym),
    LCatchR = (".Ltramp_catr_" ++ CSym),
    LEpiEr = (".Ltramp_eper_" ++ CSym),
    Af = begin
        _Th1 = Acc,
        _Th2 = al_cons([0, LCatchF], _Th1),
        _Th3 = xa_be_x64_tramp_emit_const("4 3 7;4 14 7;1 7 0;9 rt_ffi_set_last_err_val", _Th2),
        _Th4 = al_cons([2, 7, 5, al_wrap((BaseOff - 80))], _Th3),
        _Th5 = xa_be_x64_tramp_emit_const(
            "4 6 1;9 rt_arena_unwind_to_depth;163 7 7;9 rt_ffi_cleanup_unwind;150 208 0;150 63392 0;150 200 0;150 224 0",
            _Th4
        ),
        _Th6 = al_cons([2, 11, 5, al_wrap((BaseOff - 16))], _Th5),
        _Th7 = al_cons([71, 320, 11], _Th6),
        _Th8 = al_cons([2, 11, 5, al_wrap((BaseOff - 24))], _Th7),
        _Th9 = al_cons([71, 504, 11], _Th8),
        _Th10 = al_cons([2, 11, 5, al_wrap((BaseOff - 80))], _Th9),
        _Th11 = al_cons([71, 65496, 11], _Th10),
        _Th12 = al_cons([2, 11, 5, al_wrap((BaseOff - 96))], _Th11),
        _Th13 = xa_be_x64_tramp_emit_const("71 216 11;71 70016 12;71 70024 13;150 70040 0", _Th12),
        _Th14 = al_cons([2, 10, 5, OuterOff], _Th13),
        al_cons([7, LEpiEr], _Th14)
    end,
    Ar = begin
        _Th1_1 = Af,
        _Th2_1 = al_cons([0, LCatchR], _Th1_1),
        _Th3_1 = xa_be_x64_tramp_emit_const("4 3 7;4 14 7;1 7 0;9 rt_ffi_set_last_err_val", _Th2_1),
        _Th4_1 = al_cons([2, 7, 5, al_wrap((BaseOff - 80))], _Th3_1),
        _Th5_1 = xa_be_x64_tramp_emit_const("4 6 1;9 rt_arena_unwind_to_depth", _Th4_1),
        _Th6_1 = al_cons([2, 7, 5, al_wrap((BaseOff - 112))], _Th5_1),
        al_cons([9, "rt_ffi_cleanup_unwind"], _Th6_1)
    end,
    _Th1_2 = xa_be_x64_tramp_restore_tc(TcOffs, 0, BaseOff, Ar),
    _Th2_2 = xa_be_x64_tramp_emit_const(
        "150 70048 1;71 70016 12;71 70024 13;70 11 70040;12 11 1;71 70040 11",
        _Th1_2
    ),
    _Th3_2 = al_cons([2, 10, 5, OuterOff], _Th2_2),
    al_cons([0, LEpiEr], _Th3_2).

%% Emit Win64 C-ABI export-c / callback trampoline with explicit `:on-error` sentinel (saves nonvol GPRs + xmm6..15,
%% preserves LastError, pins r15=tc, uses 4-slot fast path when TC[70040]==TC[70072]==TC[70064]==0).
xa_be_x64_emit_export_c_tramp_win64_err(CSym, AlienFn, Params, RetTy, OnErr) ->
    Nparams = xa_list_len(Params),
    MSlots = case (Nparams > 0) of
        true -> Nparams;
        false -> 1
    end,
    BaseOff = al_wrap((-16 - al_wrap((MSlots * 8)))),
    OuterOff = al_wrap((BaseOff - 120)),
    RawFrame = al_wrap((al_wrap((MSlots * 8)) + 128)),
    FrameSz = case ((RawFrame band 15) =:= 0) of
        true -> RawFrame;
        false -> al_wrap((RawFrame + 8))
    end,
    TcOffs = [208, 63392, 320, 504, 344, 352, 360, 376, 384, 392, 65496, 200, 216, 224, 70064],
    LFail = (".Ltramp_fail_" ++ CSym),
    A0 = xa_be_x64_win64_save_xmms(
        6,
        [
            [12, 4, 264],
            [18, 15],
            [18, 14],
            [18, 13],
            [18, 12],
            [18, 6],
            [18, 7],
            [18, 5],
            [18, 3],
            [0, CSym]
        ]
    ),
    A1 = begin
        _Th1 = A0,
        _Th2 = xa_be_x64_tramp_emit_const(
            "1 5 4;3 4 192 1;3 4 200 2;3 4 208 8;3 4 216 9;96 4 224 0;96 4 232 1;96 4 240 2;96 4 248 3;9 GetLastError;3 4 256 0;9 rt_lib_enter;1 15 0;2 1 4 256;9 SetLastError;10 15 0",
            _Th1
        ),
        _Th3 = al_cons([5, "e", LFail], _Th2),
        _Th4 = xa_be_x64_tramp_emit_const("70 12 70016;70 13 70024;4 3 7;4 14 7;1 10 4;4 11 0;3 4 0 11", _Th3),
        _Th5 = al_cons([20, MSlots], _Th4),
        _Th6 = al_cons([12, 4, al_wrap((FrameSz + 8))], _Th5),
        al_cons([3, 5, OuterOff, 10], _Th6)
    end,
    A2 = xa_be_x64_tramp_nil_slots(0, MSlots, A1),
    A4 = xa_be_x64_tramp_win64_entry_onto(CSym, TcOffs, BaseOff, A2),
    A5 = xa_be_x64_tramp_marshal_args_win64(Params, 0, OuterOff, A4),
    A6 = xa_be_x64_tramp_load_alien_args(0, Nparams, A5),
    A7 = begin
        _Th1_1 = A6,
        _Th2_1 = al_cons([9, AlienFn], _Th1_1),
        al_cons([3, 5, -16, 0], _Th2_1)
    end,
    A8 = xa_be_x64_tramp_unmarshal_ret_off(RetTy, OuterOff, 192, A7),
    A11 = xa_be_x64_tramp_win64_exit_onto(CSym, TcOffs, BaseOff, OuterOff, A8),
    A12 = case (RetTy =:= "void") of
        true -> A11;
        false -> case (RetTy =:= "f64") of
            true -> al_cons([95, 0, 10, 192], A11);
            false -> case (RetTy =:= "f32") of
                true -> al_cons([114, 0, 10, 192], A11);
                false -> al_cons([2, 0, 10, 192], A11)
            end
        end
    end,
    A13 = xa_be_x64_win64_restore_xmms(6, al_cons([1, 4, 10], A12)),
    A14 = begin
        _Th1_2 = A13,
        _Th2_2 = al_cons([11, 4, 264], _Th1_2),
        _Th3_1 = al_cons([19, 15], _Th2_2),
        _Th4_1 = al_cons([19, 14], _Th3_1),
        _Th5_1 = al_cons([19, 13], _Th4_1),
        _Th6_1 = al_cons([19, 12], _Th5_1),
        _Th7 = al_cons([19, 6], _Th6_1),
        _Th8 = al_cons([19, 7], _Th7),
        _Th9 = al_cons([19, 5], _Th8),
        _Th10 = al_cons([19, 3], _Th9),
        al_cons([21], _Th10)
    end,
    A17 = xa_be_x64_tramp_win64_catch_onto(CSym, TcOffs, BaseOff, OuterOff, A14),
    A18 = xa_be_x64_tramp_err_ret_onto(RetTy, OnErr, A17),
    A19 = xa_be_x64_win64_restore_xmms(6, al_cons([1, 4, 10], A18)),
    A20 = begin
        _Th1_3 = A19,
        _Th2_3 = al_cons([11, 4, 264], _Th1_3),
        _Th3_2 = al_cons([19, 15], _Th2_3),
        _Th4_2 = al_cons([19, 14], _Th3_2),
        _Th5_2 = al_cons([19, 13], _Th4_2),
        _Th6_2 = al_cons([19, 12], _Th5_2),
        _Th7_1 = al_cons([19, 6], _Th6_2),
        _Th8_1 = al_cons([19, 7], _Th7_1),
        _Th9_1 = al_cons([19, 5], _Th8_1),
        _Th10_1 = al_cons([19, 3], _Th9_1),
        al_cons([21], _Th10_1)
    end,
    A22 = xa_be_x64_tramp_err_ret_onto(RetTy, OnErr, al_cons([0, LFail], A20)),
    A23 = xa_be_x64_win64_restore_xmms(6, A22),
    A24 = begin
        _Th1_4 = A23,
        _Th2_4 = al_cons([11, 4, 264], _Th1_4),
        _Th3_3 = al_cons([19, 15], _Th2_4),
        _Th4_3 = al_cons([19, 14], _Th3_3),
        _Th5_3 = al_cons([19, 13], _Th4_3),
        _Th6_3 = al_cons([19, 12], _Th5_3),
        _Th7_2 = al_cons([19, 6], _Th6_3),
        _Th8_2 = al_cons([19, 7], _Th7_2),
        _Th9_2 = al_cons([19, 5], _Th8_2),
        _Th10_2 = al_cons([19, 3], _Th9_2),
        al_cons([21], _Th10_2)
    end,
    lists:reverse(A24).

%% Save 15 TC offsets into `[rdi - idx*8]` using `r11` for the shared outlined `__xa_x64_tramp_tc_save` helper.
% local
xa_be_x64_tramp_save_tc_ptr(Offs, Idx, Acc) ->
    case (Offs =:= nil orelse Offs =:= []) of
        true -> al_cons([21], Acc);
        false ->
            _Th1 = Acc,
            _Th2 = al_cons([70, 11, al_car(Offs)], _Th1),
            _Th3 = al_cons([3, 7, al_wrap((0 - al_wrap((Idx * 8)))), 11], _Th2),
            xa_be_x64_tramp_save_tc_ptr(al_cdr(Offs), al_wrap((Idx + 1)), _Th3)
    end.

%% Restore 15 TC offsets from `[rdi - idx*8]` using `r11` for the shared outlined `__xa_x64_tramp_tc_rest` helper.
% local
xa_be_x64_tramp_rest_tc_ptr(Offs, Idx, Acc) ->
    case (Offs =:= nil orelse Offs =:= []) of
        true -> al_cons([21], Acc);
        false ->
            _Th1 = Acc,
            _Th2 = al_cons([2, 11, 7, al_wrap((0 - al_wrap((Idx * 8))))], _Th1),
            _Th3 = al_cons([71, al_car(Offs), 11], _Th2),
            xa_be_x64_tramp_rest_tc_ptr(al_cdr(Offs), al_wrap((Idx + 1)), _Th3)
    end.

%% Shared outlined SysV catch-barrier helper body using `r9` as record pointer and `r8` as saved caller `rsp`
%% (preserving `rdx`/`rsi`/`rdi` and storing exact caller `rsp` = `rsp + 8` inside `__xa_x64_tramp_sysv_entry`).
% local
xa_be_x64_tramp_sh_catch_barrier(TcR15P, Acc) ->
    A0 = begin
        _Th1 = Acc,
        xa_be_x64_tramp_emit_const("70 1 208;10 1 0;5 e .Ltramp_sh_cbz;14 9 1 32", _Th1)
    end,
    A1 = case al_truthy(TcR15P) of
        true ->
            _Th1_1 = A0,
            al_cons([14, 0, 15, 63392], _Th1_1);
        false ->
            _Th1_2 = A0,
            _Th2 = al_cons([70, 0, 0], _Th1_2),
            al_cons([11, 0, 63392], _Th2)
    end,
    A2 = begin
        _Th1_3 = A1,
        xa_be_x64_tramp_emit_const("22 9 0;5 ne .Ltramp_sh_cbc", _Th1_3)
    end,
    A3 = case al_truthy(TcR15P) of
        true ->
            _Th1_4 = A2,
            _Th2_1 = al_cons([14, 9, 15, 66624], _Th1_4),
            _Th3 = al_cons([7, ".Ltramp_sh_cbp"], _Th2_1),
            _Th4 = al_cons([0, ".Ltramp_sh_cbc"], _Th3),
            al_cons([14, 0, 15, 69632], _Th4);
        false ->
            _Th1_5 = A2,
            _Th2_2 = al_cons([70, 9, 0], _Th1_5),
            _Th3_1 = al_cons([11, 9, 66624], _Th2_2),
            _Th4_1 = al_cons([7, ".Ltramp_sh_cbp"], _Th3_1),
            _Th5 = al_cons([0, ".Ltramp_sh_cbc"], _Th4_1),
            _Th6 = al_cons([70, 0, 0], _Th5),
            al_cons([11, 0, 69632], _Th6)
    end,
    A4 = begin
        _Th1_6 = A3,
        xa_be_x64_tramp_emit_const(
            "22 9 0;5 ae rt_err_catch_depth;7 .Ltramp_sh_cbp;0 .Ltramp_sh_cbz",
            _Th1_6
        )
    end,
    A5 = case al_truthy(TcR15P) of
        true -> al_cons([14, 9, 15, 8704], A4);
        false -> [[11, 9, 8704] | al_cons([70, 9, 0], A4)]
    end,
    _Th1_7 = A5,
    xa_be_x64_tramp_emit_const(
        "0 .Ltramp_sh_cbp;3 9 0 1;3 9 8 5;3 9 16 8;15 0 rt_bad_ret;3 9 24 0;71 208 9",
        _Th1_7
    ).

%% Shared outlined SysV entry helper `__xa_x64_tramp_sysv_entry` (`rdi=&rbp[base-off]`, `rsi=l_catch_f`,
%% `rdx=l_catch_r`, `r10=outer_rsp`, `rbp=tramp_rbp`, `rsp=tramp_rsp-8`). Outermost non-reentrant host entries skip
%% the 4-slot TC save (TC[320]=3, TC[504]=TC[73808], TC[65496]=0, TC[216]=0 on catch) and catch-return barrier
%% (TC[208] is already 0, which rt_unwind_return dispatches directly to rt_bad_ret).
% local
xa_be_x64_tramp_sh_entry(TcR15P, Acc) ->
    A0 = begin
        _Th1 = Acc,
        _Th2 = al_cons([0, "__xa_x64_tramp_sysv_entry"], _Th1),
        xa_be_x64_tramp_emit_const(
            "14 8 4 8;70 0 70040;70 11 70072;25 11 0;70 1 70064;25 11 1;5 ne .Ltramp_sh_rin;142 10 136 0;150 70040 1",
            _Th2
        )
    end,
    A1 = xa_be_x64_tramp_clear_err_onto(".Ltramp_sh_clrf", A0),
    A4 = begin
        _Th1_1 = A1,
        _Th2_1 = xa_be_x64_tramp_emit_const("71 344 5;71 352 8;71 360 6", _Th1_1),
        _Th3 = al_cons([21], _Th2_1),
        _Th4 = xa_be_x64_tramp_emit_const("0 .Ltramp_sh_rin;142 10 136 1;11 0 1;71 70040 0", _Th3),
        _Th5 = al_cons([9, "__xa_x64_tramp_tc_save"], _Th4),
        _Th6 = xa_be_x64_tramp_emit_const("150 63392 0;150 320 3;150 200 0;150 224 0", _Th5),
        _Th7 = xa_be_x64_tramp_clear_err_onto(".Ltramp_sh_clrr", _Th6),
        xa_be_x64_tramp_emit_const("71 344 5;71 352 8;71 360 2", _Th7)
    end,
    al_cons([21], xa_be_x64_tramp_sh_catch_barrier(TcR15P, A4)).

%% Shared outlined SysV normal-exit helper `__xa_x64_tramp_sysv_exit` (`rdi=&rbp[base-off]`, returns `r10=outer_rsp`).
%% Inlines the fast trim guard before `rt_lib_exit_maybe_trim` (clearing `[rbp-8]=0`, `TC[200]`, and `TC[224]` before
%% trim and `TC[208]` after so OOM/traps stay caught with zero stale GC roots) and skips 4-slot TC restoration on
%% outermost host exit; `%gs:` mode fuses host `%gs:` restoration at the tail. Single stack layout (`push rdi`/`pop rdi`).
% local
xa_be_x64_tramp_sh_exit(TcR15P, Acc) ->
    A0 = begin
        _Th1 = Acc,
        _Th2 = al_cons([0, "__xa_x64_tramp_sysv_exit"], _Th1),
        _Th3 = xa_be_x64_tramp_emit_const(
            "18 7;2 10 7 -120;2 11 10 136;28 11 11;5 ne .Ltramp_sh_rex;70 11 70064;28 11 11;5 e .Ltramp_sh_clnf;163 7 7;9 rt_ffi_cleanup_unwind;0 .Ltramp_sh_clnf",
            _Th2
        ),
        _Th4 = xa_be_x64_tramp_clear_err_onto(".Ltramp_sh_cexf", _Th3),
        xa_be_x64_tramp_emit_const(
            "70 11 69704;15 0 rt_slab_pool;2 0 0 16;25 11 0;5 ne .Ltramp_sh_trm;70 0 152;11 0 1;70 11 70136;22 0 11;5 ne .Ltramp_sh_trm;70 11 16;70 0 24;24 0 11;10 0 4194304;5 a .Ltramp_sh_trm;1 0 12;24 0 11;10 0 4194304;5 a .Ltramp_sh_trm;70 0 56;70 11 40;24 0 11;10 0 4194304;5 be .Ltramp_sh_ntrm;0 .Ltramp_sh_trm;163 0 0;3 5 -8 0;71 200 0;71 224 0;9 rt_lib_exit_maybe_trim;0 .Ltramp_sh_ntrm;163 0 0;71 208 0;71 200 0;71 224 0;71 70016 12;71 70024 13;71 70040 0;19 7;2 10 7 -120",
            _Th4
        )
    end,
    A1 = case al_truthy(TcR15P) of
        true -> al_cons([21], A0);
        false ->
            xa_be_x64_tramp_emit_gs_restore_ret(
                ".Ltramp_sh_ex_gsp",
                ".Ltramp_sh_ex_gsd",
                al_cons([0, ".Ltramp_sh_ex_gs"], A0)
            )
    end,
    A2 = begin
        _Th1_1 = A1,
        _Th2_1 = xa_be_x64_tramp_emit_const(
            "0 .Ltramp_sh_rex;2 7 7 -112;70 11 70064;22 11 7;5 e .Ltramp_sh_clnr;9 rt_ffi_cleanup_unwind;0 .Ltramp_sh_clnr;2 7 4 0",
            _Th1_1
        ),
        _Th3_1 = al_cons([9, "__xa_x64_tramp_tc_rest"], _Th2_1),
        _Th4_1 = xa_be_x64_tramp_clear_err_onto(".Ltramp_sh_cexr", _Th3_1),
        xa_be_x64_tramp_emit_const(
            "71 70016 12;71 70024 13;70 11 70040;12 11 1;71 70040 11;19 7;2 10 7 -120",
            _Th4_1
        )
    end,
    case al_truthy(TcR15P) of
        true -> al_cons([21], A2);
        false -> al_cons([7, ".Ltramp_sh_ex_gs"], A2)
    end.

%% Shared outlined SysV fast & reentrant catch helpers `__xa_x64_tramp_sysv_catch_f` / `_catch_r`
%% (`rdi=&rbp[base-off]`, `rax=err_val`, returns `r10=outer_rsp`).
% local
xa_be_x64_tramp_sh_catch(TcR15P, Acc) ->
    Af0 = begin
        _Th1 = Acc,
        _Th2 = al_cons([0, "__xa_x64_tramp_sysv_catch_f"], _Th1),
        xa_be_x64_tramp_emit_const("18 7;4 3 7;4 14 7", _Th2)
    end,
    Af1 = case al_truthy(TcR15P) of
        true -> Af0;
        false -> al_cons([4, 15, 7], Af0)
    end,
    Af = begin
        _Th1_1 = Af1,
        _Th2_1 = xa_be_x64_tramp_emit_const(
            "1 7 0;9 rt_ffi_set_last_err_val;163 7 7;4 6 1;9 rt_arena_unwind_to_depth;163 7 7;9 rt_ffi_cleanup_unwind;150 208 0;150 63392 0;150 200 0;150 224 0;150 216 0;150 320 3;70 11 73808;71 504 11;71 70016 12;71 70024 13;150 70040 0;19 7;2 10 7 -120",
            _Th1_1
        ),
        al_cons([21], _Th2_1)
    end,
    Ar0 = begin
        _Th1_2 = Af,
        _Th2_2 = al_cons([0, "__xa_x64_tramp_sysv_catch_r"], _Th1_2),
        xa_be_x64_tramp_emit_const("18 7;4 3 7;4 14 7", _Th2_2)
    end,
    Ar1 = case al_truthy(TcR15P) of
        true -> Ar0;
        false -> al_cons([4, 15, 7], Ar0)
    end,
    _Th1_3 = Ar1,
    _Th2_3 = xa_be_x64_tramp_emit_const(
        "1 7 0;9 rt_ffi_set_last_err_val;2 7 4 0;2 7 7 -80;4 6 1;9 rt_arena_unwind_to_depth;2 7 4 0;2 7 7 -112;9 rt_ffi_cleanup_unwind;2 7 4 0",
        _Th1_3
    ),
    _Th3 = al_cons([9, "__xa_x64_tramp_tc_rest"], _Th2_3),
    _Th4 = xa_be_x64_tramp_emit_const(
        "150 70048 1;71 70016 12;71 70024 13;70 11 70040;12 11 1;71 70040 11;19 7;2 10 7 -120",
        _Th3
    ),
    al_cons([21], _Th4).

%% Emit once-per-object shared SysV export-c TC save/restore, entry/exit/catch, and `gs:` restore helpers.
xa_be_x64_tramp_shared_helpers(TcR15P) ->
    TcOffs = [208, 63392, 320, 504, 344, 352, 360, 376, 384, 392, 65496, 200, 216, 224, 70064],
    A1 = xa_be_x64_tramp_save_tc_ptr(TcOffs, 0, [[0, "__xa_x64_tramp_tc_save"]]),
    A2 = xa_be_x64_tramp_rest_tc_ptr(TcOffs, 0, al_cons([0, "__xa_x64_tramp_tc_rest"], A1)),
    _Th1 = case al_truthy(TcR15P) of
        true -> A2;
        false ->
            xa_be_x64_tramp_emit_gs_restore_ret(
                ".Ltramp_sh_gsp",
                ".Ltramp_sh_gsd",
                al_cons([0, "__xa_x64_tramp_gs_rest"], A2)
            )
    end,
    _Th2 = xa_be_x64_tramp_sh_entry(TcR15P, _Th1),
    _Th3 = xa_be_x64_tramp_sh_exit(TcR15P, _Th2),
    _Th4 = xa_be_x64_tramp_sh_catch(TcR15P, _Th3),
    lists:reverse(_Th4).

%% Emit inline or outlined 15-slot TC save onto reversed IR accumulator `acc`.
% local
xa_be_x64_tramp_save_tc_opt(TcOffs, BaseOff, OutP, Acc) ->
    case al_truthy(OutP) of
        true -> [[9, "__xa_x64_tramp_tc_save"] | al_cons([14, 7, 5, BaseOff], Acc)];
        false -> xa_be_x64_tramp_save_tc(TcOffs, 0, BaseOff, Acc)
    end.

%% Emit inline or outlined 15-slot TC restore onto reversed IR accumulator `acc`.
% local
xa_be_x64_tramp_rest_tc_opt(TcOffs, BaseOff, OutP, Acc) ->
    case al_truthy(OutP) of
        true -> [[9, "__xa_x64_tramp_tc_rest"] | al_cons([14, 7, 5, BaseOff], Acc)];
        false -> xa_be_x64_tramp_restore_tc(TcOffs, 0, BaseOff, Acc)
    end.

%% Emit SysV FFI v2 TC entry setup with optional outlined shared helper (`out-p`). Both `gs:` and `tc-r15`
%% admit the 4-slot fast path strictly when `TC[70040]==TC[70072]==TC[70064]==0` and clear ffi-last-err through
%% `xa-be-x64-tramp-clear-err-onto`, keeping `rt_lib_err_active` balanced on every export and callback.
xa_be_x64_tramp_sysv_entry_onto_opt(CSym, TcOffs, BaseOff, TcR15P, OutP, Acc) ->
    LCatchF = (".Ltramp_catf_" ++ CSym),
    LCatchR = (".Ltramp_catr_" ++ CSym),
    case al_truthy(OutP) of
        true ->
            _Th1 = Acc,
            _Th2 = al_cons([14, 7, 5, BaseOff], _Th1),
            _Th3 = al_cons([15, 6, LCatchF], _Th2),
            _Th4 = al_cons([15, 2, LCatchR], _Th3),
            al_cons([9, "__xa_x64_tramp_sysv_entry"], _Th4);
        false ->
            LReentIn = (".Ltramp_rin_" ++ CSym),
            LBody = (".Ltramp_body_" ++ CSym),
            AF0 = begin
                _Th1_1 = Acc,
                _Th2_1 = xa_be_x64_tramp_emit_const("70 0 70040;70 11 70072;25 11 0;70 1 70064;25 11 1", _Th1_1),
                _Th3_1 = al_cons([5, "ne", LReentIn], _Th2_1),
                xa_be_x64_tramp_emit_const("142 10 136 0;150 70040 1", _Th3_1)
            end,
            AF1 = xa_be_x64_tramp_clear_err_onto((".Ltramp_clrf_" ++ CSym), AF0),
            AF2 = begin
                _Th1_2 = AF1,
                _Th2_2 = al_cons([70, 11, 320], _Th1_2),
                _Th3_2 = al_cons([3, 5, al_wrap((BaseOff - 16)), 11], _Th2_2),
                _Th4_1 = al_cons([70, 11, 504], _Th3_2),
                _Th5 = al_cons([3, 5, al_wrap((BaseOff - 24)), 11], _Th4_1),
                _Th6 = al_cons([70, 11, 65496], _Th5),
                _Th7 = al_cons([3, 5, al_wrap((BaseOff - 80)), 11], _Th6),
                _Th8 = al_cons([70, 11, 216], _Th7),
                _Th9 = al_cons([3, 5, al_wrap((BaseOff - 96)), 11], _Th8),
                _Th10 = xa_be_x64_tramp_emit_const("71 344 5;71 352 4", _Th9),
                _Th11 = al_cons([15, 11, LCatchF], _Th10),
                al_cons([71, 360, 11], _Th11)
            end,
            AF3 = case al_truthy(TcR15P) of
                true -> al_cons([14, 2, 15, 8704], AF2);
                false -> [[11, 2, 8704] | al_cons([70, 2, 0], AF2)]
            end,
            AR0 = begin
                _Th1_3 = AF3,
                _Th2_3 = xa_be_x64_tramp_emit_const("142 2 0 0;3 2 8 5;3 2 16 4;15 0 rt_bad_ret;3 2 24 0;71 208 2", _Th1_3),
                _Th3_3 = al_cons([7, LBody], _Th2_3),
                _Th4_2 = al_cons([0, LReentIn], _Th3_3),
                xa_be_x64_tramp_emit_const("142 10 136 1;11 0 1;71 70040 0", _Th4_2)
            end,
            AR1 = xa_be_x64_tramp_save_tc_opt(TcOffs, BaseOff, nil, AR0),
            AR2 = begin
                _Th1_4 = AR1,
                _Th2_4 = xa_be_x64_tramp_emit_const("150 63392 0;150 320 3;150 200 0;150 224 0", _Th1_4),
                xa_be_x64_tramp_clear_err_onto((".Ltramp_clrr_" ++ CSym), _Th2_4)
            end,
            _Th1_5 = AR2,
            _Th2_5 = xa_be_x64_tramp_emit_const("71 344 5;71 352 4", _Th1_5),
            _Th3_4 = al_cons([15, 11, LCatchR], _Th2_5),
            _Th4_3 = al_cons([71, 360, 11], _Th3_4),
            _Th5_1 = xa_be_x64_tramp_catch_barrier_onto(CSym, _Th4_3),
            al_cons([0, LBody], _Th5_1)
    end.

%% Emit SysV FFI v2 normal-return TC restoration with optional outlined shared helper (`out-p`).
xa_be_x64_tramp_sysv_exit_onto_opt(CSym, TcOffs, BaseOff, OuterOff, Nparams, TcR15P, OutP, Acc) ->
    case al_truthy(OutP) of
        true ->
            _Th1 = Acc,
            _Th2 = al_cons([14, 7, 5, BaseOff], _Th1),
            al_cons([9, "__xa_x64_tramp_sysv_exit"], _Th2);
        false ->
            LClnR = (".Ltramp_clnr_" ++ CSym),
            LReentEx = (".Ltramp_rex_" ++ CSym),
            LClnF = (".Ltramp_clnf_" ++ CSym),
            LEpiOk = (".Ltramp_epok_" ++ CSym),
            Af0 = begin
                _Th1_1 = Acc,
                _Th2_1 = al_cons([2, 10, 5, OuterOff], _Th1_1),
                _Th3 = xa_be_x64_tramp_emit_const("2 11 10 136;28 11 11", _Th2_1),
                _Th4 = al_cons([5, "ne", LReentEx], _Th3),
                _Th5 = xa_be_x64_tramp_emit_const("70 11 70064;28 11 11", _Th4),
                _Th6 = al_cons([5, "e", LClnF], _Th5),
                _Th7 = xa_be_x64_tramp_emit_const("163 7 7;9 rt_ffi_cleanup_unwind", _Th6),
                _Th8 = al_cons([0, LClnF], _Th7),
                _Th9 = xa_be_x64_tramp_clear_err_onto((".Ltramp_cexf_" ++ CSym), _Th8),
                xa_be_x64_tramp_emit_const("150 208 0;150 200 0;150 224 0", _Th9)
            end,
            _Th1_3 = begin
                _Th1_2 = Af0,
                _Th2_2 = al_cons([2, 11, 5, al_wrap((BaseOff - 16))], _Th1_2),
                _Th3_1 = al_cons([71, 320, 11], _Th2_2),
                _Th4_1 = al_cons([2, 11, 5, al_wrap((BaseOff - 24))], _Th3_1),
                _Th5_1 = al_cons([71, 504, 11], _Th4_1),
                _Th6_1 = al_cons([2, 11, 5, al_wrap((BaseOff - 80))], _Th5_1),
                _Th7_1 = al_cons([71, 65496, 11], _Th6_1),
                _Th8_1 = al_cons([2, 11, 5, al_wrap((BaseOff - 96))], _Th7_1),
                _Th9_1 = xa_be_x64_tramp_emit_const("71 216 11;71 70016 12;71 70024 13;150 70040 0", _Th8_1),
                _Th10 = al_cons([2, 10, 5, OuterOff], _Th9_1),
                _Th11 = al_cons([7, LEpiOk], _Th10),
                _Th12 = al_cons([0, LReentEx], _Th11),
                _Th13 = al_cons([2, 7, 5, al_wrap((BaseOff - 112))], _Th12),
                _Th14 = xa_be_x64_tramp_emit_const("70 11 70064;22 11 7", _Th13),
                _Th15 = al_cons([5, "e", LClnR], _Th14),
                _Th16 = al_cons([9, "rt_ffi_cleanup_unwind"], _Th15),
                al_cons([0, LClnR], _Th16)
            end,
            _Th2_3 = xa_be_x64_tramp_rest_tc_opt(TcOffs, BaseOff, nil, _Th1_3),
            _Th3_2 = xa_be_x64_tramp_clear_err_onto((".Ltramp_cexr_" ++ CSym), _Th2_3),
            _Th4_2 = xa_be_x64_tramp_emit_const("71 70016 12;71 70024 13;70 11 70040;12 11 1;71 70040 11", _Th3_2),
            _Th5_2 = al_cons([2, 10, 5, OuterOff], _Th4_2),
            al_cons([0, LEpiOk], _Th5_2)
    end.

%% Emit SysV FFI v2 nogc fast and reentrant catch handlers with optional outlined shared helpers (`out-p`).
xa_be_x64_tramp_sysv_catch_onto_opt(CSym, TcOffs, BaseOff, OuterOff, TcR15P, OutP, Acc) ->
    LCatchF = (".Ltramp_catf_" ++ CSym),
    LCatchR = (".Ltramp_catr_" ++ CSym),
    LEpiEr = (".Ltramp_eper_" ++ CSym),
    case al_truthy(OutP) of
        true ->
            _Th1 = Acc,
            _Th2 = al_cons([0, LCatchF], _Th1),
            _Th3 = al_cons([14, 7, 5, BaseOff], _Th2),
            _Th4 = al_cons([9, "__xa_x64_tramp_sysv_catch_f"], _Th3),
            _Th5 = al_cons([7, LEpiEr], _Th4),
            _Th6 = al_cons([0, LCatchR], _Th5),
            _Th7 = al_cons([14, 7, 5, BaseOff], _Th6),
            _Th8 = al_cons([9, "__xa_x64_tramp_sysv_catch_r"], _Th7),
            al_cons([0, LEpiEr], _Th8);
        false ->
            Af0 = begin
                _Th1_1 = Acc,
                _Th2_1 = al_cons([0, LCatchF], _Th1_1),
                xa_be_x64_tramp_emit_const("4 3 7;4 14 7", _Th2_1)
            end,
            Af1 = case al_truthy(TcR15P) of
                true -> Af0;
                false -> al_cons([4, 15, 7], Af0)
            end,
            Af = begin
                _Th1_2 = Af1,
                _Th2_2 = xa_be_x64_tramp_emit_const("1 7 0;9 rt_ffi_set_last_err_val", _Th1_2),
                _Th3_1 = al_cons([2, 7, 5, al_wrap((BaseOff - 80))], _Th2_2),
                _Th4_1 = xa_be_x64_tramp_emit_const(
                    "4 6 1;9 rt_arena_unwind_to_depth;163 7 7;9 rt_ffi_cleanup_unwind;150 208 0;150 63392 0;150 200 0;150 224 0",
                    _Th3_1
                ),
                _Th5_1 = al_cons([2, 11, 5, al_wrap((BaseOff - 16))], _Th4_1),
                _Th6_1 = al_cons([71, 320, 11], _Th5_1),
                _Th7_1 = al_cons([2, 11, 5, al_wrap((BaseOff - 24))], _Th6_1),
                _Th8_1 = al_cons([71, 504, 11], _Th7_1),
                _Th9 = al_cons([2, 11, 5, al_wrap((BaseOff - 80))], _Th8_1),
                _Th10 = al_cons([71, 65496, 11], _Th9),
                _Th11 = al_cons([2, 11, 5, al_wrap((BaseOff - 96))], _Th10),
                _Th12 = xa_be_x64_tramp_emit_const("71 216 11;71 70016 12;71 70024 13;150 70040 0", _Th11),
                _Th13 = al_cons([2, 10, 5, OuterOff], _Th12),
                al_cons([7, LEpiEr], _Th13)
            end,
            Ar0 = begin
                _Th1_3 = Af,
                _Th2_3 = al_cons([0, LCatchR], _Th1_3),
                xa_be_x64_tramp_emit_const("4 3 7;4 14 7", _Th2_3)
            end,
            Ar1 = case al_truthy(TcR15P) of
                true -> Ar0;
                false -> al_cons([4, 15, 7], Ar0)
            end,
            _Th1_5 = begin
                _Th1_4 = Ar1,
                _Th2_4 = xa_be_x64_tramp_emit_const("1 7 0;9 rt_ffi_set_last_err_val", _Th1_4),
                _Th3_2 = al_cons([2, 7, 5, al_wrap((BaseOff - 80))], _Th2_4),
                _Th4_2 = xa_be_x64_tramp_emit_const("4 6 1;9 rt_arena_unwind_to_depth", _Th3_2),
                _Th5_2 = al_cons([2, 7, 5, al_wrap((BaseOff - 112))], _Th4_2),
                al_cons([9, "rt_ffi_cleanup_unwind"], _Th5_2)
            end,
            _Th2_5 = xa_be_x64_tramp_rest_tc_opt(TcOffs, BaseOff, nil, _Th1_5),
            _Th3_3 = xa_be_x64_tramp_emit_const(
                "150 70048 1;71 70016 12;71 70024 13;70 11 70040;12 11 1;71 70040 11",
                _Th2_5
            ),
            _Th4_3 = al_cons([2, 10, 5, OuterOff], _Th3_3),
            al_cons([0, LEpiEr], _Th4_3)
    end.

%% Return t when `params`/`ret-ty` qualify for the inline scalar register-direct Tier-0 fast path (0..6 GPR scalar params,
%% scalar/void return).
% local
xa_be_x64_tramp_fast_sig_p(Params, RetTy, N) ->
    case (Params =:= nil orelse Params =:= []) of
        true ->
            ((RetTy =:= "i64") orelse
                (RetTy =:= "int") orelse
                (RetTy =:= "u64") orelse
                (RetTy =:= "c-ptr") orelse
                (RetTy =:= "i32") orelse
                (RetTy =:= "u32") orelse
                (RetTy =:= "bool") orelse
                (RetTy =:= "void"));
        false ->
            Fty = xa_be_x64_param_fty(al_car(Params)),
            case (N < 6) of
                true ->
                    case ((Fty =:= "i64") orelse
                        (Fty =:= "int") orelse
                        (Fty =:= "u64") orelse
                        (Fty =:= "c-ptr") orelse
                        (Fty =:= "i32") orelse
                        (Fty =:= "u32") orelse
                        (Fty =:= "bool")) of
                        true ->
                            xa_be_x64_tramp_fast_sig_p(al_cdr(Params), RetTy, al_wrap((N + 1)));
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Emit non-destructive in-place fixnum range checks for 0..6 scalar GPR args (branching to `l-sl` on overflow
%% before modifying any incoming C argument register).
% local
xa_be_x64_tramp_fast_chk_args(Params, Idx, LSl, Acc) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> Acc;
        false ->
            Fty = xa_be_x64_param_fty(al_car(Params)),
            Reg = al_nth(Idx, [7, 6, 2, 1, 8, 9]),
            xa_be_x64_tramp_fast_chk_args(
                al_cdr(Params),
                al_wrap((Idx + 1)),
                LSl,
                case ((Fty =:= "u64") orelse (Fty =:= "c-ptr")) of
                    true -> _Th1 = Acc,
                    _Th2 = al_cons([1, 11, Reg], _Th1),
                    _Th3 = al_cons([35, 11, 60], _Th2),
                    _Th4 = al_cons([28, 11, 11], _Th3),
                    al_cons([5, "ne", LSl], _Th4);
                    false -> case ((Fty =:= "i64") orelse (Fty =:= "int")) of
                        true -> _Th1_1 = Acc,
                        _Th2_1 = al_cons([1, 11, Reg], _Th1_1),
                        _Th3_1 = al_cons([34, 11, 3], _Th2_1),
                        _Th4_1 = al_cons([36, 11, 3], _Th3_1),
                        _Th5 = al_cons([22, Reg, 11], _Th4_1),
                        al_cons([5, "ne", LSl], _Th5);
                        false -> Acc
                    end
                end
            )
    end.

%% Tag 0..6 validated scalar GPR args in-place in SysV registers `rdi..r9` (zero stack spills/reloads).
% local
xa_be_x64_tramp_fast_tag_args(Params, Idx, Acc) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> Acc;
        false ->
            Fty = xa_be_x64_param_fty(al_car(Params)),
            Reg = al_nth(Idx, [7, 6, 2, 1, 8, 9]),
            xa_be_x64_tramp_fast_tag_args(
                al_cdr(Params),
                al_wrap((Idx + 1)),
                case ((Fty =:= "i64") orelse (Fty =:= "int") orelse (Fty =:= "u64") orelse (Fty =:= "c-ptr")) of
                    true -> al_cons([34, Reg, 3], Acc);
                    false -> case (Fty =:= "i32") of
                        true -> _Th1 = Acc,
                        _Th2 = al_cons([145, 32, Reg, Reg], _Th1),
                        al_cons([34, Reg, 3], _Th2);
                        false -> case (Fty =:= "u32") of
                            true -> _Th1_1 = Acc,
                            _Th2_1 = al_cons([56, Reg, Reg], _Th1_1),
                            al_cons([34, Reg, 3], _Th2_1);
                            false -> case (Fty =:= "bool") of
                                true -> _Th1_2 = Acc,
                                _Th2_2 = al_cons([31, Reg, 255], _Th1_2),
                                _Th3 = al_cons([28, Reg, Reg], _Th2_2),
                                _Th4 = al_cons([4, 11, 7], _Th3),
                                _Th5 = al_cons([16, 10, "rt_val_t"], _Th4),
                                _Th6 = al_cons([76, "ne", 11, 10], _Th5),
                                al_cons([1, Reg, 11], _Th6);
                                false -> Acc
                            end
                        end
                    end
                end
            )
    end.

%% Return t when `params` contains any 64-bit integer/pointer type that can overflow 61/60-bit fixnum range.
% local
xa_be_x64_tramp_has_ovf_arg_p(Params) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> nil;
        false ->
            Fty = xa_be_x64_param_fty(al_car(Params)),
            case (Fty =:= "i64") of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case (Fty =:= "int") of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case (Fty =:= "u64") of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    case (Fty =:= "c-ptr") of
                                        AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                        _ ->
                                            xa_be_x64_tramp_has_ovf_arg_p(al_cdr(Params))
                                    end
                            end
                    end
            end
    end.

%% Load 0..6 saved C GPR args from `[r10 + i*8]` directly into `rdi..r9` onto reversed `acc`.
% local
xa_be_x64_tramp_fast_load_cargs(I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            xa_be_x64_tramp_fast_load_cargs(
                al_wrap((I + 1)),
                N,
                al_cons([2, al_nth(I, [7, 6, 2, 1, 8, 9]), 10, al_wrap((I * 8))], Acc)
            )
    end.

%% Emit SysV x86-64 FFI v2 (0..16 params) export-c / callback trampoline with optional outlined cold helpers (`out-p`).
%% Single unified frame (`rbp+216`) for exact DWARF CFI across all normal/catch paths; 0..6 scalar GPR exports skip
%% GC-slot nil-fills and stack marshaling on the fixnum fast path, falling back to cold `.Ltramp_msl` on BigInt overflow.
xa_be_x64_emit_export_c_tramp_sysv_v2_opt(CSym, AlienFn, Params, RetTy, TcR15P, OnErr, OutP) ->
    Nparams = xa_list_len(Params),
    ArgCnts = xa_be_x64_count_param_tys(Params, 0, 0),
    Ngpr = al_car(ArgCnts),
    Nfpr = al_cdr(ArgCnts),
    MSlots = case (Nparams > 0) of
        true -> Nparams;
        false -> 1
    end,
    BaseOff = al_wrap((-16 - al_wrap((MSlots * 8)))),
    OuterOff = al_wrap((BaseOff - 120)),
    RawFrame = al_wrap((al_wrap((MSlots * 8)) + 128)),
    FrameSz = case ((RawFrame band 15) =:= 0) of
        true -> RawFrame;
        false -> al_wrap((RawFrame + 8))
    end,
    TcOffs = [208, 63392, 320, 504, 344, 352, 360, 376, 384, 392, 65496, 200, 216, 224, 70064],
    LFail = (".Ltramp_fail_" ++ CSym),
    LPrOk = (".Ltramp_prok_" ++ CSym),
    LDnOk = (".Ltramp_dnok_" ++ CSym),
    LPrEr = (".Ltramp_prer_" ++ CSym),
    LDnEr = (".Ltramp_dner_" ++ CSym),
    LGsKeep = (".Ltramp_gsk_" ++ CSym),
    LMsl = (".Ltramp_msl_" ++ CSym),
    LGo = (".Ltramp_go_" ++ CSym),
    ScFastP = case al_truthy(OutP) of true -> xa_be_x64_tramp_fast_sig_p(Params, RetTy, 0); false -> nil end,
    A0Pre = begin
        _Th1 = [[0, CSym]],
        _Th2 = al_cons([18, 3], _Th1),
        _Th3 = al_cons([18, 5], _Th2),
        _Th4 = al_cons([18, 12], _Th3),
        _Th5 = al_cons([18, 13], _Th4),
        _Th6 = al_cons([18, 14], _Th5),
        _Th7 = al_cons([18, 15], _Th6),
        al_cons([12, 4, 152], _Th7)
    end,
    A0G = xa_be_x64_tramp_save_gprs(
        0,
        case (Ngpr > 6) of
            true -> 6;
            false -> Ngpr
        end,
        A0Pre
    ),
    A0F = xa_be_x64_tramp_save_fprs(
        0,
        case (Nfpr > 8) of
            true -> 8;
            false -> Nfpr
        end,
        A0G
    ),
    A0 = al_cons([9, "rt_lib_enter"], A0F),
    A1a = begin
        _Th1_1 = A0,
        _Th2_1 = al_cons([28, 0, 0], _Th1_1),
        al_cons([5, "e", LFail], _Th2_1)
    end,
    A1b = case al_truthy(TcR15P) of
        true ->
            _Th1_2 = A1a,
            xa_be_x64_tramp_emit_const("1 15 0;70 12 70016;70 13 70024;4 3 7;4 14 7", _Th1_2);
        false ->
            _Th1_3 = A1a,
            _Th2_2 = xa_be_x64_tramp_emit_const("3 4 112 2;3 4 120 0;2 11 0 70032;3 4 128 11;22 2 0", _Th1_3),
            _Th3_1 = al_cons([5, "e", LGsKeep], _Th2_2),
            _Th4_1 = al_cons([3, 0, 70032, 2], _Th3_1),
            _Th5_1 = al_cons([0, LGsKeep], _Th4_1),
            xa_be_x64_tramp_emit_const("2 12 0 70016;2 13 0 70024;4 3 7;4 14 7;4 15 7", _Th5_1)
    end,
    A1 = begin
        _Th1_4 = A1b,
        _Th2_3 = xa_be_x64_tramp_emit_const("1 10 4;20 0;1 5 4", _Th1_4),
        _Th3_2 = al_cons([
    20,
    case al_truthy(ScFastP) of
        true -> 0;
        false -> MSlots
    end
], _Th2_3),
        _Th4_2 = al_cons([12, 4, FrameSz], _Th3_2),
        al_cons([3, 5, OuterOff, 10], _Th4_2)
    end,
    A2 = case al_truthy(ScFastP) of
        true -> A1;
        false -> xa_be_x64_tramp_nil_slots(0, MSlots, A1)
    end,
    A4 = xa_be_x64_tramp_sysv_entry_onto_opt(CSym, TcOffs, BaseOff, TcR15P, OutP, A2),
    A6 = case al_truthy(ScFastP) of
        true ->
            _Th1_5 = A4,
            _Th2_4 = al_cons([2, 10, 5, OuterOff], _Th1_5),
            _Th3_3 = xa_be_x64_tramp_fast_load_cargs(0, Nparams, _Th2_4),
            _Th4_3 = xa_be_x64_tramp_fast_chk_args(Params, 0, LMsl, _Th3_3),
            _Th5_2 = xa_be_x64_tramp_fast_tag_args(Params, 0, _Th4_3),
            al_cons([0, LGo], _Th5_2);
        false ->
            A5 = xa_be_x64_tramp_marshal_args_sysv(Params, 0, 0, 0, 0, OuterOff, CSym, A4),
            xa_be_x64_tramp_load_alien_args(
                0,
                case ((Nparams > 0) andalso (Nparams =< 6)) of
                    true -> al_wrap((Nparams - 1));
                    false -> Nparams
                end,
                A5
            )
    end,
    A7 = al_cons([9, AlienFn], A6),
    A8 = xa_be_x64_tramp_unmarshal_ret(RetTy, OuterOff, CSym, A7),
    A11 = xa_be_x64_tramp_sysv_exit_onto_opt(CSym, TcOffs, BaseOff, OuterOff, Nparams, TcR15P, OutP, A8),
    A12 = case al_truthy(TcR15P) of
        true -> A11;
        false -> case al_truthy(OutP) of
            true -> A11;
            false -> xa_be_x64_tramp_emit_gs_restore(LPrOk, LDnOk, A11)
        end
    end,
    A13 = case (RetTy =:= "void") of
        true -> A12;
        false -> case (RetTy =:= "f64") of
            true -> al_cons([95, 0, 10, 0], A12);
            false -> case (RetTy =:= "f32") of
                true -> al_cons([114, 0, 10, 0], A12);
                false -> al_cons([2, 0, 10, 0], A12)
            end
        end
    end,
    LEp = (".Ltramp_ep_" ++ CSym),
    A14 = begin
        _Th1_6 = A13,
        _Th2_5 = al_cons([1, 4, 10], _Th1_6),
        _Th3_4 = al_cons([0, LEp], _Th2_5),
        _Th4_4 = al_cons([11, 4, 152], _Th3_4),
        _Th5_3 = al_cons([19, 15], _Th4_4),
        _Th6_1 = al_cons([19, 14], _Th5_3),
        _Th7_1 = al_cons([19, 13], _Th6_1),
        _Th8 = al_cons([19, 12], _Th7_1),
        _Th9 = al_cons([19, 5], _Th8),
        _Th10 = al_cons([19, 3], _Th9),
        al_cons([21], _Th10)
    end,
    A15 = case (al_truthy(ScFastP) andalso al_truthy(xa_be_x64_tramp_has_ovf_arg_p(Params))) of
        true ->
            _Th1_7 = [[142, 5, -8, MSlots] | al_cons([0, LMsl], A14)],
            _Th2_6 = xa_be_x64_tramp_nil_slots(0, MSlots, _Th1_7),
            _Th3_5 = xa_be_x64_tramp_marshal_args_sysv(Params, 0, 0, 0, 0, OuterOff, CSym, _Th2_6),
            _Th4_5 = xa_be_x64_tramp_load_alien_args(0, al_wrap((Nparams - 1)), _Th3_5),
            al_cons([7, LGo], _Th4_5);
        false -> A14
    end,
    A17 = xa_be_x64_tramp_sysv_catch_onto_opt(CSym, TcOffs, BaseOff, OuterOff, TcR15P, OutP, A15),
    A18 = case al_truthy(TcR15P) of
        true -> A17;
        false -> case al_truthy(OutP) of
            true -> al_cons([9, "__xa_x64_tramp_gs_rest"], A17);
            false -> xa_be_x64_tramp_emit_gs_restore(LPrEr, LDnEr, A17)
        end
    end,
    A19 = xa_be_x64_tramp_err_ret_onto(RetTy, OnErr, A18),
    _Th1_9 = begin
        _Th1_8 = A19,
        _Th2_7 = al_cons([1, 4, 10], _Th1_8),
        al_cons([7, LEp], _Th2_7)
    end,
    _Th2_8 = al_cons([0, LFail], _Th1_9),
    _Th3_6 = xa_be_x64_tramp_err_ret_onto(RetTy, OnErr, _Th2_8),
    _Th4_6 = al_cons([7, LEp], _Th3_6),
    lists:reverse(_Th4_6).

%% Emit self-contained SysV x86-64 FFI v2 export-c / callback trampoline with explicit `:on-error` sentinel.
xa_be_x64_emit_export_c_tramp_sysv_v2_err(CSym, AlienFn, Params, RetTy, TcR15P, OnErr) ->
    xa_be_x64_emit_export_c_tramp_sysv_v2_opt(CSym, AlienFn, Params, RetTy, TcR15P, OnErr, nil).

%% Count GPR and FP parameters in an export-c parameter list (`c-bytes` consumes 2 GPR slots), returning (cons ng nf).
xa_be_x64_count_param_tys(Params, Ng, Nf) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> al_cons(Ng, Nf);
        false ->
            Fty = xa_be_x64_param_fty(al_car(Params)),
            case ((Fty =:= "f64") orelse (Fty =:= "f32")) of
                true -> xa_be_x64_count_param_tys(al_cdr(Params), Ng, al_wrap((Nf + 1)));
                false -> case ((Fty =:= "c-bytes") orelse (Fty =:= "c-bytes-view") orelse (Fty =:= "c-mut-bytes")) of
                    true -> xa_be_x64_count_param_tys(al_cdr(Params), al_wrap((Ng + 2)), Nf);
                    false -> xa_be_x64_count_param_tys(al_cdr(Params), al_wrap((Ng + 1)), Nf)
                end
            end
    end.

%% Emit x86-64 export-c trampoline IR with optional shared-helper outlining (`out-p`).
xa_be_x64_emit_export_c_tramp_lbl_td_opt(ExportDecl, LibPfx, Flbl, Td, OutP) ->
    CSym = xa_ffi_exp_c_sym(ExportDecl),
    AlienFn = case is_list(Flbl) of
        true -> Flbl;
        false -> al_str(xa_ffi_exp_alien_fn(ExportDecl))
    end,
    Params = xa_ffi_exp_params(ExportDecl),
    RetTy = al_str(xa_ffi_exp_ret(ExportDecl)),
    OnErr = xa_ffi_exp_on_error(ExportDecl),
    Win64P = case (not (Td =:= nil orelse Td =:= [])) of true -> xa_tgt_win64_abi_p(Td); false -> nil end,
    TcR15P = case (not (Td =:= nil orelse Td =:= [])) of true -> xa_tgt_tc_r15_p(Td); false -> nil end,
    case al_truthy(Win64P) of
        true -> xa_be_x64_emit_export_c_tramp_win64_err(CSym, AlienFn, Params, RetTy, OnErr);
        false -> case al_truthy(TcR15P) of
            true -> xa_be_x64_emit_export_c_tramp_sysv_v2_opt(CSym, AlienFn, Params, RetTy, true, OnErr, OutP);
            false -> xa_be_x64_emit_export_c_tramp_sysv_v2_opt(CSym, AlienFn, Params, RetTy, nil, OnErr, OutP)
        end
    end.

%% Emit x86-64 export-c trampoline IR for target descriptor td (SysV 0..16, Android-x64 tc-r15, Win64).
xa_be_x64_emit_export_c_tramp_lbl_td(ExportDecl, LibPfx, Flbl, Td) ->
    xa_be_x64_emit_export_c_tramp_lbl_td_opt(ExportDecl, LibPfx, Flbl, Td, nil).

%% Push a catch-return barrier record {prev, rbp, rsp, rt_bad_ret} above the outer frames' records onto the reversed
%% trampoline IR (gs:[208] is saved and restored by the caller on both exits), matching the SysV v1 export-c trampoline:
%% nested catch-return frames never overwrite outer records and an escaping return-val traps into the catch path.
xa_be_x64_tramp_catch_barrier_onto(CSym, Acc) ->
    LCbZero = (".Ltramp_cbz_" ++ CSym),
    LCbChk = (".Ltramp_cbc_" ++ CSym),
    LCbPush = (".Ltramp_cbp_" ++ CSym),
    _Th1 = Acc,
    _Th2 = xa_be_x64_tramp_emit_const("70 1 208;10 1 0", _Th1),
    _Th3 = al_cons([5, "e", LCbZero], _Th2),
    _Th4 = xa_be_x64_tramp_emit_const("14 2 1 32;70 0 0;11 0 63392;22 2 0", _Th3),
    _Th5 = al_cons([5, "ne", LCbChk], _Th4),
    _Th6 = xa_be_x64_tramp_emit_const("70 2 0;11 2 66624", _Th5),
    _Th7 = al_cons([7, LCbPush], _Th6),
    _Th8 = al_cons([0, LCbChk], _Th7),
    _Th9 = xa_be_x64_tramp_emit_const("70 0 0;11 0 69632;22 2 0;5 ae rt_err_catch_depth", _Th8),
    _Th10 = al_cons([7, LCbPush], _Th9),
    _Th11 = al_cons([0, LCbZero], _Th10),
    _Th12 = xa_be_x64_tramp_emit_const("70 2 0;11 2 8704", _Th11),
    _Th13 = al_cons([0, LCbPush], _Th12),
    xa_be_x64_tramp_emit_const("3 2 0 1;3 2 8 5;3 2 16 4;15 0 rt_bad_ret;3 2 24 0;71 208 2", _Th13).

%% Clear this thread's ffi-last-err (TC[70048]) and, only on its 1 -> 0 transition, lock-decrement rt_lib_err_active
%% inline (r10/r11 scratch, flags clobbered) as rt_ffi_clear_last_err does, with no call or extra runtime root: the
%% count then equals the number of TCs holding an unread alien_last_error, which the TC-free leaf entry guard needs.
%% Every SysV v2 entry and normal exit (`gs:` and `tc-r15`, exports and static callbacks) clears through it.
xa_be_x64_tramp_clear_err_onto(LSkip, Acc) ->
    _Th1 = Acc,
    _Th2 = xa_be_x64_tramp_emit_const("70 11 70048;28 11 11", _Th1),
    _Th3 = al_cons([5, "e", LSkip], _Th2),
    _Th4 = xa_be_x64_tramp_emit_const("150 70048 0;15 11 rt_lib_err_active;4 10 -1;72 11 0 10", _Th3),
    al_cons([0, LSkip], _Th4).

% local
% -spec xa_be_x64_pp_sld_has_cand_p(any()) -> boolean().
xa_be_x64_pp_sld_has_cand_p(Xs) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse al_null(al_cdr(Xs))) of
        true -> nil;
        false ->
            I0 = al_car(Xs),
            Op = al_car(I0),
            R1 = al_cdr(Xs),
            case (not ((Op =:= 42) orelse (Op =:= 120))) of
                true -> xa_be_x64_pp_sld_has_cand_p(R1);
                false ->
                    D = al_nth(1, I0),
                    Rc = case ((al_car(al_car(R1)) =:= 0) andalso al_pairp(al_cdr(R1))) of
                        true -> al_cdr(R1);
                        false -> R1
                    end,
                    I1 = al_car(Rc),
                    O1 = al_car(I1),
                    case (al_pairp(al_cdr(Rc)) andalso
                        al_truthy(begin
                            O2 = al_car(al_car(al_cdr(Rc))),
                            (((O2 =:= 5) orelse (O2 =:= 6)) andalso
                                ((((O1 =:= 22) orelse (O1 =:= 28)) andalso
                                        (not (al_nth(1, I1) =:= D)) andalso
                                        (not (al_nth(2, I1) =:= D))) orelse
                                    ((O1 =:= 10) andalso (not (al_nth(1, I1) =:= D)))))
                        end)) of
                        true -> true;
                        false -> xa_be_x64_pp_sld_has_cand_p(R1)
                    end
            end
    end.

xa_be_x64_pp_sld_lv_ctx(Ir, NoMvRetP, LvCtx) ->
    case (not (LvCtx =:= nil orelse LvCtx =:= [])) of
        true -> LvCtx;
        false ->
            RefM = xa_be_x64_collect_ref_lbls(Ir, #{}),
            Sp = xa_be_x64_lv_split(Ir, RefM, nil, 0, nil, nil, nil, (not al_truthy(NoMvRetP)), nil, #{}),
            BlksRaw = al_nth(0, Sp),
            LblToBid = al_nth(1, Sp),
            RetMask = case al_truthy(xa_be_x64_lv_has_lcall_p(Ir, nil, nil)) of
                true -> 131071;
                false -> case al_truthy(al_nth(2, Sp)) of
                    true -> 61759;
                    false -> case (NoMvRetP =:= sr1) of
                        true -> 61497;
                        false -> 61501
                    end
                end
            end,
            Blks = case (BlksRaw =:= nil orelse BlksRaw =:= []) of
                true -> nil;
                false -> xa_be_x64_lv_prep_blks(BlksRaw, LblToBid, nil, RetMask, nil)
            end,
            LiveInM = case (Blks =:= nil orelse Blks =:= []) of
                true -> nil;
                false -> xa_be_x64_lv_solve(Blks, al_len(Blks))
            end,
            case (LiveInM =:= nil orelse LiveInM =:= []) of
                true -> nil;
                false -> [LblToBid, LiveInM, RetMask, -1]
            end
    end.

%% Explicit allowlist of strictly 0-argument non-returning runtime traps (excludes returning `rt_err_i64_msg`,
%% `rt_err_user`, and all argument-taking `rt_err_*` routines).
% -spec xa_be_x64_pp_sld_trap_call_p(any()) -> boolean().
xa_be_x64_pp_sld_trap_call_p(Tgt) ->
    (is_list(Tgt) andalso
        ((Tgt =:= "rt_prim_oob") orelse
            (Tgt =:= "rt_prim_oob_val") orelse
            (Tgt =:= "rt_div_zero") orelse
            (Tgt =:= "rt_gc_oom") orelse
            (Tgt =:= "rt_sb_stack_err") orelse
            (Tgt =:= "rt_sandbox_fuel_err") orelse
            (Tgt =:= "rt_err_pair") orelse
            (Tgt =:= "rt_err_pair_val") orelse
            (Tgt =:= "rt_err_not_num") orelse
            (Tgt =:= "rt_err_not_num_val") orelse
            (Tgt =:= "rt_err_not_str") orelse
            (Tgt =:= "rt_err_not_str_val") orelse
            (Tgt =:= "rt_err_not_vec") orelse
            (Tgt =:= "rt_err_str_big") orelse
            (Tgt =:= "rt_err_str_big_val") orelse
            (Tgt =:= "rt_err_arity") orelse
            (Tgt =:= "rt_err_notfn") orelse
            (Tgt =:= "rt_err_type") orelse
            (Tgt =:= "rt_err_type_val") orelse
            (Tgt =:= "rt_err_match_arity") orelse
            (Tgt =:= "rt_err_match_fail") orelse
            (Tgt =:= "rt_err_i64raw_ovf") orelse
            (Tgt =:= "rt_err_catch_depth") orelse
            (Tgt =:= "rt_err_not_map") orelse
            (Tgt =:= "rt_err_not_slice") orelse
            (Tgt =:= "rt_err_depth") orelse
            (Tgt =:= "rt_err_i32_rng") orelse
            (Tgt =:= "rt_err_u8_rng") orelse
            (Tgt =:= "rt_err_f32add_len") orelse
            (Tgt =:= "rt_err_i32add_len") orelse
            (Tgt =:= "rt_err_nul") orelse
            (Tgt =:= "rt_err_io") orelse
            (Tgt =:= "rt_err_f64_int") orelse
            (Tgt =:= "rt_err_arena_depth"))).

%% Stage-0 tail-recursive CFG deadness proof for non-pointer-proven `d` (treats strictly 0-arg noreturn runtime
%% traps as dead exits; treats `op 75` (`pause`) as fallthrough; fails closed on all other calls or budget exhaustion).
% local
% -spec xa_be_x64_pp_sld_dead_cfg_p(integer(), any(), any(), any(), any(), integer(), any(), any(), integer()) -> boolean().
xa_be_x64_pp_sld_dead_cfg_p(D, Xs, LtM, Wl, Seen, Fuel, Em, Ev, RetM) ->
    case (Fuel =< 0) of
        true -> nil;
        false -> case (Xs =:= nil orelse Xs =:= []) of
            true -> case (Wl =:= nil orelse Wl =:= []) of
                true -> true;
                false ->
                    Nx = al_car(Wl),
                    case maps:is_key(Nx, Seen) of
                        true -> xa_be_x64_pp_sld_dead_cfg_p(D, nil, LtM, al_cdr(Wl), Seen, Fuel, Em, Ev, RetM);
                        false ->
                            Tl = maps:get(Nx, LtM, nil),
                            case (Tl =:= nil orelse Tl =:= []) of
                                true -> nil;
                                false -> xa_be_x64_pp_sld_dead_cfg_p(D, Tl, LtM, al_cdr(Wl), al_put(Seen, Nx, true), Fuel, Em, Ev, RetM)
                            end
                    end
            end;
            false -> Ins = al_car(Xs),
            R1 = al_cdr(Xs),
            Op = al_car(Ins),
            Bit = al_wrap((1 bsl (D band 63))),
            case (Op =:= 0) of
                true -> Lbl = al_nth(1, Ins),
                case maps:is_key(Lbl, Seen) of
                    true -> xa_be_x64_pp_sld_dead_cfg_p(D, nil, LtM, Wl, Seen, Fuel, Em, Ev, RetM);
                    false ->
                        xa_be_x64_pp_sld_dead_cfg_p(
                            D,
                            R1,
                            LtM,
                            Wl,
                            al_put(Seen, Lbl, true),
                            al_wrap((Fuel - 1)),
                            Em,
                            Ev,
                            RetM
                        )
                end;
                false -> case ((Op =:= 51) orelse (Op =:= 75) orelse (Op =:= 191) orelse (Op =:= 267)) of
                    true -> xa_be_x64_pp_sld_dead_cfg_p(D, R1, LtM, Wl, Seen, al_wrap((Fuel - 1)), Em, Ev, RetM);
                    false -> case (Op =:= 21) of
                        true -> case ((RetM band Bit) =:= 0) of
                            true -> xa_be_x64_pp_sld_dead_cfg_p(D, nil, LtM, Wl, Seen, al_wrap((Fuel - 1)), Em, Ev, RetM);
                            false -> nil
                        end;
                        false -> case (Op =:= 9) of
                            true -> case al_truthy(xa_be_x64_pp_sld_trap_call_p(al_nth(1, Ins))) of
                                true -> xa_be_x64_pp_sld_dead_cfg_p(D, nil, LtM, Wl, Seen, al_wrap((Fuel - 1)), Em, Ev, RetM);
                                false -> nil
                            end;
                            false -> case ((Op =:= 7) orelse (Op =:= 8)) of
                                true -> Tgt = al_nth(1, Ins),
                                case al_truthy(xa_be_x64_peep_local_lbl_p(Tgt)) of
                                    true -> xa_be_x64_pp_sld_dead_cfg_p(D, nil, LtM, al_cons(Tgt, Wl), Seen, al_wrap((Fuel - 1)), Em, Ev, RetM);
                                    false -> nil
                                end;
                                false -> case ((Op =:= 5) orelse (Op =:= 6)) of
                                    true -> Tgt_1 = al_nth(2, Ins),
                                    case al_truthy(xa_be_x64_peep_local_lbl_p(Tgt_1)) of
                                        true -> xa_be_x64_pp_sld_dead_cfg_p(D, R1, LtM, al_cons(Tgt_1, Wl), Seen, al_wrap((Fuel - 1)), Em, Ev, RetM);
                                        false -> nil
                                    end;
                                    false -> case ((Op =:= 59) orelse (Op =:= 60)) of
                                        true -> nil;
                                        false -> U0 = xa_be_x64_lv_step(Ins, 0, Em, Ev, nil, 0),
                                        case (not ((U0 band Bit) =:= 0)) of
                                            true -> nil;
                                            false ->
                                                U1 = xa_be_x64_lv_step(Ins, Bit, Em, Ev, nil, 0),
                                                case ((U1 band Bit) =:= 0) of
                                                    true -> xa_be_x64_pp_sld_dead_cfg_p(D, nil, LtM, Wl, Seen, al_wrap((Fuel - 1)), Em, Ev, RetM);
                                                    false -> xa_be_x64_pp_sld_dead_cfg_p(D, R1, LtM, Wl, Seen, al_wrap((Fuel - 1)), Em, Ev, RetM)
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

%% Exact deadness check for register `d` starting at `xs` (peephole bounded scan + exact CFG `lv-ctx`).
% -spec xa_be_x64_pp_sld_dead_p(integer(), any(), any(), any(), any()) -> boolean().
xa_be_x64_pp_sld_dead_p(D, Xs, LtM, NoMvRetP, LvCtx) ->
    case xa_be_x64_pp_r2_dead_sr_p(D, Xs, LtM, NoMvRetP, 96) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (not (LvCtx =:= nil orelse LvCtx =:= [])) of
                true ->
                    case (not (D =:= al_nth(3, LvCtx))) of
                        true ->
                            xa_be_x64_pp_hbm_reg_dead_p(D, Xs, al_nth(0, LvCtx), al_nth(1, LvCtx), al_nth(2, LvCtx));
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Deadness check for non-pointer-proven `d` (adds CFG traversal treating 0-arg noreturn traps as dead exits).
% local
% -spec xa_be_x64_pp_sld_dead_nonptr_p(integer(), any(), any(), any(), any()) -> boolean().
xa_be_x64_pp_sld_dead_nonptr_p(D, Xs, LtM, NoMvRetP, LvCtx) ->
    case xa_be_x64_pp_sld_dead_p(D, Xs, LtM, NoMvRetP, LvCtx) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case ((LvCtx =:= nil orelse LvCtx =:= []) orelse (not (D =:= al_nth(3, LvCtx)))) of
                true ->
                    begin
                        Rm = case (LvCtx =:= nil orelse LvCtx =:= []) of
                            true -> 61501;
                            false -> al_nth(2, LvCtx)
                        end,
                        xa_be_x64_pp_sld_dead_cfg_p(D, Xs, LtM, nil, #{}, 2400, #{}, nil, Rm)
                    end;
                false -> nil
            end
    end.

%% Exact deadness check for register `d` at local branch target `lbl`.
% -spec xa_be_x64_pp_sld_dead_lbl_p(integer(), any(), any(), any(), any(), boolean()) -> boolean().
xa_be_x64_pp_sld_dead_lbl_p(D, Lbl, LtM, NoMvRetP, LvCtx, NonptrP) ->
    case case (not (LvCtx =:= nil orelse LvCtx =:= [])) of
        true ->
            case (not (D =:= al_nth(3, LvCtx))) of
                true ->
                    begin
                        Bid = maps:get(Lbl, al_nth(0, LvCtx), nil),
                        ((not (Bid =:= nil orelse Bid =:= [])) andalso
                            ((al_at(al_nth(1, LvCtx), Bid) band al_wrap((1 bsl (D band 63)))) =:= 0))
                    end;
                false -> nil
            end;
        false -> nil
    end of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            begin
                Tl = maps:get(Lbl, LtM, nil),
                case (not (Tl =:= nil orelse Tl =:= [])) of
                    true ->
                        case al_truthy(NonptrP) of
                            true -> xa_be_x64_pp_sld_dead_nonptr_p(D, Tl, LtM, NoMvRetP, LvCtx);
                            false -> xa_be_x64_pp_sld_dead_p(D, Tl, LtM, NoMvRetP, LvCtx)
                        end;
                    false -> nil
                end
            end
    end.

%% O(1) check: `(120 d ...)` consumed only by `(test d, d | cmp d, K); je/jne` (`0 <= K <= 2^31 - 1`) with `d` dead after.
% local
% -spec xa_be_x64_pp_sld_eq_dead_p(integer(), any(), any(), any(), any()) -> boolean().
xa_be_x64_pp_sld_eq_dead_p(D, Xs0, LtM, NoMvRetP, LvCtx) ->
    Xs = case ((is_list(Xs0) andalso Xs0 =/= []) andalso (al_car(al_car(Xs0)) =:= 0)) of
        true -> al_cdr(Xs0);
        false -> Xs0
    end,
    case ((not (is_list(Xs) andalso Xs =/= [])) orelse (not al_pairp(al_cdr(Xs)))) of
        true -> nil;
        false ->
            C1 = al_car(Xs),
            J1 = al_car(al_cdr(Xs)),
            Rest = al_cdr(al_cdr(Xs)),
            Oc = al_car(C1),
            Oj = al_car(J1),
            case ((Oj =:= 5) orelse (Oj =:= 6)) of
                true ->
                    case ((al_nth(1, J1) =:= "e") orelse (al_nth(1, J1) =:= "ne")) of
                        true ->
                            case (((Oc =:= 28) andalso (al_nth(1, C1) =:= D) andalso (al_nth(2, C1) =:= D)) orelse
                                ((Oc =:= 10) andalso
                                    (al_nth(1, C1) =:= D) andalso
                                    is_number(al_nth(2, C1)) andalso
                                    (not is_float(al_nth(2, C1))) andalso
                                    (al_nth(2, C1) >= 0) andalso
                                    (al_nth(2, C1) =< 2147483647))) of
                                true ->
                                    begin
                                        Lbl = al_nth(2, J1),
                                        Tl = maps:get(al_nth(2, J1), LtM, nil),
                                        case (not (Tl =:= nil orelse Tl =:= [])) of
                                            true ->
                                                case al_truthy(xa_be_x64_pp_r2_flags_dead_lt_p(Rest, LtM, 16)) of
                                                    true ->
                                                        case al_truthy(xa_be_x64_pp_r2_flags_dead_lt_p(Tl, LtM, 16)) of
                                                            true ->
                                                                case al_truthy(xa_be_x64_pp_sld_dead_nonptr_p(D, Rest, LtM, NoMvRetP, LvCtx)) of
                                                                    true ->
                                                                        xa_be_x64_pp_sld_dead_lbl_p(D, Lbl, LtM, NoMvRetP, LvCtx, true);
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
                            end;
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% O(1) check: `(120 d ...)` immediately followed by `[(0 L)] (145 32 d2 d)` with `d` dead after -> safe to demote to `op 42`.
% local
% -spec xa_be_x64_pp_sld_sext_dead_p(integer(), any(), any(), any(), any()) -> boolean().
xa_be_x64_pp_sld_sext_dead_p(D, Xs0, LtM, NoMvRetP, LvCtx) ->
    Xs = case ((is_list(Xs0) andalso Xs0 =/= []) andalso (al_car(al_car(Xs0)) =:= 0)) of
        true -> al_cdr(Xs0);
        false -> Xs0
    end,
    case (is_list(Xs) andalso Xs =/= []) of
        true ->
            begin
                Nx = al_car(Xs),
                case (al_car(Nx) =:= 145) of
                    true ->
                        case (al_nth(1, Nx) =:= 32) of
                            true ->
                                case (al_nth(3, Nx) =:= D) of
                                    true ->
                                        case (al_nth(2, Nx) =:= D) of
                                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                            _ ->
                                                xa_be_x64_pp_sld_dead_nonptr_p(D, al_cdr(Xs), LtM, NoMvRetP, LvCtx)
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

%% Extract length-prefixed bijective function tag `<len>_<name>` from entry label `(0 name)`.
%% Because the leading decimal length uniquely delimits `<name>`, distinct functions never share prefixes.
% local
% -spec xa_be_x64_pp_fn_tag(any()) -> string().
xa_be_x64_pp_fn_tag(Ir) ->
    S = case ((is_list(Ir) andalso Ir =/= []) andalso (al_car(al_car(Ir)) =:= 0)) of
        true -> al_str(al_nth(1, al_car(Ir)));
        false -> "fn"
    end,
    (al_str(al_len(S)) ++ "_" ++ S).

%% Allocate a fresh local label `(cat pfx sid)` unused in `lt-m` and `ref-m`, returning `(cons lbl next-sid)`.
% local
% -spec xa_be_x64_pp_sld_fresh_lbl(string(), integer(), any(), any()) -> any().
xa_be_x64_pp_sld_fresh_lbl(Pfx, Sid, LtM, RefM) ->
    Cand = (Pfx ++ al_str(Sid)),
    case (maps:is_key(Cand, LtM) orelse maps:is_key(Cand, RefM)) of
        true -> xa_be_x64_pp_sld_fresh_lbl(Pfx, al_wrap((Sid + 1)), LtM, RefM);
        false -> al_cons(Cand, al_wrap((Sid + 1)))
    end.

%% Rewrite pass for `xa-be-x64-pp-sink-ld32-cmp-ex`: sink pure indexed 32-bit loads past independent compares/branches
%% and apply exact-CFG `movsxd -> movl` demotion, prefixing any cold `(0 L_mid)` stubs with `fn-pfx`.
% local
% -spec xa_be_x64_pp_sld_rw(any(), any(), any(), any(), any(), boolean(), string(), integer(), boolean(), any(), any()) -> any().
xa_be_x64_pp_sld_rw(Xs, LtM, RefM, NoMvRetP, LvCtx, StubOkP, FnPfx, Sid, Chg, Acc, Stubs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true ->
            case (not al_truthy(Chg)) of
                true -> nil;
                false -> xa_rev_prepend(Acc, lists:reverse(Stubs))
            end;
        false ->
            I0 = al_car(Xs),
            R1 = al_cdr(Xs),
            Op0 = al_car(I0),
            case (Op0 =:= 6) of
                true -> xa_be_x64_pp_sld_rw(
                    R1,
                    LtM,
                    RefM,
                    NoMvRetP,
                    LvCtx,
                    StubOkP,
                    FnPfx,
                    Sid,
                    Chg,
                    al_cons([5, al_nth(1, I0), al_nth(2, I0)], Acc),
                    Stubs
                );
                false -> case (Op0 =:= 8) of
                    true -> xa_be_x64_pp_sld_rw(
                        R1,
                        LtM,
                        RefM,
                        NoMvRetP,
                        LvCtx,
                        StubOkP,
                        FnPfx,
                        Sid,
                        Chg,
                        al_cons([7, al_nth(1, I0)], Acc),
                        Stubs
                    );
                    false -> case (not ((Op0 =:= 42) orelse (Op0 =:= 120))) of
                        true -> xa_be_x64_pp_sld_rw(
                            R1,
                            LtM,
                            RefM,
                            NoMvRetP,
                            LvCtx,
                            StubOkP,
                            FnPfx,
                            Sid,
                            Chg,
                            al_cons(I0, Acc),
                            Stubs
                        );
                        false -> D = al_nth(1, I0),
                        NpP = ((61448 band al_wrap((1 bsl (D band 63)))) =:= 0),
                        MidL = case ((is_list(R1) andalso R1 =/= []) andalso
                            (al_car(al_car(R1)) =:= 0) andalso
                            al_truthy(xa_be_x64_peep_local_lbl_p(al_nth(1, al_car(R1))))) of
                            true -> al_nth(1, al_car(R1));
                            false -> nil
                        end,
                        Rc = case (MidL =:= nil orelse MidL =:= []) of
                            true -> R1;
                            false -> al_cdr(R1)
                        end,
                        case (((MidL =:= nil orelse MidL =:= []) orelse al_truthy(StubOkP)) andalso
                            (not (D =:= 4)) andalso
                            (not (D =:= 5)) andalso
                            (is_list(Rc) andalso Rc =/= []) andalso
                            al_pairp(al_cdr(Rc)) andalso
                            al_truthy(begin
                                I1 = al_car(Rc),
                                I2 = al_car(al_cdr(Rc)),
                                O1 = al_car(I1),
                                O2 = al_car(I2),
                                case ((O2 =:= 5) orelse (O2 =:= 6)) of
                                    true ->
                                        case ((((O1 =:= 22) orelse (O1 =:= 28)) andalso
                                                (not (al_nth(1, I1) =:= D)) andalso
                                                (not (al_nth(2, I1) =:= D))) orelse
                                            ((O1 =:= 10) andalso (not (al_nth(1, I1) =:= D)))) of
                                            true ->
                                                xa_be_x64_pp_sld_dead_lbl_p(D, al_nth(2, I2), LtM, NoMvRetP, LvCtx, NpP);
                                            false -> nil
                                        end;
                                    false -> nil
                                end
                            end)) of
                            true -> R2 = al_cdr(al_cdr(Rc)),
                            I1_1 = al_car(Rc),
                            I2_1 = al_car(al_cdr(Rc)),
                            J2 = case (al_car(I2_1) =:= 6) of
                                true -> [5, al_nth(1, I2_1), al_nth(2, I2_1)];
                                false -> I2_1
                            end,
                            Dem = case (Op0 =:= 120) of
                                true ->
                                    case xa_be_x64_pp_sld_eq_dead_p(D, R2, LtM, NoMvRetP, LvCtx) of
                                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                        _ ->
                                            xa_be_x64_pp_sld_sext_dead_p(D, R2, LtM, NoMvRetP, LvCtx)
                                    end;
                                false -> nil
                            end,
                            Ld1 = case al_truthy(Dem) of
                                true -> al_cons(42, al_cdr(I0));
                                false -> I0
                            end,
                            case (MidL =:= nil orelse MidL =:= []) of
                                true ->
                                    xa_be_x64_pp_sld_rw(
                                        R2,
                                        LtM,
                                        RefM,
                                        NoMvRetP,
                                        LvCtx,
                                        StubOkP,
                                        FnPfx,
                                        Sid,
                                        true,
                                        [Ld1 | [J2 | al_cons(I1_1, Acc)]],
                                        Stubs
                                    );
                                false ->
                                    Fr = xa_be_x64_pp_sld_fresh_lbl(FnPfx, Sid, LtM, RefM),
                                    Pl = al_car(Fr),
                                    Sb = [[0, MidL], I1_1, J2, [7, Pl]],
                                    xa_be_x64_pp_sld_rw(
                                        R2,
                                        LtM,
                                        RefM,
                                        NoMvRetP,
                                        LvCtx,
                                        StubOkP,
                                        FnPfx,
                                        al_cdr(Fr),
                                        true,
                                        [[0, Pl] | [Ld1 | [J2 | al_cons(I1_1, Acc)]]],
                                        xa_rev_prepend(Sb, Stubs)
                                    )
                            end;
                            false -> case ((Op0 =:= 120) andalso
                                (not (D =:= 4)) andalso
                                (not (D =:= 5)) andalso
                                (is_list(R1) andalso R1 =/= []) andalso
                                (al_truthy(xa_be_x64_pp_sld_eq_dead_p(D, R1, LtM, NoMvRetP, LvCtx)) orelse
                                    al_truthy(xa_be_x64_pp_sld_sext_dead_p(D, R1, LtM, NoMvRetP, LvCtx)))) of
                                true -> xa_be_x64_pp_sld_rw(
                                    R1,
                                    LtM,
                                    RefM,
                                    NoMvRetP,
                                    LvCtx,
                                    StubOkP,
                                    FnPfx,
                                    Sid,
                                    true,
                                    al_cons(al_cons(42, al_cdr(I0)), Acc),
                                    Stubs
                                );
                                false -> xa_be_x64_pp_sld_rw(
                                    R1,
                                    LtM,
                                    RefM,
                                    NoMvRetP,
                                    LvCtx,
                                    StubOkP,
                                    FnPfx,
                                    Sid,
                                    Chg,
                                    al_cons(I0, Acc),
                                    Stubs
                                )
                            end
                        end
                    end
                end
            end
    end.

%% True when the last instruction of `xs` cannot fall through into appended cold stubs: `7`/`8`/`21`/`60`,
%% or a strictly 0-arg noreturn runtime trap `(9 tgt)` optionally followed by trailing `(75)` (`pause`).
% local
% -spec xa_be_x64_pp_sld_last_nft_p(any(), boolean()) -> boolean().
xa_be_x64_pp_sld_last_nft_p(Xs, Ok) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Ok;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            Ok1 = case ((Op =:= 7) orelse (Op =:= 8) orelse (Op =:= 21) orelse (Op =:= 60)) of
                true -> true;
                false -> case (Op =:= 9) of
                    true -> xa_be_x64_pp_sld_trap_call_p(al_nth(1, Ins));
                    false -> case (Op =:= 75) of
                        true -> Ok;
                        false -> nil
                    end
                end
            end,
            xa_be_x64_pp_sld_last_nft_p(al_cdr(Xs), Ok1)
    end.

%% Public entry for R25-4: sink pure indexed 32-bit loads past independent branches + exact-CFG `movsxd -> movl` demotion.
xa_be_x64_pp_sink_ld32_cmp_ex(Ir, NoMvRetP, LvCtx) ->
    case ((not al_truthy(xa_be_x64_pp_sld_has_cand_p(Ir))) orelse
        al_truthy(xa_be_x64_pp_local_ctl_p(Ir, nil, nil))) of
        true -> al_cons(Ir, LvCtx);
        false ->
            LtM = xa_be_x64_pp_dm120_lbl_map(Ir, #{}),
            RefM = xa_be_x64_collect_ref_lbls(Ir, #{}),
            Ctx = xa_be_x64_pp_sld_lv_ctx(Ir, NoMvRetP, LvCtx),
            StubOkP = case al_truthy(xa_be_x64_pp_sld_last_nft_p(Ir, nil)) of
                true ->
                    (not al_truthy(xa_be_x64_pp_csf_frame_split_p(al_cdr(Ir), nil)));
                false -> nil
            end,
            FnPfx = (".Lsld_" ++ xa_be_x64_pp_fn_tag(Ir) ++ "_p_"),
            Rw = xa_be_x64_pp_sld_rw(Ir, LtM, RefM, NoMvRetP, Ctx, StubOkP, FnPfx, 0, nil, nil, nil),
            al_cons(case (Rw =:= nil orelse Rw =:= []) of
    true -> Ir;
    false -> Rw
end, Ctx)
    end.

%% Store-free, label-free opcodes permitted in the straight-line loop prefix between `(0 H)` and the forwarded load.
% local
% -spec xa_be_x64_lc_no_store_p(integer()) -> boolean().
xa_be_x64_lc_no_store_p(Op) ->
    case Op of
        AlCase_1 when AlCase_1 =:= 1; AlCase_1 =:= 2; AlCase_1 =:= 4; AlCase_1 =:= 5; AlCase_1 =:= 6; AlCase_1 =:= 10; AlCase_1 =:= 11; AlCase_1 =:= 12; AlCase_1 =:= 13; AlCase_1 =:= 14; AlCase_1 =:= 22; AlCase_1 =:= 23; AlCase_1 =:= 24; AlCase_1 =:= 25; AlCase_1 =:= 26; AlCase_1 =:= 27; AlCase_1 =:= 28; AlCase_1 =:= 31; AlCase_1 =:= 32; AlCase_1 =:= 33; AlCase_1 =:= 34; AlCase_1 =:= 35; AlCase_1 =:= 36; AlCase_1 =:= 37; AlCase_1 =:= 38; AlCase_1 =:= 40; AlCase_1 =:= 42; AlCase_1 =:= 44; AlCase_1 =:= 51; AlCase_1 =:= 56; AlCase_1 =:= 61; AlCase_1 =:= 62; AlCase_1 =:= 76; AlCase_1 =:= 120; AlCase_1 =:= 135; AlCase_1 =:= 140; AlCase_1 =:= 141; AlCase_1 =:= 143; AlCase_1 =:= 145; AlCase_1 =:= 148; AlCase_1 =:= 163; AlCase_1 =:= 187; AlCase_1 =:= 191; AlCase_1 =:= 245; AlCase_1 =:= 246; AlCase_1 =:= 247; AlCase_1 =:= 261; AlCase_1 =:= 263; AlCase_1 =:= 267 -> true;
        _ -> nil
    end.

%% Return `(cons read-write-mask def-mask)` for known x86-64 MIR instruction `ins`, or `nil` on unknown/complex ops.
xa_be_x64_lc_rw_def(Ins) ->
    Op = al_car(Ins),
    case Op of
        AlCase_1 when AlCase_1 =:= 0; AlCase_1 =:= 5; AlCase_1 =:= 6; AlCase_1 =:= 7; AlCase_1 =:= 8; AlCase_1 =:= 51; AlCase_1 =:= 75; AlCase_1 =:= 191; AlCase_1 =:= 267 -> al_cons(0, 0);
        AlCase_2 when AlCase_2 =:= 1; AlCase_2 =:= 2; AlCase_2 =:= 14; AlCase_2 =:= 38; AlCase_2 =:= 56; AlCase_2 =:= 77; AlCase_2 =:= 135; AlCase_2 =:= 143; AlCase_2 =:= 245; AlCase_2 =:= 261 -> D = al_wrap((1 bsl (al_nth(1, Ins) band 63))),
        al_cons((D bor al_wrap((1 bsl (al_nth(2, Ins) band 63)))), D);
        AlCase_3 when AlCase_3 =:= 4; AlCase_3 =:= 15; AlCase_3 =:= 16 -> D_1 = al_wrap((1 bsl (al_nth(1, Ins) band 63))),
        al_cons(D_1, D_1);
        AlCase_4 when AlCase_4 =:= 10; AlCase_4 =:= 13 -> al_cons(al_wrap((1 bsl (al_nth(1, Ins) band 63))), 0);
        AlCase_5 when AlCase_5 =:= 11; AlCase_5 =:= 12; AlCase_5 =:= 31; AlCase_5 =:= 32; AlCase_5 =:= 33; AlCase_5 =:= 34; AlCase_5 =:= 35; AlCase_5 =:= 36; AlCase_5 =:= 61; AlCase_5 =:= 62; AlCase_5 =:= 141; AlCase_5 =:= 266 -> D_2 = al_wrap((1 bsl (al_nth(1, Ins) band 63))),
        al_cons(D_2, D_2);
        AlCase_6 when AlCase_6 =:= 22; AlCase_6 =:= 28; AlCase_6 =:= 263 -> al_cons((al_wrap((1 bsl (al_nth(1, Ins) band 63))) bor al_wrap((1 bsl (al_nth(2, Ins) band 63)))), 0);
        AlCase_7 when AlCase_7 =:= 23; AlCase_7 =:= 24; AlCase_7 =:= 25; AlCase_7 =:= 26; AlCase_7 =:= 27; AlCase_7 =:= 37; AlCase_7 =:= 163 -> D_3 = al_wrap((1 bsl (al_nth(1, Ins) band 63))),
        al_cons((D_3 bor al_wrap((1 bsl (al_nth(2, Ins) band 63)))), D_3);
        AlCase_8 when AlCase_8 =:= 40; AlCase_8 =:= 42; AlCase_8 =:= 44; AlCase_8 =:= 120; AlCase_8 =:= 148; AlCase_8 =:= 187; AlCase_8 =:= 246; AlCase_8 =:= 247 -> D_4 = al_wrap((1 bsl (al_nth(1, Ins) band 63))),
        al_cons((D_4 bor (al_wrap((1 bsl (al_nth(2, Ins) band 63))) bor al_wrap((1 bsl (al_nth(3, Ins) band 63))))), D_4);
        AlCase_9 when AlCase_9 =:= 41; AlCase_9 =:= 43; AlCase_9 =:= 45; AlCase_9 =:= 188; AlCase_9 =:= 248 -> al_cons((al_wrap((1 bsl (al_nth(1, Ins) band 63))) bor (al_wrap((1 bsl (al_nth(2, Ins) band 63))) bor al_wrap((1 bsl (al_nth(3, Ins) band 63))))), 0);
        AlCase_10 when AlCase_10 =:= 3; AlCase_10 =:= 39; AlCase_10 =:= 136; AlCase_10 =:= 144 -> al_cons((al_wrap((1 bsl (al_nth(1, Ins) band 63))) bor al_wrap((1 bsl (al_nth(3, Ins) band 63)))), 0);
        52 -> al_cons(5, 4);
        AlCase_11 when AlCase_11 =:= 63; AlCase_11 =:= 64; AlCase_11 =:= 65; AlCase_11 =:= 66; AlCase_11 =:= 238 -> al_cons((5 bor al_wrap((1 bsl (al_nth(1, Ins) band 63)))), 5);
        19 -> D_5 = al_wrap((1 bsl (al_nth(1, Ins) band 63))),
        al_cons((D_5 bor 16), (D_5 bor 16));
        21 -> al_cons(0, 0);
        AlCase_12 when AlCase_12 =:= 76; AlCase_12 =:= 145 -> D_6 = al_wrap((1 bsl (al_nth(2, Ins) band 63))),
        al_cons((D_6 bor al_wrap((1 bsl (al_nth(3, Ins) band 63)))), D_6);
        140 -> D_7 = al_wrap((1 bsl (al_nth(2, Ins) band 63))),
        al_cons(D_7, D_7);
        _ -> nil
    end.

%% Peel optional single leading local label `(0 L)` from `xs` -> `(cons opt-lbl rest)`.
% local
xa_be_x64_lc_peel_lbl(Xs) ->
    case ((is_list(Xs) andalso Xs =/= []) andalso
        (al_car(al_car(Xs)) =:= 0) andalso
        al_truthy(xa_be_x64_peep_local_lbl_p(al_nth(1, al_car(Xs))))) of
        true -> al_cons(al_nth(1, al_car(Xs)), al_cdr(Xs));
        false -> al_cons(nil, Xs)
    end.

%% Match `(22 ri lim) (5|6 "ae" Lt) [(0 L1)] [(34 ri K)] (42|120 rv A ri [disp])` -> `(list lop rv A ri lim shk disp Lt L1 rest)` or nil.
% local
xa_be_x64_lc_match_ld(Xs) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse al_null(al_cdr(Xs)) orelse al_null(al_cdr(al_cdr(Xs)))) of
        true -> nil;
        false ->
            I0 = al_car(Xs),
            I1 = al_car(al_cdr(Xs)),
            P2 = xa_be_x64_lc_peel_lbl(al_cdr(al_cdr(Xs))),
            L1 = al_car(P2),
            R2 = al_cdr(P2),
            OkC = ((is_list(R2) andalso R2 =/= []) andalso
                (al_car(I0) =:= 22) andalso
                ((al_car(I1) =:= 5) orelse (al_car(I1) =:= 6)) andalso
                (al_nth(1, I1) =:= "ae")),
            case (not al_truthy(OkC)) of
                true -> nil;
                false ->
                    Ri = al_nth(1, I0),
                    Lim = al_nth(2, I0),
                    Lt = al_nth(2, I1),
                    I2 = al_car(R2),
                    HasS = ((al_car(I2) =:= 34) andalso
                        (al_nth(1, I2) =:= Ri) andalso
                        is_number(al_nth(2, I2)) andalso
                        (al_nth(2, I2) >= 1) andalso
                        (al_nth(2, I2) =< 4) andalso
                        al_pairp(al_cdr(R2))),
                    Shk = case al_truthy(HasS) of
                        true -> al_nth(2, I2);
                        false -> 0
                    end,
                    Ld = case al_truthy(HasS) of
                        true -> al_car(al_cdr(R2));
                        false -> I2
                    end,
                    Rest = case al_truthy(HasS) of
                        true -> al_cdr(al_cdr(R2));
                        false -> al_cdr(R2)
                    end,
                    Lop = al_car(Ld),
                    case (((Lop =:= 42) orelse (Lop =:= 120)) andalso
                        (al_nth(3, Ld) =:= Ri) andalso
                        al_truthy(begin
                            Rv = al_nth(1, Ld),
                            A = al_nth(2, Ld),
                            ((not (Rv =:= 4)) andalso
                                (not (Rv =:= 5)) andalso
                                (not (Ri =:= 4)) andalso
                                (not (Ri =:= 5)) andalso
                                (not (A =:= 4)) andalso
                                (not (A =:= 5)) andalso
                                (not (Lim =:= 4)) andalso
                                (not (Lim =:= 5)) andalso
                                (not (Rv =:= Ri)) andalso
                                (not (Rv =:= A)) andalso
                                (not (Rv =:= Lim)) andalso
                                (not (Ri =:= A)) andalso
                                (not (Ri =:= Lim)))
                        end)) of
                        true -> [Lop, al_nth(1, Ld), al_nth(2, Ld), Ri, Lim, Shk, xa_idx_disp(Ld), Lt, L1, Rest];
                        false -> nil
                    end
            end
    end.

%% Match `[(0 Lgot)] (22 rw lim) (5|6 "ae" Lt2) [(0 L2)] [(34 rw K)] (43 A rw rv [disp]) (11 iv 1) (22 iv end) (5|6 cc H)`.
%% When `(0 L2)` is present and referenced in `ref-m`, requires `after-be` to start with a local `(7|8 ex-l)` so the
%% cold `(0 L2)` stub can invalidate `k1`, store `rv` without poisoning the cache, and execute the loop back-edge safely.
% local
% -spec xa_be_x64_lc_match_st(any(), any(), any(), any(), integer(), integer(), any(), any()) -> any().
xa_be_x64_lc_match_st(Xs0, A, Lim, Rv, Shk, Disp, Hdr, RefM) ->
    P0 = xa_be_x64_lc_peel_lbl(Xs0),
    Lgot = al_car(P0),
    Xs = al_cdr(P0),
    case ((Xs =:= nil orelse Xs =:= []) orelse al_null(al_cdr(Xs)) orelse al_null(al_cdr(al_cdr(Xs)))) of
        true -> nil;
        false ->
            I0 = al_car(Xs),
            I1 = al_car(al_cdr(Xs)),
            P2 = xa_be_x64_lc_peel_lbl(al_cdr(al_cdr(Xs))),
            L20 = al_car(P2),
            R2 = al_cdr(P2),
            L2 = case ((not (L20 =:= nil orelse L20 =:= [])) andalso maps:is_key(L20, RefM)) of
                true -> L20;
                false -> nil
            end,
            case (not ((is_list(R2) andalso R2 =/= []) andalso
                (al_car(I0) =:= 22) andalso
                (al_nth(2, I0) =:= Lim) andalso
                ((al_car(I1) =:= 5) orelse (al_car(I1) =:= 6)) andalso
                (al_nth(1, I1) =:= "ae"))) of
                true -> nil;
                false ->
                    Rw = al_nth(1, I0),
                    Lt2 = al_nth(2, I1),
                    HasS = (Shk > 0),
                    ShOk = ((not al_truthy(HasS)) orelse
                        ((is_list(R2) andalso R2 =/= []) andalso
                            al_pairp(al_cdr(R2)) andalso
                            (al_car(R2) =:= [34, Rw, Shk]))),
                    St = case (al_truthy(ShOk) andalso (is_list(R2) andalso R2 =/= [])) of
                        true ->
                            case al_truthy(HasS) of
                                true -> al_car(al_cdr(R2));
                                false -> al_car(R2)
                            end;
                        false -> nil
                    end,
                    R3 = case (al_truthy(ShOk) andalso (is_list(R2) andalso R2 =/= [])) of
                        true ->
                            case al_truthy(HasS) of
                                true -> al_cdr(al_cdr(R2));
                                false -> al_cdr(R2)
                            end;
                        false -> nil
                    end,
                    case (not (al_truthy(ShOk) andalso
                        (is_list(St) andalso St =/= []) andalso
                        (al_car(St) =:= 43) andalso
                        (al_nth(1, St) =:= A) andalso
                        (al_nth(2, St) =:= Rw) andalso
                        (al_nth(3, St) =:= Rv) andalso
                        (xa_idx_disp(St) =:= Disp) andalso
                        (not (Rw =:= 4)) andalso
                        (not (Rw =:= 5)) andalso
                        (not (Rw =:= A)) andalso
                        (not (Rw =:= Lim)) andalso
                        (not (Rw =:= Rv)) andalso
                        (is_list(R3) andalso R3 =/= []) andalso
                        al_pairp(al_cdr(R3)) andalso
                        al_pairp(al_cdr(al_cdr(R3))))) of
                        true -> nil;
                        false ->
                            B0 = al_car(R3),
                            B1 = al_car(al_cdr(R3)),
                            B2 = al_nth(2, R3),
                            R4 = al_cdr(al_cdr(al_cdr(R3))),
                            ExOk = case (L2 =:= nil orelse L2 =:= []) of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    case (is_list(R4) andalso R4 =/= []) of
                                        true ->
                                            case ((al_car(al_car(R4)) =:= 7) orelse (al_car(al_car(R4)) =:= 8)) of
                                                true ->
                                                    xa_be_x64_peep_local_lbl_p(al_nth(1, al_car(R4)));
                                                false -> nil
                                            end;
                                        false -> nil
                                    end
                            end,
                            case (al_truthy(ExOk) andalso
                                (al_car(B0) =:= 11) andalso
                                (al_car(B1) =:= 22) andalso
                                ((al_car(B2) =:= 5) orelse (al_car(B2) =:= 6)) andalso
                                (al_nth(2, B2) =:= Hdr) andalso
                                (not (al_nth(1, B0) =:= A)) andalso
                                (not (al_nth(1, B0) =:= Lim))) of
                                true -> [Rw, Lt2, [B0, B1, B2], R4, Lgot, L2];
                                false -> nil
                            end
                    end
            end
    end.

%% Walk straight-line store-free prefix from `(0 hdr)` looking for `match-ld` + `match-st`.
%% Interior labels `(0 L)` are admitted strictly when `L` is local and unreferenced in `ref-m` (fallthrough-only).
% local
% -spec xa_be_x64_lc_scan_path(any(), any(), integer(), any(), any(), integer(), any()) -> any().
xa_be_x64_lc_scan_path(Xs, Hdr, Fuel, RefM, RevPfx, Prw, PfxExits) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (Fuel =< 0)) of
        true -> nil;
        false ->
            Lm = xa_be_x64_lc_match_ld(Xs),
            Sm = case (Lm =:= nil orelse Lm =:= []) of
                true -> nil;
                false ->
                    xa_be_x64_lc_match_st(
                        al_nth(9, Lm),
                        al_nth(2, Lm),
                        al_nth(4, Lm),
                        al_nth(1, Lm),
                        al_nth(5, Lm),
                        al_nth(6, Lm),
                        Hdr,
                        RefM
                    )
            end,
            case (not (Sm =:= nil orelse Sm =:= [])) of
                true ->
                    Rw1 = (Prw bor (al_wrap((1 bsl (al_nth(1, Lm) band 63))) bor (al_wrap((1 bsl (al_nth(2, Lm) band 63))) bor (al_wrap((1 bsl (al_nth(3, Lm) band 63))) bor (al_wrap((1 bsl (al_nth(4, Lm) band 63))) bor al_wrap((1 bsl (al_nth(0, Sm) band 63)))))))),
                    B0 = al_nth(0, al_nth(2, Sm)),
                    B1 = al_nth(1, al_nth(2, Sm)),
                    Rw2 = (Rw1 bor (al_wrap((1 bsl (al_nth(1, B0) band 63))) bor (al_wrap((1 bsl (al_nth(1, B1) band 63))) bor al_wrap((1 bsl (al_nth(2, B1) band 63)))))),
                    [RevPfx, Lm, Sm, Rw2, [al_nth(7, Lm) | al_cons(al_nth(1, Sm), PfxExits)], PfxExits];
                false ->
                    Ins = al_car(Xs),
                    Op = al_car(Ins),
                    Rwd = xa_be_x64_lc_rw_def(Ins),
                    case (Op =:= 0) of
                        true -> case (al_truthy(xa_be_x64_peep_local_lbl_p(al_nth(1, Ins))) andalso
                            (not maps:is_key(al_nth(1, Ins), RefM))) of
                            true ->
                                xa_be_x64_lc_scan_path(
                                    al_cdr(Xs),
                                    Hdr,
                                    al_wrap((Fuel - 1)),
                                    RefM,
                                    al_cons(Ins, RevPfx),
                                    Prw,
                                    PfxExits
                                );
                            false -> nil
                        end;
                        false -> case ((not al_truthy(xa_be_x64_lc_no_store_p(Op))) orelse (Rwd =:= nil orelse Rwd =:= [])) of
                            true -> nil;
                            false -> Ex1 = case ((Op =:= 5) orelse (Op =:= 6)) of
                                true -> al_cons(al_nth(2, Ins), PfxExits);
                                false -> PfxExits
                            end,
                            xa_be_x64_lc_scan_path(
                                al_cdr(Xs),
                                Hdr,
                                al_wrap((Fuel - 1)),
                                RefM,
                                al_cons(Ins, RevPfx),
                                (Prw bor al_car(Rwd)),
                                Ex1
                            )
                        end
                    end
            end
    end.

%% True when straight-line block starting at `xs` ends in `(21)` (`ret`) with no branches/calls (an exit epilogue).
% local
% -spec xa_be_x64_lc_epilogue_p(any(), integer()) -> boolean().
xa_be_x64_lc_epilogue_p(Xs, K) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (K =< 0)) of
        true -> nil;
        false ->
            Op = al_car(al_car(Xs)),
            case (Op =:= 21) of
                true -> true;
                false -> case ((Op =:= 5) orelse
                    (Op =:= 6) orelse
                    (Op =:= 7) orelse
                    (Op =:= 8) orelse
                    (Op =:= 9) orelse
                    (Op =:= 59) orelse
                    (Op =:= 60)) of
                    true -> nil;
                    false -> xa_be_x64_lc_epilogue_p(al_cdr(Xs), al_wrap((K - 1)))
                end
            end
    end.

%% True when `xs` starts with a strictly 0-arg noreturn runtime trap call, which can never reach `hdr`.
% local
% -spec xa_be_x64_lc_trap_blk_p(any()) -> boolean().
xa_be_x64_lc_trap_blk_p(Xs) ->
    case (is_list(Xs) andalso Xs =/= []) of
        true ->
            case (al_car(al_car(Xs)) =:= 9) of
                true ->
                    xa_be_x64_pp_sld_trap_call_p(al_nth(1, al_car(Xs)));
                false -> nil
            end;
        false -> nil
    end.

%% Scan one straight-line block starting at `xs` until terminator (`7`/`8`/`21`/fallthrough `(0 L)`), pushing every
%% reachable local target (including fallthrough `(0 L)`) onto `wl`. Returns `'bad` on any call/indirect-jmp or write to `a`/`lim`.
% local
% -spec xa_be_x64_lc_scan_blk(any(), integer(), integer(), any()) -> any().
xa_be_x64_lc_scan_blk(Xs, A, Lim, Wl) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Wl;
        false -> case al_truthy(xa_be_x64_lc_trap_blk_p(Xs)) of
            true -> Wl;
            false -> case al_truthy(xa_be_x64_lc_epilogue_p(Xs, 24)) of
                true -> Wl;
                false -> Ins = al_car(Xs),
                Op = al_car(Ins),
                Rwd = xa_be_x64_lc_rw_def(Ins),
                case (Op =:= 0) of
                    true -> case al_truthy(xa_be_x64_peep_local_lbl_p(al_nth(1, Ins))) of
                        true -> al_cons(al_nth(1, Ins), Wl);
                        false -> bad
                    end;
                    false -> case ((Op =:= 9) orelse
                        (Op =:= 59) orelse
                        (Op =:= 60) orelse
                        (Op =:= 15) orelse
                        (Op =:= 16) orelse
                        (Op =:= 17) orelse
                        (Op =:= 47) orelse
                        (Op =:= 180) orelse
                        (Rwd =:= nil orelse Rwd =:= [])) of
                        true -> bad;
                        false -> case (not ((al_cdr(Rwd) band (al_wrap((1 bsl (A band 63))) bor al_wrap((1 bsl (Lim band 63))))) =:= 0)) of
                            true -> bad;
                            false -> case ((Op =:= 7) orelse (Op =:= 8)) of
                                true -> case al_truthy(xa_be_x64_peep_local_lbl_p(al_nth(1, Ins))) of
                                    true -> al_cons(al_nth(1, Ins), Wl);
                                    false -> bad
                                end;
                                false -> case ((Op =:= 5) orelse (Op =:= 6)) of
                                    true -> case al_truthy(xa_be_x64_peep_local_lbl_p(al_nth(2, Ins))) of
                                        true -> xa_be_x64_lc_scan_blk(al_cdr(Xs), A, Lim, al_cons(al_nth(2, Ins), Wl));
                                        false -> bad
                                    end;
                                    false -> xa_be_x64_lc_scan_blk(al_cdr(Xs), A, Lim, Wl)
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% BFS over all blocks reachable from `hdr` (excluding `ret` epilogues and 0-arg noreturn traps):
%% verifies zero calls/indirect jumps and neither `a` nor `lim` is ever written on any path reachable from `hdr`.
% local
% -spec xa_be_x64_lc_reach_ok_p(any(), any(), integer(), integer(), any(), integer()) -> boolean().
xa_be_x64_lc_reach_ok_p(Wl, Seen, A, Lim, LtM, Fuel) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> true;
        false -> case (Fuel =< 0) of
            true -> nil;
            false -> case maps:is_key(al_car(Wl), Seen) of
                true -> xa_be_x64_lc_reach_ok_p(al_cdr(Wl), Seen, A, Lim, LtM, Fuel);
                false -> Lbl = al_car(Wl),
                Tl = maps:get(Lbl, LtM, nil),
                case (Tl =:= nil orelse Tl =:= []) of
                    true -> nil;
                    false ->
                        Wl1 = xa_be_x64_lc_scan_blk(Tl, A, Lim, al_cdr(Wl)),
                        case (Wl1 =:= bad) of
                            true -> nil;
                            false -> xa_be_x64_lc_reach_ok_p(Wl1, al_put(Seen, Lbl, true), A, Lim, LtM, al_wrap((Fuel - 1)))
                        end
                end
            end
        end
    end.

%% True when register `r` is dead at every exit label in `exits`.
% local
% -spec xa_be_x64_lc_dead_exits_p(integer(), any(), any(), any(), any()) -> boolean().
xa_be_x64_lc_dead_exits_p(R, Exits, LtM, NoMvRetP, LvCtx) ->
    case (Exits =:= nil orelse Exits =:= []) of
        true -> true;
        false ->
            Tl = maps:get(al_car(Exits), LtM, nil),
            case (not (Tl =:= nil orelse Tl =:= [])) of
                true ->
                    case al_truthy(xa_be_x64_pp_sld_dead_p(R, Tl, LtM, NoMvRetP, LvCtx)) of
                        true ->
                            xa_be_x64_lc_dead_exits_p(R, al_cdr(Exits), LtM, NoMvRetP, LvCtx);
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Pick the first register in `cands` not in `forb`, dead at `hdr-tail`, `after-be`, and every exit in `exits`.
% local
% -spec xa_be_x64_lc_pick_reg(any(), integer(), any(), any(), any(), any(), any(), any()) -> integer().
xa_be_x64_lc_pick_reg(Cands, Forb, HdrTail, AfterBe, Exits, LtM, NoMvRetP, LvCtx) ->
    case (Cands =:= nil orelse Cands =:= []) of
        true -> -1;
        false ->
            R = al_car(Cands),
            case (((Forb band al_wrap((1 bsl (R band 63)))) =:= 0) andalso
                (not (R =:= al_nth(3, LvCtx))) andalso
                al_truthy(xa_be_x64_pp_sld_dead_p(R, HdrTail, LtM, NoMvRetP, LvCtx)) andalso
                al_truthy(xa_be_x64_pp_sld_dead_p(R, AfterBe, LtM, NoMvRetP, LvCtx)) andalso
                al_truthy(xa_be_x64_lc_dead_exits_p(R, Exits, LtM, NoMvRetP, LvCtx))) of
                true -> R;
                false -> xa_be_x64_lc_pick_reg(al_cdr(Cands), Forb, HdrTail, AfterBe, Exits, LtM, NoMvRetP, LvCtx)
            end
    end.

%% Collect callee-saved GPRs (`rbx`, `r12..r15`) saved in the function prologue before the first branch/call.
% local
% -spec xa_be_x64_lc_pro_saved(any(), integer(), any()) -> any().
xa_be_x64_lc_pro_saved(Xs, K, Acc) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (K =< 0)) of
        true -> Acc;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case ((Op =:= 3) andalso
                (al_nth(1, Ins) =:= 5) andalso
                al_truthy(begin
                    R = al_nth(3, Ins),
                    ((R =:= 3) orelse ((R >= 12) andalso (R =< 15)))
                end)) of
                true -> xa_be_x64_lc_pro_saved(al_cdr(Xs), al_wrap((K - 1)), al_cons(al_nth(3, Ins), Acc));
                false -> case ((Op =:= 5) andalso (al_nth(2, Ins) =:= "rt_sb_stack_err")) of
                    true -> xa_be_x64_lc_pro_saved(al_cdr(Xs), al_wrap((K - 1)), Acc);
                    false -> case ((Op =:= 5) orelse
                        (Op =:= 6) orelse
                        (Op =:= 7) orelse
                        (Op =:= 8) orelse
                        (Op =:= 9) orelse
                        (Op =:= 21)) of
                        true -> Acc;
                        false -> xa_be_x64_lc_pro_saved(al_cdr(Xs), al_wrap((K - 1)), Acc)
                    end
                end
            end
    end.

%% True when `ri` is provably a 32-bit sign/zero-extended value (`op 42`/`120`/`135`/`261`/`145 32`) in `rev-pfx`,
%% guaranteeing `ri` can never equal the 64-bit sentinel `2^62 = 4611686018427387904`.
% local
% -spec xa_be_x64_lc_ri32_p(integer(), any()) -> boolean().
xa_be_x64_lc_ri32_p(Ri, RevPfx) ->
    case (RevPfx =:= nil orelse RevPfx =:= []) of
        true -> nil;
        false ->
            Ins = al_car(RevPfx),
            Op = al_car(Ins),
            Rwd = xa_be_x64_lc_rw_def(Ins),
            case (Rwd =:= nil orelse Rwd =:= []) of
                true -> nil;
                false -> case ((al_cdr(Rwd) band al_wrap((1 bsl (Ri band 63)))) =:= 0) of
                    true -> xa_be_x64_lc_ri32_p(Ri, al_cdr(RevPfx));
                    false -> case ((Op =:= 42) orelse (Op =:= 120) orelse (Op =:= 135) orelse (Op =:= 261)) of
                        true -> true;
                        false -> case ((Op =:= 145) andalso (al_nth(1, Ins) =:= 32)) of
                            true -> true;
                            false -> nil
                        end
                    end
                end
            end
    end.

%% Find the first back-edge loop header matching `lc-scan-path` with loop-invariant `a`/`lim`, proven 32-bit `ri`,
%% and two dead cache registers `(k1, k2)`.
% local
xa_be_x64_lc_find(Xs, Bm, Cands, LtM, RefM, NoMvRetP, LvCtx) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false ->
            Ins = al_car(Xs),
            R1 = al_cdr(Xs),
            case (not ((al_car(Ins) =:= 0) andalso maps:is_key(al_nth(1, Ins), Bm))) of
                true -> xa_be_x64_lc_find(R1, Bm, Cands, LtM, RefM, NoMvRetP, LvCtx);
                false ->
                    Hdr = al_nth(1, Ins),
                    Hit = xa_be_x64_lc_scan_path(R1, Hdr, 24, RefM, nil, 0, nil),
                    case (Hit =:= nil orelse Hit =:= []) of
                        true -> xa_be_x64_lc_find(R1, Bm, Cands, LtM, RefM, NoMvRetP, LvCtx);
                        false ->
                            RevPfx = al_nth(0, Hit),
                            Lm = al_nth(1, Hit),
                            Sm = al_nth(2, Hit),
                            Rwm = al_nth(3, Hit),
                            Exits = al_nth(4, Hit),
                            PfxExits = al_nth(5, Hit),
                            A = al_nth(2, Lm),
                            Ri = al_nth(3, Lm),
                            Lim = al_nth(4, Lm),
                            AfterLd = al_nth(9, Lm),
                            AfterBe = al_nth(3, Sm),
                            OkRi = case al_truthy(xa_be_x64_lc_ri32_p(Ri, RevPfx)) of
                                true ->
                                    xa_be_x64_pp_sld_dead_p(Ri, AfterLd, LtM, NoMvRetP, LvCtx);
                                false -> nil
                            end,
                            OkInv = case al_truthy(OkRi) of
                                true ->
                                    xa_be_x64_lc_reach_ok_p([Hdr], #{}, A, Lim, LtM, 512);
                                false -> nil
                            end,
                            K1 = case al_truthy(OkInv) of
                                true -> xa_be_x64_lc_pick_reg(Cands, Rwm, R1, AfterBe, Exits, LtM, NoMvRetP, LvCtx);
                                false -> -1
                            end,
                            K2 = case (K1 >= 0) of
                                true ->
                                    xa_be_x64_lc_pick_reg(
                                        Cands,
                                        (Rwm bor al_wrap((1 bsl (K1 band 63)))),
                                        R1,
                                        AfterBe,
                                        Exits,
                                        LtM,
                                        NoMvRetP,
                                        LvCtx
                                    );
                                false -> -1
                            end,
                            case (K2 >= 0) of
                                true -> [Hdr, K1, K2, Lm, Sm, lists:reverse(RevPfx), R1, PfxExits];
                                false -> xa_be_x64_lc_find(R1, Bm, Cands, LtM, RefM, NoMvRetP, LvCtx)
                            end
                    end
            end
    end.

%% True when `pfx` tail neither reads nor writes any register in `mask` (`iv`/`lim2`), and every branch target has dead RFLAGS.
% local
% -spec xa_be_x64_lc_u2_pfx_ok_p(any(), integer(), any()) -> boolean().
xa_be_x64_lc_u2_pfx_ok_p(Xs, Mask, LtM) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            Rwd = xa_be_x64_lc_rw_def(Ins),
            case (not (Rwd =:= nil orelse Rwd =:= [])) of
                true ->
                    case ((al_car(Rwd) band Mask) =:= 0) of
                        true ->
                            case ((not ((Op =:= 5) orelse (Op =:= 6))) orelse
                                al_truthy(begin
                                    Tl = maps:get(al_nth(2, Ins), LtM, nil),
                                    case (not (Tl =:= nil orelse Tl =:= [])) of
                                        true ->
                                            xa_be_x64_pp_r2_flags_dead_lt_p(Tl, LtM, 16);
                                        false -> nil
                                    end
                                end)) of
                                true ->
                                    xa_be_x64_lc_u2_pfx_ok_p(al_cdr(Xs), Mask, LtM);
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Rewrite `pfx` for unrolled lane `step` (`0..k-1`): strip unreferenced fallthrough labels `(0 L)` so zero duplicate
%% labels are emitted across lanes, bump first load's disp by `4 * step`, and redirect every `(5|6 cc L)` to a cold bridge.
% local
% -spec xa_be_x64_lc_u2_rw_pfx(any(), boolean(), integer(), integer(), integer(), integer(), any(), integer(), any(), any()) -> any().
xa_be_x64_lc_u2_rw_pfx(Xs, First, Iv, Lim2, Step, RAdj, Tag, Bi, Acc, Stubs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> [lists:reverse(Acc), Stubs];
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case (Op =:= 0) of
                true -> xa_be_x64_lc_u2_rw_pfx(al_cdr(Xs), First, Iv, Lim2, Step, RAdj, Tag, Bi, Acc, Stubs);
                false -> case (al_truthy(First) andalso (Step > 0)) of
                    true -> D1 = al_wrap((xa_idx_disp(Ins) + al_wrap((4 * Step)))),
                    I1 = [Op, al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), D1],
                    xa_be_x64_lc_u2_rw_pfx(al_cdr(Xs), nil, Iv, Lim2, Step, RAdj, Tag, Bi, al_cons(I1, Acc), Stubs);
                    false -> case ((Op =:= 5) orelse (Op =:= 6)) of
                        true -> Bl = (Tag ++ al_str(Bi)),
                        Br = case (Step > 0) of
                            true -> [[0, Bl], [11, Lim2, RAdj], [11, Iv, Step], [7, al_nth(2, Ins)]];
                            false -> [[0, Bl], [11, Lim2, RAdj], [7, al_nth(2, Ins)]]
                        end,
                        xa_be_x64_lc_u2_rw_pfx(
                            al_cdr(Xs),
                            nil,
                            Iv,
                            Lim2,
                            Step,
                            RAdj,
                            Tag,
                            al_wrap((Bi + 1)),
                            al_cons([5, al_nth(1, Ins), Bl], Acc),
                            xa_rev_prepend(Br, Stubs)
                        );
                        false -> xa_be_x64_lc_u2_rw_pfx(al_cdr(Xs), nil, Iv, Lim2, Step, RAdj, Tag, Bi, al_cons(Ins, Acc), Stubs)
                    end
                end
            end
    end.

%% Build lanes `step .. n-1` of the `n`-way unrolled zero-copy fast loop using module-unique prefix `lp`.
% local
% -spec xa_be_x64_lc_u4_lanes(integer(), integer(), any(), integer(), integer(), integer(), integer(), any(), any(), any(), any(), any(), any(), string(), any(), any()) -> any().
xa_be_x64_lc_u4_lanes(Step, N, Pfx, Iv, Lim2, K1, K2, Lm, Sm, LdIns, StIns, ShRi, ShRw, Lp, Bacc, Stubs) ->
    case (Step >= N) of
        true -> [Bacc, Stubs];
        false ->
            RAdj = al_wrap((N - 1)),
            Ss = al_str(Step),
            Rv = al_nth(1, Lm),
            Ri = al_nth(3, Lm),
            Lim = al_nth(4, Lm),
            Lt1 = al_nth(7, Lm),
            Rw = al_nth(0, Sm),
            Lt2 = al_nth(1, Sm),
            Ml = (Lp ++ "um" ++ Ss),
            Gl = (Lp ++ "ug" ++ Ss),
            Mtl = (Lp ++ "umt" ++ Ss),
            Tl = (Lp ++ "ut" ++ Ss),
            Rp = xa_be_x64_lc_u2_rw_pfx(Pfx, true, Iv, Lim2, Step, RAdj, (Lp ++ "ub" ++ Ss ++ "_"), 0, nil, Stubs),
            RIv = case (Step > 0) of
                true -> [[11, Iv, Step]];
                false -> nil
            end,
            Ms = xa_append_fast(
                [[0, Ml], [22, Ri, Lim], [5, "ae", Mtl]],
                xa_append_fast(
                    ShRi,
                    xa_append_fast(
                        [LdIns, [7, Gl], [0, Mtl], [11, Lim2, RAdj]],
                        xa_append_fast(
                            RIv,
                            xa_append_fast([[7, Lt1], [0, Tl], [56, Rv, K2], [11, Lim2, RAdj]], xa_append_fast(RIv, [[7, Lt2]]))
                        )
                    )
                )
            ),
            Bdy = xa_append_fast(
                al_nth(0, Rp),
                xa_append_fast(
                    [[22, Ri, K1], [5, "ne", Ml], [0, Gl], [22, Rw, Lim], [5, "ae", Tl], [1, K1, Rw]],
                    xa_append_fast(ShRw, [StIns])
                )
            ),
            xa_be_x64_lc_u4_lanes(
                al_wrap((Step + 1)),
                N,
                Pfx,
                Iv,
                Lim2,
                K1,
                K2,
                Lm,
                Sm,
                LdIns,
                StIns,
                ShRi,
                ShRw,
                Lp,
                xa_rev_prepend(Bdy, Bacc),
                xa_rev_prepend(Ms, al_nth(1, Rp))
            )
    end.

%% Build 4x unrolled zero-copy fast loop `<lp>u2` (entered from scalar `hot-seq` after `(11 iv 1) (22 iv lim2) (5 "l" <lp>u2_ent)`
%% so `k1`/`k2` are already warm; checks `(11 lim2 -3) (5 "o" <lp>u2_fin)` for zero signed underflow on all 2^64 `lim2`).
% local
% -spec xa_be_x64_lc_u2_build(any(), any(), integer(), integer(), any(), any(), string(), any(), any(), any(), any()) -> any().
xa_be_x64_lc_u2_build(Pfx, Hdr, K1, K2, Lm, Sm, Lp, LtM, NoMvRetP, LvCtx, Stubs) ->
    Lop = al_nth(0, Lm),
    Rv = al_nth(1, Lm),
    A = al_nth(2, Lm),
    Ri = al_nth(3, Lm),
    Lim = al_nth(4, Lm),
    Shk = al_nth(5, Lm),
    Disp = al_nth(6, Lm),
    Lt1 = al_nth(7, Lm),
    Rw = al_nth(0, Sm),
    Lt2 = al_nth(1, Sm),
    Bt0 = al_nth(2, Sm),
    AfterBe = al_nth(3, Sm),
    Lgot0 = al_nth(4, Sm),
    B0 = al_nth(0, Bt0),
    B1 = al_nth(1, Bt0),
    B2 = al_nth(2, Bt0),
    Iv = al_nth(1, B0),
    Lim2 = al_nth(2, B1),
    ExL = case ((is_list(AfterBe) andalso AfterBe =/= []) andalso
        ((al_car(al_car(AfterBe)) =:= 7) orelse (al_car(al_car(AfterBe)) =:= 8))) of
        true -> al_nth(1, al_car(AfterBe));
        false -> nil
    end,
    P0 = case (is_list(Pfx) andalso Pfx =/= []) of
        true -> al_car(Pfx);
        false -> nil
    end,
    P0Op = case (P0 =:= nil orelse P0 =:= []) of
        true -> -1;
        false -> al_car(P0)
    end,
    P0D = case ((P0Op =:= 42) orelse (P0Op =:= 120)) of
        true -> xa_idx_disp(P0);
        false -> 2147483647
    end,
    Forb = (al_wrap((1 bsl (A band 63))) bor (al_wrap((1 bsl (Lim band 63))) bor (al_wrap((1 bsl (Ri band 63))) bor (al_wrap((1 bsl (Rw band 63))) bor (al_wrap((1 bsl (Rv band 63))) bor (al_wrap((1 bsl (K1 band 63))) bor al_wrap((1 bsl (K2 band 63))))))))),
    MIl = (al_wrap((1 bsl (Iv band 63))) bor al_wrap((1 bsl (Lim2 band 63)))),
    case (not ((Lop =:= 42) andalso
        (Lgot0 =:= nil orelse Lgot0 =:= []) andalso
        (not (ExL =:= nil orelse ExL =:= [])) andalso
        al_truthy(xa_be_x64_peep_local_lbl_p(ExL)) andalso
        (al_nth(2, B0) =:= 1) andalso
        (al_nth(1, B1) =:= Iv) andalso
        (not (Iv =:= Lim2)) andalso
        (al_nth(1, B2) =:= "l") andalso
        (not (Iv =:= 4)) andalso
        (not (Iv =:= 5)) andalso
        (not (Lim2 =:= 4)) andalso
        (not (Lim2 =:= 5)) andalso
        ((Forb band MIl) =:= 0) andalso
        al_truthy(xa_be_x64_pp_sld_dead_p(Rv, AfterBe, LtM, NoMvRetP, LvCtx)) andalso
        ((P0Op =:= 42) orelse (P0Op =:= 120)) andalso
        (al_nth(3, P0) =:= Iv) andalso
        (not (al_nth(1, P0) =:= Iv)) andalso
        (not (al_nth(2, P0) =:= Iv)) andalso
        (not (al_nth(1, P0) =:= Lim2)) andalso
        (not (al_nth(2, P0) =:= Lim2)) andalso
        is_number(P0D) andalso
        (P0D =< 2147483635) andalso
        al_truthy(xa_be_x64_lc_u2_pfx_ok_p(al_cdr(Pfx), MIl, LtM)) andalso
        al_truthy(xa_be_x64_pp_r2_flags_dead_lt_p(maps:get(Lt1, LtM, nil), LtM, 16)) andalso
        al_truthy(xa_be_x64_pp_r2_flags_dead_lt_p(maps:get(Lt2, LtM, nil), LtM, 16)))) of
        true -> nil;
        false ->
            LdIns = case (Disp =:= 0) of
                true -> [42, K2, A, Ri];
                false -> [42, K2, A, Ri, Disp]
            end,
            StIns = case (Disp =:= 0) of
                true -> [43, A, Rw, K2];
                false -> [43, A, Rw, K2, Disp]
            end,
            ShRi = case (Shk > 0) of
                true -> [[34, Ri, Shk]];
                false -> nil
            end,
            ShRw = case (Shk > 0) of
                true -> [[34, Rw, Shk]];
                false -> nil
            end,
            U2Ent = (Lp ++ "u2_ent"),
            U2Lbl = (Lp ++ "u2"),
            U2Fin = (Lp ++ "u2_fin"),
            Ls = xa_be_x64_lc_u4_lanes(0, 4, Pfx, Iv, Lim2, K1, K2, Lm, Sm, LdIns, StIns, ShRi, ShRw, Lp, nil, Stubs),
            Pre = [[0, U2Ent], [11, Lim2, -3], [5, "o", U2Fin], [22, Iv, Lim2], [5, "ge", U2Fin], [267], [0, U2Lbl]],
            Post = [
                [11, Iv, 4],
                [22, Iv, Lim2],
                [5, "l", U2Lbl],
                [0, U2Fin],
                [11, Lim2, 3],
                [22, Iv, Lim2],
                [5, "ge", ExL],
                [7, Hdr]
            ],
            Seq = xa_append_fast(Pre, xa_append_fast(lists:reverse(al_nth(0, Ls)), Post)),
            xa_rev_prepend(Seq, al_nth(1, Ls))
    end.

%% Collect `pfx` side-exit targets occurring BEFORE `pfx` unconditionally writes `rv` (any exit after `pfx`
%% overwrites `rv` observes `pfx`'s fresh value, never the previous iteration's loaded `A[ri]`).
% local
% -spec xa_be_x64_lc_zc_pfx_exits(any(), integer(), any()) -> any().
xa_be_x64_lc_zc_pfx_exits(Xs, Rv, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            Rwd = xa_be_x64_lc_rw_def(Ins),
            case ((Op =:= 5) orelse (Op =:= 6)) of
                true -> xa_be_x64_lc_zc_pfx_exits(al_cdr(Xs), Rv, al_cons(al_nth(2, Ins), Acc));
                false -> case ((not (Rwd =:= nil orelse Rwd =:= [])) andalso
                    (not ((al_cdr(Rwd) band al_wrap((1 bsl (Rv band 63)))) =:= 0))) of
                    true -> Acc;
                    false -> xa_be_x64_lc_zc_pfx_exits(al_cdr(Xs), Rv, Acc)
                end
            end
    end.

%% True when zero-copy `k2` mode is sound: `rv` is dead at `hdr-tail`, `after-be`, `lt1`, and every `pfx` side-exit
%% reached before `pfx` overwrites `rv`, and `rv` is neither the loop counter `iv` nor the loop bound `lim2`.
% local
% -spec xa_be_x64_lc_zc_ok_p(integer(), any(), any(), any(), any(), any(), any(), any(), any()) -> boolean().
xa_be_x64_lc_zc_ok_p(Rv, Pfx, HdrTail, AfterBe, Lt1, Bt0, LtM, NoMvRetP, LvCtx) ->
    B0 = al_nth(0, Bt0),
    B1 = al_nth(1, Bt0),
    Ex = al_cons(Lt1, xa_be_x64_lc_zc_pfx_exits(Pfx, Rv, nil)),
    case (not (Rv =:= al_nth(1, B0))) of
        true ->
            case (not (Rv =:= al_nth(1, B1))) of
                true ->
                    case (not (Rv =:= al_nth(2, B1))) of
                        true ->
                            case al_truthy(xa_be_x64_pp_sld_dead_p(Rv, HdrTail, LtM, NoMvRetP, LvCtx)) of
                                true ->
                                    case al_truthy(xa_be_x64_pp_sld_dead_p(Rv, AfterBe, LtM, NoMvRetP, LvCtx)) of
                                        true ->
                                            xa_be_x64_lc_dead_exits_p(Rv, Ex, LtM, NoMvRetP, LvCtx);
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

%% Emit rewritten scalar forwarding body (and optional 4x unrolled fast loop) for `xa-be-x64-pp-lc-stlf`.
%% Any referenced `(0 L2)` is routed to a cold stub that resets `k1 = sentinel` and stores `rv` directly (never poisoning `k1`/`k2`).
% local
% -spec xa_be_x64_lc_rw_body(any(), any(), integer(), integer(), any(), any(), any(), any(), any(), string(), any(), any(), any(), any(), any(), any(), any(), any(), any()) -> any().
xa_be_x64_lc_rw_body(Xs, Hdr, K1, K2, Lm, Sm, Pfx, HdrTail, PfxExits, Lp, MissL, GotL, StL, T2L, LtM, NoMvRetP, LvCtx, Acc, Stubs) ->
    Lop = al_nth(0, Lm),
    Rv = al_nth(1, Lm),
    A = al_nth(2, Lm),
    Ri = al_nth(3, Lm),
    Lim = al_nth(4, Lm),
    Shk = al_nth(5, Lm),
    Disp = al_nth(6, Lm),
    Lt1 = al_nth(7, Lm),
    L1 = al_nth(8, Lm),
    Rw = al_nth(0, Sm),
    Lt2 = al_nth(1, Sm),
    Bt0 = al_nth(2, Sm),
    AfterBe = al_nth(3, Sm),
    Lgot0 = al_nth(4, Sm),
    L2 = al_nth(5, Sm),
    Gl = case (Lgot0 =:= nil orelse Lgot0 =:= []) of
        true -> GotL;
        false -> Lgot0
    end,
    B20 = al_nth(2, Bt0),
    ZcP = case (Lop =:= 42) of
        true ->
            case (Lgot0 =:= nil orelse Lgot0 =:= []) of
                true ->
                    xa_be_x64_lc_zc_ok_p(Rv, Pfx, HdrTail, AfterBe, Lt1, Bt0, LtM, NoMvRetP, LvCtx);
                false -> nil
            end;
        false -> nil
    end,
    U2St = case al_truthy(ZcP) of
        true -> xa_be_x64_lc_u2_build(Pfx, Hdr, K1, K2, Lm, Sm, Lp, LtM, NoMvRetP, LvCtx, Stubs);
        false -> nil
    end,
    BeTgt = case (U2St =:= nil orelse U2St =:= []) of
        true -> al_nth(2, B20);
        false -> (Lp ++ "u2_ent")
    end,
    Bt = [al_nth(0, Bt0), al_nth(1, Bt0), [5, al_nth(1, B20), BeTgt]],
    LdDst = case al_truthy(ZcP) of
        true -> K2;
        false -> Rv
    end,
    StSrc = case al_truthy(ZcP) of
        true -> K2;
        false -> Rv
    end,
    LdIns = case (Disp =:= 0) of
        true -> [Lop, LdDst, A, Ri];
        false -> [Lop, LdDst, A, Ri, Disp]
    end,
    StIns = case (Disp =:= 0) of
        true -> [43, A, Rw, StSrc];
        false -> [43, A, Rw, StSrc, Disp]
    end,
    StRv = case (Disp =:= 0) of
        true -> [43, A, Rw, Rv];
        false -> [43, A, Rw, Rv, Disp]
    end,
    HitMv = case (Lop =:= 42) of
        true -> [56, Rv, K2];
        false -> [145, 32, Rv, K2]
    end,
    MissBlk = xa_append_fast(
        [[0, MissL], [22, Ri, Lim], [5, "ae", Lt1]],
        xa_append_fast(
            case (L1 =:= nil orelse L1 =:= []) of
                true -> nil;
                false -> [[0, L1]]
            end,
            xa_append_fast(
                case (Shk > 0) of
                    true -> [[34, Ri, Shk]];
                    false -> nil
                end,
                [LdIns, [7, Gl]]
            )
        )
    ),
    L2Stub = case (L2 =:= nil orelse L2 =:= []) of
        true -> nil;
        false ->
            ExL = al_nth(1, al_car(AfterBe)),
            xa_append_fast(
                case (K2 =:= 10) of
                    true -> [[0, L2], [4, 10, 0], [4, K1, 4611686018427387904]];
                    false -> [[0, L2], [4, K1, 4611686018427387904]]
                end,
                xa_append_fast(
                    case (Shk > 0) of
                        true -> [[34, Rw, Shk]];
                        false -> nil
                    end,
                    [StRv, al_nth(0, Bt0), al_nth(1, Bt0), [5, al_nth(1, B20), Hdr], [7, ExL]]
                )
            )
    end,
    ZcStubs = xa_append_fast(
        case (not al_truthy(ZcP)) of
            true -> nil;
            false -> [[0, T2L], [56, Rv, K2], [7, Lt2]]
        end,
        L2Stub
    ),
    Stubs1 = case (U2St =:= nil orelse U2St =:= []) of
        true -> Stubs;
        false -> U2St
    end,
    HotSeq = case al_truthy(ZcP) of
        true ->
            xa_append_fast(
                [[22, Ri, K1], [5, "ne", MissL], [0, Gl], [22, Rw, Lim], [5, "ae", T2L], [0, StL], [1, K1, Rw]],
                xa_append_fast(
                    case (Shk > 0) of
                        true -> [[34, Rw, Shk]];
                        false -> nil
                    end,
                    al_cons(StIns, Bt)
                )
            );
        false ->
            xa_append_fast(
                [
                    [22, Ri, K1],
                    [5, "ne", MissL],
                    HitMv,
                    [0, Gl],
                    [22, Rw, Lim],
                    [5, "ae", Lt2],
                    [1, K1, Rw],
                    [56, K2, Rv]
                ],
                xa_append_fast(
                    case (Shk > 0) of
                        true -> [[34, Rw, Shk]];
                        false -> nil
                    end,
                    al_cons(StIns, Bt)
                )
            )
    end,
    [AfterBe, xa_rev_prepend(HotSeq, Acc), xa_rev_prepend(ZcStubs, xa_rev_prepend(MissBlk, Stubs1))].

%% Push sentinel init for `k1` (plus zero-init for `k2` when `k2 == 10`, preventing MIR closure-env false-read on `r10`).
% local
% -spec xa_be_x64_lc_push_init(integer(), integer(), any(), any()) -> any().
xa_be_x64_lc_push_init(K1, K2, Sent, Acc) ->
    case (K2 =:= 10) of
        true -> [[4, K1, Sent] | al_cons([4, 10, 0], Acc)];
        false -> al_cons([4, K1, Sent], Acc)
    end.

%% Rewrite function IR with sentinel initialization on every entry/back-edge to `hdr` and forwarded loop body.
% local
% -spec xa_be_x64_lc_rw_fn(any(), any(), integer(), integer(), any(), any(), any(), any(), any(), string(), boolean(), boolean(), integer(), integer(), any(), any(), any(), any(), any()) -> any().
xa_be_x64_lc_rw_fn(Xs, Hdr, K1, K2, Lm, Sm, Pfx, HdrTail, PfxExits, Lp, InHdr, Done, PrevOp, Sid, LtM, NoMvRetP, LvCtx, Acc, Stubs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_rev_prepend(Acc, lists:reverse(Stubs));
        false ->
            Ins = al_car(Xs),
            R1 = al_cdr(Xs),
            Op = al_car(Ins),
            Sent = 4611686018427387904,
            case (al_truthy(InHdr) andalso (not al_truthy(Done)) andalso (xa_be_x64_lc_match_ld(Xs) =:= Lm)) of
                true -> Ml = (Lp ++ "m_" ++ al_str(Sid)),
                Gl = (Lp ++ "g_" ++ al_str(Sid)),
                Sl = (Lp ++ "s_" ++ al_str(Sid)),
                Tl = (Lp ++ "t_" ++ al_str(Sid)),
                Rb = xa_be_x64_lc_rw_body(
                    Xs,
                    Hdr,
                    K1,
                    K2,
                    Lm,
                    Sm,
                    Pfx,
                    HdrTail,
                    PfxExits,
                    Lp,
                    Ml,
                    Gl,
                    Sl,
                    Tl,
                    LtM,
                    NoMvRetP,
                    LvCtx,
                    Acc,
                    Stubs
                ),
                xa_be_x64_lc_rw_fn(
                    al_nth(0, Rb),
                    Hdr,
                    K1,
                    K2,
                    Lm,
                    Sm,
                    Pfx,
                    HdrTail,
                    PfxExits,
                    Lp,
                    nil,
                    true,
                    5,
                    al_wrap((Sid + 1)),
                    LtM,
                    NoMvRetP,
                    LvCtx,
                    al_nth(1, Rb),
                    al_nth(2, Rb)
                );
                false -> case ((Op =:= 0) andalso (al_nth(1, Ins) =:= Hdr)) of
                    true -> HasAln = (((PrevOp =:= 51) orelse (PrevOp =:= 191) orelse (PrevOp =:= 267)) andalso
                        (is_list(Acc) andalso Acc =/= [])),
                    FallP = (not ((PrevOp =:= 7) orelse
    (PrevOp =:= 8) orelse
    (PrevOp =:= 21) orelse
    (PrevOp =:= 60) orelse
    (al_truthy(HasAln) andalso
        al_pairp(al_cdr(Acc)) andalso
        al_truthy(begin
            Pp = al_car(al_car(al_cdr(Acc))),
            ((Pp =:= 7) orelse (Pp =:= 8) orelse (Pp =:= 21) orelse (Pp =:= 60))
        end)))),
                    Acc1 = case (not al_truthy(FallP)) of
                        true -> al_cons(Ins, Acc);
                        false -> case al_truthy(HasAln) of
                            true -> [Ins | al_cons(al_car(Acc), xa_be_x64_lc_push_init(K1, K2, Sent, al_cdr(Acc)))];
                            false -> al_cons(Ins, xa_be_x64_lc_push_init(K1, K2, Sent, Acc))
                        end
                    end,
                    xa_be_x64_lc_rw_fn(
                        R1,
                        Hdr,
                        K1,
                        K2,
                        Lm,
                        Sm,
                        Pfx,
                        HdrTail,
                        PfxExits,
                        Lp,
                        (not al_truthy(Done)),
                        Done,
                        0,
                        Sid,
                        LtM,
                        NoMvRetP,
                        LvCtx,
                        Acc1,
                        Stubs
                    );
                    false -> case (((Op =:= 7) orelse (Op =:= 8)) andalso (al_nth(1, Ins) =:= Hdr)) of
                        true -> xa_be_x64_lc_rw_fn(
                            R1,
                            Hdr,
                            K1,
                            K2,
                            Lm,
                            Sm,
                            Pfx,
                            HdrTail,
                            PfxExits,
                            Lp,
                            nil,
                            Done,
                            7,
                            Sid,
                            LtM,
                            NoMvRetP,
                            LvCtx,
                            al_cons([7, Hdr], xa_be_x64_lc_push_init(K1, K2, Sent, Acc)),
                            Stubs
                        );
                        false -> case (((Op =:= 5) orelse (Op =:= 6)) andalso (al_nth(2, Ins) =:= Hdr)) of
                            true -> case (al_truthy(xa_be_x64_pp_sld_dead_p(K1, R1, LtM, NoMvRetP, LvCtx)) andalso
                                ((not (K2 =:= 10)) orelse al_truthy(xa_be_x64_pp_sld_dead_p(10, R1, LtM, NoMvRetP, LvCtx)))) of
                                true ->
                                    P0 = case (is_list(Acc) andalso Acc =/= []) of
                                        true -> al_car(Acc);
                                        false -> nil
                                    end,
                                    Po = case (P0 =:= nil orelse P0 =:= []) of
                                        true -> -1;
                                        false -> al_car(P0)
                                    end,
                                    FuseP = ((((Po =:= 22) orelse (Po =:= 28)) andalso
                                            (not (al_nth(1, P0) =:= K1)) andalso
                                            (not (al_nth(2, P0) =:= K1)) andalso
                                            ((not (K2 =:= 10)) orelse ((not (al_nth(1, P0) =:= 10)) andalso (not (al_nth(2, P0) =:= 10))))) orelse
                                        ((Po =:= 10) andalso
                                            (not (al_nth(1, P0) =:= K1)) andalso
                                            ((not (K2 =:= 10)) orelse (not (al_nth(1, P0) =:= 10))))),
                                    Acc1_1 = case al_truthy(FuseP) of
                                        true -> [[5, al_nth(1, Ins), Hdr] | al_cons(P0, xa_be_x64_lc_push_init(K1, K2, Sent, al_cdr(Acc)))];
                                        false -> al_cons([5, al_nth(1, Ins), Hdr], xa_be_x64_lc_push_init(K1, K2, Sent, Acc))
                                    end,
                                    xa_be_x64_lc_rw_fn(
                                        R1,
                                        Hdr,
                                        K1,
                                        K2,
                                        Lm,
                                        Sm,
                                        Pfx,
                                        HdrTail,
                                        PfxExits,
                                        Lp,
                                        InHdr,
                                        Done,
                                        5,
                                        Sid,
                                        LtM,
                                        NoMvRetP,
                                        LvCtx,
                                        Acc1_1,
                                        Stubs
                                    );
                                false ->
                                    Rl = (Lp ++ "r_" ++ al_str(Sid)),
                                    xa_be_x64_lc_rw_fn(
                                        R1,
                                        Hdr,
                                        K1,
                                        K2,
                                        Lm,
                                        Sm,
                                        Pfx,
                                        HdrTail,
                                        PfxExits,
                                        Lp,
                                        InHdr,
                                        Done,
                                        5,
                                        al_wrap((Sid + 1)),
                                        LtM,
                                        NoMvRetP,
                                        LvCtx,
                                        al_cons([5, al_nth(1, Ins), Rl], Acc),
                                        al_cons([7, Hdr], xa_be_x64_lc_push_init(K1, K2, Sent, al_cons([0, Rl], Stubs)))
                                    )
                            end;
                            false -> case (Op =:= 6) of
                                true -> xa_be_x64_lc_rw_fn(
                                    R1,
                                    Hdr,
                                    K1,
                                    K2,
                                    Lm,
                                    Sm,
                                    Pfx,
                                    HdrTail,
                                    PfxExits,
                                    Lp,
                                    InHdr,
                                    Done,
                                    5,
                                    Sid,
                                    LtM,
                                    NoMvRetP,
                                    LvCtx,
                                    al_cons([5, al_nth(1, Ins), al_nth(2, Ins)], Acc),
                                    Stubs
                                );
                                false -> case (Op =:= 8) of
                                    true -> xa_be_x64_lc_rw_fn(
                                        R1,
                                        Hdr,
                                        K1,
                                        K2,
                                        Lm,
                                        Sm,
                                        Pfx,
                                        HdrTail,
                                        PfxExits,
                                        Lp,
                                        nil,
                                        Done,
                                        7,
                                        Sid,
                                        LtM,
                                        NoMvRetP,
                                        LvCtx,
                                        al_cons([7, al_nth(1, Ins)], Acc),
                                        Stubs
                                    );
                                    false -> xa_be_x64_lc_rw_fn(
                                        R1,
                                        Hdr,
                                        K1,
                                        K2,
                                        Lm,
                                        Sm,
                                        Pfx,
                                        HdrTail,
                                        PfxExits,
                                        Lp,
                                        InHdr,
                                        Done,
                                        Op,
                                        Sid,
                                        LtM,
                                        NoMvRetP,
                                        LvCtx,
                                        al_cons(Ins, Acc),
                                        Stubs
                                    )
                                end
                            end
                        end
                    end
                end
            end
    end.

%% True when any key in `ks` starts with prefix `pfx`.
% local
% -spec xa_be_x64_lc_pfx_used_p(any(), string()) -> boolean().
xa_be_x64_lc_pfx_used_p(Ks, Pfx) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> nil;
        false -> case (is_list(al_car(Ks)) andalso
            (al_len(al_car(Ks)) >= al_len(Pfx)) andalso
            al_truthy(string_eq_at(al_car(Ks), 0, Pfx))) of
            true -> true;
            false -> xa_be_x64_lc_pfx_used_p(al_cdr(Ks), Pfx)
        end
    end.

%% Pick a module-unique bijective label prefix `.Llc_<len>_<fn>_<k>_` colliding with no label in `lt-m` or `ref-m`.
% local
% -spec xa_be_x64_lc_fresh_pfx(string(), any(), any(), integer()) -> string().
xa_be_x64_lc_fresh_pfx(Tag, LtM, RefM, K) ->
    Cand = (".Llc_" ++ Tag ++ "_" ++ al_str(K) ++ "_"),
    case (al_truthy(xa_be_x64_lc_pfx_used_p(maps:keys(LtM), Cand)) orelse
        al_truthy(xa_be_x64_lc_pfx_used_p(maps:keys(RefM), Cand))) of
        true -> xa_be_x64_lc_fresh_pfx(Tag, LtM, RefM, al_wrap((K + 1)));
        false -> Cand
    end.

%% Fast O(N) pre-check: true only when `ir` contains both an indexed 32-bit load (`42`/`120`) and store (`43`).
% local
% -spec xa_be_x64_lc_has_ldst_p(any(), boolean(), boolean()) -> boolean().
xa_be_x64_lc_has_ldst_p(Xs, HasLd, HasSt) ->
    case (al_truthy(HasLd) andalso al_truthy(HasSt)) of
        true -> true;
        false -> case (Xs =:= nil orelse Xs =:= []) of
            true -> nil;
            false -> Op = al_car(al_car(Xs)),
            xa_be_x64_lc_has_ldst_p(
                al_cdr(Xs),
                case HasLd of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        ((Op =:= 42) orelse (Op =:= 120))
                end,
                case HasSt of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> (Op =:= 43) end
            )
        end
    end.

%% Fast O(N) pattern pre-check: true only when some back-edge header matches `lc-scan-path` (skips `lv-solve` on 99% of fns).
% local
% -spec xa_be_x64_lc_any_pat_p(any(), any(), any()) -> boolean().
xa_be_x64_lc_any_pat_p(Xs, Bm, RefM) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false ->
            Ins = al_car(Xs),
            R1 = al_cdr(Xs),
            case ((al_car(Ins) =:= 0) andalso
                maps:is_key(al_nth(1, Ins), Bm) andalso
                (not al_null(xa_be_x64_lc_scan_path(R1, al_nth(1, Ins), 24, RefM, nil, 0, nil)))) of
                true -> true;
                false -> xa_be_x64_lc_any_pat_p(R1, Bm, RefM)
            end
    end.

%% Stage-0 tail-recursive scan collecting all local branch candidates `(list rev-pfx cc tgt rw-mask def-mask)` in `pfx0`.
% local
% -spec xa_be_x64_lcf_scan_pfx0(any(), integer(), any(), any(), any(), any(), any()) -> any().
xa_be_x64_lcf_scan_pfx0(Xs, Rem, RefM, Rwm, Dm, Rev, Acc) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (Rem =< 0)) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Xs),
            R1 = al_cdr(Xs),
            Op = al_car(Ins),
            case (Op =:= 0) of
                true -> L = al_nth(1, Ins),
                case (al_truthy(xa_be_x64_peep_local_lbl_p(L)) andalso (not maps:is_key(L, RefM))) of
                    true -> xa_be_x64_lcf_scan_pfx0(R1, al_wrap((Rem - 1)), RefM, Rwm, Dm, Rev, Acc);
                    false -> lists:reverse(Acc)
                end;
                false -> case ((Op =:= 5) orelse (Op =:= 6)) of
                    true -> Tgt = al_nth(2, Ins),
                    case (al_truthy(xa_be_x64_peep_local_lbl_p(Tgt)) andalso (not (Rev =:= nil orelse Rev =:= []))) of
                        true ->
                            xa_be_x64_lcf_scan_pfx0(
                                R1,
                                al_wrap((Rem - 1)),
                                RefM,
                                Rwm,
                                Dm,
                                al_cons(Ins, Rev),
                                al_cons([Rev, al_nth(1, Ins), Tgt, Rwm, Dm], Acc)
                            );
                        false -> lists:reverse(Acc)
                    end;
                    false -> case (not al_truthy(xa_be_x64_lc_no_store_p(Op))) of
                        true -> lists:reverse(Acc);
                        false -> Rwd = xa_be_x64_lc_rw_def(Ins),
                        case (Rwd =:= nil orelse Rwd =:= []) of
                            true -> lists:reverse(Acc);
                            false ->
                                xa_be_x64_lcf_scan_pfx0(
                                    R1,
                                    al_wrap((Rem - 1)),
                                    RefM,
                                    (Rwm bor al_car(Rwd)),
                                    (Dm bor al_cdr(Rwd)),
                                    al_cons(Ins, Rev),
                                    Acc
                                )
                        end
                    end
                end
            end
    end.

%% Match `pfx1` (leading cmp+br + pure non-branch loads) before `ld1` -> `(list p1-head p1-tail ld1 rw-m def-m hd-rw)`.
% local
% -spec xa_be_x64_lcf_scan_pfx1(any(), integer(), any(), boolean(), any(), any(), any(), any(), any()) -> any().
xa_be_x64_lcf_scan_pfx1(Xs, Rem, RefM, InTail, Rwm, Dm, Hrw, Hd, Tl) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (Rem =< 0)) of
        true -> nil;
        false ->
            C1 = xa_be_x64_lcf_match_cld(Xs),
            case (not (C1 =:= nil orelse C1 =:= [])) of
                true -> [lists:reverse(Hd), lists:reverse(Tl), C1, Rwm, Dm, Hrw];
                false ->
                    Ins = al_car(Xs),
                    R1 = al_cdr(Xs),
                    Op = al_car(Ins),
                    case (Op =:= 0) of
                        true -> case (al_truthy(xa_be_x64_peep_local_lbl_p(al_nth(1, Ins))) andalso
                            (not maps:is_key(al_nth(1, Ins), RefM))) of
                            true -> xa_be_x64_lcf_scan_pfx1(R1, al_wrap((Rem - 1)), RefM, InTail, Rwm, Dm, Hrw, Hd, Tl);
                            false -> nil
                        end;
                        false -> case ((Op =:= 5) orelse (Op =:= 6)) of
                            true -> case (al_truthy(InTail) orelse (not al_truthy(xa_be_x64_peep_local_lbl_p(al_nth(2, Ins))))) of
                                true -> nil;
                                false -> xa_be_x64_lcf_scan_pfx1(R1, al_wrap((Rem - 1)), RefM, true, Rwm, Dm, Hrw, al_cons(Ins, Hd), Tl)
                            end;
                            false -> case (not al_truthy(xa_be_x64_lc_no_store_p(Op))) of
                                true -> nil;
                                false -> Rwd = xa_be_x64_lc_rw_def(Ins),
                                case (Rwd =:= nil orelse Rwd =:= []) of
                                    true -> nil;
                                    false -> case al_truthy(InTail) of
                                        true -> xa_be_x64_lcf_scan_pfx1(
                                            R1,
                                            al_wrap((Rem - 1)),
                                            RefM,
                                            true,
                                            (Rwm bor al_car(Rwd)),
                                            (Dm bor al_cdr(Rwd)),
                                            Hrw,
                                            Hd,
                                            al_cons(Ins, Tl)
                                        );
                                        false -> xa_be_x64_lcf_scan_pfx1(
                                            R1,
                                            al_wrap((Rem - 1)),
                                            RefM,
                                            nil,
                                            (Rwm bor al_car(Rwd)),
                                            (Dm bor al_cdr(Rwd)),
                                            (Hrw bor al_car(Rwd)),
                                            al_cons(Ins, Hd),
                                            Tl
                                        )
                                    end
                                end
                            end
                        end
                    end
            end
    end.

%% Match `pfx2` (store-free, never reading/writing `keep-m` = `r1i|rv1|r2i|rv2`, never reading RFLAGS
%% before a full-flag-defining op since `chk` replaces `ld2`'s `shl` flags) up to `ld3`.
%% Returns `(list pfx2 ld3 rw-mask def-mask)` or nil.
% local
% -spec xa_be_x64_lcf_scan_pfx2(any(), integer(), any(), any(), any(), integer(), integer(), integer(), boolean(), any(), any(), any()) -> any().
xa_be_x64_lcf_scan_pfx2(Xs, Rem, RefM, A, Lim, Shk, Disp, KeepM, Fok, Rwm, Dm, Acc) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (Rem =< 0)) of
        true -> nil;
        false ->
            Lm = xa_be_x64_lc_match_ld(xa_be_x64_lcf_skip_lbls(Xs)),
            case ((not (Lm =:= nil orelse Lm =:= [])) andalso
                (al_nth(0, Lm) =:= 120) andalso
                (al_nth(2, Lm) =:= A) andalso
                (al_nth(4, Lm) =:= Lim) andalso
                (al_nth(5, Lm) =:= Shk) andalso
                (al_nth(6, Lm) =:= Disp)) of
                true -> [lists:reverse(Acc), Lm, Rwm, Dm];
                false ->
                    Ins = al_car(Xs),
                    R1 = al_cdr(Xs),
                    Op = al_car(Ins),
                    case (Op =:= 0) of
                        true -> case (al_truthy(xa_be_x64_peep_local_lbl_p(al_nth(1, Ins))) andalso
                            (not maps:is_key(al_nth(1, Ins), RefM))) of
                            true -> xa_be_x64_lcf_scan_pfx2(R1, al_wrap((Rem - 1)), RefM, A, Lim, Shk, Disp, KeepM, Fok, Rwm, Dm, Acc);
                            false -> nil
                        end;
                        false -> case ((Op =:= 5) orelse (Op =:= 6)) of
                            true -> case (al_truthy(Fok) andalso al_truthy(xa_be_x64_peep_local_lbl_p(al_nth(2, Ins)))) of
                                true ->
                                    xa_be_x64_lcf_scan_pfx2(
                                        R1,
                                        al_wrap((Rem - 1)),
                                        RefM,
                                        A,
                                        Lim,
                                        Shk,
                                        Disp,
                                        KeepM,
                                        true,
                                        Rwm,
                                        Dm,
                                        al_cons(Ins, Acc)
                                    );
                                false -> nil
                            end;
                            false -> case (not al_truthy(xa_be_x64_lc_no_store_p(Op))) of
                                true -> nil;
                                false -> case ((not al_truthy(Fok)) andalso ((Op =:= 76) orelse (Op =:= 140))) of
                                    true -> nil;
                                    false -> Rwd = xa_be_x64_lc_rw_def(Ins),
                                    Fok1 = case Fok of
                                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                        _ ->
                                            ((Op =:= 10) orelse
                                                (Op =:= 11) orelse
                                                (Op =:= 12) orelse
                                                (Op =:= 13) orelse
                                                (Op =:= 22) orelse
                                                (Op =:= 23) orelse
                                                (Op =:= 24) orelse
                                                (Op =:= 25) orelse
                                                (Op =:= 26) orelse
                                                (Op =:= 27) orelse
                                                (Op =:= 28) orelse
                                                (Op =:= 31) orelse
                                                (Op =:= 32) orelse
                                                (Op =:= 33) orelse
                                                (Op =:= 61) orelse
                                                (Op =:= 163))
                                    end,
                                    case ((Rwd =:= nil orelse Rwd =:= []) orelse (not ((al_car(Rwd) band KeepM) =:= 0))) of
                                        true -> nil;
                                        false ->
                                            xa_be_x64_lcf_scan_pfx2(
                                                R1,
                                                al_wrap((Rem - 1)),
                                                RefM,
                                                A,
                                                Lim,
                                                Shk,
                                                Disp,
                                                KeepM,
                                                Fok1,
                                                (Rwm bor al_car(Rwd)),
                                                (Dm bor al_cdr(Rwd)),
                                                al_cons(Ins, Acc)
                                            )
                                    end
                                end
                            end
                        end
                    end
            end
    end.

%% Match FMA + i32 range-check + store + loop latch after `ld3` (inline or via 1-test threaded latch block).
%% Returns `(list rdst iv end cc ex-l tail-inc thr-p dm-fma)` or nil.
% local
% -spec xa_be_x64_lcf_match_fma(any(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), any(), any()) -> any().
xa_be_x64_lcf_match_fma(Xs, Rv, R1, R2, A, Lim, Shk, Disp, Hdr, LtM) ->
    case (xa_list_len(Xs) < 14) of
        true -> nil;
        false ->
            I0 = al_nth(0, Xs),
            I1 = al_nth(1, Xs),
            I2 = al_nth(2, Xs),
            I3 = al_nth(3, Xs),
            I4 = al_nth(4, Xs),
            case (not ((al_car(I0) =:= 37) andalso
                (al_nth(1, I0) =:= Rv) andalso
                (al_nth(2, I0) =:= R1) andalso
                (al_car(I1) =:= 23) andalso
                (al_nth(1, I1) =:= Rv) andalso
                (al_nth(2, I1) =:= R2) andalso
                (al_car(I2) =:= 34) andalso
                (al_nth(1, I2) =:= Rv) andalso
                (al_nth(2, I2) =:= 3) andalso
                (al_car(I3) =:= 22) andalso
                (al_nth(2, I3) =:= Lim) andalso
                ((al_car(I4) =:= 5) orelse (al_car(I4) =:= 6)) andalso
                (al_nth(1, I4) =:= "ae"))) of
                true -> nil;
                false ->
                    Rdst = al_nth(1, I3),
                    Xs5 = xa_be_x64_lcf_skip_lbls(al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(Xs)))))),
                    Hmw = ((is_list(Xs5) andalso Xs5 =/= []) andalso
                        (al_car(al_car(Xs5)) =:= 1) andalso
                        (al_nth(2, al_car(Xs5)) =:= Rdst)),
                    Rw = case al_truthy(Hmw) of
                        true -> al_nth(1, al_car(Xs5));
                        false -> Rdst
                    end,
                    Xs6 = case al_truthy(Hmw) of
                        true -> al_cdr(Xs5);
                        false -> Xs5
                    end,
                    case (not ((is_list(Xs6) andalso Xs6 =/= []) andalso
                        (al_car(al_car(Xs6)) =:= 34) andalso
                        (al_nth(1, al_car(Xs6)) =:= Rw) andalso
                        (al_nth(2, al_car(Xs6)) =:= Shk))) of
                        true -> nil;
                        false ->
                            Xs7 = al_cdr(Xs6),
                            Hmt = ((is_list(Xs7) andalso Xs7 =/= []) andalso
                                (al_car(al_car(Xs7)) =:= 1) andalso
                                (al_nth(2, al_car(Xs7)) =:= Rv)),
                            Rt = case al_truthy(Hmt) of
                                true -> al_nth(1, al_car(Xs7));
                                false -> Rv
                            end,
                            Xs8 = case al_truthy(Hmt) of
                                true -> al_cdr(Xs7);
                                false -> Xs7
                            end,
                            case (not ((is_list(Xs8) andalso Xs8 =/= []) andalso
                                al_pairp(al_cdr(Xs8)) andalso
                                (al_car(al_car(Xs8)) =:= 36) andalso
                                (al_nth(1, al_car(Xs8)) =:= Rt) andalso
                                (al_nth(2, al_car(Xs8)) =:= 3) andalso
                                (al_car(al_car(al_cdr(Xs8))) =:= 145) andalso
                                (al_nth(1, al_car(al_cdr(Xs8))) =:= 32) andalso
                                (al_nth(3, al_car(al_cdr(Xs8))) =:= Rt))) of
                                true -> nil;
                                false ->
                                    Rres = al_nth(2, al_car(al_cdr(Xs8))),
                                    Xs9 = al_cdr(al_cdr(Xs8)),
                                    Hmx = ((is_list(Xs9) andalso Xs9 =/= []) andalso
                                        (al_car(al_car(Xs9)) =:= 1) andalso
                                        (al_nth(2, al_car(Xs9)) =:= Rres)),
                                    Rxm = case al_truthy(Hmx) of
                                        true -> al_wrap((1 bsl (al_nth(1, al_car(Xs9)) band 63)));
                                        false -> 0
                                    end,
                                    Xs10 = case al_truthy(Hmx) of
                                        true -> al_cdr(Xs9);
                                        false -> Xs9
                                    end,
                                    case (not ((is_list(Xs10) andalso Xs10 =/= []) andalso
                                        al_pairp(al_cdr(Xs10)) andalso
                                        (al_car(al_car(Xs10)) =:= 22) andalso
                                        (((al_nth(1, al_car(Xs10)) =:= Rres) andalso (al_nth(2, al_car(Xs10)) =:= Rt)) orelse
                                            ((al_nth(1, al_car(Xs10)) =:= Rt) andalso (al_nth(2, al_car(Xs10)) =:= Rres))) andalso
                                        ((al_car(al_car(al_cdr(Xs10))) =:= 5) orelse (al_car(al_car(al_cdr(Xs10))) =:= 6)) andalso
                                        (al_nth(1, al_car(al_cdr(Xs10))) =:= "ne"))) of
                                        true -> nil;
                                        false ->
                                            Xs11 = xa_be_x64_lcf_skip_lbls(al_cdr(al_cdr(Xs10))),
                                            Xs12 = case (is_list(Xs11) andalso Xs11 =/= []) of
                                                true -> xa_be_x64_lcf_skip_lbls(al_cdr(Xs11));
                                                false -> nil
                                            end,
                                            case ((Xs11 =:= nil orelse Xs11 =:= []) orelse (xa_list_len(Xs12) < 2)) of
                                                true -> nil;
                                                false ->
                                                    St = al_car(Xs11),
                                                    Inc = al_nth(0, Xs12),
                                                    J1 = al_nth(1, Xs12),
                                                    ThrP = case ((al_car(J1) =:= 7) orelse (al_car(J1) =:= 8)) of
                                                        true ->
                                                            xa_be_x64_peep_local_lbl_p(al_nth(1, J1));
                                                        false -> nil
                                                    end,
                                                    Ltl = case al_truthy(ThrP) of
                                                        true -> maps:get(al_nth(1, J1), LtM, nil);
                                                        false -> al_cdr(Xs12)
                                                    end,
                                                    case (xa_list_len(Ltl) < 3) of
                                                        true -> nil;
                                                        false ->
                                                            Cmp = al_nth(0, Ltl),
                                                            Be = al_nth(1, Ltl),
                                                            Ex = al_nth(2, Ltl),
                                                            BIs5 = ((al_car(Be) =:= 5) orelse (al_car(Be) =:= 6)),
                                                            EIs7 = ((al_car(Ex) =:= 7) orelse (al_car(Ex) =:= 8)),
                                                            NormP = case al_truthy(BIs5) of
                                                                true ->
                                                                    case al_truthy(EIs7) of
                                                                        true ->
                                                                            case (al_nth(2, Be) =:= Hdr) of
                                                                                true ->
                                                                                    case (al_nth(1, Be) =:= "l") of
                                                                                        true ->
                                                                                            xa_be_x64_peep_local_lbl_p(al_nth(1, Ex));
                                                                                        false -> nil
                                                                                    end;
                                                                                false -> nil
                                                                            end;
                                                                        false -> nil
                                                                    end;
                                                                false -> nil
                                                            end,
                                                            SwapP = case al_truthy(BIs5) of
                                                                true ->
                                                                    case al_truthy(EIs7) of
                                                                        true ->
                                                                            case (al_nth(1, Ex) =:= Hdr) of
                                                                                true ->
                                                                                    case (al_nth(1, Be) =:= "ge") of
                                                                                        true ->
                                                                                            xa_be_x64_peep_local_lbl_p(al_nth(2, Be));
                                                                                        false -> nil
                                                                                    end;
                                                                                false -> nil
                                                                            end;
                                                                        false -> nil
                                                                    end;
                                                                false -> nil
                                                            end,
                                                            Cc = "l",
                                                            ExL = case al_truthy(NormP) of
                                                                true -> al_nth(1, Ex);
                                                                false -> al_nth(2, Be)
                                                            end,
                                                            DmFma = (al_wrap((1 bsl (Rv band 63))) bor (case al_truthy(Hmw) of
    true -> al_wrap((1 bsl (Rw band 63)));
    false -> 0
end bor (al_wrap((1 bsl (Rt band 63))) bor (al_wrap((1 bsl (Rres band 63))) bor Rxm)))),
                                                            case ((al_truthy(NormP) orelse al_truthy(SwapP)) andalso
                                                                (not (Rw =:= Rv)) andalso
                                                                (not (Rt =:= Rw)) andalso
                                                                (not (Rres =:= Rw)) andalso
                                                                (not (Rres =:= Rt)) andalso
                                                                ((not al_truthy(Hmw)) orelse (not (Rw =:= Rdst))) andalso
                                                                ((Rxm band (al_wrap((1 bsl (Rw band 63))) bor al_wrap((1 bsl (Rt band 63))))) =:= 0) andalso
                                                                (al_car(St) =:= 43) andalso
                                                                (al_nth(1, St) =:= A) andalso
                                                                (al_nth(2, St) =:= Rw) andalso
                                                                (al_nth(3, St) =:= Rres) andalso
                                                                (xa_idx_disp(St) =:= Disp) andalso
                                                                (al_car(Inc) =:= 11) andalso
                                                                (al_nth(2, Inc) =:= 1) andalso
                                                                (al_car(Cmp) =:= 22) andalso
                                                                (al_nth(1, Cmp) =:= al_nth(1, Inc)) andalso
                                                                (not (al_nth(1, Inc) =:= al_nth(2, Cmp))) andalso
                                                                (not (al_nth(1, Inc) =:= 4)) andalso
                                                                (not (al_nth(1, Inc) =:= 5)) andalso
                                                                (not (al_nth(2, Cmp) =:= 4)) andalso
                                                                (not (al_nth(2, Cmp) =:= 5))) of
                                                                true -> [Rdst, al_nth(1, Inc), al_nth(2, Cmp), Cc, ExL, Xs12, ThrP, DmFma, Hmw];
                                                                false -> nil
                                                            end
                                                    end
                                            end
                                    end
                            end
                    end
            end
    end.

%% Prove every register bit in `m` is dead at both `hdr-tail` and `ex-l` (no non-trap consumer or read-before-write).
% local
% -spec xa_be_x64_lcf_dead_mask_p(integer(), integer(), any(), any(), any(), any(), any()) -> boolean().
xa_be_x64_lcf_dead_mask_p(M, R, HdrTail, ExL, LtM, NoMvRetP, LvCtx) ->
    case (R >= 16) of
        true -> true;
        false -> case ((M band al_wrap((1 bsl (R band 63)))) =:= 0) of
            true -> xa_be_x64_lcf_dead_mask_p(M, al_wrap((R + 1)), HdrTail, ExL, LtM, NoMvRetP, LvCtx);
            false -> case (al_truthy(xa_be_x64_pp_sld_dead_nonptr_p(R, HdrTail, LtM, NoMvRetP, LvCtx)) andalso
                al_truthy(xa_be_x64_pp_sld_dead_lbl_p(R, ExL, LtM, NoMvRetP, LvCtx, true))) of
                true -> xa_be_x64_lcf_dead_mask_p(M, al_wrap((R + 1)), HdrTail, ExL, LtM, NoMvRetP, LvCtx);
                false -> nil
            end
        end
    end.

%% Pick `n` distinct dead registers at `hdr` and `ex-l` from `cands` avoiding `forb`.
%% Non-GC-root regs appear first in `cands`; any picked GC-root reg `{rbx,r14,r15}` is zeroed to tagged
%% fixnum `0` on every exit/bailout stub before any reachable call or runtime trap can scan it.
% local
% -spec xa_be_x64_lcf_pick_regs(any(), integer(), integer(), any(), any(), any(), any(), any(), any()) -> any().
xa_be_x64_lcf_pick_regs(Cands, Forb, N, HdrTail, ExL, LtM, NoMvRetP, LvCtx, Acc) ->
    case (N =< 0) of
        true -> lists:reverse(Acc);
        false -> case (Cands =:= nil orelse Cands =:= []) of
            true -> nil;
            false -> R = al_car(Cands),
            case (((Forb band al_wrap((1 bsl (R band 63)))) =:= 0) andalso
                al_truthy(xa_be_x64_pp_sld_dead_nonptr_p(R, HdrTail, LtM, NoMvRetP, LvCtx)) andalso
                al_truthy(xa_be_x64_pp_sld_dead_lbl_p(R, ExL, LtM, NoMvRetP, LvCtx, true))) of
                true ->
                    xa_be_x64_lcf_pick_regs(
                        al_cdr(Cands),
                        (Forb bor al_wrap((1 bsl (R band 63)))),
                        al_wrap((N - 1)),
                        HdrTail,
                        ExL,
                        LtM,
                        NoMvRetP,
                        LvCtx,
                        al_cons(R, Acc)
                    );
                false -> xa_be_x64_lcf_pick_regs(al_cdr(Cands), Forb, N, HdrTail, ExL, LtM, NoMvRetP, LvCtx, Acc)
            end
        end
    end.

%% Try each branch candidate `p0` from `hdr` in order, returning the first full FMA match tuple or nil.
% local
xa_be_x64_lcf_try_p0s(P0s, Hdr, R1, Cands, LtM, RefM, NoMvRetP, LvCtx) ->
    case (P0s =:= nil orelse P0s =:= []) of
        true -> nil;
        false ->
            P0 = al_car(P0s),
            MidTl = maps:get(al_nth(2, P0), LtM, nil),
            P1 = case (MidTl =:= nil orelse MidTl =:= []) of
                true -> nil;
                false -> xa_be_x64_lcf_scan_pfx1(MidTl, 12, RefM, nil, 0, 0, 0, nil, nil)
            end,
            Ld1 = case (P1 =:= nil orelse P1 =:= []) of
                true -> nil;
                false -> al_nth(2, P1)
            end,
            Ld2 = case (Ld1 =:= nil orelse Ld1 =:= []) of
                true -> nil;
                false -> xa_be_x64_lcf_match_cld(xa_be_x64_lcf_skip_lbls(al_nth(8, Ld1)))
            end,
            case ((Ld2 =:= nil orelse Ld2 =:= []) orelse
                (not (al_nth(2, Ld1) =:= al_nth(2, Ld2))) orelse
                (not (al_nth(3, Ld1) =:= al_nth(3, Ld2))) orelse
                (not (al_nth(5, Ld1) =:= al_nth(5, Ld2))) orelse
                (not (al_nth(6, Ld1) =:= al_nth(6, Ld2))) orelse
                (not (al_nth(7, Ld1) =:= al_nth(7, Ld2))) orelse
                (al_nth(1, Ld1) =:= al_nth(1, Ld2)) orelse
                (al_nth(1, Ld1) =:= al_nth(0, Ld2))) of
                true -> xa_be_x64_lcf_try_p0s(al_cdr(P0s), Hdr, R1, Cands, LtM, RefM, NoMvRetP, LvCtx);
                false ->
                    R1i = al_nth(0, Ld1),
                    Rv1 = al_nth(1, Ld1),
                    A = al_nth(2, Ld1),
                    Breg = al_nth(3, Ld1),
                    Lim = al_nth(5, Ld1),
                    Shk = al_nth(6, Ld1),
                    Disp = al_nth(7, Ld1),
                    R2i = al_nth(0, Ld2),
                    Rv2 = al_nth(1, Ld2),
                    KeepM = (al_wrap((1 bsl (R1i band 63))) bor (al_wrap((1 bsl (Rv1 band 63))) bor (al_wrap((1 bsl (R2i band 63))) bor al_wrap((1 bsl (Rv2 band 63)))))),
                    P2 = xa_be_x64_lcf_scan_pfx2(al_nth(8, Ld2), 8, RefM, A, Lim, Shk, Disp, KeepM, nil, 0, 0, nil),
                    Ld3 = case (P2 =:= nil orelse P2 =:= []) of
                        true -> nil;
                        false -> al_nth(1, P2)
                    end,
                    Fm = case (Ld3 =:= nil orelse Ld3 =:= []) of
                        true -> nil;
                        false ->
                            xa_be_x64_lcf_match_fma(
                                xa_be_x64_lcf_skip_lbls(al_nth(9, Ld3)),
                                al_nth(1, Ld3),
                                Rv1,
                                Rv2,
                                A,
                                Lim,
                                Shk,
                                Disp,
                                Hdr,
                                LtM
                            )
                    end,
                    case (Fm =:= nil orelse Fm =:= []) of
                        true -> xa_be_x64_lcf_try_p0s(al_cdr(P0s), Hdr, R1, Cands, LtM, RefM, NoMvRetP, LvCtx);
                        false ->
                            Pfx0 = lists:reverse(al_nth(0, P0)),
                            Fi0 = al_car(Pfx0),
                            P1Hd = al_nth(0, P1),
                            P1Tl = al_nth(1, P1),
                            Pfx2 = al_nth(0, P2),
                            Rsrc = al_nth(3, Ld3),
                            Rv = al_nth(1, Ld3),
                            Rdst = al_nth(0, Fm),
                            Iv = al_nth(1, Fm),
                            End = al_nth(2, Fm),
                            Cc = al_nth(3, Fm),
                            ExL = al_nth(4, Fm),
                            TailSt = al_nth(5, Fm),
                            ThrP = al_nth(6, Fm),
                            DmFma = al_nth(7, Fm),
                            HmwP = al_nth(8, Fm),
                            P1m = xa_be_x64_lcf_pure_blds_mask(P1Tl, A, Breg, 0),
                            Ivem = (al_wrap((1 bsl (Iv band 63))) bor al_wrap((1 bsl (End band 63)))),
                            Sdm = (al_wrap((1 bsl (Rsrc band 63))) bor al_wrap((1 bsl (Rdst band 63)))),
                            RdstBit = al_wrap((1 bsl (Rdst band 63))),
                            PfxDm = (al_nth(4, P0) bor (al_nth(4, P1) bor al_nth(3, P2))),
                            AllDm = (PfxDm bor (KeepM bor (al_wrap((1 bsl (Rsrc band 63))) bor DmFma))),
                            RdstPresP = (((49160 band RdstBit) =:= 0) andalso
                                (((al_nth(3, P0) bor al_nth(5, P1)) band RdstBit) =:= 0) andalso
                                (((KeepM bor (DmFma bor al_nth(3, P2))) band RdstBit) =:= 0)),
                            RdstDeadP = xa_be_x64_lcf_dead_mask_p(RdstBit, 0, R1, ExL, LtM, NoMvRetP, LvCtx),
                            CopyRdstP = case al_truthy(HmwP) of true -> (not al_truthy(RdstDeadP)); false -> nil end,
                            ChkDm = case (al_truthy(RdstDeadP) orelse al_truthy(RdstPresP)) of
                                true -> (AllDm band (65535 bxor RdstBit));
                                false -> (AllDm bor RdstBit)
                            end,
                            InvM = (Ivem bor (al_wrap((1 bsl (A band 63))) bor al_wrap((1 bsl (Lim band 63))))),
                            OkIv = case (not al_null(xa_be_x64_lcf_inv_cc(al_nth(1, P0)))) of
                                true ->
                                    case ((al_car(Fi0) =:= 120) orelse (al_car(Fi0) =:= 42)) of
                                        true ->
                                            case (al_nth(2, Fi0) =:= A) of
                                                true ->
                                                    case (al_nth(3, Fi0) =:= Iv) of
                                                        true ->
                                                            case (xa_idx_disp(Fi0) =< 2147483600) of
                                                                true ->
                                                                    case (((AllDm bor RdstBit) band (InvM bor 48)) =:= 0) of
                                                                        true ->
                                                                            case ((KeepM band (P1m bor al_wrap((1 bsl (Rv band 63))))) =:= 0) of
                                                                                true ->
                                                                                    case al_truthy(xa_be_x64_lc_u2_pfx_ok_p(al_cdr(Pfx0), Ivem, LtM)) of
                                                                                        true ->
                                                                                            case (P1m >= 0) of
                                                                                                true ->
                                                                                                    case ((P1m band Sdm) =:= Sdm) of
                                                                                                        true ->
                                                                                                            case (((al_nth(3, P1) bor al_nth(2, P2)) band Ivem) =:= 0) of
                                                                                                                true ->
                                                                                                                    case ((al_nth(3, P2) band Sdm) =:= 0) of
                                                                                                                        true ->
                                                                                                                            case ((al_wrap((1 bsl (Breg band 63))) band InvM) =:= 0) of
                                                                                                                                true ->
                                                                                                                                    case (not (Rsrc =:= Rdst)) of
                                                                                                                                        true ->
                                                                                                                                            case (not (Rsrc =:= Rv)) of
                                                                                                                                                true ->
                                                                                                                                                    case (not (Rdst =:= Rv)) of
                                                                                                                                                        true ->
                                                                                                                                                            case (((Sdm bor al_wrap((1 bsl (Rv band 63)))) band (al_wrap((1 bsl (A band 63))) bor al_wrap((1 bsl (Lim band 63))))) =:= 0) of
                                                                                                                                                                true ->
                                                                                                                                                                    case ((Sdm band al_wrap((1 bsl (Breg band 63)))) =:= 0) of
                                                                                                                                                                        true ->
                                                                                                                                                                            case al_truthy(xa_be_x64_pp_r2_flags_dead_lt_p(R1, LtM, 16)) of
                                                                                                                                                                                true ->
                                                                                                                                                                                    case al_truthy(begin
                                                                                                                                                                                        Et = maps:get(ExL, LtM, nil),
                                                                                                                                                                                        case (not (Et =:= nil orelse Et =:= [])) of
                                                                                                                                                                                            true ->
                                                                                                                                                                                                xa_be_x64_pp_r2_flags_dead_lt_p(Et, LtM, 16);
                                                                                                                                                                                            false -> nil
                                                                                                                                                                                        end
                                                                                                                                                                                    end) of
                                                                                                                                                                                        true ->
                                                                                                                                                                                            case al_truthy(xa_be_x64_lcf_dead_mask_p(ChkDm, 0, R1, ExL, LtM, NoMvRetP, LvCtx)) of
                                                                                                                                                                                                true ->
                                                                                                                                                                                                    case al_truthy(xa_be_x64_lc_reach_ok_p([Hdr], #{}, A, Lim, LtM, 512)) of
                                                                                                                                                                                                        true ->
                                                                                                                                                                                                            xa_be_x64_lc_reach_ok_p([Hdr], #{}, End, Lim, LtM, 512);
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
                            end,
                            Forb = ((al_nth(3, P0) bor (al_nth(3, P1) bor al_nth(2, P2))) bor (InvM bor (al_wrap((1 bsl (Breg band 63))) bor (Sdm bor al_wrap((1 bsl (Rv band 63))))))),
                            Ks = case al_truthy(OkIv) of
                                true -> xa_be_x64_lcf_pick_regs(Cands, Forb, 4, R1, ExL, LtM, NoMvRetP, LvCtx, nil);
                                false -> nil
                            end,
                            case (Ks =:= nil orelse Ks =:= []) of
                                true -> xa_be_x64_lcf_try_p0s(al_cdr(P0s), Hdr, R1, Cands, LtM, RefM, NoMvRetP, LvCtx);
                                false ->
                                    FastDm = (PfxDm bor (Sdm bor (al_wrap((1 bsl (Rv band 63))) bor (al_wrap((1 bsl (al_nth(0, Ks) band 63))) bor (al_wrap((1 bsl (al_nth(1, Ks) band 63))) bor (al_wrap((1 bsl (al_nth(2, Ks) band 63))) bor al_wrap((1 bsl (al_nth(3, Ks) band 63))))))))),
                                    [
                                        Hdr,
                                        Pfx0,
                                        al_nth(1, P0),
                                        P1Hd,
                                        P1Tl,
                                        Pfx2,
                                        A,
                                        Breg,
                                        al_nth(4, Ld1),
                                        al_nth(4, Ld2),
                                        Lim,
                                        Shk,
                                        Disp,
                                        Rsrc,
                                        Rdst,
                                        Rv,
                                        Iv,
                                        End,
                                        Cc,
                                        ExL,
                                        TailSt,
                                        Ks,
                                        ThrP,
                                        FastDm,
                                        CopyRdstP
                                    ]
                            end
                    end
            end
    end.

%% Find a qualifying FMA loop in `ir`, returning match tuple or nil.
% local
xa_be_x64_lcf_find(Xs, Bm, Cands, LtM, RefM, NoMvRetP, LvCtx) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false ->
            Ins = al_car(Xs),
            R1 = al_cdr(Xs),
            case (not ((al_car(Ins) =:= 0) andalso maps:is_key(al_nth(1, Ins), Bm))) of
                true -> xa_be_x64_lcf_find(R1, Bm, Cands, LtM, RefM, NoMvRetP, LvCtx);
                false ->
                    Hit = xa_be_x64_lcf_try_p0s(
                        xa_be_x64_lcf_scan_pfx0(R1, 16, RefM, 0, 0, nil, nil),
                        al_nth(1, Ins),
                        R1,
                        Cands,
                        LtM,
                        RefM,
                        NoMvRetP,
                        LvCtx
                    ),
                    case (not (Hit =:= nil orelse Hit =:= [])) of
                        true -> Hit;
                        false -> xa_be_x64_lcf_find(R1, Bm, Cands, LtM, RefM, NoMvRetP, LvCtx)
                    end
            end
    end.

%% Pick bijective prefix `.Llf_<len>_<fn>_<k>_` unused in `lt-m` and `ref-m`.
% local
% -spec xa_be_x64_lcf_fresh_pfx(string(), any(), any(), integer()) -> string().
xa_be_x64_lcf_fresh_pfx(Tag, LtM, RefM, K) ->
    Cand = (".Llf_" ++ Tag ++ "_" ++ al_str(K) ++ "_"),
    case (al_truthy(xa_be_x64_lc_pfx_used_p(maps:keys(LtM), Cand)) orelse
        al_truthy(xa_be_x64_lc_pfx_used_p(maps:keys(RefM), Cand))) of
        true -> xa_be_x64_lcf_fresh_pfx(Tag, LtM, RefM, al_wrap((K + 1)));
        false -> Cand
    end.

%% Public entry for R26-2: loop-carried repeated-index affine-FMA cache + 2x unrolled fast loop.
xa_be_x64_pp_lc_fma(Ir, NoMvRetP, LvCtx) ->
    case ((not al_truthy(xa_be_x64_lcf_has_mul_p(Ir))) orelse
        (not al_truthy(xa_be_x64_lc_has_ldst_p(Ir, nil, nil))) orelse
        al_truthy(xa_be_x64_pp_has_ind_or_60_p(Ir)) orelse
        (not al_truthy(xa_be_x64_pp_sld_last_nft_p(Ir, nil))) orelse
        al_truthy(xa_be_x64_pp_csf_frame_split_p(al_cdr(Ir), nil))) of
        true -> Ir;
        false ->
            Bm = xa_be_x64_pp_abl_scan(Ir, 0, #{}, #{}),
            case (al_len(Bm) =:= 0) of
                true -> Ir;
                false ->
                    RefM = xa_be_x64_collect_ref_lbls(Ir, #{}),
                    LtM = xa_be_x64_pp_dm120_lbl_map(Ir, #{}),
                    Ctx = xa_be_x64_pp_sld_lv_ctx(Ir, NoMvRetP, LvCtx),
                    case (Ctx =:= nil orelse Ctx =:= []) of
                        true -> Ir;
                        false ->
                            Cands = xa_append_fast([11, 10, 9, 8, 6, 2, 1, 0], xa_be_x64_lc_pro_saved(Ir, 20, nil)),
                            Hit = xa_be_x64_lcf_find(Ir, Bm, Cands, LtM, RefM, NoMvRetP, Ctx),
                            case (Hit =:= nil orelse Hit =:= []) of
                                true -> Ir;
                                false ->
                                    Lp = xa_be_x64_lcf_fresh_pfx(xa_be_x64_pp_fn_tag(Ir), LtM, RefM, 0),
                                    Stubs = xa_be_x64_lcf_build_stubs(Hit, Lp),
                                    xa_be_x64_lcf_rw_fn(
                                        Ir,
                                        al_nth(20, Hit),
                                        al_nth(22, Hit),
                                        al_nth(16, Hit),
                                        al_nth(17, Hit),
                                        al_nth(18, Hit),
                                        al_nth(19, Hit),
                                        (Lp ++ "seed"),
                                        nil,
                                        Stubs
                                    )
                            end
                    end
            end
    end.

%% Public entry for R25-5: loop-carried STLF register forwarding + zero-copy 4x fast-loop unroller.
xa_be_x64_pp_lc_stlf(Ir, NoMvRetP, LvCtx) ->
    case ((not al_truthy(xa_be_x64_lc_has_ldst_p(Ir, nil, nil))) orelse
        al_truthy(xa_be_x64_pp_has_ind_or_60_p(Ir)) orelse
        (not al_truthy(xa_be_x64_pp_sld_last_nft_p(Ir, nil))) orelse
        al_truthy(xa_be_x64_pp_csf_frame_split_p(al_cdr(Ir), nil))) of
        true -> Ir;
        false ->
            Bm = xa_be_x64_pp_abl_scan(Ir, 0, #{}, #{}),
            case (al_len(Bm) =:= 0) of
                true -> Ir;
                false ->
                    RefM = xa_be_x64_collect_ref_lbls(Ir, #{}),
                    case (not al_truthy(xa_be_x64_lc_any_pat_p(Ir, Bm, RefM))) of
                        true -> Ir;
                        false ->
                            LtM = xa_be_x64_pp_dm120_lbl_map(Ir, #{}),
                            Ctx = xa_be_x64_pp_sld_lv_ctx(Ir, NoMvRetP, LvCtx),
                            case (Ctx =:= nil orelse Ctx =:= []) of
                                true -> Ir;
                                false ->
                                    Cands = xa_append_fast([11, 9, 8, 6, 2, 1, 0, 10], xa_be_x64_lc_pro_saved(Ir, 20, nil)),
                                    Hit = xa_be_x64_lc_find(Ir, Bm, Cands, LtM, RefM, NoMvRetP, Ctx),
                                    case (Hit =:= nil orelse Hit =:= []) of
                                        true -> Ir;
                                        false ->
                                            Lp = xa_be_x64_lc_fresh_pfx(xa_be_x64_pp_fn_tag(Ir), LtM, RefM, 0),
                                            xa_be_x64_lc_rw_fn(
                                                Ir,
                                                al_nth(0, Hit),
                                                al_nth(1, Hit),
                                                al_nth(2, Hit),
                                                al_nth(3, Hit),
                                                al_nth(4, Hit),
                                                al_nth(5, Hit),
                                                al_nth(6, Hit),
                                                al_nth(7, Hit),
                                                Lp,
                                                nil,
                                                nil,
                                                -1,
                                                0,
                                                LtM,
                                                NoMvRetP,
                                                Ctx,
                                                nil,
                                                nil
                                            )
                                    end
                            end
                    end
            end
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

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

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

