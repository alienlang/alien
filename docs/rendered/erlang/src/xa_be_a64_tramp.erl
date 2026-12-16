% [Alien pure view (erlang) | 68 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_be_a64_ir_has_exact_op_p/2, xa_be_a64_ir_count_op_loop/3, xa_be_a64_neon_cat_irs/2, xa_be_a64_emit_export_c_tramp_lbl_opts_lse_out/7, xa_be_a64_emit_export_c_tramp_lbl_opts_lse/6, xa_be_a64_emit_export_c_tramp_lbl_opts/5, xa_be_a64_emit_export_c_tramp_lbl/4, xa_be_a64_emit_callback_tramps_loop/6, xa_be_a64_emit_callback_tramps_lse/5, xa_be_a64_emit_export_c_tramp/3, xa_be_a64_emit_lib_lifecycle_wrappers_opt/2, xa_be_a64_emit_lib_lifecycle_wrappers/1, xa_be_a64_emit_pthread_start_tramp/0, xa_be_a64_emit_darwin_main_sized/3, xa_be_a64_emit_darwin_main/2, xa_be_a64_emit_linux_c_main/2, xa_be_a64_compile_mod_par/6, xa_be_a64_compile_fns_packed_loop_sv/9, xa_be_a64_compile_fns_packed_loop_nhr/10, xa_be_a64_par_compile_packed_chunk/1, xa_be_a64_par_merge_packed_res/14, xa_be_a64_compile_mod_packed_par/6, xa_be_a64_compile_mod_packed_par_nhr/7, xa_be_a64_compile_full_rt_packed/5, xa_be_a64_ast_sv_builtin_p/1, xa_be_a64_ast_sv_push_cond/3, xa_be_a64_ast_sv_push_case/3, xa_be_a64_ast_sv_expr_loop/4, xa_be_a64_ast_sv_init/5, xa_be_a64_compute_ast_sv_lbls/3, xa_be_a64_split_fused_chunks_loop/13, xa_be_a64_dedup_refs_loop/3, xa_be_a64_par_fused_chunk_loop/17, xa_be_a64_par_fused_chunk/1, xa_be_a64_par_merge_fused_res/17, xa_be_a64_compile_mod_par_opts/7, xa_be_a64_compile_mod_full_opts/7, xa_be_a64_compile_mod_opts/5, xa_be_a64_outline_epilogues_pair/4, xa_be_a64_epi_isr_lbls/3, xa_be_a64_jit_boot_trap_patch/3]).

%% Selftest helper: check whether an AArch64 IR list contains an instruction matching an exact tuple.
xa_be_a64_ir_has_exact_op_p(Ir, Pat) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> nil;
        false -> case (al_car(Ir) =:= Pat) of
            true -> true;
            false -> xa_be_a64_ir_has_exact_op_p(al_cdr(Ir), Pat)
        end
    end.

%% Selftest helper: count occurrences of a given mnemonic in an AArch64 IR list.
xa_be_a64_ir_count_op_loop(Ir, Op, Acc) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> Acc;
        false -> case (al_pairp(al_car(Ir)) andalso (al_car(al_car(Ir)) =:= Op)) of
            true -> xa_be_a64_ir_count_op_loop(al_cdr(Ir), Op, al_wrap((Acc + 1)));
            false -> xa_be_a64_ir_count_op_loop(al_cdr(Ir), Op, Acc)
        end
    end.

%% Concatenate a module's per-function IR lists.
xa_be_a64_neon_cat_irs(Irs, Acc) ->
    case (Irs =:= nil orelse Irs =:= []) of
        true -> Acc;
        false -> xa_be_a64_neon_cat_irs(al_cdr(Irs), xa_append_fast(Acc, al_car(Irs)))
    end.

%% Emit an AArch64 C-ABI export trampoline with explicit lib-p, resolved AIR label, LSE toggle, and outlining toggle.
xa_be_a64_emit_export_c_tramp_lbl_opts_lse_out(ExportDecl, LibPfx, TgtDesc, AlienFnLbl, LibP, LseP, OutP) ->
    CSym = xa_ffi_exp_c_sym(ExportDecl),
    AlienFn = case is_list(AlienFnLbl) of
        true -> AlienFnLbl;
        false -> al_str(xa_ffi_exp_alien_fn(ExportDecl))
    end,
    Params = xa_ffi_exp_params(ExportDecl),
    RetTy = xa_ffi_exp_ret(ExportDecl),
    OnErr = xa_ffi_exp_on_error(ExportDecl),
    xa_be_a64_emit_c_tramp_core_lse_err_opt(
        CSym,
        AlienFn,
        Params,
        RetTy,
        LibP,
        TgtDesc,
        LseP,
        OnErr,
        OutP
    ).

%% Emit an AArch64 C-ABI export trampoline with explicit lib-p, resolved AIR function label, and LSE toggle.
xa_be_a64_emit_export_c_tramp_lbl_opts_lse(ExportDecl, LibPfx, TgtDesc, AlienFnLbl, LibP, LseP) ->
    xa_be_a64_emit_export_c_tramp_lbl_opts_lse_out(
        ExportDecl,
        LibPfx,
        TgtDesc,
        AlienFnLbl,
        LibP,
        LseP,
        nil
    ).

%% Emit an AArch64 C-ABI export trampoline with explicit lib-p mode and resolved AIR function label.
xa_be_a64_emit_export_c_tramp_lbl_opts(ExportDecl, LibPfx, TgtDesc, AlienFnLbl, LibP) ->
    LseP = ((not (TgtDesc =:= nil orelse TgtDesc =:= [])) andalso
        ((xa_tgt_os(TgtDesc) =:= "darwin") orelse (xa_tgt_os(TgtDesc) =:= "ios-sim"))),
    xa_be_a64_emit_export_c_tramp_lbl_opts_lse(ExportDecl, LibPfx, TgtDesc, AlienFnLbl, LibP, LseP).

%% Emit an AArch64 C-ABI export trampoline targeting resolved AIR label alien-fn-lbl (defaults to --lib mode).
xa_be_a64_emit_export_c_tramp_lbl(ExportDecl, LibPfx, TgtDesc, AlienFnLbl) ->
    xa_be_a64_emit_export_c_tramp_lbl_opts(ExportDecl, LibPfx, TgtDesc, AlienFnLbl, true).

