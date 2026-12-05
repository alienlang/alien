% [Alien pure view (erlang) | 316 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_be_wasm_tc_base/0, xa_be_wasm_shadow_lo/0, xa_be_wasm_shadow_hi/0, xa_be_wasm_outbuf/0, xa_be_wasm_outbuf_cap/0, xa_be_wasm_lasterr/0, xa_be_wasm_scratch/0, xa_be_wasm_data_base/0, xa_be_wasm_ffi_size/0, xa_be_wasm_max_pages/0, xa_be_wasm_g_hp/0, xa_be_wasm_g_hl/0, xa_be_wasm_g_fp/0, xa_be_wasm_g_ssp/0, xa_be_wasm_g_clo/0, xa_be_wasm_g_mvn/0, xa_be_wasm_g_mv/1, xa_be_wasm_g_memlim/0, xa_be_wasm_g_inited/0, xa_be_wasm_g_ffibrk/0, xa_be_wasm_g_ffiend/0, xa_be_wasm_g_gc_stress/0, xa_be_wasm_g_gc_stress_count/0, xa_be_wasm_g_act/0, xa_be_wasm_g_imp_rec/0, xa_be_wasm_shadow_soft/0, xa_be_wasm_tc_arena_depth/0, xa_be_wasm_tc_ffi_top/0, xa_be_wasm_tc_cstr_top/0, xa_be_wasm_host_rec_size/0, xa_be_wasm_msg_oob/0, xa_be_wasm_msg_stk/0, xa_be_wasm_clo_type/0, xa_be_wasm_void_type/0, xa_be_wasm_exit_tag/0, xa_be_wasm_nlx_tag/0, xa_be_wasm_align/2, xa_be_wasm_mput/3, xa_be_wasm_mg/2, xa_be_wasm_cat3/3, xa_be_wasm_revcat/2, xa_be_wasm_acc_append/2, xa_be_wasm_vt/1, xa_be_wasm_tyname/1, xa_be_wasm_res_vts/1, xa_be_wasm_param_vts/2, xa_be_wasm_repeat/3, xa_be_wasm_addr64/3, xa_be_wasm_addr32/3, xa_be_wasm_resolve_body/3, xa_be_wasm_intrinsic_sigs/1, xa_be_wasm_rt_sys_routines/0, xa_be_wasm_rt_override_routines/0, xa_be_wasm_op_vars/2, xa_be_wasm_ops_vars/2, xa_be_wasm_op_brefs/2, xa_be_wasm_ops_brefs/2, xa_be_wasm_term_succs/1, xa_be_wasm_vty/2, xa_be_wasm_val_p/2, xa_be_wasm_rt_nogc_p/1, xa_be_wasm_safepoint_p/1, xa_be_wasm_post_uses/2, xa_be_wasm_filter_vals/3, xa_be_wasm_set_add_list/2, xa_be_wasm_set_del_list/2, xa_be_wasm_set_union/2, xa_be_wasm_dst_names/2, xa_be_wasm_param_names/2, xa_be_wasm_blk_genkill/2, xa_be_wasm_gen_add/3, xa_be_wasm_genkill_loop/6, xa_be_wasm_cfg_info/2, xa_be_wasm_bidx_loop/4, xa_be_wasm_blk_infos/6, xa_be_wasm_names_to_idx/3, xa_be_wasm_set_of/2, xa_be_wasm_live_out/3, xa_be_wasm_live_sweep/4, xa_be_wasm_live_fix/3, xa_be_wasm_across_blk/6, xa_be_wasm_across_all/7, xa_be_wasm_assign_slots/4, xa_be_wasm_assign_names/3, xa_be_wasm_loc/2, xa_be_wasm_lvt/2, xa_be_wasm_conv/3, xa_be_wasm_load_cell/2, xa_be_wasm_fbits/1, xa_be_wasm_new_lbl/2, xa_be_wasm_emit_data/2, xa_be_wasm_static_f64_box/3, xa_be_wasm_str_const/3, xa_be_wasm_sym_const/3, xa_be_wasm_int_val/3, xa_be_wasm_tvec_const/4, xa_be_wasm_data_const/5, xa_be_wasm_bytes_to_str/2, xa_be_wasm_op/6, xa_be_wasm_ops/5, xa_be_wasm_set/4, xa_be_wasm_wrap/2, xa_be_wasm_zmask/1, xa_be_wasm_mem_width/1, xa_be_wasm_chk_addr/4, xa_be_wasm_chk_span/2, xa_be_wasm_chk_range/4, xa_be_wasm_addr/6, xa_be_wasm_addrx/8, xa_be_wasm_load_ty/2, xa_be_wasm_store_ty/2, xa_be_wasm_mem_vt/1, xa_be_wasm_imm_type/1, xa_be_wasm_fn_info/2, xa_be_wasm_thunk_slot/2, xa_be_wasm_code_lbl_name/2, xa_be_wasm_spill/3, xa_be_wasm_reload/3, xa_be_wasm_across/3, xa_be_wasm_stage/5, xa_be_wasm_argv32/2, xa_be_wasm_clear_stage/3, xa_be_wasm_recv/5, xa_be_wasm_recv_extra/5, xa_be_wasm_info_pvts/1, xa_be_wasm_tys_to_vts/2, xa_be_wasm_info_rvt/1, xa_be_wasm_info_nres/1, xa_be_wasm_variadic_p/2, xa_be_wasm_emit_call_core/5, xa_be_wasm_emit_call/6, xa_be_wasm_clo_callee/6, xa_be_wasm_clo_argv/3, xa_be_wasm_emit_call_clo/6, xa_be_wasm_emit_alloc/6, xa_be_wasm_emit_alloc_fill/6, xa_be_wasm_emit_clo_new/6, xa_be_wasm_clo_fill/5, xa_be_wasm_op2/5, xa_be_wasm_alu/6, xa_be_wasm_cmp_vt/2, xa_be_wasm_cmp/6, xa_be_wasm_shift/5, xa_be_wasm_ovf/5, xa_be_wasm_divrem/5, xa_be_wasm_sdiv_m1_fix/2, xa_be_wasm_fbin/6, xa_be_wasm_fcmp/4, xa_be_wasm_opty/2, xa_be_wasm_unary_call/5, xa_be_wasm_move/4, xa_be_wasm_emit_load/4, xa_be_wasm_emit_store/4, xa_be_wasm_emit_loadx/4, xa_be_wasm_emit_storex/4, xa_be_wasm_emit_store_wb/4, xa_be_wasm_tc_addr/5, xa_be_wasm_emit_tc_load/4, xa_be_wasm_emit_tc_store/4, xa_be_wasm_emit_mem_bulk/5, xa_be_wasm_emit_atomic/5, xa_be_wasm_sys_routine_p/1, xa_be_wasm_sys_const/1, xa_be_wasm_unsup_sys_msg/2, xa_be_wasm_emit_sys/6, xa_be_wasm_take_pad/3, xa_be_wasm_scrub/3, xa_be_wasm_slot_ids/3, xa_be_wasm_scrub_loop/5, xa_be_wasm_emit_arena_exit/6, xa_be_wasm_scrub_keep_stage/3, xa_be_wasm_keep_range/3, xa_be_wasm_unstage/4, xa_be_wasm_emit_unary/5, xa_be_wasm_emit_rotr32/4, xa_be_wasm_emit_select/4, xa_be_wasm_emit_fma/4, xa_be_wasm_emit_sym_addr/4, xa_be_wasm_emit_nullary_call/6, xa_be_wasm_lower_inst/6, xa_be_wasm_ffi_vt/1, xa_be_wasm_emit_call_ext/6, xa_be_wasm_ext_args/5, xa_be_wasm_host_enter/3, xa_be_wasm_epi/2, xa_be_wasm_pro/3, xa_be_wasm_edge/6, xa_be_wasm_edge_push/5, xa_be_wasm_edge_pop/3, xa_be_wasm_fall_p/3, xa_be_wasm_emit_ret/4, xa_be_wasm_ret_extra/5, xa_be_wasm_ret_after_call/3, xa_be_wasm_retguard/1, xa_be_wasm_emit_tailcall/4, xa_be_wasm_guard_ret/5, xa_be_wasm_stage_tail/5, xa_be_wasm_emit_tailcall_clo/4, xa_be_wasm_trap_fn/1, xa_be_wasm_lower_term/6, xa_be_wasm_emit_switch/6, xa_be_wasm_switch_arms/9, xa_be_wasm_op_supported_p/1, xa_be_wasm_fn_unsup/2, xa_be_wasm_unsup_blks/4, xa_be_wasm_unsup_rt_msg/2, xa_be_wasm_unsup_insts/4, xa_be_wasm_unsup_term/2, xa_be_wasm_data_lbl_known_p/2, xa_be_wasm_assign_locals/7, xa_be_wasm_assign_params/5, xa_be_wasm_assign_dsts/7, xa_be_wasm_assign_dlist/5, xa_be_wasm_seed_params/5, xa_be_wasm_inst_stage/2, xa_be_wasm_term_stage/2, xa_be_wasm_scan_fn/9, xa_be_wasm_call_op_p/1, xa_be_wasm_native_reserve/1, xa_be_wasm_scan_insts/9, xa_be_wasm_has_back_p/3, xa_be_wasm_any_le/2, xa_be_wasm_bparams/4, xa_be_wasm_mk_fx/5, xa_be_wasm_emit_blk/5, xa_be_wasm_emit_insts/7, xa_be_wasm_emit_blks/6, xa_be_wasm_open_blocks/2, xa_be_wasm_iota/2, xa_be_wasm_alloc_pro/3, xa_be_wasm_emit_body/3, xa_be_wasm_compile_fn/5, xa_be_wasm_compile_fns/6, xa_be_wasm_rt_helper_routines/0, xa_be_wasm_override_names/0, xa_be_wasm_routine_names/2, xa_be_wasm_lower_own/1, xa_be_wasm_fidx/2, xa_be_wasm_stub_specs/0, xa_be_wasm_lasterr_append/4, xa_be_wasm_load_clo_index/4, xa_be_wasm_call_vector_body/1, xa_be_wasm_stub_body/2, xa_be_wasm_fatal_stub_body/3, xa_be_wasm_unwind_arena_to/3, xa_be_wasm_unwind_ffi_to/3, xa_be_wasm_set_cstr_top/2, xa_be_wasm_restore_state_body/1, xa_be_wasm_host_return_body/1, xa_be_wasm_reset_state_body/1, xa_be_wasm_thunk_var/4, xa_be_wasm_thunk_body/2, xa_be_wasm_thunk_args/3, xa_be_wasm_thunk_ret/2, xa_be_wasm_rt_ffi_routines/0, xa_be_wasm_gen_fx/2, xa_be_wasm_gen_locals/0, xa_be_wasm_slot_get/3, xa_be_wasm_slot_put/4, xa_be_wasm_q_intern/2, xa_be_wasm_q_intern_list/2, xa_be_wasm_q_intern_all/2, xa_be_wasm_q_pairs/3, xa_be_wasm_q_vector/3, xa_be_wasm_q_atom/2, xa_be_wasm_q_work/4, xa_be_wasm_qbuild/5, xa_be_wasm_init_syms/3, xa_be_wasm_init_bigs/3, xa_be_wasm_init_quotes/4, xa_be_wasm_gen_init_program/2, xa_be_wasm_gen_rt_init/1, xa_be_wasm_enter/2, xa_be_wasm_leave/1, xa_be_wasm_save_state/2, xa_be_wasm_restore_state/3, xa_be_wasm_state_locals/0, xa_be_wasm_gen_main/2, xa_be_wasm_ffi_in/3, xa_be_wasm_ffi_out/3, xa_be_wasm_ffi_zero/2, xa_be_wasm_exp_params/5, xa_be_wasm_push_slots/4, xa_be_wasm_gen_export/2, xa_be_wasm_ffi_pvts/2, xa_be_wasm_helper_guard/5, xa_be_wasm_gen_helpers/2, xa_be_wasm_data_pass1/3, xa_be_wasm_data_pass2/5, xa_be_wasm_segments/6, xa_be_wasm_drop_n/2, xa_be_wasm_own_data/0, xa_be_wasm_data_lbls/2, xa_be_wasm_reg_air/3, xa_be_wasm_ptypes/2, xa_be_wasm_reg_named/3, xa_be_wasm_drop_overridden/3, xa_be_wasm_lbl_map/3, xa_be_wasm_rt_lbl_map/3, xa_be_wasm_ext_imports/4, xa_be_wasm_type_idx/3, xa_be_wasm_finish_funcs/5, xa_be_wasm_thunk_recs/3, xa_be_wasm_stub_recs/3, xa_be_wasm_exports_for/3, xa_be_wasm_rec_names/2, xa_be_wasm_entry_name/1, xa_be_wasm_gen_specs/2, xa_be_wasm_exp_specs/2, xa_be_wasm_gen_exports/3, xa_be_wasm_rt_data/1, xa_be_wasm_compile_mod/11, xa_be_wasm_import_types/3, xa_be_wasm_import_names/2, xa_be_wasm_iota_from/3, xa_be_wasm_globals/3]).

%% Thread-context base address (TC slots of docs/AIR.md Appendix B, 128 KiB).
xa_be_wasm_tc_base() ->
    4096.

%% Lowest address of the shadow root stack (1 MiB, grows down from xa-be-wasm-shadow-hi).
xa_be_wasm_shadow_lo() ->
    135168.

%% One-past-highest shadow stack address (initial $ssp).
xa_be_wasm_shadow_hi() ->
    1183744.

%% Output capture buffer used by wasm32-unknown-unknown writes (1 MiB).
xa_be_wasm_outbuf() ->
    1183744.

%% Output capture buffer capacity in bytes.
xa_be_wasm_outbuf_cap() ->
    1048576.

%% NUL-terminated last-error buffer returned by `alien_last_error` (4 KiB).
xa_be_wasm_lasterr() ->
    2232320.

%% Scratch cells for capture length, exit code, WASI ciovec, errno scratch and the clock result.
xa_be_wasm_scratch() ->
    2236416.

%% Base address of the static data image (runtime + user data).
xa_be_wasm_data_base() ->
    2240512.

%% Initial extent of the non-moving host FFI exchange arena, placed right after static data.
xa_be_wasm_ffi_size() ->
    4194304.

%% Maximum linear memory pages (256 MiB ceiling).
xa_be_wasm_max_pages() ->
    4096.

%% Global index of the heap pointer ($hp).
xa_be_wasm_g_hp() ->
    0.

%% Global index of the heap limit ($hl).
xa_be_wasm_g_hl() ->
    1.

%% Global index of the current shadow frame pointer ($fp, 0 = none).
xa_be_wasm_g_fp() ->
    2.

%% Global index of the shadow stack pointer ($ssp, lowest used byte).
xa_be_wasm_g_ssp() ->
    3.

%% Global index of the current closure ($clo, read by l.clo.self).
xa_be_wasm_g_clo() ->
    4.

%% Global index of the dynamic result count ($mvn, i32).
xa_be_wasm_g_mvn() ->
    5.

%% Global index of extra result register k (1..7).
xa_be_wasm_g_mv(K) ->
    al_wrap((5 + K)).

%% Global index of the memory limit minus the 4 KiB guard ($memlim4k, i64).
xa_be_wasm_g_memlim() ->
    13.

%% Global index of the runtime-initialized flag ($inited, i32).
xa_be_wasm_g_inited() ->
    14.

%% Global index of the FFI arena bump pointer ($ffibrk, i64).
xa_be_wasm_g_ffibrk() ->
    15.

%% Global index of the FFI arena end ($ffiend, i64).
xa_be_wasm_g_ffiend() ->
    16.

%% Global index of the allocation stress flag (i32, off by default).
xa_be_wasm_g_gc_stress() ->
    17.

%% Global index of the number of collections requested by the stress flag.
xa_be_wasm_g_gc_stress_count() ->
    18.

%% Global index of the in-wasm flag ($act, i32): set while an export-c wrapper or the entry point runs wasm code and
%% cleared around host import calls, so a host entry that still finds it set knows an uncatchable trap killed the
%% previous activation.
xa_be_wasm_g_act() ->
    19.

%% Global index of the innermost suspended host import record ($imp_rec, i64 shadow-stack address, 0 = none).
xa_be_wasm_g_imp_rec() ->
    20.

%% Lowest shadow-stack address ordinary functions may allocate down to; the 64 KiB red zone below it is reserved for
%% noguard runtime routines (the fatal-error path) so reporting an overflow never needs more stack.
xa_be_wasm_shadow_soft() ->
    al_wrap((xa_be_wasm_shadow_lo() + 65536)).

%% Absolute address of the with-arena depth TC slot (TC[65496]).
xa_be_wasm_tc_arena_depth() ->
    al_wrap((xa_be_wasm_tc_base() + 65496)).

%% Absolute address of the FFI cleanup list head TC slot (TC[70064], ffi-cleanup-top).
xa_be_wasm_tc_ffi_top() ->
    al_wrap((xa_be_wasm_tc_base() + 70064)).

%% Absolute address of the c-str scratch arena top offset (TC[70080]).
xa_be_wasm_tc_cstr_top() ->
    al_wrap((xa_be_wasm_tc_base() + 70080)).

%% Bytes of a host import record on the shadow stack: {prev record, $fp, arena depth, FFI cleanup head, c-str scratch
%% top, $act} at offsets 0..40.
xa_be_wasm_host_rec_size() ->
    48.

%% Static message reported by rt_wasm_oob_trap (formatted like rt_fatal_str output).
xa_be_wasm_msg_oob() ->
    "LispError: Memory access out of bounds\n".

%% Static message reported by rt_wasm_stack_trap when the shadow stack floor is reached.
xa_be_wasm_msg_stk() ->
    "LispError: Stack overflow\n".

%% Type index of the uniform closure signature (env i64, argv i32, argc i32) -> i64.
xa_be_wasm_clo_type() ->
    0.

%% Type index of the empty () -> () signature (exception tags).
xa_be_wasm_void_type() ->
    1.

%% Exception tag index used to unwind the wasm stack on process exit (unknown-unknown and lib modes).
xa_be_wasm_exit_tag() ->
    0.

%% Exception tag index used by catch-return / xa-try non-local exits.
xa_be_wasm_nlx_tag() ->
    1.

%% Round up to a multiple of a power-of-two alignment.
xa_be_wasm_align(N, A) ->
    (al_div((N + (A - 1)), A) * A).

%% Thread-last friendly map update (`(->> m (xa-be-wasm-mput k v))` == `(put m k v)`).
xa_be_wasm_mput(K, V, M) ->
    al_put(M, K, V).

%% Fetch a string-keyed entry from a persistent map context, or nil.
xa_be_wasm_mg(M, K) ->
    maps:get(K, M, nil).

%% Concatenate three strings.
xa_be_wasm_cat3(A, B, C) ->
    (A ++ (B ++ C)).

%% Prepend every element of a forward list onto a reversed accumulator.
xa_be_wasm_revcat(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xa_be_wasm_revcat(al_cdr(Xs), al_cons(al_car(Xs), Acc))
    end.

%% Append a reversed-accumulator fragment (newest first) onto another reversed accumulator.
xa_be_wasm_acc_append(FragRev, Acc) ->
    xa_be_wasm_revcat(lists:reverse(FragRev), Acc).

%% Map an AIR type to its wasm valtype byte (126 i64 for val/int/ptr, 127 i32 for b1, 124 f64, 125 f32, 123 v128).
xa_be_wasm_vt(Ty) ->
    S = case is_list(Ty) of
        true -> Ty;
        false -> case is_atom(Ty) of
            true -> al_str(Ty);
            false -> case (is_list(Ty) andalso Ty =/= []) of
                true -> "vec";
                false -> "val"
            end
        end
    end,
    case (S =:= "f64") of
        true -> 124;
        false -> case (S =:= "f32") of
            true -> 125;
            false -> case (S =:= "b1") of
                true -> 127;
                false -> case (S =:= "vec") of
                    true -> 123;
                    false -> 126
                end
            end
        end
    end.

%% Normalize an AIR type to a plain string name ("vec" for SIMD vector types).
xa_be_wasm_tyname(Ty) ->
    case is_list(Ty) of
        true -> Ty;
        false -> case is_atom(Ty) of
            true -> al_str(Ty);
            false -> case (is_list(Ty) andalso Ty =/= []) of
                true -> "vec";
                false -> "val"
            end
        end
    end.

%% Map an AIR result-type list to the wasm result list (first result only; extras travel in $mv globals).
xa_be_wasm_res_vts(Rets) ->
    case (Rets =:= nil orelse Rets =:= []) of
        true -> nil;
        false -> [xa_be_wasm_vt(al_car(Rets))]
    end.

%% Map an AIR parameter list ((name type facts) ...) to wasm valtypes.
xa_be_wasm_param_vts(Params, Acc) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_be_wasm_param_vts(
                al_cdr(Params),
                al_cons(xa_be_wasm_vt(xa_air_v_param_type(al_car(Params))), Acc)
            )
    end.

%% Return a list of n copies of x.
xa_be_wasm_repeat(X, N, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false -> xa_be_wasm_repeat(X, al_wrap((N - 1)), al_cons(X, Acc))
    end.

%% Push an address placeholder for data label `lbl` + `addend` as an `i64.const` (resolved after data layout).
xa_be_wasm_addr64(Lbl, Addend, Acc) ->
    al_cons([a64, Lbl, Addend], Acc).

%% Push an address placeholder for data label `lbl` + `addend` as an `i32.const`.
xa_be_wasm_addr32(Lbl, Addend, Acc) ->
    al_cons([a32, Lbl, Addend], Acc).

%% Expand a reversed body accumulator with address placeholders into a forward byte list using `amap`.
xa_be_wasm_resolve_body(Rev, Amap, Out) ->
    case (Rev =:= nil orelse Rev =:= []) of
        true -> Out;
        false ->
            X = al_car(Rev),
            case (is_list(X) andalso X =/= []) of
                true ->
                    Lbl = al_nth(1, X),
                    A = maps:get(Lbl, Amap, nil),
                    _ = case (A =:= nil orelse A =:= []) of
                        true -> error(("xa-be-wasm: unresolved data label " ++ al_str(Lbl)));
                        false -> true
                    end,
                    V = (A + al_nth(2, X)),
                    Bs = case (al_car(X) =:= a64) of
                        true -> xa_obj_wasm_i64_const(V, nil);
                        false -> xa_obj_wasm_i32_const(V, nil)
                    end,
                    xa_be_wasm_resolve_body(al_cdr(Rev), Amap, xa_be_wasm_revcat(Bs, Out));
                false -> xa_be_wasm_resolve_body(al_cdr(Rev), Amap, al_cons(X, Out))
            end
    end.

%% Return types of the hand-written wasm intrinsics called from Alien-S routines (added to the lowering sigs).
xa_be_wasm_intrinsic_sigs(M) ->
    _Th1 = M,
    _Th2 = xa_sb_put("rt_wasm_memory_size", ["i64"], _Th1),
    _Th3 = xa_sb_put("rt_wasm_memory_grow", ["i64"], _Th2),
    _Th4 = xa_sb_put("rt_wasm_host_write", ["i64"], _Th3),
    _Th5 = xa_sb_put("rt_wasm_host_read", ["i64"], _Th4),
    _Th6 = xa_sb_put("rt_wasm_host_exit", nil, _Th5),
    xa_sb_put("rt_wasm_clock_ns", ["i64"], _Th6).

%% Wasm emulation of the Linux syscalls the portable runtime issues, plus fail-closed reporting helpers.
xa_be_wasm_rt_sys_routines() ->
    [
        [
            routine,
            "rt_wasm_sys_mmap",
            [[addr, i64], [len, i64], [prot, i64], [flags, i64], [fd, i64], [off, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['!=', fd, -1], [ret, -19]],
            ['if', ['<=', len, 0], [ret, -22]],
            ['if', ['u>', len, 1073741824], [ret, -12]],
            [
                'let*',
                [
                    [sz, i64, ['and', ['+', len, 4095], -4096]],
                    [prev, i64, ['sym-addr', "rt_wasm_mm_free"]],
                    [cur, i64, [load, i64, ['i64->ptr', prev], 0]]
                ],
                [
                    while,
                    ['!=', cur, 0],
                    [
                        'let',
                        [[csz, i64, [load, i64, ['i64->ptr', cur], 8]], [nxt, i64, [load, i64, ['i64->ptr', cur], 0]]],
                        [
                            'if',
                            ['u>=', csz, sz],
                            [
                                progn,
                                [
                                    'if',
                                    ['u>', csz, sz],
                                    [
                                        'let',
                                        [['rem', i64, ['+', cur, sz]]],
                                        [store, i64, ['i64->ptr', 'rem'], 0, nxt],
                                        [store, i64, ['i64->ptr', 'rem'], 8, ['-', csz, sz]],
                                        [store, i64, ['i64->ptr', prev], 0, 'rem']
                                    ],
                                    [store, i64, ['i64->ptr', prev], 0, nxt]
                                ],
                                [memset, ['i64->ptr', cur], 0, sz],
                                [ret, cur]
                            ]
                        ],
                        ['set!', prev, cur],
                        ['set!', cur, nxt]
                    ]
                ],
                [
                    'let*',
                    [
                        [brk, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_wasm_mm_brk"]], 0]],
                        [top, i64, [shl, [call, "rt_wasm_memory_size"], 16]],
                        [need, i64, ['+', brk, sz]]
                    ],
                    [
                        'if',
                        ['u>', need, top],
                        [
                            'let',
                            [[pages, i64, [shr, ['-', ['+', need, 65535], top], 16]]],
                            ['if', ['<', [call, "rt_wasm_memory_grow", pages], 0], [ret, -12]]
                        ]
                    ],
                    [store, i64, ['i64->ptr', ['sym-addr', "rt_wasm_mm_brk"]], 0, need],
                    [ret, brk]
                ]
            ]
        ],
        [
            routine,
            "rt_wasm_sys_munmap",
            [[addr, i64], [len, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['or', ['<=', len, 0], ['!=', ['and', addr, 4095], 0]], [ret, -22]],
            [
                'let',
                [[sz, i64, ['and', ['+', len, 4095], -4096]], [head, i64, ['sym-addr', "rt_wasm_mm_free"]]],
                [store, i64, ['i64->ptr', addr], 0, [load, i64, ['i64->ptr', head], 0]],
                [store, i64, ['i64->ptr', addr], 8, sz],
                [store, i64, ['i64->ptr', head], 0, addr],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_wasm_sys_write",
            [[fd, i64], [buf, i64], [n, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['<', n, 0], [ret, -22]],
            [tailcall, "rt_wasm_host_write", fd, buf, n]
        ],
        [
            routine,
            "rt_wasm_sys_read",
            [[fd, i64], [buf, i64], [n, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['<', n, 0], [ret, -22]],
            [tailcall, "rt_wasm_host_read", fd, buf, n]
        ],
        [
            routine,
            "rt_wasm_sys_exit_group",
            [[code, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['call-void', "rt_wasm_host_exit", code],
            [ret, 0]
        ],
        [
            routine,
            "rt_wasm_sys_exit",
            [[code, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['call-void', "rt_wasm_host_exit", code],
            [ret, 0]
        ],
        [
            routine,
            "rt_wasm_sys_clock_gettime",
            [[clk, i64], [ts, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[ns, i64, [call, "rt_wasm_clock_ns", clk]]],
                ['if', ['<', ns, 0], [ret, ns]],
                [store, i64, ['i64->ptr', ts], 0, [udiv, ns, 1000000000]],
                [store, i64, ['i64->ptr', ts], 8, [urem, ns, 1000000000]],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_wasm_retguard",
            [[v, val], [code, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [
                    [w, i64, ['val->i64', v]],
                    [tg, i64, ['and', w, 7]],
                    [kd, i64, ['if', ['==', tg, 5], ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248], -1]]
                ],
                ['if', ['==', code, 0], [ret, v]],
                [
                    'if',
                    ['==', code, 1],
                    [progn, ['if', ['==', tg, 0], [ret, v]], ['call-void', "rt_err_i64_val", w], [ret, v]]
                ],
                ['if', ['==', code, 2], ['if', ['==', kd, 216], [ret, v]]],
                ['if', ['==', code, 3], ['if', ['==', tg, 2], [ret, v]]],
                ['if', ['==', code, 4], ['if', ['==', tg, 3], [ret, v]]],
                ['if', ['==', code, 5], ['if', ['==', tg, 1], [ret, v]]],
                ['if', ['==', code, 6], ['if', ['or', ['==', w, 7], ['==', tg, 1]], [ret, v]]],
                ['if', ['==', code, 7], ['if', ['or', ['==', kd, 104], ['==', kd, 120], ['==', kd, 152]], [ret, v]]],
                ['if', ['==', code, 8], ['if', ['==', kd, 168], [ret, v]]],
                ['if', ['==', code, 9], ['if', ['==', tg, 4], [ret, v]]],
                ['if', ['==', code, 10], ['if', ['==', kd, 200], [ret, v]]],
                ['if', ['==', code, 11], ['if', ['==', kd, 72], [ret, v]]],
                ['if', ['==', code, 12], ['if', ['==', kd, 136], [ret, v]]],
                ['if', ['==', code, 13], ['if', ['==', kd, 56], [ret, v]]],
                ['if', ['==', code, 14], ['if', ['==', kd, 88], [ret, v]]],
                ['if', ['==', code, 15], ['if', ['==', kd, 184], [ret, v]]],
                ['if', ['==', code, 16], ['if', ['==', kd, 248], [ret, v]]],
                ['if', ['==', code, 17], ['if', ['or', ['==', tg, 0], ['==', tg, 6], ['==', kd, 216]], [ret, v]]],
                ['if', ['==', code, 18], ['if', ['==', tg, 6], [ret, v]]],
                ['if', ['==', code, 19], ['if', ['==', kd, 176], [ret, v]]],
                ['if', ['==', code, 20], ['if', ['==', kd, 120], [ret, v]]],
                ['if', ['==', code, 21], ['if', ['==', kd, 152], [ret, v]]],
                ['call-void', "rt_err_type"],
                [ret, v]
            ]
        ]
    ].

%% Wasm replacements for portable runtime routines whose portable bodies need host libc or native stacks.
xa_be_wasm_rt_override_routines() ->
    [
        [routine, "rt_pal_stack_limit_raw", nil, '->', [i64], [attrs, noguard, 'no-tc'], [ret, 266240]],
        [routine, "rt_pal_stack_limit", nil, '->', [i64], [attrs, noguard], [ret, 266240]],
        [
            routine,
            "rt_b_sys_time_ns",
            nil,
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 1],
            [
                'let',
                [[ns, i64, [call, "rt_wasm_clock_ns", 1]]],
                ['if', ['<', ns, 0], [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]],
                ['if', ['==', [sar, [shl, ns, 3], 3], ns], [ret, ['fix-word', [shl, ns, 3]]]],
                [tailcall, "rt_u64_to_val", ns]
            ]
        ],
        [routine, "rt_print_backtrace", nil, '->', [i64], [attrs, noguard], [ret, 0]],
        [routine, "rt_pal_init_fsgsbase", nil, '->', nil, [attrs, noguard, 'no-tc'], [ret]],
        [routine, "rt_sigaction_ign_pipe", nil, '->', nil, [attrs, noguard], [ret]],
        [
            routine,
            "rt_init_main_stk",
            nil,
            '->',
            nil,
            [attrs, noguard],
            [store, i64, ['i64->ptr', ['sym-addr', "rt_main_stk_limit"]], 0, 266240],
            ['tc-store', 'stack-limit', 266240],
            [ret]
        ]
    ].

%% Collect every SSA variable name referenced by a parsed operand (vars, block refs, switch arms) onto acc.
xa_be_wasm_op_vars(Op, Acc) ->
    case (not (is_list(Op) andalso Op =/= [])) of
        true -> Acc;
        false -> case (al_car(Op) =:= var) of
            true -> al_cons(al_nth(1, Op), Acc);
            false -> case (al_car(Op) =:= 'blk-ref') of
                true -> xa_be_wasm_ops_vars(al_nth(2, Op), Acc);
                false -> case is_atom(al_car(Op)) of
                    true -> xa_be_wasm_ops_vars(al_cdr(Op), Acc);
                    false -> xa_be_wasm_ops_vars(Op, Acc)
                end
            end
        end
    end.

%% Collect SSA variable names referenced by a list of operands.
xa_be_wasm_ops_vars(Ops, Acc) ->
    case (not (is_list(Ops) andalso Ops =/= [])) of
        true -> Acc;
        false -> xa_be_wasm_ops_vars(al_cdr(Ops), xa_be_wasm_op_vars(al_car(Ops), Acc))
    end.

%% Collect block-ref target names reachable from an operand tree onto acc.
xa_be_wasm_op_brefs(Op, Acc) ->
    case (not (is_list(Op) andalso Op =/= [])) of
        true -> Acc;
        false -> case (al_car(Op) =:= 'blk-ref') of
            true -> al_cons(al_nth(1, Op), Acc);
            false -> case (al_car(Op) =:= var) of
                true -> Acc;
                false -> case is_atom(al_car(Op)) of
                    true -> xa_be_wasm_ops_brefs(al_cdr(Op), Acc);
                    false -> xa_be_wasm_ops_brefs(Op, Acc)
                end
            end
        end
    end.

%% Collect block-ref target names from a list of operands.
xa_be_wasm_ops_brefs(Ops, Acc) ->
    case (not (is_list(Ops) andalso Ops =/= [])) of
        true -> Acc;
        false -> xa_be_wasm_ops_brefs(al_cdr(Ops), xa_be_wasm_op_brefs(al_car(Ops), Acc))
    end.

%% Return the successor block names of a terminator (empty for ret/tailcall/trap/unreachable).
xa_be_wasm_term_succs(Tm) ->
    case (Tm =:= nil orelse Tm =:= []) of
        true -> nil;
        false -> lists:reverse(xa_be_wasm_ops_brefs(xa_air_term_args(Tm), nil))
    end.

%% Return the AIR type string of a value name from the function value table (defaults to "val").
xa_be_wasm_vty(Name, Valtbl) ->
    E = case (Valtbl =:= nil orelse Valtbl =:= []) of
        true -> nil;
        false -> maps:get(Name, Valtbl, nil)
    end,
    case (E =:= nil orelse E =:= []) of
        true -> "val";
        false -> xa_be_wasm_tyname(al_nth(1, E))
    end.

%% Test whether a value name is GC-traced (AIR type val).
xa_be_wasm_val_p(Name, Valtbl) ->
    (xa_be_wasm_vty(Name, Valtbl) =:= "val").

%% Runtime routines proven not to collect (wasm intrinsics, sys emulation, and the AArch64 kit's nogc list).
xa_be_wasm_rt_nogc_p(Nm) ->
    case ((al_len(Nm) >= 8) andalso
        (al_sub(Nm, 0, 8) =:= "rt_wasm_") andalso
        (not (Nm =:= "rt_wasm_retguard"))) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (Nm =:= "rt_rem_slot") of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    xa_be_a64_rt_nogc_p(Nm)
            end
    end.

%% Classify whether an instruction is a GC safepoint (may allocate or move objects).
xa_be_wasm_safepoint_p(Ins) ->
    Op = al_str(xa_air_inst_op(Ins)),
    Args = xa_air_inst_args(Ins),
    case ((Op =:= "call") orelse
        (Op =:= "call.u") orelse
        (Op =:= "call.clo") orelse
        (Op =:= "h.mv.call") orelse
        (Op =:= "call.ext") orelse
        (Op =:= "l.alloc") orelse
        (Op =:= "l.alloc.fill") orelse
        (Op =:= "h.arena.enter") orelse
        (Op =:= "h.arena.exit")) of
        true -> true;
        false -> case (Op =:= "h.clo.new") of
            true -> (xa_list_len(Args) > 1);
            false -> case (Op =:= "call.rt") of
                true -> Nm = xa_air_v_callee_name(Args),
                (not (is_list(Nm) andalso al_truthy(xa_be_wasm_rt_nogc_p(Nm))));
                false -> nil
            end
        end
    end.

%% Val operands that must survive (be reloaded after) a safepoint because the op consumes them after allocating.
xa_be_wasm_post_uses(Ins, Valtbl) ->
    Op = al_str(xa_air_inst_op(Ins)),
    Args = xa_air_inst_args(Ins),
    case (Op =:= "h.clo.new") of
        true -> xa_be_wasm_filter_vals(xa_be_wasm_ops_vars(al_cdr(Args), nil), Valtbl, nil);
        false -> case (Op =:= "l.alloc.fill") of
            true -> xa_be_wasm_filter_vals(xa_be_wasm_ops_vars(al_cdr(al_cdr(Args)), nil), Valtbl, nil);
            false -> nil
        end
    end.

%% Keep only val-typed names from a list.
xa_be_wasm_filter_vals(Names, Valtbl, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false -> case al_truthy(xa_be_wasm_val_p(al_car(Names), Valtbl)) of
            true -> xa_be_wasm_filter_vals(al_cdr(Names), Valtbl, al_cons(al_car(Names), Acc));
            false -> xa_be_wasm_filter_vals(al_cdr(Names), Valtbl, Acc)
        end
    end.

%% Add a list of names to a set map.
xa_be_wasm_set_add_list(Names, M) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> M;
        false -> xa_be_wasm_set_add_list(al_cdr(Names), al_put(M, al_car(Names), true))
    end.

%% Remove a list of names from a set map.
xa_be_wasm_set_del_list(Names, M) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> M;
        false -> xa_be_wasm_set_del_list(al_cdr(Names), maps:remove(al_car(Names), M))
    end.

%% Union of set maps b into a.
xa_be_wasm_set_union(A, B) ->
    xa_be_wasm_set_add_list(maps:keys(B), A).

%% Names of an instruction's destinations.
xa_be_wasm_dst_names(Dsts, Acc) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_be_wasm_dst_names(al_cdr(Dsts), al_cons(xa_air_v_dst_name(al_car(Dsts)), Acc))
    end.

%% Names of a block's parameters.
xa_be_wasm_param_names(Ps, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_be_wasm_param_names(al_cdr(Ps), al_cons(xa_air_v_param_name(al_car(Ps)), Acc))
    end.

%% Compute (gen . kill) val sets of one block (gen = upward-exposed val uses).
xa_be_wasm_blk_genkill(Blk, Valtbl) ->
    Insts = xa_air_blk_insts(Blk),
    Kill0 = xa_be_wasm_set_add_list(xa_be_wasm_param_names(xa_air_blk_params(Blk), nil), #{}),
    R = xa_be_wasm_genkill_loop(Insts, 0, xa_air_v_ninsts(Insts), Valtbl, #{}, Kill0),
    Tm = xa_air_blk_term(Blk),
    Tuses = case (Tm =:= nil orelse Tm =:= []) of
        true -> nil;
        false -> xa_be_wasm_filter_vals(xa_be_wasm_ops_vars(xa_air_term_args(Tm), nil), Valtbl, nil)
    end,
    Gen = xa_be_wasm_gen_add(Tuses, al_cdr(R), al_car(R)),
    al_cons(Gen, al_cdr(R)).

%% Add uses not yet killed to gen.
xa_be_wasm_gen_add(Uses, Kill, Gen) ->
    case (Uses =:= nil orelse Uses =:= []) of
        true -> Gen;
        false -> case (not al_null(maps:get(al_car(Uses), Kill, nil))) of
            true -> xa_be_wasm_gen_add(al_cdr(Uses), Kill, Gen);
            false -> xa_be_wasm_gen_add(al_cdr(Uses), Kill, al_put(Gen, al_car(Uses), true))
        end
    end.

%% Walk a block's instructions forward accumulating (gen . kill).
xa_be_wasm_genkill_loop(Insts, I, N, Valtbl, Gen, Kill) ->
    case (I >= N) of
        true -> al_cons(Gen, Kill);
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Uses = xa_be_wasm_filter_vals(xa_be_wasm_ops_vars(xa_air_inst_args(Ins), nil), Valtbl, nil),
            Gen1 = xa_be_wasm_gen_add(Uses, Kill, Gen),
            Kill1 = xa_be_wasm_set_add_list(xa_be_wasm_dst_names(xa_air_inst_dsts(Ins), nil), Kill),
            xa_be_wasm_genkill_loop(Insts, al_wrap((I + 1)), N, Valtbl, Gen1, Kill1)
    end.

%% Build per-block vectors: names, succ index lists, gen and kill sets.
xa_be_wasm_cfg_info(Blks, Valtbl) ->
    N = xa_air_v_nblks(Blks),
    Bidx = xa_be_wasm_bidx_loop(Blks, 0, N, #{}),
    [N, Bidx, xa_be_wasm_blk_infos(Blks, 0, N, Bidx, Valtbl, #{})].

%% Map block names to dispatcher indices.
xa_be_wasm_bidx_loop(Blks, I, N, M) ->
    case (I >= N) of
        true -> M;
        false ->
            xa_be_wasm_bidx_loop(
                Blks,
                al_wrap((I + 1)),
                N,
                al_put(M, xa_air_blk_name(xa_air_v_blk_at(Blks, I)), I)
            )
    end.

%% Per-block (succ-indices gen kill) records as an index-keyed map.
xa_be_wasm_blk_infos(Blks, I, N, Bidx, Valtbl, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            B = xa_air_v_blk_at(Blks, I),
            Succs = xa_be_wasm_names_to_idx(xa_be_wasm_term_succs(xa_air_blk_term(B)), Bidx, nil),
            Gk = xa_be_wasm_blk_genkill(B, Valtbl),
            xa_be_wasm_blk_infos(
                Blks,
                al_wrap((I + 1)),
                N,
                Bidx,
                Valtbl,
                al_put(Acc, I, [Succs, al_car(Gk), al_cdr(Gk)])
            )
    end.

%% Translate block names to indices.
xa_be_wasm_names_to_idx(Names, Bidx, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> lists:reverse(Acc);
        false ->
            I = maps:get(al_car(Names), Bidx, nil),
            case (I =:= nil orelse I =:= []) of
                true -> error(("xa-be-wasm: unknown block target " ++ al_str(al_car(Names))));
                false -> xa_be_wasm_names_to_idx(al_cdr(Names), Bidx, al_cons(I, Acc))
            end
    end.

%% Fetch the live-in set of block i (empty map when not yet computed).
xa_be_wasm_set_of(Livein, I) ->
    S = maps:get(I, Livein, nil),
    case (S =:= nil orelse S =:= []) of
        true -> #{};
        false -> S
    end.

%% Live-out of block i = union of successor live-ins.
xa_be_wasm_live_out(Succs, Livein, Acc) ->
    case (Succs =:= nil orelse Succs =:= []) of
        true -> Acc;
        false ->
            xa_be_wasm_live_out(
                al_cdr(Succs),
                Livein,
                xa_be_wasm_set_union(Acc, xa_be_wasm_set_of(Livein, al_car(Succs)))
            )
    end.

%% One backward sweep of live-in recomputation; returns (changed-p . livein-vec).
xa_be_wasm_live_sweep(Infos, Livein, I, Changed) ->
    case (I < 0) of
        true -> al_cons(Changed, Livein);
        false ->
            Inf = maps:get(I, Infos, nil),
            Out = xa_be_wasm_live_out(al_nth(0, Inf), Livein, #{}),
            In = xa_be_wasm_set_union(al_nth(1, Inf), xa_be_wasm_set_del_list(maps:keys(al_nth(2, Inf)), Out)),
            Old = xa_be_wasm_set_of(Livein, I),
            Same = (al_len(maps:keys(In)) =:= al_len(maps:keys(Old))),
            case al_truthy(Same) of
                true -> xa_be_wasm_live_sweep(Infos, Livein, al_wrap((I - 1)), Changed);
                false -> xa_be_wasm_live_sweep(Infos, al_put(Livein, I, In), al_wrap((I - 1)), true)
            end
    end.

%% Iterate live-in sweeps to a fixed point (sets only grow, so equal sizes mean equal sets).
xa_be_wasm_live_fix(Infos, Livein, N) ->
    R = xa_be_wasm_live_sweep(Infos, Livein, al_wrap((N - 1)), nil),
    case al_truthy(al_car(R)) of
        true -> xa_be_wasm_live_fix(Infos, al_cdr(R), N);
        false -> al_cdr(R)
    end.

%% Backward walk over one block recording, for each safepoint instruction, the val names live across it.
xa_be_wasm_across_blk(Insts, I, Live, Valtbl, Bi, Acc) ->
    case (I < 0) of
        true -> Acc;
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Dn = xa_be_wasm_dst_names(xa_air_inst_dsts(Ins), nil),
            After = xa_be_wasm_set_del_list(Dn, Live),
            Acc1 = case al_truthy(xa_be_wasm_safepoint_p(Ins)) of
                true ->
                    Xs = xa_be_wasm_set_add_list(xa_be_wasm_post_uses(Ins, Valtbl), After),
                    al_put(Acc, al_wrap((al_wrap((Bi * 100000)) + I)), maps:keys(Xs));
                false -> Acc
            end,
            Uses = xa_be_wasm_filter_vals(xa_be_wasm_ops_vars(xa_air_inst_args(Ins), nil), Valtbl, nil),
            Before = xa_be_wasm_set_add_list(Uses, After),
            xa_be_wasm_across_blk(Insts, al_wrap((I - 1)), Before, Valtbl, Bi, Acc1)
    end.

%% Compute the across map (key bi*100000+ii -> val names) over all blocks.
xa_be_wasm_across_all(Blks, Infos, Livein, I, N, Valtbl, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            B = xa_air_v_blk_at(Blks, I),
            Inf = maps:get(I, Infos, nil),
            Out = xa_be_wasm_live_out(al_nth(0, Inf), Livein, #{}),
            Tm = xa_air_blk_term(B),
            Tuses = case (Tm =:= nil orelse Tm =:= []) of
                true -> nil;
                false -> xa_be_wasm_filter_vals(xa_be_wasm_ops_vars(xa_air_term_args(Tm), nil), Valtbl, nil)
            end,
            Live = xa_be_wasm_set_add_list(Tuses, Out),
            Insts = xa_air_blk_insts(B),
            xa_be_wasm_across_all(
                Blks,
                Infos,
                Livein,
                al_wrap((I + 1)),
                N,
                Valtbl,
                xa_be_wasm_across_blk(Insts, al_wrap((xa_air_v_ninsts(Insts) - 1)), Live, Valtbl, I, Acc)
            )
    end.

%% Assign one shadow slot per val name appearing in any across set, returning (slot-map . K).
xa_be_wasm_assign_slots(Keys, Across, M, K) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> al_cons(M, K);
        false ->
            R = xa_be_wasm_assign_names(maps:get(al_car(Keys), Across, nil), M, K),
            xa_be_wasm_assign_slots(al_cdr(Keys), Across, al_car(R), al_cdr(R))
    end.

%% Assign slots to fresh names.
xa_be_wasm_assign_names(Names, M, K) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> al_cons(M, K);
        false -> case (not al_null(maps:get(al_car(Names), M, nil))) of
            true -> xa_be_wasm_assign_names(al_cdr(Names), M, K);
            false -> xa_be_wasm_assign_names(al_cdr(Names), al_put(M, al_car(Names), K), al_wrap((K + 1)))
        end
    end.

%% Local index of an SSA value in the current function (error when unknown).
xa_be_wasm_loc(Name, Fx) ->
    I = maps:get(Name, maps:get("loc", Fx, nil), nil),
    case (I =:= nil orelse I =:= []) of
        true -> error(("xa-be-wasm: unknown SSA value " ++ al_str(Name) ++ " in " ++ al_str(maps:get("name", Fx, nil))));
        false -> I
    end.

%% Wasm valtype of an SSA value's local.
xa_be_wasm_lvt(Name, Fx) ->
    V = maps:get(Name, maps:get("lvt", Fx, nil), nil),
    case (V =:= nil orelse V =:= []) of
        true -> 126;
        false -> V
    end.

%% Convert the value on the wasm stack from valtype `from` to valtype `to` (bit-preserving moves).
xa_be_wasm_conv(From, To, Acc) ->
    case (From =:= To) of
        true -> Acc;
        false -> case ((From =:= 127) andalso (To =:= 126)) of
            true -> al_cons(173, Acc);
            false -> case ((From =:= 126) andalso (To =:= 127)) of
                true -> al_cons(167, Acc);
                false -> case ((From =:= 126) andalso (To =:= 124)) of
                    true -> al_cons(191, Acc);
                    false -> case ((From =:= 124) andalso (To =:= 126)) of
                        true -> al_cons(189, Acc);
                        false -> case ((From =:= 126) andalso (To =:= 125)) of
                            true -> [190 | al_cons(167, Acc)];
                            false -> case ((From =:= 125) andalso (To =:= 126)) of
                                true -> [172 | al_cons(188, Acc)];
                                false -> case ((From =:= 127) andalso (To =:= 125)) of
                                    true -> al_cons(190, Acc);
                                    false -> case ((From =:= 125) andalso (To =:= 127)) of
                                        true -> al_cons(188, Acc);
                                        false -> case ((From =:= 124) andalso (To =:= 125)) of
                                            true -> al_cons(182, Acc);
                                            false -> case ((From =:= 125) andalso (To =:= 124)) of
                                                true -> al_cons(187, Acc);
                                                false -> case ((From =:= 127) andalso (To =:= 124)) of
                                                    true -> [191 | al_cons(173, Acc)];
                                                    false -> case ((From =:= 124) andalso (To =:= 127)) of
                                                        true -> [167 | al_cons(189, Acc)];
                                                        false -> error(("xa-be-wasm: unsupported value conversion " ++ al_str(From) ++ " -> " ++ al_str(To)))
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

%% Load an 8-byte cell at a data label (`i32.const addr; i64.load`).
xa_be_wasm_load_cell(Lbl, Acc) ->
    xa_obj_wasm_mem(41, 3, 0, xa_be_wasm_addr32(Lbl, 0, Acc)).

%% Decode an imm-f payload string into its IEEE-754 64-bit pattern.
xa_be_wasm_fbits(A1) ->
    Sp = xa_be_a64_float_special_bits(A1),
    case (not (Sp =:= nil orelse Sp =:= [])) of
        true -> Sp;
        false -> case al_truthy(xa_air_hex_imm_p(A1)) of
            true -> xa_be_a64_parse_hex_i64(A1);
            false -> xa_be_a64_f64_to_bits(al_f64(A1))
        end
    end.

%% Allocate a fresh data label with prefix through the cmod id counter, returning (lbl . mc).
xa_be_wasm_new_lbl(Pfx, Mc) ->
    Lp = xa_cmod_next_id(maps:get("cmod", Mc, nil)),
    Cm = al_cdr(Lp),
    al_cons(xa_obj_sym(Pfx, al_car(Lp), Cm), al_put(Mc, "cmod", Cm)).

%% Append one data IR record to the cmod data section held in mc.
xa_be_wasm_emit_data(Rec, Mc) ->
    al_put(Mc, "cmod", xa_cmod_emit_data(Rec, maps:get("cmod", Mc, nil))).

%% Push a boxed f64 constant (static 16-byte box object, tag 5) as an i64 val.
xa_be_wasm_static_f64_box(Bits, Mc, Acc) ->
    Lp = xa_be_wasm_new_lbl("xbw_df64_", Mc),
    Lbl = al_car(Lp),
    Mc1 = begin
        _Th1 = al_cdr(Lp),
        _Th2 = xa_be_wasm_emit_data([50], _Th1),
        _Th3 = xa_be_wasm_emit_data([0, Lbl], _Th2),
        _Th4 = xa_be_wasm_emit_data([46, 4312], _Th3),
        xa_be_wasm_emit_data([46, Bits], _Th4)
    end,
    al_cons(xa_be_wasm_addr64(Lbl, 5, Acc), Mc1).

%% Push a static string object pointer (tag 2), using the empty-string singleton for "".
xa_be_wasm_str_const(S, Mc, Acc) ->
    case (al_len(S) =:= 0) of
        true -> al_cons(xa_be_wasm_load_cell("rt_val_empty_str", Acc), Mc);
        false ->
            Pr = xa_cmod_intern_str(S, maps:get("cmod", Mc, nil)),
            Cm = al_cdr(Pr),
            Lbl = xa_obj_sym("xstr_", al_car(Pr), Cm),
            al_cons(xa_be_wasm_addr64(Lbl, 2, Acc), al_put(Mc, "cmod", Cm))
    end.

%% Push an interned symbol value (loaded from its startup-initialized xsym_ slot, or rt_val_t for t).
xa_be_wasm_sym_const(S, Mc, Acc) ->
    Low = string:lowercase(S),
    case (Low =:= "t") of
        true -> al_cons(xa_be_wasm_load_cell("rt_val_t", Acc), Mc);
        false ->
            Pr = xa_cmod_intern_sym(Low, maps:get("cmod", Mc, nil)),
            Cm = al_cdr(Pr),
            Lbl = xa_obj_sym("xsym_", al_car(Pr), Cm),
            al_cons(xa_be_wasm_load_cell(Lbl, Acc), al_put(Mc, "cmod", Cm))
    end.

%% Push an integer as a tagged val: inline fixnum or a startup-parsed BigInt slot.
xa_be_wasm_int_val(N, Mc, Acc) ->
    case al_truthy(xa_be_a64_fixnum_fits(N)) of
        true -> al_cons(xa_obj_wasm_i64_const((N * 8), Acc), Mc);
        false ->
            Pr = xa_cmod_intern_big(number_to_string(N), maps:get("cmod", Mc, nil)),
            Cm = al_cdr(Pr),
            Lbl = xa_obj_sym("xbig_", al_car(Pr), Cm),
            al_cons(xa_be_wasm_load_cell(Lbl, Acc), al_put(Mc, "cmod", Cm))
    end.

%% Push a static typed-vector object (u8/i32/i64) built from payload as a tagged val.
xa_be_wasm_tvec_const(Kind, Payload, Mc, Acc) ->
    Lp = xa_be_wasm_new_lbl("xbw_dtv_", Mc),
    Lbl = al_car(Lp),
    Xs = case (Payload =:= nil orelse Payload =:= []) of
        true -> nil;
        false -> xa_be_a64_vec_to_list(Payload)
    end,
    N = xa_list_len(Xs),
    Knum = case (Kind =:= "u8-vec") of
        true -> 248;
        false -> case (Kind =:= "i32-vec") of
            true -> 184;
            false -> 136
        end
    end,
    Eb = case (Kind =:= "u8-vec") of
        true -> 1;
        false -> case (Kind =:= "i32-vec") of
            true -> 4;
            false -> 8
        end
    end,
    Aligned = xa_be_a64_align_up((16 + (N * Eb)), 8),
    Hdr = (Knum + (Aligned * 256)),
    Mc1 = begin
        _Th1 = al_cdr(Lp),
        _Th2 = xa_be_wasm_emit_data([50], _Th1),
        _Th3 = xa_be_wasm_emit_data([0, Lbl], _Th2),
        _Th4 = xa_be_wasm_emit_data([46, Hdr], _Th3),
        xa_be_wasm_emit_data([46, N], _Th4)
    end,
    Cm = maps:get("cmod", Mc1, nil),
    Cm2 = case (Kind =:= "u8-vec") of
        true -> xa_be_a64_emit_byte_list_data(Xs, Cm);
        false -> case (Kind =:= "i32-vec") of
            true -> xa_be_a64_emit_i32_list_data(Xs, Cm);
            false -> xa_be_a64_emit_i64_list_data(Xs, Cm)
        end
    end,
    al_cons(xa_be_wasm_addr64(Lbl, 5, Acc), al_put(Mc1, "cmod", Cm2)).

%% Push the value of a (data LABEL) operand according to its data-map kind (port of the AArch64 kit's rules).
xa_be_wasm_data_const(Lbl, Boxed, Fx, Mc, Acc) ->
    Dm = maps:get("dm", Fx, nil),
    Entry = case (Dm =:= nil orelse Dm =:= []) of
        true -> nil;
        false -> maps:get(Lbl, Dm, nil)
    end,
    case (Entry =:= nil orelse Entry =:= []) of
        true -> error(("unsupported on wasm32: unresolved AIR data label " ++ al_str(Lbl)));
        false ->
            Kind = al_nth(0, Entry),
            Payload = al_nth(1, Entry),
            case (Kind =:= "string") of
                true -> xa_be_wasm_str_const(Payload, Mc, Acc);
                false -> case (Kind =:= "bytes") of
                    true -> case is_list(Payload) of
                        true -> xa_be_wasm_str_const(Payload, Mc, Acc);
                        false -> xa_be_wasm_str_const(xa_be_wasm_bytes_to_str(xa_be_a64_vec_to_list(Payload), nil), Mc, Acc)
                    end;
                    false -> case (Kind =:= "raw") of
                        true -> case is_number(Payload) of
                            true -> al_cons(xa_obj_wasm_i64_const(Payload, Acc), Mc);
                            false -> case is_list(Payload) of
                                true -> Lp = xa_be_wasm_new_lbl("xbw_dr_", Mc),
                                L2 = al_car(Lp),
                                Mc1 = al_cdr(Lp),
                                Cm = xa_be_a64_emit_raw_str_data(L2, Payload, maps:get("cmod", Mc1, nil)),
                                al_cons(xa_be_wasm_addr64(L2, 0, Acc), al_put(Mc1, "cmod", Cm));
                                false -> case ((is_list(Payload) andalso Payload =/= []) orelse
                                    (is_tuple(Payload) andalso element(1, Payload) =:= al_vec)) of
                                    true -> Lp_1 = xa_be_wasm_new_lbl("xbw_dr_", Mc),
                                    L2_1 = al_car(Lp_1),
                                    Mc1_1 = begin
                                        _Th1 = al_cdr(Lp_1),
                                        _Th2 = xa_be_wasm_emit_data([50], _Th1),
                                        xa_be_wasm_emit_data([0, L2_1], _Th2)
                                    end,
                                    Cm_1 = xa_be_a64_emit_byte_list_data(xa_be_a64_vec_to_list(Payload), maps:get("cmod", Mc1_1, nil)),
                                    al_cons(xa_be_wasm_addr64(L2_1, 0, Acc), al_put(Mc1_1, "cmod", Cm_1));
                                    false -> al_cons(xa_obj_wasm_i64_const(0, Acc), Mc)
                                end
                            end
                        end;
                        false -> case (Kind =:= "symbol") of
                            true -> xa_be_wasm_sym_const(al_str(Payload), Mc, Acc);
                            false -> case (Kind =:= "bigint") of
                                true -> Dec = case is_list(Payload) of
                                    true -> Payload;
                                    false -> number_to_string(Payload)
                                end,
                                Pr = xa_cmod_intern_big(Dec, maps:get("cmod", Mc, nil)),
                                Cm_2 = al_cdr(Pr),
                                al_cons(xa_be_wasm_load_cell(xa_obj_sym("xbig_", al_car(Pr), Cm_2), Acc), al_put(Mc, "cmod", Cm_2));
                                false -> case (Kind =:= "f64") of
                                    true -> Bits = xa_be_wasm_fbits(
                                        case is_float(Payload) of
                                            true -> al_str(Payload);
                                            false -> al_str(Payload)
                                        end
                                    ),
                                    case al_truthy(Boxed) of
                                        true -> xa_be_wasm_static_f64_box(Bits, Mc, Acc);
                                        false -> al_cons(xa_obj_wasm_i64_const(Bits, Acc), Mc)
                                    end;
                                    false -> case ((Kind =:= "u8-vec") orelse (Kind =:= "i32-vec") orelse (Kind =:= "i64-vec")) of
                                        true -> xa_be_wasm_tvec_const(Kind, Payload, Mc, Acc);
                                        false -> case ((Kind =:= "pair") orelse (Kind =:= "vec") orelse (Kind =:= "map")) of
                                            true -> Qv = xa_be_a64_norm_qval(Payload),
                                            Pr_1 = xa_cmod_add_quote(Qv, maps:get("cmod", Mc, nil)),
                                            Cm_3 = al_cdr(Pr_1),
                                            al_cons(xa_be_wasm_load_cell(xa_obj_sym("xq_", al_car(Pr_1), Cm_3), Acc), al_put(Mc, "cmod", Cm_3));
                                            false -> al_cons(xa_obj_wasm_i64_const(7, Acc), Mc)
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Convert a list of byte integers into a byte string.
xa_be_wasm_bytes_to_str(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false -> xa_be_wasm_bytes_to_str(al_cdr(Xs), al_cons(bytes_byte(al_car(Xs)), Acc))
    end.

%% Push operand `op` converted to valtype `want` (126/127/124/125/123); `boxed` selects val immediates
%% (fixnum ints, boxed floats) as for h.const. Returns (acc . mc).
xa_be_wasm_op(Op, Want, Boxed, Fx, Mc, Acc) ->
    Tag = xa_air_v_op_tag(Op),
    A1 = xa_air_v_op_arg1(Op),
    case (Tag =:= var) of
        true -> al_cons(xa_be_wasm_conv(xa_be_wasm_lvt(A1, Fx), Want, xa_obj_wasm_local_get(xa_be_wasm_loc(A1, Fx), Acc)), Mc);
        false -> case (Tag =:= 'imm-i') of
            true -> case al_truthy(Boxed) of
                true -> R = xa_be_wasm_int_val(A1, Mc, Acc),
                al_cons(xa_be_wasm_conv(126, Want, al_car(R)), al_cdr(R));
                false -> case (Want =:= 127) of
                    true -> al_cons(xa_obj_wasm_i32_const(A1, Acc), Mc);
                    false -> case (Want =:= 124) of
                        true -> al_cons(xa_obj_wasm_f64_const_bits(xa_be_a64_f64_to_bits(al_f64(A1)), Acc), Mc);
                        false -> case (Want =:= 125) of
                            true -> al_cons(al_cons(182, xa_obj_wasm_f64_const_bits(xa_be_a64_f64_to_bits(al_f64(A1)), Acc)), Mc);
                            false -> al_cons(xa_obj_wasm_i64_const(A1, Acc), Mc)
                        end
                    end
                end
            end;
            false -> case (Tag =:= 'imm-f') of
                true -> Bits = xa_be_wasm_fbits(A1),
                case al_truthy(Boxed) of
                    true -> R_1 = xa_be_wasm_static_f64_box(Bits, Mc, Acc),
                    al_cons(xa_be_wasm_conv(126, Want, al_car(R_1)), al_cdr(R_1));
                    false -> case (Want =:= 124) of
                        true -> al_cons(xa_obj_wasm_f64_const_bits(Bits, Acc), Mc);
                        false -> case (Want =:= 125) of
                            true -> al_cons(al_cons(182, xa_obj_wasm_f64_const_bits(Bits, Acc)), Mc);
                            false -> case (Want =:= 127) of
                                true -> al_cons(xa_obj_wasm_i32_const(al_mod(Bits, 4294967296), Acc), Mc);
                                false -> al_cons(xa_obj_wasm_i64_const(Bits, Acc), Mc)
                            end
                        end
                    end
                end;
                false -> case (Tag =:= 'imm-nil') of
                    true -> al_cons(xa_be_wasm_conv(126, Want, xa_obj_wasm_i64_const(7, Acc)), Mc);
                    false -> case (Tag =:= 'imm-t') of
                        true -> al_cons(xa_be_wasm_conv(126, Want, xa_be_wasm_load_cell("rt_val_t", Acc)), Mc);
                        false -> case (Tag =:= 'imm-sym') of
                            true -> R_2 = xa_be_wasm_sym_const(al_str(A1), Mc, Acc),
                            al_cons(xa_be_wasm_conv(126, Want, al_car(R_2)), al_cdr(R_2));
                            false -> case (Tag =:= 'imm-str') of
                                true -> R_3 = xa_be_wasm_str_const(A1, Mc, Acc),
                                al_cons(xa_be_wasm_conv(126, Want, al_car(R_3)), al_cdr(R_3));
                                false -> case (Tag =:= 'imm-data') of
                                    true -> R_4 = xa_be_wasm_data_const(A1, Boxed, Fx, Mc, Acc),
                                    al_cons(xa_be_wasm_conv(126, Want, al_car(R_4)), al_cdr(R_4));
                                    false -> error(("xa-be-wasm: unsupported operand " ++ al_str(Op)))
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Push a list of operands converted to the given valtype list (raw immediates).
xa_be_wasm_ops(Ops, Wants, Fx, Mc, Acc) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> al_cons(Acc, Mc);
        false -> case (Wants =:= nil orelse Wants =:= []) of
            true -> error(("xa-be-wasm: too many call arguments in " ++ al_str(maps:get("name", Fx, nil))));
            false -> R = xa_be_wasm_op(al_car(Ops), al_car(Wants), nil, Fx, Mc, Acc),
            xa_be_wasm_ops(al_cdr(Ops), al_cdr(Wants), Fx, al_cdr(R), al_car(R))
        end
    end.

%% Store the i64/f64/... value on the stack (valtype `from`) into SSA destination `name`.
xa_be_wasm_set(Name, From, Fx, Acc) ->
    xa_obj_wasm_local_set(
        xa_be_wasm_loc(Name, Fx),
        xa_be_wasm_conv(From, xa_be_wasm_lvt(Name, Fx), Acc)
    ).

%% Sign-extend the i64 on the stack to the canonical form of a narrow integer type (no-op for 64-bit types).
xa_be_wasm_wrap(Ty, Acc) ->
    case (Ty =:= "i8") of
        true -> al_cons(194, Acc);
        false -> case (Ty =:= "i16") of
            true -> al_cons(195, Acc);
            false -> case (Ty =:= "i32") of
                true -> al_cons(196, Acc);
                false -> Acc
            end
        end
    end.

%% Byte mask for zero-extending a narrow source type (nil for 64-bit types).
xa_be_wasm_zmask(Ty) ->
    case (Ty =:= "i8") of
        true -> 255;
        false -> case (Ty =:= "i16") of
            true -> 65535;
            false -> case (Ty =:= "i32") of
                true -> 4294967295;
                false -> nil
            end
        end
    end.

%% Byte span of one load or store of AIR memory type ty (i8/b1 1, i16 2, i32/f32 4, vec 16, else 8).
xa_be_wasm_mem_width(Ty) ->
    case ((Ty =:= "i8") orelse (Ty =:= "b1")) of
        true -> 1;
        false -> case (Ty =:= "i16") of
            true -> 2;
            false -> case ((Ty =:= "i32") orelse (Ty =:= "f32")) of
                true -> 4;
                false -> case (Ty =:= "vec") of
                    true -> 16;
                    false -> 8
                end
            end
        end
    end.

%% Turn the i64 address on the stack into a bounds-checked i32 address for an access of nb bytes (its width plus any
%% static memarg offset). An address below 4 KiB, or one whose last byte lies past memory, raises the recoverable
%% memory-fault error (rt_wasm_oob_trap leaves through the exit tag) instead of an uncatchable wasm trap, so export-c
%% wrappers still unwind their shadow frames, arenas and FFI buffers. The test is (addr - 4096) >u ($memlim4k - nb);
%% $memlim4k is always far above nb, so the right side cannot wrap.
xa_be_wasm_chk_addr(Nb, Fx, Mc, Acc) ->
    Ta = maps:get("ta", Fx, nil),
    _Th1 = Acc,
    _Th2 = xa_obj_wasm_local_tee(Ta, _Th1),
    _Th3 = xa_obj_wasm_i64_const(4096, _Th2),
    _Th4 = xa_obj_wasm_op(125, _Th3),
    _Th5 = xa_obj_wasm_global_get(xa_be_wasm_g_memlim(), _Th4),
    _Th6 = xa_be_wasm_chk_span(Nb, _Th5),
    _Th7 = xa_obj_wasm_if(64, _Th6),
    _Th8 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_wasm_oob_trap", Mc), _Th7),
    _Th9 = xa_obj_wasm_unreachable(_Th8),
    _Th10 = xa_obj_wasm_end(_Th9),
    _Th11 = xa_obj_wasm_local_get(Ta, _Th10),
    xa_obj_wasm_op(167, _Th11).

%% Finish the bounds compare of xa-be-wasm-chk-addr ($memlim4k is on the stack above addr - 4096): a one-byte access
%% traps on (addr - 4096) >=u $memlim4k, a wider one on (addr - 4096) >u ($memlim4k - nb).
xa_be_wasm_chk_span(Nb, Acc) ->
    case (Nb =< 1) of
        true -> xa_obj_wasm_op(90, Acc);
        false ->
            _Th1 = Acc,
            _Th2 = xa_obj_wasm_i64_const(Nb, _Th1),
            _Th3 = xa_obj_wasm_op(125, _Th2),
            xa_obj_wasm_op(86, _Th3)
    end.

%% Raise the memory-fault error unless [ta, ta + n) stays inside linear memory, given that xa-be-wasm-chk-addr has just
%% accepted ta and the i64 local n holds a count already known to be <= $memlim4k (so the sum cannot wrap).
xa_be_wasm_chk_range(N, Fx, Mc, Acc) ->
    _Th1 = Acc,
    _Th2 = xa_obj_wasm_local_get(maps:get("ta", Fx, nil), _Th1),
    _Th3 = xa_obj_wasm_i64_const(4096, _Th2),
    _Th4 = xa_obj_wasm_op(125, _Th3),
    _Th5 = xa_obj_wasm_local_get(N, _Th4),
    _Th6 = xa_obj_wasm_op(124, _Th5),
    _Th7 = xa_obj_wasm_global_get(xa_be_wasm_g_memlim(), _Th6),
    _Th8 = xa_obj_wasm_op(86, _Th7),
    _Th9 = xa_obj_wasm_if(64, _Th8),
    _Th10 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_wasm_oob_trap", Mc), _Th9),
    _Th11 = xa_obj_wasm_unreachable(_Th10),
    xa_obj_wasm_end(_Th11).

%% Push the i32 address base + off (both operands, off typically immediate), checked for an nb-byte access.
xa_be_wasm_addr(Base, Off, Nb, Fx, Mc, Acc) ->
    R0 = xa_be_wasm_op(Base, 126, nil, Fx, Mc, Acc),
    R1 = case ((xa_air_v_op_tag(Off) =:= 'imm-i') andalso (xa_air_v_op_arg1(Off) == 0)) of
        true -> R0;
        false ->
            R = xa_be_wasm_op(Off, 126, nil, Fx, al_cdr(R0), al_car(R0)),
            al_cons(al_cons(124, al_car(R)), al_cdr(R))
    end,
    al_cons(xa_be_wasm_chk_addr(Nb, Fx, al_cdr(R1), al_car(R1)), al_cdr(R1)).

%% Push the i32 address base + idx*scale + off, checked for an nb-byte access.
xa_be_wasm_addrx(Base, Idx, Scale, Off, Nb, Fx, Mc, Acc) ->
    R0 = xa_be_wasm_op(Base, 126, nil, Fx, Mc, Acc),
    R1 = xa_be_wasm_op(Idx, 126, nil, Fx, al_cdr(R0), al_car(R0)),
    R2 = xa_be_wasm_op(Scale, 126, nil, Fx, al_cdr(R1), al_car(R1)),
    A2 = [124 | al_cons(126, al_car(R2))],
    R3 = xa_be_wasm_op(Off, 126, nil, Fx, al_cdr(R2), A2),
    al_cons(xa_be_wasm_chk_addr(Nb, Fx, al_cdr(R3), al_cons(124, al_car(R3))), al_cdr(R3)).

%% Emit a typed load from the i32 address on the stack, leaving the value in its natural valtype.
xa_be_wasm_load_ty(Ty, Acc) ->
    case (Ty =:= "f64") of
        true -> xa_obj_wasm_mem(43, 3, 0, Acc);
        false -> case (Ty =:= "f32") of
            true -> xa_obj_wasm_mem(42, 2, 0, Acc);
            false -> case (Ty =:= "i32") of
                true -> xa_obj_wasm_mem(52, 2, 0, Acc);
                false -> case (Ty =:= "i16") of
                    true -> xa_obj_wasm_mem(50, 1, 0, Acc);
                    false -> case (Ty =:= "i8") of
                        true -> xa_obj_wasm_mem(48, 0, 0, Acc);
                        false -> case (Ty =:= "b1") of
                            true -> _Th1 = Acc,
                            _Th2 = xa_obj_wasm_mem(45, 0, 0, _Th1),
                            _Th3 = xa_obj_wasm_i32_const(0, _Th2),
                            xa_obj_wasm_op(71, _Th3);
                            false -> case (Ty =:= "vec") of
                                true -> xa_obj_wasm_uleb(0, xa_obj_wasm_uleb(4, xa_obj_wasm_uleb(0, al_cons(253, Acc))));
                                false -> xa_obj_wasm_mem(41, 3, 0, Acc)
                            end
                        end
                    end
                end
            end
        end
    end.

%% Emit a typed store of (i32 address, value) on the stack.
xa_be_wasm_store_ty(Ty, Acc) ->
    case (Ty =:= "f64") of
        true -> xa_obj_wasm_mem(57, 3, 0, Acc);
        false -> case (Ty =:= "f32") of
            true -> xa_obj_wasm_mem(56, 2, 0, Acc);
            false -> case (Ty =:= "i32") of
                true -> xa_obj_wasm_mem(62, 2, 0, Acc);
                false -> case (Ty =:= "i16") of
                    true -> xa_obj_wasm_mem(61, 1, 0, Acc);
                    false -> case (Ty =:= "i8") of
                        true -> xa_obj_wasm_mem(60, 0, 0, Acc);
                        false -> case (Ty =:= "b1") of
                            true -> xa_obj_wasm_mem(58, 0, 0, Acc);
                            false -> case (Ty =:= "vec") of
                                true -> xa_obj_wasm_uleb(0, xa_obj_wasm_uleb(4, xa_obj_wasm_uleb(11, al_cons(253, Acc))));
                                false -> xa_obj_wasm_mem(55, 3, 0, Acc)
                            end
                        end
                    end
                end
            end
        end
    end.

%% Valtype produced by xa-be-wasm-load-ty for an AIR memory type.
xa_be_wasm_mem_vt(Ty) ->
    case (Ty =:= "f64") of
        true -> 124;
        false -> case (Ty =:= "f32") of
            true -> 125;
            false -> case (Ty =:= "b1") of
                true -> 127;
                false -> case (Ty =:= "vec") of
                    true -> 123;
                    false -> 126
                end
            end
        end
    end.

%% Extract the AIR type name of an (imm-type T) first operand, or nil.
xa_be_wasm_imm_type(Args) ->
    case ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')) of
        true -> xa_be_wasm_tyname(xa_air_v_op_arg1(al_car(Args)));
        false -> nil
    end.

%% Look up a callable function's record (idx param-air-types ret-air-types var-results-p) by AIR name.
xa_be_wasm_fn_info(Name, Mc) ->
    maps:get(Name, maps:get("fns", Mc, nil), nil).

%% Allocate (or reuse) the table slot of the closure thunk for function `name`, returning (slot . mc).
xa_be_wasm_thunk_slot(Name, Mc) ->
    Hit = maps:get(Name, maps:get("thunks", Mc, nil), nil),
    case (not (Hit =:= nil orelse Hit =:= [])) of
        true -> al_cons(Hit, Mc);
        false -> case al_null(xa_be_wasm_fn_info(Name, Mc)) of
            true -> error(("xa-be-wasm: address of unknown function " ++ al_str(Name)));
            false -> K = al_wrap((maps:get("nthunk", Mc, nil) + 1)),
            al_cons(K, begin
    _Th1 = Mc,
    _Th2 = xa_be_wasm_mput("nthunk", K, _Th1),
    _Th3 = xa_be_wasm_mput("thunks", al_put(maps:get("thunks", Mc, nil), Name, K), _Th2),
    xa_be_wasm_mput("thunk-ord", al_cons(Name, maps:get("thunk-ord", Mc, nil)), _Th3)
end)
        end
    end.

%% Resolve a code label (xfn_N / runtime routine label) to its AIR function name, or nil for data labels.
xa_be_wasm_code_lbl_name(Lbl, Mc) ->
    Nm = maps:get(Lbl, maps:get("lbl2name", Mc, nil), nil),
    case (not (Nm =:= nil orelse Nm =:= [])) of
        true -> Nm;
        false -> case (not al_null(xa_be_wasm_fn_info(Lbl, Mc))) of
            true -> Lbl;
            false -> nil
        end
    end.

%% Spill the given val names to their shadow slots.
xa_be_wasm_spill(Names, Fx, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            K = maps:get(al_car(Names), maps:get("slots", Fx, nil), nil),
            xa_be_wasm_spill(
                al_cdr(Names),
                Fx,
                begin
                    _Th1 = Acc,
                    _Th2 = xa_obj_wasm_local_get(maps:get("tsb", Fx, nil), _Th1),
                    _Th3 = xa_obj_wasm_local_get(xa_be_wasm_loc(al_car(Names), Fx), _Th2),
                    xa_obj_wasm_mem(55, 3, al_wrap((8 * K)), _Th3)
                end
            )
    end.

%% Reload the given val names from their shadow slots (the GC may have moved them).
xa_be_wasm_reload(Names, Fx, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            K = maps:get(al_car(Names), maps:get("slots", Fx, nil), nil),
            xa_be_wasm_reload(
                al_cdr(Names),
                Fx,
                begin
                    _Th1 = Acc,
                    _Th2 = xa_obj_wasm_local_get(maps:get("tsb", Fx, nil), _Th1),
                    _Th3 = xa_obj_wasm_mem(41, 3, al_wrap((8 * K)), _Th2),
                    _Th4 = xa_obj_wasm_local_set(xa_be_wasm_loc(al_car(Names), Fx), _Th3),
                    _Th5 = xa_obj_wasm_local_get(maps:get("tsb", Fx, nil), _Th4),
                    _Th6 = xa_obj_wasm_i64_const(0, _Th5),
                    xa_obj_wasm_mem(55, 3, al_wrap((8 * K)), _Th6)
                end
            )
    end.

%% Val names live across the safepoint at (bi, ii).
xa_be_wasm_across(Bi, Ii, Fx) ->
    maps:get(al_wrap((al_wrap((Bi * 100000)) + Ii)), maps:get("across", Fx, nil), nil).

%% Store each operand (as an i64 word) into consecutive stage slots starting at frame slot K.
xa_be_wasm_stage(Args, J, Fx, Mc, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> al_cons(Acc, Mc);
        false ->
            A0 = xa_obj_wasm_local_get(maps:get("tsb", Fx, nil), Acc),
            R = xa_be_wasm_op(al_car(Args), 126, nil, Fx, Mc, A0),
            A1 = xa_obj_wasm_mem(55, 3, al_wrap((8 * al_wrap((maps:get("K", Fx, nil) + J)))), al_car(R)),
            xa_be_wasm_stage(al_cdr(Args), al_wrap((J + 1)), Fx, al_cdr(R), A1)
    end.

%% Push the i32 argv pointer of the stage area.
xa_be_wasm_argv32(Fx, Acc) ->
    _Th1 = Acc,
    _Th2 = xa_obj_wasm_local_get(maps:get("tsb", Fx, nil), _Th1),
    _Th3 = xa_obj_wasm_i32_const(al_wrap((8 * maps:get("K", Fx, nil))), _Th2),
    xa_obj_wasm_op(106, _Th3).

%% Clear expired stage roots after their consumer returns, without disturbing the primary result.
xa_be_wasm_clear_stage(N, Fx, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false ->
            _Th1 = Acc,
            _Th2 = xa_be_wasm_argv32(Fx, _Th1),
            _Th3 = xa_obj_wasm_i32_const(0, _Th2),
            _Th4 = xa_obj_wasm_i32_const(al_wrap((N * 8)), _Th3),
            xa_obj_wasm_memory_fill(_Th4)
    end.

%% Store received results: primary (valtype pvt, or none) into dst 0, extras from $mv globals.
xa_be_wasm_recv(Dsts, Pvt, FixedN, Fx, Acc) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true ->
            case (Pvt =:= nil orelse Pvt =:= []) of
                true -> Acc;
                false -> xa_obj_wasm_drop(Acc)
            end;
        false ->
            A0 = case (Pvt =:= nil orelse Pvt =:= []) of
                true -> xa_be_wasm_set(xa_air_v_dst_name(al_car(Dsts)), 126, Fx, xa_obj_wasm_i64_const(7, Acc));
                false -> xa_be_wasm_set(xa_air_v_dst_name(al_car(Dsts)), Pvt, Fx, Acc)
            end,
            xa_be_wasm_recv_extra(al_cdr(Dsts), 1, FixedN, Fx, A0)
    end.

%% Receive extra results k.. from $mv_k (guarded by $mvn unless the callee has a fixed result count > k).
xa_be_wasm_recv_extra(Dsts, K, FixedN, Fx, Acc) ->
    case ((Dsts =:= nil orelse Dsts =:= []) orelse (K > 7)) of
        true -> Acc;
        false ->
            Nm = xa_air_v_dst_name(al_car(Dsts)),
            A1 = case ((not (FixedN =:= nil orelse FixedN =:= [])) andalso (FixedN > K)) of
                true -> xa_obj_wasm_global_get(xa_be_wasm_g_mv(K), Acc);
                false ->
                    _Th1 = Acc,
                    _Th2 = xa_obj_wasm_global_get(xa_be_wasm_g_mvn(), _Th1),
                    _Th3 = xa_obj_wasm_i32_const(K, _Th2),
                    _Th4 = xa_obj_wasm_op(74, _Th3),
                    _Th5 = xa_obj_wasm_if(126, _Th4),
                    _Th6 = xa_obj_wasm_global_get(xa_be_wasm_g_mv(K), _Th5),
                    _Th7 = xa_obj_wasm_else(_Th6),
                    _Th8 = xa_obj_wasm_i64_const(7, _Th7),
                    xa_obj_wasm_end(_Th8)
            end,
            xa_be_wasm_recv_extra(al_cdr(Dsts), al_wrap((K + 1)), FixedN, Fx, xa_be_wasm_set(Nm, 126, Fx, A1))
    end.

%% Wasm param valtypes of a callable record.
xa_be_wasm_info_pvts(Info) ->
    xa_be_wasm_tys_to_vts(al_nth(1, Info), nil).

%% Map a list of AIR types to valtypes.
xa_be_wasm_tys_to_vts(Tys, Acc) ->
    case (Tys =:= nil orelse Tys =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_be_wasm_tys_to_vts(al_cdr(Tys), al_cons(xa_be_wasm_vt(al_car(Tys)), Acc))
    end.

%% Wasm primary result valtype of a callable record (nil when void).
xa_be_wasm_info_rvt(Info) ->
    Rs = al_nth(2, Info),
    case (Rs =:= nil orelse Rs =:= []) of
        true -> nil;
        false -> xa_be_wasm_vt(al_car(Rs))
    end.

%% Fixed result count of a callable record (nil when var-results).
xa_be_wasm_info_nres(Info) ->
    case al_truthy(al_nth(3, Info)) of
        true -> nil;
        false -> xa_list_len(al_nth(2, Info))
    end.

%% Is runtime routine `nm` called with the variadic (argc, argv) ABI?
xa_be_wasm_variadic_p(Nm, Mc) ->
    Info = xa_be_wasm_fn_info(Nm, Mc),
    case (not (Info =:= nil orelse Info =:= [])) of
        true ->
            case al_truthy(xa_be_a64_rt_variadic_p(Nm)) of
                true ->
                    (xa_list_len(al_nth(1, Info)) =:= 2);
                false -> nil
            end;
        false -> nil
    end.

%% Emit a non-tail call to callable `nm` with operands `cargs` (variadic runtime ABI staged in frame slots).
%% Leaves the primary result on the stack; returns (acc mc pvt info).
xa_be_wasm_emit_call_core(Nm, Cargs, Fx, Mc, Acc) ->
    Info = xa_be_wasm_fn_info(Nm, Mc),
    case (Info =:= nil orelse Info =:= []) of
        true -> error(("unsupported on wasm32: call to unknown function " ++ al_str(Nm)));
        false -> case al_truthy(xa_be_wasm_variadic_p(Nm, Mc)) of
            true -> R = xa_be_wasm_stage(Cargs, 0, Fx, Mc, Acc),
            A1 = begin
                _Th1 = al_car(R),
                _Th2 = xa_obj_wasm_i64_const(xa_list_len(Cargs), _Th1),
                _Th3 = xa_be_wasm_argv32(Fx, _Th2),
                _Th4 = xa_obj_wasm_op(173, _Th3),
                xa_obj_wasm_call(al_nth(0, Info), _Th4)
            end,
            [xa_be_wasm_clear_stage(xa_list_len(Cargs), Fx, A1), al_cdr(R), xa_be_wasm_info_rvt(Info), Info];
            false -> Pv = xa_be_wasm_info_pvts(Info),
            _ = case (not (xa_list_len(Pv) =:= xa_list_len(Cargs))) of
                true -> error(("xa-be-wasm: arity mismatch calling " ++ (al_str(Nm) ++ (" from " ++ al_str(maps:get("name", Fx, nil))))));
                false -> true
            end,
            R_1 = xa_be_wasm_ops(Cargs, Pv, Fx, Mc, Acc),
            [xa_obj_wasm_call(al_nth(0, Info), al_car(R_1)), al_cdr(R_1), xa_be_wasm_info_rvt(Info), Info]
        end
    end.

%% Lower call / call.u / call.rt: spill live vals, call, receive results, reload.
xa_be_wasm_emit_call(Ins, Bi, Ii, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    Nm = xa_air_v_callee_name(Args),
    Sp = xa_be_wasm_safepoint_p(Ins),
    Xs = case al_truthy(Sp) of
        true -> xa_be_wasm_across(Bi, Ii, Fx);
        false -> nil
    end,
    A0 = xa_be_wasm_spill(Xs, Fx, Acc),
    Cr = xa_be_wasm_emit_call_core(Nm, al_cdr(Args), Fx, Mc, A0),
    A1 = xa_be_wasm_recv(
        xa_air_inst_dsts(Ins),
        al_nth(2, Cr),
        xa_be_wasm_info_nres(al_nth(3, Cr)),
        Fx,
        al_nth(0, Cr)
    ),
    al_cons(xa_be_wasm_reload(Xs, Fx, A1), al_nth(1, Cr)).

%% Push the closure-call operands (env, argv, argc, table index) for closure operand `clo` with staged args.
xa_be_wasm_clo_callee(Clo, Argc, TailP, Fx, Mc, Acc) ->
    R = xa_be_wasm_op(Clo, 126, nil, Fx, Mc, Acc),
    Ta = maps:get("ta", Fx, nil),
    A1 = begin
        _Th1 = al_car(R),
        _Th2 = xa_obj_wasm_local_tee(Ta, _Th1),
        _Th3 = xa_obj_wasm_i64_const(7, _Th2),
        _Th4 = xa_obj_wasm_op(131, _Th3),
        _Th5 = xa_obj_wasm_i64_const(4, _Th4),
        _Th6 = xa_obj_wasm_op(82, _Th5),
        _Th7 = xa_obj_wasm_if(64, _Th6),
        _Th8 = xa_obj_wasm_call(al_nth(0, xa_be_wasm_fn_info("rt_err_notfn", Mc)), _Th7),
        _Th9 = xa_obj_wasm_unreachable(_Th8),
        _Th10 = xa_obj_wasm_end(_Th9),
        _Th11 = xa_obj_wasm_local_get(Ta, _Th10),
        _Th12 = xa_be_wasm_clo_argv(TailP, Fx, _Th11),
        _Th13 = xa_obj_wasm_i32_const(Argc, _Th12),
        _Th14 = xa_obj_wasm_local_get(Ta, _Th13),
        _Th15 = xa_obj_wasm_i64_const(-8, _Th14),
        _Th16 = xa_obj_wasm_op(131, _Th15),
        _Th17 = xa_be_wasm_chk_addr(16, Fx, Mc, _Th16),
        _Th18 = xa_obj_wasm_mem(41, 3, 8, _Th17),
        xa_obj_wasm_op(167, _Th18)
    end,
    al_cons(A1, al_cdr(R)).

%% Tail calls use a dedicated handoff buffer; ordinary calls retain their counted shadow frame.
xa_be_wasm_clo_argv(TailP, Fx, Acc) ->
    case al_truthy(TailP) of
        true -> xa_be_wasm_addr32("rt_wasm_tail_argv", 0, Acc);
        false -> xa_be_wasm_argv32(Fx, Acc)
    end.

%% Lower call.clo / h.mv.call through the uniform closure signature.
xa_be_wasm_emit_call_clo(Ins, Bi, Ii, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    Cargs = al_cdr(Args),
    Xs = xa_be_wasm_across(Bi, Ii, Fx),
    A0 = xa_be_wasm_spill(Xs, Fx, Acc),
    R1 = xa_be_wasm_stage(Cargs, 0, Fx, Mc, A0),
    R2 = xa_be_wasm_clo_callee(al_car(Args), xa_list_len(Cargs), nil, Fx, al_cdr(R1), al_car(R1)),
    A3 = xa_obj_wasm_call_indirect(xa_be_wasm_clo_type(), al_car(R2)),
    A4 = xa_be_wasm_recv(
        xa_air_inst_dsts(Ins),
        126,
        nil,
        Fx,
        xa_be_wasm_clear_stage(xa_list_len(Cargs), Fx, A3)
    ),
    al_cons(xa_be_wasm_reload(Xs, Fx, A4), al_cdr(R2)).

%% Lower l.alloc: inline bump fast path for constant sizes, rt_alloc otherwise; stores the header.
xa_be_wasm_emit_alloc(Ins, Bi, Ii, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    OpN = al_nth(0, Args),
    OpH = al_nth(1, Args),
    Xs = xa_be_wasm_across(Bi, Ii, Fx),
    Ta = maps:get("ta", Fx, nil),
    Tb = maps:get("tb", Fx, nil),
    ImmP = ((xa_air_v_op_tag(OpN) =:= 'imm-i') andalso
        (xa_air_v_op_arg1(OpN) > 0) andalso
        (xa_air_v_op_arg1(OpN) =< 536870912)),
    SlowIdx = al_nth(0, xa_be_wasm_fn_info("rt_alloc_slow", Mc)),
    R0 = case al_truthy(ImmP) of
        true ->
            Sz = xa_be_wasm_align(xa_air_v_op_arg1(OpN), 8),
            al_cons(begin
    _Th1 = Acc,
    _Th2 = xa_obj_wasm_global_get(xa_be_wasm_g_hp(), _Th1),
    _Th3 = xa_obj_wasm_i64_const(Sz, _Th2),
    _Th4 = xa_obj_wasm_op(124, _Th3),
    _Th5 = xa_obj_wasm_local_tee(Ta, _Th4),
    _Th6 = xa_obj_wasm_global_get(xa_be_wasm_g_hl(), _Th5),
    _Th7 = xa_obj_wasm_op(88, _Th6),
    _Th8 = xa_obj_wasm_global_get(xa_be_wasm_g_gc_stress(), _Th7),
    _Th9 = xa_obj_wasm_op(69, _Th8),
    _Th10 = xa_obj_wasm_op(113, _Th9),
    _Th11 = xa_obj_wasm_if(126, _Th10),
    _Th12 = xa_obj_wasm_global_get(xa_be_wasm_g_hp(), _Th11),
    _Th13 = xa_obj_wasm_local_get(Ta, _Th12),
    _Th14 = xa_obj_wasm_global_set(xa_be_wasm_g_hp(), _Th13),
    _Th15 = xa_obj_wasm_else(_Th14),
    _Th16 = xa_be_wasm_spill(Xs, Fx, _Th15),
    _Th17 = xa_obj_wasm_i64_const(Sz, _Th16),
    _Th18 = xa_obj_wasm_call(SlowIdx, _Th17),
    _Th19 = xa_be_wasm_reload(Xs, Fx, _Th18),
    xa_obj_wasm_end(_Th19)
end, Mc);
        false ->
            A1 = xa_be_wasm_spill(Xs, Fx, Acc),
            R = xa_be_wasm_op(OpN, 126, nil, Fx, Mc, A1),
            al_cons(xa_be_wasm_reload(
    Xs,
    Fx,
    xa_obj_wasm_call(al_nth(0, xa_be_wasm_fn_info("rt_alloc", Mc)), al_car(R))
), al_cdr(R))
    end,
    A2 = begin
        _Th1_1 = al_car(R0),
        _Th2_1 = xa_obj_wasm_local_tee(Tb, _Th1_1),
        xa_obj_wasm_op(167, _Th2_1)
    end,
    R3 = xa_be_wasm_op(OpH, 126, nil, Fx, al_cdr(R0), A2),
    A4 = begin
        _Th1_2 = al_car(R3),
        _Th2_2 = xa_obj_wasm_mem(55, 3, 0, _Th1_2),
        xa_obj_wasm_local_get(Tb, _Th2_2)
    end,
    al_cons(xa_be_wasm_set(xa_air_v_dst_name(al_car(xa_air_inst_dsts(Ins))), 126, Fx, A4), al_cdr(R3)).

%% Lower l.alloc.fill N HDR v: allocate through rt_alloc, store the header, then fill and barrier via rt_wasm_alloc_fill.
xa_be_wasm_emit_alloc_fill(Ins, Bi, Ii, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    OpN = al_nth(0, Args),
    OpH = al_nth(1, Args),
    OpV = al_nth(2, Args),
    Xs = xa_be_wasm_across(Bi, Ii, Fx),
    Tb = maps:get("tb", Fx, nil),
    Vfill = case (xa_air_v_op_tag(OpV) =:= var) of
        true ->
            xa_be_wasm_val_p(xa_air_v_op_arg1(OpV), maps:get("valtbl", Fx, nil));
        false -> nil
    end,
    Wbs = case ((xa_air_v_op_tag(OpH) =:= 'imm-i') andalso (al_mod(xa_air_v_op_arg1(OpH), 256) == 104)) of
        true -> 16;
        false -> 8
    end,
    A1 = xa_be_wasm_spill(Xs, Fx, Acc),
    R1 = xa_be_wasm_op(OpN, 126, nil, Fx, Mc, A1),
    A2 = begin
        _Th1 = al_car(R1),
        _Th2 = xa_obj_wasm_call(al_nth(0, xa_be_wasm_fn_info("rt_alloc", Mc)), _Th1),
        _Th3 = xa_be_wasm_reload(Xs, Fx, _Th2),
        _Th4 = xa_obj_wasm_local_tee(Tb, _Th3),
        xa_obj_wasm_op(167, _Th4)
    end,
    R2 = xa_be_wasm_op(OpH, 126, nil, Fx, al_cdr(R1), A2),
    A3 = xa_obj_wasm_local_get(Tb, xa_obj_wasm_mem(55, 3, 0, al_car(R2))),
    R3 = xa_be_wasm_op(OpN, 126, nil, Fx, al_cdr(R2), A3),
    R4 = xa_be_wasm_op(OpV, 126, Vfill, Fx, al_cdr(R3), al_car(R3)),
    A5 = begin
        _Th1_1 = al_car(R4),
        _Th2_1 = xa_obj_wasm_i64_const(Wbs, _Th1_1),
        _Th3_1 = xa_obj_wasm_i64_const(
            case al_truthy(Vfill) of
                true -> 1;
                false -> 0
            end,
            _Th2_1
        ),
        _Th4_1 = xa_obj_wasm_call(al_nth(0, xa_be_wasm_fn_info("rt_wasm_alloc_fill", al_cdr(R4))), _Th3_1),
        xa_obj_wasm_local_get(Tb, _Th4_1)
    end,
    al_cons(xa_be_wasm_set(xa_air_v_dst_name(al_car(xa_air_inst_dsts(Ins))), 126, Fx, A5), al_cdr(R4)).

%% Lower h.clo.new: static closure for capture-free functions, else rt_alloc_clo + capture stores with barriers.
xa_be_wasm_emit_clo_new(Ins, Bi, Ii, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    Fname = xa_air_v_callee_name(Args),
    Envs = al_cdr(Args),
    Dname = xa_air_v_dst_name(al_car(xa_air_inst_dsts(Ins))),
    case (Envs =:= nil orelse Envs =:= []) of
        true ->
            Clbl = xa_be_a64_clo_lbl(Fname, maps:get("flm", Fx, nil)),
            case (Clbl =:= nil orelse Clbl =:= []) of
                true -> error(("unsupported on wasm32: unknown builtin closure " ++ al_str(Fname)));
                false -> al_cons(xa_be_wasm_set(Dname, 126, Fx, xa_be_wasm_addr64(Clbl, 4, Acc)), Mc)
            end;
        false ->
            Nenv = xa_list_len(Envs),
            H = maps:get(Fname, maps:get("flm", Fx, nil), nil),
            Arity = case (H =:= nil orelse H =:= []) of
                true -> 0;
                false -> al_nth(2, H)
            end,
            Tnm = case ((not al_null(xa_be_wasm_fn_info(Fname, Mc))) orelse (H =:= nil orelse H =:= [])) of
                true -> Fname;
                false -> xa_be_wasm_code_lbl_name(al_nth(0, H), Mc)
            end,
            Sr = xa_be_wasm_thunk_slot(
                case (Tnm =:= nil orelse Tnm =:= []) of
                    true -> Fname;
                    false -> Tnm
                end,
                Mc
            ),
            Xs = xa_be_wasm_across(Bi, Ii, Fx),
            Tb = maps:get("tb", Fx, nil),
            A1 = begin
                _Th1 = Acc,
                _Th2 = xa_be_wasm_spill(Xs, Fx, _Th1),
                _Th3 = xa_obj_wasm_i64_const(al_car(Sr), _Th2),
                _Th4 = xa_obj_wasm_i64_const(Arity, _Th3),
                _Th5 = xa_obj_wasm_i64_const(Nenv, _Th4),
                _Th6 = xa_obj_wasm_i64_const(7, _Th5),
                _Th7 = xa_obj_wasm_call(al_nth(0, xa_be_wasm_fn_info("rt_alloc_clo", Mc)), _Th6),
                _Th8 = xa_be_wasm_reload(Xs, Fx, _Th7),
                xa_obj_wasm_local_set(Tb, _Th8)
            end,
            R = xa_be_wasm_clo_fill(Envs, 0, Fx, al_cdr(Sr), A1),
            al_cons(xa_be_wasm_set(Dname, 126, Fx, xa_obj_wasm_local_get(Tb, al_car(R))), al_cdr(R))
    end.

%% Store closure captures at tagged offset 36+8i through the rt_rem_slot barrier.
xa_be_wasm_clo_fill(Envs, I, Fx, Mc, Acc) ->
    case (Envs =:= nil orelse Envs =:= []) of
        true -> al_cons(Acc, Mc);
        false ->
            Tb = maps:get("tb", Fx, nil),
            A0 = begin
                _Th1 = Acc,
                _Th2 = xa_obj_wasm_local_get(Tb, _Th1),
                xa_obj_wasm_op(167, _Th2)
            end,
            R = xa_be_wasm_op(al_car(Envs), 126, nil, Fx, Mc, A0),
            A1 = begin
                _Th1_1 = al_car(R),
                _Th2_1 = xa_obj_wasm_mem(55, 3, al_wrap((36 + al_wrap((8 * I)))), _Th1_1),
                _Th3 = xa_obj_wasm_local_get(Tb, _Th2_1),
                _Th4 = xa_obj_wasm_i64_const(al_wrap((36 + al_wrap((8 * I)))), _Th3),
                xa_obj_wasm_op(124, _Th4)
            end,
            R2 = xa_be_wasm_op(al_car(Envs), 126, nil, Fx, al_cdr(R), A1),
            A2 = xa_obj_wasm_call(al_nth(0, xa_be_wasm_fn_info("rt_rem_slot", Mc)), al_car(R2)),
            xa_be_wasm_clo_fill(al_cdr(Envs), al_wrap((I + 1)), Fx, al_cdr(R2), A2)
    end.

%% Push both operands of a binary op converted to valtype vt.
xa_be_wasm_op2(Args, Vt, Fx, Mc, Acc) ->
    R0 = xa_be_wasm_op(al_nth(0, Args), Vt, nil, Fx, Mc, Acc),
    xa_be_wasm_op(al_nth(1, Args), Vt, nil, Fx, al_cdr(R0), al_car(R0)).

%% Lower a two-operand integer ALU op (i64 opcode, or i32 opcode when the destination is b1), wrapping narrow types.
xa_be_wasm_alu(Ins, Op64, Op32, Fx, Mc, Acc) ->
    D = al_car(xa_air_inst_dsts(Ins)),
    Dn = xa_air_v_dst_name(D),
    Dt = xa_be_wasm_tyname(xa_air_v_dst_type(D)),
    B1p = (Dt =:= "b1"),
    R = xa_be_wasm_op2(
        xa_air_inst_args(Ins),
        case al_truthy(B1p) of
            true -> 127;
            false -> 126
        end,
        Fx,
        Mc,
        Acc
    ),
    case al_truthy(B1p) of
        true -> al_cons(xa_be_wasm_set(Dn, 127, Fx, al_cons(Op32, al_car(R))), al_cdr(R));
        false -> al_cons(xa_be_wasm_set(Dn, 126, Fx, xa_be_wasm_wrap(Dt, al_cons(Op64, al_car(R)))), al_cdr(R))
    end.

%% Operand valtype used for an integer compare (i32 when an operand is a b1 value).
xa_be_wasm_cmp_vt(Args, Fx) ->
    A = al_nth(0, Args),
    B = al_nth(1, Args),
    case (((xa_air_v_op_tag(A) =:= var) andalso (xa_be_wasm_lvt(xa_air_v_op_arg1(A), Fx) =:= 127)) orelse
        ((xa_air_v_op_tag(B) =:= var) andalso (xa_be_wasm_lvt(xa_air_v_op_arg1(B), Fx) =:= 127))) of
        true -> 127;
        false -> 126
    end.

%% Lower an integer compare producing b1.
xa_be_wasm_cmp(Ins, Op64, Op32, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    Vt = xa_be_wasm_cmp_vt(Args, Fx),
    R = xa_be_wasm_op2(Args, Vt, Fx, Mc, Acc),
    Dn = xa_air_v_dst_name(al_car(xa_air_inst_dsts(Ins))),
    al_cons(xa_be_wasm_set(
    Dn,
    127,
    Fx,
    al_cons(case (Vt =:= 127) of
        true -> Op32;
        false -> Op64
    end, al_car(R))
), al_cdr(R)).

%% Lower l.shl/l.shr/l.sar with the AArch64 kit's narrow-type semantics (pre-extend for right shifts, re-wrap).
xa_be_wasm_shift(Ins, Kind, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    D = al_car(xa_air_inst_dsts(Ins)),
    Dt = xa_be_wasm_tyname(xa_air_v_dst_type(D)),
    R0 = xa_be_wasm_op(al_nth(0, Args), 126, nil, Fx, Mc, Acc),
    Zm = xa_be_wasm_zmask(Dt),
    A1 = case ((Kind =:= "shr") andalso (not (Zm =:= nil orelse Zm =:= []))) of
        true -> al_cons(131, xa_obj_wasm_i64_const(Zm, al_car(R0)));
        false -> al_car(R0)
    end,
    R1 = xa_be_wasm_op(al_nth(1, Args), 126, nil, Fx, al_cdr(R0), A1),
    Opc = case (Kind =:= "shl") of
        true -> 134;
        false -> case (Kind =:= "shr") of
            true -> 136;
            false -> 135
        end
    end,
    al_cons(xa_be_wasm_set(xa_air_v_dst_name(D), 126, Fx, xa_be_wasm_wrap(Dt, al_cons(Opc, al_car(R1)))), al_cdr(R1)).

%% Lower overflow-checked and carry ops producing (result, flag).
xa_be_wasm_ovf(Ins, Kind, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    Dsts = xa_air_inst_dsts(Ins),
    Rn = xa_air_v_dst_name(al_nth(0, Dsts)),
    Fn0 = case (xa_list_len(Dsts) >= 2) of
        true -> xa_air_v_dst_name(al_nth(1, Dsts));
        false -> nil
    end,
    Ta = maps:get("ta", Fx, nil),
    Tb = maps:get("tb", Fx, nil),
    Tc = maps:get("tc", Fx, nil),
    R0 = xa_be_wasm_op(al_nth(0, Args), 126, nil, Fx, Mc, Acc),
    A0 = xa_obj_wasm_local_set(Ta, al_car(R0)),
    R1 = xa_be_wasm_op(al_nth(1, Args), 126, nil, Fx, al_cdr(R0), A0),
    A1 = xa_obj_wasm_local_set(Tb, al_car(R1)),
    A2 = case (Kind =:= "add") of
        true -> _Th1 = A1,
        _Th2 = xa_obj_wasm_local_get(Ta, _Th1),
        _Th3 = xa_obj_wasm_local_get(Tb, _Th2),
        _Th4 = xa_obj_wasm_op(124, _Th3),
        _Th5 = xa_obj_wasm_local_tee(Tc, _Th4),
        _Th6 = xa_obj_wasm_local_get(Ta, _Th5),
        _Th7 = xa_obj_wasm_op(133, _Th6),
        _Th8 = xa_obj_wasm_local_get(Tc, _Th7),
        _Th9 = xa_obj_wasm_local_get(Tb, _Th8),
        _Th10 = xa_obj_wasm_op(133, _Th9),
        _Th11 = xa_obj_wasm_op(131, _Th10),
        _Th12 = xa_obj_wasm_i64_const(0, _Th11),
        xa_obj_wasm_op(83, _Th12);
        false -> case (Kind =:= "sub") of
            true -> _Th1_1 = A1,
            _Th2_1 = xa_obj_wasm_local_get(Ta, _Th1_1),
            _Th3_1 = xa_obj_wasm_local_get(Tb, _Th2_1),
            _Th4_1 = xa_obj_wasm_op(125, _Th3_1),
            _Th5_1 = xa_obj_wasm_local_set(Tc, _Th4_1),
            _Th6_1 = xa_obj_wasm_local_get(Ta, _Th5_1),
            _Th7_1 = xa_obj_wasm_local_get(Tb, _Th6_1),
            _Th8_1 = xa_obj_wasm_op(133, _Th7_1),
            _Th9_1 = xa_obj_wasm_local_get(Ta, _Th8_1),
            _Th10_1 = xa_obj_wasm_local_get(Tc, _Th9_1),
            _Th11_1 = xa_obj_wasm_op(133, _Th10_1),
            _Th12_1 = xa_obj_wasm_op(131, _Th11_1),
            _Th13 = xa_obj_wasm_i64_const(0, _Th12_1),
            xa_obj_wasm_op(83, _Th13);
            false -> case (Kind =:= "addc") of
                true -> _Th1_2 = A1,
                _Th2_2 = xa_obj_wasm_local_get(Ta, _Th1_2),
                _Th3_2 = xa_obj_wasm_local_get(Tb, _Th2_2),
                _Th4_2 = xa_obj_wasm_op(124, _Th3_2),
                _Th5_2 = xa_obj_wasm_local_tee(Tc, _Th4_2),
                _Th6_2 = xa_obj_wasm_local_get(Ta, _Th5_2),
                xa_obj_wasm_op(84, _Th6_2);
                false -> case (Kind =:= "subc") of
                    true -> _Th1_3 = A1,
                    _Th2_3 = xa_obj_wasm_local_get(Ta, _Th1_3),
                    _Th3_3 = xa_obj_wasm_local_get(Tb, _Th2_3),
                    _Th4_3 = xa_obj_wasm_op(125, _Th3_3),
                    _Th5_3 = xa_obj_wasm_local_set(Tc, _Th4_3),
                    _Th6_3 = xa_obj_wasm_local_get(Ta, _Th5_3),
                    _Th7_2 = xa_obj_wasm_local_get(Tb, _Th6_3),
                    xa_obj_wasm_op(84, _Th7_2);
                    false -> _Th1_4 = A1,
                    _Th2_4 = xa_obj_wasm_local_get(Ta, _Th1_4),
                    _Th3_4 = xa_obj_wasm_local_get(Tb, _Th2_4),
                    _Th4_4 = xa_obj_wasm_op(126, _Th3_4),
                    _Th5_4 = xa_obj_wasm_local_set(Tc, _Th4_4),
                    _Th6_4 = xa_obj_wasm_local_get(Ta, _Th5_4),
                    _Th7_3 = xa_obj_wasm_op(80, _Th6_4),
                    _Th8_2 = xa_obj_wasm_if(127, _Th7_3),
                    _Th9_2 = xa_obj_wasm_i32_const(0, _Th8_2),
                    _Th10_2 = xa_obj_wasm_else(_Th9_2),
                    _Th11_2 = xa_obj_wasm_local_get(Ta, _Th10_2),
                    _Th12_2 = xa_obj_wasm_i64_const(-1, _Th11_2),
                    _Th13_1 = xa_obj_wasm_op(81, _Th12_2),
                    _Th14 = xa_obj_wasm_if(127, _Th13_1),
                    _Th15 = xa_obj_wasm_local_get(Tb, _Th14),
                    _Th16 = xa_obj_wasm_i64_const(-9223372036854775808, _Th15),
                    _Th17 = xa_obj_wasm_op(81, _Th16),
                    _Th18 = xa_obj_wasm_else(_Th17),
                    _Th19 = xa_obj_wasm_local_get(Tc, _Th18),
                    _Th20 = xa_obj_wasm_local_get(Ta, _Th19),
                    _Th21 = xa_obj_wasm_op(127, _Th20),
                    _Th22 = xa_obj_wasm_local_get(Tb, _Th21),
                    _Th23 = xa_obj_wasm_op(82, _Th22),
                    _Th24 = xa_obj_wasm_end(_Th23),
                    xa_obj_wasm_end(_Th24)
                end
            end
        end
    end,
    A3 = case (Fn0 =:= nil orelse Fn0 =:= []) of
        true -> xa_obj_wasm_drop(A2);
        false -> xa_be_wasm_set(Fn0, 127, Fx, A2)
    end,
    A4 = xa_be_wasm_set(Rn, 126, Fx, xa_obj_wasm_local_get(Tc, A3)),
    al_cons(A4, al_cdr(R1)).

%% Lower l.sdiv/l.udiv/l.srem/l.urem with div0 trap and MIN/-1 -> MIN (rem 0) semantics.
xa_be_wasm_divrem(Ins, Kind, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    D = al_car(xa_air_inst_dsts(Ins)),
    Dt = xa_be_wasm_tyname(xa_air_v_dst_type(D)),
    Zm = xa_be_wasm_zmask(Dt),
    Unsigned = ((Kind =:= "udiv") orelse (Kind =:= "urem")),
    Ta = maps:get("ta", Fx, nil),
    Tb = maps:get("tb", Fx, nil),
    R0 = xa_be_wasm_op(al_nth(0, Args), 126, nil, Fx, Mc, Acc),
    A0 = xa_obj_wasm_local_set(
        Ta,
        case (al_truthy(Unsigned) andalso al_truthy(Zm)) of
            true -> al_cons(131, xa_obj_wasm_i64_const(Zm, al_car(R0)));
            false -> al_car(R0)
        end
    ),
    R1 = xa_be_wasm_op(al_nth(1, Args), 126, nil, Fx, al_cdr(R0), A0),
    A1 = xa_obj_wasm_local_set(
        Tb,
        case (al_truthy(Unsigned) andalso al_truthy(Zm)) of
            true -> al_cons(131, xa_obj_wasm_i64_const(Zm, al_car(R1)));
            false -> al_car(R1)
        end
    ),
    A2 = begin
        _Th1 = A1,
        _Th2 = xa_obj_wasm_local_get(Tb, _Th1),
        _Th3 = xa_obj_wasm_op(80, _Th2),
        _Th4 = xa_obj_wasm_if(64, _Th3),
        _Th5 = xa_obj_wasm_call(al_nth(0, xa_be_wasm_fn_info("rt_div_zero", Mc)), _Th4),
        _Th6 = xa_obj_wasm_unreachable(_Th5),
        xa_obj_wasm_end(_Th6)
    end,
    A3 = case (Kind =:= "udiv") of
        true -> _Th1_1 = A2,
        _Th2_1 = xa_obj_wasm_local_get(Ta, _Th1_1),
        _Th3_1 = xa_obj_wasm_local_get(Tb, _Th2_1),
        xa_obj_wasm_op(128, _Th3_1);
        false -> case (Kind =:= "urem") of
            true -> _Th1_2 = A2,
            _Th2_2 = xa_obj_wasm_local_get(Ta, _Th1_2),
            _Th3_2 = xa_obj_wasm_local_get(Tb, _Th2_2),
            xa_obj_wasm_op(130, _Th3_2);
            false -> _Th1_3 = A2,
            _Th2_3 = xa_obj_wasm_local_get(Tb, _Th1_3),
            _Th3_3 = xa_obj_wasm_i64_const(-1, _Th2_3),
            _Th4_1 = xa_obj_wasm_op(81, _Th3_3),
            _Th5_1 = xa_obj_wasm_if(126, _Th4_1),
            _Th6_1 = xa_obj_wasm_i64_const(0, _Th5_1),
            _Th7 = xa_obj_wasm_local_get(Ta, _Th6_1),
            _Th8 = xa_obj_wasm_op(125, _Th7),
            _Th9 = xa_be_wasm_sdiv_m1_fix(Kind, _Th8),
            _Th10 = xa_obj_wasm_else(_Th9),
            _Th11 = xa_obj_wasm_local_get(Ta, _Th10),
            _Th12 = xa_obj_wasm_local_get(Tb, _Th11),
            _Th13 = xa_obj_wasm_op(
                case (Kind =:= "sdiv") of
                    true -> 127;
                    false -> 129
                end,
                _Th12
            ),
            xa_obj_wasm_end(_Th13)
        end
    end,
    al_cons(xa_be_wasm_set(xa_air_v_dst_name(D), 126, Fx, xa_be_wasm_wrap(Dt, A3)), al_cdr(R1)).

%% For srem by -1 the result is 0: replace the negation result with 0 (sdiv keeps 0 - a, wrapping MIN).
xa_be_wasm_sdiv_m1_fix(Kind, Acc) ->
    case (Kind =:= "srem") of
        true -> xa_obj_wasm_i64_const(0, xa_obj_wasm_drop(Acc));
        false -> Acc
    end.

%% Lower a float binary op on f64 or f32 by destination type.
xa_be_wasm_fbin(Ins, O64, O32, Fx, Mc, Acc) ->
    D = al_car(xa_air_inst_dsts(Ins)),
    F32p = (xa_be_wasm_tyname(xa_air_v_dst_type(D)) =:= "f32"),
    Vt = case al_truthy(F32p) of
        true -> 125;
        false -> 124
    end,
    R = xa_be_wasm_op2(xa_air_inst_args(Ins), Vt, Fx, Mc, Acc),
    al_cons(xa_be_wasm_set(
    xa_air_v_dst_name(D),
    Vt,
    Fx,
    al_cons(case al_truthy(F32p) of
        true -> O32;
        false -> O64
    end, al_car(R))
), al_cdr(R)).

%% Lower l.fcmp (pred a b) producing b1, covering ordered and unordered IEEE predicates.
xa_be_wasm_fcmp(Ins, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    HasPred = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-sym')),
    P0 = case al_truthy(HasPred) of
        true -> string:lowercase(xa_air_v_op_arg1(al_car(Args)));
        false -> "eq"
    end,
    Pred = case (P0 =:= "==") of
        true -> "eq";
        false -> case (P0 =:= "!=") of
            true -> "une";
            false -> case (P0 =:= "<") of
                true -> "olt";
                false -> case (P0 =:= "<=") of
                    true -> "ole";
                    false -> case (P0 =:= ">") of
                        true -> "ogt";
                        false -> case (P0 =:= ">=") of
                            true -> "oge";
                            false -> P0
                        end
                    end
                end
            end
        end
    end,
    Rem = case al_truthy(HasPred) of
        true -> al_cdr(Args);
        false -> Args
    end,
    F32p = ((xa_be_wasm_opty(al_nth(0, Rem), Fx) =:= "f32") orelse
        (xa_be_wasm_opty(al_nth(1, Rem), Fx) =:= "f32")),
    Vt = case al_truthy(F32p) of
        true -> 125;
        false -> 124
    end,
    Tf = case al_truthy(F32p) of
        true -> maps:get("tg", Fx, nil);
        false -> maps:get("tf", Fx, nil)
    end,
    Tf2 = case al_truthy(F32p) of
        true -> maps:get("tg2", Fx, nil);
        false -> maps:get("tf2", Fx, nil)
    end,
    R0 = xa_be_wasm_op(al_nth(0, Rem), Vt, nil, Fx, Mc, Acc),
    A0 = xa_obj_wasm_local_set(Tf, al_car(R0)),
    R1 = xa_be_wasm_op(al_nth(1, Rem), Vt, nil, Fx, al_cdr(R0), A0),
    A1 = xa_obj_wasm_local_set(Tf2, al_car(R1)),
    O = case al_truthy(F32p) of
        true -> -6;
        false -> 0
    end,
    Ab = xa_obj_wasm_local_get(Tf2, xa_obj_wasm_local_get(Tf, nil)),
    A2 = case ((Pred =:= "eq") orelse (Pred =:= "oeq")) of
        true -> xa_be_wasm_acc_append(al_cons((97 + O), Ab), A1);
        false -> case ((Pred =:= "ne") orelse (Pred =:= "une")) of
            true -> xa_be_wasm_acc_append(al_cons((98 + O), Ab), A1);
            false -> case ((Pred =:= "lt") orelse (Pred =:= "olt")) of
                true -> xa_be_wasm_acc_append(al_cons((99 + O), Ab), A1);
                false -> case ((Pred =:= "gt") orelse (Pred =:= "ogt")) of
                    true -> xa_be_wasm_acc_append(al_cons((100 + O), Ab), A1);
                    false -> case ((Pred =:= "le") orelse (Pred =:= "ole")) of
                        true -> xa_be_wasm_acc_append(al_cons((101 + O), Ab), A1);
                        false -> case ((Pred =:= "ge") orelse (Pred =:= "oge")) of
                            true -> xa_be_wasm_acc_append(al_cons((102 + O), Ab), A1);
                            false -> case (Pred =:= "ult") of
                                true -> xa_be_wasm_acc_append([69 | al_cons((102 + O), Ab)], A1);
                                false -> case (Pred =:= "ule") of
                                    true -> xa_be_wasm_acc_append([69 | al_cons((100 + O), Ab)], A1);
                                    false -> case (Pred =:= "ugt") of
                                        true -> xa_be_wasm_acc_append([69 | al_cons((101 + O), Ab)], A1);
                                        false -> case (Pred =:= "uge") of
                                            true -> xa_be_wasm_acc_append([69 | al_cons((99 + O), Ab)], A1);
                                            false -> case ((Pred =:= "ord") orelse (Pred =:= "uno") orelse (Pred =:= "ueq") orelse (Pred =:= "one")) of
                                                true -> Ord = begin
                                                    _Th1 = nil,
                                                    _Th2 = xa_obj_wasm_local_get(Tf, _Th1),
                                                    _Th3 = xa_obj_wasm_local_get(Tf, _Th2),
                                                    _Th4 = al_cons((97 + O), _Th3),
                                                    _Th5 = xa_obj_wasm_local_get(Tf2, _Th4),
                                                    _Th6 = xa_obj_wasm_local_get(Tf2, _Th5),
                                                    _Th7 = al_cons((97 + O), _Th6),
                                                    al_cons(113, _Th7)
                                                end,
                                                One = begin
                                                    _Th1_1 = nil,
                                                    _Th2_1 = xa_obj_wasm_local_get(Tf, _Th1_1),
                                                    _Th3_1 = xa_obj_wasm_local_get(Tf2, _Th2_1),
                                                    _Th4_1 = al_cons((99 + O), _Th3_1),
                                                    _Th5_1 = xa_obj_wasm_local_get(Tf, _Th4_1),
                                                    _Th6_1 = xa_obj_wasm_local_get(Tf2, _Th5_1),
                                                    _Th7_1 = al_cons((100 + O), _Th6_1),
                                                    al_cons(114, _Th7_1)
                                                end,
                                                case (Pred =:= "ord") of
                                                    true -> xa_be_wasm_acc_append(Ord, A1);
                                                    false -> case (Pred =:= "uno") of
                                                        true -> xa_be_wasm_acc_append(al_cons(69, Ord), A1);
                                                        false -> case (Pred =:= "one") of
                                                            true -> xa_be_wasm_acc_append(One, A1);
                                                            false -> xa_be_wasm_acc_append(al_cons(69, One), A1)
                                                        end
                                                    end
                                                end;
                                                false -> error(("unsupported on wasm32: fcmp predicate " ++ Pred))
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
    end,
    al_cons(xa_be_wasm_set(xa_air_v_dst_name(al_car(xa_air_inst_dsts(Ins))), 127, Fx, A2), al_cdr(R1)).

%% AIR type name of an operand (vars from the value table, immediates by tag).
xa_be_wasm_opty(Op, Fx) ->
    case (xa_air_v_op_tag(Op) =:= var) of
        true -> xa_be_wasm_vty(xa_air_v_op_arg1(Op), maps:get("valtbl", Fx, nil));
        false -> xa_be_wasm_tyname(xa_air_v_op_type(Op, nil))
    end.

%% Lower a unary op that calls a one-argument wasm runtime helper with i64 operand and result.
xa_be_wasm_unary_call(Ins, Helper, Fx, Mc, Acc) ->
    R = xa_be_wasm_op(al_car(xa_air_inst_args(Ins)), 126, nil, Fx, Mc, Acc),
    D = al_car(xa_air_inst_dsts(Ins)),
    al_cons(xa_be_wasm_set(
    xa_air_v_dst_name(D),
    126,
    Fx,
    xa_obj_wasm_call(al_nth(0, xa_be_wasm_fn_info(Helper, Mc)), al_car(R))
), al_cdr(R)).

%% Lower a plain move-like op (val.bits, ptr<->i64, refine, fix.word with tag0) into the destination.
xa_be_wasm_move(Ins, Fx, Mc, Acc) ->
    D = al_car(xa_air_inst_dsts(Ins)),
    Dn = xa_air_v_dst_name(D),
    Vt = xa_be_wasm_lvt(Dn, Fx),
    R = xa_be_wasm_op(al_car(xa_air_inst_args(Ins)), Vt, nil, Fx, Mc, Acc),
    al_cons(xa_be_wasm_set(Dn, Vt, Fx, al_car(R)), al_cdr(R)).

%% Lower l.load family: (type T) base off.
xa_be_wasm_emit_load(Ins, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    Ty = xa_be_wasm_imm_type(Args),
    Rest = case (Ty =:= nil orelse Ty =:= []) of
        true -> Args;
        false -> al_cdr(Args)
    end,
    D = al_car(xa_air_inst_dsts(Ins)),
    Mty = case (Ty =:= nil orelse Ty =:= []) of
        true -> xa_be_wasm_tyname(xa_air_v_dst_type(D));
        false -> Ty
    end,
    R = xa_be_wasm_addr(
        al_nth(0, Rest),
        case al_pairp(al_cdr(Rest)) of
            true -> al_nth(1, Rest);
            false -> ['imm-i', 0]
        end,
        xa_be_wasm_mem_width(Mty),
        Fx,
        Mc,
        Acc
    ),
    al_cons(xa_be_wasm_set(xa_air_v_dst_name(D), xa_be_wasm_mem_vt(Mty), Fx, xa_be_wasm_load_ty(Mty, al_car(R))), al_cdr(R)).

%% Lower l.store family: (type T) base off val.
xa_be_wasm_emit_store(Ins, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    Ty = xa_be_wasm_imm_type(Args),
    Rest = case (Ty =:= nil orelse Ty =:= []) of
        true -> Args;
        false -> al_cdr(Args)
    end,
    Vop = al_nth(2, Rest),
    Mty = case (Ty =:= nil orelse Ty =:= []) of
        true -> xa_be_wasm_opty(Vop, Fx);
        false -> Ty
    end,
    R0 = xa_be_wasm_addr(al_nth(0, Rest), al_nth(1, Rest), xa_be_wasm_mem_width(Mty), Fx, Mc, Acc),
    R1 = xa_be_wasm_op(Vop, xa_be_wasm_mem_vt(Mty), nil, Fx, al_cdr(R0), al_car(R0)),
    al_cons(xa_be_wasm_store_ty(Mty, al_car(R1)), al_cdr(R1)).

%% Lower l.loadx: (type T) base idx scale off.
xa_be_wasm_emit_loadx(Ins, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    Ty = xa_be_wasm_imm_type(Args),
    Rest = case (Ty =:= nil orelse Ty =:= []) of
        true -> Args;
        false -> al_cdr(Args)
    end,
    D = al_car(xa_air_inst_dsts(Ins)),
    Mty = case (Ty =:= nil orelse Ty =:= []) of
        true -> xa_be_wasm_tyname(xa_air_v_dst_type(D));
        false -> Ty
    end,
    Off = case (xa_list_len(Rest) >= 4) of
        true -> al_nth(3, Rest);
        false -> ['imm-i', 0]
    end,
    R = xa_be_wasm_addrx(
        al_nth(0, Rest),
        al_nth(1, Rest),
        al_nth(2, Rest),
        Off,
        xa_be_wasm_mem_width(Mty),
        Fx,
        Mc,
        Acc
    ),
    al_cons(xa_be_wasm_set(xa_air_v_dst_name(D), xa_be_wasm_mem_vt(Mty), Fx, xa_be_wasm_load_ty(Mty, al_car(R))), al_cdr(R)).

%% Lower l.storex: (type T) base idx scale off val.
xa_be_wasm_emit_storex(Ins, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    Ty = xa_be_wasm_imm_type(Args),
    Rest = case (Ty =:= nil orelse Ty =:= []) of
        true -> Args;
        false -> al_cdr(Args)
    end,
    N = xa_list_len(Rest),
    Vop = al_nth(al_wrap((N - 1)), Rest),
    Off = case (N >= 5) of
        true -> al_nth(3, Rest);
        false -> ['imm-i', 0]
    end,
    Mty = case (Ty =:= nil orelse Ty =:= []) of
        true -> xa_be_wasm_opty(Vop, Fx);
        false -> Ty
    end,
    R0 = xa_be_wasm_addrx(
        al_nth(0, Rest),
        al_nth(1, Rest),
        al_nth(2, Rest),
        Off,
        xa_be_wasm_mem_width(Mty),
        Fx,
        Mc,
        Acc
    ),
    R1 = xa_be_wasm_op(Vop, xa_be_wasm_mem_vt(Mty), nil, Fx, al_cdr(R0), al_car(R0)),
    al_cons(xa_be_wasm_store_ty(Mty, al_car(R1)), al_cdr(R1)).

%% Lower l.store.wb obj off v: plain store followed by the rt_rem_slot generational/arena barrier.
xa_be_wasm_emit_store_wb(Ins, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    Obj = al_nth(0, Args),
    Off = al_nth(1, Args),
    V = al_nth(2, Args),
    R0 = xa_be_wasm_addr(Obj, Off, 8, Fx, Mc, Acc),
    R1 = xa_be_wasm_op(V, 126, nil, Fx, al_cdr(R0), al_car(R0)),
    A2 = xa_obj_wasm_mem(55, 3, 0, al_car(R1)),
    R3 = xa_be_wasm_op(Obj, 126, nil, Fx, al_cdr(R1), A2),
    R4 = xa_be_wasm_op(Off, 126, nil, Fx, al_cdr(R3), al_car(R3)),
    R5 = xa_be_wasm_op(V, 126, nil, Fx, al_cdr(R4), al_cons(124, al_car(R4))),
    al_cons(xa_obj_wasm_call(al_nth(0, xa_be_wasm_fn_info("rt_rem_slot", Mc)), al_car(R5)), al_cdr(R5)).

%% Push the i32 address of a TC slot (+ optional index*8, bounds-checked when dynamic).
xa_be_wasm_tc_addr(Sname, Idx, Fx, Mc, Acc) ->
    Sinfo = xa_air_tc_slot_info(Sname),
    _ = case (Sinfo =:= nil orelse Sinfo =:= []) of
        true -> error(("unsupported on wasm32: unknown TC slot " ++ al_str(Sname)));
        false -> true
    end,
    Off = (xa_be_wasm_tc_base() + al_nth(0, Sinfo)),
    case (Idx =:= nil orelse Idx =:= []) of
        true -> al_cons(xa_obj_wasm_i32_const(Off, Acc), Mc);
        false -> case (xa_air_v_op_tag(Idx) =:= 'imm-i') of
            true -> al_cons(xa_obj_wasm_i32_const((Off + (8 * xa_air_v_op_arg1(Idx))), Acc), Mc);
            false -> R = xa_be_wasm_op(Idx, 126, nil, Fx, Mc, xa_obj_wasm_i64_const(Off, Acc)),
            al_cons(xa_be_wasm_chk_addr(8, Fx, al_cdr(R), [124 | al_cons(134, xa_obj_wasm_i64_const(3, al_car(R)))]), al_cdr(R))
        end
    end.

%% Lower l.tc.load: [(type T)] slot [idx].
xa_be_wasm_emit_tc_load(Ins, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    Ty = xa_be_wasm_imm_type(Args),
    Rem = case (Ty =:= nil orelse Ty =:= []) of
        true -> Args;
        false -> al_cdr(Args)
    end,
    D = al_car(xa_air_inst_dsts(Ins)),
    Mty = case al_truthy(xa_air_v_float_type_p(xa_air_v_dst_type(D))) of
        true -> "f64";
        false -> "i64"
    end,
    R = xa_be_wasm_tc_addr(
        xa_air_v_tc_slot_name(al_car(Rem)),
        case al_pairp(al_cdr(Rem)) of
            true -> al_nth(1, Rem);
            false -> nil
        end,
        Fx,
        Mc,
        Acc
    ),
    al_cons(xa_be_wasm_set(xa_air_v_dst_name(D), xa_be_wasm_mem_vt(Mty), Fx, xa_be_wasm_load_ty(Mty, al_car(R))), al_cdr(R)).

%% Lower l.tc.store: [(type T)] slot [idx] value.
xa_be_wasm_emit_tc_store(Ins, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    Ty = xa_be_wasm_imm_type(Args),
    Rem = case (Ty =:= nil orelse Ty =:= []) of
        true -> Args;
        false -> al_cdr(Args)
    end,
    N = xa_list_len(Rem),
    Mty0 = case (Ty =:= nil orelse Ty =:= []) of
        true -> "i64";
        false -> Ty
    end,
    Mty = case (Mty0 =:= "f64") of
        true -> "f64";
        false -> "i64"
    end,
    R0 = xa_be_wasm_tc_addr(
        xa_air_v_tc_slot_name(al_car(Rem)),
        case (N =:= 3) of
            true -> al_nth(1, Rem);
            false -> nil
        end,
        Fx,
        Mc,
        Acc
    ),
    R1 = xa_be_wasm_op(
        al_nth(al_wrap((N - 1)), Rem),
        xa_be_wasm_mem_vt(Mty),
        nil,
        Fx,
        al_cdr(R0),
        al_car(R0)
    ),
    al_cons(xa_be_wasm_store_ty(Mty, al_car(R1)), al_cdr(R1)).

%% Lower l.memcpy dst src n / l.memset dst byte n: a non-positive count is a no-op (as on x86-64 and AArch64), and a
%% positive count or range outside linear memory raises the recoverable memory fault before memory.copy/fill can trap.
xa_be_wasm_emit_mem_bulk(Ins, CopyP, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    Tc = maps:get("tc", Fx, nil),
    R0 = xa_be_wasm_op(al_nth(2, Args), 126, nil, Fx, Mc, Acc),
    A0 = begin
        _Th1 = al_car(R0),
        _Th2 = xa_obj_wasm_local_tee(Tc, _Th1),
        _Th3 = xa_obj_wasm_i64_const(0, _Th2),
        _Th4 = xa_obj_wasm_op(85, _Th3),
        _Th5 = xa_obj_wasm_if(64, _Th4),
        _Th6 = xa_obj_wasm_local_get(Tc, _Th5),
        _Th7 = xa_obj_wasm_global_get(xa_be_wasm_g_memlim(), _Th6),
        _Th8 = xa_obj_wasm_op(86, _Th7),
        _Th9 = xa_obj_wasm_if(64, _Th8),
        _Th10 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_wasm_oob_trap", Mc), _Th9),
        _Th11 = xa_obj_wasm_unreachable(_Th10),
        xa_obj_wasm_end(_Th11)
    end,
    R1 = xa_be_wasm_op(al_nth(0, Args), 126, nil, Fx, al_cdr(R0), A0),
    A1 = xa_be_wasm_chk_range(Tc, Fx, al_cdr(R1), xa_be_wasm_chk_addr(1, Fx, al_cdr(R1), al_car(R1))),
    R2 = case al_truthy(CopyP) of
        true ->
            R = xa_be_wasm_op(al_nth(1, Args), 126, nil, Fx, al_cdr(R1), A1),
            al_cons(xa_be_wasm_chk_range(Tc, Fx, al_cdr(R), xa_be_wasm_chk_addr(1, Fx, al_cdr(R), al_car(R))), al_cdr(R));
        false -> xa_be_wasm_op(al_nth(1, Args), 127, nil, Fx, al_cdr(R1), A1)
    end,
    A3 = begin
        _Th1_1 = al_car(R2),
        _Th2_1 = xa_obj_wasm_local_get(Tc, _Th1_1),
        xa_obj_wasm_op(167, _Th2_1)
    end,
    A4 = case al_truthy(CopyP) of
        true -> xa_obj_wasm_memory_copy(A3);
        false -> xa_obj_wasm_memory_fill(A3)
    end,
    al_cons(xa_obj_wasm_end(A4), al_cdr(R2)).

%% Lower l.cas / l.xadd / l.xchg as plain read-modify-write (wasm32 modules are single-threaded).
xa_be_wasm_emit_atomic(Ins, Kind, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    Ty = xa_be_wasm_imm_type(Args),
    Rem = case (Ty =:= nil orelse Ty =:= []) of
        true -> Args;
        false -> al_cdr(Args)
    end,
    Dsts = xa_air_inst_dsts(Ins),
    Mty = case (Ty =:= nil orelse Ty =:= []) of
        true -> xa_be_wasm_tyname(xa_air_v_dst_type(al_car(Dsts)));
        false -> Ty
    end,
    Mvt = xa_be_wasm_mem_vt(Mty),
    Ta = maps:get("ta", Fx, nil),
    Ti = maps:get("ti", Fx, nil),
    Tb = maps:get("tb", Fx, nil),
    R0 = xa_be_wasm_addr(al_nth(0, Rem), al_nth(1, Rem), xa_be_wasm_mem_width(Mty), Fx, Mc, Acc),
    A0 = xa_obj_wasm_local_set(Ti, al_car(R0)),
    OldA = xa_be_wasm_load_ty(Mty, xa_obj_wasm_local_get(Ti, A0)),
    A1 = xa_obj_wasm_local_set(Tb, xa_be_wasm_conv(Mvt, 126, OldA)),
    case (Kind =:= "cas") of
        true -> R1 = xa_be_wasm_op(al_nth(2, Rem), 126, nil, Fx, al_cdr(R0), xa_obj_wasm_local_get(Tb, A1)),
        A2 = begin
            _Th1 = xa_be_wasm_wrap(Mty, al_car(R1)),
            _Th2 = xa_obj_wasm_op(81, _Th1),
            _Th3 = xa_obj_wasm_local_tee(maps:get("ti2", Fx, nil), _Th2),
            _Th4 = xa_obj_wasm_if(64, _Th3),
            xa_obj_wasm_local_get(Ti, _Th4)
        end,
        R2 = xa_be_wasm_op(al_nth(3, Rem), Mvt, nil, Fx, al_cdr(R1), A2),
        A3 = begin
            _Th1_1 = al_car(R2),
            _Th2_1 = xa_be_wasm_store_ty(Mty, _Th1_1),
            xa_obj_wasm_end(_Th2_1)
        end,
        A4 = case (is_list(Dsts) andalso Dsts =/= []) of
            true -> xa_be_wasm_set(xa_air_v_dst_name(al_car(Dsts)), 126, Fx, xa_obj_wasm_local_get(Tb, A3));
            false -> A3
        end,
        A5 = case (xa_list_len(Dsts) >= 2) of
            true ->
                xa_be_wasm_set(
                    xa_air_v_dst_name(al_nth(1, Dsts)),
                    127,
                    Fx,
                    xa_obj_wasm_local_get(maps:get("ti2", Fx, nil), A4)
                );
            false -> A4
        end,
        al_cons(A5, al_cdr(R2));
        false -> A2_1 = xa_obj_wasm_local_get(Ti, A1),
        R1_1 = xa_be_wasm_op(
            al_nth(2, Rem),
            126,
            nil,
            Fx,
            al_cdr(R0),
            case (Kind =:= "xadd") of
                true -> xa_obj_wasm_local_get(Tb, A2_1);
                false -> A2_1
            end
        ),
        A3_1 = case (Kind =:= "xadd") of
            true -> al_cons(124, al_car(R1_1));
            false -> al_car(R1_1)
        end,
        A4_1 = xa_be_wasm_store_ty(Mty, xa_be_wasm_conv(126, Mvt, A3_1)),
        A5_1 = case (is_list(Dsts) andalso Dsts =/= []) of
            true -> xa_be_wasm_set(xa_air_v_dst_name(al_car(Dsts)), 126, Fx, xa_obj_wasm_local_get(Tb, A4_1));
            false -> A4_1
        end,
        al_cons(A5_1, al_cdr(R1_1))
    end.

%% Syscall names emulated by `rt_wasm_sys_<name>` routines.
xa_be_wasm_sys_routine_p(Nm) ->
    ((Nm =:= "mmap") orelse
        (Nm =:= "munmap") orelse
        (Nm =:= "write") orelse
        (Nm =:= "read") orelse
        (Nm =:= "exit_group") orelse
        (Nm =:= "exit") orelse
        (Nm =:= "clock_gettime")).

%% Model the few portable runtime probes with defined single-instance behavior.
xa_be_wasm_sys_const(Nm) ->
    case ((Nm =:= "futex") orelse
        (Nm =:= "sched_yield") orelse
        (Nm =:= "nanosleep") orelse
        (Nm =:= "madvise") orelse
        (Nm =:= "mprotect") orelse
        (Nm =:= "rt_sigaction") orelse
        (Nm =:= "rt_sigprocmask") orelse
        (Nm =:= "sigaltstack") orelse
        (Nm =:= "close") orelse
        (Nm =:= "fsync") orelse
        (Nm =:= "membarrier") orelse
        (Nm =:= "set_robust_list") orelse
        (Nm =:= "munlock") orelse
        (Nm =:= "mlock")) of
        true -> 0;
        false -> case ((Nm =:= "getpid") orelse (Nm =:= "gettid") orelse (Nm =:= "getppid")) of
            true -> 1;
            false -> case ((Nm =:= "getuid") orelse (Nm =:= "geteuid") orelse (Nm =:= "getgid") orelse (Nm =:= "getegid")) of
                true -> 0;
                false -> nil
            end
        end
    end.

%% Format a user-facing diagnostic for an unsupported syscall on wasm32.
xa_be_wasm_unsup_sys_msg(Nm, Wasi) ->
    case ((Nm =:= "openat") orelse
        (Nm =:= "open") orelse
        (Nm =:= "statx") orelse
        (Nm =:= "newfstatat") orelse
        (Nm =:= "fstat") orelse
        (Nm =:= "stat") orelse
        (Nm =:= "lstat") orelse
        (Nm =:= "unlinkat") orelse
        (Nm =:= "unlink") orelse
        (Nm =:= "mkdirat") orelse
        (Nm =:= "mkdir") orelse
        (Nm =:= "renameat") orelse
        (Nm =:= "rename") orelse
        (Nm =:= "getdents64") orelse
        (Nm =:= "readlinkat") orelse
        (Nm =:= "getcwd") orelse
        (Nm =:= "ftruncate") orelse
        (Nm =:= "lseek")) of
        true ->
            ("unsupported on " ++ case al_truthy(Wasi) of
    true -> "wasm32-wasi";
    false -> "wasm32"
end ++ ": filesystem access (" ++ case (Nm =:= "openat") of
    true -> "open";
    false -> case (Nm =:= "statx") of
        true -> "stat";
        false -> Nm
    end
end ++ ")");
        false -> ("unsupported on wasm32: syscall " ++ Nm)
    end.

%% Lower a supported syscall to emulation or a documented probe result.
xa_be_wasm_emit_sys(Ins, Bi, Ii, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    Nm = string:lowercase(al_str(xa_air_v_op_arg1(al_car(Args)))),
    Dsts = xa_air_inst_dsts(Ins),
    Rnm = ("rt_wasm_sys_" ++ Nm),
    case (al_truthy(xa_be_wasm_sys_routine_p(Nm)) andalso (not al_null(xa_be_wasm_fn_info(Rnm, Mc)))) of
        true ->
            Info = xa_be_wasm_fn_info(Rnm, Mc),
            Np = xa_list_len(al_nth(1, Info)),
            Cargs = xa_be_wasm_take_pad(al_cdr(Args), Np, nil),
            R = xa_be_wasm_ops(Cargs, xa_be_wasm_info_pvts(Info), Fx, Mc, Acc),
            A1 = xa_obj_wasm_call(al_nth(0, Info), al_car(R)),
            al_cons(case (is_list(Dsts) andalso Dsts =/= []) of
    true -> xa_be_wasm_set(xa_air_v_dst_name(al_car(Dsts)), 126, Fx, A1);
    false -> xa_obj_wasm_drop(A1)
end, al_cdr(R));
        false ->
            V = xa_be_wasm_sys_const(Nm),
            case (V =:= nil orelse V =:= []) of
                true -> error(xa_be_wasm_unsup_sys_msg(Nm, maps:get("wasi", Mc, nil)));
                false ->
                    al_cons(case (is_list(Dsts) andalso Dsts =/= []) of
    true -> xa_be_wasm_set(xa_air_v_dst_name(al_car(Dsts)), 126, Fx, xa_obj_wasm_i64_const(V, Acc));
    false -> Acc
end, Mc)
            end
    end.

%% Take exactly n operands, padding with (imm-i 0).
xa_be_wasm_take_pad(Xs, N, Acc) ->
    case (N =< 0) of
        true -> lists:reverse(Acc);
        false -> case (Xs =:= nil orelse Xs =:= []) of
            true -> xa_be_wasm_take_pad(nil, al_wrap((N - 1)), al_cons(['imm-i', 0], Acc));
            false -> xa_be_wasm_take_pad(al_cdr(Xs), al_wrap((N - 1)), al_cons(al_car(Xs), Acc))
        end
    end.

%% Store nil into every shadow slot not holding a value live across safepoint (bi, ii) (arena-exit scrub).
xa_be_wasm_scrub(Live, Fx, Acc) ->
    xa_be_wasm_scrub_loop(
        0,
        maps:get("N", Fx, nil),
        xa_be_wasm_set_add_list(xa_be_wasm_slot_ids(Live, Fx, nil), #{}),
        Fx,
        Acc
    ).

%% Map live names to their slot indices.
xa_be_wasm_slot_ids(Names, Fx, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            xa_be_wasm_slot_ids(
                al_cdr(Names),
                Fx,
                al_cons(maps:get(al_car(Names), maps:get("slots", Fx, nil), nil), Acc)
            )
    end.

%% Scrub loop over slot indices.
xa_be_wasm_scrub_loop(K, N, Keep, Fx, Acc) ->
    case (K >= N) of
        true -> Acc;
        false ->
            xa_be_wasm_scrub_loop(
                al_wrap((K + 1)),
                N,
                Keep,
                Fx,
                case (not al_null(maps:get(K, Keep, nil))) of
                    true -> Acc;
                    false ->
                        _Th1 = Acc,
                        _Th2 = xa_obj_wasm_local_get(maps:get("tsb", Fx, nil), _Th1),
                        _Th3 = xa_obj_wasm_i64_const(7, _Th2),
                        xa_obj_wasm_mem(55, 3, al_wrap((8 * K)), _Th3)
                end
            )
    end.

%% Lower h.arena.exit: scrub dead slots, then rt_arena_exit (one value) or rt_arena_exit_mv (staged values).
xa_be_wasm_emit_arena_exit(Ins, Bi, Ii, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    Dsts = xa_air_inst_dsts(Ins),
    Xs = xa_be_wasm_across(Bi, Ii, Fx),
    A0 = xa_be_wasm_spill(Xs, Fx, Acc),
    case (xa_list_len(Dsts) =< 1) of
        true ->
            R = case (is_list(Args) andalso Args =/= []) of
                true -> xa_be_wasm_op(al_car(Args), 126, nil, Fx, Mc, A0);
                false -> al_cons(xa_obj_wasm_i64_const(7, A0), Mc)
            end,
            A1 = begin
                _Th1 = al_car(R),
                _Th2 = xa_obj_wasm_local_set(maps:get("ta", Fx, nil), _Th1),
                _Th3 = xa_be_wasm_scrub(Xs, Fx, _Th2),
                _Th4 = xa_obj_wasm_local_get(maps:get("ta", Fx, nil), _Th3),
                xa_obj_wasm_call(al_nth(0, xa_be_wasm_fn_info("rt_arena_exit", Mc)), _Th4)
            end,
            A2 = case (is_list(Dsts) andalso Dsts =/= []) of
                true -> xa_be_wasm_set(xa_air_v_dst_name(al_car(Dsts)), 126, Fx, A1);
                false -> xa_obj_wasm_drop(A1)
            end,
            al_cons(xa_be_wasm_reload(Xs, Fx, A2), al_cdr(R));
        false ->
            R_1 = xa_be_wasm_stage(Args, 0, Fx, Mc, A0),
            Keep = xa_be_wasm_scrub_keep_stage(Xs, xa_list_len(Args), Fx),
            A1_1 = begin
                _Th1_1 = al_car(R_1),
                _Th2_1 = xa_be_wasm_scrub_loop(0, maps:get("N", Fx, nil), Keep, Fx, _Th1_1),
                xa_obj_wasm_call(al_nth(0, xa_be_wasm_fn_info("rt_arena_exit_mv", Mc)), _Th2_1)
            end,
            A2_1 = xa_be_wasm_clear_stage(xa_list_len(Args), Fx, xa_be_wasm_unstage(Dsts, 0, Fx, A1_1)),
            al_cons(xa_be_wasm_reload(Xs, Fx, A2_1), al_cdr(R_1))
    end.

%% Keep-set for multi-value arena exit: live slots plus the staged result slots.
xa_be_wasm_scrub_keep_stage(Live, N, Fx) ->
    xa_be_wasm_keep_range(
        maps:get("K", Fx, nil),
        N,
        xa_be_wasm_set_add_list(xa_be_wasm_slot_ids(Live, Fx, nil), #{})
    ).

%% Add slot indices base..base+n-1 to a keep set.
xa_be_wasm_keep_range(Base, N, M) ->
    case (N =< 0) of
        true -> M;
        false -> xa_be_wasm_keep_range(al_wrap((Base + 1)), al_wrap((N - 1)), al_put(M, Base, true))
    end.

%% Move staged stage-slot values back into destinations.
xa_be_wasm_unstage(Dsts, J, Fx, Acc) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> Acc;
        false ->
            xa_be_wasm_unstage(
                al_cdr(Dsts),
                al_wrap((J + 1)),
                Fx,
                xa_be_wasm_set(
                    xa_air_v_dst_name(al_car(Dsts)),
                    126,
                    Fx,
                    begin
                        _Th1 = Acc,
                        _Th2 = xa_obj_wasm_local_get(maps:get("tsb", Fx, nil), _Th1),
                        xa_obj_wasm_mem(41, 3, al_wrap((8 * al_wrap((maps:get("K", Fx, nil) + J)))), _Th2)
                    end
                )
            )
    end.

%% Lower conversion/bit ops with a single operand.
xa_be_wasm_emit_unary(Ins, Op, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    Ty = xa_be_wasm_imm_type(Args),
    Src = case (Ty =:= nil orelse Ty =:= []) of
        true -> al_car(Args);
        false -> al_nth(1, Args)
    end,
    D = al_car(xa_air_inst_dsts(Ins)),
    Dn = xa_air_v_dst_name(D),
    Dt = xa_be_wasm_tyname(xa_air_v_dst_type(D)),
    Sty = xa_be_wasm_opty(Src, Fx),
    case (Op =:= "l.zext") of
        true -> case (Sty =:= "b1") of
            true ->
                R = xa_be_wasm_op(Src, 127, nil, Fx, Mc, Acc),
                al_cons(xa_be_wasm_set(Dn, 126, Fx, al_cons(173, al_car(R))), al_cdr(R));
            false ->
                R_1 = xa_be_wasm_op(Src, 126, nil, Fx, Mc, Acc),
                Zm = xa_be_wasm_zmask(Sty),
                al_cons(xa_be_wasm_set(
    Dn,
    126,
    Fx,
    case (Zm =:= nil orelse Zm =:= []) of
        true -> al_car(R_1);
        false -> al_cons(131, xa_obj_wasm_i64_const(Zm, al_car(R_1)))
    end
), al_cdr(R_1))
        end;
        false -> case (Op =:= "l.sext") of
            true -> case (Sty =:= "b1") of
                true ->
                    R_2 = xa_be_wasm_op(Src, 127, nil, Fx, Mc, xa_obj_wasm_i64_const(0, Acc)),
                    al_cons(xa_be_wasm_set(Dn, 126, Fx, [125 | al_cons(173, al_car(R_2))]), al_cdr(R_2));
                false ->
                    R_3 = xa_be_wasm_op(Src, 126, nil, Fx, Mc, Acc),
                    al_cons(xa_be_wasm_set(Dn, 126, Fx, xa_be_wasm_wrap(Dt, xa_be_wasm_wrap(Sty, al_car(R_3)))), al_cdr(R_3))
            end;
            false -> case (Op =:= "l.trunc") of
                true -> case (Dt =:= "b1") of
                    true ->
                        R_4 = xa_be_wasm_op(Src, 126, nil, Fx, Mc, Acc),
                        al_cons(xa_be_wasm_set(Dn, 127, Fx, al_cons(113, xa_obj_wasm_i32_const(1, al_cons(167, al_car(R_4))))), al_cdr(R_4));
                    false ->
                        R_5 = xa_be_wasm_op(Src, 126, nil, Fx, Mc, Acc),
                        al_cons(xa_be_wasm_set(Dn, 126, Fx, xa_be_wasm_wrap(Dt, al_car(R_5))), al_cdr(R_5))
                end;
                false -> case (Op =:= "l.bitcast") of
                    true -> Svt = xa_be_wasm_vt(Sty),
                    Dvt = xa_be_wasm_vt(Dt),
                    R_6 = xa_be_wasm_op(Src, Svt, nil, Fx, Mc, Acc),
                    A1 = case ((Svt =:= 125) andalso (Dvt =:= 126)) of
                        true -> [172 | al_cons(188, al_car(R_6))];
                        false -> case ((Svt =:= 126) andalso (Dvt =:= 125)) of
                            true -> [190 | al_cons(167, al_car(R_6))];
                            false -> xa_be_wasm_conv(Svt, Dvt, al_car(R_6))
                        end
                    end,
                    A2 = case ((Dvt =:= 126) andalso (Dt =:= "i32") andalso (not (Svt =:= 125))) of
                        true -> al_cons(196, A1);
                        false -> A1
                    end,
                    al_cons(xa_be_wasm_set(Dn, Dvt, Fx, A2), al_cdr(R_6));
                    false -> case (Op =:= "l.not") of
                        true -> case (Dt =:= "b1") of
                            true ->
                                R_7 = xa_be_wasm_op(Src, 127, nil, Fx, Mc, Acc),
                                al_cons(xa_be_wasm_set(Dn, 127, Fx, al_cons(69, al_car(R_7))), al_cdr(R_7));
                            false ->
                                R_8 = xa_be_wasm_op(Src, 126, nil, Fx, Mc, Acc),
                                al_cons(xa_be_wasm_set(
    Dn,
    126,
    Fx,
    xa_be_wasm_wrap(Dt, al_cons(133, xa_obj_wasm_i64_const(-1, al_car(R_8))))
), al_cdr(R_8))
                        end;
                        false -> case (Op =:= "l.neg") of
                            true -> R_9 = xa_be_wasm_op(Src, 126, nil, Fx, Mc, xa_obj_wasm_i64_const(0, Acc)),
                            al_cons(xa_be_wasm_set(Dn, 126, Fx, xa_be_wasm_wrap(Dt, al_cons(125, al_car(R_9)))), al_cdr(R_9));
                            false -> case (Op =:= "l.clz") of
                                true -> R_10 = xa_be_wasm_op(Src, 126, nil, Fx, Mc, Acc),
                                al_cons(xa_be_wasm_set(Dn, 126, Fx, al_cons(121, al_car(R_10))), al_cdr(R_10));
                                false -> case (Op =:= "l.ctz") of
                                    true -> R_11 = xa_be_wasm_op(Src, 126, nil, Fx, Mc, Acc),
                                    al_cons(xa_be_wasm_set(Dn, 126, Fx, al_cons(122, al_car(R_11))), al_cdr(R_11));
                                    false -> case (Op =:= "l.popcnt") of
                                        true -> R_12 = xa_be_wasm_op(Src, 126, nil, Fx, Mc, Acc),
                                        Zm_1 = xa_be_wasm_zmask(Dt),
                                        A1_1 = case (Zm_1 =:= nil orelse Zm_1 =:= []) of
                                            true -> al_car(R_12);
                                            false -> al_cons(131, xa_obj_wasm_i64_const(Zm_1, al_car(R_12)))
                                        end,
                                        al_cons(xa_be_wasm_set(Dn, 126, Fx, al_cons(123, A1_1)), al_cdr(R_12));
                                        false -> case (Op =:= "l.bswap") of
                                            true -> R_13 = xa_be_wasm_op(Src, 126, nil, Fx, Mc, Acc),
                                            A1_2 = xa_obj_wasm_call(al_nth(0, xa_be_wasm_fn_info("rt_wasm_bswap64", Mc)), al_car(R_13)),
                                            A2_1 = case (Dt =:= "i8") of
                                                true -> al_cons(194, al_car(R_13));
                                                false -> case (Dt =:= "i16") of
                                                    true -> [195 | al_cons(135, xa_obj_wasm_i64_const(48, A1_2))];
                                                    false -> case (Dt =:= "i32") of
                                                        true -> [196 | al_cons(135, xa_obj_wasm_i64_const(32, A1_2))];
                                                        false -> A1_2
                                                    end
                                                end
                                            end,
                                            al_cons(xa_be_wasm_set(Dn, 126, Fx, A2_1), al_cdr(R_13));
                                            false -> case (Op =:= "l.fsqrt") of
                                                true -> F32p = (Dt =:= "f32"),
                                                R_14 = xa_be_wasm_op(
                                                    Src,
                                                    case al_truthy(F32p) of
                                                        true -> 125;
                                                        false -> 124
                                                    end,
                                                    nil,
                                                    Fx,
                                                    Mc,
                                                    Acc
                                                ),
                                                al_cons(xa_be_wasm_set(
    Dn,
    case al_truthy(F32p) of
        true -> 125;
        false -> 124
    end,
    Fx,
    al_cons(case al_truthy(F32p) of
        true -> 145;
        false -> 159
    end, al_car(R_14))
), al_cdr(R_14));
                                                false -> case (Op =:= "l.cvt.i64.f64") of
                                                    true -> Tf = maps:get("tf", Fx, nil),
                                                    R_15 = xa_be_wasm_op(Src, 124, nil, Fx, Mc, Acc),
                                                    A1_3 = begin
                                                        _Th1 = al_car(R_15),
                                                        _Th2 = xa_obj_wasm_local_tee(Tf, _Th1),
                                                        _Th3 = xa_obj_wasm_local_get(Tf, _Th2),
                                                        _Th4 = xa_obj_wasm_op(97, _Th3),
                                                        _Th5 = xa_obj_wasm_local_get(Tf, _Th4),
                                                        _Th6 = xa_obj_wasm_f64_const_bits(-4332462841530417152, _Th5),
                                                        _Th7 = xa_obj_wasm_op(102, _Th6),
                                                        _Th8 = xa_obj_wasm_op(113, _Th7),
                                                        _Th9 = xa_obj_wasm_local_get(Tf, _Th8),
                                                        _Th10 = xa_obj_wasm_f64_const_bits(4890909195324358656, _Th9),
                                                        _Th11 = xa_obj_wasm_op(99, _Th10),
                                                        _Th12 = xa_obj_wasm_op(113, _Th11),
                                                        _Th13 = xa_obj_wasm_if(126, _Th12),
                                                        _Th14 = xa_obj_wasm_local_get(Tf, _Th13),
                                                        _Th15 = xa_obj_wasm_op(176, _Th14),
                                                        _Th16 = xa_obj_wasm_else(_Th15),
                                                        _Th17 = xa_obj_wasm_i64_const(-9223372036854775808, _Th16),
                                                        xa_obj_wasm_end(_Th17)
                                                    end,
                                                    al_cons(xa_be_wasm_set(Dn, 126, Fx, A1_3), al_cdr(R_15));
                                                    false -> case (Op =:= "l.cvt.f64.i64") of
                                                        true -> F32p_1 = (Dt =:= "f32"),
                                                        R_16 = xa_be_wasm_op(Src, 126, nil, Fx, Mc, Acc),
                                                        al_cons(xa_be_wasm_set(
    Dn,
    case al_truthy(F32p_1) of
        true -> 125;
        false -> 124
    end,
    Fx,
    al_cons(case al_truthy(F32p_1) of
        true -> 180;
        false -> 185
    end, al_car(R_16))
), al_cdr(R_16));
                                                        false -> case (Op =:= "l.cvt.f32.f64") of
                                                            true -> R_17 = xa_be_wasm_op(Src, 124, nil, Fx, Mc, Acc),
                                                            al_cons(xa_be_wasm_set(Dn, 125, Fx, al_cons(182, al_car(R_17))), al_cdr(R_17));
                                                            false -> case (Op =:= "l.cvt.f64.f32") of
                                                                true -> R_18 = xa_be_wasm_op(Src, 125, nil, Fx, Mc, Acc),
                                                                al_cons(xa_be_wasm_set(Dn, 124, Fx, al_cons(187, al_car(R_18))), al_cdr(R_18));
                                                                false -> error(("unsupported on wasm32: " ++ Op))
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

%% Lower l.rotr32 x k (32-bit rotate; sign-extended for i32 destinations, zero-extended otherwise).
xa_be_wasm_emit_rotr32(Ins, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    D = al_car(xa_air_inst_dsts(Ins)),
    R0 = xa_be_wasm_op(al_nth(0, Args), 127, nil, Fx, Mc, Acc),
    R1 = xa_be_wasm_op(al_nth(1, Args), 127, nil, Fx, al_cdr(R0), al_car(R0)),
    A2 = [case (xa_be_wasm_tyname(xa_air_v_dst_type(D)) =:= "i32") of
    true -> 172;
    false -> 173
end | al_cons(120, al_car(R1))],
    al_cons(xa_be_wasm_set(xa_air_v_dst_name(D), 126, Fx, A2), al_cdr(R1)).

%% Lower l.select c a b with numeric wasm `select`.
xa_be_wasm_emit_select(Ins, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    D = al_car(xa_air_inst_dsts(Ins)),
    Dn = xa_air_v_dst_name(D),
    Vt = xa_be_wasm_lvt(Dn, Fx),
    R0 = xa_be_wasm_op(al_nth(1, Args), Vt, nil, Fx, Mc, Acc),
    R1 = xa_be_wasm_op(al_nth(2, Args), Vt, nil, Fx, al_cdr(R0), al_car(R0)),
    R2 = xa_be_wasm_op(al_nth(0, Args), 127, nil, Fx, al_cdr(R1), al_car(R1)),
    al_cons(xa_be_wasm_set(Dn, Vt, Fx, xa_obj_wasm_select(al_car(R2))), al_cdr(R2)).

%% Lower l.fma a b c through the software fused multiply-add helper (f32 via exact f64 product).
xa_be_wasm_emit_fma(Ins, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    D = al_car(xa_air_inst_dsts(Ins)),
    F32p = (xa_be_wasm_tyname(xa_air_v_dst_type(D)) =:= "f32"),
    Vt = case al_truthy(F32p) of
        true -> 125;
        false -> 124
    end,
    R0 = xa_be_wasm_op(al_nth(0, Args), Vt, nil, Fx, Mc, Acc),
    A0 = case al_truthy(F32p) of
        true -> al_cons(187, al_car(R0));
        false -> al_car(R0)
    end,
    R1 = xa_be_wasm_op(al_nth(1, Args), Vt, nil, Fx, al_cdr(R0), A0),
    A1 = case al_truthy(F32p) of
        true -> al_cons(187, al_car(R1));
        false -> al_car(R1)
    end,
    R2 = xa_be_wasm_op(al_nth(2, Args), Vt, nil, Fx, al_cdr(R1), A1),
    A2 = case al_truthy(F32p) of
        true -> al_cons(187, al_car(R2));
        false -> al_car(R2)
    end,
    A3 = xa_obj_wasm_call(al_nth(0, xa_be_wasm_fn_info("rt_wasm_fma", Mc)), A2),
    al_cons(xa_be_wasm_set(
    xa_air_v_dst_name(D),
    Vt,
    Fx,
    case al_truthy(F32p) of
        true -> al_cons(182, A3);
        false -> A3
    end
), al_cdr(R2)).

%% Lower l.sym.addr: function symbols become closure-thunk table slots, data symbols their linear address.
xa_be_wasm_emit_sym_addr(Ins, Fx, Mc, Acc) ->
    Lbl = al_str(xa_air_v_op_arg1(al_car(xa_air_inst_args(Ins)))),
    Dn = xa_air_v_dst_name(al_car(xa_air_inst_dsts(Ins))),
    Fnm = xa_be_wasm_code_lbl_name(Lbl, Mc),
    case (Fnm =:= nil orelse Fnm =:= []) of
        true -> al_cons(xa_be_wasm_set(Dn, 126, Fx, xa_be_wasm_addr64(Lbl, 0, Acc)), Mc);
        false ->
            Sr = xa_be_wasm_thunk_slot(Fnm, Mc),
            al_cons(xa_be_wasm_set(Dn, 126, Fx, xa_obj_wasm_i64_const(al_car(Sr), Acc)), al_cdr(Sr))
    end.

%% Lower a call to the named intrinsic with no operands, storing an i64 result into the first destination.
xa_be_wasm_emit_nullary_call(Ins, Nm, Pre, Fx, Mc, Acc) ->
    A1 = xa_obj_wasm_call(al_nth(0, xa_be_wasm_fn_info(Nm, Mc)), xa_be_wasm_acc_append(Pre, Acc)),
    Dsts = xa_air_inst_dsts(Ins),
    al_cons(case (is_list(Dsts) andalso Dsts =/= []) of
    true -> xa_be_wasm_set(xa_air_v_dst_name(al_car(Dsts)), 126, Fx, A1);
    false -> xa_obj_wasm_drop(A1)
end, Mc).

%% Main per-instruction AIR-L -> wasm lowering dispatcher (every opcode lowered or rejected explicitly).
xa_be_wasm_lower_inst(Ins, Bi, Ii, Fx, Mc, Acc) ->
    Op = al_str(xa_air_inst_op(Ins)),
    Args = xa_air_inst_args(Ins),
    Dsts = xa_air_inst_dsts(Ins),
    D0 = case (is_list(Dsts) andalso Dsts =/= []) of
        true -> xa_air_v_dst_name(al_car(Dsts));
        false -> nil
    end,
    case (Op =:= "h.const") of
        true -> R = xa_be_wasm_op(al_car(Args), xa_be_wasm_lvt(D0, Fx), true, Fx, Mc, Acc),
        al_cons(xa_be_wasm_set(D0, xa_be_wasm_lvt(D0, Fx), Fx, al_car(R)), al_cdr(R));
        false -> case (Op =:= "l.add") of
            true -> xa_be_wasm_alu(Ins, 124, 106, Fx, Mc, Acc);
            false -> case (Op =:= "l.sub") of
                true -> xa_be_wasm_alu(Ins, 125, 107, Fx, Mc, Acc);
                false -> case (Op =:= "l.mul") of
                    true -> xa_be_wasm_alu(Ins, 126, 108, Fx, Mc, Acc);
                    false -> case (Op =:= "l.and") of
                        true -> xa_be_wasm_alu(Ins, 131, 113, Fx, Mc, Acc);
                        false -> case (Op =:= "l.or") of
                            true -> xa_be_wasm_alu(Ins, 132, 114, Fx, Mc, Acc);
                            false -> case (Op =:= "l.xor") of
                                true -> xa_be_wasm_alu(Ins, 133, 115, Fx, Mc, Acc);
                                false -> case (Op =:= "l.ptr.add") of
                                    true -> xa_be_wasm_alu(Ins, 124, 106, Fx, Mc, Acc);
                                    false -> case (Op =:= "l.eq") of
                                        true -> xa_be_wasm_cmp(Ins, 81, 70, Fx, Mc, Acc);
                                        false -> case (Op =:= "l.ne") of
                                            true -> xa_be_wasm_cmp(Ins, 82, 71, Fx, Mc, Acc);
                                            false -> case (Op =:= "l.lt") of
                                                true -> xa_be_wasm_cmp(Ins, 83, 72, Fx, Mc, Acc);
                                                false -> case (Op =:= "l.le") of
                                                    true -> xa_be_wasm_cmp(Ins, 87, 76, Fx, Mc, Acc);
                                                    false -> case (Op =:= "l.gt") of
                                                        true -> xa_be_wasm_cmp(Ins, 85, 74, Fx, Mc, Acc);
                                                        false -> case (Op =:= "l.ge") of
                                                            true -> xa_be_wasm_cmp(Ins, 89, 78, Fx, Mc, Acc);
                                                            false -> case (Op =:= "l.ult") of
                                                                true -> xa_be_wasm_cmp(Ins, 84, 73, Fx, Mc, Acc);
                                                                false -> case (Op =:= "l.ule") of
                                                                    true -> xa_be_wasm_cmp(Ins, 88, 77, Fx, Mc, Acc);
                                                                    false -> case (Op =:= "l.ugt") of
                                                                        true -> xa_be_wasm_cmp(Ins, 86, 75, Fx, Mc, Acc);
                                                                        false -> case (Op =:= "l.uge") of
                                                                            true -> xa_be_wasm_cmp(Ins, 90, 79, Fx, Mc, Acc);
                                                                            false -> case (Op =:= "l.shl") of
                                                                                true -> xa_be_wasm_shift(Ins, "shl", Fx, Mc, Acc);
                                                                                false -> case (Op =:= "l.shr") of
                                                                                    true -> xa_be_wasm_shift(Ins, "shr", Fx, Mc, Acc);
                                                                                    false -> case (Op =:= "l.sar") of
                                                                                        true -> xa_be_wasm_shift(Ins, "sar", Fx, Mc, Acc);
                                                                                        false -> case (Op =:= "l.add.ovf") of
                                                                                            true -> xa_be_wasm_ovf(Ins, "add", Fx, Mc, Acc);
                                                                                            false -> case (Op =:= "l.sub.ovf") of
                                                                                                true -> xa_be_wasm_ovf(Ins, "sub", Fx, Mc, Acc);
                                                                                                false -> case (Op =:= "l.mul.ovf") of
                                                                                                    true -> xa_be_wasm_ovf(Ins, "mul", Fx, Mc, Acc);
                                                                                                    false -> case (Op =:= "l.add.c") of
                                                                                                        true -> xa_be_wasm_ovf(Ins, "addc", Fx, Mc, Acc);
                                                                                                        false -> case (Op =:= "l.sub.c") of
                                                                                                            true -> xa_be_wasm_ovf(Ins, "subc", Fx, Mc, Acc);
                                                                                                            false -> case (Op =:= "l.sdiv") of
                                                                                                                true -> xa_be_wasm_divrem(Ins, "sdiv", Fx, Mc, Acc);
                                                                                                                false -> case (Op =:= "l.udiv") of
                                                                                                                    true -> xa_be_wasm_divrem(Ins, "udiv", Fx, Mc, Acc);
                                                                                                                    false -> case (Op =:= "l.srem") of
                                                                                                                        true -> xa_be_wasm_divrem(Ins, "srem", Fx, Mc, Acc);
                                                                                                                        false -> case (Op =:= "l.urem") of
                                                                                                                            true -> xa_be_wasm_divrem(Ins, "urem", Fx, Mc, Acc);
                                                                                                                            false -> case ((Op =:= "l.mulh") orelse (Op =:= "l.umulh")) of
                                                                                                                                true -> R_1 = xa_be_wasm_op2(Args, 126, Fx, Mc, Acc),
                                                                                                                                al_cons(xa_be_wasm_set(
    D0,
    126,
    Fx,
    xa_obj_wasm_call(
        al_nth(0, xa_be_wasm_fn_info(
            case (Op =:= "l.mulh") of
                true -> "rt_wasm_mulh";
                false -> "rt_wasm_umulh"
            end,
            Mc
        )),
        al_car(R_1)
    )
), al_cdr(R_1));
                                                                                                                                false -> case (Op =:= "l.select") of
                                                                                                                                    true -> xa_be_wasm_emit_select(Ins, Fx, Mc, Acc);
                                                                                                                                    false -> case ((Op =:= "l.val.bits") orelse
                                                                                                                                        (Op =:= "l.ptr.to.i64") orelse
                                                                                                                                        (Op =:= "l.i64.to.ptr") orelse
                                                                                                                                        (Op =:= "l.val.from.i64") orelse
                                                                                                                                        (Op =:= "h.refine")) of
                                                                                                                                        true -> xa_be_wasm_move(Ins, Fx, Mc, Acc);
                                                                                                                                        false -> case (Op =:= "l.fix.word") of
                                                                                                                                            true -> case (not al_null(xa_air_v_get_attr(xa_air_inst_attrs(Ins), "tag0"))) of
                                                                                                                                                true -> xa_be_wasm_move(Ins, Fx, Mc, Acc);
                                                                                                                                                false ->
                                                                                                                                                    R_2 = xa_be_wasm_op(al_car(Args), 126, nil, Fx, Mc, Acc),
                                                                                                                                                    al_cons(xa_be_wasm_set(D0, 126, Fx, al_cons(131, xa_obj_wasm_i64_const(-8, al_car(R_2)))), al_cdr(R_2))
                                                                                                                                            end;
                                                                                                                                            false -> case (Op =:= "l.tag") of
                                                                                                                                                true -> R_3 = xa_be_wasm_op(al_car(Args), 126, nil, Fx, Mc, Acc),
                                                                                                                                                al_cons(xa_be_wasm_set(
    D0,
    126,
    Fx,
    al_cons(124, xa_obj_wasm_i64_const(xa_air_v_op_arg1(al_nth(1, Args)), al_car(R_3)))
), al_cdr(R_3));
                                                                                                                                                false -> case (Op =:= "l.addr") of
                                                                                                                                                    true -> R_4 = xa_be_wasm_op(al_car(Args), 126, nil, Fx, Mc, Acc),
                                                                                                                                                    al_cons(xa_be_wasm_set(D0, 126, Fx, al_cons(131, xa_obj_wasm_i64_const(-8, al_car(R_4)))), al_cdr(R_4));
                                                                                                                                                    false -> case ((Op =:= "l.load") orelse
                                                                                                                                                        (Op =:= "l.load.imm") orelse
                                                                                                                                                        (Op =:= "l.load.vol") orelse
                                                                                                                                                        (Op =:= "l.load.acq") orelse
                                                                                                                                                        (Op =:= "l.load.sc")) of
                                                                                                                                                        true -> xa_be_wasm_emit_load(Ins, Fx, Mc, Acc);
                                                                                                                                                        false -> case ((Op =:= "l.store") orelse (Op =:= "l.store.rel") orelse (Op =:= "l.store.sc")) of
                                                                                                                                                            true -> xa_be_wasm_emit_store(Ins, Fx, Mc, Acc);
                                                                                                                                                            false -> case (Op =:= "l.loadx") of
                                                                                                                                                                true -> xa_be_wasm_emit_loadx(Ins, Fx, Mc, Acc);
                                                                                                                                                                false -> case (Op =:= "l.storex") of
                                                                                                                                                                    true -> xa_be_wasm_emit_storex(Ins, Fx, Mc, Acc);
                                                                                                                                                                    false -> case (Op =:= "l.store.wb") of
                                                                                                                                                                        true -> xa_be_wasm_emit_store_wb(Ins, Fx, Mc, Acc);
                                                                                                                                                                        false -> case (Op =:= "l.alloc") of
                                                                                                                                                                            true -> xa_be_wasm_emit_alloc(Ins, Bi, Ii, Fx, Mc, Acc);
                                                                                                                                                                            false -> case (Op =:= "l.alloc.fill") of
                                                                                                                                                                                true -> xa_be_wasm_emit_alloc_fill(Ins, Bi, Ii, Fx, Mc, Acc);
                                                                                                                                                                                false -> case (Op =:= "l.alloca") of
                                                                                                                                                                                    true -> Off = maps:get(D0, maps:get("alloca", Fx, nil), nil),
                                                                                                                                                                                    al_cons(xa_be_wasm_set(
    D0,
    126,
    Fx,
    begin
        _Th1 = Acc,
        _Th2 = xa_obj_wasm_local_get(maps:get("tlow", Fx, nil), _Th1),
        _Th3 = xa_obj_wasm_op(173, _Th2),
        _Th4 = xa_obj_wasm_i64_const(Off, _Th3),
        xa_obj_wasm_op(124, _Th4)
    end
), Mc);
                                                                                                                                                                                    false -> case (Op =:= "l.hp.get") of
                                                                                                                                                                                        true -> al_cons(xa_be_wasm_set(D0, 126, Fx, xa_obj_wasm_global_get(xa_be_wasm_g_hp(), Acc)), Mc);
                                                                                                                                                                                        false -> case (Op =:= "l.hl.get") of
                                                                                                                                                                                            true -> al_cons(xa_be_wasm_set(D0, 126, Fx, xa_obj_wasm_global_get(xa_be_wasm_g_hl(), Acc)), Mc);
                                                                                                                                                                                            false -> case (Op =:= "l.fp.get") of
                                                                                                                                                                                                true -> al_cons(xa_be_wasm_set(D0, 126, Fx, xa_obj_wasm_global_get(xa_be_wasm_g_fp(), Acc)), Mc);
                                                                                                                                                                                                false -> case (Op =:= "l.clo.self") of
                                                                                                                                                                                                    true -> al_cons(xa_be_wasm_set(D0, 126, Fx, xa_obj_wasm_global_get(xa_be_wasm_g_clo(), Acc)), Mc);
                                                                                                                                                                                                    false -> case (Op =:= "l.hp.set") of
                                                                                                                                                                                                        true -> R_5 = xa_be_wasm_op(al_car(Args), 126, nil, Fx, Mc, Acc),
                                                                                                                                                                                                        al_cons(xa_obj_wasm_global_set(xa_be_wasm_g_hp(), al_car(R_5)), al_cdr(R_5));
                                                                                                                                                                                                        false -> case (Op =:= "l.hl.set") of
                                                                                                                                                                                                            true -> R_6 = xa_be_wasm_op(al_car(Args), 126, nil, Fx, Mc, Acc),
                                                                                                                                                                                                            al_cons(xa_obj_wasm_global_set(xa_be_wasm_g_hl(), al_car(R_6)), al_cdr(R_6));
                                                                                                                                                                                                            false -> case (Op =:= "l.sym.addr") of
                                                                                                                                                                                                                true -> xa_be_wasm_emit_sym_addr(Ins, Fx, Mc, Acc);
                                                                                                                                                                                                                false -> case (Op =:= "l.tc.load") of
                                                                                                                                                                                                                    true -> xa_be_wasm_emit_tc_load(Ins, Fx, Mc, Acc);
                                                                                                                                                                                                                    false -> case (Op =:= "l.tc.store") of
                                                                                                                                                                                                                        true -> xa_be_wasm_emit_tc_store(Ins, Fx, Mc, Acc);
                                                                                                                                                                                                                        false -> case (Op =:= "l.memcpy") of
                                                                                                                                                                                                                            true -> xa_be_wasm_emit_mem_bulk(Ins, true, Fx, Mc, Acc);
                                                                                                                                                                                                                            false -> case (Op =:= "l.memset") of
                                                                                                                                                                                                                                true -> xa_be_wasm_emit_mem_bulk(Ins, nil, Fx, Mc, Acc);
                                                                                                                                                                                                                                false -> case (Op =:= "l.cas") of
                                                                                                                                                                                                                                    true -> xa_be_wasm_emit_atomic(Ins, "cas", Fx, Mc, Acc);
                                                                                                                                                                                                                                    false -> case (Op =:= "l.xadd") of
                                                                                                                                                                                                                                        true -> xa_be_wasm_emit_atomic(Ins, "xadd", Fx, Mc, Acc);
                                                                                                                                                                                                                                        false -> case (Op =:= "l.xchg") of
                                                                                                                                                                                                                                            true -> xa_be_wasm_emit_atomic(Ins, "xchg", Fx, Mc, Acc);
                                                                                                                                                                                                                                            false -> case (Op =:= "l.fadd") of
                                                                                                                                                                                                                                                true -> xa_be_wasm_fbin(Ins, 160, 146, Fx, Mc, Acc);
                                                                                                                                                                                                                                                false -> case (Op =:= "l.fsub") of
                                                                                                                                                                                                                                                    true -> xa_be_wasm_fbin(Ins, 161, 147, Fx, Mc, Acc);
                                                                                                                                                                                                                                                    false -> case (Op =:= "l.fmul") of
                                                                                                                                                                                                                                                        true -> xa_be_wasm_fbin(Ins, 162, 148, Fx, Mc, Acc);
                                                                                                                                                                                                                                                        false -> case (Op =:= "l.fdiv") of
                                                                                                                                                                                                                                                            true -> xa_be_wasm_fbin(Ins, 163, 149, Fx, Mc, Acc);
                                                                                                                                                                                                                                                            false -> case (Op =:= "l.fma") of
                                                                                                                                                                                                                                                                true -> xa_be_wasm_emit_fma(Ins, Fx, Mc, Acc);
                                                                                                                                                                                                                                                                false -> case (Op =:= "l.fcmp") of
                                                                                                                                                                                                                                                                    true -> xa_be_wasm_fcmp(Ins, Fx, Mc, Acc);
                                                                                                                                                                                                                                                                    false -> case ((Op =:= "l.zext") orelse
                                                                                                                                                                                                                                                                        (Op =:= "l.sext") orelse
                                                                                                                                                                                                                                                                        (Op =:= "l.trunc") orelse
                                                                                                                                                                                                                                                                        (Op =:= "l.bitcast") orelse
                                                                                                                                                                                                                                                                        (Op =:= "l.not") orelse
                                                                                                                                                                                                                                                                        (Op =:= "l.neg") orelse
                                                                                                                                                                                                                                                                        (Op =:= "l.clz") orelse
                                                                                                                                                                                                                                                                        (Op =:= "l.ctz") orelse
                                                                                                                                                                                                                                                                        (Op =:= "l.popcnt") orelse
                                                                                                                                                                                                                                                                        (Op =:= "l.bswap") orelse
                                                                                                                                                                                                                                                                        (Op =:= "l.fsqrt") orelse
                                                                                                                                                                                                                                                                        (Op =:= "l.cvt.i64.f64") orelse
                                                                                                                                                                                                                                                                        (Op =:= "l.cvt.f64.i64") orelse
                                                                                                                                                                                                                                                                        (Op =:= "l.cvt.f32.f64") orelse
                                                                                                                                                                                                                                                                        (Op =:= "l.cvt.f64.f32")) of
                                                                                                                                                                                                                                                                        true -> xa_be_wasm_emit_unary(Ins, Op, Fx, Mc, Acc);
                                                                                                                                                                                                                                                                        false -> case (Op =:= "l.rotr32") of
                                                                                                                                                                                                                                                                            true -> xa_be_wasm_emit_rotr32(Ins, Fx, Mc, Acc);
                                                                                                                                                                                                                                                                            false -> case (Op =:= "l.cycles") of
                                                                                                                                                                                                                                                                                true -> xa_be_wasm_emit_nullary_call(Ins, "rt_wasm_clock_ns", xa_obj_wasm_i64_const(1, nil), Fx, Mc, Acc);
                                                                                                                                                                                                                                                                                false -> case (Op =:= "l.cpu.has") of
                                                                                                                                                                                                                                                                                    true -> al_cons(xa_be_wasm_set(D0, 126, Fx, xa_obj_wasm_i64_const(0, Acc)), Mc);
                                                                                                                                                                                                                                                                                    false -> case ((Op =:= "l.fence") orelse
                                                                                                                                                                                                                                                                                        (Op =:= "l.spin-hint") orelse
                                                                                                                                                                                                                                                                                        (Op =:= "l.icache.flush") orelse
                                                                                                                                                                                                                                                                                        (Op =:= "v.zeroupper")) of
                                                                                                                                                                                                                                                                                        true -> al_cons(Acc, Mc);
                                                                                                                                                                                                                                                                                        false -> case (Op =:= "l.sys") of
                                                                                                                                                                                                                                                                                            true -> xa_be_wasm_emit_sys(Ins, Bi, Ii, Fx, Mc, Acc);
                                                                                                                                                                                                                                                                                            false -> case ((Op =:= "call") orelse (Op =:= "call.u") orelse (Op =:= "call.rt")) of
                                                                                                                                                                                                                                                                                                true -> xa_be_wasm_emit_call(Ins, Bi, Ii, Fx, Mc, Acc);
                                                                                                                                                                                                                                                                                                false -> case ((Op =:= "call.clo") orelse (Op =:= "h.mv.call")) of
                                                                                                                                                                                                                                                                                                    true -> xa_be_wasm_emit_call_clo(Ins, Bi, Ii, Fx, Mc, Acc);
                                                                                                                                                                                                                                                                                                    false -> case ((Op =:= "call.ext") orelse (Op =:= "call.ext.raw")) of
                                                                                                                                                                                                                                                                                                        true -> xa_be_wasm_emit_call_ext(Ins, Bi, Ii, Fx, Mc, Acc);
                                                                                                                                                                                                                                                                                                        false -> case (Op =:= "h.clo.new") of
                                                                                                                                                                                                                                                                                                            true -> xa_be_wasm_emit_clo_new(Ins, Bi, Ii, Fx, Mc, Acc);
                                                                                                                                                                                                                                                                                                            false -> case (Op =:= "h.arena.enter") of
                                                                                                                                                                                                                                                                                                                true -> Xs = xa_be_wasm_across(Bi, Ii, Fx),
                                                                                                                                                                                                                                                                                                                al_cons(begin
    _Th1_1 = Acc,
    _Th2_1 = xa_be_wasm_spill(Xs, Fx, _Th1_1),
    _Th3_1 = xa_obj_wasm_call(al_nth(0, xa_be_wasm_fn_info("rt_arena_enter", Mc)), _Th2_1),
    xa_be_wasm_reload(Xs, Fx, _Th3_1)
end, Mc);
                                                                                                                                                                                                                                                                                                                false -> case (Op =:= "h.arena.exit") of
                                                                                                                                                                                                                                                                                                                    true -> xa_be_wasm_emit_arena_exit(Ins, Bi, Ii, Fx, Mc, Acc);
                                                                                                                                                                                                                                                                                                                    false -> case (Op =:= "v.load") of
                                                                                                                                                                                                                                                                                                                        true -> R_7 = xa_be_wasm_addr(al_nth(1, Args), al_nth(2, Args), 16, Fx, Mc, Acc),
                                                                                                                                                                                                                                                                                                                        al_cons(xa_be_wasm_set(D0, 123, Fx, xa_be_wasm_load_ty("vec", al_car(R_7))), al_cdr(R_7));
                                                                                                                                                                                                                                                                                                                        false -> case (Op =:= "v.store") of
                                                                                                                                                                                                                                                                                                                            true -> R0 = xa_be_wasm_addr(al_nth(1, Args), al_nth(2, Args), 16, Fx, Mc, Acc),
                                                                                                                                                                                                                                                                                                                            R1 = xa_be_wasm_op(al_nth(3, Args), 123, nil, Fx, al_cdr(R0), al_car(R0)),
                                                                                                                                                                                                                                                                                                                            al_cons(xa_be_wasm_store_ty("vec", al_car(R1)), al_cdr(R1));
                                                                                                                                                                                                                                                                                                                            false -> error(("unsupported on wasm32: AIR-L op " ++ Op))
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
                        end
                    end
                end
            end
        end
    end.

%% Wasm valtype of an FFI scalar type at the host boundary (i64/u64/int -> i64, f64, f32, else i32).
xa_be_wasm_ffi_vt(Ty) ->
    S = al_str(Ty),
    case ((S =:= "i64") orelse (S =:= "u64") orelse (S =:= "int")) of
        true -> 126;
        false -> case (S =:= "f64") of
            true -> 124;
            false -> case (S =:= "f32") of
                true -> 125;
                false -> 127
            end
        end
    end.

%% Lower call.ext / call.ext.raw to a declared extern-c host import (fail closed for any other symbol). The import runs
%% inside a host import record, so an export the host re-enters can roll back to this call site and the caller resumes
%% on its own shadow frame and arena state even if the host caught a trap of a nested export.
xa_be_wasm_emit_call_ext(Ins, Bi, Ii, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    Sym = al_str(xa_air_v_op_arg1(al_car(Args))),
    Imp = maps:get(Sym, maps:get("imports", Mc, nil), nil),
    case (Imp =:= nil orelse Imp =:= []) of
        true -> error(("unsupported on wasm32: call.ext " ++ Sym ++ " (only declared extern-c host imports are callable)"));
        false ->
            Cargs = al_cdr(al_cdr(Args)),
            Pvts = al_nth(1, Imp),
            Xs = xa_be_wasm_across(Bi, Ii, Fx),
            A0 = xa_be_wasm_spill(Xs, Fx, Acc),
            R = xa_be_wasm_ext_args(Cargs, Pvts, Fx, Mc, A0),
            A1 = begin
                _Th1 = al_car(R),
                _Th2 = xa_be_wasm_host_enter(Fx, Mc, _Th1),
                _Th3 = xa_obj_wasm_call(al_nth(0, Imp), _Th2),
                xa_obj_wasm_call(xa_be_wasm_fidx("rt_wasm_host_return", Mc), _Th3)
            end,
            Rvt = al_nth(2, Imp),
            Dsts = xa_air_inst_dsts(Ins),
            A2 = case (Dsts =:= nil orelse Dsts =:= []) of
                true -> case (Rvt =:= nil orelse Rvt =:= []) of
                    true -> A1;
                    false -> xa_obj_wasm_drop(A1)
                end;
                false -> case (Rvt =:= nil orelse Rvt =:= []) of
                    true -> xa_be_wasm_set(xa_air_v_dst_name(al_car(Dsts)), 126, Fx, xa_obj_wasm_i64_const(0, A1));
                    false -> case (Rvt =:= 127) of
                        true -> xa_be_wasm_set(
                            xa_air_v_dst_name(al_car(Dsts)),
                            126,
                            Fx,
                            al_cons(case al_truthy(al_nth(3, Imp)) of
                                true -> 172;
                                false -> 173
                            end, A1)
                        );
                        false -> xa_be_wasm_set(xa_air_v_dst_name(al_car(Dsts)), Rvt, Fx, A1)
                    end
                end
            end,
            al_cons(xa_be_wasm_reload(Xs, Fx, A2), al_cdr(R))
    end.

%% Push extern-call arguments converted to their host valtypes (i64 raw words wrap to i32 where needed).
xa_be_wasm_ext_args(Ops, Vts, Fx, Mc, Acc) ->
    case ((Ops =:= nil orelse Ops =:= []) orelse (Vts =:= nil orelse Vts =:= [])) of
        true -> al_cons(Acc, Mc);
        false -> R = xa_be_wasm_op(
            al_car(Ops),
            case (al_car(Vts) =:= 127) of
                true -> 126;
                false -> al_car(Vts)
            end,
            nil,
            Fx,
            Mc,
            Acc
        ),
        xa_be_wasm_ext_args(
            al_cdr(Ops),
            al_cdr(Vts),
            Fx,
            al_cdr(R),
            case (al_car(Vts) =:= 127) of
                true -> al_cons(167, al_car(R));
                false -> al_car(R)
            end
        )
    end.

%% Push a host import record ({previous record, $fp, arena depth, FFI cleanup head, c-str scratch top, $act}) below
%% $ssp, publish it as $imp_rec and clear the in-wasm flag for the host call; the call arguments stay on the operand
%% stack. A record that would reach the 64 KiB red zone raises the recoverable Stack overflow error instead.
%% rt_wasm_host_return pops the record once the import returns.
xa_be_wasm_host_enter(Fx, Mc, Acc) ->
    Ta = maps:get("ta", Fx, nil),
    _Th1 = Acc,
    _Th2 = xa_obj_wasm_global_get(xa_be_wasm_g_ssp(), _Th1),
    _Th3 = xa_obj_wasm_i64_const(xa_be_wasm_host_rec_size(), _Th2),
    _Th4 = xa_obj_wasm_op(125, _Th3),
    _Th5 = xa_obj_wasm_local_tee(Ta, _Th4),
    _Th6 = xa_obj_wasm_i64_const(xa_be_wasm_shadow_soft(), _Th5),
    _Th7 = xa_obj_wasm_op(83, _Th6),
    _Th8 = xa_obj_wasm_if(64, _Th7),
    _Th9 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_sb_stack_err", Mc), _Th8),
    _Th10 = xa_obj_wasm_unreachable(_Th9),
    _Th11 = xa_obj_wasm_end(_Th10),
    _Th12 = xa_obj_wasm_local_get(Ta, _Th11),
    _Th13 = xa_obj_wasm_global_set(xa_be_wasm_g_ssp(), _Th12),
    _Th14 = xa_obj_wasm_local_get(Ta, _Th13),
    _Th15 = xa_obj_wasm_op(167, _Th14),
    _Th16 = xa_obj_wasm_global_get(xa_be_wasm_g_imp_rec(), _Th15),
    _Th17 = xa_obj_wasm_mem(55, 3, 0, _Th16),
    _Th18 = xa_obj_wasm_local_get(Ta, _Th17),
    _Th19 = xa_obj_wasm_op(167, _Th18),
    _Th20 = xa_obj_wasm_global_get(xa_be_wasm_g_fp(), _Th19),
    _Th21 = xa_obj_wasm_mem(55, 3, 8, _Th20),
    _Th22 = xa_obj_wasm_local_get(Ta, _Th21),
    _Th23 = xa_obj_wasm_op(167, _Th22),
    _Th24 = xa_obj_wasm_i32_const(xa_be_wasm_tc_arena_depth(), _Th23),
    _Th25 = xa_obj_wasm_mem(41, 3, 0, _Th24),
    _Th26 = xa_obj_wasm_mem(55, 3, 16, _Th25),
    _Th27 = xa_obj_wasm_local_get(Ta, _Th26),
    _Th28 = xa_obj_wasm_op(167, _Th27),
    _Th29 = xa_obj_wasm_i32_const(xa_be_wasm_tc_ffi_top(), _Th28),
    _Th30 = xa_obj_wasm_mem(41, 3, 0, _Th29),
    _Th31 = xa_obj_wasm_mem(55, 3, 24, _Th30),
    _Th32 = xa_obj_wasm_local_get(Ta, _Th31),
    _Th33 = xa_obj_wasm_op(167, _Th32),
    _Th34 = xa_obj_wasm_i32_const(xa_be_wasm_tc_cstr_top(), _Th33),
    _Th35 = xa_obj_wasm_mem(41, 3, 0, _Th34),
    _Th36 = xa_obj_wasm_mem(55, 3, 32, _Th35),
    _Th37 = xa_obj_wasm_local_get(Ta, _Th36),
    _Th38 = xa_obj_wasm_op(167, _Th37),
    _Th39 = xa_obj_wasm_global_get(xa_be_wasm_g_act(), _Th38),
    _Th40 = xa_obj_wasm_op(173, _Th39),
    _Th41 = xa_obj_wasm_mem(55, 3, 40, _Th40),
    _Th42 = xa_obj_wasm_local_get(Ta, _Th41),
    _Th43 = xa_obj_wasm_global_set(xa_be_wasm_g_imp_rec(), _Th42),
    _Th44 = xa_obj_wasm_i32_const(0, _Th43),
    xa_obj_wasm_global_set(xa_be_wasm_g_act(), _Th44).

%% Emit the frame epilogue (restore $fp and $ssp) when the function owns a shadow frame.
xa_be_wasm_epi(Fx, Acc) ->
    case (not al_truthy(maps:get("framed", Fx, nil))) of
        true -> Acc;
        false ->
            _Th1 = Acc,
            _Th2 = xa_obj_wasm_local_get(maps:get("tprev", Fx, nil), _Th1),
            _Th3 = xa_obj_wasm_global_set(xa_be_wasm_g_fp(), _Th2),
            _Th4 = xa_obj_wasm_local_get(maps:get("tsb", Fx, nil), _Th3),
            _Th5 = xa_obj_wasm_op(173, _Th4),
            _Th6 = xa_obj_wasm_i64_const(al_wrap((8 * al_wrap((maps:get("N", Fx, nil) + 2)))), _Th5),
            _Th7 = xa_obj_wasm_op(124, _Th6),
            xa_obj_wasm_global_set(xa_be_wasm_g_ssp(), _Th7)
    end.

%% Emit the frame prologue: check the shadow stack, allocate [raw area | N GC slots | N | prev-fp], zero slots, link
%% $fp. Ordinary functions must stay above the 64 KiB red zone (rt_sb_stack_err raises the recoverable Stack overflow
%% error); noguard runtime routines, the whole fatal-error path among them, may use the red zone down to the shadow
%% floor, where rt_wasm_stack_trap reports the overflow without a frame, so reporting it never recurses. The signed
%% compare keeps a frame larger than $ssp from wrapping past the check.
xa_be_wasm_pro(Fx, Mc, Acc) ->
    case (not al_truthy(maps:get("framed", Fx, nil))) of
        true -> Acc;
        false ->
            N = maps:get("N", Fx, nil),
            Rb = maps:get("R", Fx, nil),
            Ta = maps:get("ta", Fx, nil),
            Tot = al_wrap((al_wrap((8 * al_wrap((N + 2)))) + Rb)),
            Ng = maps:get("noguard", Fx, nil),
            Lim = case al_truthy(Ng) of
                true -> xa_be_wasm_shadow_lo();
                false -> xa_be_wasm_shadow_soft()
            end,
            Err = xa_be_wasm_fidx(
                case al_truthy(Ng) of
                    true -> "rt_wasm_stack_trap";
                    false -> "rt_sb_stack_err"
                end,
                Mc
            ),
            A0 = begin
                _Th1 = Acc,
                _Th2 = xa_obj_wasm_global_get(xa_be_wasm_g_ssp(), _Th1),
                _Th3 = xa_obj_wasm_i64_const(Tot, _Th2),
                _Th4 = xa_obj_wasm_op(125, _Th3),
                _Th5 = xa_obj_wasm_local_tee(Ta, _Th4),
                _Th6 = xa_obj_wasm_i64_const(Lim, _Th5),
                _Th7 = xa_obj_wasm_op(83, _Th6),
                _Th8 = xa_obj_wasm_if(64, _Th7),
                _Th9 = xa_obj_wasm_call(Err, _Th8),
                _Th10 = xa_obj_wasm_unreachable(_Th9),
                _Th11 = xa_obj_wasm_end(_Th10),
                _Th12 = xa_obj_wasm_local_get(Ta, _Th11),
                _Th13 = xa_obj_wasm_op(167, _Th12),
                _Th14 = xa_obj_wasm_local_set(maps:get("tlow", Fx, nil), _Th13),
                _Th15 = xa_obj_wasm_local_get(Ta, _Th14),
                _Th16 = xa_obj_wasm_i64_const(Rb, _Th15),
                _Th17 = xa_obj_wasm_op(124, _Th16),
                _Th18 = xa_obj_wasm_op(167, _Th17),
                _Th19 = xa_obj_wasm_local_set(maps:get("tsb", Fx, nil), _Th18),
                _Th20 = xa_obj_wasm_global_get(xa_be_wasm_g_fp(), _Th19),
                _Th21 = xa_obj_wasm_local_set(maps:get("tprev", Fx, nil), _Th20),
                _Th22 = xa_obj_wasm_local_get(maps:get("tsb", Fx, nil), _Th21),
                _Th23 = xa_obj_wasm_local_get(maps:get("tprev", Fx, nil), _Th22),
                _Th24 = xa_obj_wasm_mem(55, 3, al_wrap((8 * al_wrap((N + 1)))), _Th23),
                _Th25 = xa_obj_wasm_local_get(maps:get("tsb", Fx, nil), _Th24),
                _Th26 = xa_obj_wasm_i64_const(N, _Th25),
                xa_obj_wasm_mem(55, 3, al_wrap((8 * N)), _Th26)
            end,
            A1 = case (N > 0) of
                true ->
                    _Th1_1 = A0,
                    _Th2_1 = xa_obj_wasm_local_get(maps:get("tsb", Fx, nil), _Th1_1),
                    _Th3_1 = xa_obj_wasm_i32_const(0, _Th2_1),
                    _Th4_1 = xa_obj_wasm_i32_const(al_wrap((8 * N)), _Th3_1),
                    xa_obj_wasm_memory_fill(_Th4_1);
                false -> A0
            end,
            _Th1_2 = A1,
            _Th2_2 = xa_obj_wasm_local_get(maps:get("tsb", Fx, nil), _Th1_2),
            _Th3_2 = xa_obj_wasm_op(173, _Th2_2),
            _Th4_2 = xa_obj_wasm_i64_const(al_wrap((8 * al_wrap((N + 1)))), _Th3_2),
            _Th5_1 = xa_obj_wasm_op(124, _Th4_2),
            _Th6_1 = xa_obj_wasm_global_set(xa_be_wasm_g_fp(), _Th5_1),
            _Th7_1 = xa_obj_wasm_local_get(Ta, _Th6_1),
            xa_obj_wasm_global_set(xa_be_wasm_g_ssp(), _Th7_1)
    end.

%% Assign block-parameter locals from jump arguments (stack-based parallel copy) and branch to the target.
xa_be_wasm_edge(Bref, Bi, D, Fx, Mc, Acc) ->
    Name = xa_air_v_op_arg1(Bref),
    Eargs = xa_air_v_op_arg2(Bref),
    J = maps:get(Name, maps:get("bidx", Fx, nil), nil),
    Params = maps:get(J, maps:get("bparams", Fx, nil), nil),
    R = xa_be_wasm_edge_push(Eargs, Params, Fx, Mc, Acc),
    A1 = xa_be_wasm_edge_pop(lists:reverse(Params), Fx, al_car(R)),
    Nb = maps:get("nb", Fx, nil),
    al_cons(case ((J =:= al_wrap((Bi + 1))) andalso (D =:= 0)) of
    true -> A1;
    false -> case (J > Bi) of
        true -> xa_obj_wasm_br(al_wrap((al_wrap((al_wrap((J - Bi)) - 1)) + D)), A1);
        false -> _Th1 = A1,
        _Th2 = xa_obj_wasm_i32_const(J, _Th1),
        _Th3 = xa_obj_wasm_local_set(maps:get("tpc", Fx, nil), _Th2),
        xa_obj_wasm_br(al_wrap((al_wrap((al_wrap((Nb - 1)) - Bi)) + D)), _Th3)
    end
end, al_cdr(R)).

%% Push edge arguments converted to the target parameters' valtypes.
xa_be_wasm_edge_push(Eargs, Params, Fx, Mc, Acc) ->
    case ((Eargs =:= nil orelse Eargs =:= []) andalso (Params =:= nil orelse Params =:= [])) of
        true -> al_cons(Acc, Mc);
        false -> case ((Eargs =:= nil orelse Eargs =:= []) orelse (Params =:= nil orelse Params =:= [])) of
            true -> error(("xa-be-wasm: block argument count mismatch in " ++ al_str(maps:get("name", Fx, nil))));
            false -> R = xa_be_wasm_op(al_car(Eargs), xa_be_wasm_lvt(al_car(Params), Fx), nil, Fx, Mc, Acc),
            xa_be_wasm_edge_push(al_cdr(Eargs), al_cdr(Params), Fx, al_cdr(R), al_car(R))
        end
    end.

%% Pop edge values into the target parameter locals (reverse order).
xa_be_wasm_edge_pop(Rparams, Fx, Acc) ->
    case (Rparams =:= nil orelse Rparams =:= []) of
        true -> Acc;
        false ->
            xa_be_wasm_edge_pop(
                al_cdr(Rparams),
                Fx,
                xa_obj_wasm_local_set(xa_be_wasm_loc(al_car(Rparams), Fx), Acc)
            )
    end.

%% Is a block ref a no-argument fallthrough to the next block?
xa_be_wasm_fall_p(Bref, Bi, Fx) ->
    (al_null(xa_air_v_op_arg2(Bref)) andalso
        (maps:get(xa_air_v_op_arg1(Bref), maps:get("bidx", Fx, nil), nil) =:= al_wrap((Bi + 1)))).

%% Lower `ret vals`: primary result, extra results into $mv globals, $mvn, frame pop, return.
xa_be_wasm_emit_ret(Vals, Fx, Mc, Acc) ->
    Res = maps:get("res", Fx, nil),
    R0 = case (Res =:= nil orelse Res =:= []) of
        true -> al_cons(Acc, Mc);
        false -> case (Vals =:= nil orelse Vals =:= []) of
            true -> al_cons(xa_be_wasm_conv(126, al_car(Res), xa_obj_wasm_i64_const(7, Acc)), Mc);
            false -> xa_be_wasm_op(al_car(Vals), al_car(Res), nil, Fx, Mc, Acc)
        end
    end,
    R1 = xa_be_wasm_ret_extra(
        case (Vals =:= nil orelse Vals =:= []) of
            true -> nil;
            false -> al_cdr(Vals)
        end,
        1,
        Fx,
        al_cdr(R0),
        al_car(R0)
    ),
    Cnt = case (Vals =:= nil orelse Vals =:= []) of
        true -> 1;
        false -> xa_list_len(Vals)
    end,
    al_cons(begin
    _Th1 = al_car(R1),
    _Th2 = xa_obj_wasm_i32_const(Cnt, _Th1),
    _Th3 = xa_obj_wasm_global_set(xa_be_wasm_g_mvn(), _Th2),
    _Th4 = xa_be_wasm_epi(Fx, _Th3),
    xa_obj_wasm_return(_Th4)
end, al_cdr(R1)).

%% Store extra results into $mv_k (as raw 64-bit words).
xa_be_wasm_ret_extra(Vals, K, Fx, Mc, Acc) ->
    case ((Vals =:= nil orelse Vals =:= []) orelse (K > 7)) of
        true -> al_cons(Acc, Mc);
        false ->
            Vt = xa_be_wasm_vt(xa_be_wasm_opty(al_car(Vals), Fx)),
            R = xa_be_wasm_op(
                al_car(Vals),
                case (Vt =:= 124) of
                    true -> 124;
                    false -> 126
                end,
                nil,
                Fx,
                Mc,
                Acc
            ),
            A1 = xa_obj_wasm_global_set(
                xa_be_wasm_g_mv(K),
                case (Vt =:= 124) of
                    true -> al_cons(189, al_car(R));
                    false -> al_car(R)
                end
            ),
            xa_be_wasm_ret_extra(al_cdr(Vals), al_wrap((K + 1)), Fx, al_cdr(R), A1)
    end.

%% After a non-tail call left a primary result of valtype pvt, convert it to this function's result and return.
xa_be_wasm_ret_after_call(Pvt, Fx, Acc) ->
    Res = maps:get("res", Fx, nil),
    A1 = case (Res =:= nil orelse Res =:= []) of
        true -> case (Pvt =:= nil orelse Pvt =:= []) of
            true -> Acc;
            false -> xa_obj_wasm_drop(Acc)
        end;
        false -> case (Pvt =:= nil orelse Pvt =:= []) of
            true -> xa_be_wasm_conv(126, al_car(Res), xa_obj_wasm_i64_const(7, Acc));
            false -> xa_be_wasm_conv(Pvt, al_car(Res), Acc)
        end
    end,
    _Th1 = A1,
    _Th2 = xa_be_wasm_epi(Fx, _Th1),
    xa_obj_wasm_return(_Th2).

%% Retguard code for a tailcall attribute list (0 = MV truncation only, nil = none).
xa_be_wasm_retguard(Attrs) ->
    xa_be_a64_retguard_code(Attrs).

%% Lower tailcall / tailcall.u: wasm `return_call` when result types match, else call + return.
xa_be_wasm_emit_tailcall(Tm, Fx, Mc, Acc) ->
    Args = xa_air_term_args(Tm),
    Nm = xa_air_v_callee_name(Args),
    Info = xa_be_wasm_fn_info(Nm, Mc),
    _ = case (Info =:= nil orelse Info =:= []) of
        true -> error(("unsupported on wasm32: tail call to unknown function " ++ al_str(Nm)));
        false -> true
    end,
    Rvt = xa_be_wasm_info_rvt(Info),
    Res = maps:get("res", Fx, nil),
    Same = (((Res =:= nil orelse Res =:= []) andalso (Rvt =:= nil orelse Rvt =:= [])) orelse
        ((is_list(Res) andalso Res =/= []) andalso
            (not (Rvt =:= nil orelse Rvt =:= [])) andalso
            (al_car(Res) =:= Rvt))),
    Tg = xa_be_wasm_retguard(xa_air_term_attrs(Tm)),
    case (al_truthy(Same) andalso
        (Tg =:= nil orelse Tg =:= []) andalso
        (not al_truthy(xa_be_wasm_variadic_p(Nm, Mc)))) of
        true ->
            R = xa_be_wasm_ops(al_cdr(Args), xa_be_wasm_info_pvts(Info), Fx, Mc, Acc),
            al_cons(xa_obj_wasm_return_call(al_nth(0, Info), xa_be_wasm_epi(Fx, al_car(R))), al_cdr(R));
        false ->
            Cr = xa_be_wasm_emit_call_core(Nm, al_cdr(Args), Fx, Mc, Acc),
            al_cons(xa_be_wasm_guard_ret(Tg, al_nth(2, Cr), Fx, al_nth(1, Cr), al_nth(0, Cr)), al_nth(1, Cr))
    end.

%% Apply an optional return guard to the call result on the stack, then return it.
xa_be_wasm_guard_ret(Tg, Pvt, Fx, Mc, Acc) ->
    case ((Tg =:= nil orelse Tg =:= []) orelse (Pvt =:= nil orelse Pvt =:= [])) of
        true -> xa_be_wasm_ret_after_call(Pvt, Fx, Acc);
        false ->
            A1 = case (Tg =:= 0) of
                true -> Acc;
                false ->
                    _Th1 = Acc,
                    _Th2 = xa_be_wasm_conv(Pvt, 126, _Th1),
                    _Th3 = xa_obj_wasm_i64_const(Tg, _Th2),
                    xa_obj_wasm_call(al_nth(0, xa_be_wasm_fn_info("rt_wasm_retguard", Mc)), _Th3)
            end,
            _Th1_1 = A1,
            _Th2_1 = xa_obj_wasm_i32_const(1, _Th1_1),
            _Th3_1 = xa_obj_wasm_global_set(xa_be_wasm_g_mvn(), _Th2_1),
            xa_be_wasm_ret_after_call(
                case (Tg =:= 0) of
                    true -> Pvt;
                    false -> 126
                end,
                Fx,
                _Th3_1
            )
    end.

%% Stage a tail-call handoff. The thunk consumes this buffer before the next safepoint.
xa_be_wasm_stage_tail(Args, J, Fx, Mc, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> al_cons(Acc, Mc);
        false ->
            A0 = xa_be_wasm_addr32("rt_wasm_tail_argv", (8 * J), Acc),
            R = xa_be_wasm_op(al_car(Args), 126, nil, Fx, Mc, A0),
            xa_be_wasm_stage_tail(
                al_cdr(Args),
                al_wrap((J + 1)),
                Fx,
                al_cdr(R),
                xa_obj_wasm_mem(55, 3, 0, al_car(R))
            )
    end.

%% Lower tailcall.clo: true `return_call_indirect` through the uniform closure ABI, or guarded call + return.
xa_be_wasm_emit_tailcall_clo(Tm, Fx, Mc, Acc) ->
    Args = xa_air_term_args(Tm),
    Cargs = al_cdr(Args),
    Tg = xa_be_wasm_retguard(xa_air_term_attrs(Tm)),
    Argc = xa_list_len(Cargs),
    TailP = ((Tg =:= nil orelse Tg =:= []) andalso
        (Argc =< 1024) andalso
        (maps:get("res", Fx, nil) =:= [126])),
    R1 = case al_truthy(TailP) of
        true -> xa_be_wasm_stage_tail(Cargs, 0, Fx, Mc, Acc);
        false -> xa_be_wasm_stage(Cargs, 0, Fx, Mc, Acc)
    end,
    R2 = xa_be_wasm_clo_callee(al_car(Args), Argc, TailP, Fx, al_cdr(R1), al_car(R1)),
    case al_truthy(TailP) of
        true -> al_cons(xa_obj_wasm_return_call_indirect(xa_be_wasm_clo_type(), xa_be_wasm_epi(Fx, al_car(R2))), al_cdr(R2));
        false ->
            al_cons(xa_be_wasm_guard_ret(
    Tg,
    126,
    Fx,
    al_cdr(R2),
    xa_obj_wasm_call_indirect(xa_be_wasm_clo_type(), al_car(R2))
), al_cdr(R2))
    end.

%% Map a trap kind to its runtime error routine.
xa_be_wasm_trap_fn(Kind) ->
    xa_be_a64_trap_label(Kind).

%% Lower a block terminator at extra structured-nesting depth d.
xa_be_wasm_lower_term(Tm, Bi, D, Fx, Mc, Acc) ->
    Op = al_str(xa_air_term_op(Tm)),
    Args = xa_air_term_args(Tm),
    case (Op =:= "jump") of
        true -> xa_be_wasm_edge(al_car(Args), Bi, D, Fx, Mc, Acc);
        false -> case (Op =:= "br") of
            true -> R0 = xa_be_wasm_op(al_nth(0, Args), 127, nil, Fx, Mc, Acc),
            Bt = al_nth(1, Args),
            Bf = al_nth(2, Args),
            case ((D =:= 0) andalso al_truthy(xa_be_wasm_fall_p(Bf, Bi, Fx))) of
                true -> R1 = xa_be_wasm_edge(Bt, Bi, 1, Fx, al_cdr(R0), xa_obj_wasm_if(64, al_car(R0))),
                al_cons(xa_obj_wasm_end(al_car(R1)), al_cdr(R1));
                false -> case ((D =:= 0) andalso al_truthy(xa_be_wasm_fall_p(Bt, Bi, Fx))) of
                    true -> R1_1 = xa_be_wasm_edge(Bf, Bi, 1, Fx, al_cdr(R0), xa_obj_wasm_if(64, al_cons(69, al_car(R0)))),
                    al_cons(xa_obj_wasm_end(al_car(R1_1)), al_cdr(R1_1));
                    false -> R1_2 = xa_be_wasm_edge(Bt, Bi, al_wrap((D + 1)), Fx, al_cdr(R0), xa_obj_wasm_if(64, al_car(R0))),
                    R2 = xa_be_wasm_edge(Bf, Bi, al_wrap((D + 1)), Fx, al_cdr(R1_2), xa_obj_wasm_else(al_car(R1_2))),
                    al_cons(xa_obj_wasm_unreachable(xa_obj_wasm_end(al_car(R2))), al_cdr(R2))
                end
            end;
            false -> case (Op =:= "switch") of
                true -> xa_be_wasm_emit_switch(Args, Bi, D, Fx, Mc, Acc);
                false -> case (Op =:= "ret") of
                    true -> xa_be_wasm_emit_ret(Args, Fx, Mc, Acc);
                    false -> case ((Op =:= "tailcall") orelse (Op =:= "tailcall.u")) of
                        true -> xa_be_wasm_emit_tailcall(Tm, Fx, Mc, Acc);
                        false -> case (Op =:= "tailcall.rt") of
                            true -> xa_be_wasm_emit_tailcall(Tm, Fx, Mc, Acc);
                            false -> case (Op =:= "tailcall.clo") of
                                true -> xa_be_wasm_emit_tailcall_clo(Tm, Fx, Mc, Acc);
                                false -> case (Op =:= "trap") of
                                    true -> Kind = al_str(xa_air_v_op_arg1(al_car(Args))),
                                    case (Kind =:= "user") of
                                        true -> Targs = al_cdr(Args),
                                        R = xa_be_wasm_stage(Targs, 0, Fx, Mc, Acc),
                                        al_cons(begin
    _Th1 = al_car(R),
    _Th2 = xa_obj_wasm_i64_const(xa_list_len(Targs), _Th1),
    _Th3 = xa_be_wasm_argv32(Fx, _Th2),
    _Th4 = xa_obj_wasm_op(173, _Th3),
    _Th5 = xa_obj_wasm_call(al_nth(0, xa_be_wasm_fn_info("rt_b_error", al_cdr(R))), _Th4),
    xa_obj_wasm_unreachable(_Th5)
end, al_cdr(R));
                                        false -> Fnm = xa_be_wasm_trap_fn(Kind),
                                        Info = xa_be_wasm_fn_info(Fnm, Mc),
                                        _ = case (Info =:= nil orelse Info =:= []) of
                                            true -> error(("unsupported on wasm32: trap stub " ++ Fnm));
                                            false -> true
                                        end,
                                        Np = xa_list_len(al_nth(1, Info)),
                                        R_1 = xa_be_wasm_ops(xa_be_wasm_take_pad(al_cdr(Args), Np, nil), xa_be_wasm_info_pvts(Info), Fx, Mc, Acc),
                                        A1 = xa_obj_wasm_call(al_nth(0, Info), al_car(R_1)),
                                        A2 = case al_null(xa_be_wasm_info_rvt(Info)) of
                                            true -> A1;
                                            false -> xa_obj_wasm_drop(A1)
                                        end,
                                        al_cons(xa_obj_wasm_unreachable(A2), al_cdr(R_1))
                                    end;
                                    false -> case (Op =:= "unreachable") of
                                        true -> al_cons(xa_obj_wasm_unreachable(xa_obj_wasm_call(al_nth(0, xa_be_wasm_fn_info("rt_err_type", Mc)), Acc)), Mc);
                                        false -> error(("unsupported on wasm32: AIR terminator " ++ Op))
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Lower `switch scrut arm... default` as a compare chain (fixnum keys boxed for val scrutinees).
xa_be_wasm_emit_switch(Args, Bi, D, Fx, Mc, Acc) ->
    Scrut = al_car(Args),
    RevRest = lists:reverse(al_cdr(Args)),
    Dflt = al_car(RevRest),
    Arms = lists:reverse(al_cdr(RevRest)),
    Valp = (xa_be_wasm_opty(Scrut, Fx) =:= "val"),
    xa_be_wasm_switch_arms(Scrut, Valp, Arms, Dflt, Bi, D, Fx, Mc, Acc).

%% Emit each switch arm test, then the default edge.
xa_be_wasm_switch_arms(Scrut, Valp, Arms, Dflt, Bi, D, Fx, Mc, Acc) ->
    case (Arms =:= nil orelse Arms =:= []) of
        true -> xa_be_wasm_edge(Dflt, Bi, D, Fx, Mc, Acc);
        false ->
            Arm = al_car(Arms),
            Key = xa_air_v_op_arg1(Arm),
            Bref = xa_air_v_op_arg2(Arm),
            R0 = xa_be_wasm_op(Scrut, 126, nil, Fx, Mc, Acc),
            R1 = case is_list(Key) of
                true -> xa_be_wasm_sym_const(Key, al_cdr(R0), al_car(R0));
                false -> case al_truthy(Valp) of
                    true -> xa_be_wasm_int_val(Key, al_cdr(R0), al_car(R0));
                    false -> al_cons(xa_obj_wasm_i64_const(Key, al_car(R0)), al_cdr(R0))
                end
            end,
            R2 = xa_be_wasm_edge(
                Bref,
                Bi,
                al_wrap((D + 1)),
                Fx,
                al_cdr(R1),
                xa_obj_wasm_if(64, al_cons(81, al_car(R1)))
            ),
            xa_be_wasm_switch_arms(
                Scrut,
                Valp,
                al_cdr(Arms),
                Dflt,
                Bi,
                D,
                Fx,
                al_cdr(R2),
                xa_obj_wasm_end(al_car(R2))
            )
    end.

%% Ops the lowering dispatcher implements (used by the fail-closed pre-scan).
xa_be_wasm_op_supported_p(Op) ->
    ((Op =:= "h.const") orelse
        (Op =:= "h.refine") orelse
        (Op =:= "h.clo.new") orelse
        (Op =:= "h.arena.enter") orelse
        (Op =:= "h.arena.exit") orelse
        (Op =:= "h.mv.call") orelse
        (Op =:= "call") orelse
        (Op =:= "call.u") orelse
        (Op =:= "call.rt") orelse
        (Op =:= "call.clo") orelse
        (Op =:= "call.ext") orelse
        (Op =:= "call.ext.raw") orelse
        (Op =:= "v.load") orelse
        (Op =:= "v.store") orelse
        (Op =:= "v.zeroupper") orelse
        ((al_len(Op) >= 2) andalso
            (al_sub(Op, 0, 2) =:= "l.") andalso
            (not al_null(xa_air_op_info(Op))) andalso
            (not (Op =:= "l.alloca.dyn")))).

%% Return an "unsupported on wasm32" message for the first unsupported construct of a function, or nil.
xa_be_wasm_fn_unsup(Fn, Mc) ->
    Blks = xa_air_fn_blocks(Fn),
    xa_be_wasm_unsup_blks(Blks, 0, xa_air_v_nblks(Blks), Mc).

%% Scan blocks for unsupported constructs.
xa_be_wasm_unsup_blks(Blks, I, N, Mc) ->
    case (I >= N) of
        true -> nil;
        false ->
            B = xa_air_v_blk_at(Blks, I),
            Insts = xa_air_blk_insts(B),
            M1 = xa_be_wasm_unsup_insts(Insts, 0, xa_air_v_ninsts(Insts), Mc),
            case (not (M1 =:= nil orelse M1 =:= [])) of
                true -> M1;
                false ->
                    M2 = xa_be_wasm_unsup_term(xa_air_blk_term(B), Mc),
                    case (not (M2 =:= nil orelse M2 =:= [])) of
                        true -> M2;
                        false -> xa_be_wasm_unsup_blks(Blks, al_wrap((I + 1)), N, Mc)
                    end
            end
    end.

%% Format a user-facing reason for calling a native-only runtime routine on wasm32.
xa_be_wasm_unsup_rt_msg(Nm, Kind) ->
    case (Nm =:= "rt_b_xa_try") of
        true -> "xa-try";
        false -> (Kind ++ " to native-only routine " ++ al_str(Nm))
    end.

%% Scan instructions for unsupported constructs.
xa_be_wasm_unsup_insts(Insts, I, N, Mc) ->
    case (I >= N) of
        true -> nil;
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            Args = xa_air_inst_args(Ins),
            M = case (not al_truthy(xa_be_wasm_op_supported_p(Op))) of
                true -> ("AIR-L op " ++ Op);
                false -> case (Op =:= "call.ext.raw") of
                    true -> ("native-only call.ext.raw " ++ al_str(xa_air_v_op_arg1(al_car(Args))));
                    false -> case (Op =:= "call.ext") of
                        true -> S = al_str(xa_air_v_op_arg1(al_car(Args))),
                        Imp = maps:get(S, maps:get("imports", Mc, nil), nil),
                        case ((Imp =:= nil orelse Imp =:= []) orelse
                            (not (xa_air_v_op_arg1(al_nth(1, Args)) == 0)) orelse
                            (not (xa_list_len(al_cdr(al_cdr(Args))) == xa_list_len(al_nth(1, Imp))))) of
                            true -> ("undeclared or mismatched host import " ++ S);
                            false -> nil
                        end;
                        false -> case ((Op =:= "call") orelse (Op =:= "call.u") orelse (Op =:= "call.rt")) of
                            true -> Nm = xa_air_v_callee_name(Args),
                            case al_null(xa_be_wasm_fn_info(Nm, Mc)) of
                                true -> xa_be_wasm_unsup_rt_msg(Nm, "call");
                                false -> nil
                            end;
                            false -> case (Op =:= "l.sym.addr") of
                                true -> S_1 = al_str(xa_air_v_op_arg1(al_car(Args))),
                                case (al_null(xa_be_wasm_code_lbl_name(S_1, Mc)) andalso
                                    (not al_truthy(xa_be_wasm_data_lbl_known_p(S_1, Mc)))) of
                                    true -> ("address of native-only symbol " ++ S_1);
                                    false -> nil
                                end;
                                false -> case ((Op =:= "h.clo.new") andalso al_null(al_cdr(Args))) of
                                    true -> case al_null(xa_be_a64_clo_lbl(xa_air_v_callee_name(Args), maps:get("flm-any", Mc, nil))) of
                                        true -> ("closure of " ++ xa_air_v_callee_name(Args));
                                        false -> nil
                                    end;
                                    false -> nil
                                end
                            end
                        end
                    end
                end
            end,
            case (not (M =:= nil orelse M =:= [])) of
                true -> M;
                false -> xa_be_wasm_unsup_insts(Insts, al_wrap((I + 1)), N, Mc)
            end
    end.

%% Scan a terminator for unsupported constructs.
xa_be_wasm_unsup_term(Tm, Mc) ->
    case (Tm =:= nil orelse Tm =:= []) of
        true -> nil;
        false ->
            Op = al_str(xa_air_term_op(Tm)),
            Args = xa_air_term_args(Tm),
            case ((Op =:= "jump") orelse
                (Op =:= "br") orelse
                (Op =:= "switch") orelse
                (Op =:= "ret") orelse
                (Op =:= "unreachable") orelse
                (Op =:= "tailcall.clo")) of
                true -> nil;
                false -> case ((Op =:= "tailcall") orelse (Op =:= "tailcall.u") orelse (Op =:= "tailcall.rt")) of
                    true -> Nm = xa_air_v_callee_name(Args),
                    case al_null(xa_be_wasm_fn_info(Nm, Mc)) of
                        true -> xa_be_wasm_unsup_rt_msg(Nm, "tail call");
                        false -> nil
                    end;
                    false -> case (Op =:= "trap") of
                        true -> Kind = al_str(xa_air_v_op_arg1(al_car(Args))),
                        case ((Kind =:= "user") orelse (not al_null(xa_be_wasm_fn_info(xa_be_wasm_trap_fn(Kind), Mc)))) of
                            true -> nil;
                            false -> ("trap stub " ++ xa_be_wasm_trap_fn(Kind))
                        end;
                        false -> ("AIR terminator " ++ Op)
                    end
                end
            end
    end.

%% Is `s` a data label the image will define (runtime/user data, cmod-interned labels, or wasm pseudo labels)?
xa_be_wasm_data_lbl_known_p(S, Mc) ->
    (not al_null(maps:get(S, maps:get("data-lbls", Mc, nil), nil))).

%% Assign wasm locals: params first, then block params and instruction destinations, returning (loc lvt next ltypes-rev).
xa_be_wasm_assign_locals(Blks, I, N, Loc, Lvt, Next, Lts) ->
    case (I >= N) of
        true -> [Loc, Lvt, Next, Lts];
        false ->
            B = xa_air_v_blk_at(Blks, I),
            R1 = case (I =:= 0) of
                true -> [Loc, Lvt, Next, Lts];
                false -> xa_be_wasm_assign_params(xa_air_blk_params(B), Loc, Lvt, Next, Lts)
            end,
            Insts = xa_air_blk_insts(B),
            R2 = xa_be_wasm_assign_dsts(
                Insts,
                0,
                xa_air_v_ninsts(Insts),
                al_nth(0, R1),
                al_nth(1, R1),
                al_nth(2, R1),
                al_nth(3, R1)
            ),
            xa_be_wasm_assign_locals(
                Blks,
                al_wrap((I + 1)),
                N,
                al_nth(0, R2),
                al_nth(1, R2),
                al_nth(2, R2),
                al_nth(3, R2)
            )
    end.

%% Assign locals to block parameters.
xa_be_wasm_assign_params(Ps, Loc, Lvt, Next, Lts) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> [Loc, Lvt, Next, Lts];
        false ->
            Nm = xa_air_v_param_name(al_car(Ps)),
            Vt = xa_be_wasm_vt(xa_air_v_param_type(al_car(Ps))),
            case (not al_null(maps:get(Nm, Loc, nil))) of
                true -> xa_be_wasm_assign_params(al_cdr(Ps), Loc, Lvt, Next, Lts);
                false ->
                    xa_be_wasm_assign_params(
                        al_cdr(Ps),
                        al_put(Loc, Nm, Next),
                        al_put(Lvt, Nm, Vt),
                        al_wrap((Next + 1)),
                        al_cons(Vt, Lts)
                    )
            end
    end.

%% Assign locals to instruction destinations of a block.
xa_be_wasm_assign_dsts(Insts, I, N, Loc, Lvt, Next, Lts) ->
    case (I >= N) of
        true -> [Loc, Lvt, Next, Lts];
        false ->
            R = xa_be_wasm_assign_dlist(xa_air_inst_dsts(xa_air_v_inst_at(Insts, I)), Loc, Lvt, Next, Lts),
            xa_be_wasm_assign_dsts(
                Insts,
                al_wrap((I + 1)),
                N,
                al_nth(0, R),
                al_nth(1, R),
                al_nth(2, R),
                al_nth(3, R)
            )
    end.

%% Assign locals to one destination list.
xa_be_wasm_assign_dlist(Ds, Loc, Lvt, Next, Lts) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> [Loc, Lvt, Next, Lts];
        false ->
            Nm = xa_air_v_dst_name(al_car(Ds)),
            Vt = xa_be_wasm_vt(xa_air_v_dst_type(al_car(Ds))),
            case (not al_null(maps:get(Nm, Loc, nil))) of
                true -> xa_be_wasm_assign_dlist(al_cdr(Ds), Loc, Lvt, Next, Lts);
                false ->
                    xa_be_wasm_assign_dlist(
                        al_cdr(Ds),
                        al_put(Loc, Nm, Next),
                        al_put(Lvt, Nm, Vt),
                        al_wrap((Next + 1)),
                        al_cons(Vt, Lts)
                    )
            end
    end.

%% Seed param locals (function params, aliased by the entry block's parameter names).
xa_be_wasm_seed_params(Fps, Eps, I, Loc, Lvt) ->
    case (Fps =:= nil orelse Fps =:= []) of
        true -> al_cons(Loc, Lvt);
        false ->
            Vt = xa_be_wasm_vt(xa_air_v_param_type(al_car(Fps))),
            L1 = al_put(Loc, xa_air_v_param_name(al_car(Fps)), I),
            V1 = al_put(Lvt, xa_air_v_param_name(al_car(Fps)), Vt),
            L2 = case (is_list(Eps) andalso Eps =/= []) of
                true -> al_put(L1, xa_air_v_param_name(al_car(Eps)), I);
                false -> L1
            end,
            V2 = case (is_list(Eps) andalso Eps =/= []) of
                true -> al_put(V1, xa_air_v_param_name(al_car(Eps)), Vt);
                false -> V1
            end,
            xa_be_wasm_seed_params(
                al_cdr(Fps),
                case (is_list(Eps) andalso Eps =/= []) of
                    true -> al_cdr(Eps);
                    false -> nil
                end,
                al_wrap((I + 1)),
                L2,
                V2
            )
    end.

%% Peak stage-slot need of one instruction.
xa_be_wasm_inst_stage(Ins, Mc) ->
    Op = al_str(xa_air_inst_op(Ins)),
    Args = xa_air_inst_args(Ins),
    case ((Op =:= "call.clo") orelse (Op =:= "h.mv.call")) of
        true -> al_wrap((xa_list_len(Args) - 1));
        false -> case ((Op =:= "call.rt") orelse (Op =:= "call") orelse (Op =:= "call.u")) of
            true -> case al_truthy(xa_be_wasm_variadic_p(xa_air_v_callee_name(Args), Mc)) of
                true -> al_wrap((xa_list_len(Args) - 1));
                false -> 0
            end;
            false -> case (Op =:= "h.arena.exit") of
                true -> case (xa_list_len(xa_air_inst_dsts(Ins)) > 1) of
                    true -> xa_list_len(Args);
                    false -> 0
                end;
                false -> 0
            end
        end
    end.

%% Peak stage-slot need of a terminator.
xa_be_wasm_term_stage(Tm, Mc) ->
    case (Tm =:= nil orelse Tm =:= []) of
        true -> 0;
        false ->
            Op = al_str(xa_air_term_op(Tm)),
            Args = xa_air_term_args(Tm),
            case (Op =:= "tailcall.clo") of
                true -> al_wrap((xa_list_len(Args) - 1));
                false -> case ((Op =:= "tailcall.rt") orelse (Op =:= "tailcall") orelse (Op =:= "tailcall.u")) of
                    true -> case al_truthy(xa_be_wasm_variadic_p(xa_air_v_callee_name(Args), Mc)) of
                        true -> al_wrap((xa_list_len(Args) - 1));
                        false -> 0
                    end;
                    false -> case ((Op =:= "trap") andalso (al_str(xa_air_v_op_arg1(al_car(Args))) =:= "user")) of
                        true -> al_wrap((xa_list_len(Args) - 1));
                        false -> 0
                    end
                end
            end
    end.

%% Scan a function for stage need, alloca offsets (16-byte aligned), fp.get use and non-tail calls:
%% (S R alloca-map fp-p calls-p).
xa_be_wasm_scan_fn(Blks, I, N, Mc, S, R, Am, Fpp, Cp) ->
    case (I >= N) of
        true -> [S, R, Am, Fpp, Cp];
        false ->
            B = xa_air_v_blk_at(Blks, I),
            Insts = xa_air_blk_insts(B),
            Res = xa_be_wasm_scan_insts(Insts, 0, xa_air_v_ninsts(Insts), Mc, S, R, Am, Fpp, Cp),
            S2 = begin
                Ts = xa_be_wasm_term_stage(xa_air_blk_term(B), Mc),
                case (Ts > al_nth(0, Res)) of
                    true -> Ts;
                    false -> al_nth(0, Res)
                end
            end,
            xa_be_wasm_scan_fn(
                Blks,
                al_wrap((I + 1)),
                N,
                Mc,
                S2,
                al_nth(1, Res),
                al_nth(2, Res),
                al_nth(3, Res),
                al_nth(4, Res)
            )
    end.

%% True for the AIR ops lowered to a wasm call that keeps the caller's engine frame live while the callee runs
%% (direct, runtime, closure and host import calls; tail calls are terminators and reuse the frame).
xa_be_wasm_call_op_p(Op) ->
    ((Op =:= "call") orelse
        (Op =:= "call.u") orelse
        (Op =:= "call.rt") orelse
        (Op =:= "call.clo") orelse
        (Op =:= "h.mv.call") orelse
        (Op =:= "call.ext") orelse
        (Op =:= "call.ext.raw")).

%% Shadow-stack bytes a function that makes calls reserves for its own engine frame: 10 bytes per wasm param or local
%% plus 128, 16-aligned. V8's baseline frames measure about 8.3 bytes per local, so the 960 KiB above the red zone
%% holds less recursion than V8's default 984 KiB stack, and deep Alien recursion raises the recoverable Stack overflow
%% error before the engine could raise an uncatchable RangeError that skips every export-c cleanup.
xa_be_wasm_native_reserve(Nvars) ->
    xa_be_wasm_align(al_wrap((al_wrap((10 * Nvars)) + 128)), 16).

%% Scan instructions of one block (see xa-be-wasm-scan-fn).
xa_be_wasm_scan_insts(Insts, I, N, Mc, S, R, Am, Fpp, Cp) ->
    case (I >= N) of
        true -> [S, R, Am, Fpp, Cp];
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            St = xa_be_wasm_inst_stage(Ins, Mc),
            S1 = case (St > S) of
                true -> St;
                false -> S
            end,
            AllocaP = (Op =:= "l.alloca"),
            Asz = case al_truthy(AllocaP) of
                true ->
                    A0 = al_car(xa_air_inst_args(Ins)),
                    xa_be_wasm_align(
                        case (xa_air_v_op_tag(A0) =:= 'imm-i') of
                            true -> xa_air_v_op_arg1(A0);
                            false -> 8
                        end,
                        16
                    );
                false -> 0
            end,
            Am1 = case al_truthy(AllocaP) of
                true -> al_put(Am, xa_air_v_dst_name(al_car(xa_air_inst_dsts(Ins))), R);
                false -> Am
            end,
            xa_be_wasm_scan_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Mc,
                S1,
                al_wrap((R + Asz)),
                Am1,
                case Fpp of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (Op =:= "l.fp.get") end,
                case Cp of
                    AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                    _ ->
                        xa_be_wasm_call_op_p(Op)
                end
            )
    end.

%% Does any block have a backward (or self) edge in block order?
xa_be_wasm_has_back_p(Infos, I, N) ->
    case (I >= N) of
        true -> nil;
        false -> case al_truthy(xa_be_wasm_any_le(al_nth(0, maps:get(I, Infos, nil)), I)) of
            true -> true;
            false -> xa_be_wasm_has_back_p(Infos, al_wrap((I + 1)), N)
        end
    end.

%% Is any element <= i?
xa_be_wasm_any_le(Xs, I) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (al_car(Xs) =< I) of
            true -> true;
            false -> xa_be_wasm_any_le(al_cdr(Xs), I)
        end
    end.

%% Map block index -> parameter names (entry block uses its own parameter names, aliased to function params).
xa_be_wasm_bparams(Blks, I, N, M) ->
    case (I >= N) of
        true -> M;
        false ->
            xa_be_wasm_bparams(
                Blks,
                al_wrap((I + 1)),
                N,
                al_put(M, I, xa_be_wasm_param_names(xa_air_blk_params(xa_air_v_blk_at(Blks, I)), nil))
            )
    end.

%% Build the function context map (locals, liveness, slots, frame layout) for an AIR function.
xa_be_wasm_mk_fx(Fn, Dm, Flm, RtP, Mc) ->
    Blks = xa_air_fn_blocks(Fn),
    Nb = xa_air_v_nblks(Blks),
    Valtbl = xa_air_fn_valtbl(Fn),
    Fps = xa_air_fn_params(Fn),
    Np = xa_list_len(Fps),
    Eps = case (Nb > 0) of
        true -> xa_air_blk_params(xa_air_v_blk_at(Blks, 0));
        false -> nil
    end,
    Sp = xa_be_wasm_seed_params(Fps, Eps, 0, #{}, #{}),
    Al = xa_be_wasm_assign_locals(Blks, 0, Nb, al_car(Sp), al_cdr(Sp), Np, nil),
    Next = al_nth(2, Al),
    Cfg = xa_be_wasm_cfg_info(Blks, Valtbl),
    Infos = al_nth(2, Cfg),
    Livein = xa_be_wasm_live_fix(Infos, #{}, Nb),
    Across = xa_be_wasm_across_all(Blks, Infos, Livein, 0, Nb, Valtbl, #{}),
    Sl = xa_be_wasm_assign_slots(maps:keys(Across), Across, #{}, 0),
    K = al_cdr(Sl),
    Scan = xa_be_wasm_scan_fn(Blks, 0, Nb, Mc, 0, 0, #{}, nil, nil),
    S = al_nth(0, Scan),
    R = al_nth(1, Scan),
    Temps = [126, 126, 126, 124, 124, 125, 125, 127, 127, 127, 127, 127, 126],
    Nat = case al_truthy(al_nth(4, Scan)) of
        true -> xa_be_wasm_native_reserve(al_wrap((Np + al_wrap((xa_list_len(Temps) + xa_list_len(al_nth(3, Al)))))));
        false -> 0
    end,
    Framed = case (al_wrap((K + S)) > 0) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (R > 0) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case al_nth(3, Scan) of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            (Nat > 0)
                    end
            end
    end,
    Rets = xa_air_fn_rets(Fn),
    _Th1 = #{},
    _Th2 = xa_be_wasm_mput("name", xa_air_fn_name(Fn), _Th1),
    _Th3 = xa_be_wasm_mput("valtbl", Valtbl, _Th2),
    _Th4 = xa_be_wasm_mput("loc", al_nth(0, Al), _Th3),
    _Th5 = xa_be_wasm_mput("lvt", al_nth(1, Al), _Th4),
    _Th6 = xa_be_wasm_mput("ltypes", xa_be_wasm_revcat(Temps, al_nth(3, Al)), _Th5),
    _Th7 = xa_be_wasm_mput("ta", Next, _Th6),
    _Th8 = xa_be_wasm_mput("tb", al_wrap((Next + 1)), _Th7),
    _Th9 = xa_be_wasm_mput("tc", al_wrap((Next + 2)), _Th8),
    _Th10 = xa_be_wasm_mput("tf", al_wrap((Next + 3)), _Th9),
    _Th11 = xa_be_wasm_mput("tf2", al_wrap((Next + 4)), _Th10),
    _Th12 = xa_be_wasm_mput("tg", al_wrap((Next + 5)), _Th11),
    _Th13 = xa_be_wasm_mput("tg2", al_wrap((Next + 6)), _Th12),
    _Th14 = xa_be_wasm_mput("ti", al_wrap((Next + 7)), _Th13),
    _Th15 = xa_be_wasm_mput("ti2", al_wrap((Next + 8)), _Th14),
    _Th16 = xa_be_wasm_mput("tpc", al_wrap((Next + 9)), _Th15),
    _Th17 = xa_be_wasm_mput("tsb", al_wrap((Next + 10)), _Th16),
    _Th18 = xa_be_wasm_mput("tlow", al_wrap((Next + 11)), _Th17),
    _Th19 = xa_be_wasm_mput("tprev", al_wrap((Next + 12)), _Th18),
    _Th20 = xa_be_wasm_mput("slots", al_car(Sl), _Th19),
    _Th21 = xa_be_wasm_mput("K", K, _Th20),
    _Th22 = xa_be_wasm_mput("S", S, _Th21),
    _Th23 = xa_be_wasm_mput("N", al_wrap((K + S)), _Th22),
    _Th24 = xa_be_wasm_mput("R", al_wrap((xa_be_wasm_align(R, 16) + Nat)), _Th23),
    _Th25 = xa_be_wasm_mput("alloca", al_nth(2, Scan), _Th24),
    _Th26 = xa_be_wasm_mput("framed", Framed, _Th25),
    _Th27 = xa_be_wasm_mput("noguard", xa_air_v_has_attr_p(xa_air_fn_attrs(Fn), "noguard"), _Th26),
    _Th28 = xa_be_wasm_mput("across", Across, _Th27),
    _Th29 = xa_be_wasm_mput("bidx", al_nth(1, Cfg), _Th28),
    _Th30 = xa_be_wasm_mput("bparams", xa_be_wasm_bparams(Blks, 0, Nb, #{}), _Th29),
    _Th31 = xa_be_wasm_mput("nb", Nb, _Th30),
    _Th32 = xa_be_wasm_mput("back", xa_be_wasm_has_back_p(Infos, 0, Nb), _Th31),
    _Th33 = xa_be_wasm_mput("res", xa_be_wasm_res_vts(Rets), _Th32),
    _Th34 = xa_be_wasm_mput("rets", Rets, _Th33),
    _Th35 = xa_be_wasm_mput("dm", Dm, _Th34),
    _Th36 = xa_be_wasm_mput("flm", Flm, _Th35),
    xa_be_wasm_mput("rt-p", RtP, _Th36).

%% Emit one block's instructions and terminator.
xa_be_wasm_emit_blk(B, Bi, Fx, Mc, Acc) ->
    Insts = xa_air_blk_insts(B),
    R = xa_be_wasm_emit_insts(Insts, 0, xa_air_v_ninsts(Insts), Bi, Fx, Mc, Acc),
    Tm = xa_air_blk_term(B),
    case (Tm =:= nil orelse Tm =:= []) of
        true -> al_cons(xa_obj_wasm_unreachable(al_car(R)), al_cdr(R));
        false -> xa_be_wasm_lower_term(Tm, Bi, 0, Fx, al_cdr(R), al_car(R))
    end.

%% Emit a block's instructions in order.
xa_be_wasm_emit_insts(Insts, I, N, Bi, Fx, Mc, Acc) ->
    case (I >= N) of
        true -> al_cons(Acc, Mc);
        false ->
            R = xa_be_wasm_lower_inst(xa_air_v_inst_at(Insts, I), Bi, I, Fx, Mc, Acc),
            xa_be_wasm_emit_insts(Insts, al_wrap((I + 1)), N, Bi, Fx, al_cdr(R), al_car(R))
    end.

%% Emit all blocks in order, closing one structured block label after each.
xa_be_wasm_emit_blks(Blks, I, N, Fx, Mc, Acc) ->
    case (I >= N) of
        true -> al_cons(Acc, Mc);
        false ->
            R = xa_be_wasm_emit_blk(xa_air_v_blk_at(Blks, I), I, Fx, Mc, Acc),
            A1 = case (I < al_wrap((N - 1))) of
                true -> xa_obj_wasm_end(al_car(R));
                false -> al_car(R)
            end,
            xa_be_wasm_emit_blks(Blks, al_wrap((I + 1)), N, Fx, al_cdr(R), A1)
    end.

%% Open k nested void blocks.
xa_be_wasm_open_blocks(K, Acc) ->
    case (K =< 0) of
        true -> Acc;
        false -> xa_be_wasm_open_blocks(al_wrap((K - 1)), xa_obj_wasm_block(64, Acc))
    end.

%% Ascending list 0..n-1.
xa_be_wasm_iota(N, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false -> xa_be_wasm_iota(al_wrap((N - 1)), al_cons(al_wrap((N - 1)), Acc))
    end.

%% Force a collection at the slow allocator boundary when the host enables the test mode.
xa_be_wasm_alloc_pro(Nm, Mc, Acc) ->
    case (Nm =:= "rt_alloc") of
        true -> _Th1 = Acc,
        _Th2 = xa_obj_wasm_global_get(xa_be_wasm_g_gc_stress(), _Th1),
        _Th3 = xa_obj_wasm_if(64, _Th2),
        _Th4 = xa_obj_wasm_local_get(0, _Th3),
        _Th5 = xa_obj_wasm_return_call(xa_be_wasm_fidx("rt_alloc_slow", Mc), _Th4),
        xa_obj_wasm_end(_Th5);
        false -> case (Nm =:= "rt_b_cons") of
            true -> _Th1_1 = Acc,
            _Th2_1 = xa_obj_wasm_global_get(xa_be_wasm_g_gc_stress(), _Th1_1),
            _Th3_1 = xa_obj_wasm_if(64, _Th2_1),
            _Th4_1 = xa_obj_wasm_local_get(0, _Th3_1),
            _Th5_1 = xa_obj_wasm_local_get(1, _Th4_1),
            _Th6 = xa_obj_wasm_return_call(xa_be_wasm_fidx("rt_cons_slow", Mc), _Th5_1),
            xa_obj_wasm_end(_Th6);
            false -> case (Nm =:= "rt_alloc_slow") of
                true -> _Th1_2 = Acc,
                _Th2_2 = xa_obj_wasm_global_get(xa_be_wasm_g_gc_stress(), _Th1_2),
                _Th3_2 = xa_obj_wasm_if(64, _Th2_2),
                _Th4_2 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_gc_entry", Mc), _Th3_2),
                _Th5_2 = xa_obj_wasm_global_get(xa_be_wasm_g_gc_stress_count(), _Th4_2),
                _Th6_1 = xa_obj_wasm_i64_const(1, _Th5_2),
                _Th7 = xa_obj_wasm_op(124, _Th6_1),
                _Th8 = xa_obj_wasm_global_set(xa_be_wasm_g_gc_stress_count(), _Th7),
                xa_obj_wasm_end(_Th8);
                false -> Acc
            end
        end
    end.

%% Emit the whole function body (prologue + structured CFG), returning (body-rev . mc).
xa_be_wasm_emit_body(Fn, Fx, Mc) ->
    Blks = xa_air_fn_blocks(Fn),
    Nb = maps:get("nb", Fx, nil),
    A0 = xa_be_wasm_pro(Fx, Mc, xa_be_wasm_alloc_pro(xa_air_fn_name(Fn), Mc, nil)),
    Back = maps:get("back", Fx, nil),
    case (Nb =:= 1) of
        true -> R = xa_be_wasm_emit_blk(xa_air_v_blk_at(Blks, 0), 0, Fx, Mc, A0),
        al_cons(xa_obj_wasm_unreachable(al_car(R)), al_cdr(R));
        false -> case al_truthy(Back) of
            true -> A1 = begin
                _Th1 = A0,
                _Th2 = xa_obj_wasm_loop(64, _Th1),
                _Th3 = xa_be_wasm_open_blocks(Nb, _Th2),
                _Th4 = xa_obj_wasm_local_get(maps:get("tpc", Fx, nil), _Th3),
                _Th5 = xa_obj_wasm_br_table(xa_be_wasm_iota(Nb, nil), 0, _Th4),
                xa_obj_wasm_end(_Th5)
            end,
            R_1 = xa_be_wasm_emit_blks(Blks, 0, Nb, Fx, Mc, A1),
            al_cons(xa_obj_wasm_unreachable(xa_obj_wasm_end(al_car(R_1))), al_cdr(R_1));
            false -> A1_1 = xa_be_wasm_open_blocks(al_wrap((Nb - 1)), A0),
            R_2 = xa_be_wasm_emit_blks(Blks, 0, Nb, Fx, Mc, A1_1),
            al_cons(xa_obj_wasm_unreachable(al_car(R_2)), al_cdr(R_2))
        end
    end.

%% Compile one AIR function to (list name type-params type-results locals body-rev), threading mc.
xa_be_wasm_compile_fn(Fn, Dm, Flm, RtP, Mc) ->
    Nm = xa_air_fn_name(Fn),
    Pv = xa_be_wasm_param_vts(xa_air_fn_params(Fn), nil),
    Rv = xa_be_wasm_res_vts(xa_air_fn_rets(Fn)),
    Msg = xa_be_wasm_fn_unsup(Fn, Mc),
    case (not (Msg =:= nil orelse Msg =:= [])) of
        true -> error(("unsupported on wasm32: " ++ Msg ++ " in " ++ al_str(Nm)));
        false -> Fx = xa_be_wasm_mk_fx(Fn, Dm, Flm, RtP, Mc),
        R = xa_be_wasm_emit_body(Fn, Fx, Mc),
        al_cons([Nm, Pv, Rv, lists:reverse(maps:get("ltypes", Fx, nil)), al_car(R)], al_cdr(R))
    end.

%% Compile a list of AIR functions, accumulating compiled records (reversed).
xa_be_wasm_compile_fns(Fns, Dm, Flm, RtP, Mc, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> al_cons(Acc, Mc);
        false ->
            R = xa_be_wasm_compile_fn(al_car(Fns), Dm, Flm, RtP, Mc),
            xa_be_wasm_compile_fns(al_cdr(Fns), Dm, Flm, RtP, al_cdr(R), al_cons(al_car(R), Acc))
    end.

%% Arithmetic/memory helpers the lowering calls (byte swap, high multiply, software FMA, alloc fill + barrier).
xa_be_wasm_rt_helper_routines() ->
    [
        [
            routine,
            "rt_wasm_bswap64",
            [[x, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [a, i64, ['or', ['and', [shr, x, 8], 71777214294589695], [shl, ['and', x, 71777214294589695], 8]]],
                    [b, i64, ['or', ['and', [shr, a, 16], 281470681808895], [shl, ['and', a, 281470681808895], 16]]]
                ],
                [ret, ['or', [shr, b, 32], [shl, b, 32]]]
            ]
        ],
        [
            routine,
            "rt_wasm_umulh",
            [[a, i64], [b, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [alo, i64, ['and', a, 4294967295]],
                    [ahi, i64, [shr, a, 32]],
                    [blo, i64, ['and', b, 4294967295]],
                    [bhi, i64, [shr, b, 32]],
                    [p0, i64, ['*', alo, blo]],
                    [p1, i64, ['*', alo, bhi]],
                    [p2, i64, ['*', ahi, blo]],
                    [p3, i64, ['*', ahi, bhi]],
                    [mid, i64, ['+', ['+', [shr, p0, 32], ['and', p1, 4294967295]], ['and', p2, 4294967295]]]
                ],
                [ret, ['+', ['+', ['+', p3, [shr, p1, 32]], [shr, p2, 32]], [shr, mid, 32]]]
            ]
        ],
        [
            routine,
            "rt_wasm_mulh",
            [[a, i64], [b, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[h, i64, [call, "rt_wasm_umulh", a, b]]],
                ['if', ['<', a, 0], ['set!', h, ['-', h, b]]],
                ['if', ['<', b, 0], ['set!', h, ['-', h, a]]],
                [ret, h]
            ]
        ],
        [
            routine,
            "rt_wasm_fma",
            [[a, f64], [b, f64], [c, f64]],
            '->',
            [f64],
            [attrs, noguard],
            [
                'let*',
                [
                    [p, f64, [fmul, a, b]],
                    [sa, f64, [fmul, a, [f, 134217729.0]]],
                    [ah, f64, [fsub, sa, [fsub, sa, a]]],
                    [al, f64, [fsub, a, ah]],
                    [sb, f64, [fmul, b, [f, 134217729.0]]],
                    [bh, f64, [fsub, sb, [fsub, sb, b]]],
                    [bl, f64, [fsub, b, bh]],
                    [
                        e,
                        f64,
                        [fadd, [fadd, [fadd, [fsub, [fmul, ah, bh], p], [fmul, ah, bl]], [fmul, al, bh]], [fmul, al, bl]]
                    ],
                    [s, f64, [fadd, p, c]],
                    [bb, f64, [fsub, s, p]],
                    [err, f64, [fadd, [fsub, p, [fsub, s, bb]], [fsub, c, bb]]],
                    [r, f64, [fadd, s, [fadd, e, err]]]
                ],
                ['if', ['f==', [fsub, r, r], [f, 0.0]], ['if', ['f==', [fsub, e, e], [f, 0.0]], [ret, r]]],
                [ret, [fadd, [fmul, a, b], c]]
            ]
        ],
        [
            routine,
            "rt_wasm_alloc_fill",
            [[p, i64], [n, i64], [v, i64], [wbs, i64], [valp, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [sz, i64, ['if', ['<=', n, 0], 8, ['and', ['+', n, 7], -8]]],
                    [i, i64, 8],
                    [tc, i64, ['tc-load', base]]
                ],
                [while, ['u<', i, sz], [store, i64, ['i64->ptr', ['+', p, i]], 0, v], ['set!', i, ['+', i, 8]]],
                [
                    'if',
                    ['and', ['!=', valp, 0], ['!=', ['and', v, 7], 0], ['!=', v, 7]],
                    [
                        'if',
                        [
                            'or',
                            [
                                'u>=',
                                ['-', p, [load, i64, ['i64->ptr', ['+', tc, 16]], 0]],
                                [load, i64, ['i64->ptr', ['+', tc, 32]], 0]
                            ],
                            ['!=', [load, i64, ['i64->ptr', ['+', tc, 65496]], 0], 0]
                        ],
                        [
                            progn,
                            ['set!', i, wbs],
                            [while, ['u<', i, sz], ['call-void', "rt_rem_slot", ['+', p, i], v], ['set!', i, ['+', i, 8]]]
                        ]
                    ]
                ],
                [ret]
            ]
        ]
    ].

%% Names of every Alien-S override routine (they replace same-named portable runtime routines).
xa_be_wasm_override_names() ->
    xa_be_wasm_routine_names(xa_be_wasm_rt_override_routines(), #{}).

%% Collect routine names of a form list into a set.
xa_be_wasm_routine_names(Forms, M) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> M;
        false -> xa_be_wasm_routine_names(al_cdr(Forms), al_put(M, xa_air_rt_routine_name(al_car(Forms)), true))
    end.

%% Lower all wasm-specific Alien-S routines with runtime-wide signatures.
xa_be_wasm_lower_own(Td) ->
    Own = xa_append_fast(
        xa_be_wasm_rt_sys_routines(),
        xa_append_fast(
            xa_be_wasm_rt_override_routines(),
            xa_append_fast(xa_be_wasm_rt_helper_routines(), xa_be_wasm_rt_ffi_routines())
        )
    ),
    All = xa_append_fast(xa_air_rt_full_merged_forms_for(Td), Own),
    Sigs = xa_be_wasm_intrinsic_sigs(xa_air_rt_scan_mod_sigs(All, xa_air_rt_default_sigs())),
    xa_air_rt_lower_routines(Own, Td, Sigs).

%% Index of a callable by name (error when missing).
xa_be_wasm_fidx(Nm, Mc) ->
    Info = xa_be_wasm_fn_info(Nm, Mc),
    case (Info =:= nil orelse Info =:= []) of
        true -> error(("xa-be-wasm: missing function " ++ Nm));
        false -> al_nth(0, Info)
    end.

%% Hand-written wasm stub specs: (name air-param-types air-rets wasm-params wasm-results).
xa_be_wasm_stub_specs() ->
    [
        ["rt_gc_entry", nil, nil, nil, nil],
        ["rt_call_clo", ["val", "i64", "ptr"], ["val"], [126, 126, 126], [126]],
        ["rt_call_clo_vec", ["val", "val"], ["val"], [126, 126], [126]],
        ["rt_sha256_blocks_shani", ["i64", "i64", "i64"], nil, [126, 126, 126], nil],
        ["rt_wasm_memory_size", nil, ["i64"], nil, [126]],
        ["rt_wasm_memory_grow", ["i64"], ["i64"], [126], [126]],
        ["rt_wasm_host_write", ["i64", "i64", "i64"], ["i64"], [126, 126, 126], [126]],
        ["rt_wasm_host_read", ["i64", "i64", "i64"], ["i64"], [126, 126, 126], [126]],
        ["rt_wasm_host_exit", ["i64"], nil, [126], nil],
        ["rt_wasm_clock_ns", ["i64"], ["i64"], [126], [126]],
        ["rt_sb_longjmp", ["i64"], nil, [126], nil],
        [
            "rt_jit_invoke_tramp",
            ["i64", "i64", "i64", "i64", "i64", "i64", "i64"],
            ["val"],
            [126, 126, 126, 126, 126, 126, 126],
            [126]
        ],
        ["rt_clone_thread", ["i64", "i64", "i64", "i64"], ["i64"], [126, 126, 126, 126], [126]],
        ["rt_lib_run_init_on_tc", ["i64"], ["i64"], [126], [126]],
        ["rt_wasm_oob_trap", nil, nil, nil, nil],
        ["rt_wasm_stack_trap", nil, nil, nil, nil],
        ["rt_wasm_reset_state", nil, nil, nil, nil],
        [
            "rt_wasm_restore_state",
            ["i64", "i64", "i64", "i64", "i64", "i64"],
            nil,
            [126, 126, 126, 126, 126, 126],
            nil
        ],
        ["rt_wasm_host_return", nil, nil, nil, nil]
    ].

%% Append bytes copying [src, src+n) (i64 locals) to the last-error buffer (capped at 4095, NUL-terminated).
xa_be_wasm_lasterr_append(Lsrc, Ln, Lt, Acc) ->
    Scr = xa_be_wasm_scratch(),
    _Th1 = Acc,
    _Th2 = xa_obj_wasm_i32_const(4095, _Th1),
    _Th3 = xa_obj_wasm_i32_const((Scr + 24), _Th2),
    _Th4 = xa_obj_wasm_mem(40, 2, 0, _Th3),
    _Th5 = xa_obj_wasm_op(107, _Th4),
    _Th6 = xa_obj_wasm_local_get(Ln, _Th5),
    _Th7 = xa_obj_wasm_op(167, _Th6),
    _Th8 = xa_obj_wasm_local_tee(Lt, _Th7),
    _Th9 = xa_obj_wasm_i32_const(4095, _Th8),
    _Th10 = xa_obj_wasm_i32_const((Scr + 24), _Th9),
    _Th11 = xa_obj_wasm_mem(40, 2, 0, _Th10),
    _Th12 = xa_obj_wasm_op(107, _Th11),
    _Th13 = xa_obj_wasm_local_get(Lt, _Th12),
    _Th14 = xa_obj_wasm_op(73, _Th13),
    _Th15 = xa_obj_wasm_select(_Th14),
    _Th16 = xa_obj_wasm_local_set(Lt, _Th15),
    _Th17 = xa_obj_wasm_i32_const(xa_be_wasm_lasterr(), _Th16),
    _Th18 = xa_obj_wasm_i32_const((Scr + 24), _Th17),
    _Th19 = xa_obj_wasm_mem(40, 2, 0, _Th18),
    _Th20 = xa_obj_wasm_op(106, _Th19),
    _Th21 = xa_obj_wasm_local_get(Lsrc, _Th20),
    _Th22 = xa_obj_wasm_op(167, _Th21),
    _Th23 = xa_obj_wasm_local_get(Lt, _Th22),
    _Th24 = xa_obj_wasm_memory_copy(_Th23),
    _Th25 = xa_obj_wasm_i32_const((Scr + 24), _Th24),
    _Th26 = xa_obj_wasm_i32_const((Scr + 24), _Th25),
    _Th27 = xa_obj_wasm_mem(40, 2, 0, _Th26),
    _Th28 = xa_obj_wasm_local_get(Lt, _Th27),
    _Th29 = xa_obj_wasm_op(106, _Th28),
    _Th30 = xa_obj_wasm_local_tee(Lt, _Th29),
    _Th31 = xa_obj_wasm_mem(54, 2, 0, _Th30),
    _Th32 = xa_obj_wasm_i32_const(xa_be_wasm_lasterr(), _Th31),
    _Th33 = xa_obj_wasm_local_get(Lt, _Th32),
    _Th34 = xa_obj_wasm_op(106, _Th33),
    _Th35 = xa_obj_wasm_i32_const(0, _Th34),
    xa_obj_wasm_mem(58, 0, 0, _Th35).

%% Load the table index only after checking the untagged closure address.
xa_be_wasm_load_clo_index(Clo, Fx, Mc, Acc) ->
    _Th1 = Acc,
    _Th2 = xa_obj_wasm_local_get(Clo, _Th1),
    _Th3 = xa_obj_wasm_i64_const(-8, _Th2),
    _Th4 = xa_obj_wasm_op(131, _Th3),
    _Th5 = xa_be_wasm_chk_addr(16, Fx, Mc, _Th4),
    _Th6 = xa_obj_wasm_mem(41, 3, 8, _Th5),
    xa_obj_wasm_op(167, _Th6).

%% Dispatch apply's vector through a counted, non-moving copy of its argument values.
xa_be_wasm_call_vector_body(Mc) ->
    Fx = xa_be_wasm_gen_fx(2, 1030),
    Vec = maps:get("ti", Fx, nil),
    Argc = maps:get("ti2", Fx, nil),
    [
        xa_be_wasm_gen_locals(),
        begin
            _Th1 = nil,
            _Th2 = xa_obj_wasm_local_get(0, _Th1),
            _Th3 = xa_obj_wasm_i64_const(7, _Th2),
            _Th4 = xa_obj_wasm_op(131, _Th3),
            _Th5 = xa_obj_wasm_i64_const(4, _Th4),
            _Th6 = xa_obj_wasm_op(82, _Th5),
            _Th7 = xa_obj_wasm_if(64, _Th6),
            _Th8 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_err_notfn", Mc), _Th7),
            _Th9 = xa_obj_wasm_unreachable(_Th8),
            _Th10 = xa_obj_wasm_end(_Th9),
            _Th11 = xa_obj_wasm_local_get(1, _Th10),
            _Th12 = xa_obj_wasm_i64_const(7, _Th11),
            _Th13 = xa_obj_wasm_op(131, _Th12),
            _Th14 = xa_obj_wasm_i64_const(5, _Th13),
            _Th15 = xa_obj_wasm_op(82, _Th14),
            _Th16 = xa_obj_wasm_if(64, _Th15),
            _Th17 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_err_not_vec", Mc), _Th16),
            _Th18 = xa_obj_wasm_unreachable(_Th17),
            _Th19 = xa_obj_wasm_end(_Th18),
            _Th20 = xa_obj_wasm_local_get(1, _Th19),
            _Th21 = xa_obj_wasm_i64_const(5, _Th20),
            _Th22 = xa_obj_wasm_op(125, _Th21),
            _Th23 = xa_be_wasm_chk_addr(16, Fx, Mc, _Th22),
            _Th24 = xa_obj_wasm_local_tee(Vec, _Th23),
            _Th25 = xa_obj_wasm_mem(41, 3, 0, _Th24),
            _Th26 = xa_obj_wasm_i64_const(248, _Th25),
            _Th27 = xa_obj_wasm_op(131, _Th26),
            _Th28 = xa_obj_wasm_i64_const(104, _Th27),
            _Th29 = xa_obj_wasm_op(82, _Th28),
            _Th30 = xa_obj_wasm_if(64, _Th29),
            _Th31 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_err_not_vec", Mc), _Th30),
            _Th32 = xa_obj_wasm_unreachable(_Th31),
            _Th33 = xa_obj_wasm_end(_Th32),
            _Th34 = xa_obj_wasm_local_get(Vec, _Th33),
            _Th35 = xa_obj_wasm_mem(41, 3, 8, _Th34),
            _Th36 = xa_obj_wasm_local_tee(maps:get("tb", Fx, nil), _Th35),
            _Th37 = xa_obj_wasm_i64_const(1030, _Th36),
            _Th38 = xa_obj_wasm_op(86, _Th37),
            _Th39 = xa_obj_wasm_if(64, _Th38),
            _Th40 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_prim_oob", Mc), _Th39),
            _Th41 = xa_obj_wasm_unreachable(_Th40),
            _Th42 = xa_obj_wasm_end(_Th41),
            _Th43 = xa_obj_wasm_local_get(maps:get("tb", Fx, nil), _Th42),
            _Th44 = xa_obj_wasm_op(167, _Th43),
            _Th45 = xa_obj_wasm_local_set(Argc, _Th44),
            _Th46 = xa_obj_wasm_local_get(Vec, _Th45),
            _Th47 = xa_obj_wasm_op(173, _Th46),
            _Th48 = xa_obj_wasm_i64_const(4080, _Th47),
            _Th49 = xa_obj_wasm_op(125, _Th48),
            _Th50 = xa_obj_wasm_local_get(maps:get("tb", Fx, nil), _Th49),
            _Th51 = xa_obj_wasm_i64_const(3, _Th50),
            _Th52 = xa_obj_wasm_op(134, _Th51),
            _Th53 = xa_obj_wasm_op(124, _Th52),
            _Th54 = xa_obj_wasm_global_get(xa_be_wasm_g_memlim(), _Th53),
            _Th55 = xa_obj_wasm_op(86, _Th54),
            _Th56 = xa_obj_wasm_if(64, _Th55),
            _Th57 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_wasm_oob_trap", Mc), _Th56),
            _Th58 = xa_obj_wasm_unreachable(_Th57),
            _Th59 = xa_obj_wasm_end(_Th58),
            _Th60 = xa_be_wasm_pro(Fx, Mc, _Th59),
            _Th61 = xa_obj_wasm_local_get(maps:get("tsb", Fx, nil), _Th60),
            _Th62 = xa_obj_wasm_local_get(Vec, _Th61),
            _Th63 = xa_obj_wasm_i32_const(16, _Th62),
            _Th64 = xa_obj_wasm_op(106, _Th63),
            _Th65 = xa_obj_wasm_local_get(Argc, _Th64),
            _Th66 = xa_obj_wasm_i32_const(3, _Th65),
            _Th67 = xa_obj_wasm_op(116, _Th66),
            _Th68 = xa_obj_wasm_memory_copy(_Th67),
            _Th69 = xa_obj_wasm_local_get(0, _Th68),
            _Th70 = xa_obj_wasm_local_get(maps:get("tsb", Fx, nil), _Th69),
            _Th71 = xa_obj_wasm_local_get(Argc, _Th70),
            _Th72 = xa_be_wasm_load_clo_index(0, Fx, Mc, _Th71),
            _Th73 = xa_obj_wasm_call_indirect(xa_be_wasm_clo_type(), _Th72),
            xa_be_wasm_epi(Fx, _Th73)
        end
    ].

%% Build the wasm body (reversed) of a handwritten runtime intrinsic; returns (locals body-rev).
xa_be_wasm_stub_body(Nm, Mc) ->
    Wasi = maps:get("wasi", Mc, nil),
    Scr = xa_be_wasm_scratch(),
    case (Nm =:= "rt_gc_entry") of
        true -> [nil, xa_obj_wasm_call(xa_be_wasm_fidx("rt_gc_run", Mc), nil)];
        false -> case (Nm =:= "rt_call_clo") of
            true -> [
                [126],
                begin
                    _Th1 = nil,
                    _Th2 = xa_obj_wasm_local_get(0, _Th1),
                    _Th3 = xa_obj_wasm_i64_const(7, _Th2),
                    _Th4 = xa_obj_wasm_op(131, _Th3),
                    _Th5 = xa_obj_wasm_i64_const(4, _Th4),
                    _Th6 = xa_obj_wasm_op(82, _Th5),
                    _Th7 = xa_obj_wasm_if(64, _Th6),
                    _Th8 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_err_notfn", Mc), _Th7),
                    _Th9 = xa_obj_wasm_unreachable(_Th8),
                    _Th10 = xa_obj_wasm_end(_Th9),
                    _Th11 = xa_obj_wasm_local_get(0, _Th10),
                    _Th12 = xa_obj_wasm_local_get(2, _Th11),
                    _Th13 = xa_obj_wasm_op(167, _Th12),
                    _Th14 = xa_obj_wasm_local_get(1, _Th13),
                    _Th15 = xa_obj_wasm_op(167, _Th14),
                    _Th16 = xa_be_wasm_load_clo_index(0, al_put(#{}, "ta", 3), Mc, _Th15),
                    xa_obj_wasm_return_call_indirect(xa_be_wasm_clo_type(), _Th16)
                end
            ];
            false -> case (Nm =:= "rt_call_clo_vec") of
                true -> xa_be_wasm_call_vector_body(Mc);
                false -> case ((Nm =:= "rt_sha256_blocks_shani") orelse
                    (Nm =:= "rt_sb_longjmp") orelse
                    (Nm =:= "rt_jit_invoke_tramp") orelse
                    (Nm =:= "rt_lib_run_init_on_tc")) of
                    true -> [nil, xa_obj_wasm_unreachable(nil)];
                    false -> case (Nm =:= "rt_clone_thread") of
                        true -> [nil, xa_obj_wasm_i64_const(-38, nil)];
                        false -> case (Nm =:= "rt_wasm_memory_size") of
                            true -> [
                                [126],
                                begin
                                    _Th1_1 = nil,
                                    _Th2_1 = xa_obj_wasm_memory_size(_Th1_1),
                                    _Th3_1 = xa_obj_wasm_op(173, _Th2_1),
                                    _Th4_1 = xa_obj_wasm_local_tee(0, _Th3_1),
                                    _Th5_1 = xa_obj_wasm_i64_const(16, _Th4_1),
                                    _Th6_1 = xa_obj_wasm_op(134, _Th5_1),
                                    _Th7_1 = xa_obj_wasm_i64_const(4096, _Th6_1),
                                    _Th8_1 = xa_obj_wasm_op(125, _Th7_1),
                                    _Th9_1 = xa_obj_wasm_global_set(xa_be_wasm_g_memlim(), _Th8_1),
                                    xa_obj_wasm_local_get(0, _Th9_1)
                                end
                            ];
                            false -> case (Nm =:= "rt_wasm_memory_grow") of
                                true -> [
                                    [127],
                                    begin
                                        _Th1_2 = nil,
                                        _Th2_2 = xa_obj_wasm_local_get(0, _Th1_2),
                                        _Th3_2 = xa_obj_wasm_op(167, _Th2_2),
                                        _Th4_2 = xa_obj_wasm_memory_grow(_Th3_2),
                                        _Th5_2 = xa_obj_wasm_local_tee(1, _Th4_2),
                                        _Th6_2 = xa_obj_wasm_i32_const(-1, _Th5_2),
                                        _Th7_2 = xa_obj_wasm_op(71, _Th6_2),
                                        _Th8_2 = xa_obj_wasm_if(64, _Th7_2),
                                        _Th9_2 = xa_obj_wasm_memory_size(_Th8_2),
                                        _Th10_1 = xa_obj_wasm_op(173, _Th9_2),
                                        _Th11_1 = xa_obj_wasm_i64_const(16, _Th10_1),
                                        _Th12_1 = xa_obj_wasm_op(134, _Th11_1),
                                        _Th13_1 = xa_obj_wasm_i64_const(4096, _Th12_1),
                                        _Th14_1 = xa_obj_wasm_op(125, _Th13_1),
                                        _Th15_1 = xa_obj_wasm_global_set(xa_be_wasm_g_memlim(), _Th14_1),
                                        _Th16_1 = xa_obj_wasm_end(_Th15_1),
                                        _Th17 = xa_obj_wasm_local_get(1, _Th16_1),
                                        xa_obj_wasm_op(172, _Th17)
                                    end
                                ];
                                false -> case (Nm =:= "rt_wasm_host_write") of
                                    true -> Pre = begin
                                        _Th1_3 = nil,
                                        _Th2_3 = xa_obj_wasm_local_get(0, _Th1_3),
                                        _Th3_3 = xa_obj_wasm_i64_const(2, _Th2_3),
                                        _Th4_3 = xa_obj_wasm_op(81, _Th3_3),
                                        _Th5_3 = xa_obj_wasm_if(64, _Th4_3),
                                        _Th6_3 = xa_be_wasm_lasterr_append(1, 2, 3, _Th5_3),
                                        xa_obj_wasm_end(_Th6_3)
                                    end,
                                    case al_truthy(Wasi) of
                                        true ->
                                            [
                                                [127],
                                                begin
                                                    _Th1_4 = Pre,
                                                    _Th2_4 = xa_obj_wasm_i32_const((Scr + 16), _Th1_4),
                                                    _Th3_4 = xa_obj_wasm_local_get(1, _Th2_4),
                                                    _Th4_4 = xa_obj_wasm_op(167, _Th3_4),
                                                    _Th5_4 = xa_obj_wasm_mem(54, 2, 0, _Th4_4),
                                                    _Th6_4 = xa_obj_wasm_i32_const((Scr + 20), _Th5_4),
                                                    _Th7_3 = xa_obj_wasm_local_get(2, _Th6_4),
                                                    _Th8_3 = xa_obj_wasm_op(167, _Th7_3),
                                                    _Th9_3 = xa_obj_wasm_mem(54, 2, 0, _Th8_3),
                                                    _Th10_2 = xa_obj_wasm_local_get(0, _Th9_3),
                                                    _Th11_2 = xa_obj_wasm_op(167, _Th10_2),
                                                    _Th12_2 = xa_obj_wasm_i32_const((Scr + 16), _Th11_2),
                                                    _Th13_2 = xa_obj_wasm_i32_const(1, _Th12_2),
                                                    _Th14_2 = xa_obj_wasm_i32_const((Scr + 32), _Th13_2),
                                                    _Th15_2 = xa_obj_wasm_call(xa_be_wasm_fidx("wasi_fd_write", Mc), _Th14_2),
                                                    _Th16_2 = xa_obj_wasm_local_tee(3, _Th15_2),
                                                    _Th17_1 = xa_obj_wasm_if(126, _Th16_2),
                                                    _Th18 = xa_obj_wasm_i64_const(0, _Th17_1),
                                                    _Th19 = xa_obj_wasm_local_get(3, _Th18),
                                                    _Th20 = xa_obj_wasm_op(173, _Th19),
                                                    _Th21 = xa_obj_wasm_op(125, _Th20),
                                                    _Th22 = xa_obj_wasm_else(_Th21),
                                                    _Th23 = xa_obj_wasm_i32_const((Scr + 32), _Th22),
                                                    _Th24 = xa_obj_wasm_mem(53, 2, 0, _Th23),
                                                    xa_obj_wasm_end(_Th24)
                                                end
                                            ];
                                        false ->
                                            [
                                                [127],
                                                begin
                                                    _Th1_5 = Pre,
                                                    _Th2_5 = xa_obj_wasm_local_get(0, _Th1_5),
                                                    _Th3_5 = xa_obj_wasm_i64_const(1, _Th2_5),
                                                    _Th4_5 = xa_obj_wasm_op(81, _Th3_5),
                                                    _Th5_5 = xa_obj_wasm_local_get(0, _Th4_5),
                                                    _Th6_5 = xa_obj_wasm_i64_const(2, _Th5_5),
                                                    _Th7_4 = xa_obj_wasm_op(81, _Th6_5),
                                                    _Th8_4 = xa_obj_wasm_op(114, _Th7_4),
                                                    _Th9_4 = xa_obj_wasm_op(69, _Th8_4),
                                                    _Th10_3 = xa_obj_wasm_if(64, _Th9_4),
                                                    _Th11_3 = xa_obj_wasm_i64_const(-9, _Th10_3),
                                                    _Th12_3 = xa_obj_wasm_return(_Th11_3),
                                                    _Th13_3 = xa_obj_wasm_end(_Th12_3),
                                                    _Th14_3 = xa_obj_wasm_i32_const(xa_be_wasm_outbuf_cap(), _Th13_3),
                                                    _Th15_3 = xa_obj_wasm_i32_const(Scr, _Th14_3),
                                                    _Th16_3 = xa_obj_wasm_mem(40, 2, 0, _Th15_3),
                                                    _Th17_2 = xa_obj_wasm_op(107, _Th16_3),
                                                    _Th18_1 = xa_obj_wasm_local_get(2, _Th17_2),
                                                    _Th19_1 = xa_obj_wasm_op(167, _Th18_1),
                                                    _Th20_1 = xa_obj_wasm_local_tee(3, _Th19_1),
                                                    _Th21_1 = xa_obj_wasm_i32_const(xa_be_wasm_outbuf_cap(), _Th20_1),
                                                    _Th22_1 = xa_obj_wasm_i32_const(Scr, _Th21_1),
                                                    _Th23_1 = xa_obj_wasm_mem(40, 2, 0, _Th22_1),
                                                    _Th24_1 = xa_obj_wasm_op(107, _Th23_1),
                                                    _Th25 = xa_obj_wasm_local_get(3, _Th24_1),
                                                    _Th26 = xa_obj_wasm_op(73, _Th25),
                                                    _Th27 = xa_obj_wasm_select(_Th26),
                                                    _Th28 = xa_obj_wasm_local_set(3, _Th27),
                                                    _Th29 = xa_obj_wasm_i32_const(xa_be_wasm_outbuf(), _Th28),
                                                    _Th30 = xa_obj_wasm_i32_const(Scr, _Th29),
                                                    _Th31 = xa_obj_wasm_mem(40, 2, 0, _Th30),
                                                    _Th32 = xa_obj_wasm_op(106, _Th31),
                                                    _Th33 = xa_obj_wasm_local_get(1, _Th32),
                                                    _Th34 = xa_obj_wasm_op(167, _Th33),
                                                    _Th35 = xa_obj_wasm_local_get(3, _Th34),
                                                    _Th36 = xa_obj_wasm_memory_copy(_Th35),
                                                    _Th37 = xa_obj_wasm_i32_const(Scr, _Th36),
                                                    _Th38 = xa_obj_wasm_i32_const(Scr, _Th37),
                                                    _Th39 = xa_obj_wasm_mem(40, 2, 0, _Th38),
                                                    _Th40 = xa_obj_wasm_local_get(3, _Th39),
                                                    _Th41 = xa_obj_wasm_op(106, _Th40),
                                                    _Th42 = xa_obj_wasm_mem(54, 2, 0, _Th41),
                                                    xa_obj_wasm_local_get(2, _Th42)
                                                end
                                            ]
                                    end;
                                    false -> case (Nm =:= "rt_wasm_host_read") of
                                        true -> case al_truthy(Wasi) of
                                            true ->
                                                [
                                                    [127],
                                                    begin
                                                        _Th1_6 = nil,
                                                        _Th2_6 = xa_obj_wasm_i32_const((Scr + 16), _Th1_6),
                                                        _Th3_6 = xa_obj_wasm_local_get(1, _Th2_6),
                                                        _Th4_6 = xa_obj_wasm_op(167, _Th3_6),
                                                        _Th5_6 = xa_obj_wasm_mem(54, 2, 0, _Th4_6),
                                                        _Th6_6 = xa_obj_wasm_i32_const((Scr + 20), _Th5_6),
                                                        _Th7_5 = xa_obj_wasm_local_get(2, _Th6_6),
                                                        _Th8_5 = xa_obj_wasm_op(167, _Th7_5),
                                                        _Th9_5 = xa_obj_wasm_mem(54, 2, 0, _Th8_5),
                                                        _Th10_4 = xa_obj_wasm_local_get(0, _Th9_5),
                                                        _Th11_4 = xa_obj_wasm_op(167, _Th10_4),
                                                        _Th12_4 = xa_obj_wasm_i32_const((Scr + 16), _Th11_4),
                                                        _Th13_4 = xa_obj_wasm_i32_const(1, _Th12_4),
                                                        _Th14_4 = xa_obj_wasm_i32_const((Scr + 32), _Th13_4),
                                                        _Th15_4 = xa_obj_wasm_call(xa_be_wasm_fidx("wasi_fd_read", Mc), _Th14_4),
                                                        _Th16_4 = xa_obj_wasm_local_tee(3, _Th15_4),
                                                        _Th17_3 = xa_obj_wasm_if(126, _Th16_4),
                                                        _Th18_2 = xa_obj_wasm_i64_const(0, _Th17_3),
                                                        _Th19_2 = xa_obj_wasm_local_get(3, _Th18_2),
                                                        _Th20_2 = xa_obj_wasm_op(173, _Th19_2),
                                                        _Th21_2 = xa_obj_wasm_op(125, _Th20_2),
                                                        _Th22_2 = xa_obj_wasm_else(_Th21_2),
                                                        _Th23_2 = xa_obj_wasm_i32_const((Scr + 32), _Th22_2),
                                                        _Th24_2 = xa_obj_wasm_mem(53, 2, 0, _Th23_2),
                                                        xa_obj_wasm_end(_Th24_2)
                                                    end
                                                ];
                                            false -> [nil, xa_obj_wasm_i64_const(0, nil)]
                                        end;
                                        false -> case (Nm =:= "rt_wasm_host_exit") of
                                            true -> case (al_truthy(Wasi) andalso (not al_truthy(maps:get("lib-p", Mc, nil)))) of
                                                true ->
                                                    [
                                                        nil,
                                                        begin
                                                            _Th1_7 = nil,
                                                            _Th2_7 = xa_obj_wasm_local_get(0, _Th1_7),
                                                            _Th3_7 = xa_obj_wasm_op(167, _Th2_7),
                                                            _Th4_7 = xa_obj_wasm_call(xa_be_wasm_fidx("wasi_proc_exit", Mc), _Th3_7),
                                                            xa_obj_wasm_unreachable(_Th4_7)
                                                        end
                                                    ];
                                                false ->
                                                    [
                                                        nil,
                                                        begin
                                                            _Th1_8 = nil,
                                                            _Th2_8 = xa_obj_wasm_i32_const((Scr + 8), _Th1_8),
                                                            _Th3_8 = xa_obj_wasm_local_get(0, _Th2_8),
                                                            _Th4_8 = xa_obj_wasm_mem(55, 3, 0, _Th3_8),
                                                            xa_obj_wasm_throw(xa_be_wasm_exit_tag(), _Th4_8)
                                                        end
                                                    ]
                                            end;
                                            false -> case (Nm =:= "rt_wasm_clock_ns") of
                                                true -> case al_truthy(Wasi) of
                                                    true ->
                                                        [
                                                            nil,
                                                            begin
                                                                _Th1_9 = nil,
                                                                _Th2_9 = xa_obj_wasm_local_get(0, _Th1_9),
                                                                _Th3_9 = xa_obj_wasm_i64_const(3, _Th2_9),
                                                                _Th4_9 = xa_obj_wasm_op(86, _Th3_9),
                                                                _Th5_7 = xa_obj_wasm_if(127, _Th4_9),
                                                                _Th6_7 = xa_obj_wasm_i32_const(1, _Th5_7),
                                                                _Th7_6 = xa_obj_wasm_else(_Th6_7),
                                                                _Th8_6 = xa_obj_wasm_local_get(0, _Th7_6),
                                                                _Th9_6 = xa_obj_wasm_op(167, _Th8_6),
                                                                _Th10_5 = xa_obj_wasm_end(_Th9_6),
                                                                _Th11_5 = xa_obj_wasm_i64_const(1, _Th10_5),
                                                                _Th12_5 = xa_obj_wasm_i32_const((Scr + 48), _Th11_5),
                                                                _Th13_5 = xa_obj_wasm_call(xa_be_wasm_fidx("wasi_clock_time_get", Mc), _Th12_5),
                                                                _Th14_5 = xa_obj_wasm_if(126, _Th13_5),
                                                                _Th15_5 = xa_obj_wasm_i64_const(-5, _Th14_5),
                                                                _Th16_5 = xa_obj_wasm_else(_Th15_5),
                                                                _Th17_4 = xa_obj_wasm_i32_const((Scr + 48), _Th16_5),
                                                                _Th18_3 = xa_obj_wasm_mem(41, 3, 0, _Th17_4),
                                                                xa_obj_wasm_end(_Th18_3)
                                                            end
                                                        ];
                                                    false ->
                                                        [
                                                            nil,
                                                            begin
                                                                _Th1_10 = nil,
                                                                _Th2_10 = xa_obj_wasm_i32_const((Scr + 48), _Th1_10),
                                                                _Th3_10 = xa_obj_wasm_i32_const((Scr + 48), _Th2_10),
                                                                _Th4_10 = xa_obj_wasm_mem(41, 3, 0, _Th3_10),
                                                                _Th5_8 = xa_obj_wasm_i64_const(1000, _Th4_10),
                                                                _Th6_8 = xa_obj_wasm_op(124, _Th5_8),
                                                                _Th7_7 = xa_obj_wasm_mem(55, 3, 0, _Th6_8),
                                                                _Th8_7 = xa_obj_wasm_i32_const((Scr + 48), _Th7_7),
                                                                xa_obj_wasm_mem(41, 3, 0, _Th8_7)
                                                            end
                                                        ]
                                                end;
                                                false -> case (Nm =:= "rt_wasm_oob_trap") of
                                                    true -> [nil, xa_be_wasm_fatal_stub_body("rt_wasm_msg_oob", al_len(xa_be_wasm_msg_oob()), Mc)];
                                                    false -> case (Nm =:= "rt_wasm_stack_trap") of
                                                        true -> [nil, xa_be_wasm_fatal_stub_body("rt_wasm_msg_stk", al_len(xa_be_wasm_msg_stk()), Mc)];
                                                        false -> case (Nm =:= "rt_wasm_reset_state") of
                                                            true -> [[127], xa_be_wasm_reset_state_body(Mc)];
                                                            false -> case (Nm =:= "rt_wasm_restore_state") of
                                                                true -> [nil, xa_be_wasm_restore_state_body(Mc)];
                                                                false -> case (Nm =:= "rt_wasm_host_return") of
                                                                    true -> [[127], xa_be_wasm_host_return_body(Mc)];
                                                                    false -> error(("xa-be-wasm: no stub body for " ++ Nm))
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

%% Report a fatal runtime error from the static message at data label lbl (n bytes) without touching the shadow stack:
%% write it to stderr (also the last-error buffer of export-c callers), then leave through rt_wasm_host_exit (WASI
%% proc_exit in a standalone WASI module, else the exit tag that export-c wrappers and the entry point catch).
xa_be_wasm_fatal_stub_body(Lbl, N, Mc) ->
    _Th1 = nil,
    _Th2 = xa_obj_wasm_i64_const(2, _Th1),
    _Th3 = xa_be_wasm_addr64(Lbl, 0, _Th2),
    _Th4 = xa_obj_wasm_i64_const(N, _Th3),
    _Th5 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_wasm_host_write", Mc), _Th4),
    _Th6 = xa_obj_wasm_drop(_Th5),
    _Th7 = xa_obj_wasm_i64_const(1, _Th6),
    _Th8 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_wasm_host_exit", Mc), _Th7),
    xa_obj_wasm_unreachable(_Th8).

%% Unwind the with-arena depth to the i64 pushed by the reversed fragment tgt, calling rt_arena_unwind_to_depth only
%% when it differs from TC[65496].
xa_be_wasm_unwind_arena_to(Tgt, Mc, Acc) ->
    _Th1 = Acc,
    _Th2 = xa_obj_wasm_i32_const(xa_be_wasm_tc_arena_depth(), _Th1),
    _Th3 = xa_obj_wasm_mem(41, 3, 0, _Th2),
    _Th4 = xa_be_wasm_acc_append(Tgt, _Th3),
    _Th5 = xa_obj_wasm_op(82, _Th4),
    _Th6 = xa_obj_wasm_if(64, _Th5),
    _Th7 = xa_be_wasm_acc_append(Tgt, _Th6),
    _Th8 = xa_obj_wasm_i64_const(1, _Th7),
    _Th9 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_arena_unwind_to_depth", Mc), _Th8),
    xa_obj_wasm_end(_Th9).

%% Release FFI cleanup buffers down to the list head pushed by the reversed fragment tgt, calling rt_ffi_cleanup_unwind
%% only when it differs from TC[70064].
xa_be_wasm_unwind_ffi_to(Tgt, Mc, Acc) ->
    _Th1 = Acc,
    _Th2 = xa_obj_wasm_i32_const(xa_be_wasm_tc_ffi_top(), _Th1),
    _Th3 = xa_obj_wasm_mem(41, 3, 0, _Th2),
    _Th4 = xa_be_wasm_acc_append(Tgt, _Th3),
    _Th5 = xa_obj_wasm_op(82, _Th4),
    _Th6 = xa_obj_wasm_if(64, _Th5),
    _Th7 = xa_be_wasm_acc_append(Tgt, _Th6),
    _Th8 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_cleanup_unwind", Mc), _Th7),
    xa_obj_wasm_end(_Th8).

%% Store the i64 pushed by the reversed fragment tgt as the c-str scratch arena top (TC[70080]).
xa_be_wasm_set_cstr_top(Tgt, Acc) ->
    _Th1 = Acc,
    _Th2 = xa_obj_wasm_i32_const(xa_be_wasm_tc_cstr_top(), _Th1),
    _Th3 = xa_be_wasm_acc_append(Tgt, _Th2),
    xa_obj_wasm_mem(55, 3, 0, _Th3).

%% Body of rt_wasm_restore_state(ssp fp ad fc cs ir): reinstate the activation state an export-c wrapper or the entry
%% point saved on entry, releasing the arenas and FFI buffers the activation left behind.
xa_be_wasm_restore_state_body(Mc) ->
    _Th1 = nil,
    _Th2 = xa_obj_wasm_local_get(0, _Th1),
    _Th3 = xa_obj_wasm_global_set(xa_be_wasm_g_ssp(), _Th2),
    _Th4 = xa_obj_wasm_local_get(1, _Th3),
    _Th5 = xa_obj_wasm_global_set(xa_be_wasm_g_fp(), _Th4),
    _Th6 = xa_be_wasm_unwind_arena_to(xa_obj_wasm_local_get(2, nil), Mc, _Th5),
    _Th7 = xa_be_wasm_unwind_ffi_to(xa_obj_wasm_local_get(3, nil), Mc, _Th6),
    _Th8 = xa_be_wasm_set_cstr_top(xa_obj_wasm_local_get(4, nil), _Th7),
    _Th9 = xa_obj_wasm_local_get(5, _Th8),
    xa_obj_wasm_global_set(xa_be_wasm_g_imp_rec(), _Th9).

%% Body of rt_wasm_host_return: pop the host import record at $imp_rec once the import returned, restoring the caller's
%% $ssp, $fp and in-wasm flag and unwinding arena or FFI state a nested export left behind if the host caught its trap
%% (the import result stays on the caller's operand stack). $fp is back on the caller's live frame before the unwind
%% routines run (a collection they trigger walks that chain), and the record stays reserved until its fields are read.
xa_be_wasm_host_return_body(Mc) ->
    Rec = xa_obj_wasm_local_get(0, nil),
    _Th1 = nil,
    _Th2 = xa_obj_wasm_global_get(xa_be_wasm_g_imp_rec(), _Th1),
    _Th3 = xa_obj_wasm_op(167, _Th2),
    _Th4 = xa_obj_wasm_local_set(0, _Th3),
    _Th5 = xa_obj_wasm_local_get(0, _Th4),
    _Th6 = xa_obj_wasm_op(173, _Th5),
    _Th7 = xa_obj_wasm_global_set(xa_be_wasm_g_ssp(), _Th6),
    _Th8 = xa_obj_wasm_local_get(0, _Th7),
    _Th9 = xa_obj_wasm_mem(41, 3, 8, _Th8),
    _Th10 = xa_obj_wasm_global_set(xa_be_wasm_g_fp(), _Th9),
    _Th11 = xa_be_wasm_unwind_arena_to(xa_obj_wasm_mem(41, 3, 16, Rec), Mc, _Th10),
    _Th12 = xa_be_wasm_unwind_ffi_to(xa_obj_wasm_mem(41, 3, 24, Rec), Mc, _Th11),
    _Th13 = xa_be_wasm_set_cstr_top(xa_obj_wasm_mem(41, 3, 32, Rec), _Th12),
    _Th14 = xa_obj_wasm_local_get(0, _Th13),
    _Th15 = xa_obj_wasm_mem(41, 3, 40, _Th14),
    _Th16 = xa_obj_wasm_op(167, _Th15),
    _Th17 = xa_obj_wasm_global_set(xa_be_wasm_g_act(), _Th16),
    _Th18 = xa_obj_wasm_local_get(0, _Th17),
    _Th19 = xa_obj_wasm_mem(41, 3, 0, _Th18),
    _Th20 = xa_obj_wasm_global_set(xa_be_wasm_g_imp_rec(), _Th19),
    _Th21 = xa_obj_wasm_local_get(0, _Th20),
    _Th22 = xa_obj_wasm_op(173, _Th21),
    _Th23 = xa_obj_wasm_i64_const(xa_be_wasm_host_rec_size(), _Th22),
    _Th24 = xa_obj_wasm_op(124, _Th23),
    xa_obj_wasm_global_set(xa_be_wasm_g_ssp(), _Th24).

%% Body of rt_wasm_reset_state, run when a host entry finds the in-wasm flag still set (an uncatchable trap killed the
%% previous activation): with no suspended host import return to the idle baseline, else roll back to the innermost
%% import record, whose caller may still be live. Clears the flag.
xa_be_wasm_reset_state_body(Mc) ->
    Rec = xa_obj_wasm_local_get(0, nil),
    Zero = xa_obj_wasm_i64_const(0, nil),
    _Th1 = nil,
    _Th2 = xa_obj_wasm_global_get(xa_be_wasm_g_imp_rec(), _Th1),
    _Th3 = xa_obj_wasm_op(80, _Th2),
    _Th4 = xa_obj_wasm_if(64, _Th3),
    _Th5 = xa_obj_wasm_i64_const(xa_be_wasm_shadow_hi(), _Th4),
    _Th6 = xa_obj_wasm_global_set(xa_be_wasm_g_ssp(), _Th5),
    _Th7 = xa_obj_wasm_i64_const(0, _Th6),
    _Th8 = xa_obj_wasm_global_set(xa_be_wasm_g_fp(), _Th7),
    _Th9 = xa_be_wasm_unwind_arena_to(Zero, Mc, _Th8),
    _Th10 = xa_be_wasm_unwind_ffi_to(Zero, Mc, _Th9),
    _Th11 = xa_be_wasm_set_cstr_top(Zero, _Th10),
    _Th12 = xa_obj_wasm_else(_Th11),
    _Th13 = xa_obj_wasm_global_get(xa_be_wasm_g_imp_rec(), _Th12),
    _Th14 = xa_obj_wasm_op(167, _Th13),
    _Th15 = xa_obj_wasm_local_set(0, _Th14),
    _Th16 = xa_obj_wasm_local_get(0, _Th15),
    _Th17 = xa_obj_wasm_op(173, _Th16),
    _Th18 = xa_obj_wasm_global_set(xa_be_wasm_g_ssp(), _Th17),
    _Th19 = xa_obj_wasm_local_get(0, _Th18),
    _Th20 = xa_obj_wasm_mem(41, 3, 8, _Th19),
    _Th21 = xa_obj_wasm_global_set(xa_be_wasm_g_fp(), _Th20),
    _Th22 = xa_be_wasm_unwind_arena_to(xa_obj_wasm_mem(41, 3, 16, Rec), Mc, _Th21),
    _Th23 = xa_be_wasm_unwind_ffi_to(xa_obj_wasm_mem(41, 3, 24, Rec), Mc, _Th22),
    _Th24 = xa_be_wasm_set_cstr_top(xa_obj_wasm_mem(41, 3, 32, Rec), _Th23),
    _Th25 = xa_obj_wasm_end(_Th24),
    _Th26 = xa_obj_wasm_i32_const(0, _Th25),
    xa_obj_wasm_global_set(xa_be_wasm_g_act(), _Th26).

%% Root a variadic tail handoff before calling code that can allocate or enter another closure.
xa_be_wasm_thunk_var(Info, Rvt, Mc, Acc) ->
    Fx = xa_be_wasm_gen_fx(3, 1024),
    _Th1 = Acc,
    _Th2 = xa_obj_wasm_local_get(1, _Th1),
    _Th3 = xa_be_wasm_addr32("rt_wasm_tail_argv", 0, _Th2),
    _Th4 = xa_obj_wasm_op(70, _Th3),
    _Th5 = xa_obj_wasm_if(
        case (Rvt =:= nil orelse Rvt =:= []) of
            true -> 64;
            false -> Rvt
        end,
        _Th4
    ),
    _Th6 = xa_be_wasm_pro(Fx, Mc, _Th5),
    _Th7 = xa_obj_wasm_local_get(maps:get("tsb", Fx, nil), _Th6),
    _Th8 = xa_obj_wasm_local_get(1, _Th7),
    _Th9 = xa_obj_wasm_local_get(2, _Th8),
    _Th10 = xa_obj_wasm_i32_const(3, _Th9),
    _Th11 = xa_obj_wasm_op(116, _Th10),
    _Th12 = xa_obj_wasm_memory_copy(_Th11),
    _Th13 = xa_obj_wasm_local_get(2, _Th12),
    _Th14 = xa_obj_wasm_op(173, _Th13),
    _Th15 = xa_obj_wasm_local_get(maps:get("tsb", Fx, nil), _Th14),
    _Th16 = xa_obj_wasm_op(173, _Th15),
    _Th17 = xa_obj_wasm_call(al_nth(0, Info), _Th16),
    _Th18 = xa_be_wasm_epi(Fx, _Th17),
    _Th19 = xa_obj_wasm_else(_Th18),
    _Th20 = xa_obj_wasm_local_get(2, _Th19),
    _Th21 = xa_obj_wasm_op(173, _Th20),
    _Th22 = xa_obj_wasm_local_get(1, _Th21),
    _Th23 = xa_obj_wasm_op(173, _Th22),
    _Th24 = xa_obj_wasm_call(al_nth(0, Info), _Th23),
    xa_obj_wasm_end(_Th24).

%% Build the closure-entry thunk (env i64, argv i32, argc i32) -> i64 for callable `nm`.
xa_be_wasm_thunk_body(Nm, Mc) ->
    Info = xa_be_wasm_fn_info(Nm, Mc),
    Ptys = al_nth(1, Info),
    N = xa_list_len(Ptys),
    Rvt = xa_be_wasm_info_rvt(Info),
    case al_truthy(xa_be_wasm_variadic_p(Nm, Mc)) of
        true ->
            A = begin
                _Th1 = nil,
                _Th2 = xa_obj_wasm_local_get(0, _Th1),
                _Th3 = xa_obj_wasm_global_set(xa_be_wasm_g_clo(), _Th2),
                xa_be_wasm_thunk_var(Info, Rvt, Mc, _Th3)
            end,
            xa_be_wasm_thunk_ret(Rvt, A);
        false ->
            A0 = begin
                _Th1_1 = nil,
                _Th2_1 = xa_obj_wasm_local_get(2, _Th1_1),
                _Th3_1 = xa_obj_wasm_i32_const(N, _Th2_1),
                _Th4 = xa_obj_wasm_op(71, _Th3_1),
                _Th5 = xa_obj_wasm_if(64, _Th4),
                _Th6 = xa_obj_wasm_local_get(0, _Th5),
                _Th7 = xa_obj_wasm_local_get(2, _Th6),
                _Th8 = xa_obj_wasm_op(173, _Th7),
                _Th9 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_err_arity_clo", Mc), _Th8),
                _Th10 = xa_obj_wasm_unreachable(_Th9),
                _Th11 = xa_obj_wasm_end(_Th10),
                _Th12 = xa_obj_wasm_local_get(0, _Th11),
                xa_obj_wasm_global_set(xa_be_wasm_g_clo(), _Th12)
            end,
            A1 = xa_be_wasm_thunk_args(Ptys, 0, A0),
            case ((not (Rvt =:= nil orelse Rvt =:= [])) andalso (Rvt =:= 126)) of
                true -> xa_obj_wasm_return_call(al_nth(0, Info), A1);
                false -> xa_be_wasm_thunk_ret(Rvt, xa_obj_wasm_call(al_nth(0, Info), A1))
            end
    end.

%% Load thunk arguments argv[i] converted to the callee's parameter valtypes.
xa_be_wasm_thunk_args(Ptys, I, Acc) ->
    case (Ptys =:= nil orelse Ptys =:= []) of
        true -> Acc;
        false ->
            xa_be_wasm_thunk_args(
                al_cdr(Ptys),
                al_wrap((I + 1)),
                xa_be_wasm_conv(
                    126,
                    xa_be_wasm_vt(al_car(Ptys)),
                    xa_obj_wasm_mem(41, 3, al_wrap((8 * I)), xa_obj_wasm_local_get(1, Acc))
                )
            )
    end.

%% Convert a thunk callee's primary result to the uniform i64 result.
xa_be_wasm_thunk_ret(Rvt, Acc) ->
    case (Rvt =:= nil orelse Rvt =:= []) of
        true -> _Th1 = Acc,
        _Th2 = xa_obj_wasm_i32_const(1, _Th1),
        _Th3 = xa_obj_wasm_global_set(xa_be_wasm_g_mvn(), _Th2),
        xa_obj_wasm_i64_const(7, _Th3);
        false -> xa_be_wasm_conv(Rvt, 126, Acc)
    end.

%% The exchange starts at 4 MiB and grows from the linear-memory tail shared with mmap. The 256 MiB
%% instance limit includes runtime/heap, static data, and headers. Hosts must refresh views after growth.
%% Allocate contiguous, non-moving FFI blocks and return 0 if no range can satisfy a request.
xa_be_wasm_rt_ffi_routines() ->
    [
        [
            routine,
            "rt_wasm_ffi_take",
            [[h, i64], [sz, i64], [avail, i64], [link, i64], [next, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'if',
                ['u>', avail, sz],
                [
                    'let',
                    [['rem', i64, ['+', h, sz]]],
                    [store, i64, ['i64->ptr', 'rem'], 0, next],
                    [store, i64, ['i64->ptr', 'rem'], 8, ['-', avail, sz]],
                    [store, i64, ['i64->ptr', link], 0, 'rem']
                ],
                [store, i64, ['i64->ptr', link], 0, next]
            ],
            [store, i64, ['i64->ptr', h], 8, ['or', sz, 1]],
            [ret, ['+', h, 16]]
        ],
        [
            routine,
            "rt_wasm_ffi_grow",
            [[sz, i64], [last, i64], ['last-link', i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [head, i64, ['sym-addr', "rt_wasm_ffi_free_head"]],
                    ['extent-cell', i64, ['sym-addr', "rt_wasm_ffi_extent"]],
                    [extent, i64, [load, i64, ['i64->ptr', 'extent-cell'], 0]],
                    ['end', i64, [load, i64, ['i64->ptr', extent], 8]],
                    [mm, i64, ['sym-addr', "rt_wasm_mm_brk"]],
                    [brk, i64, [load, i64, ['i64->ptr', mm], 0]],
                    [h, i64, ['+', brk, 16]],
                    [link, i64, last]
                ],
                [
                    'if',
                    ['==', brk, 'end'],
                    [
                        progn,
                        ['set!', h, brk],
                        [
                            'if',
                            ['!=', last, head],
                            [
                                'if',
                                ['==', ['+', last, [load, i64, ['i64->ptr', last], 8]], brk],
                                [progn, ['set!', h, last], ['set!', link, 'last-link']]
                            ]
                        ]
                    ]
                ],
                [
                    'let*',
                    [
                        [need, i64, ['and', ['+', h, sz, 65535], -65536]],
                        [top, i64, [shl, [call, "rt_wasm_memory_size"], 16]]
                    ],
                    [
                        'if',
                        ['u>', need, top],
                        ['if', ['<', [call, "rt_wasm_memory_grow", [shr, ['-', need, top], 16]], 0], [ret, 0]]
                    ],
                    [
                        'if',
                        ['!=', brk, 'end'],
                        [
                            progn,
                            [store, i64, ['i64->ptr', brk], 0, extent],
                            [store, i64, ['i64->ptr', 'extent-cell'], 0, brk],
                            ['set!', extent, brk]
                        ]
                    ],
                    [store, i64, ['i64->ptr', extent], 8, need],
                    [store, i64, ['i64->ptr', mm], 0, need],
                    [ret, [call, "rt_wasm_ffi_take", h, sz, ['-', need, h], link, 0]]
                ]
            ]
        ],
        [
            routine,
            "rt_wasm_ffi_alloc",
            [[n, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['<=', n, 0], ['set!', n, 16]],
            [
                'let*',
                [
                    [sz, i64, ['+', ['and', ['+', n, 15], -16], 16]],
                    [prev, i64, ['sym-addr', "rt_wasm_ffi_free_head"]],
                    ['prev-link', i64, prev],
                    [cur, i64, [load, i64, ['i64->ptr', prev], 0]]
                ],
                [
                    while,
                    ['!=', cur, 0],
                    [
                        'let',
                        [[csz, i64, [load, i64, ['i64->ptr', cur], 8]], [nxt, i64, [load, i64, ['i64->ptr', cur], 0]]],
                        ['if', ['u>=', csz, sz], [ret, [call, "rt_wasm_ffi_take", cur, sz, csz, prev, nxt]]],
                        ['set!', 'prev-link', prev],
                        ['set!', prev, cur],
                        ['set!', cur, nxt]
                    ]
                ],
                [ret, [call, "rt_wasm_ffi_grow", sz, prev, 'prev-link']]
            ]
        ],
        [
            routine,
            "rt_wasm_ffi_free",
            [[p, i64], [n, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[base, i64, ['sym-addr', "rt_wasm_ffi_base"]]],
                ['if', ['or', ['u<', p, ['+', base, 32]], ['!=', ['and', p, 15], 0]], [ret]],
                ['if', ['<=', n, 0], ['set!', n, 16]],
                [
                    'let*',
                    [
                        [h, i64, ['-', p, 16]],
                        [sz, i64, ['+', ['and', ['+', n, 15], -16], 16]],
                        ['end', i64, ['+', h, sz]],
                        [extent, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_wasm_ffi_extent"]], 0]],
                        [head, i64, ['sym-addr', "rt_wasm_ffi_free_head"]],
                        [prev, i64, head],
                        [cur, i64, [load, i64, ['i64->ptr', head], 0]],
                        ['left-sz', i64, 0]
                    ],
                    [
                        while,
                        ['and', ['!=', extent, 0], ['u<', h, ['+', extent, 16]]],
                        ['set!', extent, [load, i64, ['i64->ptr', extent], 0]]
                    ],
                    ['if', ['==', extent, 0], [ret]],
                    ['if', ['u>', 'end', [load, i64, ['i64->ptr', extent], 8]], [ret]],
                    ['if', ['!=', [load, i64, ['i64->ptr', h], 8], ['or', sz, 1]], [ret]],
                    [
                        while,
                        ['and', ['!=', cur, 0], ['u<', cur, h]],
                        ['set!', prev, cur],
                        ['set!', cur, [load, i64, ['i64->ptr', cur], 0]]
                    ],
                    ['if', ['and', ['!=', cur, 0], ['u>', 'end', cur]], [ret]],
                    [
                        'if',
                        ['!=', prev, head],
                        [
                            progn,
                            ['set!', 'left-sz', [load, i64, ['i64->ptr', prev], 8]],
                            ['if', ['u>', ['+', prev, 'left-sz'], h], [ret]]
                        ]
                    ],
                    [
                        'if',
                        ['==', 'end', cur],
                        [
                            progn,
                            ['set!', sz, ['+', sz, [load, i64, ['i64->ptr', cur], 8]]],
                            ['set!', cur, [load, i64, ['i64->ptr', cur], 0]]
                        ]
                    ],
                    [
                        'if',
                        ['and', ['!=', prev, head], ['==', ['+', prev, 'left-sz'], h]],
                        [
                            progn,
                            [store, i64, ['i64->ptr', h], 8, 0],
                            [store, i64, ['i64->ptr', prev], 8, ['+', 'left-sz', sz]],
                            [store, i64, ['i64->ptr', prev], 0, cur]
                        ],
                        [
                            progn,
                            [store, i64, ['i64->ptr', h], 8, sz],
                            [store, i64, ['i64->ptr', h], 0, cur],
                            [store, i64, ['i64->ptr', prev], 0, h]
                        ]
                    ],
                    [ret]
                ]
            ]
        ]
    ].

%% A minimal framed function context for generated code with np params and n GC slots.
xa_be_wasm_gen_fx(Np, N) ->
    _Th1 = #{},
    _Th2 = xa_be_wasm_mput("name", "__wasm_gen", _Th1),
    _Th3 = xa_be_wasm_mput("loc", #{}, _Th2),
    _Th4 = xa_be_wasm_mput("lvt", #{}, _Th3),
    _Th5 = xa_be_wasm_mput("ta", Np, _Th4),
    _Th6 = xa_be_wasm_mput("tb", al_wrap((Np + 1)), _Th5),
    _Th7 = xa_be_wasm_mput("tc", al_wrap((Np + 2)), _Th6),
    _Th8 = xa_be_wasm_mput("tf", al_wrap((Np + 3)), _Th7),
    _Th9 = xa_be_wasm_mput("tf2", al_wrap((Np + 4)), _Th8),
    _Th10 = xa_be_wasm_mput("tg", al_wrap((Np + 5)), _Th9),
    _Th11 = xa_be_wasm_mput("tg2", al_wrap((Np + 6)), _Th10),
    _Th12 = xa_be_wasm_mput("ti", al_wrap((Np + 7)), _Th11),
    _Th13 = xa_be_wasm_mput("ti2", al_wrap((Np + 8)), _Th12),
    _Th14 = xa_be_wasm_mput("tpc", al_wrap((Np + 9)), _Th13),
    _Th15 = xa_be_wasm_mput("tsb", al_wrap((Np + 10)), _Th14),
    _Th16 = xa_be_wasm_mput("tlow", al_wrap((Np + 11)), _Th15),
    _Th17 = xa_be_wasm_mput("tprev", al_wrap((Np + 12)), _Th16),
    _Th18 = xa_be_wasm_mput("slots", #{}, _Th17),
    _Th19 = xa_be_wasm_mput("K", N, _Th18),
    _Th20 = xa_be_wasm_mput("S", 0, _Th19),
    _Th21 = xa_be_wasm_mput("N", N, _Th20),
    _Th22 = xa_be_wasm_mput("R", 0, _Th21),
    _Th23 = xa_be_wasm_mput("framed", true, _Th22),
    xa_be_wasm_mput("res", nil, _Th23).

%% Local valtypes of a generated function context (the 13 standard temps).
xa_be_wasm_gen_locals() ->
    [126, 126, 126, 124, 124, 125, 125, 127, 127, 127, 127, 127, 126].

%% Push frame slot k's value.
xa_be_wasm_slot_get(K, Fx, Acc) ->
    xa_obj_wasm_mem(41, 3, al_wrap((8 * K)), xa_obj_wasm_local_get(maps:get("tsb", Fx, nil), Acc)).

%% Store the i64 produced by `push-rev` (a reversed fragment) into frame slot k.
xa_be_wasm_slot_put(K, PushRev, Fx, Acc) ->
    xa_obj_wasm_mem(
        55,
        3,
        al_wrap((8 * K)),
        xa_be_wasm_acc_append(PushRev, xa_obj_wasm_local_get(maps:get("tsb", Fx, nil), Acc))
    ).

%% Pre-intern every symbol, BigInt and string a quoted literal mentions (so startup init sees final tables).
xa_be_wasm_q_intern(Qv, Mc) ->
    case (Qv =:= nil orelse Qv =:= []) of
        true -> Mc;
        false -> case is_atom(Qv) of
            true -> case (string:lowercase(al_str(Qv)) =:= "t") of
                true -> Mc;
                false -> al_put(Mc, "cmod", al_cdr(xa_cmod_intern_sym(string:lowercase(al_str(Qv)), maps:get("cmod", Mc, nil))))
            end;
            false -> case (is_number(Qv) andalso (not is_float(Qv)) andalso (not al_truthy(xa_be_a64_fixnum_fits(Qv)))) of
                true -> al_put(Mc, "cmod", al_cdr(xa_cmod_intern_big(number_to_string(Qv), maps:get("cmod", Mc, nil))));
                false -> case (is_list(Qv) andalso Qv =/= []) of
                    true -> xa_be_wasm_q_intern_list(Qv, Mc);
                    false -> Mc
                end
            end
        end
    end.

%% Pre-intern each element of a quoted list spine (and its dotted tail).
xa_be_wasm_q_intern_list(Xs, Mc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Mc;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xa_be_wasm_q_intern_list(al_cdr(Xs), xa_be_wasm_q_intern(al_car(Xs), Mc));
            false -> xa_be_wasm_q_intern(Xs, Mc)
        end
    end.

%% Pre-intern all quotes of the cmod.
xa_be_wasm_q_intern_all(Quos, Mc) ->
    case (Quos =:= nil orelse Quos =:= []) of
        true -> Mc;
        false -> xa_be_wasm_q_intern_all(al_cdr(Quos), xa_be_wasm_q_intern(al_cdr(al_car(Quos)), Mc))
    end.

%% Schedule reversed list elements without consuming one shadow slot per spine node.
xa_be_wasm_q_pairs(Elems, D, Tasks) ->
    case (Elems =:= nil orelse Elems =:= []) of
        true -> Tasks;
        false ->
            xa_be_wasm_q_pairs(
                al_cdr(Elems),
                D,
                [[visit, al_wrap((D + 1)), al_car(Elems)] | al_cons([pair, D, nil], Tasks)]
            )
    end.

%% Schedule vector elements into consecutive, GC-visible shadow slots.
xa_be_wasm_q_vector(Rev, K, Tasks) ->
    case (Rev =:= nil orelse Rev =:= []) of
        true -> Tasks;
        false -> xa_be_wasm_q_vector(al_cdr(Rev), al_wrap((K - 1)), al_cons([visit, K, al_car(Rev)], Tasks))
    end.

%% Emit an atomic quote value; compound values are handled by the worklist.
xa_be_wasm_q_atom(Qv, Mc) ->
    case (Qv =:= nil orelse Qv =:= []) of
        true -> al_cons(xa_obj_wasm_i64_const(7, nil), Mc);
        false -> case is_list(Qv) of
            true -> xa_be_wasm_str_const(Qv, Mc, nil);
            false -> case is_atom(Qv) of
                true -> xa_be_wasm_sym_const(al_str(Qv), Mc, nil);
                false -> case is_float(Qv) of
                    true -> xa_be_wasm_static_f64_box(xa_be_a64_f64_to_bits(Qv), Mc, nil);
                    false -> case is_number(Qv) of
                        true -> xa_be_wasm_int_val(Qv, Mc, nil);
                        false -> error(("unsupported on wasm32: quoted literal " ++ format_sexp(Qv)))
                    end
                end
            end
        end
    end.

%% Construct quote objects in postorder, leaving every intermediate rooted across calls.
xa_be_wasm_q_work(Tasks, Fx, Mc, Acc) ->
    case (Tasks =:= nil orelse Tasks =:= []) of
        true -> al_cons(Acc, Mc);
        false ->
            Op = al_nth(0, al_car(Tasks)),
            D = al_nth(1, al_car(Tasks)),
            Rest = al_cdr(Tasks),
            Qv = al_nth(2, al_car(Tasks)),
            case (Op =:= pair) of
                true -> Call = begin
                    _Th1 = nil,
                    _Th2 = xa_be_wasm_slot_get(al_wrap((D + 1)), Fx, _Th1),
                    _Th3 = xa_be_wasm_slot_get(D, Fx, _Th2),
                    xa_obj_wasm_call(xa_be_wasm_fidx("rt_b_cons", Mc), _Th3)
                end,
                xa_be_wasm_q_work(Rest, Fx, Mc, xa_be_wasm_slot_put(D, Call, Fx, Acc));
                false -> case (Op =:= map) of
                    true -> Call_1 = xa_obj_wasm_call(
                        xa_be_wasm_fidx("rt_b_map_from_pairs", Mc),
                        xa_be_wasm_slot_get(al_wrap((D + 1)), Fx, nil)
                    ),
                    xa_be_wasm_q_work(Rest, Fx, Mc, xa_be_wasm_slot_put(D, Call_1, Fx, Acc));
                    false -> case (Op =:= vec) of
                        true -> Call_2 = begin
                            _Th1_1 = nil,
                            _Th2_1 = xa_obj_wasm_i64_const(Qv, _Th1_1),
                            _Th3_1 = xa_obj_wasm_local_get(maps:get("tsb", Fx, nil), _Th2_1),
                            _Th4 = xa_obj_wasm_i32_const(al_wrap((8 * al_wrap((D + 1)))), _Th3_1),
                            _Th5 = xa_obj_wasm_op(106, _Th4),
                            _Th6 = xa_obj_wasm_op(173, _Th5),
                            xa_obj_wasm_call(xa_be_wasm_fidx("rt_b_vec", Mc), _Th6)
                        end,
                        xa_be_wasm_q_work(Rest, Fx, Mc, xa_be_wasm_slot_put(D, Call_2, Fx, Acc));
                        false -> case (D >= maps:get("N", Fx, nil)) of
                            true -> error("unsupported on wasm32: quoted literal exceeds startup shadow slots");
                            false -> case ((is_list(Qv) andalso Qv =/= []) andalso (al_car(Qv) =:= '__xa_vec_lit')) of
                                true -> N = xa_list_len(al_cdr(Qv)),
                                case (al_wrap((D + N)) >= maps:get("N", Fx, nil)) of
                                    true -> error("unsupported on wasm32: quoted vector exceeds startup shadow slots");
                                    false ->
                                        xa_be_wasm_q_work(
                                            xa_be_wasm_q_vector(lists:reverse(al_cdr(Qv)), al_wrap((D + N)), al_cons([vec, D, N], Rest)),
                                            Fx,
                                            Mc,
                                            Acc
                                        )
                                end;
                                false -> case ((is_list(Qv) andalso Qv =/= []) andalso (al_car(Qv) =:= '__xa_map_lit')) of
                                    true -> xa_be_wasm_q_work(
                                        [[visit, al_wrap((D + 1)), al_cdr(Qv)] | al_cons([map, D, nil], Rest)],
                                        Fx,
                                        Mc,
                                        Acc
                                    );
                                    false -> case (is_list(Qv) andalso Qv =/= []) of
                                        true -> Sp = xa_qpair_split(Qv, nil),
                                        xa_be_wasm_q_work(
                                            al_cons([visit, D, al_cdr(Sp)], xa_be_wasm_q_pairs(lists:reverse(al_car(Sp)), D, Rest)),
                                            Fx,
                                            Mc,
                                            Acc
                                        );
                                        false -> R = xa_be_wasm_q_atom(Qv, Mc),
                                        xa_be_wasm_q_work(Rest, Fx, al_cdr(R), xa_be_wasm_slot_put(D, al_car(R), Fx, Acc))
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Build a quoted value into one slot, using higher slots as rooted scratch.
xa_be_wasm_qbuild(Qv, D, Fx, Mc, Acc) ->
    xa_be_wasm_q_work([[visit, D, Qv]], Fx, Mc, Acc).

%% Emit symbol interning for every module symbol (xsym_N = rt_intern_buf(xsymn_N, len)).
xa_be_wasm_init_syms(Symord, Mc, Acc) ->
    case (Symord =:= nil orelse Symord =:= []) of
        true -> Acc;
        false ->
            Ent = al_car(Symord),
            Cm = maps:get("cmod", Mc, nil),
            Slbl = xa_obj_sym("xsym_", al_car(Ent), Cm),
            Nlbl = xa_obj_sym("xsymn_", al_car(Ent), Cm),
            xa_be_wasm_init_syms(
                al_cdr(Symord),
                Mc,
                begin
                    _Th1 = Acc,
                    _Th2 = xa_be_wasm_addr32(Slbl, 0, _Th1),
                    _Th3 = xa_be_wasm_addr64(Nlbl, 0, _Th2),
                    _Th4 = xa_obj_wasm_i64_const(al_len(al_cdr(Ent)), _Th3),
                    _Th5 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_intern_buf", Mc), _Th4),
                    xa_obj_wasm_mem(55, 3, 0, _Th5)
                end
            )
    end.

%% Emit BigInt literal parsing (xbig_N = rt_cstr_to_num(xbign_N, len)).
xa_be_wasm_init_bigs(Bigord, Mc, Acc) ->
    case (Bigord =:= nil orelse Bigord =:= []) of
        true -> Acc;
        false ->
            Ent = al_car(Bigord),
            Cm = maps:get("cmod", Mc, nil),
            Blbl = xa_obj_sym("xbig_", al_car(Ent), Cm),
            Nlbl = xa_obj_sym("xbign_", al_car(Ent), Cm),
            xa_be_wasm_init_bigs(
                al_cdr(Bigord),
                Mc,
                begin
                    _Th1 = Acc,
                    _Th2 = xa_be_wasm_addr32(Blbl, 0, _Th1),
                    _Th3 = xa_be_wasm_addr64(Nlbl, 0, _Th2),
                    _Th4 = xa_obj_wasm_i64_const(al_len(al_cdr(Ent)), _Th3),
                    _Th5 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_cstr_to_num", Mc), _Th4),
                    xa_obj_wasm_mem(55, 3, 0, _Th5)
                end
            )
    end.

%% Emit construction of every quoted aggregate into its xq_N slot.
xa_be_wasm_init_quotes(Quos, Fx, Mc, Acc) ->
    case (Quos =:= nil orelse Quos =:= []) of
        true -> al_cons(Acc, Mc);
        false ->
            Ent = al_car(Quos),
            R = xa_be_wasm_qbuild(al_cdr(Ent), 0, Fx, Mc, Acc),
            Lbl = xa_obj_sym("xq_", al_car(Ent), maps:get("cmod", al_cdr(R), nil)),
            A1 = begin
                _Th1 = al_car(R),
                _Th2 = xa_be_wasm_addr32(Lbl, 0, _Th1),
                _Th3 = xa_be_wasm_slot_get(0, Fx, _Th2),
                xa_obj_wasm_mem(55, 3, 0, _Th3)
            end,
            xa_be_wasm_init_quotes(al_cdr(Quos), Fx, al_cdr(R), A1)
    end.

%% Generate xa_init_program: symbols, BigInts, quotes, then top-level forms. Returns (record . mc).
xa_be_wasm_gen_init_program(TopFn, Mc0) ->
    Mc = xa_be_wasm_q_intern_all(xa_cmod_xcmquos(maps:get("cmod", Mc0, nil)), Mc0),
    Cm = maps:get("cmod", Mc, nil),
    Fx = xa_be_wasm_gen_fx(0, 256),
    A0 = xa_be_wasm_pro(Fx, Mc, nil),
    A1 = xa_be_wasm_init_syms(lists:reverse(xa_cmod_xcmsymord(Cm)), Mc, A0),
    A2 = xa_be_wasm_init_bigs(lists:reverse(xa_cmod_xcmbigord(Cm)), Mc, A1),
    R3 = xa_be_wasm_init_quotes(lists:reverse(xa_cmod_xcmquos(Cm)), Fx, Mc, A2),
    Mc3 = al_cdr(R3),
    HasTop = ((not al_null(xa_cmod_xcmtops(maps:get("cmod", Mc3, nil)))) andalso
        (not al_null(xa_be_wasm_fn_info(TopFn, Mc3)))),
    A4 = case al_truthy(HasTop) of
        true ->
            A = xa_obj_wasm_call(xa_be_wasm_fidx(TopFn, Mc3), al_car(R3)),
            case al_null(xa_be_wasm_info_rvt(xa_be_wasm_fn_info(TopFn, Mc3))) of
                true -> A;
                false -> xa_obj_wasm_drop(A)
            end;
        false -> al_car(R3)
    end,
    A5 = xa_be_wasm_epi(Fx, A4),
    al_cons(["xa_init_program", nil, nil, xa_be_wasm_gen_locals(), A5], Mc3).

%% Generate the one-time runtime initializer (TC, shadow stack, heap via rt_init_main_tc with the --gc-size nursery
%% recorded in mc, program init).
xa_be_wasm_gen_rt_init(Mc) ->
    Tc = xa_be_wasm_tc_base(),
    A = begin
        _Th1 = nil,
        _Th2 = xa_obj_wasm_global_get(xa_be_wasm_g_inited(), _Th1),
        _Th3 = xa_obj_wasm_i32_const(2, _Th2),
        _Th4 = xa_obj_wasm_op(70, _Th3),
        _Th5 = xa_obj_wasm_if(64, _Th4),
        _Th6 = xa_obj_wasm_return(_Th5),
        _Th7 = xa_obj_wasm_end(_Th6),
        _Th8 = xa_obj_wasm_global_get(xa_be_wasm_g_inited(), _Th7),
        _Th9 = xa_obj_wasm_if(64, _Th8),
        _Th10 = xa_obj_wasm_throw(xa_be_wasm_exit_tag(), _Th9),
        _Th11 = xa_obj_wasm_end(_Th10),
        _Th12 = xa_obj_wasm_i32_const(1, _Th11),
        _Th13 = xa_obj_wasm_global_set(xa_be_wasm_g_inited(), _Th12),
        _Th14 = xa_obj_wasm_try(64, _Th13),
        _Th15 = xa_obj_wasm_i32_const(Tc, _Th14),
        _Th16 = xa_obj_wasm_i64_const(Tc, _Th15),
        _Th17 = xa_obj_wasm_mem(55, 3, 0, _Th16),
        _Th18 = xa_obj_wasm_i32_const((Tc + 504), _Th17),
        _Th19 = xa_obj_wasm_i64_const(266240, _Th18),
        _Th20 = xa_obj_wasm_mem(55, 3, 0, _Th19),
        _Th21 = xa_be_wasm_addr32("rt_wasm_mm_brk", 0, _Th20),
        _Th22 = xa_be_wasm_addr64("rt_wasm_mmap_base", 0, _Th21),
        _Th23 = xa_obj_wasm_mem(55, 3, 0, _Th22),
        _Th24 = xa_be_wasm_addr32("rt_wasm_ffi_extent", 0, _Th23),
        _Th25 = xa_be_wasm_addr64("rt_wasm_ffi_base", 0, _Th24),
        _Th26 = xa_obj_wasm_mem(55, 3, 0, _Th25),
        _Th27 = xa_be_wasm_addr32("rt_wasm_ffi_base", 0, _Th26),
        _Th28 = xa_be_wasm_addr64("rt_wasm_ffi_limit", 0, _Th27),
        _Th29 = xa_obj_wasm_mem(55, 3, 8, _Th28),
        _Th30 = xa_be_wasm_addr32("rt_wasm_ffi_free_head", 0, _Th29),
        _Th31 = xa_be_wasm_addr64("rt_wasm_ffi_base", 16, _Th30),
        _Th32 = xa_obj_wasm_mem(55, 3, 0, _Th31),
        _Th33 = xa_be_wasm_addr32("rt_wasm_ffi_base", 16, _Th32),
        _Th34 = xa_obj_wasm_i64_const((xa_be_wasm_ffi_size() - 16), _Th33),
        _Th35 = xa_obj_wasm_mem(55, 3, 8, _Th34),
        _Th36 = xa_obj_wasm_i64_const(xa_be_wasm_shadow_hi(), _Th35),
        _Th37 = xa_obj_wasm_global_set(xa_be_wasm_g_ssp(), _Th36),
        _Th38 = xa_obj_wasm_i64_const(0, _Th37),
        _Th39 = xa_obj_wasm_global_set(xa_be_wasm_g_fp(), _Th38),
        _Th40 = xa_obj_wasm_i64_const(0, _Th39),
        _Th41 = xa_obj_wasm_i64_const(0, _Th40),
        _Th42 = xa_obj_wasm_i64_const(xa_be_wasm_mg(Mc, "nursery"), _Th41),
        _Th43 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_init_main_tc", Mc), _Th42),
        _Th44 = xa_obj_wasm_call(xa_be_wasm_fidx("xa_init_program", Mc), _Th43),
        _Th45 = xa_obj_wasm_i32_const(2, _Th44),
        _Th46 = xa_obj_wasm_global_set(xa_be_wasm_g_inited(), _Th45),
        _Th47 = xa_obj_wasm_catch_all(_Th46),
        _Th48 = xa_obj_wasm_i32_const(-1, _Th47),
        _Th49 = xa_obj_wasm_global_set(xa_be_wasm_g_inited(), _Th48),
        _Th50 = xa_obj_wasm_rethrow(0, _Th49),
        xa_obj_wasm_end(_Th50)
    end,
    ["__wasm_rt_init", nil, nil, nil, A].

%% Enter wasm from the host: when the in-wasm flag is still set, an uncatchable trap killed the previous activation, so
%% rt_wasm_reset_state recovers its shadow stack, arenas and FFI buffers first; then mark wasm code as running.
xa_be_wasm_enter(Mc, Acc) ->
    _Th1 = Acc,
    _Th2 = xa_obj_wasm_global_get(xa_be_wasm_g_act(), _Th1),
    _Th3 = xa_obj_wasm_if(64, _Th2),
    _Th4 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_wasm_reset_state", Mc), _Th3),
    _Th5 = xa_obj_wasm_end(_Th4),
    _Th6 = xa_obj_wasm_i32_const(1, _Th5),
    xa_obj_wasm_global_set(xa_be_wasm_g_act(), _Th6).

%% Leave wasm for the host: clear the in-wasm flag.
xa_be_wasm_leave(Acc) ->
    xa_obj_wasm_global_set(xa_be_wasm_g_act(), xa_obj_wasm_i32_const(0, Acc)).

%% Save the activation state into six i64 locals from sv: $ssp, $fp, the with-arena depth, the FFI cleanup list head,
%% the c-str scratch top and the host import record ($imp_rec).
xa_be_wasm_save_state(Sv, Acc) ->
    _Th1 = Acc,
    _Th2 = xa_obj_wasm_global_get(xa_be_wasm_g_ssp(), _Th1),
    _Th3 = xa_obj_wasm_local_set(Sv, _Th2),
    _Th4 = xa_obj_wasm_global_get(xa_be_wasm_g_fp(), _Th3),
    _Th5 = xa_obj_wasm_local_set(al_wrap((Sv + 1)), _Th4),
    _Th6 = xa_obj_wasm_i32_const(xa_be_wasm_tc_arena_depth(), _Th5),
    _Th7 = xa_obj_wasm_mem(41, 3, 0, _Th6),
    _Th8 = xa_obj_wasm_local_set(al_wrap((Sv + 2)), _Th7),
    _Th9 = xa_obj_wasm_i32_const(xa_be_wasm_tc_ffi_top(), _Th8),
    _Th10 = xa_obj_wasm_mem(41, 3, 0, _Th9),
    _Th11 = xa_obj_wasm_local_set(al_wrap((Sv + 3)), _Th10),
    _Th12 = xa_obj_wasm_i32_const(xa_be_wasm_tc_cstr_top(), _Th11),
    _Th13 = xa_obj_wasm_mem(41, 3, 0, _Th12),
    _Th14 = xa_obj_wasm_local_set(al_wrap((Sv + 4)), _Th13),
    _Th15 = xa_obj_wasm_global_get(xa_be_wasm_g_imp_rec(), _Th14),
    xa_obj_wasm_local_set(al_wrap((Sv + 5)), _Th15).

%% Restore the state xa-be-wasm-save-state stored at sv (stack-neutral, so a pending result stays on the stack).
xa_be_wasm_restore_state(Sv, Mc, Acc) ->
    _Th1 = Acc,
    _Th2 = xa_obj_wasm_local_get(Sv, _Th1),
    _Th3 = xa_obj_wasm_local_get(al_wrap((Sv + 1)), _Th2),
    _Th4 = xa_obj_wasm_local_get(al_wrap((Sv + 2)), _Th3),
    _Th5 = xa_obj_wasm_local_get(al_wrap((Sv + 3)), _Th4),
    _Th6 = xa_obj_wasm_local_get(al_wrap((Sv + 4)), _Th5),
    _Th7 = xa_obj_wasm_local_get(al_wrap((Sv + 5)), _Th6),
    xa_obj_wasm_call(xa_be_wasm_fidx("rt_wasm_restore_state", Mc), _Th7).

%% Wasm valtypes of the six saved-state locals of an export-c wrapper or the entry point.
xa_be_wasm_state_locals() ->
    [126, 126, 126, 126, 126, 126].

%% Generate the standalone entry: init + entry function, exit code from a fixnum result, exit-tag catch. Like an
%% export-c wrapper it follows the activation protocol, so exports called later start from clean state even after
%% the program exited through the exit tag, a host exception (catch_all) or an uncatchable trap.
xa_be_wasm_gen_main(Entry, Mc) ->
    Scr = xa_be_wasm_scratch(),
    Wasi = maps:get("wasi", Mc, nil),
    Sv = case al_truthy(Wasi) of
        true -> 2;
        false -> 1
    end,
    Einfo = case (Entry =:= nil orelse Entry =:= []) of
        true -> nil;
        false -> xa_be_wasm_fn_info(Entry, Mc)
    end,
    _ = case ((is_list(Einfo) andalso Einfo =/= []) andalso al_pairp(al_nth(1, Einfo))) of
        true -> error(("unsupported on wasm32: entry function requires arguments: " ++ Entry));
        false -> true
    end,
    CallEntry = case (Einfo =:= nil orelse Einfo =:= []) of
        true -> xa_obj_wasm_i64_const(7, nil);
        false -> case al_null(xa_be_wasm_info_rvt(Einfo)) of
            true -> xa_obj_wasm_i64_const(7, xa_obj_wasm_call(al_nth(0, Einfo), nil));
            false -> xa_be_wasm_conv(xa_be_wasm_info_rvt(Einfo), 126, xa_obj_wasm_call(al_nth(0, Einfo), nil))
        end
    end,
    A0 = begin
        _Th1 = nil,
        _Th2 = xa_be_wasm_enter(Mc, _Th1),
        _Th3 = xa_be_wasm_save_state(Sv, _Th2),
        _Th4 = xa_obj_wasm_try(127, _Th3),
        _Th5 = xa_obj_wasm_call(xa_be_wasm_fidx("__wasm_rt_init", Mc), _Th4),
        _Th6 = xa_be_wasm_acc_append(CallEntry, _Th5),
        _Th7 = xa_obj_wasm_local_tee(0, _Th6),
        _Th8 = xa_obj_wasm_i64_const(7, _Th7),
        _Th9 = xa_obj_wasm_op(131, _Th8),
        _Th10 = xa_obj_wasm_op(80, _Th9),
        _Th11 = xa_obj_wasm_if(127, _Th10),
        _Th12 = xa_obj_wasm_local_get(0, _Th11),
        _Th13 = xa_obj_wasm_i64_const(3, _Th12),
        _Th14 = xa_obj_wasm_op(135, _Th13),
        _Th15 = xa_obj_wasm_op(167, _Th14),
        _Th16 = xa_obj_wasm_else(_Th15),
        _Th17 = xa_obj_wasm_i32_const(0, _Th16),
        _Th18 = xa_obj_wasm_end(_Th17),
        _Th19 = xa_obj_wasm_catch(xa_be_wasm_exit_tag(), _Th18),
        _Th20 = xa_obj_wasm_i32_const((Scr + 8), _Th19),
        _Th21 = xa_obj_wasm_mem(40, 2, 0, _Th20),
        _Th22 = xa_obj_wasm_catch_all(_Th21),
        _Th23 = xa_be_wasm_restore_state(Sv, Mc, _Th22),
        _Th24 = xa_be_wasm_leave(_Th23),
        _Th25 = xa_obj_wasm_rethrow(0, _Th24),
        _Th26 = xa_obj_wasm_end(_Th25),
        _Th27 = xa_be_wasm_restore_state(Sv, Mc, _Th26),
        xa_be_wasm_leave(_Th27)
    end,
    case al_truthy(Wasi) of
        true ->
            [
                "_start",
                nil,
                nil,
                xa_append_fast([126, 127], xa_be_wasm_state_locals()),
                begin
                    _Th1_1 = A0,
                    _Th2_1 = xa_obj_wasm_local_tee(1, _Th1_1),
                    _Th3_1 = xa_obj_wasm_if(64, _Th2_1),
                    _Th4_1 = xa_obj_wasm_local_get(1, _Th3_1),
                    _Th5_1 = xa_obj_wasm_call(xa_be_wasm_fidx("wasi_proc_exit", Mc), _Th4_1),
                    xa_obj_wasm_end(_Th5_1)
                end
            ];
        false -> ["main", nil, [127], al_cons(126, xa_be_wasm_state_locals()), A0]
    end.

%% Runtime routine converting an FFI parameter of type ty (wasm valtype already on stack) into a val; a bool keeps only
%% its C ABI low byte (as the native movzbq / ldrb loads do), so dirty upper bits never read as true.
xa_be_wasm_ffi_in(Ty, Mc, Acc) ->
    S = al_str(Ty),
    case ((S =:= "i64") orelse (S =:= "int")) of
        true -> xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_i64_to_val", Mc), Acc);
        false -> case (S =:= "u64") of
            true -> xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_u64_to_val", Mc), Acc);
            false -> case (S =:= "i32") of
                true -> xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_i64_to_val", Mc), al_cons(172, Acc));
                false -> case ((S =:= "u32") orelse (S =:= "c-ptr")) of
                    true -> xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_u64_to_val", Mc), al_cons(173, Acc));
                    false -> case (S =:= "bool") of
                        true -> _Th1 = Acc,
                        _Th2 = xa_obj_wasm_i32_const(255, _Th1),
                        _Th3 = al_cons(113, _Th2),
                        _Th4 = al_cons(173, _Th3),
                        xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_bool_to_val", Mc), _Th4);
                        false -> case (S =:= "f64") of
                            true -> xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_box_f64", Mc), Acc);
                            false -> case (S =:= "f32") of
                                true -> xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_box_f64", Mc), al_cons(187, Acc));
                                false -> case (S =:= "c-str") of
                                    true -> xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_cstr_to_val", Mc), al_cons(173, Acc));
                                    false -> error(("unsupported on wasm32: export-c parameter type " ++ S))
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Convert the val on the stack to an FFI result of type ty (wasm valtype), or drop for void.
xa_be_wasm_ffi_out(Ty, Mc, Acc) ->
    S = al_str(Ty),
    case ((S =:= "i64") orelse (S =:= "int")) of
        true -> xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_val_to_i64", Mc), Acc);
        false -> case (S =:= "u64") of
            true -> xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_val_to_u64", Mc), Acc);
            false -> case (S =:= "i32") of
                true -> al_cons(167, xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_val_to_i32", Mc), Acc));
                false -> case (S =:= "u32") of
                    true -> al_cons(167, xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_val_to_u32", Mc), Acc));
                    false -> case (S =:= "c-ptr") of
                        true -> al_cons(167, xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_val_to_u32", Mc), Acc));
                        false -> case (S =:= "bool") of
                            true -> al_cons(167, xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_val_to_bool", Mc), Acc));
                            false -> case (S =:= "f64") of
                                true -> xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_val_to_f64", Mc), Acc);
                                false -> case (S =:= "f32") of
                                    true -> xa_obj_wasm_call(xa_be_wasm_fidx("rt_ffi_val_to_f32", Mc), Acc);
                                    false -> case (S =:= "void") of
                                        true -> xa_obj_wasm_drop(Acc);
                                        false -> case (S =:= "c-str") of
                                            true -> error("unsupported on wasm32: export-c returning c-str (moving-heap pointers never cross wasm exports)");
                                            false -> error(("unsupported on wasm32: export-c result type " ++ S))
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

%% Zero/sentinel value of an FFI result valtype for error returns.
xa_be_wasm_ffi_zero(Ty, Acc) ->
    Vt = xa_be_wasm_ffi_vt(Ty),
    S = al_str(Ty),
    case (S =:= "void") of
        true -> Acc;
        false -> case (Vt =:= 126) of
            true -> xa_obj_wasm_i64_const(0, Acc);
            false -> case (Vt =:= 124) of
                true -> xa_obj_wasm_f64_const_bits(0, Acc);
                false -> case (Vt =:= 125) of
                    true -> xa_obj_wasm_f32_const_bits(0, Acc);
                    false -> xa_obj_wasm_i32_const(0, Acc)
                end
            end
        end
    end.

%% Convert each export parameter into a val stored in frame slot i.
xa_be_wasm_exp_params(Ps, I, Fx, Mc, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Acc;
        false ->
            xa_be_wasm_exp_params(
                al_cdr(Ps),
                al_wrap((I + 1)),
                Fx,
                Mc,
                xa_be_wasm_slot_put(
                    I,
                    xa_be_wasm_ffi_in(al_cdr(al_car(Ps)), Mc, xa_obj_wasm_local_get(I, nil)),
                    Fx,
                    Acc
                )
            )
    end.

%% Push frame slots 0..n-1.
xa_be_wasm_push_slots(I, N, Fx, Acc) ->
    case (I >= N) of
        true -> Acc;
        false -> xa_be_wasm_push_slots(al_wrap((I + 1)), N, Fx, xa_be_wasm_slot_get(I, Fx, Acc))
    end.

%% Generate one export-c wrapper: recover from a trapped previous activation, init, marshal params into GC slots, call,
%% marshal the result. Every exit (return, the exit tag of an Alien error, or a host exception through catch_all)
%% restores the entry shadow stack, arena depth, FFI cleanup list and c-str scratch top, so a failed call leaks nothing.
xa_be_wasm_gen_export(D, Mc) ->
    Csym = xa_ffi_exp_c_sym(D),
    Afn = xa_ffi_exp_alien_fn(D),
    Ps = xa_ffi_exp_params(D),
    Ret = xa_ffi_exp_ret(D),
    Np = xa_list_len(Ps),
    Pvts = xa_be_wasm_ffi_pvts(Ps, nil),
    Rvt = case (al_str(Ret) =:= "void") of
        true -> nil;
        false -> xa_be_wasm_ffi_vt(Ret)
    end,
    Info = xa_be_wasm_fn_info(Afn, Mc),
    _ = case (Info =:= nil orelse Info =:= []) of
        true -> error(("xa-be-wasm: export-c target not found: " ++ al_str(Afn)));
        false -> true
    end,
    Fx = xa_be_wasm_gen_fx(
        Np,
        case (Np > 0) of
            true -> Np;
            false -> 1
        end
    ),
    Sv = al_wrap((Np + 13)),
    Bt = case (Rvt =:= nil orelse Rvt =:= []) of
        true -> 64;
        false -> Rvt
    end,
    Call = begin
        A = xa_obj_wasm_call(al_nth(0, Info), xa_be_wasm_push_slots(0, Np, Fx, nil)),
        case al_null(xa_be_wasm_info_rvt(Info)) of
            true -> xa_obj_wasm_i64_const(7, A);
            false -> xa_be_wasm_conv(xa_be_wasm_info_rvt(Info), 126, A)
        end
    end,
    A0 = begin
        _Th1 = nil,
        _Th2 = xa_be_wasm_enter(Mc, _Th1),
        _Th3 = xa_be_wasm_save_state(Sv, _Th2),
        _Th4 = xa_obj_wasm_try(Bt, _Th3),
        _Th5 = xa_obj_wasm_call(xa_be_wasm_fidx("__wasm_rt_init", Mc), _Th4),
        _Th6 = xa_obj_wasm_i32_const((xa_be_wasm_scratch() + 24), _Th5),
        _Th7 = xa_obj_wasm_i32_const(0, _Th6),
        _Th8 = xa_obj_wasm_mem(54, 2, 0, _Th7),
        _Th9 = xa_obj_wasm_i32_const(xa_be_wasm_lasterr(), _Th8),
        _Th10 = xa_obj_wasm_i32_const(0, _Th9),
        _Th11 = xa_obj_wasm_mem(58, 0, 0, _Th10),
        _Th12 = xa_be_wasm_pro(Fx, Mc, _Th11),
        _Th13 = xa_be_wasm_exp_params(Ps, 0, Fx, Mc, _Th12),
        _Th14 = xa_be_wasm_acc_append(Call, _Th13),
        _Th15 = xa_be_wasm_ffi_out(Ret, Mc, _Th14),
        _Th16 = xa_obj_wasm_catch(xa_be_wasm_exit_tag(), _Th15),
        _Th17 = xa_be_wasm_ffi_zero(Ret, _Th16),
        _Th18 = xa_obj_wasm_catch_all(_Th17),
        _Th19 = xa_be_wasm_restore_state(Sv, Mc, _Th18),
        _Th20 = xa_be_wasm_leave(_Th19),
        _Th21 = xa_obj_wasm_rethrow(0, _Th20),
        _Th22 = xa_obj_wasm_end(_Th21),
        _Th23 = xa_be_wasm_restore_state(Sv, Mc, _Th22),
        xa_be_wasm_leave(_Th23)
    end,
    [
        Csym,
        Pvts,
        case (Rvt =:= nil orelse Rvt =:= []) of
            true -> nil;
            false -> [Rvt]
        end,
        xa_append_fast(xa_be_wasm_gen_locals(), xa_be_wasm_state_locals()),
        A0
    ].

%% Wasm valtypes of FFI parameters.
xa_be_wasm_ffi_pvts(Ps, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_be_wasm_ffi_pvts(al_cdr(Ps), al_cons(xa_be_wasm_ffi_vt(al_cdr(al_car(Ps))), Acc))
    end.

%% Wrap a host helper body under the activation protocol of export-c wrappers: recover a trapped previous activation,
%% save the state into the six locals from sv, run the reversed fragment body (leaving a bt-typed value) inside try,
%% yield the reversed fragment dflt on the exit tag, and restore the state on every exit.
xa_be_wasm_helper_guard(Sv, Bt, Body, Dflt, Mc) ->
    _Th1 = nil,
    _Th2 = xa_be_wasm_enter(Mc, _Th1),
    _Th3 = xa_be_wasm_save_state(Sv, _Th2),
    _Th4 = xa_obj_wasm_try(Bt, _Th3),
    _Th5 = xa_be_wasm_acc_append(Body, _Th4),
    _Th6 = xa_obj_wasm_catch(xa_be_wasm_exit_tag(), _Th5),
    _Th7 = xa_be_wasm_acc_append(Dflt, _Th6),
    _Th8 = xa_obj_wasm_catch_all(_Th7),
    _Th9 = xa_be_wasm_restore_state(Sv, Mc, _Th8),
    _Th10 = xa_be_wasm_leave(_Th9),
    _Th11 = xa_obj_wasm_rethrow(0, _Th10),
    _Th12 = xa_obj_wasm_end(_Th11),
    _Th13 = xa_be_wasm_restore_state(Sv, Mc, _Th12),
    xa_be_wasm_leave(_Th13).

%% Generate the host helper exports (allocator, prefixed lifecycle, last error, output capture, exit code, and the
%% alien_wasm_reset recovery call). The helpers that run wasm code follow the export-c activation protocol.
xa_be_wasm_gen_helpers(Mc, LibPfx) ->
    Scr = xa_be_wasm_scratch(),
    Init = xa_be_wasm_fidx("__wasm_rt_init", Mc),
    Pfx = case is_list(LibPfx) of
        true -> LibPfx;
        false -> ""
    end,
    [
        [
            "alien_wasm_alloc",
            [127],
            [127],
            xa_be_wasm_state_locals(),
            xa_be_wasm_helper_guard(
                1,
                127,
                begin
                    _Th1 = nil,
                    _Th2 = xa_obj_wasm_call(Init, _Th1),
                    _Th3 = xa_obj_wasm_local_get(0, _Th2),
                    _Th4 = xa_obj_wasm_op(173, _Th3),
                    _Th5 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_wasm_ffi_alloc", Mc), _Th4),
                    xa_obj_wasm_op(167, _Th5)
                end,
                xa_obj_wasm_i32_const(0, nil),
                Mc
            )
        ],
        [
            "alien_wasm_free",
            [127, 127],
            nil,
            xa_be_wasm_state_locals(),
            xa_be_wasm_helper_guard(
                2,
                64,
                begin
                    _Th1_1 = nil,
                    _Th2_1 = xa_obj_wasm_call(Init, _Th1_1),
                    _Th3_1 = xa_obj_wasm_local_get(0, _Th2_1),
                    _Th4_1 = xa_obj_wasm_op(173, _Th3_1),
                    _Th5_1 = xa_obj_wasm_local_get(1, _Th4_1),
                    _Th6 = xa_obj_wasm_op(173, _Th5_1),
                    xa_obj_wasm_call(xa_be_wasm_fidx("rt_wasm_ffi_free", Mc), _Th6)
                end,
                nil,
                Mc
            )
        ],
        [
            "alien_wasm_reset",
            nil,
            nil,
            nil,
            begin
                _Th1_2 = nil,
                _Th2_2 = xa_obj_wasm_i64_const(0, _Th1_2),
                _Th3_2 = xa_obj_wasm_global_set(xa_be_wasm_g_imp_rec(), _Th2_2),
                xa_obj_wasm_call(xa_be_wasm_fidx("rt_wasm_reset_state", Mc), _Th3_2)
            end
        ],
        [(Pfx ++ "alien_abi_version"), nil, [127], nil, xa_obj_wasm_i32_const(1, nil)],
        [
            (Pfx ++ "alien_last_error"),
            nil,
            [127],
            nil,
            begin
                _Th1_3 = nil,
                _Th2_3 = xa_obj_wasm_i32_const(xa_be_wasm_lasterr(), _Th1_3),
                _Th3_3 = xa_obj_wasm_mem(45, 0, 0, _Th2_3),
                _Th4_2 = xa_obj_wasm_if(127, _Th3_3),
                _Th5_2 = xa_obj_wasm_i32_const(xa_be_wasm_lasterr(), _Th4_2),
                _Th6_1 = xa_obj_wasm_else(_Th5_2),
                _Th7 = xa_obj_wasm_i32_const(0, _Th6_1),
                xa_obj_wasm_end(_Th7)
            end
        ],
        [
            "alien_wasm_gc_stress",
            [127],
            nil,
            nil,
            xa_obj_wasm_global_set(xa_be_wasm_g_gc_stress(), xa_obj_wasm_local_get(0, nil))
        ],
        [
            "alien_wasm_gc_stress_count",
            nil,
            [126],
            nil,
            xa_obj_wasm_global_get(xa_be_wasm_g_gc_stress_count(), nil)
        ],
        ["alien_out_ptr", nil, [127], nil, xa_obj_wasm_i32_const(xa_be_wasm_outbuf(), nil)],
        ["alien_out_len", nil, [127], nil, xa_obj_wasm_mem(40, 2, 0, xa_obj_wasm_i32_const(Scr, nil))],
        [
            "alien_out_reset",
            nil,
            nil,
            nil,
            begin
                _Th1_4 = nil,
                _Th2_4 = xa_obj_wasm_i32_const(Scr, _Th1_4),
                _Th3_4 = xa_obj_wasm_i32_const(0, _Th2_4),
                xa_obj_wasm_mem(54, 2, 0, _Th3_4)
            end
        ],
        [
            "alien_exit_code",
            nil,
            [127],
            nil,
            xa_obj_wasm_mem(40, 2, 0, xa_obj_wasm_i32_const((Scr + 8), nil))
        ],
        [
            (Pfx ++ "alien_lib_init"),
            nil,
            [127],
            xa_be_wasm_state_locals(),
            xa_be_wasm_helper_guard(
                0,
                127,
                begin
                    _Th1_5 = nil,
                    _Th2_5 = xa_obj_wasm_call(Init, _Th1_5),
                    xa_obj_wasm_i32_const(0, _Th2_5)
                end,
                xa_obj_wasm_i32_const(-1, nil),
                Mc
            )
        ],
        [(Pfx ++ "alien_lib_thread_detach"), nil, [127], nil, xa_obj_wasm_i32_const(0, nil)],
        [(Pfx ++ "alien_lib_shutdown"), nil, [127], nil, xa_obj_wasm_i32_const(0, nil)]
    ].

%% Pass 1: assign addresses to every data label (quad 8, ascii len, zero-bytes n, align8/16).
xa_be_wasm_data_pass1(Ins, Pos, Amap) ->
    case (Ins =:= nil orelse Ins =:= []) of
        true -> al_cons(Pos, Amap);
        false ->
            X = al_car(Ins),
            Op = al_car(X),
            case (Op =:= 0) of
                true -> xa_be_wasm_data_pass1(al_cdr(Ins), Pos, al_put(Amap, al_nth(1, X), Pos));
                false -> case ((Op =:= 46) orelse (Op =:= 47)) of
                    true -> xa_be_wasm_data_pass1(al_cdr(Ins), al_wrap((Pos + 8)), Amap);
                    false -> case (Op =:= 48) of
                        true -> xa_be_wasm_data_pass1(al_cdr(Ins), al_wrap((Pos + al_len(al_nth(1, X)))), Amap);
                        false -> case (Op =:= 49) of
                            true -> xa_be_wasm_data_pass1(al_cdr(Ins), al_wrap((Pos + al_nth(1, X))), Amap);
                            false -> case (Op =:= 50) of
                                true -> xa_be_wasm_data_pass1(al_cdr(Ins), xa_be_wasm_align(Pos, 8), Amap);
                                false -> case (Op =:= 51) of
                                    true -> xa_be_wasm_data_pass1(al_cdr(Ins), xa_be_wasm_align(Pos, 16), Amap);
                                    false -> error(("xa-be-wasm: unsupported data IR op " ++ al_str(Op)))
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Pass 2: emit data bytes (reversed) resolving quad-labels to addresses or closure-thunk table slots.
xa_be_wasm_data_pass2(Ins, Pos, Amap, Mc, Acc) ->
    case (Ins =:= nil orelse Ins =:= []) of
        true -> al_cons(Acc, Mc);
        false ->
            X = al_car(Ins),
            Op = al_car(X),
            case (Op =:= 0) of
                true -> xa_be_wasm_data_pass2(al_cdr(Ins), Pos, Amap, Mc, Acc);
                false -> case (Op =:= 46) of
                    true -> xa_be_wasm_data_pass2(
                        al_cdr(Ins),
                        al_wrap((Pos + 8)),
                        Amap,
                        Mc,
                        xa_obj_wasm_le(al_mod(al_nth(1, X), 18446744073709551616), 8, Acc)
                    );
                    false -> case (Op =:= 47) of
                        true -> Lbl = al_nth(1, X),
                        Fnm = xa_be_wasm_code_lbl_name(Lbl, Mc),
                        case (not (Fnm =:= nil orelse Fnm =:= [])) of
                            true ->
                                Sr = xa_be_wasm_thunk_slot(Fnm, Mc),
                                xa_be_wasm_data_pass2(
                                    al_cdr(Ins),
                                    al_wrap((Pos + 8)),
                                    Amap,
                                    al_cdr(Sr),
                                    xa_obj_wasm_le(al_car(Sr), 8, Acc)
                                );
                            false ->
                                A = maps:get(Lbl, Amap, nil),
                                case (A =:= nil orelse A =:= []) of
                                    true -> error(("xa-be-wasm: unresolved data label " ++ al_str(Lbl)));
                                    false -> xa_be_wasm_data_pass2(al_cdr(Ins), al_wrap((Pos + 8)), Amap, Mc, xa_obj_wasm_le(A, 8, Acc))
                                end
                        end;
                        false -> case (Op =:= 48) of
                            true -> xa_be_wasm_data_pass2(
                                al_cdr(Ins),
                                al_wrap((Pos + al_len(al_nth(1, X)))),
                                Amap,
                                Mc,
                                xa_obj_wasm_str_bytes(al_nth(1, X), 0, al_len(al_nth(1, X)), Acc)
                            );
                            false -> case (Op =:= 49) of
                                true -> xa_be_wasm_data_pass2(
                                    al_cdr(Ins),
                                    al_wrap((Pos + al_nth(1, X))),
                                    Amap,
                                    Mc,
                                    xa_be_wasm_repeat(0, al_nth(1, X), Acc)
                                );
                                false -> case (Op =:= 50) of
                                    true -> Np = xa_be_wasm_align(Pos, 8),
                                    xa_be_wasm_data_pass2(al_cdr(Ins), Np, Amap, Mc, xa_be_wasm_repeat(0, al_wrap((Np - Pos)), Acc));
                                    false -> case (Op =:= 51) of
                                        true -> Np_1 = xa_be_wasm_align(Pos, 16),
                                        xa_be_wasm_data_pass2(al_cdr(Ins), Np_1, Amap, Mc, xa_be_wasm_repeat(0, al_wrap((Np_1 - Pos)), Acc));
                                        false -> error(("xa-be-wasm: unsupported data IR op " ++ al_str(Op)))
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Split a forward byte list into (offset bytes) segments, skipping zero runs of 64+ bytes.
xa_be_wasm_segments(Bs, Pos, Cur, CurStart, Zrun, Acc) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> lists:reverse(case (Cur =:= nil orelse Cur =:= []) of
    true -> Acc;
    false -> al_cons([CurStart, lists:reverse(xa_be_wasm_drop_n(Cur, Zrun))], Acc)
end);
        false -> case (al_car(Bs) =:= 0) of
            true -> case (Cur =:= nil orelse Cur =:= []) of
                true -> xa_be_wasm_segments(al_cdr(Bs), al_wrap((Pos + 1)), nil, CurStart, 0, Acc);
                false -> case (al_wrap((Zrun + 1)) >= 64) of
                    true -> xa_be_wasm_segments(
                        al_cdr(Bs),
                        al_wrap((Pos + 1)),
                        nil,
                        0,
                        0,
                        al_cons([CurStart, lists:reverse(xa_be_wasm_drop_n(Cur, Zrun))], Acc)
                    );
                    false -> xa_be_wasm_segments(
                        al_cdr(Bs),
                        al_wrap((Pos + 1)),
                        al_cons(0, Cur),
                        CurStart,
                        al_wrap((Zrun + 1)),
                        Acc
                    )
                end
            end;
            false -> case (Cur =:= nil orelse Cur =:= []) of
                true -> xa_be_wasm_segments(al_cdr(Bs), al_wrap((Pos + 1)), [al_car(Bs)], Pos, 0, Acc);
                false -> xa_be_wasm_segments(al_cdr(Bs), al_wrap((Pos + 1)), al_cons(al_car(Bs), Cur), CurStart, 0, Acc)
            end
        end
    end.

%% Drop the first n elements of a list.
xa_be_wasm_drop_n(Xs, N) ->
    case ((N =< 0) orelse (Xs =:= nil orelse Xs =:= [])) of
        true -> Xs;
        false -> xa_be_wasm_drop_n(al_cdr(Xs), al_wrap((N - 1)))
    end.

%% Wasm-specific static cells appended to the data image (allocator heads, tail-call handoff buffer, and the messages of
%% the frameless fatal-error stubs).
xa_be_wasm_own_data() ->
    [
        [50],
        [0, "rt_wasm_mm_free"],
        [46, 0],
        [0, "rt_wasm_mm_brk"],
        [46, 0],
        [0, "rt_wasm_ffi_extent"],
        [46, 0],
        [0, "rt_wasm_ffi_free_head"],
        [46, 0],
        [0, "rt_wasm_tail_argv"],
        [49, 8192],
        [0, "rt_wasm_msg_oob"],
        [48, xa_be_wasm_msg_oob()],
        [0, "rt_wasm_msg_stk"],
        [48, xa_be_wasm_msg_stk()],
        [50],
        [0, "rt_wasm_image_end"]
    ].

%% Collect the label set defined by a normalized data IR list.
xa_be_wasm_data_lbls(Ins, M) ->
    case (Ins =:= nil orelse Ins =:= []) of
        true -> M;
        false ->
            xa_be_wasm_data_lbls(
                al_cdr(Ins),
                case (al_car(al_car(Ins)) =:= 0) of
                    true -> al_put(M, al_nth(1, al_car(Ins)), true);
                    false -> M
                end
            )
    end.

%% Register a list of AIR functions as callables with consecutive indices, returning (mc . next-idx).
xa_be_wasm_reg_air(Fns, Idx, Mc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> al_cons(Mc, Idx);
        false ->
            F = al_car(Fns),
            Rec = [
                Idx,
                xa_be_wasm_ptypes(xa_air_fn_params(F), nil),
                xa_air_fn_rets(F),
                (not al_null(xa_air_v_has_attr_p(xa_air_fn_attrs(F), "var-results")))
            ],
            xa_be_wasm_reg_air(
                al_cdr(Fns),
                al_wrap((Idx + 1)),
                al_put(Mc, "fns", al_put(maps:get("fns", Mc, nil), xa_air_fn_name(F), Rec))
            )
    end.

%% AIR parameter type names of a parameter list.
xa_be_wasm_ptypes(Ps, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_be_wasm_ptypes(al_cdr(Ps), al_cons(xa_be_wasm_tyname(xa_air_v_param_type(al_car(Ps))), Acc))
    end.

%% Register named callables with explicit records (name air-params air-rets) at consecutive indices.
xa_be_wasm_reg_named(Specs, Idx, Mc) ->
    case (Specs =:= nil orelse Specs =:= []) of
        true -> al_cons(Mc, Idx);
        false ->
            S = al_car(Specs),
            xa_be_wasm_reg_named(
                al_cdr(Specs),
                al_wrap((Idx + 1)),
                al_put(Mc, "fns", al_put(maps:get("fns", Mc, nil), al_nth(0, S), [Idx, al_nth(1, S), al_nth(2, S), nil]))
            )
    end.

%% Drop runtime functions that a wasm override replaces.
xa_be_wasm_drop_overridden(Fns, Names, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> lists:reverse(Acc);
        false -> case (not al_null(maps:get(xa_air_fn_name(al_car(Fns)), Names, nil))) of
            true -> xa_be_wasm_drop_overridden(al_cdr(Fns), Names, Acc);
            false -> xa_be_wasm_drop_overridden(al_cdr(Fns), Names, al_cons(al_car(Fns), Acc))
        end
    end.

%% Label -> AIR name map from a fn-lbl-map (flbl and clbl both resolve to the function).
xa_be_wasm_lbl_map(Flm, Ks, M) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> M;
        false ->
            H = maps:get(al_car(Ks), Flm, nil),
            xa_be_wasm_lbl_map(
                Flm,
                al_cdr(Ks),
                case (H =:= nil orelse H =:= []) of
                    true -> M;
                    false -> al_put(M, al_nth(0, H), al_car(Ks))
                end
            )
    end.

%% Add identity label entries for a runtime label map (routine name -> label).
xa_be_wasm_rt_lbl_map(Rlm, Ks, M) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> M;
        false ->
            L = maps:get(al_car(Ks), Rlm, nil),
            xa_be_wasm_rt_lbl_map(
                Rlm,
                al_cdr(Ks),
                case is_list(L) of
                    true -> al_put(M, L, al_car(Ks));
                    false -> M
                end
            )
    end.

%% Extern-c imports: (list import-entries imports-map) with entries (module field pvts rvts).
xa_be_wasm_ext_imports(Exts, Idx, Ents, M) ->
    case (Exts =:= nil orelse Exts =:= []) of
        true -> [lists:reverse(Ents), M, Idx];
        false ->
            D = al_car(Exts),
            Sym = xa_ffi_ext_c_sym(D),
            Pvts = xa_be_wasm_ffi_pvts(xa_ffi_ext_params(D), nil),
            Rt = xa_ffi_ext_ret(D),
            Rvt = case (al_str(Rt) =:= "void") of
                true -> nil;
                false -> xa_be_wasm_ffi_vt(Rt)
            end,
            Signed = ((al_str(Rt) =:= "i32") orelse (al_str(Rt) =:= "int")),
            case (not al_null(maps:get(Sym, M, nil))) of
                true -> xa_be_wasm_ext_imports(al_cdr(Exts), Idx, Ents, M);
                false ->
                    xa_be_wasm_ext_imports(
                        al_cdr(Exts),
                        al_wrap((Idx + 1)),
                        al_cons([
                            "env",
                            Sym,
                            Pvts,
                            case (Rvt =:= nil orelse Rvt =:= []) of
                                true -> nil;
                                false -> [Rvt]
                            end
                        ], Ents),
                        al_put(M, Sym, [Idx, Pvts, Rvt, Signed])
                    )
            end
    end.

%% Intern a function type (params . results) returning (typeidx . mc).
xa_be_wasm_type_idx(Pv, Rv, Mc) ->
    Key = format_sexp(al_cons(Pv, Rv)),
    Hit = maps:get(Key, maps:get("types", Mc, nil), nil),
    case (not (Hit =:= nil orelse Hit =:= [])) of
        true -> al_cons(Hit, Mc);
        false ->
            K = maps:get("ntypes", Mc, nil),
            al_cons(K, begin
    _Th1 = Mc,
    _Th2 = xa_be_wasm_mput("types", al_put(maps:get("types", Mc, nil), Key, K), _Th1),
    _Th3 = xa_be_wasm_mput("ntypes", al_wrap((K + 1)), _Th2),
    xa_be_wasm_mput("typelist", al_cons([Pv, Rv], maps:get("typelist", Mc, nil)), _Th3)
end)
    end.

%% Turn compiled records (name pv rv locals body-rev) into encoder funcs with resolved bodies and type indices.
xa_be_wasm_finish_funcs(Recs, Amap, Mc, Acc, Names) ->
    case (Recs =:= nil orelse Recs =:= []) of
        true -> [lists:reverse(Acc), Mc, lists:reverse(Names)];
        false ->
            R = al_car(Recs),
            Tr = xa_be_wasm_type_idx(al_nth(1, R), al_nth(2, R), Mc),
            Body = xa_be_wasm_resolve_body(al_nth(4, R), Amap, nil),
            xa_be_wasm_finish_funcs(
                al_cdr(Recs),
                Amap,
                al_cdr(Tr),
                al_cons([al_car(Tr), al_nth(3, R), Body], Acc),
                al_cons(al_nth(0, R), Names)
            )
    end.

%% Build thunk records for every allocated closure slot (slot order 1..n).
xa_be_wasm_thunk_recs(Ord, Mc, Acc) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true -> Acc;
        false ->
            Nm = al_car(Ord),
            Locals = case al_truthy(xa_be_wasm_variadic_p(Nm, Mc)) of
                true -> xa_be_wasm_gen_locals();
                false -> nil
            end,
            xa_be_wasm_thunk_recs(
                al_cdr(Ord),
                Mc,
                al_cons([("__thunk_" ++ Nm), [126, 127, 127], [126], Locals, xa_be_wasm_thunk_body(Nm, Mc)], Acc)
            )
    end.

%% Stub records from stub specs.
xa_be_wasm_stub_recs(Specs, Mc, Acc) ->
    case (Specs =:= nil orelse Specs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            S = al_car(Specs),
            B = xa_be_wasm_stub_body(al_nth(0, S), Mc),
            xa_be_wasm_stub_recs(
                al_cdr(Specs),
                Mc,
                al_cons([al_nth(0, S), al_nth(3, S), al_nth(4, S), al_nth(0, B), al_nth(1, B)], Acc)
            )
    end.

%% Export entries for generated helper and entry records.
xa_be_wasm_exports_for(Names, Idx, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_be_wasm_exports_for(al_cdr(Names), al_wrap((Idx + 1)), al_cons([al_car(Names), 0, Idx], Acc))
    end.

%% Record names of a record list.
xa_be_wasm_rec_names(Recs, Acc) ->
    case (Recs =:= nil orelse Recs =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_be_wasm_rec_names(al_cdr(Recs), al_cons(al_nth(0, al_car(Recs)), Acc))
    end.

%% Entry function choice (xa-cli-main, else main) among compiled user functions.
xa_be_wasm_entry_name(Mc) ->
    case (not al_null(xa_be_wasm_fn_info("xa-cli-main", Mc))) of
        true -> "xa-cli-main";
        false -> case (not al_null(xa_be_wasm_fn_info("main", Mc))) of
            true -> "main";
            false -> nil
        end
    end.

%% Specs (name air-params air-rets) of the generated functions in emission order.
xa_be_wasm_gen_specs(LibP, Exps) ->
    Base = [["xa_init_program", nil, nil], ["__wasm_rt_init", nil, nil]],
    Especs = xa_be_wasm_exp_specs(Exps, nil),
    xa_append_fast(
        Base,
        case al_truthy(LibP) of
            true -> Especs;
            false -> al_cons(["__wasm_main", nil, nil], Especs)
        end
    ).

%% Specs of export-c wrappers.
xa_be_wasm_exp_specs(Exps, Acc) ->
    case (Exps =:= nil orelse Exps =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_be_wasm_exp_specs(
                al_cdr(Exps),
                al_cons([("__wasm_exp_" ++ xa_ffi_exp_c_sym(al_car(Exps))), nil, nil], Acc)
            )
    end.

%% Generate export-c wrapper records.
xa_be_wasm_gen_exports(Exps, Mc, Acc) ->
    case (Exps =:= nil orelse Exps =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_be_wasm_gen_exports(al_cdr(Exps), Mc, al_cons(xa_be_wasm_gen_export(al_car(Exps), Mc), Acc))
    end.

%% Runtime `.data` forms of a wasm32 module: the portable M4b runtime data plus the PAL-only globals (perm slab head,
%% library lifecycle state) that relocatable builds keep out of the static zero-libc table.
xa_be_wasm_rt_data(BcloRefs) ->
    xa_append_fast(xa_air_m4b_rt_data_opts(BcloRefs, nil), xa_air_m4b_rt_data_pal()).

%% Compile a verified AIR-L module (plus the shaken portable runtime) to a binary .wasm module byte list.
xa_be_wasm_compile_mod(Cmod, Lmod, TopFn, FnLblMap, DataMap, LibP, LibPfx, Exps, Exts, TgtDesc, NurseryBytes) ->
    Check = xa_air_verify_mod_opts(Lmod, true),
    _ = case al_truthy(al_car(Check)) of
        true -> true;
        false -> error(xa_air_drv_join_errs(al_nth(1, Check), ""))
    end,
    Td = TgtDesc,
    Wasi = xa_tgt_wasi_p(Td),
    HasFfi = ((not (Exps =:= nil orelse Exps =:= [])) orelse (not (Exts =:= nil orelse Exts =:= []))),
    BcloTbl = xa_air_rt_bclo_table(),
    BcloRefs0 = xa_air_rt_collect_bclo_refs(Lmod, Cmod),
    BcloFlbls = xa_be_a64_collect_bclo_flbls(BcloRefs0, BcloTbl, nil),
    ExtraRoots = xa_append_fast(
        xa_obj_rt_extra_roots(nil, HasFfi, BcloFlbls),
        [
            "rt_init_main_tc",
            "rt_intern_buf",
            "rt_cstr_to_num",
            "rt_b_cons",
            "rt_b_vec",
            "rt_b_map_from_pairs",
            "rt_err_arity_clo",
            "rt_err_notfn",
            "rt_err_not_vec",
            "rt_fatal_str",
            "rt_alloc_clo",
            "rt_rem_slot",
            "rt_arena_enter",
            "rt_arena_exit",
            "rt_arena_exit_mv",
            "rt_arena_unwind_to_depth",
            "rt_ffi_cleanup_unwind",
            "rt_div_zero",
            "rt_err_type",
            "rt_b_error",
            "rt_sb_stack_err",
            "rt_gc_run",
            "rt_w1s_io_err",
            "rt_w1s_chk_cap",
            "rt_u64_to_val",
            "rt_ffi_i64_to_val",
            "rt_ffi_u64_to_val",
            "rt_ffi_val_to_i64",
            "rt_ffi_val_to_u64",
            "rt_ffi_val_to_i32",
            "rt_ffi_val_to_u32",
            "rt_ffi_box_f64",
            "rt_ffi_val_to_f64",
            "rt_ffi_val_to_f32",
            "rt_ffi_val_to_bool",
            "rt_ffi_bool_to_val",
            "rt_ffi_cstr_to_val"
        ]
    ),
    RtPr = xa_air_rt_shaken_mod_and_lbl_map_opts(Td, Lmod, ExtraRoots, nil),
    RtMod = al_car(RtPr),
    RtLblMap = al_cdr(RtPr),
    BcloRefs1 = xa_air_m4b_merge_bclos(BcloRefs0, xa_air_rt_collect_bclo_refs(RtMod, Cmod)),
    RtModData = xa_air_mod_data(RtMod),
    RtDm = xa_air_build_data_map_loop(RtModData, #{}),
    Cmod1 = xa_air_preintern_data_loop(RtModData, Cmod),
    OwnFns = xa_be_wasm_lower_own(Td),
    Ovr = xa_be_wasm_override_names(),
    Ufns = xa_air_mod_funcs(Lmod),
    Rfns = xa_be_wasm_drop_overridden(xa_air_mod_funcs(RtMod), Ovr, nil),
    WasiImps = case al_truthy(Wasi) of
        true ->
            [
                ["wasi_snapshot_preview1", "fd_write", [127, 127, 127, 127], [127]],
                ["wasi_snapshot_preview1", "fd_read", [127, 127, 127, 127], [127]],
                ["wasi_snapshot_preview1", "clock_time_get", [127, 126, 127], [127]],
                ["wasi_snapshot_preview1", "proc_exit", [127], nil]
            ];
        false -> nil
    end,
    Nwi = xa_list_len(WasiImps),
    Ei = xa_be_wasm_ext_imports(Exts, Nwi, nil, #{}),
    Imports = xa_append_fast(WasiImps, al_nth(0, Ei)),
    Nimp = al_nth(2, Ei),
    Mc0 = begin
        _Th1 = #{},
        _Th2 = xa_be_wasm_mput("cmod", Cmod1, _Th1),
        _Th3 = xa_be_wasm_mput("fns", #{}, _Th2),
        _Th4 = xa_be_wasm_mput("thunks", #{}, _Th3),
        _Th5 = xa_be_wasm_mput("thunk-ord", nil, _Th4),
        _Th6 = xa_be_wasm_mput("nthunk", 0, _Th5),
        _Th7 = xa_be_wasm_mput("wasi", Wasi, _Th6),
        _Th8 = xa_be_wasm_mput("lib-p", LibP, _Th7),
        _Th9 = xa_be_wasm_mput("imports", al_nth(1, Ei), _Th8),
        _Th10 = xa_be_wasm_mput(
            "types",
            al_put(al_put(#{}, format_sexp([[126, 127, 127] | [126]]), 0), format_sexp([nil]), 1),
            _Th9
        ),
        _Th11 = xa_be_wasm_mput("ntypes", 2, _Th10),
        _Th12 = xa_be_wasm_mput("typelist", [[nil, nil], [[126, 127, 127], [126]]], _Th11),
        _Th13 = xa_be_wasm_mput("flm-any", FnLblMap, _Th12),
        xa_be_wasm_mput(
            "nursery",
            case is_number(NurseryBytes) of
                true -> NurseryBytes;
                false -> 4194304
            end,
            _Th13
        )
    end,
    Mc0b = case al_truthy(Wasi) of
        true ->
            al_car(xa_be_wasm_reg_named(
    [
        ["wasi_fd_write", nil, nil],
        ["wasi_fd_read", nil, nil],
        ["wasi_clock_time_get", nil, nil],
        ["wasi_proc_exit", nil, nil]
    ],
    0,
    Mc0
));
        false -> Mc0
    end,
    R1 = xa_be_wasm_reg_air(Ufns, Nimp, Mc0b),
    R2 = xa_be_wasm_reg_air(Rfns, al_cdr(R1), al_car(R1)),
    R3 = xa_be_wasm_reg_air(OwnFns, al_cdr(R2), al_car(R2)),
    StubSpecs = xa_be_wasm_stub_specs(),
    R4 = xa_be_wasm_reg_named(StubSpecs, al_cdr(R3), al_car(R3)),
    Gspecs = xa_be_wasm_gen_specs(LibP, Exps),
    R5 = xa_be_wasm_reg_named(Gspecs, al_cdr(R4), al_car(R4)),
    HelpersN = 14,
    GenBase = al_cdr(R4),
    ThunkBase = al_wrap((al_cdr(R5) + HelpersN)),
    Lbl2 = xa_be_wasm_rt_lbl_map(
        RtLblMap,
        maps:keys(RtLblMap),
        xa_be_wasm_lbl_map(FnLblMap, maps:keys(FnLblMap), al_put(#{}, "xa_init_program", "xa_init_program"))
    ),
    Rtdata0 = xa_norm_insts(xa_be_wasm_rt_data(BcloRefs1)),
    Dlbls = xa_be_wasm_data_lbls(
        xa_norm_insts(xa_build_user_data(Cmod1)),
        xa_be_wasm_data_lbls(Rtdata0, xa_be_wasm_data_lbls(xa_be_wasm_own_data(), #{}))
    ),
    Dlbls2 = begin
        _Th1_1 = Dlbls,
        _Th2_1 = xa_be_wasm_mput("rt_wasm_scratch_cells", true, _Th1_1),
        _Th3_1 = xa_be_wasm_mput("rt_wasm_mmap_base", true, _Th2_1),
        _Th4_1 = xa_be_wasm_mput("rt_wasm_ffi_base", true, _Th3_1),
        xa_be_wasm_mput("rt_wasm_ffi_limit", true, _Th4_1)
    end,
    Mc1 = begin
        _Th1_2 = al_car(R5),
        _Th2_2 = xa_be_wasm_mput("lbl2name", Lbl2, _Th1_2),
        xa_be_wasm_mput("data-lbls", Dlbls2, _Th2_2)
    end,
    Cu = xa_be_wasm_compile_fns(Ufns, DataMap, FnLblMap, nil, Mc1, nil),
    Cr = xa_be_wasm_compile_fns(Rfns, RtDm, RtLblMap, true, al_cdr(Cu), nil),
    Co = xa_be_wasm_compile_fns(OwnFns, RtDm, RtLblMap, true, al_cdr(Cr), nil),
    Mc2 = al_cdr(Co),
    Stubs = xa_be_wasm_stub_recs(StubSpecs, Mc2, nil),
    Gi = xa_be_wasm_gen_init_program(TopFn, Mc2),
    Mc3 = al_cdr(Gi),
    Rti = xa_be_wasm_gen_rt_init(Mc3),
    ExpRecs = xa_be_wasm_gen_exports(Exps, Mc3, nil),
    Gens = case al_truthy(LibP) of
        true -> ExpRecs;
        false -> al_cons(xa_be_wasm_gen_main(xa_be_wasm_entry_name(Mc3), Mc3), ExpRecs)
    end,
    Helpers = xa_be_wasm_gen_helpers(Mc3, LibPfx),
    _Hn = case (xa_list_len(Helpers) =:= HelpersN) of
        true -> true;
        false -> error(("xa-be-wasm: " ++ (al_str(xa_list_len(Helpers)) ++ " host helper exports, but helpers-n reserves " ++ al_str(HelpersN))))
    end,
    Cm3 = maps:get("cmod", Mc3, nil),
    Udata = xa_norm_insts(xa_build_user_data(Cm3)),
    Rtdata = xa_norm_insts(xa_be_wasm_rt_data(BcloRefs1)),
    DataAll = xa_append_fast(Rtdata, xa_append_fast(Udata, xa_be_wasm_own_data())),
    Base = xa_be_wasm_data_base(),
    P1 = xa_be_wasm_data_pass1(DataAll, Base, #{}),
    DataEnd = al_car(P1),
    FfiBase = xa_be_wasm_align(DataEnd, 65536),
    FfiLimit = (FfiBase + xa_be_wasm_ffi_size()),
    MmapBase = FfiLimit,
    Amap = begin
        _Th1_3 = al_cdr(P1),
        _Th2_3 = xa_be_wasm_mput("rt_wasm_scratch_cells", xa_be_wasm_scratch(), _Th1_3),
        _Th3_2 = xa_be_wasm_mput("rt_wasm_mmap_base", MmapBase, _Th2_3),
        _Th4_2 = xa_be_wasm_mput("rt_wasm_ffi_base", FfiBase, _Th3_2),
        xa_be_wasm_mput("rt_wasm_ffi_limit", FfiLimit, _Th4_2)
    end,
    P2 = xa_be_wasm_data_pass2(DataAll, Base, Amap, Mc3, nil),
    Mc4 = al_cdr(P2),
    Segs = xa_be_wasm_segments(lists:reverse(al_car(P2)), Base, nil, 0, 0, nil),
    Thunks = xa_be_wasm_thunk_recs(maps:get("thunk-ord", Mc4, nil), Mc4, nil),
    AllRecs = xa_append_fast(
        lists:reverse(al_car(Cu)),
        xa_append_fast(
            lists:reverse(al_car(Cr)),
            xa_append_fast(
                lists:reverse(al_car(Co)),
                xa_append_fast(
                    Stubs,
                    xa_append_fast([al_car(Gi), Rti], xa_append_fast(Gens, xa_append_fast(Helpers, Thunks)))
                )
            )
        )
    ),
    Fin = xa_be_wasm_finish_funcs(AllRecs, Amap, Mc4, nil, nil),
    Mc5 = al_nth(1, Fin),
    ImpR = xa_be_wasm_import_types(Imports, Mc5, nil),
    Mc6 = al_cdr(ImpR),
    ImagePages = al_div(MmapBase, 65536),
    InitPages = case (ImagePages > 128) of
        true -> ImagePages;
        false -> 128
    end,
    Nthunk = maps:get("nthunk", Mc6, nil),
    GenNames = xa_be_wasm_rec_names(xa_append_fast(Gens, Helpers), nil),
    Exports = al_cons(["memory", 2, 0], xa_be_wasm_exports_for(GenNames, al_wrap((GenBase + 2)), nil)),
    Spec = [
        al_cons(types, lists:reverse(maps:get("typelist", Mc6, nil))),
        al_cons(imports, al_car(ImpR)),
        al_cons(funcs, al_nth(0, Fin)),
        [table | [al_wrap((Nthunk + 1)), al_wrap((Nthunk + 1))]],
        [memory | [InitPages, xa_be_wasm_max_pages()]],
        [tags | [xa_be_wasm_void_type(), xa_be_wasm_void_type()]],
        al_cons(globals, xa_be_wasm_globals(((InitPages * 65536) - 4096), FfiBase, FfiLimit)),
        al_cons(exports, Exports),
        [start],
        al_cons(elems, case (Nthunk =:= 0) of
            true -> nil;
            false -> [[1, xa_be_wasm_iota_from(ThunkBase, Nthunk, nil)]]
        end),
        al_cons(datas, Segs),
        al_cons(names, xa_append_fast(xa_be_wasm_import_names(Imports, nil), al_nth(2, Fin)))
    ],
    case (InitPages >= xa_be_wasm_max_pages()) of
        true -> error("xa-be-wasm: static image exceeds the 256 MiB wasm32 memory ceiling");
        false -> xa_obj_wasm_emit(Spec)
    end.

%% Encoder import entries with interned type indices.
xa_be_wasm_import_types(Imps, Mc, Acc) ->
    case (Imps =:= nil orelse Imps =:= []) of
        true -> al_cons(lists:reverse(Acc), Mc);
        false ->
            I = al_car(Imps),
            Tr = xa_be_wasm_type_idx(al_nth(2, I), al_nth(3, I), Mc),
            xa_be_wasm_import_types(
                al_cdr(Imps),
                al_cdr(Tr),
                al_cons([al_nth(0, I), al_nth(1, I), al_car(Tr)], Acc)
            )
    end.

%% Debug names for imported functions.
xa_be_wasm_import_names(Imps, Acc) ->
    case (Imps =:= nil orelse Imps =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_be_wasm_import_names(al_cdr(Imps), al_cons(("import:" ++ al_nth(1, al_car(Imps))), Acc))
    end.

%% List base, base+1, ..., base+n-1.
xa_be_wasm_iota_from(Base, N, Acc) ->
    case (N =< 0) of
        true -> lists:reverse(Acc);
        false -> xa_be_wasm_iota_from(al_wrap((Base + 1)), al_wrap((N - 1)), al_cons(Base, Acc))
    end.

%% Global declarations (indices match xa-be-wasm-g-*).
xa_be_wasm_globals(Memlim, FfiBase, FfiLimit) ->
    Z64 = lists:reverse(xa_obj_wasm_i64_const(0, nil)),
    Z32 = lists:reverse(xa_obj_wasm_i32_const(0, nil)),
    [
        [126, true, Z64],
        [126, true, Z64],
        [126, true, Z64],
        [126, true, lists:reverse(xa_obj_wasm_i64_const(xa_be_wasm_shadow_hi(), nil))],
        [126, true, Z64],
        [127, true, Z32],
        [126, true, Z64],
        [126, true, Z64],
        [126, true, Z64],
        [126, true, Z64],
        [126, true, Z64],
        [126, true, Z64],
        [126, true, Z64],
        [126, true, lists:reverse(xa_obj_wasm_i64_const(Memlim, nil))],
        [127, true, Z32],
        [126, true, lists:reverse(xa_obj_wasm_i64_const(FfiBase, nil))],
        [126, true, lists:reverse(xa_obj_wasm_i64_const(FfiLimit, nil))],
        [127, true, Z32],
        [126, true, Z64],
        [127, true, Z32],
        [126, true, Z64]
    ].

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

al_int(X) when is_integer(X) -> X;
al_int(X) when is_float(X) -> trunc(X);
al_int(S) when is_list(S) ->
    case string:to_integer(string:trim(S, leading)) of
        {N, _} when is_integer(N) -> N;
        _ -> 0
    end.

al_f64(X) when is_float(X) -> X;
al_f64(X) when is_integer(X) ->
    try float(X)
    catch
        error:badarg -> case X < 0 of true -> al_neg_inf; false -> al_inf end;
        error:badarith -> case X < 0 of true -> al_neg_inf; false -> al_inf end
    end;
al_f64(S) when is_list(S) ->
    case string:to_float(S) of
        {F, _} when is_float(F) -> F;
        _ -> al_f64(al_int(S))
    end.

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