%% Tail-recursively emit AArch64 internal-linkage C-ABI trampolines for static ffi-callback descriptors.
xa_be_a64_emit_callback_tramps_loop(Cbs, LibP, TgtDesc, FnLblMap, LseP, Acc) ->
    case (Cbs =:= nil orelse Cbs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Cb = al_car(Cbs),
            CbLbl = al_nth(0, Cb),
            Afn = al_nth(1, Cb),
            Params = al_nth(2, Cb),
            RetTy = al_nth(3, Cb),
            K = string:lowercase(al_str(Afn)),
            Hit = case (FnLblMap =:= nil orelse FnLblMap =:= []) of
                true -> nil;
                false -> xa_sb_get(K, FnLblMap)
            end,
            Flbl = case (Hit =:= nil orelse Hit =:= []) of
                true -> xa_be_a64_fn_lbl(K, FnLblMap);
                false -> al_car(al_cdr(Hit))
            end,
            Tir = xa_be_a64_emit_c_tramp_core_lse(CbLbl, Flbl, Params, RetTy, LibP, TgtDesc, LseP),
            xa_be_a64_emit_callback_tramps_loop(
                al_cdr(Cbs),
                LibP,
                TgtDesc,
                FnLblMap,
                LseP,
                xa_rev_prepend(Tir, Acc)
            )
    end.

%% Emit AArch64 static internal-linkage C-ABI callback trampolines with explicit LSE toggle.
xa_be_a64_emit_callback_tramps_lse(Cbs, LibP, TgtDesc, FnLblMap, LseP) ->
    xa_be_a64_emit_callback_tramps_loop(Cbs, LibP, TgtDesc, FnLblMap, LseP, nil).

%% Emit an AArch64 C-ABI export trampoline using the export-decl's alien-fn name directly.
xa_be_a64_emit_export_c_tramp(ExportDecl, LibPfx, TgtDesc) ->
    xa_be_a64_emit_export_c_tramp_lbl(
        ExportDecl,
        LibPfx,
        TgtDesc,
        al_str(xa_ffi_exp_alien_fn(ExportDecl))
    ).

%% Emit the 5 core C-ABI library lifecycle wrapper symbols (plus 13 R2 ext-bytes wrappers when `eb-p`) plus rt_lib_run_init_on_tc.
xa_be_a64_emit_lib_lifecycle_wrappers_opt(LibPfx, EbP) ->
    Pfx = case is_list(LibPfx) of
        true -> LibPfx;
        false -> ""
    end,
    SavedRegs = xa_append_fast([al_cons(29, 32), al_cons(30, 40)], xa_be_a64_tramp_reg_pairs(19, 28, 48, nil)),
    FrameSz = 128,
    A0 = [[lbl, "rt_lib_run_init_on_tc"]],
    A1 = begin
        _Th1 = A0,
        _Th2 = xa_be_a64_emit_add_off_onto(31, 31, al_wrap((0 - FrameSz)), 17, _Th1),
        _Th3 = xa_be_a64_tramp_save_regs(x, SavedRegs, _Th2),
        _Th4 = al_cons(['mov-rr', 28, 0], _Th3),
        _Th5 = xa_be_a64_emit_load_off_onto(x, 27, 28, 70016, 17, _Th4),
        _Th6 = xa_be_a64_emit_load_off_onto(x, 26, 28, 70024, 17, _Th5),
        _Th7 = al_cons([movz, 19, 7, 0], _Th6),
        _Th8 = al_cons([movz, 20, 7, 0], _Th7),
        _Th9 = al_cons([movz, 21, 7, 0], _Th8),
        _Th10 = al_cons([movz, 22, 7, 0], _Th9),
        _Th11 = xa_be_a64_emit_add_off_onto(29, 31, 16, 17, _Th10),
        _Th12 = al_cons(['str-x', 31, 29, 0], _Th11),
        _Th13 = al_cons(['stur-x', 31, 29, -8], _Th12),
        _Th14 = xa_be_a64_emit_store_off_onto(x, 29, 28, 344, 17, _Th13),
        _Th15 = al_cons(['add-i', 16, 31, 0], _Th14),
        _Th16 = xa_be_a64_emit_store_off_onto(x, 16, 28, 352, 17, _Th15),
        _Th17 = al_cons(['adr-lbl', 16, ".Lrt_a64_init_catch"], _Th16),
        _Th18 = xa_be_a64_emit_store_off_onto(x, 16, 28, 360, 17, _Th17),
        _Th19 = al_cons([movz, 16, 3, 0], _Th18),
        _Th20 = xa_be_a64_emit_store_off_onto(x, 16, 28, 320, 17, _Th19),
        _Th21 = al_cons([bl, "rt_lib_init_globals_on_tc"], _Th20),
        _Th22 = xa_be_a64_emit_store_off_onto(x, 27, 28, 70016, 17, _Th21),
        _Th23 = xa_be_a64_emit_store_off_onto(x, 26, 28, 70024, 17, _Th22),
        _Th24 = al_cons([movz, 0, 0, 0], _Th23),
        _Th25 = al_cons([b, ".Lrt_a64_init_done"], _Th24),
        _Th26 = al_cons([lbl, ".Lrt_a64_init_catch"], _Th25),
        _Th27 = al_cons([movz, 19, 7, 0], _Th26),
        _Th28 = al_cons([movz, 20, 7, 0], _Th27),
        _Th29 = al_cons([movz, 21, 7, 0], _Th28),
        _Th30 = al_cons([movz, 22, 7, 0], _Th29),
        _Th31 = xa_be_a64_emit_load_off_onto(x, 29, 28, 344, 17, _Th30),
        _Th32 = xa_be_a64_emit_load_off_onto(x, 16, 28, 352, 17, _Th31),
        _Th33 = al_cons(['add-i', 31, 16, 0], _Th32),
        _Th34 = al_cons([bl, "rt_ffi_set_last_err_val"], _Th33),
        _Th35 = al_cons([movz, 0, 0, 0], _Th34),
        _Th36 = al_cons([bl, "rt_ffi_cleanup_unwind"], _Th35),
        _Th37 = xa_be_a64_emit_store_off_onto(x, 27, 28, 70016, 17, _Th36),
        _Th38 = xa_be_a64_emit_store_off_onto(x, 26, 28, 70024, 17, _Th37),
        _Th39 = al_cons([movn, 0, 0, 0], _Th38),
        _Th40 = al_cons([lbl, ".Lrt_a64_init_done"], _Th39),
        _Th41 = xa_be_a64_tramp_load_regs(x, SavedRegs, _Th40),
        _Th42 = xa_be_a64_emit_add_off_onto(31, 31, FrameSz, 17, _Th41),
        al_cons([ret], _Th42)
    end,
    xa_append_fast(
        [
            [lbl, (Pfx ++ "alien_abi_version")],
            [movz, 0, 1, 0],
            [ret],
            [lbl, (Pfx ++ "alien_lib_init")],
            [b, "rt_lib_init"],
            [lbl, (Pfx ++ "alien_lib_thread_detach")],
            [b, "rt_lib_thread_detach"],
            [lbl, (Pfx ++ "alien_lib_thread_trim")],
            [b, "rt_lib_thread_trim"],
            [lbl, (Pfx ++ "alien_lib_shutdown")],
            [b, "rt_lib_shutdown"],
            [lbl, (Pfx ++ "alien_last_error")],
            [b, "rt_lib_last_error"]
        ],
        xa_append_fast(
            case al_truthy(EbP) of
                true ->
                    [
                        [lbl, (Pfx ++ "alien_ext_bytes_registry_init")],
                        [b, "rt_lib_ext_bytes_registry_init"],
                        [lbl, (Pfx ++ "alien_ext_bytes_bind_registry")],
                        [b, "rt_lib_ext_bytes_bind_registry"],
                        [lbl, (Pfx ++ "alien_ext_bytes_disable_host_reg")],
                        [b, "rt_lib_ext_bytes_disable_host_reg"],
                        [lbl, (Pfx ++ "alien_ext_bytes_set_va_cap")],
                        [b, "rt_lib_ext_bytes_set_va_cap"],
                        [lbl, (Pfx ++ "alien_ext_bytes_va_reserve")],
                        [b, "rt_lib_ext_bytes_va_reserve"],
                        [lbl, (Pfx ++ "alien_ext_bytes_va_release")],
                        [b, "rt_lib_ext_bytes_va_release"],
                        [lbl, (Pfx ++ "alien_ext_bytes_va_quarantine_raw")],
                        [b, "rt_lib_ext_bytes_va_quarantine_raw"],
                        [lbl, (Pfx ++ "alien_ext_bytes_register")],
                        [b, "rt_lib_ext_bytes_register"],
                        [lbl, (Pfx ++ "alien_ext_bytes_pin")],
                        [b, "rt_lib_ext_bytes_pin"],
                        [lbl, (Pfx ++ "alien_ext_bytes_unpin")],
                        [b, "rt_lib_ext_bytes_unpin"],
                        [lbl, (Pfx ++ "alien_ext_bytes_revoke")],
                        [b, "rt_lib_ext_bytes_revoke"],
                        [lbl, (Pfx ++ "alien_ext_bytes_force_revoke_tag")],
                        [b, "rt_lib_ext_bytes_force_revoke_tag"],
                        [lbl, (Pfx ++ "alien_ext_bytes_force_revoke_thread")],
                        [b, "rt_lib_ext_bytes_force_revoke_thread"]
                    ];
                false -> nil
            end,
            xa_append_fast(lists:reverse(A1), xa_be_a64_emit_run_trim_gc())
        )
    ).

%% Emit AArch64 internal `rt_lib_run_trim_gc_on_tc(x0=tc) -> 0/-1`: safely runs a major GC on an idle `--lib` TC.
% local
xa_be_a64_emit_run_trim_gc() ->
    Gprs = xa_append_fast([al_cons(29, 32), al_cons(30, 40)], xa_be_a64_tramp_reg_pairs(19, 28, 48, nil)),
    Fprs = xa_be_a64_tramp_reg_pairs(8, 15, 128, nil),
    FrameSz = 192,
    A = begin
        _Th1 = [[lbl, "rt_lib_run_trim_gc_on_tc"]],
        _Th2 = xa_be_a64_emit_add_off_onto(31, 31, al_wrap((0 - FrameSz)), 17, _Th1),
        _Th3 = xa_be_a64_tramp_save_regs(x, Gprs, _Th2),
        _Th4 = xa_be_a64_tramp_save_regs(d, Fprs, _Th3),
        _Th5 = al_cons(['mov-rr', 28, 0], _Th4),
        _Th6 = xa_be_a64_emit_load_off_onto(x, 27, 28, 70016, 17, _Th5),
        _Th7 = xa_be_a64_emit_load_off_onto(x, 26, 28, 70024, 17, _Th6),
        _Th8 = al_cons([movz, 19, 7, 0], _Th7),
        _Th9 = al_cons([movz, 20, 7, 0], _Th8),
        _Th10 = al_cons([movz, 21, 7, 0], _Th9),
        _Th11 = al_cons([movz, 22, 7, 0], _Th10),
        _Th12 = xa_be_a64_emit_add_off_onto(29, 31, 16, 17, _Th11),
        _Th13 = al_cons(['str-x', 31, 29, 0], _Th12),
        _Th14 = al_cons(['stur-x', 31, 29, -8], _Th13),
        _Th15 = al_cons(['str-x', 31, 28, 200], _Th14),
        _Th16 = al_cons(['str-x', 31, 28, 224], _Th15),
        _Th17 = al_cons(['str-x', 31, 28, 208], _Th16),
        _Th18 = xa_be_a64_emit_store_off_onto(x, 31, 28, 63392, 17, _Th17),
        _Th19 = xa_be_a64_emit_store_off_onto(x, 29, 28, 344, 17, _Th18),
        _Th20 = al_cons(['add-i', 16, 31, 0], _Th19),
        _Th21 = xa_be_a64_emit_store_off_onto(x, 16, 28, 352, 17, _Th20),
        _Th22 = al_cons(['adr-lbl', 16, ".Lrt_a64_tgc_catch"], _Th21),
        _Th23 = xa_be_a64_emit_store_off_onto(x, 16, 28, 360, 17, _Th22),
        _Th24 = al_cons([movz, 16, 3, 0], _Th23),
        _Th25 = xa_be_a64_emit_store_off_onto(x, 16, 28, 320, 17, _Th24),
        _Th26 = al_cons([movz, 16, 1, 0], _Th25),
        _Th27 = xa_be_a64_emit_store_off_onto(x, 16, 28, 70040, 17, _Th26),
        _Th28 = al_cons([bl, "rt_lib_trim_gc_body"], _Th27),
        _Th29 = xa_be_a64_emit_store_off_onto(x, 27, 28, 70016, 17, _Th28),
        _Th30 = xa_be_a64_emit_store_off_onto(x, 26, 28, 70024, 17, _Th29),
        _Th31 = al_cons(['str-x', 31, 28, 200], _Th30),
        _Th32 = al_cons(['str-x', 31, 28, 224], _Th31),
        _Th33 = al_cons(['str-x', 31, 28, 208], _Th32),
        _Th34 = xa_be_a64_emit_store_off_onto(x, 31, 28, 70040, 17, _Th33),
        _Th35 = al_cons([movz, 0, 0, 0], _Th34),
        _Th36 = al_cons([b, ".Lrt_a64_tgc_done"], _Th35),
        _Th37 = al_cons([lbl, ".Lrt_a64_tgc_catch"], _Th36),
        _Th38 = al_cons([movz, 19, 7, 0], _Th37),
        _Th39 = al_cons([movz, 20, 7, 0], _Th38),
        _Th40 = al_cons([movz, 21, 7, 0], _Th39),
        _Th41 = al_cons([movz, 22, 7, 0], _Th40),
        _Th42 = xa_be_a64_emit_load_off_onto(x, 29, 28, 344, 17, _Th41),
        _Th43 = xa_be_a64_emit_load_off_onto(x, 16, 28, 352, 17, _Th42),
        _Th44 = al_cons(['add-i', 31, 16, 0], _Th43),
        _Th45 = al_cons([bl, "rt_ffi_set_last_err_val"], _Th44),
        _Th46 = xa_be_a64_emit_load_off_onto(x, 16, 28, 73808, 17, _Th45),
        _Th47 = xa_be_a64_emit_store_off_onto(x, 16, 28, 504, 17, _Th46),
        _Th48 = al_cons(['str-x', 31, 28, 208], _Th47),
        _Th49 = xa_be_a64_emit_store_off_onto(x, 31, 28, 63392, 17, _Th48),
        _Th50 = al_cons(['str-x', 31, 28, 200], _Th49),
        _Th51 = al_cons(['str-x', 31, 28, 224], _Th50),
        _Th52 = al_cons([movz, 16, 3, 0], _Th51),
        _Th53 = xa_be_a64_emit_store_off_onto(x, 16, 28, 320, 17, _Th52),
        _Th54 = xa_be_a64_emit_store_off_onto(x, 27, 28, 70016, 17, _Th53),
        _Th55 = xa_be_a64_emit_store_off_onto(x, 26, 28, 70024, 17, _Th54),
        _Th56 = xa_be_a64_emit_store_off_onto(x, 31, 28, 70040, 17, _Th55),
        _Th57 = al_cons([movn, 0, 0, 0], _Th56),
        _Th58 = al_cons([lbl, ".Lrt_a64_tgc_done"], _Th57),
        _Th59 = xa_be_a64_tramp_load_regs(d, Fprs, _Th58),
        _Th60 = xa_be_a64_tramp_load_regs(x, Gprs, _Th59),
        _Th61 = xa_be_a64_emit_add_off_onto(31, 31, FrameSz, 17, _Th60),
        al_cons([ret], _Th61)
    end,
    lists:reverse(A).

%% Compatibility wrapper emitting all 18 AArch64 `--lib` lifecycle wrappers (5 core + 13 ext-bytes).
xa_be_a64_emit_lib_lifecycle_wrappers(LibPfx) ->
    xa_be_a64_emit_lib_lifecycle_wrappers_opt(LibPfx, true).

%% Emit the C-ABI `rt_thr_pthread_start(desc)` start routine for Linux --lib/.o runtime threads created with
%% pthread_create: desc is the {entry, arg, tc, 0} block from rt_pal_spawn_thread. Saves x19..x30 and d8..d15, installs
%% x28 = tc (TPIDR_EL0 stays glibc's thread pointer), loads hp/hl, defaults the stack guard, scrubs the root registers,
%% runs entry(arg) with x29 = 0, restores, and returns NULL so the thread exits through glibc and stays joinable.
xa_be_a64_emit_pthread_start_tramp() ->
    Gprs = xa_append_fast([al_cons(29, 0), al_cons(30, 8)], xa_be_a64_tramp_reg_pairs(19, 28, 16, nil)),
    Fprs = xa_be_a64_tramp_reg_pairs(8, 15, 96, nil),
    A0 = [[lbl, "rt_thr_pthread_start"]],
    A1 = begin
        _Th1 = A0,
        _Th2 = xa_be_a64_emit_add_off_onto(31, 31, -176, 17, _Th1),
        _Th3 = xa_be_a64_tramp_save_regs(x, Gprs, _Th2),
        _Th4 = xa_be_a64_tramp_save_regs(d, Fprs, _Th3),
        _Th5 = al_cons(['str-x', 0, 31, 160], _Th4),
        _Th6 = al_cons(['ldr-x', 28, 0, 16], _Th5),
        _Th7 = al_cons(['str-x', 28, 28, 0], _Th6),
        _Th8 = al_cons(['ldr-x', 27, 28, 16], _Th7),
        _Th9 = al_cons(['ldr-x', 26, 28, 24], _Th8),
        _Th10 = al_cons(['ldr-x', 16, 28, 504], _Th9),
        _Th11 = al_cons(['cmp-i', 16, 0], _Th10),
        _Th12 = al_cons([bcond, "ne", ".La_thr_start_sg_ok"], _Th11),
        _Th13 = al_cons(['sub-i12', 16, 31, 64], _Th12),
        _Th14 = al_cons(['str-x', 16, 28, 504], _Th13),
        _Th15 = al_cons([lbl, ".La_thr_start_sg_ok"], _Th14),
        _Th16 = al_cons(['ldr-x', 9, 0, 0], _Th15),
        _Th17 = al_cons(['ldr-x', 0, 0, 8], _Th16),
        _Th18 = al_cons([movz, 29, 0, 0], _Th17),
        _Th19 = al_cons([movz, 19, 7, 0], _Th18),
        _Th20 = al_cons([movz, 20, 7, 0], _Th19),
        _Th21 = al_cons([movz, 21, 7, 0], _Th20),
        _Th22 = al_cons([movz, 22, 7, 0], _Th21),
        _Th23 = al_cons([blr, 9], _Th22),
        _Th24 = xa_be_a64_tramp_load_regs(d, Fprs, _Th23),
        _Th25 = xa_be_a64_tramp_load_regs(x, Gprs, _Th24),
        _Th26 = xa_be_a64_emit_add_off_onto(31, 31, 176, 17, _Th25),
        _Th27 = al_cons([movz, 0, 0, 0], _Th26),
        al_cons([ret], _Th27)
    end,
    lists:reverse(A1).

%% Emit the Darwin standalone C-ABI `_main(argc, argv)` entrypoint using public libSystem APIs (zero `svc`, x18 preserved).
xa_be_a64_emit_darwin_main_sized(EntryFnLbl, TgtDesc, NurseryBytes) ->
    _Chk = case ((not (TgtDesc =:= nil orelse TgtDesc =:= [])) andalso al_truthy(xa_tgt_darwin_p(TgtDesc))) of
        true -> true;
        false -> error("xa-be-a64-emit-darwin-main requires aarch64-apple-darwin target")
    end,
    SavedRegs = xa_append_fast([al_cons(29, 32), al_cons(30, 40)], xa_be_a64_tramp_reg_pairs(19, 28, 48, nil)),
    FrameSz = 128,
    FailLbl = ".Ldarwin_main_fail",
    DoneLbl = ".Ldarwin_main_done",
    A0 = [[lbl, "main"]],
    A1 = begin
        _Th1 = A0,
        _Th2 = xa_be_a64_emit_add_off_onto(31, 31, al_wrap((0 - FrameSz)), 17, _Th1),
        _Th3 = xa_be_a64_tramp_save_regs(x, SavedRegs, _Th2),
        _Th4 = al_cons(['mov-rr', 19, 0], _Th3),
        al_cons(['mov-rr', 20, 1], _Th4)
    end,
    A2 = begin
        _Th1_1 = A1,
        _Th2_1 = al_cons([bl, "rt_pal_futex_table_init"], _Th1_1),
        _Th3_1 = al_cons(['cmp-i', 0, 0], _Th2_1),
        al_cons([bcond, "lt", FailLbl], _Th3_1)
    end,
    A3 = begin
        _Th1_2 = A2,
        _Th2_2 = al_cons([movz, 0, 0, 0], _Th1_2),
        _Th3_2 = xa_be_a64_emit_imm64_onto(1, 131072, _Th2_2),
        _Th4_1 = al_cons([movz, 2, 3, 0], _Th3_2),
        _Th5 = al_cons([movz, 3, 4098, 0], _Th4_1),
        _Th6 = al_cons([movn, 4, 0, 0], _Th5),
        _Th7 = al_cons([movz, 5, 0, 0], _Th6),
        _Th8 = al_cons([bl, "mmap"], _Th7),
        _Th9 = al_cons(['cmn-i', 0, 1], _Th8),
        _Th10 = al_cons([bcond, "eq", FailLbl], _Th9),
        _Th11 = al_cons(['mov-rr', 28, 0], _Th10),
        al_cons(['str-x', 28, 28, 0], _Th11)
    end,
    A4 = begin
        _Th1_3 = A3,
        _Th2_3 = al_cons([bl, "pthread_self"], _Th1_3),
        _Th3_3 = al_cons(['mov-rr', 21, 0], _Th2_3),
        _Th4_2 = al_cons(['mov-rr', 0, 21], _Th3_3),
        _Th5_1 = al_cons([bl, "pthread_get_stackaddr_np"], _Th4_2),
        _Th6_1 = al_cons(['mov-rr', 22, 0], _Th5_1),
        _Th7_1 = al_cons(['mov-rr', 0, 21], _Th6_1),
        _Th8_1 = al_cons([bl, "pthread_get_stacksize_np"], _Th7_1),
        _Th9_1 = al_cons(['sub-r', 22, 22, 0], _Th8_1),
        _Th10_1 = xa_be_a64_emit_add_off_onto(22, 22, 65536, 17, _Th9_1),
        xa_be_a64_emit_store_off_onto(x, 22, 28, 504, 17, _Th10_1)
    end,
    A5 = begin
        _Th1_4 = A4,
        _Th2_4 = al_cons(['mov-rr', 0, 19], _Th1_4),
        _Th3_4 = al_cons(['mov-rr', 1, 20], _Th2_4),
        _Th4_3 = xa_be_a64_emit_imm64_onto(2, NurseryBytes, _Th3_4),
        _Th5_2 = al_cons([bl, "rt_init_main_tc"], _Th4_3),
        _Th6_2 = xa_be_a64_emit_load_off_onto(x, 27, 28, 70016, 17, _Th5_2),
        _Th7_2 = xa_be_a64_emit_load_off_onto(x, 26, 28, 70024, 17, _Th6_2),
        _Th8_2 = al_cons([movz, 19, 7, 0], _Th7_2),
        _Th9_2 = al_cons([movz, 20, 7, 0], _Th8_2),
        _Th10_2 = al_cons([movz, 21, 7, 0], _Th9_2),
        _Th11_1 = al_cons([movz, 22, 7, 0], _Th10_2),
        _Th12 = xa_be_a64_emit_add_off_onto(29, 31, 16, 17, _Th11_1),
        _Th13 = al_cons(['str-x', 31, 29, 0], _Th12),
        _Th14 = al_cons(['stur-x', 31, 29, -8], _Th13),
        _Th15 = al_cons([bl, "rt_sigaction_ign_pipe"], _Th14),
        _Th16 = al_cons([bl, "xa_init_program"], _Th15),
        al_cons([bl, "rt_freeze_const_globals"], _Th16)
    end,
    A5b = case (is_list(EntryFnLbl) andalso (al_len(EntryFnLbl) > 0)) of
        true -> al_cons([bl, EntryFnLbl], A5);
        false -> al_cons([movz, 0, 0, 0], A5)
    end,
    A5c = begin
        _Th1_5 = A5b,
        _Th2_5 = al_cons(['tst-bm', 0, 0, 2], _Th1_5),
        _Th3_5 = al_cons([sbfm, 16, 0, 3, 63], _Th2_5),
        _Th4_4 = al_cons([movz, 17, 0, 0], _Th3_5),
        _Th5_3 = al_cons([csel, 0, 16, 17, "eq"], _Th4_4),
        al_cons([b, DoneLbl], _Th5_3)
    end,
    A6 = begin
        _Th1_6 = A5c,
        _Th2_6 = al_cons([lbl, FailLbl], _Th1_6),
        _Th3_6 = al_cons([movz, 0, 1, 0], _Th2_6),
        _Th4_5 = al_cons([lbl, DoneLbl], _Th3_6),
        _Th5_4 = xa_be_a64_tramp_load_regs(x, SavedRegs, _Th4_5),
        _Th6_3 = xa_be_a64_emit_add_off_onto(31, 31, FrameSz, 17, _Th5_4),
        al_cons([ret], _Th6_3)
    end,
    lists:reverse(A6).

%% Preserve the default nursery size for callers that emit a Darwin entrypoint directly.
xa_be_a64_emit_darwin_main(EntryFnLbl, TgtDesc) ->
    xa_be_a64_emit_darwin_main_sized(EntryFnLbl, TgtDesc, 4194304).

%% Emit C-ABI main(argc, argv) wrapper for aarch64-linux --out-obj standalone (non---lib) executables.
xa_be_a64_emit_linux_c_main(EntryFnLbl, NurseryBytes) ->
    SavedRegs = xa_append_fast([al_cons(29, 32), al_cons(30, 40)], xa_be_a64_tramp_reg_pairs(19, 28, 48, nil)),
    FrameSz = 128,
    FailLbl = ".La64_cmain_fail",
    DoneLbl = ".La64_cmain_done",
    A0 = [[lbl, "main"]],
    A1 = begin
        _Th1 = A0,
        _Th2 = xa_be_a64_emit_add_off_onto(31, 31, al_wrap((0 - FrameSz)), 17, _Th1),
        _Th3 = xa_be_a64_tramp_save_regs(x, SavedRegs, _Th2),
        _Th4 = al_cons(['mov-rr', 19, 0], _Th3),
        _Th5 = al_cons(['mov-rr', 20, 1], _Th4),
        _Th6 = al_cons(['mov-rr', 0, 2], _Th5),
        _Th7 = al_cons([bl, "a64_detect_cpu_features"], _Th6),
        _Th8 = xa_be_a64_emit_imm64_onto(0, 131072, _Th7),
        _Th9 = al_cons([bl, "rt_pal_mmap_anon_raw"], _Th8),
        _Th10 = al_cons(['cmp-i', 0, 0], _Th9),
        _Th11 = al_cons([bcond, "le", FailLbl], _Th10),
        _Th12 = al_cons(['mov-rr', 28, 0], _Th11),
        _Th13 = al_cons(['str-x', 28, 28, 0], _Th12),
        _Th14 = al_cons([bl, "rt_pal_stack_limit_raw"], _Th13),
        _Th15 = xa_be_a64_emit_store_off_onto(x, 0, 28, 504, 17, _Th14),
        _Th16 = al_cons(['mov-rr', 0, 19], _Th15),
        _Th17 = al_cons(['mov-rr', 1, 20], _Th16),
        _Th18 = xa_be_a64_emit_imm64_onto(2, NurseryBytes, _Th17),
        _Th19 = al_cons([bl, "rt_init_main_tc"], _Th18),
        _Th20 = xa_be_a64_emit_load_off_onto(x, 27, 28, 70016, 17, _Th19),
        _Th21 = xa_be_a64_emit_load_off_onto(x, 26, 28, 70024, 17, _Th20),
        _Th22 = al_cons([movz, 19, 7, 0], _Th21),
        _Th23 = al_cons([movz, 20, 7, 0], _Th22),
        _Th24 = al_cons([movz, 21, 7, 0], _Th23),
        _Th25 = al_cons([movz, 22, 7, 0], _Th24),
        _Th26 = xa_be_a64_emit_add_off_onto(29, 31, 16, 17, _Th25),
        _Th27 = al_cons(['str-x', 31, 29, 0], _Th26),
        _Th28 = al_cons(['stur-x', 31, 29, -8], _Th27),
        _Th29 = al_cons([bl, "xa_init_program"], _Th28),
        al_cons([bl, "rt_freeze_const_globals"], _Th29)
    end,
    A2 = case (is_list(EntryFnLbl) andalso (al_len(EntryFnLbl) > 0)) of
        true -> al_cons([bl, EntryFnLbl], A1);
        false -> al_cons([movz, 0, 0, 0], A1)
    end,
    A3 = begin
        _Th1_1 = A2,
        _Th2_1 = al_cons(['tst-bm', 0, 0, 2], _Th1_1),
        _Th3_1 = al_cons([sbfm, 16, 0, 3, 63], _Th2_1),
        _Th4_1 = al_cons([movz, 17, 0, 0], _Th3_1),
        _Th5_1 = al_cons([csel, 0, 16, 17, "eq"], _Th4_1),
        _Th6_1 = al_cons([b, DoneLbl], _Th5_1),
        _Th7_1 = al_cons([lbl, FailLbl], _Th6_1),
        _Th8_1 = al_cons([movz, 0, 1, 0], _Th7_1),
        _Th9_1 = al_cons([lbl, DoneLbl], _Th8_1),
        _Th10_1 = xa_be_a64_tramp_load_regs(x, SavedRegs, _Th9_1),
        _Th11_1 = xa_be_a64_emit_add_off_onto(31, 31, FrameSz, 17, _Th10_1),
        al_cons([ret], _Th11_1)
    end,
    lists:reverse(A3).

%% Compile AIR-L functions on 8 `pmap-vec` workers when `nfuncs >= 32` (quote labels pre-registered), else sequentially.
xa_be_a64_compile_mod_par(Funcs, FnLblMap, DataMap, Cmod0, FastRaP, CheckP) ->
    Nfuncs = xa_list_len(Funcs),
    Cmod = case (Nfuncs < 32) of
        true -> Cmod0;
        false -> xa_cmod_prereg_quote_dm(DataMap, Cmod0)
    end,
    case (Nfuncs < 32) of
        true -> xa_be_a64_compile_mod_loop_opts(Funcs, FnLblMap, DataMap, Cmod, FastRaP, CheckP, nil);
        false ->
            Nworkers = 8,
            Q = al_div(Nfuncs, Nworkers),
            R = al_mod(Nfuncs, Nworkers),
            Id0 = xa_cmod_xcmid(Cmod),
            IdStep = 10000000,
            Tasks = xa_be_a64_par_split_tasks(
                Funcs,
                0,
                Nworkers,
                Q,
                R,
                Id0,
                IdStep,
                Cmod,
                FnLblMap,
                DataMap,
                FastRaP,
                CheckP,
                nil
            ),
            ResVec = pmap_vec('xa-be-a64-par-compile-chunk', Tasks),
            NewId = (Id0 + ((Nworkers + 1) * IdStep)),
            xa_be_a64_par_merge_res(
                ResVec,
                0,
                Nworkers,
                Cmod,
                NewId,
                nil,
                xa_cmod_xcmsyms(Cmod),
                xa_cmod_xcmsymord(Cmod),
                xa_cmod_xcmstrs(Cmod),
                xa_cmod_xcmstrord(Cmod),
                xa_cmod_xcmbigs(Cmod),
                xa_cmod_xcmbigord(Cmod),
                xa_cmod_xcmquos(Cmod),
                xa_cmod_xcmdata(Cmod)
            )
    end.

%% Compile and immediately stream-assemble functions into one packed `i64-vec` code chunk using optional module `sv-m`.
xa_be_a64_compile_fns_packed_loop_sv(Funcs, FnLblMap, DataMap, Cmod, FastRaP, CheckP, Target, Sst, SvM) ->
    xa_be_a64_compile_fns_packed_loop_nhr(
        Funcs,
        FnLblMap,
        DataMap,
        Cmod,
        FastRaP,
        CheckP,
        Target,
        Sst,
        SvM,
        nil
    ).

%% `xa-be-a64-compile-fns-packed-loop-sv` threading no-heap-regs facts `nhr` (see `xa-be-a64-nhr-resolve`).
xa_be_a64_compile_fns_packed_loop_nhr(Funcs, FnLblMap, DataMap, Cmod, FastRaP, CheckP, Target, Sst, SvM, Nhr) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true -> xa_air_ok([xa_be_a64_stream_finish_chunk(Sst), Cmod]);
        false ->
            Res = xa_be_a64_compile_fn_with_tgt_sv_nhr(
                al_car(Funcs),
                FnLblMap,
                DataMap,
                Cmod,
                FastRaP,
                CheckP,
                Target,
                SvM,
                Nhr
            ),
            case al_truthy(xa_air_err_p(Res)) of
                true -> Res;
                false ->
                    Payload = al_cdr(Res),
                    Cmod1 = al_nth(1, Payload),
                    FnIr = xa_be_a64_qs_guard_fn_ir(al_nth(0, Payload), Cmod1, Cmod),
                    Sst1 = xa_be_a64_stream_add_fn_ir(FnIr, 0, Sst),
                    xa_be_a64_compile_fns_packed_loop_nhr(
                        al_cdr(Funcs),
                        FnLblMap,
                        DataMap,
                        Cmod1,
                        FastRaP,
                        CheckP,
                        Target,
                        Sst1,
                        SvM,
                        Nhr
                    )
            end
    end.

%% Stream a list of AArch64 function IRs into packed stream `sst`.
% local
xa_be_a64_stream_irs_loop(Irs, Sst) ->
    case (Irs =:= nil orelse Irs =:= []) of
        true -> Sst;
        false -> xa_be_a64_stream_irs_loop(al_cdr(Irs), xa_be_a64_stream_add_fn_ir(al_car(Irs), 0, Sst))
    end.

%% Compile `funcs` to IRs under `-Os` (collecting ISR labels), outline repeated epilogues, and stream into `sst`.
% local
xa_be_a64_compile_fns_os_ir_loop(Funcs, FnLblMap, DataMap, Cmod, FastRaP, CheckP, Target, SvM, Nhr, IrsAcc, IsrM) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true -> xa_air_ok([lists:reverse(IrsAcc), Cmod, IsrM]);
        false ->
            Fn = al_car(Funcs),
            Res = xa_be_a64_compile_fn_with_tgt_sv_nhr(Fn, FnLblMap, DataMap, Cmod, FastRaP, CheckP, Target, SvM, Nhr),
            case al_truthy(xa_air_err_p(Res)) of
                true -> Res;
                false ->
                    Pl = al_cdr(Res),
                    Cmod1 = al_nth(1, Pl),
                    FnIr = xa_be_a64_qs_guard_fn_ir(al_nth(0, Pl), Cmod1, Cmod),
                    Isr1 = case al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(Fn), "isr")) of
                        true -> al_put(IsrM, xa_be_a64_fn_lbl(xa_air_fn_name(Fn), FnLblMap), true);
                        false -> IsrM
                    end,
                    xa_be_a64_compile_fns_os_ir_loop(
                        al_cdr(Funcs),
                        FnLblMap,
                        DataMap,
                        Cmod1,
                        FastRaP,
                        CheckP,
                        Target,
                        SvM,
                        Nhr,
                        al_cons(FnIr, IrsAcc),
                        Isr1
                    )
            end
    end.

%% Worker entry point compiling and stream-assembling a chunk of functions into a packed code chunk.
xa_be_a64_par_compile_packed_chunk(Task) ->
    BaseId = al_nth(0, Task),
    ChunkFuncs = al_nth(1, Task),
    Cmod = al_nth(2, Task),
    FnLblMap = al_nth(3, Task),
    DataMap = al_nth(4, Task),
    FastRaP = al_nth(5, Task),
    CheckP = al_nth(6, Task),
    SvM = case (xa_list_len(Task) > 7) of
        true -> al_nth(7, Task);
        false -> nil
    end,
    Nhr = case (xa_list_len(Task) > 8) of
        true -> al_nth(8, Task);
        false -> nil
    end,
    M0 = xa_be_a64_cmod_chunk_init(Cmod, BaseId),
    case (al_truthy(xa_cmod_opt_size_p(M0)) andalso
        al_null(xa_cmod_xcmdbg(M0)) andalso
        (is_list(ChunkFuncs) andalso ChunkFuncs =/= []) andalso
        al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(al_car(ChunkFuncs)), "opt-size"))) of
        true ->
            R = xa_be_a64_compile_fns_os_ir_loop(
                ChunkFuncs,
                FnLblMap,
                DataMap,
                M0,
                FastRaP,
                CheckP,
                xa_air_ra_target_a64(),
                SvM,
                Nhr,
                nil,
                #{}
            ),
            case al_truthy(xa_air_err_p(R)) of
                true -> R;
                false ->
                    Pl = al_cdr(R),
                    Pfx = ("__xa_a64_epi_w" ++ (al_str(BaseId) ++ "_")),
                    Ep = xa_be_a64_outline_epilogues_pair(al_nth(0, Pl), nil, al_nth(2, Pl), Pfx),
                    Sst1 = xa_be_a64_stream_irs_loop(al_nth(0, Ep), xa_be_a64_stream_new(0, nil)),
                    Sst2 = case al_null(al_nth(2, Ep)) of
                        true -> Sst1;
                        false -> xa_be_a64_stream_add_fn_ir(al_nth(2, Ep), 0, Sst1)
                    end,
                    xa_air_ok([xa_be_a64_stream_finish_chunk(Sst2), al_nth(1, Pl)])
            end;
        false ->
            xa_be_a64_compile_fns_packed_loop_nhr(
                ChunkFuncs,
                FnLblMap,
                DataMap,
                M0,
                FastRaP,
                CheckP,
                xa_air_ra_target_a64(),
                xa_be_a64_stream_new(0, nil),
                SvM,
                Nhr
            )
    end.

%% Merge parallel-assembled packed code chunks and intern tables in deterministic worker order.
xa_be_a64_par_merge_packed_res(ResVec, Idx, Nchunks, Cmod, NewId, ChunksRev, Syms, Symord, Strs, Strord, Bigs, Bigord, Quos, Data) ->
    case (Idx >= Nchunks) of
        true ->
            xa_air_ok(
                [
                    lists:reverse(ChunksRev),
                    xa_be_a64_cmod_merge_final(Cmod, NewId, Syms, Symord, Strs, Strord, Bigs, Bigord, Quos, Data)
                ]
            );
        false ->
            Cr = al_at(ResVec, Idx),
            case al_truthy(xa_air_err_p(Cr)) of
                true -> Cr;
                false ->
                    Pl = al_cdr(Cr),
                    Ch = al_nth(0, Pl),
                    Cm = al_nth(1, Pl),
                    Csymord = xa_cmod_xcmsymord(Cm),
                    Cstrord = xa_cmod_xcmstrord(Cm),
                    Cbigord = xa_cmod_xcmbigord(Cm),
                    Cquos = xa_cmod_xcmquos(Cm),
                    Cdata = xa_cmod_xcmdata(Cm),
                    xa_be_a64_par_merge_packed_res(
                        ResVec,
                        al_wrap((Idx + 1)),
                        Nchunks,
                        xa_dws_merge_dbg_cm(Cmod, Cm),
                        NewId,
                        al_cons(Ch, ChunksRev),
                        xa_be_a64_par_merge_intern(Csymord, Syms),
                        xa_append_fast(Csymord, Symord),
                        xa_be_a64_par_merge_intern(Cstrord, Strs),
                        xa_append_fast(Cstrord, Strord),
                        xa_be_a64_par_merge_intern(Cbigord, Bigs),
                        xa_append_fast(Cbigord, Bigord),
                        xa_append_fast(Cquos, Quos),
                        xa_append_fast(Cdata, Data)
                    )
            end
    end.

%% Compile and stream-assemble a module into packed code chunks using 8 parallel workers for `nfuncs >= 32`.
xa_be_a64_compile_mod_packed_par(Funcs, FnLblMap, DataMap, Cmod, FastRaP, CheckP) ->
    xa_be_a64_compile_mod_packed_par_nhr(Funcs, FnLblMap, DataMap, Cmod, FastRaP, CheckP, nil).

%% `xa-be-a64-compile-mod-packed-par` with no-heap-regs facts `nhr` (nil for runtime modules, a module map for user code).
xa_be_a64_compile_mod_packed_par_nhr(Funcs, FnLblMap, DataMap, Cmod, FastRaP, CheckP, Nhr) ->
    Nfuncs = xa_list_len(Funcs),
    SvM = xa_be_a64_compute_sv_lbls(Funcs, FnLblMap),
    case ((Nfuncs < 32) orelse (not al_null(xa_cmod_sandbox_p(Cmod)))) of
        true ->
            R = case (al_truthy(xa_cmod_opt_size_p(Cmod)) andalso
                al_null(xa_cmod_xcmdbg(Cmod)) andalso
                (is_list(Funcs) andalso Funcs =/= []) andalso
                al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(al_car(Funcs)), "opt-size"))) of
                true ->
                    R0 = xa_be_a64_compile_fns_os_ir_loop(
                        Funcs,
                        FnLblMap,
                        DataMap,
                        Cmod,
                        FastRaP,
                        CheckP,
                        xa_air_ra_target_a64(),
                        SvM,
                        Nhr,
                        nil,
                        #{}
                    ),
                    case al_truthy(xa_air_err_p(R0)) of
                        true -> R0;
                        false ->
                            Pl = al_cdr(R0),
                            Pfx = ("__xa_a64_epi_" ++ (xa_be_a64_fn_lbl(xa_air_fn_name(al_car(Funcs)), FnLblMap) ++ "_")),
                            Ep = xa_be_a64_outline_epilogues_pair(al_nth(0, Pl), nil, al_nth(2, Pl), Pfx),
                            Sst1 = xa_be_a64_stream_irs_loop(al_nth(0, Ep), xa_be_a64_stream_new(0, nil)),
                            Sst2 = case al_null(al_nth(2, Ep)) of
                                true -> Sst1;
                                false -> xa_be_a64_stream_add_fn_ir(al_nth(2, Ep), 0, Sst1)
                            end,
                            xa_air_ok([xa_be_a64_stream_finish_chunk(Sst2), al_nth(1, Pl)])
                    end;
                false ->
                    xa_be_a64_compile_fns_packed_loop_nhr(
                        Funcs,
                        FnLblMap,
                        DataMap,
                        Cmod,
                        FastRaP,
                        CheckP,
                        xa_air_ra_target_a64(),
                        xa_be_a64_stream_new(0, nil),
                        SvM,
                        Nhr
                    )
            end,
            case al_truthy(xa_air_err_p(R)) of
                true -> R;
                false -> xa_air_ok([[al_nth(0, al_cdr(R))], al_nth(1, al_cdr(R))])
            end;
        false ->
            Nworkers = 8,
            Q = al_div(Nfuncs, Nworkers),
            R_1 = al_mod(Nfuncs, Nworkers),
            Id0 = xa_cmod_xcmid(Cmod),
            IdStep = 10000000,
            Tasks = xa_be_a64_par_tasks_add_nhr(
                xa_be_a64_par_split_tasks_sv(
                    Funcs,
                    0,
                    Nworkers,
                    Q,
                    R_1,
                    Id0,
                    IdStep,
                    Cmod,
                    FnLblMap,
                    DataMap,
                    FastRaP,
                    CheckP,
                    SvM,
                    nil
                ),
                0,
                Nworkers,
                Nhr
            ),
            ResVec = pmap_vec(fun xa_be_a64_par_compile_packed_chunk/1, Tasks),
            NewId = (Id0 + ((Nworkers + 1) * IdStep)),
            xa_be_a64_par_merge_packed_res(
                ResVec,
                0,
                Nworkers,
                Cmod,
                NewId,
                nil,
                xa_cmod_xcmsyms(Cmod),
                xa_cmod_xcmsymord(Cmod),
                xa_cmod_xcmstrs(Cmod),
                xa_cmod_xcmstrord(Cmod),
                xa_cmod_xcmbigs(Cmod),
                xa_cmod_xcmbigord(Cmod),
                xa_cmod_xcmquos(Cmod),
                xa_cmod_xcmdata(Cmod)
            )
    end.

%% Analyze only the raw forms that can affect the single-value return summary. The lowered worker audit
%% below makes this prediction safe even if a future Alien-S construct is not recognized here.
% local
xa_be_a64_rt_sv_body(Xs, Next, Deps, FnLblMap) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> case (Next =:= nil orelse Next =:= []) of
            true -> al_cons(true, Deps);
            false -> xa_be_a64_rt_sv_body(al_car(Next), al_cdr(Next), Deps, FnLblMap)
        end;
        false -> case (not al_pairp(al_car(Xs))) of
            true -> xa_be_a64_rt_sv_body(al_cdr(Xs), Next, Deps, FnLblMap);
            false -> F = al_car(Xs),
            Op = al_car(F),
            case Op of
                ret -> case al_pairp(al_cdr(al_cdr(F))) of
                    true -> nil;
                    false -> xa_be_a64_rt_sv_body(al_cdr(Xs), Next, Deps, FnLblMap)
                end;
                'tailcall-clo' -> nil;
                tailcall -> Nm = xa_air_rt_lbl_str(al_car(al_cdr(F))),
                case al_truthy(xa_air_rt_nogc_ext_p(Nm)) of
                    true ->
                        case al_truthy(xa_be_a64_peep_rt_sv_p(Nm)) of
                            true -> xa_be_a64_rt_sv_body(al_cdr(Xs), Next, Deps, FnLblMap);
                            false -> nil
                        end;
                    false -> xa_be_a64_rt_sv_body(al_cdr(Xs), Next, al_cons(xa_be_a64_fn_lbl(Nm, FnLblMap), Deps), FnLblMap)
                end;
                impl -> xa_be_a64_rt_sv_body(
                    xa_air_rt_pick_impl(al_cdr(F), "aarch64"),
                    al_cons(al_cdr(Xs), Next),
                    Deps,
                    FnLblMap
                );
                _ -> xa_be_a64_rt_sv_body(F, al_cons(al_cdr(Xs), Next), Deps, FnLblMap)
            end
        end
    end.

%% Seed the shared return map and tail dependencies with the original (not lowered) runtime form order.
% local
xa_be_a64_rt_sv_init(Rforms, FnLblMap, SvM, Deps) ->
    case (Rforms =:= nil orelse Rforms =:= []) of
        true -> xa_be_x64_sv_fixpoint(Deps, SvM);
        false ->
            Hdr = xa_air_rt_parse_routine_hdr(al_car(Rforms)),
            Nm = xa_be_a64_fn_lbl(al_car(Hdr), FnLblMap),
            R = xa_be_a64_rt_sv_body(al_nth(4, Hdr), nil, nil, FnLblMap),
            case (R =:= nil orelse R =:= []) of
                true -> xa_be_a64_rt_sv_init(al_cdr(Rforms), FnLblMap, SvM, Deps);
                false ->
                    xa_be_a64_rt_sv_init(
                        al_cdr(Rforms),
                        FnLblMap,
                        al_put(SvM, Nm, true),
                        case al_null(al_cdr(R)) of
                            true -> Deps;
                            false -> al_cons(al_cons(Nm, al_cdr(R)), Deps)
                        end
                    )
            end
    end.

%% Confirm global predictions against each lowered AIR-L function and the same tail dependency relation.
% local
xa_be_a64_rt_sv_matches_p(Fns, FnLblMap, SvM) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> true;
        false ->
            Fn = al_car(Fns),
            Blks = xa_air_fn_blocks(Fn),
            Nm = xa_be_a64_fn_lbl(xa_air_fn_name(Fn), FnLblMap),
            R = xa_be_a64_sv_scan_blks(Blks, 0, xa_air_v_nblks(Blks), FnLblMap, nil),
            Ok = case al_truthy(al_car(R)) of true -> xa_air_pwf_ro_cs_in_p(al_cdr(R), SvM); false -> nil end,
            case ((not (Ok =:= nil orelse Ok =:= [])) =:= maps:is_key(Nm, SvM)) of
                true ->
                    xa_be_a64_rt_sv_matches_p(al_cdr(Fns), FnLblMap, SvM);
                false -> nil
            end
    end.

%% Build round-robin balanced AArch64 runtime worker tasks from bucket map `bmap`.
% local
xa_be_a64_rr_rt_tasks(Bmap, K, Nworkers, Id0, IdStep, Cmod, FnLblMap, DataMap, FastP, Shared, Acc) ->
    case (K >= Nworkers) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            xa_be_a64_rr_rt_tasks(
                Bmap,
                al_wrap((K + 1)),
                Nworkers,
                Id0,
                IdStep,
                Cmod,
                FnLblMap,
                DataMap,
                FastP,
                Shared,
                al_cons([
                    (Id0 + ((K + 1) * IdStep)),
                    lists:reverse(xa_sb_get_val(K, Bmap)),
                    Cmod,
                    FnLblMap,
                    DataMap,
                    FastP,
                    nil,
                    Shared
                ], Acc)
            )
    end.

%% Lower and assemble one trusted runtime slice on the same worker, keeping AIR-L off the handoff path.
% local
xa_be_a64_full_rt_chunk(Task) ->
    RtLbls = al_nth(3, Task),
    Shared = al_nth(7, Task),
    Fns = xa_air_rt_lower_routines(al_nth(1, Task), "aarch64", al_car(Shared)),
    SvM = al_cdr(Shared),
    Cm = xa_be_a64_cmod_chunk_init(al_nth(2, Task), al_car(Task)),
    case al_truthy(xa_be_a64_rt_sv_matches_p(Fns, RtLbls, SvM)) of
        true ->
            xa_be_a64_compile_fns_packed_loop_sv(
                Fns,
                RtLbls,
                al_nth(4, Task),
                Cm,
                al_nth(5, Task),
                nil,
                xa_air_ra_target_a64(),
                xa_be_a64_stream_new(0, nil),
                SvM
            );
        false -> nil
    end.

%% A prediction mismatch discards every packed worker result before linking.
% local
xa_be_a64_full_rt_lowered_p(Chunks, I, N) ->
    case (I >= N) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (not al_null(al_at(Chunks, I))) of
                true ->
                    xa_be_a64_full_rt_lowered_p(Chunks, al_wrap((I + 1)), N);
                false -> nil
            end
    end.

%% Partition runtime forms round-robin across workers, exchanging packed code instead of lowered AIR-L.
xa_be_a64_compile_full_rt_packed(Rforms, Sigs, FnLblMap, DataMap, Cmod) ->
    N = xa_list_len(Rforms),
    Nworkers = case (N >= 120) of
        true -> 8;
        false -> 4
    end,
    Id0 = xa_cmod_xcmid(Cmod),
    IdStep = 10000000,
    SvM = xa_be_a64_rt_sv_init(Rforms, FnLblMap, #{}, nil),
    case ((N < 48) orelse (not al_null(xa_cmod_sandbox_p(Cmod)))) of
        true ->
            xa_be_a64_compile_mod_packed_par(
                xa_air_rt_lower_routines(Rforms, "aarch64", Sigs),
                FnLblMap,
                DataMap,
                Cmod,
                nil,
                nil
            );
        false ->
            Bmap = xa_air_rr_deal_loop(Rforms, 0, Nworkers, #{}),
            Tasks = xa_be_a64_rr_rt_tasks(
                Bmap,
                0,
                Nworkers,
                Id0,
                IdStep,
                Cmod,
                FnLblMap,
                DataMap,
                nil,
                al_cons(Sigs, SvM),
                nil
            ),
            ResVec = pmap_vec(fun xa_be_a64_full_rt_chunk/1, Tasks),
            NewId = al_wrap((Id0 + al_wrap((al_wrap((Nworkers + 1)) * IdStep)))),
            case al_truthy(xa_be_a64_full_rt_lowered_p(ResVec, 0, Nworkers)) of
                true ->
                    xa_be_a64_par_merge_packed_res(
                        ResVec,
                        0,
                        Nworkers,
                        Cmod,
                        NewId,
                        nil,
                        xa_cmod_xcmsyms(Cmod),
                        xa_cmod_xcmsymord(Cmod),
                        xa_cmod_xcmstrs(Cmod),
                        xa_cmod_xcmstrord(Cmod),
                        xa_cmod_xcmbigs(Cmod),
                        xa_cmod_xcmbigord(Cmod),
                        xa_cmod_xcmquos(Cmod),
                        xa_cmod_xcmdata(Cmod)
                    );
                false ->
                    xa_be_a64_compile_mod_packed_par(
                        xa_air_rt_lower_routines(Rforms, "aarch64", Sigs),
                        FnLblMap,
                        DataMap,
                        Cmod,
                        nil,
                        nil
                    )
            end
    end.

%% Return true for known single-value Alien builtins guaranteed to return 1 value with `[x28+224] == 0`.
xa_be_a64_ast_sv_builtin_p(Bn) ->
    xa_set_has(
        Bn,
        " + - * / mod fx+ fx- fx* fx/ fxmod fxand fxor fxxor fxshl fxshr fx= fx< fx<= fx> fx>= = < <= > >= eq equal null not pairp symbolp stringp numberp f64p vecp mapp car cdr cadr cddr caar cdar cons list vec len length at put get get-or has del cat sub byte char-code char-code-at substring reverse string-append string-downcase bytes-concat bytes-skip-ws bytes-scan-atom bytes-find-byte bytes-find-html-special str-range-to-sym str-range-to-str slice vec-ref vec-len map make-map map-get map-put map-get-or map-has map-del map-keys map-len int str sym format-sexp string-to-symbol symbol-to-string string-to-number number-to-string error string-ref append assoc nth elt member "
    ).

%% Push tail expression of every `cond` clause onto the AST single-value scan stack.
xa_be_a64_ast_sv_push_cond(Cls, Env, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> Stk;
        false ->
            Cl = al_car(Cls),
            case ((is_list(Cl) andalso Cl =/= []) andalso al_truthy(xa_air_proper_list_p(Cl))) of
                true ->
                    Tl = case al_pairp(al_cdr(Cl)) of
                        true -> al_car(lists:reverse(al_cdr(Cl)));
                        false -> al_car(Cl)
                    end,
                    xa_be_a64_ast_sv_push_cond(al_cdr(Cls), Env, al_cons(al_cons(Tl, Env), Stk));
                false -> xa_be_a64_ast_sv_push_cond(al_cdr(Cls), Env, Stk)
            end
    end.

%% Push tail expression of every `case` clause onto the AST single-value scan stack.
xa_be_a64_ast_sv_push_case(Cls, Env, Stk) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> Stk;
        false ->
            Cl = al_car(Cls),
            case ((is_list(Cl) andalso Cl =/= []) andalso
                al_truthy(xa_air_proper_list_p(Cl)) andalso
                al_pairp(al_cdr(Cl))) of
                true ->
                    xa_be_a64_ast_sv_push_case(
                        al_cdr(Cls),
                        Env,
                        al_cons(al_cons(al_car(lists:reverse(al_cdr(Cl))), Env), Stk)
                    );
                false -> xa_be_a64_ast_sv_push_case(al_cdr(Cls), Env, Stk)
            end
    end.

%% Iteratively scan tail AST expressions of one function to verify single-value return; returns `(cons ok-p dep-lbls)`.
xa_be_a64_ast_sv_expr_loop(Stk, FnSigs, FnLblMap, Deps) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> al_cons(true, Deps);
        false ->
            It = al_car(Stk),
            Rem = al_cdr(Stk),
            E = al_car(It),
            Env = al_cdr(It),
            case ((not (is_list(E) andalso E =/= [])) orelse (not al_truthy(xa_air_proper_list_p(E)))) of
                true -> xa_be_a64_ast_sv_expr_loop(Rem, FnSigs, FnLblMap, Deps);
                false -> case (not is_atom(al_car(E))) of
                    true -> [nil];
                    false -> Hn0 = al_str(al_car(E)),
                    IsAli = xa_bi_alias_p(Hn0),
                    Hn = case al_truthy(IsAli) of
                        true -> xa_bi_name(Hn0);
                        false -> Hn0
                    end,
                    Args = al_cdr(E),
                    case ((Hn =:= "quote") orelse
                        (Hn =:= "lambda") orelse
                        (Hn =:= "__xa_vec_lit") orelse
                        (Hn =:= "__xa_while") orelse
                        (Hn =:= "__xa_setq") orelse
                        (Hn =:= "__xa_raw_f64_struct") orelse
                        (Hn =:= "__xa_raw_f64_ref") orelse
                        (Hn =:= "__xa_raw_i64_struct") orelse
                        (Hn =:= "__xa_raw_i64_ref") orelse
                        (Hn =:= "__xa_plain_vec_p") orelse
                        (Hn =:= "__xa_raw_f64_struct_p") orelse
                        (Hn =:= "__xa_raw_i64_struct_p")) of
                        true -> xa_be_a64_ast_sv_expr_loop(Rem, FnSigs, FnLblMap, Deps);
                        false -> case (Hn =:= "values") of
                            true -> case (xa_list_len(Args) =:= 1) of
                                true -> xa_be_a64_ast_sv_expr_loop(Rem, FnSigs, FnLblMap, Deps);
                                false -> [nil]
                            end;
                            false -> case (Hn =:= "__xa_uniq") of
                                true -> xa_be_a64_ast_sv_expr_loop(
                                    case al_pairp(al_cdr(Args)) of
                                        true -> al_cons(al_cons(al_nth(1, Args), Env), Rem);
                                        false -> Rem
                                    end,
                                    FnSigs,
                                    FnLblMap,
                                    Deps
                                );
                                false -> case ((Hn =:= "progn") orelse (Hn =:= "with-arena") orelse (Hn =:= "and")) of
                                    true -> xa_be_a64_ast_sv_expr_loop(
                                        case (Args =:= nil orelse Args =:= []) of
                                            true -> Rem;
                                            false -> al_cons(al_cons(al_car(lists:reverse(Args)), Env), Rem)
                                        end,
                                        FnSigs,
                                        FnLblMap,
                                        Deps
                                    );
                                    false -> case (Hn =:= "or") of
                                        true -> xa_be_a64_ast_sv_expr_loop(xa_air_opt_kd_add_ref_aliases(Args, Env, Rem), FnSigs, FnLblMap, Deps);
                                        false -> case (Hn =:= "if") of
                                            true -> case al_null(al_cdr(Args)) of
                                                true -> xa_be_a64_ast_sv_expr_loop(Rem, FnSigs, FnLblMap, Deps);
                                                false ->
                                                    S1 = al_cons(al_cons(al_nth(1, Args), Env), Rem),
                                                    S2 = case al_pairp(al_cdr(al_cdr(Args))) of
                                                        true -> al_cons(al_cons(al_nth(2, Args), Env), S1);
                                                        false -> S1
                                                    end,
                                                    xa_be_a64_ast_sv_expr_loop(S2, FnSigs, FnLblMap, Deps)
                                            end;
                                            false -> case (Hn =:= "cond") of
                                                true -> xa_be_a64_ast_sv_expr_loop(xa_be_a64_ast_sv_push_cond(Args, Env, Rem), FnSigs, FnLblMap, Deps);
                                                false -> case (Hn =:= "case") of
                                                    true -> case (Args =:= nil orelse Args =:= []) of
                                                        true -> xa_be_a64_ast_sv_expr_loop(Rem, FnSigs, FnLblMap, Deps);
                                                        false ->
                                                            xa_be_a64_ast_sv_expr_loop(
                                                                xa_be_a64_ast_sv_push_case(al_cdr(Args), Env, Rem),
                                                                FnSigs,
                                                                FnLblMap,
                                                                Deps
                                                            )
                                                    end;
                                                    false -> case ((Hn =:= "let") orelse (Hn =:= "let*")) of
                                                        true -> case ((Args =:= nil orelse Args =:= []) orelse (not al_truthy(xa_air_proper_list_p(al_car(Args))))) of
                                                            true -> [nil];
                                                            false ->
                                                                Nenv = xa_air_l_bind_let_names(al_car(Args), Env),
                                                                Bdy = al_cdr(Args),
                                                                xa_be_a64_ast_sv_expr_loop(
                                                                    case (Bdy =:= nil orelse Bdy =:= []) of
                                                                        true -> Rem;
                                                                        false -> al_cons(al_cons(al_car(lists:reverse(Bdy)), Nenv), Rem)
                                                                    end,
                                                                    FnSigs,
                                                                    FnLblMap,
                                                                    Deps
                                                                )
                                                        end;
                                                        false -> case ((Hn =:= "mv-let") orelse (Hn =:= "bind")) of
                                                            true -> case ((Args =:= nil orelse Args =:= []) orelse
                                                                al_null(al_cdr(Args)) orelse
                                                                (not al_truthy(xa_air_proper_list_p(al_car(Args))))) of
                                                                true -> [nil];
                                                                false ->
                                                                    Nenv_1 = xa_air_l_bind_sym_names(al_car(Args), Env),
                                                                    Bdy_1 = al_cdr(al_cdr(Args)),
                                                                    xa_be_a64_ast_sv_expr_loop(
                                                                        case (Bdy_1 =:= nil orelse Bdy_1 =:= []) of
                                                                            true -> Rem;
                                                                            false -> al_cons(al_cons(al_car(lists:reverse(Bdy_1)), Nenv_1), Rem)
                                                                        end,
                                                                        FnSigs,
                                                                        FnLblMap,
                                                                        Deps
                                                                    )
                                                            end;
                                                            false -> case (Hn =:= "apply") of
                                                                true -> case ((is_list(Args) andalso Args =/= []) andalso
                                                                    is_atom(al_car(Args)) andalso
                                                                    al_truthy(begin
                                                                        An0 = al_str(al_car(Args)),
                                                                        AAli = xa_bi_alias_p(An0),
                                                                        An = case al_truthy(AAli) of
                                                                            true -> xa_bi_name(An0);
                                                                            false -> An0
                                                                        end,
                                                                        case (al_truthy(AAli) orelse (not al_truthy(xa_sb_has_p(An0, Env)))) of
                                                                            true ->
                                                                                ((An =:= "+") orelse
                                                                                    (An =:= "*") orelse
                                                                                    (An =:= "list") orelse
                                                                                    (An =:= "vec") orelse
                                                                                    (An =:= "append") orelse
                                                                                    (An =:= "string-append"));
                                                                            false -> nil
                                                                        end
                                                                    end)) of
                                                                    true -> xa_be_a64_ast_sv_expr_loop(Rem, FnSigs, FnLblMap, Deps);
                                                                    false -> [nil]
                                                                end;
                                                                false -> case ((Hn =:= "catch-return") orelse (Hn =:= "return-val") orelse (Hn =:= "->>")) of
                                                                    true -> [nil];
                                                                    false -> case al_truthy(IsAli) of
                                                                        true -> case al_truthy(xa_be_a64_ast_sv_builtin_p(Hn)) of
                                                                            true -> xa_be_a64_ast_sv_expr_loop(Rem, FnSigs, FnLblMap, Deps);
                                                                            false -> [nil]
                                                                        end;
                                                                        false -> case al_truthy(xa_sb_has_p(Hn, Env)) of
                                                                            true -> [nil];
                                                                            false -> case al_truthy(xa_sb_has_p(Hn, FnSigs)) of
                                                                                true -> xa_be_a64_ast_sv_expr_loop(Rem, FnSigs, FnLblMap, al_cons(xa_be_a64_fn_lbl(Hn, FnLblMap), Deps));
                                                                                false -> case al_truthy(xa_be_a64_ast_sv_builtin_p(Hn)) of
                                                                                    true -> xa_be_a64_ast_sv_expr_loop(Rem, FnSigs, FnLblMap, Deps);
                                                                                    false -> [nil]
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
            end
    end.

%% Initial scan of parsed top-level AST defs for single-value return eligibility in the fused parallel pipeline.
xa_be_a64_ast_sv_init(Defs, FnSigs, FnLblMap, SvM, Deps) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> al_cons(SvM, Deps);
        false ->
            D = al_car(Defs),
            Fname = al_nth(0, D),
            Sig = xa_sb_get_val(Fname, FnSigs),
            Body = al_nth(4, D),
            IsMain = al_nth(5, D),
            case ((not al_truthy(IsMain)) andalso
                (not (Sig =:= nil orelse Sig =:= [])) andalso
                (not (al_nth(1, Sig) > 1)) andalso
                (is_list(Body) andalso Body =/= [])) of
                true ->
                    Flbl = xa_be_a64_fn_lbl(Fname, FnLblMap),
                    Env0 = xa_air_l_seed_param_names_set(al_nth(9, D), #{}),
                    Sr = xa_be_a64_ast_sv_expr_loop([al_cons(al_car(lists:reverse(Body)), Env0)], FnSigs, FnLblMap, nil),
                    case al_truthy(al_car(Sr)) of
                        true ->
                            xa_be_a64_ast_sv_init(
                                al_cdr(Defs),
                                FnSigs,
                                FnLblMap,
                                al_put(SvM, Flbl, true),
                                case al_null(al_cdr(Sr)) of
                                    true -> Deps;
                                    false -> al_cons(al_cons(Flbl, al_cdr(Sr)), Deps)
                                end
                            );
                        false -> xa_be_a64_ast_sv_init(al_cdr(Defs), FnSigs, FnLblMap, SvM, Deps)
                    end;
                false -> xa_be_a64_ast_sv_init(al_cdr(Defs), FnSigs, FnLblMap, SvM, Deps)
            end
    end.

%% Compute the conservative set of top-level user function labels guaranteed to return with `[x28+224] == 0`
%% for the fused parallel AArch64 pipeline (`>=64` defs).
xa_be_a64_compute_ast_sv_lbls(Defs, FnSigs, FnLblMap) ->
    Ir = xa_be_a64_ast_sv_init(Defs, FnSigs, FnLblMap, #{}, nil),
    case al_null(al_cdr(Ir)) of
        true -> al_car(Ir);
        false -> xa_be_x64_sv_fixpoint(al_cdr(Ir), al_car(Ir))
    end.

%% Partition top-level AST definitions into parallel tasks with disjoint label-id and data-id ranges
%% for the fused AST -> AIR-H -> AIR-L -> AArch64 packed pipeline (`prof` and `sv-m` ride along).
xa_be_a64_split_fused_chunks_loop(Items, K, Nworkers, Q, R, Id0, Cmodp, FnSigs, FnLblMap0, TopFn, Prof, SvM, Acc) ->
    case (K >= Nworkers) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            Ck = (Q + case (K < R) of
    true -> 1;
    false -> 0
end),
            Pr = xa_be_a64_par_take_drop(Items, Ck, nil),
            Task = [
                K,
                (Id0 + ((K + 1) * 10000000)),
                ((K + 1) * 1000000),
                al_car(Pr),
                Cmodp,
                FnSigs,
                FnLblMap0,
                TopFn,
                Prof,
                SvM
            ],
            xa_be_a64_split_fused_chunks_loop(
                al_cdr(Pr),
                (K + 1),
                Nworkers,
                Q,
                R,
                Id0,
                Cmodp,
                FnSigs,
                FnLblMap0,
                TopFn,
                Prof,
                SvM,
                al_cons(Task, Acc)
            )
    end.

%% Deduplicate string runtime references incrementally into `(seen . acc)` while streaming fused chunks.
xa_be_a64_dedup_refs_loop(Xs, Seen, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> al_cons(Seen, Acc);
        false ->
            X = al_car(Xs),
            case (is_list(X) andalso (not maps:is_key(X, Seen))) of
                true -> xa_be_a64_dedup_refs_loop(al_cdr(Xs), al_put(Seen, X, true), al_cons(X, Acc));
                false -> xa_be_a64_dedup_refs_loop(al_cdr(Xs), Seen, Acc)
            end
    end.

%% Run per-function AIR-H opt, H2L lowering, AIR-L opt, optional `--profile` fid tagging, incremental ref/bclo/JIT
%% scanning, AArch64 codegen (with module `sv-m`), and streaming assembly in one fused pass.
xa_be_a64_par_fused_chunk_loop(Hfuncs, DataKinds, Funs, TopFn, Prof, SvM, FnLblMap, DataMap, BcloTbl, Mod, Sst, Target, JitP, BcloSeen, BcloAcc, RtSeen, RtAcc) ->
    case (Hfuncs =:= nil orelse Hfuncs =:= []) of
        true -> [Mod, Sst, JitP, BcloSeen, BcloAcc, RtAcc];
        false ->
            Afn1 = xa_air_opt_h_fn_dk(al_car(Hfuncs), DataKinds),
            Afn2 = xa_air_h2l_fn_with_data(Afn1, DataKinds),
            Afn3 = xa_air_opt_l_fn(Afn2),
            Afn4 = case (Prof =:= nil orelse Prof =:= []) of
                true -> Afn3;
                false -> xa_air_attach_prof_fid_one(Afn3, Funs, TopFn)
            end,
            Blks = xa_air_fn_blocks(Afn4),
            Nb = xa_air_v_nblks(Blks),
            FnRefs = case al_truthy(JitP) of
                true -> nil;
                false -> xa_air_rt_shake_scan_blks(Blks, 0, Nb, nil)
            end,
            Br = case al_truthy(JitP) of
                true -> al_cons(BcloSeen, BcloAcc);
                false -> xa_air_rt_collect_blks_bclos(Blks, 0, Nb, BcloTbl, BcloSeen, BcloAcc)
            end,
            NbSeen = al_car(Br),
            NbAcc = al_cdr(Br),
            Jit1 = case JitP of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case xa_air_rt_jit_fn_name_p(xa_air_fn_name(Afn4)) of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case xa_air_m4b_any_full_runtime_ref_p(FnRefs) of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    case (not (NbAcc =:= BcloAcc)) of
                                        true ->
                                            xa_air_m4b_any_full_runtime_ref_p(NbAcc);
                                        false -> nil
                                    end
                            end
                    end
            end,
            Rr = case al_truthy(Jit1) of
                true -> al_cons(RtSeen, RtAcc);
                false -> xa_be_a64_dedup_refs_loop(FnRefs, RtSeen, RtAcc)
            end,
            Res = xa_be_a64_compile_fn_with_tgt_sv_nhr(Afn4, FnLblMap, DataMap, Mod, nil, nil, Target, SvM, local),
            case al_truthy(xa_air_err_p(Res)) of
                true -> error(al_cdr(Res));
                false ->
                    Payload = al_cdr(Res),
                    NewMod = al_nth(1, Payload),
                    FnIr = xa_be_a64_qs_guard_fn_ir(al_nth(0, Payload), NewMod, Mod),
                    Nsst = case ((is_list(Sst) andalso Sst =/= []) andalso (al_car(Sst) =:= 'epi-buf')) of
                        true ->
                            [
                                'epi-buf',
                                al_cons(FnIr, al_nth(1, Sst)),
                                case al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(Afn4), "isr")) of
                                    true -> al_put(al_nth(2, Sst), xa_be_a64_fn_lbl(xa_air_fn_name(Afn4), FnLblMap), true);
                                    false -> al_nth(2, Sst)
                                end
                            ];
                        false -> xa_be_a64_stream_add_fn_ir(FnIr, 0, Sst)
                    end,
                    xa_be_a64_par_fused_chunk_loop(
                        al_cdr(Hfuncs),
                        DataKinds,
                        Funs,
                        TopFn,
                        Prof,
                        SvM,
                        FnLblMap,
                        DataMap,
                        BcloTbl,
                        xa_be_a64_cmod_reset_code(NewMod),
                        Nsst,
                        Target,
                        Jit1,
                        NbSeen,
                        NbAcc,
                        al_car(Rr),
                        al_cdr(Rr)
                    )
            end
    end.

%% Worker entry point for large programs (>=64 defs): lowers AST defs through AIR to a packed AArch64 chunk
%% and streams runtime shaker references, builtin closure refs, and JIT usage flags incrementally.
xa_be_a64_par_fused_chunk(Task) ->
    K = al_nth(0, Task),
    BaseId = al_nth(1, Task),
    BaseDid = al_nth(2, Task),
    ChunkDefs = al_nth(3, Task),
    Cmodp = al_nth(4, Task),
    FnSigs = al_nth(5, Task),
    FnLblMap0 = al_nth(6, Task),
    TopFn = al_nth(7, Task),
    Prof = al_nth(8, Task),
    SvM = case (xa_list_len(Task) > 9) of
        true -> al_nth(9, Task);
        false -> nil
    end,
    St0 = xa_air_l_mk_st(FnSigs, #{}, nil, BaseDid),
    St0a = xa_air_l_st_set_opts(St0, true, nil, nil, TopFn),
    Lr = xa_air_l_lower_defs_loop(ChunkDefs, St0a, nil),
    case al_truthy(xa_air_err_p(Lr)) of
        true -> error(al_cdr(Lr));
        false ->
            Hfuncs = al_car(al_cdr(Lr)),
            ChunkData = al_cdr(al_cdr(Lr)),
            DataMap = xa_air_build_data_map_loop(ChunkData, #{}),
            DataKinds = xa_air_h2l_build_data_kinds(ChunkData, #{}),
            Objpfx = ("_c" ++ (al_str(K) ++ "_")),
            FnLblMap = xa_air_reg_lifted_lams_pfx_loop(Hfuncs, FnLblMap0, Objpfx, 0),
            M0a = xa_be_a64_cmod_chunk_init(Cmodp, BaseId),
            M0 = xa_be_a64_cmod_set_data(
                M0a,
                xa_air_emit_lam_clos_loop(Hfuncs, FnLblMap, TopFn, FnLblMap0, xa_cmod_xcmdata(M0a))
            ),
            BcloTbl = xa_air_rt_bclo_table(),
            Target = xa_air_ra_target_a64(),
            OsP = case al_truthy(xa_cmod_opt_size_p(M0)) of true -> al_null(xa_cmod_xcmdbg(M0)); false -> nil end,
            Res = xa_be_a64_par_fused_chunk_loop(
                Hfuncs,
                DataKinds,
                xa_cmod_xcmfuns(M0),
                TopFn,
                Prof,
                SvM,
                FnLblMap,
                DataMap,
                BcloTbl,
                M0,
                case al_truthy(OsP) of
                    true -> ['epi-buf', nil, #{}];
                    false -> xa_be_a64_stream_new(0, nil)
                end,
                Target,
                nil,
                #{},
                nil,
                #{},
                nil
            ),
            Mf = al_nth(0, Res),
            Csst = case al_truthy(OsP) of
                true ->
                    Ep = xa_be_a64_outline_epilogues_pair(
                        lists:reverse(al_nth(1, al_nth(1, Res))),
                        nil,
                        al_nth(2, al_nth(1, Res)),
                        ("__xa_a64_epi_c" ++ (al_str(K) ++ "_"))
                    ),
                    S1 = xa_be_a64_stream_irs_loop(al_nth(0, Ep), xa_be_a64_stream_new(0, nil)),
                    case al_null(al_nth(2, Ep)) of
                        true -> S1;
                        false -> xa_be_a64_stream_add_fn_ir(al_nth(2, Ep), 0, S1)
                    end;
                false -> al_nth(1, Res)
            end,
            Jit0 = al_nth(2, Res),
            Bseen0 = al_nth(3, Res),
            Bacc0 = al_nth(4, Res),
            RtRefs = al_nth(5, Res),
            Chunk = xa_be_a64_stream_finish_chunk(Csst),
            B1 = case al_truthy(Jit0) of
                true -> al_cons(Bseen0, Bacc0);
                false -> xa_air_rt_scan_sexp_bclos(ChunkData, BcloTbl, Bseen0, Bacc0)
            end,
            B2 = case al_truthy(Jit0) of
                true -> B1;
                false -> xa_air_rt_scan_sexp_bclos(xa_cmod_xcmdata(Mf), BcloTbl, al_car(B1), al_cdr(B1))
            end,
            B3 = case al_truthy(Jit0) of
                true -> B2;
                false -> xa_air_rt_scan_sexp_bclos(xa_cmod_xcmquos(Mf), BcloTbl, al_car(B2), al_cdr(B2))
            end,
            BcloRefs = case al_truthy(Jit0) of
                true -> nil;
                false -> lists:reverse(al_cdr(B3))
            end,
            UsesJitP = case Jit0 of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xa_air_m4b_any_full_runtime_ref_p(BcloRefs)
            end,
            URefs = case al_truthy(UsesJitP) of
                true -> nil;
                false -> RtRefs
            end,
            xa_air_ok([Chunk, Mf, URefs, BcloRefs, UsesJitP])
    end.

%% Merge results of fused parallel workers (packed chunks, cmod interns, runtime refs, bclo refs, JIT flag).
xa_be_a64_par_merge_fused_res(ResVec, Idx, Nchunks, Cmod, NewId, ChunksRev, UrefsRev, BcloRefs, UsesJitP, Syms, Symord, Strs, Strord, Bigs, Bigord, Quos, Data) ->
    case (Idx >= Nchunks) of
        true ->
            xa_air_ok(
                [
                    lists:reverse(ChunksRev),
                    xa_be_a64_cmod_merge_final(Cmod, NewId, Syms, Symord, Strs, Strord, Bigs, Bigord, Quos, Data),
                    lists:reverse(UrefsRev),
                    BcloRefs,
                    UsesJitP
                ]
            );
        false ->
            Cr = al_at(ResVec, Idx),
            case al_truthy(xa_air_err_p(Cr)) of
                true -> Cr;
                false ->
                    Pl = al_cdr(Cr),
                    Ch = al_nth(0, Pl),
                    Cm = al_nth(1, Pl),
                    Curefs = al_nth(2, Pl),
                    Cbclos = al_nth(3, Pl),
                    Cjit = al_nth(4, Pl),
                    Csymord = xa_cmod_xcmsymord(Cm),
                    Cstrord = xa_cmod_xcmstrord(Cm),
                    Cbigord = xa_cmod_xcmbigord(Cm),
                    Cquos = xa_cmod_xcmquos(Cm),
                    Cdata = xa_cmod_xcmdata(Cm),
                    xa_be_a64_par_merge_fused_res(
                        ResVec,
                        al_wrap((Idx + 1)),
                        Nchunks,
                        xa_dws_merge_dbg_cm(Cmod, Cm),
                        NewId,
                        al_cons(Ch, ChunksRev),
                        xa_rev_prepend(Curefs, UrefsRev),
                        xa_be_a64_merge_bclos(BcloRefs, Cbclos),
                        case UsesJitP of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Cjit end,
                        xa_be_a64_par_merge_intern(Csymord, Syms),
                        xa_append_fast(Csymord, Symord),
                        xa_be_a64_par_merge_intern(Cstrord, Strs),
                        xa_append_fast(Cstrord, Strord),
                        xa_be_a64_par_merge_intern(Cbigord, Bigs),
                        xa_append_fast(Cbigord, Bigord),
                        xa_append_fast(Cquos, Quos),
                        xa_append_fast(Cdata, Data)
                    )
            end
    end.

%% Verify and parallel-compile an AIR-L module to AArch64 IR lists with explicit privilege/check flags.
xa_be_a64_compile_mod_par_opts(AirLMod, FnLblMap, Cmod, FastRaP, AllowPrivP, VerifyP, CheckP) ->
    Vres = case al_truthy(VerifyP) of
        true -> xa_air_verify_mod_opts(AirLMod, AllowPrivP);
        false -> [true, nil]
    end,
    case al_null(al_nth(0, Vres)) of
        true -> xa_air_err(("AIR module verification failed: " ++ xa_be_a64_join_errs(al_nth(1, Vres))));
        false ->
            Dm = xa_be_x64_build_data_map_loop(xa_air_mod_data(AirLMod), #{}),
            xa_be_a64_compile_mod_par(xa_air_mod_funcs(AirLMod), FnLblMap, Dm, Cmod, FastRaP, CheckP)
    end.

%% Verify and sequentially compile an AIR-L module to AArch64 IR lists with explicit privilege/check flags.
xa_be_a64_compile_mod_full_opts(AirLMod, FnLblMap, Cmod, FastRaP, AllowPrivP, VerifyP, CheckP) ->
    Vres = case al_truthy(VerifyP) of
        true -> xa_air_verify_mod_opts(AirLMod, AllowPrivP);
        false -> [true, nil]
    end,
    case al_null(al_nth(0, Vres)) of
        true -> xa_air_err(("AIR module verification failed: " ++ xa_be_a64_join_errs(al_nth(1, Vres))));
        false ->
            Dm = xa_be_x64_build_data_map_loop(xa_air_mod_data(AirLMod), #{}),
            xa_be_a64_compile_mod_loop_opts(xa_air_mod_funcs(AirLMod), FnLblMap, Dm, Cmod, FastRaP, CheckP, nil)
    end.

%% Verify and compile an AIR-L module with checks enabled and configurable privileged-op permission.
xa_be_a64_compile_mod_opts(AirLMod, FnLblMap, Cmod, FastRaP, AllowPrivP) ->
    xa_be_a64_compile_mod_full_opts(AirLMod, FnLblMap, Cmod, FastRaP, AllowPrivP, true, true).

%% True when `ins` is a position-independent callee-saved restore, frame teardown, or MV-clear safe to outline before `ret`.
% local
xa_be_a64_epi_ins1_ok_p(Ins) ->
    Op = al_car(Ins),
    case Op of
        'str-x' -> ((al_nth(1, Ins) =:= 31) andalso (al_nth(2, Ins) =:= 28) andalso (al_nth(3, Ins) =:= 224));
        'mov-rr' -> ((al_nth(1, Ins) =:= 31) andalso (al_nth(2, Ins) =:= 29));
        AlCase_1 when AlCase_1 =:= 'add-i'; AlCase_1 =:= 'add-i12' -> ((al_nth(1, Ins) =:= 31) andalso (al_nth(2, Ins) =:= 31));
        'ldp-post' -> R1 = al_nth(1, Ins),
        R2 = al_nth(2, Ins),
        ((al_nth(3, Ins) =:= 31) andalso
            (R1 >= 19) andalso
            (R1 =< 30) andalso
            (R2 >= 19) andalso
            (R2 =< 30));
        'ldp-off' -> R1_1 = al_nth(1, Ins),
        R2_1 = al_nth(2, Ins),
        B = al_nth(3, Ins),
        (((B =:= 29) orelse (B =:= 31)) andalso
            (R1_1 >= 19) andalso
            (R1_1 =< 30) andalso
            (R2_1 >= 19) andalso
            (R2_1 =< 30));
        AlCase_2 when AlCase_2 =:= 'ldur-x'; AlCase_2 =:= 'ldr-x' -> R = al_nth(1, Ins),
        B_1 = al_nth(2, Ins),
        (((B_1 =:= 29) orelse (B_1 =:= 31)) andalso (R >= 19) andalso (R =< 30));
        'ldp-d-off' -> D1 = al_nth(1, Ins),
        D2 = al_nth(2, Ins),
        B_2 = al_nth(3, Ins),
        (((B_2 =:= 29) orelse (B_2 =:= 31)) andalso
            (D1 >= 8) andalso
            (D1 =< 15) andalso
            (D2 >= 8) andalso
            (D2 =< 15));
        AlCase_3 when AlCase_3 =:= 'ldur-d'; AlCase_3 =:= 'ldr-d' -> D = al_nth(1, Ins),
        B_3 = al_nth(2, Ins),
        (((B_3 =:= 29) orelse (B_3 =:= 31)) andalso (D >= 8) andalso (D =< 15));
        _ -> nil
    end.

%% True when `(ins1, ins2)` is an atomic 2-instruction deep-frame callee-saved restore (`sub-i/sub-i12 + ldr/ldur`).
% local
xa_be_a64_epi_pair_ok_p(Ins1, Ins2) ->
    Op1 = al_car(Ins1),
    Op2 = al_car(Ins2),
    case ((Op1 =:= 'sub-i') orelse (Op1 =:= 'sub-i12')) of
        true ->
            case (al_nth(2, Ins1) =:= 29) of
                true ->
                    begin
                        R = al_nth(1, Ins1),
                        (((R >= 19) andalso
                                (R =< 28) andalso
                                ((Op2 =:= 'ldr-x') orelse (Op2 =:= 'ldur-x')) andalso
                                (al_nth(1, Ins2) =:= R) andalso
                                (al_nth(2, Ins2) =:= R)) orelse
                            ((R =:= 17) andalso
                                ((Op2 =:= 'ldr-d') orelse (Op2 =:= 'ldur-d')) andalso
                                (al_nth(1, Ins2) >= 8) andalso
                                (al_nth(1, Ins2) =< 15) andalso
                                (al_nth(2, Ins2) =:= 17)))
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Flatten a forward list of `(ins-len . ins-list)` epilogue units into a plain instruction list.
% local
xa_be_a64_epi_flat_units(Us, Acc) ->
    case (Us =:= nil orelse Us =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_be_a64_epi_flat_units(al_cdr(Us), xa_rev_prepend(al_cdr(al_car(Us)), Acc))
    end.

%% Push reversed units `urev` verbatim onto reversed IR accumulator `acc`.
% local
xa_be_a64_epi_flush_rev(Urev, Acc) ->
    case (Urev =:= nil orelse Urev =:= []) of
        true -> Acc;
        false -> xa_be_a64_epi_flush_rev(al_cdr(Urev), xa_rev_prepend(al_cdr(al_car(Urev)), Acc))
    end.

%% First label string of function IR `ir`, or `""` if none.
% local
xa_be_a64_epi_fn_lbl(Ir) ->
    case ((is_list(Ir) andalso Ir =/= []) andalso
        (al_car(al_car(Ir)) =:= lbl) andalso
        is_list(al_nth(1, al_car(Ir)))) of
        true -> al_nth(1, al_car(Ir));
        false -> ""
    end.

%% Trim reversed epilogue unit list `urev` (instruction count `ilen`) to keep at most `cap` (24) trailing instructions,
%% returning `(cons trimmed-urev trimmed-ilen)` so per-`ret` suffix hashing and lookup stay strictly O(1).
% local
xa_be_a64_epi_trim_rev(Urev, Cap, Acc, Tot) ->
    case ((Urev =:= nil orelse Urev =:= []) orelse (al_wrap((Tot + al_car(al_car(Urev)))) > Cap)) of
        true -> al_cons(lists:reverse(Acc), Tot);
        false ->
            U = al_car(Urev),
            xa_be_a64_epi_trim_rev(al_cdr(Urev), Cap, al_cons(U, Acc), al_wrap((Tot + al_car(U))))
    end.

%% Split reversed epilogue unit list `urev` into `(cons keep-rev flush-fwd)` keeping at most `cap` trailing instructions
%% (flush-fwd contains any older overflow units in forward order so `rw-ir` preserves them verbatim).
% local
xa_be_a64_epi_split_rev(Urev, Cap, Keep, Tot) ->
    case ((Urev =:= nil orelse Urev =:= []) orelse (al_wrap((Tot + al_car(al_car(Urev)))) > Cap)) of
        true -> al_cons(lists:reverse(Keep), lists:reverse(Urev));
        false ->
            U = al_car(Urev),
            xa_be_a64_epi_split_rev(al_cdr(Urev), Cap, al_cons(U, Keep), al_wrap((Tot + al_car(U))))
    end.

%% Scan one function IR for epilogue sites (`3 <= len <= 24`), returning `(list full-cnt full-ord sites tot-ins)`.
% local
xa_be_a64_epi_scan_ir(Xs, Urev, Ilen, Fcnt, Ford, Sites, Tot) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> [Fcnt, Ford, Sites, Tot];
        false ->
            Ins = al_car(Xs),
            R1 = al_cdr(Xs),
            case ((al_car(Ins) =:= ret) andalso (Ilen >= 2)) of
                true -> Tr = case (Ilen > 23) of
                    true -> xa_be_a64_epi_trim_rev(Urev, 23, nil, 0);
                    false -> al_cons(Urev, Ilen)
                end,
                Units = lists:reverse(al_cons([1 | [Ins]], al_car(Tr))),
                Seq = xa_be_a64_epi_flat_units(Units, nil),
                C0 = maps:get(Seq, Fcnt, nil),
                Fc1 = al_put(Fcnt, Seq, case (C0 =:= nil orelse C0 =:= []) of
    true -> 1;
    false -> al_wrap((C0 + 1))
end),
                Fo1 = case (C0 =:= nil orelse C0 =:= []) of
                    true -> al_cons(Seq, Ford);
                    false -> Ford
                end,
                xa_be_a64_epi_scan_ir(
                    R1,
                    nil,
                    0,
                    Fc1,
                    Fo1,
                    al_cons(al_cons(al_wrap((al_cdr(Tr) + 1)), Units), Sites),
                    al_wrap((Tot + 1))
                );
                false -> case ((is_list(R1) andalso R1 =/= []) andalso al_truthy(xa_be_a64_epi_pair_ok_p(Ins, al_car(R1)))) of
                    true -> xa_be_a64_epi_scan_ir(
                        al_cdr(R1),
                        al_cons([2 | [Ins, al_car(R1)]], Urev),
                        al_wrap((Ilen + 2)),
                        Fcnt,
                        Ford,
                        Sites,
                        al_wrap((Tot + 2))
                    );
                    false -> case al_truthy(xa_be_a64_epi_ins1_ok_p(Ins)) of
                        true -> xa_be_a64_epi_scan_ir(
                            R1,
                            al_cons([1 | [Ins]], Urev),
                            al_wrap((Ilen + 1)),
                            Fcnt,
                            Ford,
                            Sites,
                            al_wrap((Tot + 1))
                        );
                        false -> xa_be_a64_epi_scan_ir(R1, nil, 0, Fcnt, Ford, Sites, al_wrap((Tot + 1)))
                    end
                end
            end
    end.

%% Scan all IR lists in `irs`, counting ALL functions' instructions in `tot-ins` (including skipped functions so
%% `+-128 MiB` branch reachability accounts for skipped text), and collecting sites only from non-skipped functions.
% local
xa_be_a64_epi_scan_irs(Irs, SkipM, Fcnt, Ford, Sites, Tot) ->
    case (Irs =:= nil orelse Irs =:= []) of
        true -> [Fcnt, Ford, Sites, Tot];
        false ->
            Ir = al_car(Irs),
            case ((not (SkipM =:= nil orelse SkipM =:= [])) andalso maps:is_key(xa_be_a64_epi_fn_lbl(Ir), SkipM)) of
                true -> xa_be_a64_epi_scan_irs(al_cdr(Irs), SkipM, Fcnt, Ford, Sites, al_wrap((Tot + xa_list_len(Ir))));
                false ->
                    R = xa_be_a64_epi_scan_ir(Ir, nil, 0, Fcnt, Ford, Sites, Tot),
                    xa_be_a64_epi_scan_irs(al_cdr(Irs), SkipM, al_nth(0, R), al_nth(1, R), al_nth(2, R), al_nth(3, R))
            end
    end.

%% Find the longest suffix of `units` (total instruction count `rem`) with length `>= 3` whose flat sequence is in `m`;
%% returns `(cons prefix-insns-rev value)` or nil.
% local
xa_be_a64_epi_match_longest(Units, Rem, M, PfxRev) ->
    case (Rem < 3) of
        true -> nil;
        false ->
            Seq = xa_be_a64_epi_flat_units(Units, nil),
            Hit = maps:get(Seq, M, nil),
            case (not (Hit =:= nil orelse Hit =:= [])) of
                true -> al_cons(PfxRev, Hit);
                false ->
                    U0 = al_car(Units),
                    xa_be_a64_epi_match_longest(
                        al_cdr(Units),
                        al_wrap((Rem - al_car(U0))),
                        M,
                        xa_rev_prepend(al_cdr(U0), PfxRev)
                    )
            end
    end.

%% Record proper suffixes (`len >= 3`) of `units` (total `rem`) into `(cons suf-cnt suf-ord)`.
% local
xa_be_a64_epi_add_sufs(Units, Rem, Scnt, Sord) ->
    case (Rem < 3) of
        true -> al_cons(Scnt, Sord);
        false ->
            Seq = xa_be_a64_epi_flat_units(Units, nil),
            C0 = maps:get(Seq, Scnt, nil),
            Sc1 = al_put(Scnt, Seq, case (C0 =:= nil orelse C0 =:= []) of
    true -> 1;
    false -> al_wrap((C0 + 1))
end),
            So1 = case (C0 =:= nil orelse C0 =:= []) of
                true -> al_cons(Seq, Sord);
                false -> Sord
            end,
            xa_be_a64_epi_add_sufs(al_cdr(Units), al_wrap((Rem - al_car(al_car(Units)))), Sc1, So1)
    end.

%% Collect proper-suffix counts across sites not already covered by `chosen-m`.
% local
xa_be_a64_epi_count_rem_sufs(Sites, ChosenM, Scnt, Sord, RemAcc) ->
    case (Sites =:= nil orelse Sites =:= []) of
        true -> [Scnt, Sord, RemAcc];
        false ->
            St = al_car(Sites),
            Len = al_car(St),
            Us = al_cdr(St),
            case (not al_null(xa_be_a64_epi_match_longest(Us, Len, ChosenM, nil))) of
                true -> xa_be_a64_epi_count_rem_sufs(al_cdr(Sites), ChosenM, Scnt, Sord, RemAcc);
                false ->
                    U0 = al_car(Us),
                    Sr = xa_be_a64_epi_add_sufs(al_cdr(Us), al_wrap((Len - al_car(U0))), Scnt, Sord),
                    xa_be_a64_epi_count_rem_sufs(al_cdr(Sites), ChosenM, al_car(Sr), al_cdr(Sr), al_cons(St, RemAcc))
            end
    end.

%% Tally actual longest-match hits across `rem-sites` against `cand-m`.
% local
xa_be_a64_epi_tally_hits(RemSites, CandM, Hcnt) ->
    case (RemSites =:= nil orelse RemSites =:= []) of
        true -> Hcnt;
        false ->
            St = al_car(RemSites),
            Hit = xa_be_a64_epi_match_longest(al_cdr(St), al_car(St), CandM, nil),
            case (Hit =:= nil orelse Hit =:= []) of
                true -> xa_be_a64_epi_tally_hits(al_cdr(RemSites), CandM, Hcnt);
                false ->
                    K = al_cdr(Hit),
                    C0 = maps:get(K, Hcnt, nil),
                    xa_be_a64_epi_tally_hits(
                        al_cdr(RemSites),
                        CandM,
                        al_put(Hcnt, K, case (C0 =:= nil orelse C0 =:= []) of
                            true -> 1;
                            false -> al_wrap((C0 + 1))
                        end)
                    )
            end
    end.

%% Promote sequences in `ord` with count `>= 3` in `cnt-m` into `chosen-m` and `helpers-rev`.
% local
xa_be_a64_epi_promote(Ord, CntM, Pfx, Idx, ChosenM, HelpersRev) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true -> [Idx, ChosenM, HelpersRev];
        false ->
            Seq = al_car(Ord),
            C = maps:get(Seq, CntM, nil),
            case ((not (C =:= nil orelse C =:= [])) andalso (C >= 3) andalso (not maps:is_key(Seq, ChosenM))) of
                true ->
                    Lbl = (Pfx ++ al_str(Idx)),
                    xa_be_a64_epi_promote(
                        al_cdr(Ord),
                        CntM,
                        Pfx,
                        al_wrap((Idx + 1)),
                        al_put(ChosenM, Seq, Lbl),
                        al_cons(al_cons(Lbl, Seq), HelpersRev)
                    );
                false -> xa_be_a64_epi_promote(al_cdr(Ord), CntM, Pfx, Idx, ChosenM, HelpersRev)
            end
    end.

%% Build candidate set mapping every sequence in `ord` with `(get scnt seq) >= 3` to itself.
% local
xa_be_a64_epi_cand_set(Ord, Scnt, Cm) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true -> Cm;
        false ->
            Seq = al_car(Ord),
            C = maps:get(Seq, Scnt, nil),
            xa_be_a64_epi_cand_set(
                al_cdr(Ord),
                Scnt,
                case ((not (C =:= nil orelse C =:= [])) andalso (C >= 3)) of
                    true -> al_put(Cm, Seq, Seq);
                    false -> Cm
                end
            )
    end.

%% Rewrite one function IR replacing each matched return-epilogue suffix (`<= 24` insns) with `(b __xa_a64_epi_N)`.
% local
xa_be_a64_epi_rw_ir(Xs, Urev, Ilen, ChosenM, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(xa_be_a64_epi_flush_rev(lists:reverse(Urev), Acc));
        false ->
            Ins = al_car(Xs),
            R1 = al_cdr(Xs),
            case ((al_car(Ins) =:= ret) andalso (Ilen >= 2)) of
                true -> Sp = case (Ilen > 23) of
                    true -> xa_be_a64_epi_split_rev(Urev, 23, nil, 0);
                    false -> [Urev]
                end,
                Acc0 = case al_null(al_cdr(Sp)) of
                    true -> Acc;
                    false -> xa_be_a64_epi_flush_rev(al_cdr(Sp), Acc)
                end,
                KeepRev = al_car(Sp),
                KeepLen = case (Ilen > 23) of
                    true -> al_cdr(xa_be_a64_epi_trim_rev(Urev, 23, nil, 0));
                    false -> Ilen
                end,
                Units = lists:reverse(al_cons([1 | [Ins]], KeepRev)),
                Hit = xa_be_a64_epi_match_longest(Units, al_wrap((KeepLen + 1)), ChosenM, nil),
                case (Hit =:= nil orelse Hit =:= []) of
                    true ->
                        xa_be_a64_epi_rw_ir(
                            R1,
                            nil,
                            0,
                            ChosenM,
                            al_cons(Ins, xa_be_a64_epi_flush_rev(lists:reverse(KeepRev), Acc0))
                        );
                    false ->
                        xa_be_a64_epi_rw_ir(
                            R1,
                            nil,
                            0,
                            ChosenM,
                            al_cons([b, al_cdr(Hit)], xa_append_fast(al_car(Hit), Acc0))
                        )
                end;
                false -> case ((is_list(R1) andalso R1 =/= []) andalso al_truthy(xa_be_a64_epi_pair_ok_p(Ins, al_car(R1)))) of
                    true -> xa_be_a64_epi_rw_ir(
                        al_cdr(R1),
                        al_cons([2 | [Ins, al_car(R1)]], Urev),
                        al_wrap((Ilen + 2)),
                        ChosenM,
                        Acc
                    );
                    false -> case al_truthy(xa_be_a64_epi_ins1_ok_p(Ins)) of
                        true -> xa_be_a64_epi_rw_ir(R1, al_cons([1 | [Ins]], Urev), al_wrap((Ilen + 1)), ChosenM, Acc);
                        false -> xa_be_a64_epi_rw_ir(
                            R1,
                            nil,
                            0,
                            ChosenM,
                            al_cons(Ins, xa_be_a64_epi_flush_rev(lists:reverse(Urev), Acc))
                        )
                    end
                end
            end
    end.

%% Rewrite all non-skipped function IR lists in `irs` using `chosen-m`.
% local
xa_be_a64_epi_rw_irs(Irs, SkipM, ChosenM, Acc) ->
    case (Irs =:= nil orelse Irs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ir = al_car(Irs),
            xa_be_a64_epi_rw_irs(
                al_cdr(Irs),
                SkipM,
                ChosenM,
                al_cons(case ((not (SkipM =:= nil orelse SkipM =:= [])) andalso maps:is_key(xa_be_a64_epi_fn_lbl(Ir), SkipM)) of
                    true -> Ir;
                    false -> xa_be_a64_epi_rw_ir(Ir, nil, 0, ChosenM, nil)
                end, Acc)
            )
    end.

%% Emit flat shared helper IR list `(lbl __xa_a64_epi_N) ... (ret)` from `(reverse helpers-rev)`.
% local
xa_be_a64_epi_emit_helpers(Hs, Acc) ->
    case (Hs =:= nil orelse Hs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            H = al_car(Hs),
            xa_be_a64_epi_emit_helpers(al_cdr(Hs), xa_rev_prepend(al_cdr(H), al_cons([lbl, al_car(H)], Acc)))
    end.

%% Outline repeated AArch64 `-Os` return-epilogue sequences (`len >= 3`, `count >= 3`) across two IR list groups
%% `(irs-a, irs-b)`, skipping any function whose entry label is in `skip-m`; returns `(list irs-a2 irs-b2 helper-ir)`.
xa_be_a64_outline_epilogues_pair(IrsA, IrsB, SkipM, Pfx) ->
    Sa = xa_be_a64_epi_scan_irs(IrsA, SkipM, #{}, nil, nil, 0),
    Sb = xa_be_a64_epi_scan_irs(IrsB, SkipM, al_nth(0, Sa), al_nth(1, Sa), al_nth(2, Sa), al_nth(3, Sa)),
    case ((al_nth(3, Sb) >= 8388608) orelse al_null(al_nth(2, Sb))) of
        true -> [IrsA, IrsB, nil];
        false ->
            P1 = xa_be_a64_epi_promote(lists:reverse(al_nth(1, Sb)), al_nth(0, Sb), Pfx, 0, #{}, nil),
            Rs = xa_be_a64_epi_count_rem_sufs(al_nth(2, Sb), al_nth(1, P1), #{}, nil, nil),
            Sord = lists:reverse(al_nth(1, Rs)),
            CandM = xa_be_a64_epi_cand_set(Sord, al_nth(0, Rs), #{}),
            Hcnt = case (al_len(CandM) =:= 0) of
                true -> #{};
                false -> xa_be_a64_epi_tally_hits(al_nth(2, Rs), CandM, #{})
            end,
            P2 = xa_be_a64_epi_promote(Sord, Hcnt, Pfx, al_nth(0, P1), al_nth(1, P1), al_nth(2, P1)),
            ChosenM = al_nth(1, P2),
            Helpers = lists:reverse(al_nth(2, P2)),
            case (Helpers =:= nil orelse Helpers =:= []) of
                true -> [IrsA, IrsB, nil];
                false ->
                    [
                        xa_be_a64_epi_rw_irs(IrsA, SkipM, ChosenM, nil),
                        xa_be_a64_epi_rw_irs(IrsB, SkipM, ChosenM, nil),
                        xa_be_a64_epi_emit_helpers(Helpers, nil)
                    ]
            end
    end.

%% Collect label set of functions carrying `"isr"` attribute so epilogue outlining never alters ISR frames.
xa_be_a64_epi_isr_lbls(Funcs, FnLblMap, M) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true -> M;
        false ->
            Fn = al_car(Funcs),
            xa_be_a64_epi_isr_lbls(
                al_cdr(Funcs),
                FnLblMap,
                case al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(Fn), "isr")) of
                    true -> al_put(M, xa_be_a64_fn_lbl(xa_air_fn_name(Fn), FnLblMap), true);
                    false -> M
                end
            )
    end.

%% Provide local AArch64 JIT fallback stubs for Wave S7 traps missing from an older Stage-0 host's `rt_jit_symtab`.
xa_be_a64_jit_boot_trap_patch(CodeForms, Udata, ExtTbl) ->
    MVal = (not maps:is_key("rt_err_val", ExtTbl)),
    MMa = (not maps:is_key("rt_err_match_arity", ExtTbl)),
    MMf = (not maps:is_key("rt_err_match_fail", ExtTbl)),
    case (not (al_truthy(MVal) orelse al_truthy(MMa) orelse al_truthy(MMf))) of
        true -> al_cons(CodeForms, Udata);
        false ->
            SVal = case al_truthy(MVal) of
                true ->
                    [
                        [lbl, "rt_err_val"],
                        ['sub-i', 31, 31, 16],
                        ['str-x', 0, 31, 0],
                        [movz, 0, 1, 0],
                        ['add-i', 1, 31, 0],
                        [bl, "rt_b_error"],
                        [brk, 0]
                    ];
                false -> nil
            end,
            SMa = case al_truthy(MMa) of
                true -> [[lbl, "rt_err_match_arity"], ['adr-lbl', 0, ".Ljb_ma"], ['add-i', 0, 0, 2], [b, "rt_fatal_str"]];
                false -> nil
            end,
            SMf = case al_truthy(MMf) of
                true -> [[lbl, "rt_err_match_fail"], ['adr-lbl', 0, ".Ljb_mf"], ['add-i', 0, 0, 2], [b, "rt_fatal_str"]];
                false -> nil
            end,
            DMa = case al_truthy(MMa) of
                true ->
                    xa_be_a64_x86data_to_a64_loop(
                        xa_be_x64_jit_boot_str_ir(".Ljb_ma", "Match error: corrupted ADT arity"),
                        nil
                    );
                false -> nil
            end,
            DMf = case al_truthy(MMf) of
                true -> xa_be_a64_x86data_to_a64_loop(xa_be_x64_jit_boot_str_ir(".Ljb_mf", "Match failure"), nil);
                false -> nil
            end,
            al_cons(xa_append_fast(CodeForms, xa_append_fast(SVal, xa_append_fast(SMa, SMf))), xa_append_fast(Udata, xa_append_fast(DMa, DMf)))
    end.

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

